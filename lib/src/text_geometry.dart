import 'dart:ui' as ui;

import 'list_markers.dart';
import 'placed_glyph.dart';
import 'text_lines.dart';
import 'text_paragraph_pool.dart';
import 'text_work_counts.dart';

/// A value kept even when working it out gave null.
final class _Computed<T> {
  const _Computed(this.value);

  final T value;
}

/// The cached geometry of the lines in one layout.
final class TextGeometry {
  /// Uses [pool]'s measuring and placing paragraphs for [lines].
  TextGeometry({required this._lines, required this._pool, required this._counts});

  final TextLines _lines;
  final TextParagraphPool _pool;
  final TextWorkCounts _counts;
  final Map<ui.TextRange, TextLineGeometry> _geometry = <ui.TextRange, TextLineGeometry>{};

  /// The geometry of the paragraphs drawn, in order.
  late final List<TextLineGeometry> drawn = List<TextLineGeometry>.unmodifiable(_lines.ranges().map(line));

  /// The geometry of [range], kept independently of all of its paints.
  TextLineGeometry line(ui.TextRange range) => _geometry.putIfAbsent(
    range,
    () => TextLineGeometry(
      range,
      _lines.starts == null ? _pool.measure : _pool.placing(range, _lines.layoutWidth),
      _counts,
    ),
  );
}

/// A line's glyph placements, decorations and paths.
final class TextLineGeometry {
  /// The [range] laid out in [paragraph] for placing glyphs.
  TextLineGeometry(this.range, this.paragraph, this._counts);

  /// The UTF-16 range laid out in the paragraph.
  final ui.TextRange range;

  /// The paragraph used to place glyphs.
  final PooledParagraph paragraph;
  final TextWorkCounts _counts;

  /// The measuring paragraph from the engine.
  ui.Paragraph get engine => paragraph.engine;

  _Computed<List<PlacedGlyph>?>? _placed;
  _Computed<List<PlacedGlyph>?>? _shown;
  _Computed<TextEllipsis?>? _ellipsis;
  List<PlacedGlyph>? _engineImages;
  final Map<List<PlacedGlyph>, List<MarkerGlyph>> _markers = Map<List<PlacedGlyph>, List<MarkerGlyph>>.identity();
  final Map<Object, List<List<ui.Offset>>> _decorationShapes = <Object, List<List<ui.Offset>>>{};
  final Map<Object, ui.Path?> _paths = <Object, ui.Path?>{};

  /// All its placed glyphs, worked out by [place] on first use; null when the font can't supply them.
  List<PlacedGlyph>? placed(List<PlacedGlyph>? Function() place) => (_placed ??= _Computed(place())).value;

  /// Whether the engine draws this line, its glyphs having no places. Read it after [placed].
  bool get usesEngine => _placed!.value == null;

  /// Its placed glyphs the ellipsis doesn't take the place of, worked out by [show] on first use.
  List<PlacedGlyph>? shown(List<PlacedGlyph>? Function() show) => (_shown ??= _Computed(show())).value;

  /// The ellipsis ending this line, worked out by [cut] on first use; null when it has none.
  TextEllipsis? ellipsis(TextEllipsis? Function() cut) => (_ellipsis ??= _Computed(cut())).value;

  /// The image glyphs placed from the engine's boxes, worked out by [place] on first use.
  List<PlacedGlyph> engineImages(List<PlacedGlyph> Function() place) => _engineImages ??= place();

  /// Its list marker's glyphs, set from [places], worked out by [mark] on first use.
  List<MarkerGlyph> markers(List<PlacedGlyph> places, List<MarkerGlyph> Function() mark) =>
      _markers.putIfAbsent(places, mark);

  /// Its decoration shapes for [key], which names the runs and decoration colors chosen, worked out by [shape] on
  /// first use.
  List<List<ui.Offset>> decorationShapes(Object key, List<List<ui.Offset>> Function() shape) =>
      _decorationShapes.putIfAbsent(key, shape);

  /// The path identified by [key], built with [outline] if needed.
  ui.Path? path(Object key, ui.Path? Function() outline) {
    if (_paths.containsKey(key)) return _paths[key];
    final ui.Path? path = outline();
    if (path != null && !_paths.values.any((ui.Path? kept) => identical(kept, path))) _counts.paths++;
    _paths[key] = path;
    return path;
  }
}
