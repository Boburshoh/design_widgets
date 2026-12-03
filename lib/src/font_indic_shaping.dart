// Follows HarfBuzz's Indic feature stages; see NOTICE.

part of 'font_shaping.dart';

typedef _IndicLookup = (int index, int mask, bool manualJoiners);

Map<String, Set<int>> _enabledFeatureLookups(
  LayoutTable table,
  List<double> coords,
  List<String> scripts,
  String? language,
  Map<String, bool> features,
  bool Function(String tag) isDefault,
) {
  final FontBytes? system = table.languageSystem(scripts, language);
  if (system == null) return <String, Set<int>>{};
  final int? required = table.requiredFeature(system);
  final Map<int, FontBytes> variations = table.featureVariations(coords);
  final Map<String, Set<int>> byTag = <String, Set<int>>{};
  for (final int feature in <int>{?required, ...table.languageFeatures(system)}) {
    final String tag = table.featureTag(feature);
    if (feature != required && !(features[tag] ?? isDefault(tag))) continue;
    (byTag[tag] ??= <int>{}).addAll(table.featureLookups(variations[feature] ?? table.feature(feature)));
  }
  return byTag;
}

extension _ShapeIndic on FontShaper {
  void _shapeIndic(
    _FontScript script,
    List<ShapingGlyph> glyphs,
    String? language,
    String key,
    Map<String, bool> features,
    int sourceEnd,
  ) {
    final _IndicPlan plan = _indicPlans.putIfAbsent((
      script,
      key,
      language,
    ), () => _IndicPlan.read(_gsub!, _coords, script.tags.first, language, features));
    assignIndicSyllables(glyphs, sourceEnd);
    plan._apply(this, glyphs, plan._before);
    final IndicScript indic = script.indicScript!;
    final int virama = _outlines.glyphOf(indic.virama);
    insertIndicDottedCircles(glyphs, _outlines.glyphOf(0x25CC));
    reorderIndicInitially(glyphs, indic, virama, (feature, forms) => plan._wouldSubstitute(this, feature, forms));
    plan._apply(this, glyphs, plan._ordered);
    reorderIndicFinally(glyphs, indic, virama);
    plan._apply(this, glyphs, plan._after);
  }
}

final class _IndicPlan {
  _IndicPlan(this._before, this._forms, this._after)
    : _ordered = <_IndicLookup>[
        for (final IndicFeature feature in _basic)
          for (final int index in _forms[feature] ?? const <int>[])
            (index, _selective.contains(feature) ? feature.mask : 0, true),
      ];

  static const List<IndicFeature> _basic = <IndicFeature>[
    .nukt,
    .akhn,
    .rphf,
    .rkrf,
    .pref,
    .blwf,
    .abvf,
    .half,
    .pstf,
    .vatu,
    .cjct,
  ];
  static const Set<String> _early = <String>{'locl', 'ccmp'};
  static const Set<String> _late = <String>{'init', 'pres', 'abvs', 'blws', 'psts', 'haln'};
  static const Set<IndicFeature> _selective = <IndicFeature>{.rphf, .pref, .blwf, .abvf, .half, .pstf};

  final List<_IndicLookup> _before;
  final Map<IndicFeature, List<int>> _forms;
  final List<_IndicLookup> _ordered, _after;
  final Map<(IndicFeature, int, int, int?), bool> _probes = <(IndicFeature, int, int, int?), bool>{};

  static _IndicPlan read(
    LayoutTable table,
    List<double> coords,
    String script,
    String? language,
    Map<String, bool> features,
  ) {
    final Map<String, Set<int>> byTag = _enabledFeatureLookups(
      table,
      coords,
      <String>[script],
      language,
      features,
      _default,
    );
    final Set<int> before = <int>{for (final String tag in _early) ...?byTag.remove(tag)};
    final Map<IndicFeature, List<int>> forms = <IndicFeature, List<int>>{
      for (final IndicFeature form in _basic) form: (byTag.remove(form.name)?.toList() ?? <int>[])..sort(),
    };
    final Set<int> initial = byTag.remove('init') ?? const <int>{};
    final Set<int> last = <int>{for (final Set<int> lookups in byTag.values) ...lookups};
    final Set<int> manual = <int>{...initial, for (final String tag in _late) ...?byTag[tag]};
    return _IndicPlan(
      <_IndicLookup>[for (final int index in before.toList()..sort()) (index, 0, false)],
      forms,
      <_IndicLookup>[
        for (final int index in <int>{...initial, ...last}.toList()..sort())
          (index, last.contains(index) ? 0 : IndicFeature.init.mask, manual.contains(index)),
      ],
    );
  }

  static bool _default(String tag) =>
      tag != 'liga' && FontShaper._features.contains(tag) ||
      _late.contains(tag) ||
      _basic.any((IndicFeature feature) => feature.name == tag);

  void _apply(FontShaper shaper, List<ShapingGlyph> glyphs, List<_IndicLookup> steps) {
    for (final (int index, int mask, bool manual) in steps) {
      shaper._apply(
        shaper._gsub!.lookup(index).substitution,
        glyphs,
        _LookupMatch(mask: mask, maskInput: true, automaticJoiners: !manual),
      );
    }
  }

  bool _wouldSubstitute(FontShaper shaper, IndicFeature feature, List<int> glyphs) {
    final List<int>? lookups = _forms[feature];
    if (lookups == null || lookups.isEmpty) return false;
    final (IndicFeature, int, int, int?) key = (feature, glyphs[0], glyphs[1], glyphs.length == 3 ? glyphs[2] : null);
    return _probes.putIfAbsent(key, () {
      final int prior = shaper._lookupApplications;
      try {
        return lookups.any((int index) => _usesSequence(shaper, index, glyphs));
      } finally {
        shaper._lookupApplications = prior;
      }
    });
  }

  static bool _usesSequence(FontShaper shaper, int index, List<int> glyphs) {
    final SubstitutionLookup lookup = shaper._gsub!.lookup(index).substitution;
    if (shaper._skips(lookup.flag, glyphs.first)) return false;
    final List<ShapingGlyph> sequence = <ShapingGlyph>[
      for (final (int at, int glyph) in glyphs.indexed) ShapingGlyph(glyph, at),
    ];
    final int? end = shaper._applyAt(lookup, sequence, 0, const _LookupMatch(automaticJoiners: false));
    return end != null &&
        end >= sequence.length &&
        !listEquals(glyphs, sequence.map((ShapingGlyph item) => item.glyph).toList());
  }
}
