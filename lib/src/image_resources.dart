import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart'
    show ImageConfiguration, ImageInfo, ImageProvider, ImageStream, ImageStreamListener, MultiFrameImageStreamCompleter;
import 'package:flutter/rendering.dart' show Matrix4, MatrixUtils, RenderObject;

import 'awaited_resource.dart';
import 'design_shaders.dart' show imageProgram;
import 'fill.dart';
import 'image_placement.dart';
import 'image_sampling.dart';
import 'image_thumbnail.dart';
import 'render_work_counts.dart';

typedef _PictureKey = (ImageProvider<Object>, ImageConfiguration);
typedef _Placement = (ImageProvider<Object>, ImageScaleMode, int, double, ImageTransform, ImageFilters);

final Map<_PictureKey, _Picture> _pictures = <_PictureKey, _Picture>{};
Set<_Picture>? _captured;

/// Runs [paint] once, then waits for pending pictures used by that paint.
///
/// Supply [canLoad] to skip providers whose pictures are unavailable. It may check availability asynchronously.
/// Returns `true` when a picture became ready and the output needs another paint before capture.
Future<bool> paintAwaitingImages(
  VoidCallback paint, {
  FutureOr<bool> Function(ImageProvider<Object> provider)? canLoad,
}) async {
  final Set<_Picture> pictures = <_Picture>{};
  final Set<_Picture>? previous = _captured;
  _captured = pictures;
  try {
    paint();
  } finally {
    _captured = previous;
  }
  final List<bool> waited = await Future.wait(<Future<bool>>[
    for (final _Picture picture in pictures) picture.waitIfAvailable(canLoad),
  ]);
  return waited.contains(true);
}

/// The pictures and placement shaders held by one render object.
final class ImagePaints {
  /// Creates an owner that releases a resource's subscription when it is dropped.
  ImagePaints(this._forgetAwaited);

  static ImagePaints? _current;

  /// The pictures available to the current synchronous paint.
  static ImagePaints? get current => _current;

  final void Function(AwaitedResource) _forgetAwaited;
  final Map<ImageProvider<Object>, _Picture> _held = <ImageProvider<Object>, _Picture>{};
  final Map<(_Placement, ui.Rect), (ImageInfo, ui.Shader)> _shaders = <(_Placement, ui.Rect), (ImageInfo, ui.Shader)>{};
  ImageConfiguration _configuration = ImageConfiguration.empty;
  ImagePixelAxes _pixels = unitImagePixels;
  bool _observes = true;

  /// Whether this object has read any pictures that it still uses.
  bool get holdsPictures => _held.isNotEmpty;

  /// Replaces the local provider configuration.
  bool configure(ImageConfiguration configuration) {
    if (_configuration == configuration) return false;
    final bool changed = holdsPictures;
    clear();
    _configuration = configuration;
    return changed;
  }

  /// Provides this object's pictures to [paint] and any paint plans it makes.
  T within<T>(T Function() paint, {bool observes = true}) {
    final ImagePaints? previous = _current;
    final bool observed = _observes;
    _current = this;
    _observes = observes;
    try {
      return paint();
    } finally {
      _current = previous;
      _observes = observed;
    }
  }

  /// Releases providers and placement shaders no longer used by these fills.
  void keep(Iterable<Fill> fills) {
    if (!holdsPictures) return;
    final Set<_Placement> used = <_Placement>{
      for (final Fill fill in fills)
        if (fill case final ImageFill image when image.opacity > 0) _placement(image),
    };
    _discardShaders(((_Placement, ui.Rect) key, ImageInfo _) => !used.contains(key.$1));
    final Set<ImageProvider<Object>> providers = <ImageProvider<Object>>{
      for (final _Placement placement in used) placement.$1,
    };
    final List<ImageProvider<Object>> left = _held.keys.where((p) => !providers.contains(p)).toList();
    for (final ImageProvider<Object> provider in left) {
      _release(provider);
    }
  }

  /// Releases shaders for a new box.
  void forgetGeometry() => _discardShaders((_, _) => true);

  /// Replaces the placement shaders if the output pixels have changed.
  bool sampleAt(RenderObject object) {
    final ImagePixelAxes next = imagePixelsOf(object);
    if (next == _pixels) return false;
    _pixels = next;
    forgetGeometry();
    return true;
  }

  /// Releases shaders of frames that the providers have since replaced.
  void discardReplaced() =>
      _discardShaders(((_Placement, ui.Rect) key, ImageInfo frame) => !identical(_held[key.$1.$1]?.frame, frame));

  /// Releases this owner's pictures when it leaves the tree.
  void clear() {
    forgetGeometry();
    for (final ImageProvider<Object> provider in _held.keys.toList()) {
      _release(provider);
    }
  }

  void _discardShaders(bool Function((_Placement, ui.Rect) key, ImageInfo frame) discard) {
    _shaders.removeWhere((key, value) {
      if (!discard(key, value.$1)) return false;
      _disposeShader(value.$2);
      return true;
    });
  }

  void _release(ImageProvider<Object> provider) {
    final _Picture picture = _held.remove(provider)!;
    _forgetAwaited(picture);
    if (--picture.owners == 0) {
      _pictures.remove((provider, _configuration));
      picture.dispose();
    }
  }

  _Picture? _read(ImageProvider<Object> provider) {
    if (!_observes) return _held[provider];
    final _Picture picture = _held.putIfAbsent(provider, () {
      final _Picture shared = _pictures.putIfAbsent((
        provider,
        _configuration,
      ), () => _Picture(provider, _configuration));
      shared.owners++;
      return shared;
    });
    if (!picture.isReady) _captured?.add(picture);
    AwaitedResource.readChanging(picture);
    return picture;
  }

  /// Whether the picture has arrived and the current paint can draw it.
  bool canPaint(ImageFill fill) => _read(fill.image)?.frame != null && (!_observes || imageProgram != null);

  /// Whether the picture has no transparent pixels and covers the whole box.
  bool covers(ImageFill fill, ui.Rect box) {
    final _Picture? picture = _read(fill.image);
    final ImageInfo? frame = picture?.frame;
    if (frame == null || !picture!.opaque || box.isEmpty) return false;
    if (fill.scaleMode == .fill || fill.scaleMode == .tile) return true;
    final ui.Size size = _size(frame);
    final Matrix4? inverse = layerToPicture(fill, box, size, density: frame.scale);
    if (inverse == null) return false;
    return <ui.Offset>[box.topLeft, box.topRight, box.bottomLeft, box.bottomRight]
        .map((ui.Offset point) => MatrixUtils.transformPoint(inverse, point))
        .every((ui.Offset point) => point.dx >= 0 && point.dy >= 0 && point.dx <= 1 && point.dy <= 1);
  }

  /// Sets the paint's shader if its picture and placement are ready.
  void paint(ImageFill fill, ui.Rect box, ui.Paint paint) {
    final _Picture? picture = _read(fill.image);
    final ImageInfo? frame = picture?.frame;
    if (frame == null) return;
    final ui.Shader? shader = _shader(fill, box, frame, picture!.thumbnail);
    if (shader == null) return;
    assert(countRenderWork((RenderWorkCounts counts) => counts.imagePaints++));
    paint
      ..shader = shader
      ..color = ui.Color.from(alpha: fill.opacity / 100, red: 1, green: 1, blue: 1);
  }

  ui.Shader? _shader(ImageFill fill, ui.Rect box, ImageInfo frame, ui.Image? thumbnail) {
    final (_Placement, ui.Rect) key = (_placement(fill), box);
    if (_shaders[key] case (final ImageInfo used, final ui.Shader shader)) {
      if (identical(used, frame)) return shader;
      _disposeShader(shader);
      _shaders.remove(key);
    }
    final ui.Shader? shader = imagePaintShader(
      fill,
      box,
      frame.image,
      thumbnail,
      density: frame.scale,
      pixels: _pixels,
    );
    if (shader == null) return null;
    _shaders[key] = (frame, shader);
    assert(countRenderWork((RenderWorkCounts counts) => counts.imageShaders++));
    return shader;
  }

  static void _disposeShader(ui.Shader shader) {
    shader.dispose();
    assert(countRenderWork((RenderWorkCounts counts) => counts.imageShaderDisposals++));
  }

  static ui.Size _size(ImageInfo frame) => ui.Size(frame.image.width.toDouble(), frame.image.height.toDouble());

  static _Placement _placement(ImageFill fill) =>
      (fill.image, fill.scaleMode, fill.rotation, fill.scalingFactor, fill.imageTransform, fill.filters);
}

final class _Picture implements ChangingResource {
  _Picture(this._provider, this._configuration);

  final ImageProvider<Object> _provider;
  final ImageConfiguration _configuration;
  final ResourceArrivals _arrivals = ResourceArrivals();
  ImageStream? _stream;
  ImageStreamListener? _listener;
  ImageInfo? frame;
  ui.Image? thumbnail;
  bool opaque = false;
  bool _started = false;
  bool _finished = false;
  bool _disposed = false;
  int _request = 0;
  int owners = 0;

  @override
  ResourceUse get use => .paint;

  @override
  bool get isReady => _finished;

  @override
  Listenable get arrivals => _arrivals;

  Future<bool> waitIfAvailable(FutureOr<bool> Function(ImageProvider<Object>)? canLoad) async {
    if (isReady) return true;
    if (canLoad != null && !await canLoad(_provider)) return false;
    if (!isReady) {
      final Completer<void> ready = Completer<void>();
      void finish() {
        if (isReady && !ready.isCompleted) ready.complete();
      }

      arrivals.addListener(finish);
      try {
        await ready.future;
      } finally {
        arrivals.removeListener(finish);
      }
    }
    return true;
  }

  @override
  void startLoading() {
    if (_started) return;
    _started = true;
    assert(countRenderWork((RenderWorkCounts counts) => counts.imageResolutions++));
    final ImageStream stream = _stream = _provider.resolve(_configuration);
    final ImageStreamListener listener = _listener = ImageStreamListener(
      _arrived,
      onError: _failed,
      reportErrors: false,
    );
    stream.addListener(listener);
  }

  void _arrived(ImageInfo info, bool synchronously) {
    // An animated codec is only needed through its first frame. Other streams may replace a still image.
    if (_stream?.completer is MultiFrameImageStreamCompleter) _stopListening();
    final int request = ++_request;
    unawaited(Zone.root.run(() => _inspect(info, request)));
  }

  Future<void> _inspect(ImageInfo info, int request) async {
    ui.Image? reduced;
    bool kept = false;
    try {
      final ByteData? rgba = await info.image.toByteData();
      if (request != _request) return;
      final (bool solid, ui.Image? smaller) = rgba == null
          ? (false, null)
          : await inspectImagePixels(rgba, info.image.width, info.image.height);
      reduced = smaller;
      if (request != _request) return;
      opaque = solid;
      _releaseFrames();
      frame = info;
      thumbnail = reduced;
      kept = true;
      _finished = true;
    } catch (error, stack) {
      if (request == _request) _failed(error, stack);
      return;
    } finally {
      if (!kept) {
        info.dispose();
        reduced?.dispose();
      }
    }
    _arrivals.notify();
  }

  void _failed(Object error, StackTrace? stack) {
    _stopListening();
    final int request = ++_request;
    scheduleMicrotask(() {
      if (request != _request) return;
      _releaseFrames();
      _finished = true;
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stack,
          library: 'design_widgets',
          context: ErrorDescription('while loading an image fill'),
        ),
      );
      _arrivals.notify();
    });
  }

  void _stopListening() {
    if (_listener case final ImageStreamListener listener) _stream!.removeListener(listener);
    _listener = null;
    _stream = null;
  }

  void _releaseFrames() {
    frame?.dispose();
    frame = null;
    thumbnail?.dispose();
    thumbnail = null;
  }

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _request++;
    _stopListening();
    _releaseFrames();
  }
}
