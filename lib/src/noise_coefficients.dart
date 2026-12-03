import 'dart:math' as math;
import 'dart:typed_data';

/// Stable channel and octave coefficients, independent of the shader backend's sine approximation.
final class NoiseCoefficients {
  /// Reads the compact coefficient table.
  NoiseCoefficients(ByteData data) : _data = data {
    if (data.lengthInBytes < _header ||
        data.getUint32(0, Endian.little) != 0x5443534E ||
        data.getUint32(4, Endian.little) != _channels ||
        data.getUint32(8, Endian.little) != _octaves) {
      throw const FormatException('Invalid noise coefficient table');
    }
    final int triples = data.getUint32(12, Endian.little);
    if (triples == 0 || triples > 65536 || data.lengthInBytes != _triplesAt + triples * 12) {
      throw const FormatException('Invalid noise coefficient table size');
    }
    for (int at = _header; at < _triplesAt; at += 2) {
      if (data.getUint16(at, Endian.little) >= triples) {
        throw const FormatException('Invalid noise coefficient index');
      }
    }
    for (int index = 0; index < triples; index++) {
      if (data.getFloat32(_triplesAt + index * 12, Endian.little) == 0) {
        _zero = index;
        return;
      }
    }
    throw const FormatException('Missing zero-hash coefficients');
  }

  static const int _channels = 10003;
  static const int _octaves = 3;
  static const int _header = 16;
  static const int _triplesAt = _header + _channels * _octaves * 2;
  final ByteData _data;
  late final int _zero;

  /// The three octaves' seeds and direction frequencies for four adjacent signed 32-bit channels, in uniform order.
  Float32List of(int seed) {
    final Float32List values = Float32List(36);
    final Float32List rounding = Float32List(1);
    for (int octave = 0; octave < _octaves; octave++) {
      for (int channel = 0; channel < 4; channel++) {
        final (double hash, double x, double y) = _read((seed + channel).toSigned(32), octave, rounding);
        final int at = octave * 12 + channel;
        values[at] = hash;
        values[at + 4] = x;
        values[at + 8] = y;
      }
    }
    return values;
  }

  (double, double, double) _read(int channel, int octave, Float32List rounding) {
    if (channel >= 0 && channel < _channels) {
      return _triple(_data.getUint16(_header + (octave * _channels + channel) * 2, Endian.little));
    }
    double single(double value) {
      rounding[0] = value;
      return rounding[0];
    }

    final double angle = single(
      single(single(single(channel.toDouble()) * single(91.3458)) + single(octave * single(57.123))) + single(12.345),
    );
    if (angle.abs() > 6588397.5) return _triple(_zero);
    double fraction(double angle) {
      final double value = single(single(math.sin(angle)) * single(43758.547));
      return single(value - value.floorToDouble());
    }

    final double hash = fraction(angle);
    double frequency(double offset) =>
        fraction(single(single(single(hash + single(offset)) * single(91.3458)) + single(12.345)));
    return (hash, frequency(2.6457), frequency(3.6055));
  }

  (double, double, double) _triple(int index) {
    final int at = _triplesAt + index * 12;
    return (
      _data.getFloat32(at, Endian.little),
      _data.getFloat32(at + 4, Endian.little),
      _data.getFloat32(at + 8, Endian.little),
    );
  }
}
