import 'dart:math' as math;

import 'package:flutter/foundation.dart' show immutable, listEquals;

import 'dart_literal.dart';
import 'fill.dart';
import 'hex_color.dart';
import 'stroke_width_profile.dart';

/// Where the stroke band sits relative to the shape's edge.
enum StrokePosition {
  /// Straddles the edge, half on each side.
  center,

  /// Entirely inside the edge.
  inside,

  /// Entirely outside the edge.
  outside,
}

/// How a stroke position affects the bounds of its band.
extension StrokePositionRendering on StrokePosition {
  /// How far a band [weight] wide reaches past the edge.
  double outset(double weight) => switch (this) {
    .center => weight / 2,
    .inside => 0,
    .outside => weight,
  };
}

/// The ends of a stroke's dashes.
enum DashCap {
  /// Cut square at the dash's end.
  none,

  /// Squared off half the stroke's width past it.
  square,

  /// Rounded, half the stroke's width past it.
  round,
}

/// How a stroke turns a sharp corner.
enum LineJoin {
  /// Its edges carried on to meet in a point, unless that's past the miter angle.
  miter,

  /// Cut straight across.
  bevel,

  /// Rounded.
  round,
}

/// A band painted along a shape's edge: [fill]'s layers, [weight] wide (or [sides]' weights), at [position], drawn
/// as [settings] say.
///
/// [Stroke.color] makes the common stroke of one color with the basic settings' defaults.
@immutable
final class Stroke {
  /// A stroke painted with the layers of [fill], topmost first.
  const Stroke({
    required List<Fill> this._fill,
    required this.position,
    this.weight = 1,
    this.sides,
    this.settings = const StrokeSettings.basic(),
  }) : _color = null,
       assert(weight >= 0, 'weight must be >= 0');

  /// A stroke of one [color] (its opacity included), solid, mitered and of one width.
  const Stroke.color(HexColor color, {required this.position, this.weight = 1, this.sides})
    : _fill = null,
      _color = color,
      settings = const StrokeSettings.basic(),
      assert(weight >= 0, 'weight must be >= 0');

  final List<Fill>? _fill;
  final HexColor? _color;

  /// The paint layers, topmost first.
  List<Fill> get fill => _fill ?? <Fill>[SolidFill(_color!)];

  /// Where the band sits relative to the edge.
  final StrokePosition position;

  /// The band's width, in logical pixels.
  final double weight;

  /// Each side's own weight; null for [weight] all round. Only a shape's sides: a text's stroke takes [weight].
  final StrokeSides? sides;

  /// How the band is drawn: exactly one of [BasicStrokeSettings], [DynamicStrokeSettings] or
  /// [BrushStrokeSettings].
  final StrokeSettings settings;

  /// This stroke with the given fields changed. Include [StrokeField.sides] in [clear] to use [weight] all round.
  Stroke copyWith({
    List<Fill>? fill,
    StrokePosition? position,
    double? weight,
    StrokeSides? sides,
    StrokeSettings? settings,
    Set<StrokeField> clear = const {},
  }) => Stroke(
    fill: fill ?? this.fill,
    position: position ?? this.position,
    weight: weight ?? this.weight,
    sides: clear.contains(StrokeField.sides) ? null : sides ?? this.sides,
    settings: settings ?? this.settings,
  );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Stroke &&
          listEquals(other.fill, fill) &&
          other.position == position &&
          other.weight == weight &&
          other.sides == sides &&
          other.settings == settings;

  @override
  int get hashCode => Object.hash(Object.hashAll(fill), position, weight, sides, settings);

  @override
  String toString() => dartConstructor(
    'Stroke',
    named: <String, Object?>{
      'fill': fill,
      'position': position,
      if (weight != 1) 'weight': weight,
      'sides': sides,
      if (settings != const StrokeSettings.basic()) 'settings': settings,
    },
  );
}

/// Fields that [Stroke.copyWith] can clear.
enum StrokeField {
  /// The per-side weights.
  sides,
}

/// How a stroke's band is drawn: exactly one of [StrokeSettings.basic], [StrokeSettings.dynamic] or
/// [StrokeSettings.brush].
@immutable
sealed class StrokeSettings {
  const StrokeSettings();

  /// A band of one style: solid or dashed, its corners joined, its width uniform or following a profile.
  const factory StrokeSettings.basic({
    StrokeStyle style,
    DashCap dashCap,
    LineJoin join,
    double miterAngle,
    StrokeWidthProfile widthProfile,
  }) = BasicStrokeSettings;

  /// A hand-drawn wavy band. Not drawn yet: a stroke with these is drawn with the basic settings' defaults.
  const factory StrokeSettings.dynamic({double frequency, double wiggle, double smoothen}) = DynamicStrokeSettings;

  /// A band drawn with a brush's artwork. Not drawn yet: a stroke with these is drawn with the basic settings'
  /// defaults.
  const factory StrokeSettings.brush({
    required StrokeBrush brush,
    BrushDirection direction,
    double? gap,
    double? wiggle,
    double? sizeJitter,
    double? angularJitter,
    double? rotation,
    StrokeWidthProfile widthProfile,
  }) = BrushStrokeSettings;
}

/// A band of one style: solid or dashed, its corners joined, its width uniform or following a profile.
final class BasicStrokeSettings extends StrokeSettings {
  /// Creates basic settings; the defaults are a solid, mitered band of uniform width.
  const BasicStrokeSettings({
    this.style = const StrokeStyle.solid(),
    this.dashCap = .none,
    this.join = .miter,
    this.miterAngle = defaultMiterAngle,
    this.widthProfile = .uniform,
  }) : assert(miterAngle > 0 && miterAngle <= maxMiterAngle, 'miterAngle must be over 0° and at most $maxMiterAngle°');

  /// The widest miter angle, in degrees: every corner pointed.
  static const double maxMiterAngle = 180;

  /// The miter angle of a miter limit of 4, shown rounded as 28.96°.
  static const double defaultMiterAngle = 28.955024371859846;

  /// Solid or dashed.
  final StrokeStyle style;

  /// The ends of each dash.
  final DashCap dashCap;

  /// How the band turns the outline's sharp corners.
  final LineJoin join;

  /// The sharpest corner a miter join still draws pointed, in degrees: a sharper one is beveled.
  final double miterAngle;

  /// How the band's width varies along the outline. A dashed stroke's is ignored.
  final StrokeWidthProfile widthProfile;

  /// How far a mitered corner may reach, in stroke widths, before it's beveled: 1 / sin([miterAngle] / 2).
  double get miterLimit => 1 / math.sin(miterAngle * math.pi / 360);

  /// These settings with the given fields changed.
  BasicStrokeSettings copyWith({
    StrokeStyle? style,
    DashCap? dashCap,
    LineJoin? join,
    double? miterAngle,
    StrokeWidthProfile? widthProfile,
  }) => BasicStrokeSettings(
    style: style ?? this.style,
    dashCap: dashCap ?? this.dashCap,
    join: join ?? this.join,
    miterAngle: miterAngle ?? this.miterAngle,
    widthProfile: widthProfile ?? this.widthProfile,
  );

  @override
  bool operator ==(Object other) =>
      other is BasicStrokeSettings &&
      other.style == style &&
      other.dashCap == dashCap &&
      other.join == join &&
      other.miterAngle == miterAngle &&
      other.widthProfile == widthProfile;

  @override
  int get hashCode => Object.hash(style, dashCap, join, miterAngle, widthProfile);

  @override
  String toString() => dartConstructor(
    'StrokeSettings.basic',
    named: <String, Object?>{
      if (style != const StrokeStyle.solid()) 'style': style,
      if (dashCap != .none) 'dashCap': dashCap,
      if (join != .miter) 'join': join,
      if (miterAngle != defaultMiterAngle) 'miterAngle': miterAngle,
      if (widthProfile != StrokeWidthProfile.uniform) 'widthProfile': widthProfile,
    },
  );
}

/// A hand-drawn wavy band. Not drawn yet: a stroke with these is drawn with the basic settings' defaults.
final class DynamicStrokeSettings extends StrokeSettings {
  /// Creates dynamic settings, each in percent.
  const DynamicStrokeSettings({this.frequency = 75, this.wiggle = 30, this.smoothen = 50})
    : assert(frequency >= minFrequency && frequency <= maxFrequency, 'frequency must be $minFrequency–$maxFrequency%'),
      assert(wiggle >= 0 && wiggle <= maxWiggle, 'wiggle must be 0–$maxWiggle%'),
      assert(smoothen >= 0 && smoothen <= maxSmoothen, 'smoothen must be 0–$maxSmoothen%');

  /// The least frequency, a percent.
  static const double minFrequency = 1;

  /// The most frequency, a percent.
  static const double maxFrequency = 2000;

  /// The most wiggle, a percent.
  static const double maxWiggle = 100;

  /// The most smoothing, a percent.
  static const double maxSmoothen = 100;

  /// How often the band waves, in percent.
  final double frequency;

  /// How far the band strays from the edge, in percent.
  final double wiggle;

  /// How much its waves are smoothed, in percent.
  final double smoothen;

  /// These settings with the given fields changed.
  DynamicStrokeSettings copyWith({double? frequency, double? wiggle, double? smoothen}) => DynamicStrokeSettings(
    frequency: frequency ?? this.frequency,
    wiggle: wiggle ?? this.wiggle,
    smoothen: smoothen ?? this.smoothen,
  );

  @override
  bool operator ==(Object other) =>
      other is DynamicStrokeSettings &&
      other.frequency == frequency &&
      other.wiggle == wiggle &&
      other.smoothen == smoothen;

  @override
  int get hashCode => Object.hash(frequency, wiggle, smoothen);

  @override
  String toString() {
    const DynamicStrokeSettings defaults = DynamicStrokeSettings();
    return dartConstructor(
      'StrokeSettings.dynamic',
      named: <String, Object?>{
        if (frequency != defaults.frequency) 'frequency': frequency,
        if (wiggle != defaults.wiggle) 'wiggle': wiggle,
        if (smoothen != defaults.smoothen) 'smoothen': smoothen,
      },
    );
  }
}

/// A band drawn with a brush's artwork. Not drawn yet: a stroke with these is drawn with the basic settings' defaults.
///
/// A [StrokeBrushType.stretch] brush runs in [direction]; a [StrokeBrushType.scatter] brush's copies are laid by
/// [gap], [wiggle], [sizeJitter], [angularJitter] and [rotation], each null for the brush's own.
final class BrushStrokeSettings extends StrokeSettings {
  /// Creates brush settings.
  const BrushStrokeSettings({
    required this.brush,
    this.direction = .forward,
    this.gap,
    this.wiggle,
    this.sizeJitter,
    this.angularJitter,
    this.rotation,
    this.widthProfile = .uniform,
  }) : assert(gap == null || gap >= minGap, 'gap must be at least $minGap%'),
       assert(wiggle == null || wiggle >= 0, 'wiggle must be >= 0%'),
       assert(
         sizeJitter == null || (sizeJitter >= 0 && sizeJitter <= maxSizeJitter),
         'sizeJitter must be 0–$maxSizeJitter%',
       ),
       assert(
         angularJitter == null || angularJitter <= maxAngularJitter,
         'angularJitter must be at most $maxAngularJitter°',
       ),
       assert(
         rotation == null || (rotation >= -maxRotation && rotation <= maxRotation),
         'rotation must be −$maxRotation–$maxRotation°',
       );

  /// The least space between a scatter brush's copies, a percent of a copy's size.
  static const double minGap = 25;

  /// The most a scatter brush's copies vary in size, a percent.
  static const double maxSizeJitter = 300;

  /// The most a scatter brush's copies vary in angle, in degrees.
  static const double maxAngularJitter = 180;

  /// The most each of a scatter brush's copies is turned, either way, in degrees.
  static const double maxRotation = 180;

  /// The brush.
  final StrokeBrush brush;

  /// Which way a stretch brush's artwork runs along the outline.
  final BrushDirection direction;

  /// The space between a scatter brush's copies, in percent of a copy's size; null for [StrokeBrush.gap].
  final double? gap;

  /// How far a scatter brush's copies stray from the outline, in percent; null for [StrokeBrush.wiggle].
  final double? wiggle;

  /// How much a scatter brush's copies vary in size, in percent; null for [StrokeBrush.sizeJitter].
  final double? sizeJitter;

  /// How far a scatter brush's copies vary in angle, in degrees; null for [StrokeBrush.angularJitter].
  final double? angularJitter;

  /// How far each of a scatter brush's copies is turned, in degrees; null for [StrokeBrush.rotation].
  final double? rotation;

  /// How the band's width varies along the outline.
  final StrokeWidthProfile widthProfile;

  /// These settings with the given fields changed. Fields in [clear] return to the brush's own settings.
  BrushStrokeSettings copyWith({
    StrokeBrush? brush,
    BrushDirection? direction,
    double? gap,
    double? wiggle,
    double? sizeJitter,
    double? angularJitter,
    double? rotation,
    StrokeWidthProfile? widthProfile,
    Set<BrushStrokeSettingsField> clear = const {},
  }) => BrushStrokeSettings(
    brush: brush ?? this.brush,
    direction: direction ?? this.direction,
    gap: clear.contains(BrushStrokeSettingsField.gap) ? null : gap ?? this.gap,
    wiggle: clear.contains(BrushStrokeSettingsField.wiggle) ? null : wiggle ?? this.wiggle,
    sizeJitter: clear.contains(BrushStrokeSettingsField.sizeJitter) ? null : sizeJitter ?? this.sizeJitter,
    angularJitter: clear.contains(BrushStrokeSettingsField.angularJitter) ? null : angularJitter ?? this.angularJitter,
    rotation: clear.contains(BrushStrokeSettingsField.rotation) ? null : rotation ?? this.rotation,
    widthProfile: widthProfile ?? this.widthProfile,
  );

  @override
  bool operator ==(Object other) =>
      other is BrushStrokeSettings &&
      other.brush == brush &&
      other.direction == direction &&
      other.gap == gap &&
      other.wiggle == wiggle &&
      other.sizeJitter == sizeJitter &&
      other.angularJitter == angularJitter &&
      other.rotation == rotation &&
      other.widthProfile == widthProfile;

  @override
  int get hashCode => Object.hash(brush, direction, gap, wiggle, sizeJitter, angularJitter, rotation, widthProfile);

  @override
  String toString() => dartConstructor(
    'StrokeSettings.brush',
    named: <String, Object?>{
      'brush': brush,
      if (direction != .forward) 'direction': direction,
      'gap': gap,
      'wiggle': wiggle,
      'sizeJitter': sizeJitter,
      'angularJitter': angularJitter,
      'rotation': rotation,
      if (widthProfile != StrokeWidthProfile.uniform) 'widthProfile': widthProfile,
    },
  );
}

/// A basic stroke's style: [StrokeStyle.solid], [StrokeStyle.dashed] or [StrokeStyle.custom].
@immutable
sealed class StrokeStyle {
  const StrokeStyle();

  /// One unbroken band.
  const factory StrokeStyle.solid() = SolidStrokeStyle;

  /// Dashes [dash] long, [gap] apart; the gap is the dash's length unless set.
  const factory StrokeStyle.dashed({double dash, double? gap}) = DashedStrokeStyle;

  /// Dash and gap lengths in turn, with nonpositive elements removed for drawing.
  ///
  /// The remaining elements alternate dash and gap across repeats, including an odd count. Each piece fits a
  /// whole number of their summed lengths. An empty result is solid.
  const factory StrokeStyle.custom(List<double> dashes) = CustomStrokeStyle;

  /// The dash and gap lengths in turn; empty for a solid band.
  ///
  /// Each side and each corner of a shape's outline takes a whole number of the pattern, stretched to fit, with a
  /// dash centered on each of its ends; a text's outline, each of its glyphs' curves and lines.
  List<double> get dashes;
}

/// One unbroken band.
final class SolidStrokeStyle extends StrokeStyle {
  /// Creates the solid style.
  const SolidStrokeStyle();

  @override
  List<double> get dashes => const <double>[];

  @override
  bool operator ==(Object other) => other is SolidStrokeStyle;

  @override
  int get hashCode => (SolidStrokeStyle).hashCode;

  @override
  String toString() => 'StrokeStyle.solid()';
}

/// Dashes [dash] long, [gap] apart.
final class DashedStrokeStyle extends StrokeStyle {
  /// Dashes [dash] long, [gap] apart; the gap is the dash's length unless set.
  const DashedStrokeStyle({this.dash = 8, double? gap})
    : gap = gap ?? dash,
      assert(dash >= 0 && (gap ?? 0) >= 0, 'dash and gap must be >= 0');

  /// Each dash's length, in logical pixels.
  final double dash;

  /// The length between dashes, in logical pixels.
  final double gap;

  /// This pattern with the dash length, gap length, or both changed.
  DashedStrokeStyle copyWith({double? dash, double? gap}) =>
      DashedStrokeStyle(dash: dash ?? this.dash, gap: gap ?? this.gap);

  @override
  List<double> get dashes => <double>[dash, gap];

  @override
  bool operator ==(Object other) => other is DashedStrokeStyle && other.dash == dash && other.gap == gap;

  @override
  int get hashCode => Object.hash(dash, gap);

  @override
  String toString() => dartConstructor(
    'StrokeStyle.dashed',
    named: <String, Object?>{if (dash != const DashedStrokeStyle().dash) 'dash': dash, if (gap != dash) 'gap': gap},
  );
}

/// Dash and gap lengths in turn, as many as [dashes] lists.
final class CustomStrokeStyle extends StrokeStyle {
  /// Creates a custom pattern, retaining its elements as given.
  const CustomStrokeStyle(this.dashes);

  @override
  final List<double> dashes;

  /// This pattern with the given dash and gap lengths.
  CustomStrokeStyle copyWith({List<double>? dashes}) => CustomStrokeStyle(dashes ?? this.dashes);

  @override
  bool operator ==(Object other) => other is CustomStrokeStyle && listEquals(other.dashes, dashes);

  @override
  int get hashCode => Object.hashAll(dashes);

  @override
  String toString() => dartConstructor('StrokeStyle.custom', positional: <Object?>[dashes]);
}

/// Fields that [BrushStrokeSettings.copyWith] can clear.
enum BrushStrokeSettingsField {
  /// The space between copies.
  gap,

  /// How much copies stray from the outline.
  wiggle,

  /// How much copies vary in size.
  sizeJitter,

  /// How much copies vary in angle.
  angularJitter,

  /// How far the copies are turned.
  rotation,
}

/// Which way a stretched brush's artwork runs along the outline.
enum BrushDirection {
  /// From the outline's start to its end.
  forward,

  /// From the outline's end back to its start.
  backward,
}

/// How a brush lays its artwork along the outline.
enum StrokeBrushType {
  /// One copy stretched along the whole outline.
  stretch,

  /// Copies scattered along the outline.
  scatter,
}

/// A brush whose artwork a [BrushStrokeSettings] stroke is drawn with: 15 stretch brushes, then 10 scatter brushes
/// with their own gap, wiggle, size jitter, angular jitter and rotation.
enum StrokeBrush {
  /// The Heist brush, stretched.
  heist.stretch('Heist'),

  /// The Blockbuster brush, stretched.
  blockbuster.stretch('Blockbuster'),

  /// The Grindhouse brush, stretched.
  grindhouse.stretch('Grindhouse'),

  /// The Biopic brush, stretched.
  biopic.stretch('Biopic'),

  /// The Spaghetti Western brush, stretched.
  spaghettiWestern.stretch('Spaghetti Western'),

  /// The Slasher brush, stretched.
  slasher.stretch('Slasher'),

  /// The Hardboiled brush, stretched.
  hardboiled.stretch('Hardboiled'),

  /// The Vérité brush, stretched.
  verite.stretch('Vérité'),

  /// The Epic brush, stretched.
  epic.stretch('Epic'),

  /// The Screwball brush, stretched.
  screwball.stretch('Screwball'),

  /// The Rom-com brush, stretched.
  romCom.stretch('Rom-com'),

  /// The Noir brush, stretched.
  noir.stretch('Noir'),

  /// The Propaganda brush, stretched.
  propaganda.stretch('Propaganda'),

  /// The Melodrama brush, stretched.
  melodrama.stretch('Melodrama'),

  /// The New Wave brush, stretched.
  newWave.stretch('New Wave'),

  /// The Bubblegum brush, scattered.
  bubblegum.scatter('Bubblegum', gap: 25, wiggle: 0, sizeJitter: 0, angularJitter: 95, rotation: 45),

  /// The Witch house brush, scattered.
  witchHouse.scatter('Witch house', gap: 39, wiggle: 0, sizeJitter: 0, angularJitter: 61, rotation: 179),

  /// The Shoegaze brush, scattered.
  shoegaze.scatter('Shoegaze', gap: 37, wiggle: 0, sizeJitter: 11, angularJitter: 180, rotation: 0),

  /// The Honky-tonk brush, scattered.
  honkyTonk.scatter('Honky-tonk', gap: 28, wiggle: 0, sizeJitter: 25, angularJitter: 180, rotation: 0),

  /// The Screamo brush, scattered.
  screamo.scatter('Screamo', gap: 45, wiggle: 0, sizeJitter: 0, angularJitter: 180, rotation: 179),

  /// The Drone brush, scattered.
  drone.scatter('Drone', gap: 51, wiggle: 6, sizeJitter: 65, angularJitter: 180, rotation: 0),

  /// The Doo-wop brush, scattered.
  dooWop.scatter('Doo-wop', gap: 31, wiggle: 0, sizeJitter: 0, angularJitter: 180, rotation: 0),

  /// The Spoken word brush, scattered.
  spokenWord.scatter('Spoken word', gap: 25, wiggle: 0, sizeJitter: 0, angularJitter: 30, rotation: 0),

  /// The Vaporwave brush, scattered.
  vaporwave.scatter('Vaporwave', gap: 25, wiggle: 0, sizeJitter: 30, angularJitter: 180, rotation: 0),

  /// The Oi! brush, scattered.
  oi.scatter('Oi!', gap: 25, wiggle: 0, sizeJitter: 0, angularJitter: 95, rotation: 45);

  const StrokeBrush.stretch(this.label)
    : type = .stretch,
      gap = null,
      wiggle = null,
      sizeJitter = null,
      angularJitter = null,
      rotation = null;

  const StrokeBrush.scatter(
    this.label, {
    required double this.gap,
    required double this.wiggle,
    required double this.sizeJitter,
    required double this.angularJitter,
    required double this.rotation,
  }) : type = .scatter;

  /// The brush's name as shown.
  final String label;

  /// Whether it stretches its artwork or scatters copies.
  final StrokeBrushType type;

  /// A scatter brush's own space between copies, in percent of a copy's size; null for a stretch brush.
  final double? gap;

  /// A scatter brush's own wiggle, in percent; null for a stretch brush.
  final double? wiggle;

  /// A scatter brush's own size jitter, in percent; null for a stretch brush.
  final double? sizeJitter;

  /// A scatter brush's own angular jitter, in degrees; null for a stretch brush.
  final double? angularJitter;

  /// A scatter brush's own rotation, in degrees; null for a stretch brush.
  final double? rotation;
}

/// A stroke's weight on each side of a shape: every side alike ([StrokeSides.all]), one side alone (such as
/// `StrokeSides(top: 4)`, the others 0), or each its own.
@immutable
final class StrokeSides {
  /// Each side's weight; a side left out is 0.
  const StrokeSides({this.top = 0, this.right = 0, this.bottom = 0, this.left = 0})
    : assert(top >= 0 && right >= 0 && bottom >= 0 && left >= 0, 'weights must be >= 0');

  /// [weight] on every side.
  const StrokeSides.all(double weight) : this(top: weight, right: weight, bottom: weight, left: weight);

  /// The top side's weight.
  final double top;

  /// The right side's weight.
  final double right;

  /// The bottom side's weight.
  final double bottom;

  /// The left side's weight.
  final double left;

  /// These weights with the given sides changed.
  StrokeSides copyWith({double? top, double? right, double? bottom, double? left}) => StrokeSides(
    top: top ?? this.top,
    right: right ?? this.right,
    bottom: bottom ?? this.bottom,
    left: left ?? this.left,
  );

  @override
  bool operator ==(Object other) =>
      other is StrokeSides && other.top == top && other.right == right && other.bottom == bottom && other.left == left;

  @override
  int get hashCode => Object.hash(top, right, bottom, left);

  @override
  String toString() => dartConstructor(
    'StrokeSides',
    named: <String, Object?>{
      if (top != 0) 'top': top,
      if (right != 0) 'right': right,
      if (bottom != 0) 'bottom': bottom,
      if (left != 0) 'left': left,
    },
  );
}

/// Reads a stroke's side weights for painting.
extension StrokeSidesRendering on StrokeSides {
  /// The largest side's weight.
  double get max => math.max(math.max(top, right), math.max(bottom, left));

  /// Whether every side is the same.
  bool get even => top == right && right == bottom && bottom == left;

  /// Whether any side is [test].
  bool any(bool Function(double weight) test) => test(top) || test(right) || test(bottom) || test(left);
}

/// The dash pattern a stroke draws.
extension BasicStrokeSettingsRendering on BasicStrokeSettings {
  /// The dash and gap lengths in turn; empty for a solid band.
  List<double> get dashes => style.dashes;
}
