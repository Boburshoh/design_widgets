import 'dart:ui' as ui;

/// Draws on [canvas], in a layer's own coordinates, what its frame draws below it: everything drawn before it.
typedef BackdropPainter = void Function(ui.Canvas canvas);
