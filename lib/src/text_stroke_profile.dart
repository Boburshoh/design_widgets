import 'dart:ui';

import 'stroke.dart';
import 'stroke_dashes.dart' show ProfileContour;
import 'stroke_profile_band.dart';

/// The stroke band around [glyphs]. Each glyph's first contour follows the width profile; its later contours keep
/// the uniform width. Their original starts and directions are retained. The [decorations] are closed polygons,
/// profiled clockwise from their first point. Overlapping bands are united.
Path profiledGlyphs(
  Iterable<Iterable<ProfileContour>> glyphs,
  Stroke stroke, {
  Iterable<List<Offset>> decorations = const <List<Offset>>[],
}) {
  Path? band;
  for (final Iterable<ProfileContour> glyph in glyphs) {
    final Path own = profiledContours(glyph, stroke, firstOnly: true);
    band = uniteProfileBands(band, own);
  }
  for (final List<Offset> polygon in decorations) {
    if (polygon.isEmpty) continue;
    double area = 0;
    for (int i = 0; i < polygon.length; i++) {
      final Offset p = polygon[i], q = polygon[(i + 1) % polygon.length];
      area += p.dx * q.dy - q.dx * p.dy;
    }
    final List<Offset> clockwise = area < 0 ? <Offset>[polygon.first, ...polygon.skip(1).toList().reversed] : polygon;
    band = uniteProfileBands(
      band,
      profiledContours(
        <ProfileContour>[(points: clockwise, curved: List<bool>.filled(clockwise.length, false), closed: true)],
        stroke,
        firstOnly: true,
      ),
    );
  }
  return band ?? Path();
}
