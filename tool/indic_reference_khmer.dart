part of 'indic_reference.dart';

Map<String, List<String>> _khmer() {
  const String coeng = '្', ro = 'រ';
  final List<String> consonants = _range(0x1780, 0x17A2);
  final List<String> bases = <String>[...consonants, ..._range(0x17A3, 0x17B3)];
  final List<String> vowels = _range(0x17B6, 0x17C5);
  final List<String> above = <String>[..._range(0x17B7, 0x17BA), 'ើ'];
  final List<String> split = 'ើឿៀោៅ'.split('');
  final List<String> modifiers = '៉៊៌'.split('');
  final List<String> signs = <String>[..._range(0x17C6, 0x17D1), '៓', '៝'];
  final List<(String, String)> pairs = <(String, String)>[
    for (final String first in bases)
      for (final String second in bases) (first, second),
  ];
  final _Generator generator = _Generator(0x5eed);
  return <String, List<String>>{
    '01 bases and marks': <String>[
      for (final String base in bases) ...<String>[
        base,
        for (final String mark in <String>[...vowels, ...signs, coeng]) '$base$mark',
      ],
    ],
    '02 coeng pairs': <String>[for (final (String a, String b) in pairs) '$a$coeng$b'],
    '03 two coengs': <String>[
      for (final (String a, String b) in _every(pairs, 7))
        for (final String c in bases) '$a$coeng$b$coeng$c',
    ],
    '04 coeng ro with vowels': <String>[
      for (final String base in bases)
        for (final String vowel in vowels) '$base$coeng$ro$vowel',
    ],
    '05 robatic signs with above vowels': <String>[
      for (final String base in bases)
        for (final String mark in modifiers)
          for (final String vowel in above) ...<String>[
            '$base$mark$vowel',
            '$base$_zwj$mark$vowel',
            '$base$_zwnj$mark$vowel',
          ],
    ],
    '06 split vowels': <String>[
      for (final String base in consonants)
        for (final String vowel in split) '$base$vowel',
    ],
    '07 broken syllables': <String>[
      for (final String mark in <String>[...vowels, ...signs, coeng]) ...<String>[
        mark,
        for (final String follower in <String>[...vowels, ...signs, coeng]) '$mark$follower',
      ],
      for (final String base in bases) ...<String>['$coeng$base', '$coeng$baseេ', '$coeng$base$coeng$ro'],
    ],
    '08 mixed and symbols': <String>[..._range(0x17E0, 0x17E9), 'Hi ខ្មែរ!', 'ក,ខ', 'ក ខ គ', 'ក៙', 'កៜ', 'ក៍'],
    '09 words': _khmerWords.trim().split(RegExp(r'\s+')).toSet().toList(),
    '10 generated': <String>[
      ...generator.sample(
        <String>[...bases, ...vowels, ...signs, ...List<String>.filled(14, coeng), _zwj, _zwnj],
        650,
        6,
      ),
      ...generator.sample(<String>[..._range(0x1780, 0x17FF), _zwj, _zwnj], 350, 5),
    ],
  };
}
