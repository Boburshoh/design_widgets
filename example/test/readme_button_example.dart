import 'package:design_widgets/design_widgets.dart';
import 'package:flutter/widgets.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await DesignWidgets.load();
  runApp(
    const Directionality(
      textDirection: .ltr,
      child: Center(child: GetStartedButton()),
    ),
  );
}

class GetStartedButton extends StatelessWidget {
  const GetStartedButton({super.key});

  @override
  Widget build(BuildContext context) {
    return const DesignFrame(
      appearance: ShapeAppearance(cornerRadius: .all(12)),
      fill: <Fill>[.solid(HexColor(0x3B5BDB))],
      autoLayout: AutoLayout(
        direction: .horizontal,
        alignment: .center,
        leftPadding: 24,
        rightPadding: 24,
        topPadding: 12,
        bottomPadding: 12,
      ),
      children: <Widget>[
        FrameChild(
          child: DesignText(
            'Get started',
            typography: DesignTypography(fontName: FontName('Roboto', 'Bold'), fontSize: 22),
            fill: <Fill>[.solid(HexColor(0xFFFFFF))],
          ),
        ),
      ],
    );
  }
}
