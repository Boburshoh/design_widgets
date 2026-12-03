import 'package:design_widgets/design_widgets.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fonts.dart';

const FontName _roboto = FontName('Roboto', 'Regular');
const Key _small = Key('small');
const Key _big = Key('big');
const Key _frame = Key('frame');

/// How far down the view the first baseline of the box [finder] finds is.
double _baselineIn(WidgetTester tester, Finder finder) {
  final RenderBox box = tester.renderObject<RenderBox>(finder);
  return box.localToGlobal(Offset.zero).dy + box.getDryBaseline(box.constraints, TextBaseline.alphabetic)!;
}

void main() {
  setUpAll(() => addTestFont('Roboto-Regular.ttf'));

  testWidgets('a frame in a baseline row lines its first text up with the text beside it', (tester) async {
    await tester.pumpWidget(
      const Directionality(
        textDirection: .ltr,
        child: Align(
          alignment: .topLeft,
          child: Row(
            mainAxisSize: .min,
            crossAxisAlignment: .baseline,
            textBaseline: .alphabetic,
            children: <Widget>[
              DesignFrame(
                key: _frame,
                autoLayout: AutoLayout(direction: .vertical, topPadding: 7, leftPadding: 4, gap: 3),
                children: <Widget>[
                  FrameChild(
                    child: DesignText(
                      'Small',
                      key: _small,
                      typography: DesignTypography(fontName: _roboto, fontSize: 12),
                    ),
                  ),
                  FrameChild(
                    child: DesignText('Below', typography: DesignTypography(fontName: _roboto, fontSize: 12)),
                  ),
                ],
              ),
              DesignText(
                'Big',
                key: _big,
                typography: DesignTypography(fontName: _roboto, fontSize: 40),
              ),
            ],
          ),
        ),
      ),
    );

    final double small = _baselineIn(tester, find.byKey(_small));
    expect(small, closeTo(_baselineIn(tester, find.byKey(_big)), 1e-9));
    // The frame answers the same baseline before it's laid out as after.
    expect(_baselineIn(tester, find.byKey(_frame)), closeTo(small, 1e-9));
    expect(tester.getTopLeft(find.byKey(_frame)).dy, greaterThan(0));
  });

  testWidgets('a frame without an auto layout has no baseline', (WidgetTester tester) async {
    await tester.pumpWidget(
      const Directionality(
        textDirection: .ltr,
        child: Align(
          alignment: .topLeft,
          child: DesignFrame(
            key: _frame,
            width: 80,
            height: 40,
            children: <Widget>[
              FrameChild(
                y: 5,
                child: DesignText('Text', typography: DesignTypography(fontName: _roboto, fontSize: 12)),
              ),
            ],
          ),
        ),
      ),
    );
    final RenderBox frame = tester.renderObject<RenderBox>(find.byKey(_frame));
    expect(frame.getDryBaseline(frame.constraints, TextBaseline.alphabetic), isNull);
  });
}
