import 'dart:typed_data';

import 'package:design_widgets/design_widgets.dart';
import 'package:design_widgets/rendering.dart'
    show BasicStrokeSettingsRendering, StrokePositionRendering, StrokeRendering;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/pixels.dart';

void main() {
  group('copyWith', () {
    test('a stroke sets its sides, or takes them away', () {
      const Stroke stroke = Stroke(
        fill: <Fill>[SolidFill(HexColor(0x000000))],
        position: .inside,
        weight: 2,
        sides: StrokeSides(top: 4),
      );
      expect(stroke.copyWith(), stroke);
      expect(
        stroke.copyWith(weight: 3, clear: {.sides}),
        const Stroke(fill: <Fill>[SolidFill(HexColor(0x000000))], position: .inside, weight: 3),
      );
      expect(stroke.copyWith(position: .outside).sides, const StrokeSides(top: 4));
    });

    test('each settings change only what is given', () {
      expect(
        const BasicStrokeSettings().copyWith(join: .round, style: const StrokeStyle.dashed()),
        const BasicStrokeSettings(join: .round, style: StrokeStyle.dashed()),
      );
      expect(const DynamicStrokeSettings().copyWith(wiggle: 60), const DynamicStrokeSettings(wiggle: 60));
      const BrushStrokeSettings brush = BrushStrokeSettings(brush: .heist, gap: 40, rotation: 10);
      expect(brush.copyWith(), brush);
      expect(brush.copyWith(clear: {.gap}), const BrushStrokeSettings(brush: .heist, rotation: 10));
      expect(brush.copyWith(direction: .backward, rotation: 20).rotation, 20);
    });
  });

  group('Stroke', () {
    test('outset depends on position', () {
      const List<Fill> fill = [.solid(HexColor(0x000000))];
      expect(const Stroke(fill: fill, weight: 4, position: .inside).outset, 0);
      expect(const Stroke(fill: fill, weight: 4, position: .center).outset, 2);
      expect(const Stroke(fill: fill, weight: 4, position: .outside).outset, 4);
    });

    test('each position gives the outset of any weight', () {
      expect(<double>[for (final StrokePosition p in StrokePosition.values) p.outset(6)], <double>[3, 0, 6]);
    });

    test('Stroke.color is a stroke of one solid paint with the basic defaults', () {
      const Stroke short = Stroke.color(HexColor(0xFF0000, opacity: 20), weight: 3, position: .outside);
      const Stroke full = Stroke(
        fill: <Fill>[.solid(HexColor(0xFF0000, opacity: 20))],
        weight: 3,
        position: .outside,
        settings: .basic(),
      );
      expect(short, full);
      expect(short.hashCode, full.hashCode);
      expect(short.fill, <Fill>[const SolidFill(HexColor(0xFF0000, opacity: 20))]);
      expect(short.settings, const BasicStrokeSettings());
      expect(short.sides, isNull);
    });

    test('a stroke is 1 wide with the basic settings unless set, its position always given', () {
      const Stroke stroke = Stroke.color(HexColor(0x000000), position: .inside);
      expect(stroke.weight, 1);
      expect(stroke.settings, const StrokeSettings.basic());
      expect(stroke, const Stroke(fill: <Fill>[.solid(HexColor(0x000000))], position: .inside));
      expect(stroke == const Stroke.color(HexColor(0x000000), position: .outside), isFalse);
    });

    test('Stroke.color takes individual sides', () {
      const Stroke stroke = Stroke.color(HexColor(0x000000), position: .inside, sides: StrokeSides(top: 4));
      expect(stroke.weights, const StrokeSides(top: 4, right: 0, bottom: 0, left: 0));
      expect(stroke.outset, 0);
      expect(const Stroke.color(HexColor(0x000000), position: .outside, sides: StrokeSides(top: 4)).outset, 4);
    });

    test('the stroke paints differ, so the strokes do', () {
      expect(
        const Stroke.color(HexColor(0x000000), position: .inside) ==
            const Stroke.color(HexColor(0x000001), position: .inside),
        isFalse,
      );
      expect(
        const Stroke(
              fill: <Fill>[.solid(HexColor(0x000000)), .solid(HexColor(0x000000, opacity: 20))],
              position: .inside,
            ) ==
            const Stroke.color(HexColor(0x000000), position: .inside),
        isFalse,
      );
    });
  });

  group('StrokeSettings.basic', () {
    test('defaults to a solid, mitered band of one width, its miter limit 4', () {
      const BasicStrokeSettings basic = BasicStrokeSettings();
      expect(basic.style, const StrokeStyle.solid());
      expect((basic.dashCap, basic.join), (DashCap.none, LineJoin.miter));
      expect(basic.widthProfile, StrokeWidthProfile.uniform);
      expect(basic.miterLimit, 4);
      expect(basic.miterAngle.toStringAsFixed(2), '28.96');
      expect(basic.dashes, isEmpty);
    });

    test('the miter angle sets the miter limit', () {
      expect(const BasicStrokeSettings(miterAngle: 60).miterLimit, closeTo(2, 1e-12));
      expect(const BasicStrokeSettings(miterAngle: 180).miterLimit, 1);
      expect(const BasicStrokeSettings(miterAngle: 28.96).miterLimit, closeTo(3.9993274, 1e-6));
    });

    test('Dashed takes a dash and a gap, the gap following the dash unless set', () {
      expect(const StrokeStyle.dashed().dashes, <double>[8, 8]);
      expect(const StrokeStyle.dashed(dash: 12).dashes, <double>[12, 12]);
      expect(const StrokeStyle.dashed(dash: 12, gap: 4).dashes, <double>[12, 4]);
      expect(const StrokeStyle.dashed(dash: 6, gap: 6), const StrokeStyle.dashed(dash: 6));
    });

    test('Custom takes the dashes as listed', () {
      expect(const StrokeStyle.custom(<double>[1, 2.5, 3]).dashes, <double>[1, 2.5, 3]);
      expect(const StrokeStyle.solid().dashes, isEmpty);
      expect(const BasicStrokeSettings(style: .custom(<double>[8, 16, 24, 32])).dashes, <double>[8, 16, 24, 32]);
    });

    test('settings differing in any property differ', () {
      const BasicStrokeSettings basic = BasicStrokeSettings();
      for (final BasicStrokeSettings other in const <BasicStrokeSettings>[
        BasicStrokeSettings(style: .dashed()),
        BasicStrokeSettings(dashCap: .round),
        BasicStrokeSettings(join: .bevel),
        BasicStrokeSettings(miterAngle: 60),
        BasicStrokeSettings(widthProfile: .eye),
      ]) {
        expect(other == basic, isFalse, reason: '$other');
      }
    });
  });

  group('StrokeWidthProfile', () {
    test('the named profiles have their points', () {
      expect(StrokeWidthProfile.uniform.points, isEmpty);
      expect(StrokeWidthProfile.wedge.points, const <StrokeWidthPoint>[
        StrokeWidthPoint(0, 0.5),
        StrokeWidthPoint(1, 0),
      ]);
      expect(StrokeWidthProfile.taper.points, const <StrokeWidthPoint>[
        StrokeWidthPoint(0, 0.5),
        StrokeWidthPoint(1, 0.1875),
      ]);
      expect(StrokeWidthProfile.quarterTaper.points, const <StrokeWidthPoint>[
        StrokeWidthPoint(0, 0.1875),
        StrokeWidthPoint(0.25, 0.5),
        StrokeWidthPoint(1, 0.1875),
      ]);
      expect(StrokeWidthProfile.eye.points, const <StrokeWidthPoint>[
        StrokeWidthPoint(0, 0),
        StrokeWidthPoint(0.5, 0.5),
        StrokeWidthPoint(1, 0),
      ]);
      expect(StrokeWidthProfile.mirroredTaper.points, const <StrokeWidthPoint>[
        StrokeWidthPoint(0, 0.1875),
        StrokeWidthPoint(0.5, 0.5),
        StrokeWidthPoint(1, 0.1875),
      ]);
    });

    test('a custom profile equals a named one with the same points', () {
      expect(
        const StrokeWidthProfile(<StrokeWidthPoint>[StrokeWidthPoint(0, 0.5), StrokeWidthPoint(1, 0)]),
        StrokeWidthProfile.wedge,
      );
      expect(StrokeWidthProfile.wedge.toString(), 'StrokeWidthProfile.wedge');
    });

    test('a profile overrides a stored dash pattern; a sided stroke stays uniform', () {
      expect(const Stroke.color(HexColor(0), position: .inside).profiled, isFalse);
      const List<Fill> black = <Fill>[.solid(HexColor(0))];
      expect(
        const Stroke(
          fill: black,
          position: .inside,
          settings: .basic(widthProfile: .eye),
        ).profiled,
        isTrue,
      );
      expect(
        const Stroke(
          fill: black,
          position: .inside,
          settings: .basic(widthProfile: .eye),
        ).styled,
        isTrue,
      );
      expect(
        const Stroke(
          fill: black,
          position: .inside,
          settings: .basic(style: .dashed(), widthProfile: .eye),
        ).profiled,
        isTrue,
      );
      expect(
        const Stroke(
          fill: black,
          position: .inside,
          sides: StrokeSides.all(1),
          settings: .basic(widthProfile: .eye),
        ).profiled,
        isFalse,
      );
    });
  });

  group('StrokeSettings.dynamic and .brush', () {
    test('dynamic defaults to a frequency of 75%, a wiggle of 30% and a smoothen of 50%', () {
      const DynamicStrokeSettings dynamic = DynamicStrokeSettings();
      expect((dynamic.frequency, dynamic.wiggle, dynamic.smoothen), (75, 30, 50));
      expect(const StrokeSettings.dynamic(frequency: 300), const DynamicStrokeSettings(frequency: 300));
    });

    test('there are 15 stretch brushes, then 10 scatter brushes', () {
      expect(
        <String>[for (final StrokeBrush b in StrokeBrush.values) b.label],
        <String>[
          'Heist',
          'Blockbuster',
          'Grindhouse',
          'Biopic',
          'Spaghetti Western',
          'Slasher',
          'Hardboiled',
          'Vérité',
          'Epic',
          'Screwball',
          'Rom-com',
          'Noir',
          'Propaganda',
          'Melodrama',
          'New Wave',
          'Bubblegum',
          'Witch house',
          'Shoegaze',
          'Honky-tonk',
          'Screamo',
          'Drone',
          'Doo-wop',
          'Spoken word',
          'Vaporwave',
          'Oi!',
        ],
      );
      expect(StrokeBrush.values.where((StrokeBrush b) => b.type == .stretch).length, 15);
      expect(StrokeBrush.values.indexWhere((StrokeBrush b) => b.type == .scatter), 15);
      expect(StrokeBrush.noir.gap, isNull);
    });

    test('each scatter brush has its own gap, wiggle, size jitter, angular jitter and rotation', () {
      final Map<StrokeBrush, List<double>> own = <StrokeBrush, List<double>>{
        for (final StrokeBrush b in StrokeBrush.values)
          if (b.type == .scatter) b: <double>[b.gap!, b.wiggle!, b.sizeJitter!, b.angularJitter!, b.rotation!],
      };
      expect(own, <StrokeBrush, List<double>>{
        StrokeBrush.bubblegum: <double>[25, 0, 0, 95, 45],
        StrokeBrush.witchHouse: <double>[39, 0, 0, 61, 179],
        StrokeBrush.shoegaze: <double>[37, 0, 11, 180, 0],
        StrokeBrush.honkyTonk: <double>[28, 0, 25, 180, 0],
        StrokeBrush.screamo: <double>[45, 0, 0, 180, 179],
        StrokeBrush.drone: <double>[51, 6, 65, 180, 0],
        StrokeBrush.dooWop: <double>[31, 0, 0, 180, 0],
        StrokeBrush.spokenWord: <double>[25, 0, 0, 30, 0],
        StrokeBrush.vaporwave: <double>[25, 0, 30, 180, 0],
        StrokeBrush.oi: <double>[25, 0, 0, 95, 45],
      });
    });

    test('a brush runs forward and keeps the brush\'s own settings unless set', () {
      const BrushStrokeSettings noir = BrushStrokeSettings(brush: .noir);
      expect(noir.direction, BrushDirection.forward);
      expect(noir.widthProfile, StrokeWidthProfile.uniform);
      expect(
        const StrokeSettings.brush(brush: .noir, direction: .backward),
        const BrushStrokeSettings(brush: .noir, direction: .backward),
      );
      expect(noir == const BrushStrokeSettings(brush: .noir, direction: .backward), isFalse);
      const BrushStrokeSettings drone = BrushStrokeSettings(brush: .drone, gap: 40, rotation: -90);
      expect(drone.gap, 40);
      expect(drone.rotation, -90);
      expect(drone.wiggle, isNull);
      expect(drone == const BrushStrokeSettings(brush: .drone), isFalse);
      expect(const BrushStrokeSettings(brush: .drone) == const BrushStrokeSettings(brush: .shoegaze), isFalse);
    });

    test('the settings are exactly one of basic, dynamic and brush', () {
      String tab(StrokeSettings settings) => switch (settings) {
        BasicStrokeSettings() => 'Basic',
        DynamicStrokeSettings() => 'Dynamic',
        BrushStrokeSettings() => 'Brush',
      };
      expect(
        <String>[tab(const .basic()), tab(const .dynamic()), tab(const .brush(brush: .bubblegum))],
        <String>['Basic', 'Dynamic', 'Brush'],
      );
    });

    test('dynamic and brush settings are drawn with the basic defaults', () {
      const List<Fill> black = <Fill>[.solid(HexColor(0))];
      for (final StrokeSettings settings in const <StrokeSettings>[
        .dynamic(frequency: 300, wiggle: 60, smoothen: 20),
        .brush(brush: .noir, widthProfile: .eye),
        .brush(brush: .drone, gap: 40),
      ]) {
        final Stroke stroke = Stroke(fill: black, weight: 4, position: .center, settings: settings);
        expect(stroke.drawnSettings, const BasicStrokeSettings(), reason: '$settings');
        expect(stroke.styled, isFalse, reason: '$settings');
        expect(stroke.profiled, isFalse, reason: '$settings');
      }
    });

    testWidgets('a dynamic or brush stroke draws as a solid one', (WidgetTester tester) async {
      Future<Uint8List> drawn(StrokeSettings settings) async => (await captureWidget(
        tester,
        Padding(
          padding: const EdgeInsets.all(8),
          child: DesignRectangle(
            width: 60,
            height: 40,
            appearance: const ShapeAppearance(cornerRadius: .all(8)),
            fill: const <Fill>[.solid(HexColor(0xE7EEFF))],
            stroke: Stroke(
              fill: const <Fill>[.solid(HexColor(0x3366CC))],
              weight: 4,
              position: .center,
              settings: settings,
            ),
          ),
        ),
        alignment: Alignment.center,
        premultiplied: true,
      )).rgba;

      final Uint8List solid = await drawn(const .basic());
      final Uint8List dashed = await drawn(const .basic(style: .dashed(dash: 4)));
      expect(dashed, isNot(solid), reason: 'the picture shows the settings it draws');
      expect(await drawn(const .dynamic()), solid);
      expect(await drawn(const .brush(brush: .noir, widthProfile: .wedge)), solid);
      expect(await drawn(const .brush(brush: .drone)), solid);
    });
  });

  group('StrokeStyle.custom', () {
    testWidgets('[0, 8, 0, 4] draws as [8, 4], with any dash cap, all round or side by side', (
      WidgetTester tester,
    ) async {
      Future<Uint8List> drawn(StrokeSettings settings, {StrokeSides? sides, StrokePosition position = .center}) async =>
          (await captureWidget(
            tester,
            Padding(
              padding: const EdgeInsets.all(12),
              child: DesignRectangle(
                width: 100,
                height: 60,
                fill: const <Fill>[.solid(HexColor(0xE7EEFF))],
                stroke: Stroke(
                  fill: const <Fill>[.solid(HexColor(0x3366CC))],
                  weight: 4,
                  position: position,
                  sides: sides,
                  settings: settings,
                ),
              ),
            ),
            alignment: Alignment.center,
            premultiplied: true,
          )).rgba;

      for (final DashCap cap in DashCap.values) {
        for (final StrokePosition position in StrokePosition.values) {
          for (final StrokeSides? sides in const <StrokeSides?>[
            null,
            StrokeSides(top: 1, right: 6, bottom: 3, left: 2),
          ]) {
            final String reason = '$cap, $position, ${sides ?? 'all round'}';
            expect(
              await drawn(
                BasicStrokeSettings(style: const .custom(<double>[0, 8, 0, 4]), dashCap: cap),
                sides: sides,
                position: position,
              ),
              await drawn(
                BasicStrokeSettings(style: const .custom(<double>[8, 4]), dashCap: cap),
                sides: sides,
                position: position,
              ),
              reason: reason,
            );
          }
        }
      }
      expect(
        await drawn(const BasicStrokeSettings(style: .custom(<double>[0, 8]))),
        isNot(await drawn(const BasicStrokeSettings())),
        reason: '[0, g] is dashed',
      );
    });
  });
}
