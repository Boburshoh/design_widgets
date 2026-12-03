import 'dart:math' as math;
import 'dart:ui' as ui;

import 'font_registry.dart';

/// The side of an image glyph's cached bitmap, in pixels.
const int emojiBitmapSide = 160;

/// The alpha gain that makes coverage of 1/127 or higher opaque in a silhouette.
const double _silhouetteAlphaGain = 127;

// Retains image-glyph colors while multiplying alpha to harden the silhouette used by masks and shadows.
const List<double> _hardenImageAlpha = <double>[
  1,
  0,
  0,
  0,
  0,
  0,
  1,
  0,
  0,
  0,
  0,
  0,
  1,
  0,
  0,
  0,
  0,
  0,
  _silhouetteAlphaGain,
  0,
];

/// Rasterizes an image glyph from [fonts], hardening its coverage when [hard] is set.
ui.Image rasterizeEmoji(FontRegistry fonts, String text, {required bool hard}) {
  final ui.ParagraphBuilder builder = ui.ParagraphBuilder(ui.ParagraphStyle())
    ..pushStyle(ui.TextStyle(fontFamily: fonts.flutterEmojiFamily, fontSize: emojiBitmapSide.toDouble()))
    ..addText(text);
  final ui.Paragraph paragraph = builder.build()..layout(const ui.ParagraphConstraints(width: double.infinity));
  final ui.PictureRecorder recorder = ui.PictureRecorder();
  final ui.Canvas bitmap = ui.Canvas(recorder);
  if (hard) {
    bitmap.saveLayer(
      ui.Rect.fromLTWH(0, 0, emojiBitmapSide.toDouble(), emojiBitmapSide.toDouble()),
      ui.Paint()..colorFilter = const ui.ColorFilter.matrix(_hardenImageAlpha),
    );
  }
  // The original Apple artwork uses a top-aligned em crop of its taller line box.
  if (fonts.emojiFamily != defaultEmojiFamily) _fitLineBox(bitmap, paragraph, text.length);
  bitmap.drawParagraph(paragraph, ui.Offset.zero);
  if (hard) bitmap.restore();
  final ui.Picture picture = recorder.endRecording();
  final ui.Image bitmapImage = picture.toImageSync(emojiBitmapSide, emojiBitmapSide);
  picture.dispose();
  paragraph.dispose();
  return bitmapImage;
}

void _fitLineBox(ui.Canvas bitmap, ui.Paragraph paragraph, int length) {
  final List<ui.TextBox> boxes = paragraph.getBoxesForRange(0, length, boxHeightStyle: ui.BoxHeightStyle.max);
  if (boxes.isEmpty) return;
  ui.Rect box = boxes.first.toRect();
  for (final ui.TextBox part in boxes.skip(1)) {
    box = box.expandToInclude(part.toRect());
  }
  if (box.isEmpty) return;
  final double side = emojiBitmapSide.toDouble();
  final double scale = side / math.max(box.width, box.height);
  bitmap.translate(side / 2 - box.center.dx * scale, side / 2 - box.center.dy * scale);
  bitmap.scale(scale);
}
