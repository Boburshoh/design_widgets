import 'dart:convert';
import 'dart:io';

const Map<String, String> _bases = <String, String>{
  'latn': 'AáEẹIiOoUuCcnNyY',
  'grek': 'ΑΈαειῶ',
  'cyrl': 'АЕЙеи',
  'hebr': 'אבת',
};
const List<int> _marks = <int>[0x0301, 0x0302, 0x0308, 0x0323, 0x0331, 0x031B, 0x034F];
const Map<String, List<String>> _contexts = <String, List<String>>{
  'latn': <String>['A\u0300\u1DFA'],
  'hebr': <String>['\u05D0\u05B4\u05A2\u05B7', '\u05D1\u05BD\u034F\u05B5'],
};
const List<String> _fonts = <String>['Roboto-Bold.ttf', 'Arimo-VF.ttf'];
const List<String> _options = <String>[
  '--language=und',
  '--shapers=ot',
  '--cluster-level=1',
  '--output-format=json',
  '--no-glyph-names',
  '--remove-default-ignorables',
];

void main() {
  final String version = _run('hb-shape', <String>['--version']).split('\n').first;
  if (version != 'hb-shape (HarfBuzz) 14.3.1') throw StateError('Expected HarfBuzz 14.3.1, found $version');
  final Directory temporary = Directory.systemTemp.createTempSync('marks-reference.');
  try {
    final StringBuffer reference = StringBuffer()..writeln('# $version | ${_options.join(' ')}');
    var count = 0;
    for (final String font in _fonts) {
      final String path = 'test/fonts/$font';
      final String sha1 = _run('shasum', <String>['-a', '1', path]).split(' ').first;
      for (final MapEntry<String, String>(key: script, value: letters) in _bases.entries) {
        final bool rtl = script == 'hebr';
        final List<String> rows = <String>{
          for (final int base in letters.runes) ..._samples(<int>[base], 3),
          for (int mark = 0x0300; mark <= 0x036F; mark++) String.fromCharCodes(<int>[letters.runes.first, mark]),
          if (rtl)
            for (int mark = 0x0591; mark <= 0x05C7; mark++) String.fromCharCodes(<int>[letters.runes.first, mark]),
          ...?_contexts[script],
        }.toList();
        final File input = File('${temporary.path}/text.txt')..writeAsStringSync('${rows.join('\n')}\n');
        final List<String> shaped = const LineSplitter().convert(
          _run('hb-shape', <String>[
            ..._options,
            '--script=$script',
            '--direction=${rtl ? 'rtl' : 'ltr'}',
            '--text-file=${input.path}',
            path,
          ]),
        );
        if (shaped.length != rows.length) {
          throw StateError('$font $script returned ${shaped.length} of ${rows.length} rows');
        }
        reference.writeln('## $font $script $sha1');
        for (final (int index, String text) in rows.indexed) {
          final String hex = text.runes.map((int rune) => rune.toRadixString(16)).join(' ');
          reference.writeln('$hex\t${_glyphs(shaped[index], rtl: rtl)}');
        }
        count += rows.length;
      }
    }
    final List<int> bytes = gzip.encode(utf8.encode(reference.toString()));
    const String path = 'test/reference/marks.txt.gz';
    File(path).writeAsBytesSync(bytes);
    stdout.writeln('$path · $count strings · ${bytes.length} bytes gzip');
  } finally {
    temporary.deleteSync(recursive: true);
  }
}

Iterable<String> _samples(List<int> characters, int remaining) sync* {
  if (remaining == 0) return;
  for (final int mark in _marks) {
    final List<int> extended = <int>[...characters, mark];
    yield String.fromCharCodes(extended);
    yield* _samples(extended, remaining - 1);
  }
}

String _run(String executable, List<String> arguments) {
  final ProcessResult result = Process.runSync(executable, arguments);
  if (result.exitCode != 0) throw ProcessException(executable, arguments, result.stderr as String, result.exitCode);
  return result.stdout as String;
}

String _glyphs(String line, {required bool rtl}) {
  final List<Map<String, Object?>> glyphs = (jsonDecode(line) as List<Object?>).cast();
  // FontShaper's output is in logical order. Restore it for right-to-left HarfBuzz runs.
  return (rtl ? glyphs.reversed : glyphs)
      .map((glyph) {
        return <Object?>[glyph['g'], glyph['cl'], glyph['ax'], glyph['dx'], glyph['dy']].join(',');
      })
      .join(' ');
}
