import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart' show PaintingContext, PipelineOwner, RenderObject;

/// What a render object that read a resource before it was ready does again once it is.
enum ResourceUse {
  /// Paints again: the resource changes only what's painted.
  paint,

  /// Lays out again, and so paints again: the resource changes sizes, as fonts do.
  layout,
}

/// Something a render object may read before it's there, such as the shaders or the fonts: it draws without it, starts
/// it loading, and is drawn again once it has arrived.
///
/// A read of it that finds it not ready calls [readUnready], which a render object mixing in [AwaitsDesignResources]
/// notes while it reads ([AwaitsDesignResources.readAwaiting]).
abstract interface class AwaitedResource {
  /// Whether it's there: a render object that read it before it was waits until it is.
  bool get isReady;

  /// What a render object that read it before it was ready does again once it is.
  ResourceUse get use;

  /// Starts loading it, when it isn't loaded or loading already. A load that fails is reported once, through
  /// [FlutterError.reportError], and the next call tries again.
  void startLoading();

  /// Notifies its listeners when it arrives, once per arrival.
  Listenable get arrivals;

  /// Notes that [resource] was read while it wasn't ready, for the render object reading now, if any.
  static void readUnready(AwaitedResource resource) => _resourceReads.record(resource);

  /// Notes that the current render object uses a resource that may arrive again while it is held.
  static void readChanging(ChangingResource resource) => _resourceReads.record(resource);
}

/// A resource a render object keeps listening to until it stops using it.
abstract interface class ChangingResource implements AwaitedResource {}

final _ResourceReads _resourceReads = _ResourceReads();

/// Active readers partition the list into consecutive segments. [_start] begins the innermost segment and is
/// negative when no reader is active. Leaving a scope removes its segment and restores the previous start.
final class _ResourceReads {
  final List<AwaitedResource> _resources = <AwaitedResource>[];
  int _start = -1;

  void record(AwaitedResource resource) {
    if (_start < 0) return;
    for (int i = _start; i < _resources.length; i++) {
      if (identical(_resources[i], resource)) return;
    }
    _resources.add(resource);
  }

  T read<T>(T Function() read, void Function(AwaitedResource) consume) {
    final int outer = _start;
    final int start = _start = _resources.length;
    try {
      final T value = read();
      for (int i = start; i < _resources.length; i++) {
        consume(_resources[i]);
      }
      return value;
    } finally {
      _resources.length = start;
      _start = outer;
    }
  }
}

/// An [AwaitedResource] loaded once by [fetch]; one that fails isn't kept, so the next need loads it again.
abstract base class LoadedResource implements AwaitedResource {
  Future<(Object, StackTrace)?>? _loading;
  bool _ready = false;
  final ResourceArrivals _arrivals = ResourceArrivals();

  @override
  bool get isReady => _ready;

  @override
  ResourceUse get use => .paint;

  @override
  Listenable get arrivals => _arrivals;

  /// What it is, for the report of a load that failed: `while loading <description>`.
  @protected
  String get description;

  /// Loads it, ready once this completes.
  @protected
  Future<void> fetch();

  @override
  void startLoading() => unawaited(load().then<void>((_) {}, onError: (Object _) {}));

  /// Loads it, once: later calls wait for the same load. A load that fails is reported through
  /// [FlutterError.reportError] and completes with its error, and the next call tries again.
  Future<void> load() async {
    // Loaded outside the caller's zone, so that a load a widget painted under a test's fake clock started still
    // finishes; the root zone's future never fails, as errors don't cross zones: each caller throws its failure.
    final (Object, StackTrace)? failure = await (_loading ??= Zone.root.run(_fetchOnce));
    if (failure != null) Error.throwWithStackTrace(failure.$1, failure.$2);
  }

  Future<(Object, StackTrace)?> _fetchOnce() async {
    try {
      await fetch();
    } catch (error, stack) {
      _loading = null;
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stack,
          library: 'design_widgets',
          context: ErrorDescription('while loading $description'),
        ),
      );
      return (error, stack);
    }
    _ready = true;
    _arrivals.notify();
    return null;
  }

  /// Forgets it, as if it had never loaded: the next need loads it again.
  @protected
  void forget() {
    _loading = null;
    _ready = false;
  }
}

/// An [AwaitedResource]'s [AwaitedResource.arrivals]: tells its listeners each time it's notified.
final class ResourceArrivals implements Listenable {
  _ArrivalListeners? _listeners;
  int _notifications = 0;

  @override
  void addListener(VoidCallback listener) => (_listeners ??= _ArrivalListeners()).addListener(listener);

  @override
  void removeListener(VoidCallback listener) {
    _listeners?.removeListener(listener);
    _disposeIfIdle();
  }

  /// Tells the listeners it has arrived.
  void notify() {
    final _ArrivalListeners? listeners = _listeners;
    if (listeners == null) return;
    _notifications++;
    try {
      listeners.notify();
    } finally {
      _notifications--;
      _disposeIfIdle();
    }
  }

  void _disposeIfIdle() {
    final _ArrivalListeners? listeners = _listeners;
    // Arrival callbacks can remove themselves during notification.
    if (_notifications != 0 || listeners == null || !listeners.idle) return;
    _listeners = null;
    listeners.dispose();
  }
}

final class _ArrivalListeners extends ChangeNotifier {
  bool get idle => !hasListeners;

  void notify() => notifyListeners();
}

/// A render object that draws with what may not be there yet, the shaders and the fonts: whatever it reads before
/// it's ready, while it paints ([paintAwaiting]) or plans its painting or layout ([readAwaiting]), it starts loading,
/// and once that has arrived it paints again ([arrivedForPaint]), or lays out again for what changes sizes, such as
/// the fonts ([arrivedForLayout]). It listens only while attached, and only for what it read before it was ready.
mixin AwaitsDesignResources on RenderObject {
  // What it read before it was ready, until each arrives.
  Set<AwaitedResource>? _awaited;

  // The listener of each of [_awaited] it listens to, while attached.
  Map<AwaitedResource, VoidCallback>? _listeners;

  /// Runs [paint], what this paints into [context] at [offset], noting what it read before it was ready.
  void paintAwaiting(PaintingContext context, ui.Offset offset, void Function(PaintingContext, ui.Offset) paint) =>
      readAwaiting(() => paint(context, offset));

  /// What [read] returns, noting what it read before it was ready.
  T readAwaiting<T>(T Function() read) => _resourceReads.read(read, _await);

  /// Called once something it read while it wasn't ready, and that changes only what's painted, has arrived: paints
  /// again. One that keeps what it planned without it forgets that here.
  @protected
  @mustCallSuper
  void arrivedForPaint() => markNeedsPaint();

  /// Called once something it read while it wasn't ready, and that changes sizes, has arrived: lays out again. One that
  /// keeps what it measured without it forgets that here.
  @protected
  @mustCallSuper
  void arrivedForLayout() => markNeedsLayout();

  /// Removes the layout-resource subscriptions for a layout that is being discarded.
  @protected
  void forgetAwaitedLayout() {
    final Set<AwaitedResource>? awaited = _awaited;
    if (awaited == null) return;
    for (final AwaitedResource resource in awaited.where((AwaitedResource r) => r.use == .layout).toList()) {
      forgetAwaitedResource(resource);
    }
  }

  /// Releases the subscription for a resource no longer used in this paint.
  @internal
  @protected
  void forgetAwaitedResource(AwaitedResource resource) {
    if (_listeners?.remove(resource) case final VoidCallback listener) resource.arrivals.removeListener(listener);
    _awaited?.remove(resource);
  }

  void _await(AwaitedResource resource) {
    (_awaited ??= <AwaitedResource>{}).add(resource);
    if (!attached) return;
    _listen(resource);
    resource.startLoading();
  }

  void _listen(AwaitedResource resource) {
    final Map<AwaitedResource, VoidCallback> listeners = _listeners ??= <AwaitedResource, VoidCallback>{};
    if (listeners.containsKey(resource)) return;
    void arrived() => _arrived(resource);
    listeners[resource] = arrived;
    resource.arrivals.addListener(arrived);
  }

  void _arrived(AwaitedResource resource) {
    if (!(_awaited?.contains(resource) ?? false)) return;
    if (resource is! ChangingResource) forgetAwaitedResource(resource);
    _redraw(resource);
  }

  void _redraw(AwaitedResource resource) => switch (resource.use) {
    .paint => arrivedForPaint(),
    .layout => arrivedForLayout(),
  };

  void _stopListening() {
    final Map<AwaitedResource, VoidCallback>? listeners = _listeners;
    if (listeners == null) return;
    for (final MapEntry<AwaitedResource, VoidCallback>(:key, :value) in listeners.entries) {
      key.arrivals.removeListener(value);
    }
    listeners.clear();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    final Set<AwaitedResource>? awaited = _awaited;
    if (awaited == null || awaited.isEmpty) return;
    for (final AwaitedResource resource in awaited.toList()) {
      if (resource.isReady && resource is! ChangingResource) {
        awaited.remove(resource);
        _redraw(resource);
      } else {
        _listen(resource);
        resource.startLoading();
      }
    }
  }

  @override
  void detach() {
    _stopListening();
    super.detach();
  }

  @override
  void dispose() {
    _stopListening();
    super.dispose();
  }
}
