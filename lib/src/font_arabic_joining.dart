part of 'font_shaping.dart';

enum _JoiningType {
  none(),
  right(previous: true),
  left(next: true),
  dual(previous: true, next: true),
  causing(previous: true, next: true),
  transparent();

  const _JoiningType({this.previous = false, this.next = false});

  /// Joins the character before this one in logical order.
  final bool previous;

  /// Joins the character after this one in logical order.
  final bool next;
}

enum _ArabicForm {
  isol,
  fina,
  medi,
  init;

  int get mask => 1 << index;
}

typedef _JoiningRange = (int first, int last, _JoiningType type, String group);

/// Joining types and groups for Arabic letters and joining controls, from Unicode 17.0 ArabicShaping.txt.
const List<_JoiningRange> _arabicJoining = <_JoiningRange>[
  (0x0600, 0x0605, .none, ''),
  (0x0608, 0x0608, .none, ''),
  (0x060B, 0x060B, .none, ''),
  (0x0620, 0x0620, .dual, 'Kashmiri Yeh'),
  (0x0621, 0x0621, .none, ''),
  (0x0622, 0x0623, .right, 'Alef'),
  (0x0624, 0x0624, .right, 'Waw'),
  (0x0625, 0x0625, .right, 'Alef'),
  (0x0626, 0x0626, .dual, 'Yeh'),
  (0x0627, 0x0627, .right, 'Alef'),
  (0x0628, 0x0628, .dual, 'Beh'),
  (0x0629, 0x0629, .right, 'Teh Marbuta'),
  (0x062A, 0x062B, .dual, 'Beh'),
  (0x062C, 0x062E, .dual, 'Hah'),
  (0x062F, 0x0630, .right, 'Dal'),
  (0x0631, 0x0632, .right, 'Reh'),
  (0x0633, 0x0634, .dual, 'Seen'),
  (0x0635, 0x0636, .dual, 'Sad'),
  (0x0637, 0x0638, .dual, 'Tah'),
  (0x0639, 0x063A, .dual, 'Ain'),
  (0x063B, 0x063C, .dual, 'Gaf'),
  (0x063D, 0x063F, .dual, 'Farsi Yeh'),
  (0x0640, 0x0640, .causing, ''),
  (0x0641, 0x0641, .dual, 'Feh'),
  (0x0642, 0x0642, .dual, 'Qaf'),
  (0x0643, 0x0643, .dual, 'Kaf'),
  (0x0644, 0x0644, .dual, 'Lam'),
  (0x0645, 0x0645, .dual, 'Meem'),
  (0x0646, 0x0646, .dual, 'Noon'),
  (0x0647, 0x0647, .dual, 'Heh'),
  (0x0648, 0x0648, .right, 'Waw'),
  (0x0649, 0x064A, .dual, 'Yeh'),
  (0x066E, 0x066E, .dual, 'Beh'),
  (0x066F, 0x066F, .dual, 'Qaf'),
  (0x0671, 0x0673, .right, 'Alef'),
  (0x0674, 0x0674, .none, ''),
  (0x0675, 0x0675, .right, 'Alef'),
  (0x0676, 0x0677, .right, 'Waw'),
  (0x0678, 0x0678, .dual, 'Yeh'),
  (0x0679, 0x0680, .dual, 'Beh'),
  (0x0681, 0x0687, .dual, 'Hah'),
  (0x0688, 0x0690, .right, 'Dal'),
  (0x0691, 0x0699, .right, 'Reh'),
  (0x069A, 0x069C, .dual, 'Seen'),
  (0x069D, 0x069E, .dual, 'Sad'),
  (0x069F, 0x069F, .dual, 'Tah'),
  (0x06A0, 0x06A0, .dual, 'Ain'),
  (0x06A1, 0x06A6, .dual, 'Feh'),
  (0x06A7, 0x06A8, .dual, 'Qaf'),
  (0x06A9, 0x06A9, .dual, 'Gaf'),
  (0x06AA, 0x06AA, .dual, 'Swash Kaf'),
  (0x06AB, 0x06AB, .dual, 'Gaf'),
  (0x06AC, 0x06AE, .dual, 'Kaf'),
  (0x06AF, 0x06B4, .dual, 'Gaf'),
  (0x06B5, 0x06B8, .dual, 'Lam'),
  (0x06B9, 0x06BC, .dual, 'Noon'),
  (0x06BD, 0x06BD, .dual, 'Nya'),
  (0x06BE, 0x06BE, .dual, 'Knotted Heh'),
  (0x06BF, 0x06BF, .dual, 'Hah'),
  (0x06C0, 0x06C0, .right, 'Teh Marbuta'),
  (0x06C1, 0x06C2, .dual, 'Heh Goal'),
  (0x06C3, 0x06C3, .right, 'Teh Marbuta Goal'),
  (0x06C4, 0x06CB, .right, 'Waw'),
  (0x06CC, 0x06CC, .dual, 'Farsi Yeh'),
  (0x06CD, 0x06CD, .right, 'Yeh With Tail'),
  (0x06CE, 0x06CE, .dual, 'Farsi Yeh'),
  (0x06CF, 0x06CF, .right, 'Waw'),
  (0x06D0, 0x06D1, .dual, 'Yeh'),
  (0x06D2, 0x06D3, .right, 'Yeh Barree'),
  (0x06D5, 0x06D5, .right, 'Teh Marbuta'),
  (0x06DD, 0x06DD, .none, ''),
  (0x06EE, 0x06EE, .right, 'Dal'),
  (0x06EF, 0x06EF, .right, 'Reh'),
  (0x06FA, 0x06FA, .dual, 'Seen'),
  (0x06FB, 0x06FB, .dual, 'Sad'),
  (0x06FC, 0x06FC, .dual, 'Ain'),
  (0x06FF, 0x06FF, .dual, 'Knotted Heh'),
  (0x0750, 0x0756, .dual, 'Beh'),
  (0x0757, 0x0758, .dual, 'Hah'),
  (0x0759, 0x075A, .right, 'Dal'),
  (0x075B, 0x075B, .right, 'Reh'),
  (0x075C, 0x075C, .dual, 'Seen'),
  (0x075D, 0x075F, .dual, 'Ain'),
  (0x0760, 0x0761, .dual, 'Feh'),
  (0x0762, 0x0764, .dual, 'Gaf'),
  (0x0765, 0x0766, .dual, 'Meem'),
  (0x0767, 0x0769, .dual, 'Noon'),
  (0x076A, 0x076A, .dual, 'Lam'),
  (0x076B, 0x076C, .right, 'Reh'),
  (0x076D, 0x076D, .dual, 'Seen'),
  (0x076E, 0x076F, .dual, 'Hah'),
  (0x0770, 0x0770, .dual, 'Seen'),
  (0x0771, 0x0771, .right, 'Reh'),
  (0x0772, 0x0772, .dual, 'Hah'),
  (0x0773, 0x0774, .right, 'Alef'),
  (0x0775, 0x0776, .dual, 'Farsi Yeh'),
  (0x0777, 0x0777, .dual, 'Yeh'),
  (0x0778, 0x0779, .right, 'Waw'),
  (0x077A, 0x077B, .dual, 'Burushaski Yeh Barree'),
  (0x077C, 0x077C, .dual, 'Hah'),
  (0x077D, 0x077E, .dual, 'Seen'),
  (0x077F, 0x077F, .dual, 'Kaf'),
  (0x0870, 0x0882, .right, 'Alef'),
  (0x0883, 0x0885, .causing, ''),
  (0x0886, 0x0886, .dual, 'Thin Yeh'),
  (0x0887, 0x0888, .none, ''),
  (0x0889, 0x0889, .dual, 'Noon'),
  (0x088A, 0x088A, .dual, 'Hah'),
  (0x088B, 0x088C, .dual, 'Tah'),
  (0x088D, 0x088D, .dual, 'Gaf'),
  (0x088E, 0x088E, .right, 'Vertical Tail'),
  (0x088F, 0x088F, .dual, 'Noon'),
  (0x0890, 0x0891, .none, ''),
  (0x08A0, 0x08A1, .dual, 'Beh'),
  (0x08A2, 0x08A2, .dual, 'Hah'),
  (0x08A3, 0x08A3, .dual, 'Tah'),
  (0x08A4, 0x08A4, .dual, 'Feh'),
  (0x08A5, 0x08A5, .dual, 'Qaf'),
  (0x08A6, 0x08A6, .dual, 'Lam'),
  (0x08A7, 0x08A7, .dual, 'Meem'),
  (0x08A8, 0x08A9, .dual, 'Yeh'),
  (0x08AA, 0x08AA, .right, 'Reh'),
  (0x08AB, 0x08AB, .right, 'Waw'),
  (0x08AC, 0x08AC, .right, 'Rohingya Yeh'),
  (0x08AD, 0x08AD, .none, ''),
  (0x08AE, 0x08AE, .right, 'Dal'),
  (0x08AF, 0x08AF, .dual, 'Sad'),
  (0x08B0, 0x08B0, .dual, 'Gaf'),
  (0x08B1, 0x08B1, .right, 'Straight Waw'),
  (0x08B2, 0x08B2, .right, 'Reh'),
  (0x08B3, 0x08B3, .dual, 'Ain'),
  (0x08B4, 0x08B4, .dual, 'Kaf'),
  (0x08B5, 0x08B5, .dual, 'Qaf'),
  (0x08B6, 0x08B8, .dual, 'Beh'),
  (0x08B9, 0x08B9, .right, 'Reh'),
  (0x08BA, 0x08BA, .dual, 'Yeh'),
  (0x08BB, 0x08BB, .dual, 'African Feh'),
  (0x08BC, 0x08BC, .dual, 'African Qaf'),
  (0x08BD, 0x08BD, .dual, 'African Noon'),
  (0x08BE, 0x08C0, .dual, 'Beh'),
  (0x08C1, 0x08C1, .dual, 'Hah'),
  (0x08C2, 0x08C2, .dual, 'Gaf'),
  (0x08C3, 0x08C3, .dual, 'Ain'),
  (0x08C4, 0x08C4, .dual, 'African Qaf'),
  (0x08C5, 0x08C6, .dual, 'Hah'),
  (0x08C7, 0x08C7, .dual, 'Lam'),
  (0x08C8, 0x08C8, .dual, 'Gaf'),
  (0x08E2, 0x08E2, .none, ''),
  (0x200C, 0x200C, .none, ''),
  (0x200D, 0x200D, .causing, ''),
  (0x2066, 0x2069, .none, ''),
];

/// The default transparent categories in ArabicShaping.txt.
final RegExp _transparentJoining = RegExp(r'[\p{Mn}\p{Me}\p{Cf}]', unicode: true);

_JoiningType _joiningType(int code) {
  if (code <= 0x7F) return .none;
  int lo = 0, hi = _arabicJoining.length;
  while (lo < hi) {
    final int mid = (lo + hi) >> 1;
    final (int first, int last, _JoiningType type, _) = _arabicJoining[mid];
    if (code < first) {
      hi = mid;
    } else if (code > last) {
      lo = mid + 1;
    } else {
      return type;
    }
  }
  return _transparentJoining.hasMatch(String.fromCharCode(code)) ? .transparent : .none;
}

/// The joining type before a run, passing over transparent characters.
_JoiningType _joiningBefore(String text, int index) {
  while (index > 0) {
    index -= index >= 2 && codePointAt(text, index - 2) > 0xFFFF ? 2 : 1;
    final _JoiningType type = _joiningType(codePointAt(text, index));
    if (type != .transparent) return type;
  }
  return .none;
}

/// Whether the letters either side of [offset] can connect across a break in [text].
bool joinsAcrossText(String text, int offset) {
  for (int at = offset; at < text.length;) {
    final int code = codePointAt(text, at);
    final _JoiningType type = _joiningType(code);
    if (type != .transparent) return type.previous && _joiningBefore(text, offset).next;
    at += code > 0xFFFF ? 2 : 1;
  }
  return false;
}

/// Form features by source character. Join controls affect their neighbors even when they have no outline.
Map<int, _ArabicForm> _arabicForms(String text, _JoiningType previous) {
  final Map<int, _ArabicForm> forms = <int, _ArabicForm>{};
  int? previousLetter;
  bool joinedOnRight = false;
  int offset = 0;
  for (final int code in text.runes) {
    final int at = offset;
    offset += code > 0xFFFF ? 2 : 1;
    final _JoiningType type = _joiningType(code);
    if (type == .transparent) continue;
    final bool connects = previous.next && type.previous;
    if (previousLetter != null) forms[previousLetter] = _arabicForm(joinedOnRight, connects);
    previousLetter = type == .right || type == .left || type == .dual ? at : null;
    joinedOnRight = connects;
    previous = type;
  }
  if (previousLetter != null) forms[previousLetter] = _arabicForm(joinedOnRight, false);
  return forms;
}

_ArabicForm _arabicForm(bool right, bool left) => switch ((right, left)) {
  (false, false) => .isol,
  (true, false) => .fina,
  (true, true) => .medi,
  (false, true) => .init,
};

/// Arabic substitution stages, in their application order.
const List<String> _arabicFeatureOrder = <String>[
  'ccmp',
  'locl',
  'isol',
  'fina',
  'medi',
  'init',
  'rlig',
  'calt',
  'liga',
  'mset',
];

/// The stages' lookup indexes and the form each selective stage applies to.
List<(int, _ArabicForm?)> _arabicLookups(
  LayoutTable table,
  List<double> coords,
  String? language,
  Map<String, bool> enabled,
) {
  final FontBytes? system = table.languageSystem(_FontScript.arabic.tags, language);
  if (system == null) return const <(int, _ArabicForm?)>[];
  final int? required = table.requiredFeature(system);
  final Map<int, FontBytes> variations = table.featureVariations(coords);
  final Map<String, Set<int>> byTag = <String, Set<int>>{};
  for (final int feature in <int>{?required, ...table.languageFeatures(system)}) {
    final String tag = table.featureTag(feature);
    if (feature != required && !(enabled[tag] ?? _arabicFeatureOrder.contains(tag))) continue;
    (byTag[tag] ??= <int>{}).addAll(table.featureLookups(variations[feature] ?? table.feature(feature)));
  }
  const Map<String, _ArabicForm> forms = <String, _ArabicForm>{
    'isol': .isol,
    'fina': .fina,
    'medi': .medi,
    'init': .init,
  };
  return <(int, _ArabicForm?)>[
    for (final String tag in <String>{..._arabicFeatureOrder, ...byTag.keys})
      for (final int lookup in (byTag[tag]?.toList() ?? <int>[])..sort()) (lookup, forms[tag]),
  ];
}

/// Canonical combining classes of Arabic marks in Unicode 17.0. Zero starts a new sequence.
int _arabicMarkClass(int code) => switch (code) {
  >= 0x064B && <= 0x0652 => code - 0x064B + 27,
  >= 0x08F0 && <= 0x08F2 => code - 0x08F0 + 27,
  >= 0x0618 && <= 0x061A => code - 0x0618 + 30,
  0x0670 => 35,
  0x0655 ||
  0x0656 ||
  0x065C ||
  0x065F ||
  0x06E3 ||
  0x06EA ||
  0x06ED ||
  >= 0x0899 && <= 0x089B ||
  >= 0x08CF && <= 0x08D3 ||
  0x08E3 ||
  0x08E6 ||
  0x08E9 ||
  >= 0x08ED && <= 0x08EF ||
  0x08F6 ||
  0x08F9 ||
  0x08FA => 220,
  >= 0x0610 && <= 0x0617 ||
  0x0653 ||
  0x0654 ||
  >= 0x0657 && <= 0x065B ||
  0x065D ||
  0x065E ||
  >= 0x06D6 && <= 0x06DC ||
  >= 0x06DF && <= 0x06E2 ||
  0x06E4 ||
  0x06E7 ||
  0x06E8 ||
  0x06EB ||
  0x06EC ||
  0x0897 ||
  0x0898 ||
  >= 0x089C && <= 0x089F ||
  >= 0x08CA && <= 0x08CE ||
  >= 0x08D4 && <= 0x08E1 ||
  0x08E4 ||
  0x08E5 ||
  0x08E7 ||
  0x08E8 ||
  >= 0x08EA && <= 0x08EC ||
  >= 0x08F3 && <= 0x08F5 ||
  0x08F7 ||
  0x08F8 ||
  >= 0x08FB && <= 0x08FF => 230,
  _ => 0,
};

/// Arabic modifier combining marks that can move closer to their base under UAX #53.
bool _arabicModifier(int code) => switch (code) {
  0x0654 ||
  0x0655 ||
  0x0658 ||
  0x06DC ||
  0x06E3 ||
  0x06E7 ||
  0x06E8 ||
  0x08CA ||
  0x08CB ||
  >= 0x08CD && <= 0x08CF ||
  0x08D3 ||
  0x08F3 => true,
  _ => false,
};

void _orderArabicMarks(List<_ShapingCharacter> characters) {
  int at = 0;
  while (at < characters.length) {
    if (_arabicMarkClass(characters[at].code) == 0) {
      at++;
      continue;
    }
    final int start = at++;
    while (at < characters.length && _arabicMarkClass(characters[at].code) != 0) {
      at++;
    }
    if (at - start > 1) _orderArabicMarkSequence(characters, start, at);
  }
}

/// Moves the shadda and the leading modifiers of each mark class closer to the base.
void _orderArabicMarkSequence(List<_ShapingCharacter> characters, int start, int end) {
  if (!characters.getRange(start, end).any((point) => _arabicModifier(point.code))) return;
  final List<_ShapingCharacter> points = characters.sublist(start, end)
    ..sort((a, b) {
      final int order = _arabicMarkClass(a.code).compareTo(_arabicMarkClass(b.code));
      return order == 0 ? a.cluster.compareTo(b.cluster) : order;
    });
  final List<_ShapingCharacter> early = <_ShapingCharacter>[];
  final List<_ShapingCharacter> remaining = <_ShapingCharacter>[];
  bool leadingModifier = true;
  int previousClass = 0;
  for (final _ShapingCharacter point in points) {
    final int markClass = _arabicMarkClass(point.code);
    if (markClass != previousClass) leadingModifier = true;
    leadingModifier &= _arabicModifier(point.code);
    (markClass == 33 || leadingModifier ? early : remaining).add(point);
    previousClass = markClass;
  }
  early.sort((a, b) {
    int priority(int code) => _arabicMarkClass(code) == 33 ? 231 : _arabicMarkClass(code);
    final int order = priority(a.code).compareTo(priority(b.code));
    return order == 0 ? a.cluster.compareTo(b.cluster) : order;
  });
  final List<_ShapingCharacter> ordered = <_ShapingCharacter>[...early, ...remaining];
  if (listEquals(ordered, characters.sublist(start, end))) return;
  final int cluster = characters[start].cluster;
  for (final (int index, _ShapingCharacter point) in ordered.indexed) {
    characters[start + index] = (code: point.code, cluster: cluster);
  }
}
