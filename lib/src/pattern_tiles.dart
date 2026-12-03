part of 'pattern_resources.dart';

typedef _PatternPicture = ({ui.Image image, ui.Rect ink, ui.Size size});

final class _PatternTile {
  _PatternTile(PatternFill fill, _PatternPicture source, this.density)
    : scale = fill.scale / 100,
      type = fill.tileType,
      spacing = fill.spacing,
      tileSize = source.size * (fill.scale / 100) {
    step = ui.Size(tileSize.width * (1 + spacing.dx / 100), tileSize.height * (1 + spacing.dy / 100));
    period = switch (type) {
      .rectangular => step,
      .horizontalHexagonal => ui.Size(step.width, step.height * 2),
      .verticalHexagonal => ui.Size(step.width * 2, step.height),
    };
    image = _makeImage(source, density);
  }

  final double scale;
  final double density;
  final PatternTileType type;
  final ui.Offset spacing;
  final ui.Size tileSize;
  late final ui.Size step;
  late final ui.Size period;
  late final ui.Image image;

  static double cellDensity(PatternFill fill, ui.Size source, double density, double inkLength) {
    final ui.Size scaled = source * (fill.scale / 100 * density);
    bool fractional(double pixels) => (pixels - pixels.round()).abs() > 0.00001;
    if (!fractional(scaled.width * (1 + fill.spacing.dx / 100)) &&
        !fractional(scaled.height * (1 + fill.spacing.dy / 100))) {
      return density;
    }
    return math.max(density, math.min(density * 4, 4096 / inkLength));
  }

  bool matches(PatternFill fill, double density) =>
      scale == fill.scale / 100 && spacing == fill.spacing && type == fill.tileType && this.density == density;

  ui.Image _makeImage(_PatternPicture source, double density) {
    // The longer axis limits the subsampling of a cell with a very large gap.
    final double rate = math.min(density, 4096 / period.longestSide);
    final int width = math.max(1, (period.width * rate).round());
    final int height = math.max(1, (period.height * rate).round());
    final ui.Rect ink = ui.Rect.fromLTRB(
      source.ink.left * scale,
      source.ink.top * scale,
      source.ink.right * scale,
      source.ink.bottom * scale,
    );
    final ui.PictureRecorder recorder = ui.PictureRecorder();
    final ui.Canvas canvas = ui.Canvas(recorder)
      ..scale(width / period.width, height / period.height)
      ..clipRect(ui.Offset.zero & period);
    final ui.Rect pixels = ui.Rect.fromLTWH(0, 0, source.image.width.toDouble(), source.image.height.toDouble());
    final ui.Paint paint = ui.Paint()..filterQuality = .low;
    for (final ui.Offset offset in _positions(ink)) {
      canvas.drawImageRect(source.image, pixels, ink.shift(offset), paint);
    }
    final ui.Picture picture = recorder.endRecording();
    try {
      return takeOffscreenPicture(() => picture.toImageSync(width, height));
    } finally {
      picture.dispose();
    }
  }

  Iterable<ui.Offset> _positions(ui.Rect ink) sync* {
    final double extraY = type == .verticalHexagonal ? step.height / 2 : 0;
    final int firstRow = ((-ink.bottom - extraY) / step.height).floor() + 1;
    final int lastRow = ((period.height - ink.top) / step.height).ceil();
    for (int row = firstRow; row < lastRow; row++) {
      final double xStagger = type == .horizontalHexagonal && row.isOdd ? step.width / 2 : 0;
      final int firstColumn = ((-ink.right - xStagger) / step.width).floor() + 1;
      final int lastColumn = ((period.width - ink.left - xStagger) / step.width).ceil();
      for (int column = firstColumn; column < lastColumn; column++) {
        final double yStagger = type == .verticalHexagonal && column.isOdd ? extraY : 0;
        yield ui.Offset(column * step.width + xStagger, row * step.height + yStagger);
      }
    }
  }

  ui.Shader shader(ui.Offset origin, {required bool pointSamples}) {
    final Matrix4 toLayer = Matrix4.translationValues(origin.dx, origin.dy, 0)
      ..scaleByDouble(period.width / image.width, period.height / image.height, 1, 1);
    return ui.ImageShader(image, .repeated, .repeated, toLayer.storage, filterQuality: pointSamples ? .none : .low);
  }

  bool isOversampled(double pixel) =>
      image.width * pixel > 1.5 * period.width || image.height * pixel > 1.5 * period.height;

  ui.FragmentShader sampledShader(
    ui.FragmentProgram program,
    ui.Offset origin,
    ui.Rect? ink,
    double pixel, {
    required bool fine,
  }) {
    final ui.FragmentShader shader = program.fragmentShader();
    final ui.Rect bounds = ink ?? ui.Rect.largest;
    ShaderUniforms<PatternUniform>(shader)
      ..setVec2(.textureSize, image.width.toDouble(), image.height.toDouble())
      ..setVec2(.texelsPerUnit, image.width / period.width, image.height / period.height)
      ..setVec2(.origin, origin.dx, origin.dy)
      ..setVec4(.bounds, bounds.left, bounds.top, bounds.right, bounds.bottom)
      ..setFloat(.pixel, pixel)
      ..setFloat(.filterRadius, fine ? pixel / 4 : 0);
    shader.setImageSampler(0, image, filterQuality: .none);
    return shader;
  }

  void dispose() => image.dispose();
}
