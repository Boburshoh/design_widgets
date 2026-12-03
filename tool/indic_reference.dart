import 'dart:convert';
import 'dart:io';

import 'package:design_widgets/src/font_indic_data.dart';

part 'indic_reference_corpus.dart';
part 'indic_reference_khmer.dart';
part 'indic_reference_words.dart';

void main(List<String> arguments) {
  final String script = arguments.singleOrNull ?? '';
  final _IndicCorpus? corpus = _corpora[script];
  if (script != 'devanagari' && script != 'khmer' && corpus == null) {
    final String supported = <String>['devanagari', ..._corpora.keys, 'khmer'].join('|');
    stderr
      ..writeln('Expected one of the supported scripts.')
      ..writeln('Usage: dart tool/indic_reference.dart <$supported>');
    exitCode = 64;
    return;
  }
  final String font =
      corpus?.font ?? (script == 'khmer' ? 'NotoSansKhmer-Regular.ttf' : 'NotoSansDevanagari-Regular.ttf');
  final String tag = corpus?.script ?? (script == 'khmer' ? 'khmr' : 'deva');
  final List<String> options = <String>[
    '--script=$tag',
    '--direction=ltr',
    '--language=und',
    '--shapers=ot',
    '--cluster-level=0',
    '--output-format=json',
    '--no-glyph-names',
    '--remove-default-ignorables',
  ];
  final Map<String, List<String>> families = corpus?.families() ?? (script == 'khmer' ? _khmer() : _devanagari());
  families['outside characters'] = _outsideCharacters(script);
  _addAttachmentAndNuktaCases(script, families);
  final String path = 'test/fonts/$font';
  final String version = _run('hb-shape', <String>['--version']).split('\n').first.split(' ').last;
  final String sha1 = _run('shasum', <String>['-a', '1', path]).split(' ').first;
  final Directory temporary = Directory.systemTemp.createTempSync('indic-reference.');
  try {
    final File input = File('${temporary.path}/input.txt');
    input.writeAsStringSync('${families.values.expand((List<String> rows) => rows).join('\n')}\n');
    final List<String> shaped = const LineSplitter().convert(
      _run('hb-shape', <String>[...options, '--text-file=${input.path}', path]),
    );
    final StringBuffer reference = StringBuffer()
      ..writeln('# HarfBuzz $version | font=$font | sha1=$sha1 | ${options.join(' ')}');
    int index = 0;
    for (final MapEntry<String, List<String>>(key: String family, value: List<String> rows) in families.entries) {
      reference.writeln('## $family');
      for (final String text in rows) {
        reference
          ..write(text.runes.map((int rune) => rune.toRadixString(16)).join(' '))
          ..write('\t')
          ..writeln(_glyphs(shaped[index++]));
      }
    }
    if (index != shaped.length) throw StateError('Expected $index reference rows, read ${shaped.length}');
    final File output = File('test/reference/$script.txt.gz')..createSync(recursive: true);
    final List<int> plain = utf8.encode(reference.toString());
    final List<int> compressed = gzip.encode(plain);
    output.writeAsBytesSync(compressed);
    stdout.writeln('${output.path} · $index strings · ${plain.length} bytes plain · ${compressed.length} bytes gzip');
  } finally {
    temporary.deleteSync(recursive: true);
  }
}

String _run(String executable, List<String> arguments) {
  final ProcessResult result = Process.runSync(executable, arguments);
  if (result.exitCode != 0) throw ProcessException(executable, arguments, result.stderr as String, result.exitCode);
  return result.stdout as String;
}

String _glyphs(String line) {
  final List<Object?> entries = jsonDecode(line) as List<Object?>;
  return entries
      .map((Object? entry) {
        final Map<String, Object?> glyph = entry! as Map<String, Object?>;
        return <Object?>[glyph['g'], glyph['cl'], glyph['ax'], glyph['dx'], glyph['dy']].join(',');
      })
      .join(' ');
}

List<String> _outsideCharacters(String script) {
  final (String letter, String mark) = switch (script) {
    'devanagari' => ('\u0933', '\u094E\u0946'),
    'bengali' => ('\u0997', '\u09BC\u09CD'),
    'gujarati' => ('\u0A95', '\u0ABF'),
    'tamil' => ('\u0B92', '\u0BC6'),
    'telugu' => ('\u0C18', '\u0C40'),
    'kannada' => ('\u0CA4', '\u0CD6'),
    'malayalam' => ('\u0D39', '\u0D57'),
    _ => ('\u179E', '\u17B6'),
  };
  const List<String> separators = <String>['a', '\u0964', '\u0965', '\u200B', '\u2060', '\u034F'];
  const List<String> vedic = <String>['\u0951', '\u0952', '\u1CD0', '\u1CDA', '\u1CF2', '\uA8F2'];
  return <String>[
    for (final String separator in separators) ...<String>[
      '$separator$letter',
      '$separator$mark',
      '$letter$separator$mark',
    ],
    for (final String accent in vedic) ...<String>[accent, '$letter$accent', '$accent$mark', '$letter$accent$mark'],
    '$letter\u200B\u034F$mark',
    '\u200B\u034F$letter',
    if (script == 'gujarati') '\u0952\u0A82\u0A91\u0AFD\u0AE2\u0AC2\u0A97',
    if (script == 'telugu') '\u0C2E\u0C20\u2060\u1CF2\u0C00\u0C15\u0C2A',
  ];
}

void _addAttachmentAndNuktaCases(String script, Map<String, List<String>> families) {
  switch (script) {
    case 'devanagari':
      families['09 broken syllables']!.add('\u0933\u0941\u093A\u0951\u094D');
    case 'gujarati':
      families['07 joiners and nukta']!.addAll(<String>[
        '\u0AA2\u0ABC\u0AC4',
        '\u0AA1\u0ABC\u0AC3',
        '\u0A9F\u0ABC\u0AE3',
        '\u0AAF\u0ACD\u0AA6\u0ABC\u0AE2',
      ]);
      families['03 pairs with matras']!.add('\u0A9B\u0ACD\u0AB5\u0AC2');
    case 'khmer':
      families['mark on a two-coeng ligature'] = <String>['\u179E\u17D2\u1783\u17D2\u1781\u17B6'];
  }
}

const String _virama = '्';
const String _nukta = '़';
const String _ra = 'र';
const String _bindu = 'ं';
const String _preBase = 'ि';
const String _zwj = '\u200D';
const String _zwnj = '\u200C';
const String _repha = '$_ra$_virama';
const String _rakar = '$_virama$_ra';

Map<String, List<String>> _devanagari() {
  final List<String> consonants = _range(0x0915, 0x0939);
  final List<String> vowels = <String>[..._range(0x0904, 0x0914), ..._range(0x0960, 0x0961), ..._range(0x0972, 0x0977)];
  final List<String> matras = <String>[
    ..._range(0x093A, 0x093B),
    ..._range(0x093E, 0x094C),
    ..._range(0x094E, 0x094F),
    ..._range(0x0955, 0x0957),
    ..._range(0x0962, 0x0963),
  ];
  final List<String> signs = 'ँंः'.split('');
  final List<String> marks = <String>[...matras, '\u0900', ...signs, _nukta, _virama, ..._range(0x0951, 0x0954)];
  final List<(String, String)> pairs = <(String, String)>[
    for (final String first in consonants)
      for (final String second in consonants) (first, second),
  ];
  final List<(String, String)> fifths = _every(pairs, 5).toList();
  final List<(String, String)> thirds = _every(pairs, 3).toList();
  return <String, List<String>>{
    '01 consonants': <String>[
      for (final String c in consonants) ...<String>[
        c,
        for (final String m in <String>[...matras, ...signs, _nukta, _virama, '$_nukta$_virama']) '$c$m',
      ],
    ],
    '02 pairs': <String>[
      for (final (String a, String b) in pairs) ...<String>['$a$_virama$b', '$a$_virama$b$_preBase'],
    ],
    '03 pairs with matras': <String>[
      for (final (String a, String b) in fifths)
        for (final String m in 'ाीुूेैोौॎ'.split('')) '$a$_virama$b$m',
    ],
    '04 repha': <String>[
      for (final String c in consonants)
        for (final String m in <String>['', 'ि', 'ी', 'े', 'ैं', 'ों', _rakar]) '$_repha$c$m',
      for (final (String a, String b) in thirds) '$_repha$a$_virama$b',
      for (final String v in vowels) '$_repha$v',
    ],
    '05 rakar': <String>[
      for (final String c in consonants) ...<String>[
        '$c$_rakar',
        for (final String m in matras) ...<String>['$c$_rakar$m', '$c$_rakar$m$_bindu'],
      ],
      for (final (String a, String b) in thirds) '$a$_rakar$_virama$b',
    ],
    '06 long conjuncts': <String>[..._conjuncts(consonants, 3, 400), ..._conjuncts(consonants, 4, 150)],
    '07 joiners and nukta': _joiners(consonants, fifths).toList(),
    '08 independent vowels': <String>[
      for (final (int index, String v) in vowels.indexed) ...<String>[
        v,
        for (final String m in signs) '$v$m',
        '$v${matras[index % matras.length]}',
        for (final String c in consonants) '$v$_virama$c',
      ],
    ],
    '09 broken syllables': <String>[
      ...marks,
      for (final String m in marks)
        for (final String n in marks) '$m$n',
      for (final String m in marks) ...<String>['$_repha$m', '${consonants.first}$m$m'],
    ],
    '10 mixed and symbols': <String>[
      ..._range(0x0966, 0x096F),
      '।',
      '॥',
      'ॐ',
      'ऽ',
      'a क b',
      'Hi नमस्ते!',
      'क,ख',
      'क ख ग',
    ],
    '11 words': _words.trim().split(RegExp(r'\s+')),
    '12 generated': _generated(consonants, matras, signs, vowels),
  };
}

Iterable<String> _joiners(List<String> consonants, List<(String, String)> pairs) sync* {
  for (final (String a, String b) in pairs) {
    for (final String joiner in <String>[_zwj, _zwnj]) {
      yield '$a$_virama$joiner$b';
      yield '$a$_virama$joiner$b$_preBase';
    }
    yield '$a$_zwj$_virama$b';
    yield '$a$_nukta$_virama$b';
    yield '$a$_virama$b$_nukta';
  }
  for (final String c in consonants) {
    yield '$c$_virama$_zwj';
    yield '$c$_virama$_zwnj';
    yield '$_repha$_zwj$c';
    yield '$_repha$_zwnj$c';
    yield 'ऱ$_virama$c';
    yield 'ऱ$_virama$_zwj$c';
  }
}

Iterable<String> _conjuncts(
  List<String> consonants,
  int length,
  int count, {
  String virama = _virama,
  String firstMatra = _preBase,
  String secondMatra = 'े',
}) sync* {
  final _Generator generator = _Generator(0x5eed + length);
  final Set<String> seen = <String>{};
  while (seen.length < count) {
    final String word = List<String>.generate(length, (_) => generator.pick(consonants)).join(virama);
    if (seen.add(word)) {
      yield word;
      yield '$word$firstMatra';
      yield '$word$secondMatra';
    }
  }
}

List<String> _generated(List<String> consonants, List<String> matras, List<String> signs, List<String> vowels) {
  final _Generator generator = _Generator(0x5eed);
  final List<String> weighted = <String>[
    ...consonants,
    ...consonants,
    ...consonants,
    ...matras,
    ...List<String>.filled(14, _virama),
    _nukta,
    _nukta,
    ...signs,
    _zwj,
    _zwnj,
    ...vowels.take(6),
  ];
  final List<String> block = <String>[..._range(0x0900, 0x097F), _zwj, _zwnj];
  return <String>[...generator.sample(weighted, 700, 6), ...generator.sample(block, 500, 5)];
}

List<String> _range(int start, int end) => <String>[
  for (int code = start; code <= end; code++) String.fromCharCode(code),
];

Iterable<T> _every<T>(List<T> values, int step) sync* {
  for (int i = 0; i < values.length; i += step) {
    yield values[i];
  }
}

final class _Generator {
  _Generator(this._state);

  int _state;

  int next(int limit) {
    _state ^= (_state << 13) & 0xFFFFFFFF;
    _state ^= _state >> 17;
    _state ^= (_state << 5) & 0xFFFFFFFF;
    return _state % limit;
  }

  String pick(List<String> values) => values[next(values.length)];

  Iterable<String> sample(List<String> values, int count, int lengths) sync* {
    for (int i = 0; i < count; i++) {
      yield List<String>.generate(2 + next(lengths), (_) => pick(values)).join();
    }
  }
}

const String _words = '''
नमस्ते हिन्दी भारत संस्कृत प्रश्न उत्तर विद्यालय विश्वविद्यालय स्वतंत्रता राष्ट्रपति प्रधानमंत्री
क्षत्रिय ज्ञान श्रीमान स्त्री पुस्तक कार्यक्रम धर्म कर्म मार्ग वर्ष हर्ष दर्शन निर्माण सूर्य चन्द्र
चंद्रमा पृथ्वी कृष्ण ऋषि दृष्टि सृष्टि शक्ति भक्ति मुक्ति व्यक्ति बुद्धि शुद्ध सिद्धि द्वार द्वितीय
विद्या उद्योग उद्देश्य पद्म पद्धति ब्रह्म ब्राह्मण चिह्न आह्वान ह्रस्व हृदय अह्न कह्या रुपया रूप
गुरु शुरू जरूरत त्रुटि श्रृंखला शृंगार ट्रेन ड्रामा ट्रक राष्ट्र उष्ट्र कृत्रिम इंद्रिय स्वास्थ्य
लक्ष्मी लक्ष्य तीक्ष्ण सक्षम पक्षी शिक्षा दीक्षा अक्षर क्षेत्र यज्ञ विज्ञान आज्ञा प्रज्ञा संज्ञा
अँगूठा चाँद हँसी माँ हूँ में हैं नहीं कहीं क्यों क्या किताब बिल्ली दिल्ली मित्र चित्र पत्र पुत्र
छात्र रात्रि मंत्र तंत्र यंत्र इत्र सत्य नित्य कृत्य अंत्य मत्स्य वर्त्स्य कार्त्स्न्य ज़िंदगी
फ़िल्म क़लम ख़बर ग़लत पढ़ाई लड़का बड़ा सड़क ज़्यादा फ़्रांस ऑफ़िस कॉलेज डॉक्टर ऍक्ट बॅट मराठी
महाराष्ट्र पुणे ज्ञानेश्वर तुकाराम वऱ्हाड कऱ्हाड दर्‍या सुर्‍या तर्‍हा नेपाली काठमाडौं सगरमाथा
श्रद्धा उद्धार बद्ध युद्ध क्रुद्ध दुग्ध स्निग्ध लब्ध प्राप्त गुप्त सप्त तृप्त रक्त भक्त युक्त शक्ल
अक्ल शुक्ल क्लेश म्लेच्छ अच्छा बच्चा सच्चा उच्च कच्चा पक्का मक्का धक्का चक्की टट्टू चिट्ठी पट्टी
मिट्टी छुट्टी गड्ढा अड्डा बुड्ढा लड्डू अट्ठाईस बत्तीस उन्नीस अस्सी नब्बे सम्मान अन्न प्रसन्न भिन्न
किन्तु परन्तु सन्त पन्थ गङ्गा अङ्क पञ्च चञ्चल कण्ठ दण्ड ॐ १२३४५६७८९० । ॥ ऽ अतः दुःख प्रातः कालः रामः
संस्कृतम् अहम् त्वम् वयम् श्रीमत् जगत् सम्राट् वाक् दिक् द्ऋ ङ्क्त ङ्क्ष ष्ट्र स्त्र क्ष्म क्ष्य
ज्ञ्य त्त्व त्त्र न्त्र न्द्र न्ध्र म्प्र स्क्र स्ट्र ग्ध्व द्ध्य द्भ्य द्व्य ल्ल्य श्र्य र्त्स्न्य
र्ध्व र्द्ध र्क्ष र्ज्ञ काँ कों कौं किं र्किं र्कीं र्कों र्कै स्थिति परिस्थिति प्रकृति संस्कृति
न्यायिक a b "हिन्दी" Hi नमस्ते! क,ख (ग) क-ख पार्ट्स कार्ड्स रिकॉर्ड्स बोर्ड्स फोर्ड ड्रेस ड्रिंक
ट्रैफिक ट्रॉली स्ट्रीट कंट्रोल पेट्रोल इलेक्ट्रॉनिक मेट्रो राष्ट्रीय राष्ट्रों ट्रस्ट ड्राइवर
इंडस्ट्री रजिस्ट्रेशन ऑस्ट्रेलिया ट्रंप ट्रेनिंग ट्रांसफर सेंट्रल कंट्री एंट्री मैट्रिक हैट्रिक
उपस्थिति स्थित अस्थि व्यक्तित्व युक्ति उक्ति पंक्ति तृप्ति प्राप्ति समाप्ति संपत्ति विपत्ति उत्पत्ति
प्रवृत्ति निवृत्ति वृत्ति स्मृति स्वीकृति अनुमति शांति क्रांति भ्रांति कान्ति शान्ति पुष्टि संतुष्टि
वृष्टि अग्नि पत्नि स्वस्ति अस्ति नास्ति प्रशस्ति हस्ति बस्ती मस्ती सुस्ती दोस्ती पुश्तैनी किश्ती
कुश्ती चुस्ती विद्यार्थी स्वार्थी प्रार्थना अर्थ व्यर्थ समर्थ तीर्थ पार्थ चतुर्थ मूर्ति कीर्ति
पूर्ति आर्ति स्फूर्ति वर्तमान कर्तव्य निर्ऋति नैर्ऋत्य पुनर्उत्थान अंतर्आत्मा हिंदी सिंह किंतु चिंता
निंदा जिंदा बिंदु हिंदू सिंधु इंद्र चंद्र केंद्र मंत्री स्वतंत्र क्रिकेट क्रिया प्रिय प्रिंट ब्रिज
ग्रिड त्रिकोण श्रिया द्रिव्य क्लिक फ्लिप ब्लिंक स्लिप प्लीज द्विज विद्वान बुद्धिमान वृद्धि शुद्धि
समृद्धि प्रसिद्धि उद्धृत हृष्ट श्रृंगार मूर्ख़ फ़्लैट फ़्रिज ख़्याल क़्वाली ज़िम्मेदार
''';
