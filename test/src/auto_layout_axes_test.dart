import 'package:design_widgets/rendering.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

/// [layOutAutoLayout], the auto layout a frame lays its layers out by: wrapping, turned texts, a text filling a row,
/// baselines, hugging what a stretched layer needs and layers out of the flow.
void main() {
  test('its layers in a column set to wrap, hugging its width; hugging its height, on one line', () {
    List<AutoLayoutItem> layers(List<double> widths) => <AutoLayoutItem>[
      for (final double w in widths) AutoLayoutItem(size: Size(w, 30)),
    ];
    final (:double width, :double height, :List<AutoLayoutPlace?> placed) = layOutAutoLayout(
      const AutoLayoutAxes(
        direction: .vertical,
        wrap: true,
        gap: 5,
        gapBetweenRows: 8,
        acrossAlignment: .center,
        hugsAcross: true,
      ),
      layers(<double>[20, 10, 30, 16, 12]),
      size: const Size(50, 100),
    );
    expect((width, height), (54, 100));
    expect(
      <Offset>[for (final AutoLayoutPlace? p in placed) p!.offset],
      const <Offset>[Offset(5, 0), Offset(10, 35), Offset(0, 70), Offset(38, 0), Offset(40, 35)],
    );
    final ({double width, double height, List<AutoLayoutPlace?> placed}) hugging = layOutAutoLayout(
      const AutoLayoutAxes(direction: .vertical, wrap: true, gap: 5, gapBetweenRows: 8, hugsAlong: true),
      layers(<double>[20, 20, 20, 20, 20]),
      size: const Size(50, 100),
    );
    expect((hugging.width, hugging.height, hugging.placed.last!.offset), (50, 170, const Offset(0, 140)));
  });

  test('stretched in a wrapped line a layer takes the line\'s room, counting only its least there', () {
    final (width: _, height: _, :List<AutoLayoutPlace?> placed) = layOutAutoLayout(
      const AutoLayoutAxes(direction: .horizontal, wrap: true, gap: 5, gapBetweenRows: 8),
      const <AutoLayoutItem>[
        AutoLayoutItem(size: Size(50, 10)),
        AutoLayoutItem(size: Size(30, 50), fillsAcross: true),
        AutoLayoutItem(size: Size(50, 20)),
        AutoLayoutItem(size: Size(30, 5), fillsAcross: true, limits: SizeLimits(minHeight: 25)),
      ],
      size: const Size(120, 200),
    );
    expect(
      <Rect>[for (final AutoLayoutPlace? p in placed) p!.offset & p.size],
      const <Rect>[
        Rect.fromLTWH(0, 0, 50, 10),
        Rect.fromLTWH(55, 0, 30, 10),
        Rect.fromLTWH(0, 18, 50, 20),
        Rect.fromLTWH(55, 18, 30, 25),
      ],
    );
  });

  test('spread lines never overlap, and touch while the frame hugs them', () {
    for (final (bool hugs, double size) in <(bool, double)>[(false, 50), (true, 80)]) {
      final (:double width, :double height, :List<AutoLayoutPlace?> placed) = layOutAutoLayout(
        AutoLayoutAxes(
          direction: .vertical,
          wrap: true,
          gap: 5,
          gapBetweenRows: 8,
          autoGapBetweenRows: true,
          hugsAcross: hugs,
        ),
        const <AutoLayoutItem>[
          AutoLayoutItem(size: Size(40, 30)),
          AutoLayoutItem(size: Size(40, 30)),
          AutoLayoutItem(size: Size(40, 30)),
        ],
        size: const Size(50, 70),
      );
      expect((width, height, placed.last!.offset), (size, 70, const Offset(40, 0)));
    }
  });

  group('a turned text the layout makes longer or shorter', () {
    // "Hello world wraps here" in Inter 12: one line from 131 wide, two from 63, else four.
    AutoLayoutRewrapped lines(double width) => (height: width >= 131 ? 15 : (width >= 63 ? 30 : 60), baseline: null);
    AutoLayoutItem text(double rotation, {bool along = false, bool across = false}) {
      final FrameParentData turning = FrameParentData()..rotation = rotation;
      return AutoLayoutItem(
        size: const Size(80, 30),
        fillsAlong: along,
        fillsAcross: across,
        turn: AutoLayoutTurn(rotation: rotation, boxOf: turning.turnedBox),
        rewrap: lines,
        contentAcross: (double width) => lines(width).height,
      );
    }

    test('its width made, it takes the height of its lines there, and its box follows', () {
      for (final (double room, Size own, Offset at, double tall) in <(double, Size, Offset, double)>[
        (200, const Size(160, 15), const Offset(6.968, 80), 92.990),
        (150, const Size(110, 30), const Offset(-0.131, 55), 80.981),
      ]) {
        final (width: _, :double height, :List<AutoLayoutPlace?> placed) = layOutAutoLayout(
          const AutoLayoutAxes(direction: .horizontal, gap: 10, hugsAcross: true),
          <AutoLayoutItem>[text(30, along: true), const AutoLayoutItem(size: Size(30, 40))],
          size: Size(room, 100),
        );
        final AutoLayoutPlace t = placed.first!;
        expect((t.size, t.widthSet, t.heightSet), (own, true, false));
        expect(t.offset.dx, closeTo(at.dx, 0.001));
        expect(t.offset.dy, closeTo(at.dy, 0.001));
        expect(height, closeTo(tall, 0.001));
      }
    });

    test('its height made, it is that tall, its width kept', () {
      final (width: _, :double height, :List<AutoLayoutPlace?> placed) = layOutAutoLayout(
        const AutoLayoutAxes(direction: .horizontal, gap: 10, hugsAcross: true),
        <AutoLayoutItem>[text(90, along: true), const AutoLayoutItem(size: Size(30, 40))],
        size: const Size(200, 100),
      );
      final AutoLayoutPlace t = placed.first!;
      expect(
        (t.size, t.offset, height, t.widthSet, t.heightSet),
        (const Size(80, 160), const Offset(0, 80), 80, false, true),
      );
    });

    test('stretched across a row hugging its height, it needs its lines at its own width until they settle', () {
      final (width: _, :double height, :List<AutoLayoutPlace?> placed) = layOutAutoLayout(
        const AutoLayoutAxes(direction: .horizontal, gap: 10, hugsAcross: true),
        <AutoLayoutItem>[text(90, across: true), const AutoLayoutItem(size: Size(30, 40))],
        size: const Size(200, 100),
      );
      final AutoLayoutPlace t = placed.first!;
      expect(
        (t.size, t.offset, height, t.widthSet, t.heightSet),
        (const Size(60, 60), const Offset(0, 60), 60, true, false),
      );
    });
  });

  test('a text filling a row takes the room left, and the height of its lines there', () {
    final List<double> asked = <double>[];
    final (:double width, :double height, :List<AutoLayoutPlace?> placed) = layOutAutoLayout(
      const AutoLayoutAxes(direction: .horizontal, hugsAcross: true),
      <AutoLayoutItem>[
        AutoLayoutItem(
          size: const Size(58, 17),
          fillsAlong: true,
          rewrap: (double at) {
            asked.add(at);
            return (height: 34, baseline: null);
          },
        ),
        const AutoLayoutItem(size: Size(30, 15)),
        const AutoLayoutItem(size: Size(20, 40)),
      ],
      size: const Size(200, 10),
    );
    expect(asked, <double>[150]);
    expect((width, height), (200, 40));
    expect(
      <Rect>[for (final AutoLayoutPlace? p in placed) p!.offset & p.size],
      <Rect>[
        const Rect.fromLTWH(0, 0, 150, 34),
        const Rect.fromLTWH(150, 0, 30, 15),
        const Rect.fromLTWH(180, 0, 20, 40),
      ],
    );
  });

  test('a row lines its texts up by their first baselines, any other layer by its bottom', () {
    final (:double width, :double height, :List<AutoLayoutPlace?> placed) = layOutAutoLayout(
      const AutoLayoutAxes(direction: .horizontal, acrossAlignment: .baseline, hugsAlong: true, hugsAcross: true),
      const <AutoLayoutItem>[
        AutoLayoutItem(size: Size(58, 29), baseline: 23),
        AutoLayoutItem(size: Size(30, 15), baseline: 12),
        AutoLayoutItem(size: Size(20, 40)),
      ],
      size: const Size(10, 10),
    );
    expect((width, height), (108, 46));
    expect(
      <Offset>[for (final AutoLayoutPlace? p in placed) p!.offset],
      const <Offset>[Offset(0, 17), Offset(58, 28), Offset(88, 0)],
    );
  });

  test('a row hugging its height makes room for what a stretched layer\'s content needs', () {
    final List<double> asked = <double>[];
    final (:double width, :double height, :List<AutoLayoutPlace?> placed) = layOutAutoLayout(
      const AutoLayoutAxes(direction: .horizontal, hugsAlong: true, hugsAcross: true),
      <AutoLayoutItem>[
        AutoLayoutItem(
          size: const Size(10, 100),
          fillsAcross: true,
          contentAcross: (double along) {
            asked.add(along);
            return 47;
          },
        ),
        const AutoLayoutItem(size: Size(10, 30)),
        // An auto layout frame hugging its own layers down isn't stretched: it keeps hugging them.
        const AutoLayoutItem(size: Size(10, 40), fillsAcross: true, hugsHeight: true),
      ],
      size: const Size(10, 10),
    );
    expect(asked.toSet(), <double>{10});
    expect((width, height), (30, 47));
    expect(
      <Size>[for (final AutoLayoutPlace? p in placed) p!.size],
      const <Size>[Size(10, 47), Size(10, 30), Size(10, 40)],
    );
  });

  test('a layer out of the flow has no place, and takes no room', () {
    final (:double width, :double height, :List<AutoLayoutPlace?> placed) = layOutAutoLayout(
      const AutoLayoutAxes(direction: .horizontal, gap: 5, hugsAlong: true, hugsAcross: true),
      const <AutoLayoutItem>[
        AutoLayoutItem(size: Size(30, 20)),
        AutoLayoutItem(size: Size(10, 50), inFlow: false),
        AutoLayoutItem(size: Size(30, 20)),
      ],
      size: const Size(200, 60),
    );
    expect((width, height), (65, 20));
    expect(placed[1], isNull);
    expect(placed[2]!.offset, const Offset(35, 0));
  });

  test(
    'a wrapped line ends where its last layer does: layers that fill count 1 long, wherever a negative gap puts them',
    () {
      List<AutoLayoutPlace?> laid(double last) => layOutAutoLayout(
        const AutoLayoutAxes(direction: .horizontal, wrap: true, gap: -16, gapBetweenRows: 4),
        <AutoLayoutItem>[
          const AutoLayoutItem(size: Size(80, 20)),
          const AutoLayoutItem(size: Size(20, 20), fillsAlong: true),
          const AutoLayoutItem(size: Size(20, 20), fillsAlong: true),
          AutoLayoutItem(size: Size(last, 20)),
        ],
        size: const Size(100, 100),
      ).placed;
      List<Rect> rects(double last) => <Rect>[for (final AutoLayoutPlace? p in laid(last)) p!.offset & p.size];
      expect(rects(40), const <Rect>[
        Rect.fromLTWH(0, 0, 80, 20),
        Rect.fromLTWH(64, 0, 14, 20),
        Rect.fromLTWH(62, 0, 14, 20),
        Rect.fromLTWH(60, 0, 40, 20),
      ]);
      // 80 - 16 + 1 - 16 + 1 - 16 + 66 is the room exactly.
      expect(rects(66).last, const Rect.fromLTWH(34, 0, 66, 20));
      expect(rects(66.5).last, const Rect.fromLTWH(0, 24, 66.5, 20));
    },
  );

  test('a wrap hugging along breaks its lines at the max that holds it shorter than its layers', () {
    ({double width, double height, List<AutoLayoutPlace?> placed}) laid(SizeLimits limits, {AutoLayoutItem? second}) =>
        layOutAutoLayout(
          const AutoLayoutAxes(direction: .horizontal, wrap: true, gap: 5, gapBetweenRows: 8, hugsAlong: true),
          <AutoLayoutItem>[
            const AutoLayoutItem(size: Size(30, 20)),
            second ?? const AutoLayoutItem(size: Size(30, 20)),
            const AutoLayoutItem(size: Size(30, 20)),
            const AutoLayoutItem(size: Size(30, 20)),
          ],
          size: const Size(200, 80),
          limits: limits,
        );
    final ({double width, double height, List<AutoLayoutPlace?> placed}) held = laid(const SizeLimits(maxWidth: 100));
    expect(held.width, 100);
    expect(
      <Offset>[for (final AutoLayoutPlace? p in held.placed) p!.offset],
      const <Offset>[Offset.zero, Offset(35, 0), Offset(70, 0), Offset(0, 28)],
    );
    expect(laid(const SizeLimits(maxWidth: 134.5)).placed.last!.offset, const Offset(0, 28));
    // As long as its layers, or held longer, it stays on one line.
    expect(
      (laid(const SizeLimits(maxWidth: 135)).width, laid(const SizeLimits(maxWidth: 135)).placed.last!.offset),
      (135, const Offset(105, 0)),
    );
    expect(
      (laid(const SizeLimits(minWidth: 200)).width, laid(const SizeLimits(minWidth: 200)).placed.last!.offset),
      (200, const Offset(105, 0)),
    );
    // A text that fills counts as its content where the lines break, then takes what its line has left.
    final List<AutoLayoutPlace?> withText = laid(
      const SizeLimits(maxWidth: 100),
      second: const AutoLayoutItem(size: Size(61, 14), fillsAlong: true, text: true, least: Size(61, 14)),
    ).placed;
    expect(
      <Rect>[for (final AutoLayoutPlace? p in withText) p!.offset & p.size],
      const <Rect>[
        Rect.fromLTWH(0, 0, 30, 20),
        Rect.fromLTWH(35, 0, 65, 14),
        Rect.fromLTWH(0, 28, 30, 20),
        Rect.fromLTWH(35, 28, 30, 20),
      ],
    );
  });

  test('a frame that keeps hugging, set to fill across a wrap, counts in its line by its least and keeps its size', () {
    const AutoLayoutItem column = AutoLayoutItem(size: Size(10, 40), fillsAcross: true, hugsHeight: true);
    ({double width, double height, List<AutoLayoutPlace?> placed}) laid(
      List<AutoLayoutItem> items, {
      bool hugs = false,
    }) => layOutAutoLayout(
      AutoLayoutAxes(direction: .horizontal, wrap: true, gapBetweenRows: 8, hugsAcross: hugs),
      items,
      size: const Size(200, 100),
    );
    const List<AutoLayoutItem> beside = <AutoLayoutItem>[
      AutoLayoutItem(size: Size(50, 10)),
      column,
      AutoLayoutItem(size: Size(180, 20)),
    ];
    expect(
      <Rect>[for (final AutoLayoutPlace? p in laid(beside).placed) p!.offset & p.size],
      const <Rect>[Rect.fromLTWH(0, 0, 50, 10), Rect.fromLTWH(50, 0, 10, 40), Rect.fromLTWH(0, 18, 180, 20)],
    );
    // Alone on its line: 1, or its padding.
    expect(
      laid(const <AutoLayoutItem>[column, AutoLayoutItem(size: Size(195, 20))]).placed.last!.offset,
      const Offset(0, 9),
    );
    expect(
      laid(const <AutoLayoutItem>[
        AutoLayoutItem(size: Size(10, 47), fillsAcross: true, hugsHeight: true, least: Size(0, 7)),
        AutoLayoutItem(size: Size(195, 20)),
      ]).placed.last!.offset,
      const Offset(0, 15),
    );
    // A wrap hugging across makes room for it.
    expect((laid(beside, hugs: true).height, laid(beside, hugs: true).placed.last!.offset), (68, const Offset(0, 48)));
  });

  test('a text stretched across a column that hugs needs its Auto width only where nothing else gives the room', () {
    final AutoLayoutItem text = AutoLayoutItem(
      size: const Size(40, 48),
      fillsAcross: true,
      text: true,
      least: const Size(87, 48),
      rewrap: (double width) => (height: width >= 87 ? 16 : (width >= 30 ? 64 : 176), baseline: null),
    );
    ({double width, double height, List<AutoLayoutPlace?> placed}) laid(
      List<AutoLayoutItem> items, {
      bool wrap = false,
      bool hugs = true,
      double height = 114,
    }) => layOutAutoLayout(
      AutoLayoutAxes(direction: .vertical, wrap: wrap, hugsAcross: hugs),
      items,
      size: Size(190, height),
    );
    expect(
      (laid(<AutoLayoutItem>[text]).width, laid(<AutoLayoutItem>[text]).placed.single!.size),
      (87, const Size(87, 16)),
    );
    expect(laid(<AutoLayoutItem>[text], wrap: true).width, 87);
    final List<AutoLayoutItem> beside = <AutoLayoutItem>[text, const AutoLayoutItem(size: Size(30, 20))];
    expect((laid(beside).width, laid(beside).placed.first!.size), (30, const Size(30, 64)));
    // On a line of its own beside another line.
    final List<AutoLayoutItem> lines = <AutoLayoutItem>[text, const AutoLayoutItem(size: Size(30, 50))];
    expect(
      (laid(lines, wrap: true, height: 60).width, laid(lines, wrap: true, height: 60).placed.last!.offset),
      (117, const Offset(87, 0)),
    );
    // A column that doesn't hug gives it only its line's room.
    expect(laid(lines, wrap: true, hugs: false, height: 60).placed.first!.size, const Size(1, 176));
  });

  test('where a line\'s break hangs on the size a turned layer is stretched to, the lines break at its last size', () {
    AutoLayoutTurn turned(double degrees) =>
        AutoLayoutTurn(rotation: degrees, boxOf: (FrameParentData()..rotation = degrees).turnedBox);
    List<AutoLayoutPlace?> laid(double width) => layOutAutoLayout(
      const AutoLayoutAxes(direction: .vertical, wrap: true, alongAlignment: .spaceEvenly, acrossAlignment: .center),
      <AutoLayoutItem>[
        AutoLayoutItem(size: const Size(21, 20), turn: turned(46)),
        const AutoLayoutItem(size: Size(30, 20)),
        AutoLayoutItem(size: Size(width, 54.39), fillsAcross: true, turn: turned(30)),
      ],
      size: const Size(200, 100),
    ).placed;
    // Stretched to the first line's 30 it no longer fits there; alone on a second line it would be 1 wide and fit
    // the first again. It keeps the 30, on a second line that counts 1 across.
    for (final double from in <double>[47, 30, 100]) {
      final List<AutoLayoutPlace?> placed = laid(from);
      expect(placed[2]!.size, const Size(30, 54.39), reason: 'from $from');
      expect(placed[1]!.offset.dx, closeTo(84.5, 1e-3), reason: 'from $from');
      expect(placed[1]!.offset.dy, closeTo(63, 1e-3), reason: 'from $from');
      expect(placed[2]!.offset.dx, closeTo(88.412, 1e-3), reason: 'from $from');
      expect(placed[2]!.offset.dy, closeTo(33.948, 1e-3), reason: 'from $from');
    }
    // From 1 wide it ends the other way round: 1 wide, on the first line.
    final List<AutoLayoutPlace?> narrow = laid(1);
    expect(narrow[2]!.size, const Size(1, 54.39));
    expect(narrow[1]!.offset.dx, closeTo(85, 1e-3));
    expect(narrow[1]!.offset.dy, closeTo(30.698, 1e-3));
    expect(narrow[2]!.offset.dx, closeTo(85.969, 1e-3));
    expect(narrow[2]!.offset.dy, closeTo(52.047, 1e-3));
  });
}
