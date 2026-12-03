import 'dart:io';
import 'dart:typed_data';

import 'package:design_widgets/design_widgets.dart';
import 'package:design_widgets/src/design_shaders.dart' show noiseCoefficients;
import 'package:design_widgets/src/noise_coefficients.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final Uint8List bytes = File('assets/noise_seed_coefficients.bin').readAsBytesSync();
  final ByteData data = ByteData.sublistView(bytes);

  test('the compact asset has its fixed header, size and recorded triples', () {
    expect(bytes.length, 93766);
    expect(
      <int>[for (int at = 0; at < 16; at += 4) data.getUint32(at, Endian.little)],
      <int>[0x5443534E, 10003, 3, 2811],
    );
    final NoiseCoefficients coefficients = NoiseCoefficients(data);
    for (final (int seed, int at, List<double> triple) in <(int, int, List<double>)>[
      (0, 0, <double>[0.078125, 0.720703125, 0.076171875]),
      (4380, 12, <double>[0.37109375, 0.9453125, 0.95703125]),
      (9999, 27, <double>[0.0390625, 0.39990234375, 0.619140625]),
    ]) {
      final Float32List values = coefficients.of(seed);
      expect(values, hasLength(36));
      expect(<double>[values[at], values[at + 4], values[at + 8]], triple);
    }
  });

  test('large signed channels keep the zero-hash triple for all octaves', () {
    final NoiseCoefficients coefficients = NoiseCoefficients(data);
    final List<double> expected = <double>[
      for (int octave = 0; octave < 3; octave++)
        for (final double value in <double>[0, 0.998046875, 0.099609375])
          for (int channel = 0; channel < 4; channel++) value,
    ];
    for (final int seed in <int>[123456, 2147483647, 2147483648]) {
      expect(coefficients.of(seed), expected, reason: '$seed');
    }
  });

  test('each request returns its own uniform buffer without retaining previous seeds', () {
    final NoiseCoefficients coefficients = NoiseCoefficients(data);
    final Float32List first = coefficients.of(4380);
    final Float32List second = coefficients.of(4380);
    expect(identical(first, second), isFalse);
    first[0] = -1;
    expect(coefficients.of(4380), second);
    for (final int seed in <int>[-1, 10003, 65535]) {
      expect(coefficients.of(seed), everyElement(inInclusiveRange(0, 1)));
    }
  });

  test('the coefficient resource loads with the shader resources', () async {
    await DesignShaders.load();
    expect(noiseCoefficients!.of(4380), NoiseCoefficients(data).of(4380));
  });
}
