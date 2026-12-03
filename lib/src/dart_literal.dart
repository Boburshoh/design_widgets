import 'dart:convert';

/// Prints a constructor call, omitting named arguments whose values are null.
String dartConstructor(
  String constructor, {
  List<Object?> positional = const <Object?>[],
  Map<String, Object?> named = const <String, Object?>{},
}) {
  final List<String> arguments = <String>[
    ...positional.map(dartLiteral),
    for (final MapEntry<String, Object?> entry in named.entries)
      if (entry.value != null) '${entry.key}: ${dartLiteral(entry.value)}',
  ];
  return '$constructor(${arguments.join(', ')})';
}

/// Prints numbers, strings, collections and values inside a Dart expression.
String dartLiteral(Object? value) => switch (value) {
  final String text => jsonEncode(text).replaceAll(r'$', r'\$'),
  final double number when number.isNaN => 'double.nan',
  double.infinity => 'double.infinity',
  double.negativeInfinity => 'double.negativeInfinity',
  final double number when number == 0 && number.isNegative => '-0.0',
  final double number => number.toString().replaceFirst(RegExp(r'\.0$'), ''),
  final Enum choice => '.${choice.name}',
  final List<Object?> items => '[${items.map(dartLiteral).join(', ')}]',
  final Map<Object?, Object?> entries =>
    '{${entries.entries.map((entry) => '${dartLiteral(entry.key)}: ${dartLiteral(entry.value)}').join(', ')}}',
  _ => value.toString(),
};
