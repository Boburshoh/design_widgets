import 'package:flutter/widgets.dart';

import 'font_registry.dart';

/// Supplies a font registry to the design texts below it.
final class DesignFontScope extends InheritedWidget {
  /// Uses [fonts] for the text widgets in [child].
  const DesignFontScope({super.key, required this.fonts, required super.child});

  /// The registry for descendant text widgets.
  final FontRegistry fonts;

  /// The registry in the nearest scope, or null outside a scope.
  static FontRegistry? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<DesignFontScope>()?.fonts;

  @override
  bool updateShouldNotify(DesignFontScope oldWidget) => !identical(oldWidget.fonts, fonts);
}
