import 'package:design_widgets/src/code_point_at.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('combines only a high surrogate followed by a low surrogate', () {
    final String text = String.fromCharCodes(<int>[0xD83D, 0xDE00, 0xD83D, 0x41, 0xDE00, 0xD83D]);
    expect(codePointAt(text, 0), 0x1F600);
    expect(codePointAt(text, 2), 0xD83D);
    expect(codePointAt(text, 3), 0x41);
    expect(codePointAt(text, 4), 0xDE00);
    expect(codePointAt(text, 5), 0xD83D);
  });
}
