import 'dart:math' as math;
import 'dart:typed_data';

import 'package:design_widgets/design_widgets.dart';
import 'package:design_widgets/rendering.dart' show CornerRadiusRendering, FrameParentData, RenderDesignFrame;
import 'package:design_widgets/src/backdrop_handoff.dart';
import 'package:design_widgets/src/backdrop_paint_scope.dart';
import 'package:design_widgets/src/blend_drawing.dart' show DrawingSoFar, paintDesignMixed;
import 'package:design_widgets/src/content_effects.dart' show RenderContentEffects;
import 'package:design_widgets/src/design_shaders.dart' show blendProgram;
import 'package:design_widgets/src/frame_parent_data.dart' show FrameChildRole, FrameChildRoleAccess;
import 'package:design_widgets/src/layer_composite.dart' show RenderLayerComposite;
import 'package:design_widgets/src/render_work_counts.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/pixels.dart';

/// A layer that counts its paints, mixed by [mode] (null for none) in the frame holding it.
final class _Counted extends LeafRenderObjectWidget {
  const _Counted(this.counter, this.color, {this.mode});

  final List<int> counter;
  final Color color;
  final LayerBlendMode? mode;

  @override
  _RenderCounted createRenderObject(BuildContext context) => _RenderCounted(counter, color, mode);
}

final class _RenderCounted extends RenderBox implements RenderDesignBlended {
  _RenderCounted(this.counter, this.color, this.designBlendMode);

  final List<int> counter;
  final Color color;

  @override
  final LayerBlendMode? designBlendMode;

  @override
  void performLayout() => size = constraints.constrain(const Size(20, 20));

  @override
  void paint(PaintingContext context, Offset offset) {
    counter[0]++;
    context.canvas.drawRect(offset & size, Paint()..color = color);
  }
}

/// A layer a glass-free drawing paints itself, as it paints a frame, whose paint fails there while [throwing].
final class _ThrowsWithoutGlasses extends LeafRenderObjectWidget {
  const _ThrowsWithoutGlasses(this.throwing);

  final bool throwing;

  @override
  _RenderThrowsWithoutGlasses createRenderObject(BuildContext context) => _RenderThrowsWithoutGlasses(throwing);

  @override
  void updateRenderObject(BuildContext context, _RenderThrowsWithoutGlasses renderObject) =>
      renderObject.throwing = throwing;
}

final class _RenderThrowsWithoutGlasses extends RenderBox implements PaintsOutsideRetainedLayer {
  _RenderThrowsWithoutGlasses(this._throwing);

  bool _throwing;
  set throwing(bool value) {
    if (_throwing == value) return;
    _throwing = value;
    markNeedsPaint();
  }

  @override
  void performLayout() => size = constraints.constrain(const Size(10, 10));

  @override
  void paint(PaintingContext context, Offset offset) {
    if (_throwing && omittedBackdropEffectsIn(context).keeping(.glass) != .none) throw StateError('painting failed');
    context.canvas.drawRect(offset & size, Paint()..color = const Color(0xFF30A050));
  }
}

const Fill _gray = .solid(HexColor(0x808080));

Widget _rectangle(int rgb, double width, double height, {LayerBlendMode blendMode = .passThrough}) => DesignRectangle(
  width: width,
  height: height,
  appearance: ShapeAppearance(blendMode: blendMode),
  fill: <Fill>[.solid(HexColor(rgb))],
);

/// [count] layers mixed by Soft light and Plus darker in turn, overlapping, a plain layer under each.
Widget _mixed(int count) => DesignFrame(
  width: 64,
  height: 48,
  fill: const <Fill>[_gray],
  children: <Widget>[
    for (int i = 0; i < count; i++) ...<Widget>[
      FrameChild(x: 2 + 9.0 * i, y: 3 + 4.0 * i, child: _rectangle(0x3060C0 + 0x201000 * i, 14, 10)),
      FrameChild(
        x: 6 + 9.0 * i,
        y: 6 + 5.0 * i,
        child: _rectangle(0xE0A040 - 0x102030 * i, 24, 18, blendMode: i.isEven ? .softLight : .plusDarker),
      ),
    ],
  ],
);

/// What a frame draws for each setup, as straight RGBA, by the name the expected pixels are kept under.
final Map<String, Widget> scenes = <String, Widget>{
  'one mixed layer': _mixed(1),
  'two mixed layers': _mixed(2),
  'four mixed layers': _mixed(4),
  'a mixed layer in a frame left at Pass through mixes with what the frame around it drew': DesignFrame(
    width: 64,
    height: 48,
    fill: const <Fill>[_gray],
    children: <Widget>[
      FrameChild(x: 4, y: 4, child: _rectangle(0x2040A0, 30, 30)),
      FrameChild(
        x: 10,
        y: 8,
        child: DesignFrame(
          width: 44,
          height: 34,
          children: <Widget>[
            FrameChild(x: 2, y: 2, child: _rectangle(0x40C040, 12, 12)),
            FrameChild(x: 6, y: 6, child: _rectangle(0xF08020, 30, 20, blendMode: .softLight)),
          ],
        ),
      ),
      FrameChild(x: 20, y: 20, child: _rectangle(0x9050E0, 30, 20, blendMode: .plusDarker)),
    ],
  ),
  'a turned mixed layer, unclipped, first on top': DesignFrame(
    width: 64,
    height: 48,
    fill: const <Fill>[_gray],
    clipContent: false,
    autoLayout: const AutoLayout(
      direction: .horizontal,
      gap: -10,
      leftPadding: 4,
      topPadding: 6,
      canvasStacking: .firstOnTop,
    ),
    children: <Widget>[
      FrameChild(rotation: 20, child: _rectangle(0xE0A040, 24, 18, blendMode: .softLight)),
      FrameChild(child: _rectangle(0x3060C0, 24, 30)),
      FrameChild(child: _rectangle(0x20B090, 20, 20, blendMode: .plusDarker)),
    ],
  ),
  'a background blur and a glass after mixed layers': DesignFrame(
    width: 64,
    height: 48,
    fill: const <Fill>[.solid(HexColor(0xFFFFFF))],
    children: <Widget>[
      FrameChild(child: _rectangle(0x000000, 20, 48)),
      FrameChild(x: 40, child: _rectangle(0x000000, 6, 48)),
      FrameChild(x: 4, y: 4, child: _rectangle(0xE04020, 30, 20, blendMode: .softLight)),
      const FrameChild(
        x: 10,
        y: 10,
        child: DesignRectangle(
          width: 30,
          height: 20,
          fill: <Fill>[.solid(HexColor(0xFFFFFF, opacity: 50))],
          effects: <ShapeEffect>[BackgroundBlur(UniformBlur(4))],
        ),
      ),
      FrameChild(x: 24, y: 20, child: _rectangle(0x2080E0, 30, 20, blendMode: .plusDarker)),
      const FrameChild(
        x: 30,
        y: 18,
        child: DesignFrame(
          width: 30,
          height: 26,
          effects: <ShapeEffect>[Glass(light: GlassLight(intensity: 0), dispersion: 0, frost: 2)],
        ),
      ),
      const FrameChild(
        x: 2,
        y: 30,
        child: DesignFrame(
          width: 30,
          height: 16,
          effects: <ShapeEffect>[BackgroundBlur(UniformBlur(3))],
          children: <Widget>[
            FrameChild(
              x: 4,
              y: 4,
              child: DesignRectangle(width: 10, height: 8, fill: <Fill>[.solid(HexColor(0x00FF00, opacity: 40))]),
            ),
          ],
        ),
      ),
    ],
  ),
};

/// [scene] in [size] at [ratio] device pixels a logical pixel, as straight RGBA.
Future<Uint8List> drawnScene(
  WidgetTester tester,
  Widget scene, {
  double ratio = 1,
  Size size = const Size(64, 48),
}) async {
  tester.view.devicePixelRatio = ratio;
  addTearDown(tester.view.resetDevicePixelRatio);
  return (await captureWidget(tester, scene, size: size, pixelRatio: ratio)).rgba;
}

/// Repaints all preceding layers whenever a blend or a backdrop needs them, independently of the frame's retained
/// drawing. Both routes use the current shaders, so a shader change cannot leave an obsolete reference picture.
final class _Replayed extends SingleChildRenderObjectWidget {
  const _Replayed(Widget scene, this.ratio) : super(child: scene);

  final double ratio;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderReplayed(ratio);
}

final class _LeftClip extends CustomClipper<Rect> {
  const _LeftClip();

  @override
  Rect getClip(Size size) => Rect.fromLTWH(0, 0, 47, size.height);

  @override
  bool shouldReclip(covariant _LeftClip oldClipper) => false;
}

Widget _frameUnderAncestor({required bool turned, LayerBlendMode mode = .plusDarker}) => DesignFrame(
  width: 50,
  height: 50,
  fill: const <Fill>[.solid(HexColor(0xFFFFFF))],
  children: <Widget>[
    FrameChild(
      x: 15,
      y: turned ? 42 : 12,
      rotation: turned ? 90 : 0,
      child: _rectangle(0x0000FF, 40, 40, blendMode: mode),
    ),
    FrameChild(x: 42, y: 30, child: _rectangle(0x00FF00, 15, 10)),
  ],
);

typedef _ReplayStep = List<({RenderDesignFrame frame, RenderBox child})>;

final class _RenderReplayed extends RenderProxyBox {
  _RenderReplayed(this.ratio);

  final double ratio;

  static RenderDesignFrame? _frameIn(RenderBox? box) {
    while (box != null) {
      if (box is RenderDesignFrame) return box;
      // A frame that passes through is taken apart, though it hands what's below it on to its own layers.
      if (box is RenderLayerComposite && box.drawsAsOwnLayer ||
          box is RenderContentEffects && box.draws ||
          backdroppedIn(box) is! RenderDesignFrame?) {
        return null;
      }
      box = box is RenderProxyBox ? box.child : null;
    }
    return null;
  }

  static Iterable<_ReplayStep> _steps(RenderDesignFrame frame) sync* {
    final List<RenderBox> children = <RenderBox>[];
    frame.visitChildren((RenderObject child) => children.add(child as RenderBox));
    for (final FrameChildRole role in const <FrameChildRole>[.background, .content, .outline]) {
      Iterable<RenderBox> ordered = children.where(
        (RenderBox child) => (child.parentData! as FrameParentData).role == role,
      );
      if (role == .content && frame.autoLayout?.canvasStacking == .firstOnTop) ordered = ordered.toList().reversed;
      for (final RenderBox child in ordered) {
        final RenderDesignFrame? inner = role == .content ? _frameIn(child) : null;
        if (inner == null) {
          yield <({RenderDesignFrame frame, RenderBox child})>[(frame: frame, child: child)];
        } else {
          for (final _ReplayStep inside in _steps(inner)) {
            yield <({RenderDesignFrame frame, RenderBox child})>[(frame: frame, child: child), ...inside];
          }
        }
      }
    }
  }

  void _paintStep(PaintingContext context, Offset offset, _ReplayStep step, [int at = 0]) {
    if (at == step.length) {
      final RenderBox leaf = step.last.child;
      context.pushTransform(
        true,
        offset,
        leaf.getTransformTo(this),
        (PaintingContext c, Offset o) => c.paintChild(leaf, o),
      );
      return;
    }
    final (:RenderDesignFrame frame, :RenderBox child) = step[at];
    void inside(PaintingContext c, Offset o) => _paintStep(c, o, step, at + 1);
    if (!frame.clipContent || (child.parentData! as FrameParentData).role != .content) {
      return inside(context, offset);
    }
    final Path outline = Path()..addRRect(frame.cornerRadius.toRRect(Offset.zero & frame.size));
    final Path clip = outline.transform(frame.getTransformTo(this).storage);
    context.pushClipPath(true, offset, clip.getBounds(), clip, inside);
  }

  void _paintUntil(PaintingContext context, Offset offset, List<_ReplayStep> steps, int end) {
    for (int i = 0; i < end; i++) {
      final _ReplayStep step = steps[i];
      final RenderBox leaf = step.last.child;
      final RenderDesignBackdropped? target = backdroppedIn(leaf);
      final LayerBlendMode? mode = leaf is RenderDesignBlended ? (leaf as RenderDesignBlended).designBlendMode : null;
      void layer(PaintingContext c, Offset o) => _paintStep(c, o, step);
      if (target == null && mode == null) {
        layer(context, offset);
        continue;
      }
      final DrawingSoFar previous = DrawingSoFar(context, paintBounds.shift(offset));
      _paintUntil(previous, offset, steps, i);
      if (target != null) {
        paintHandingBackdrop(
          context,
          offset,
          sources: <BackdropEffects, DrawingSoFar>{.none: previous},
          owner: this,
          target: target,
          paintLayer: layer,
        );
        previous.discard();
      } else {
        paintDesignMixed(
          previous,
          offset,
          program: blendProgram!,
          blendMode: mode!,
          area: MatrixUtils.transformRect(leaf.getTransformTo(this), leaf.paintBounds),
          devicePixelRatio: ratio,
          above: layer,
        );
        previous.drawOnScreen();
      }
    }
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final RenderDesignFrame frame = _frameIn(child)!;
    final List<_ReplayStep> steps = _steps(frame).toList();
    _paintUntil(context, offset, steps, steps.length);
  }
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await DesignShaders.load();
  });

  testWidgets('a MediaQuery ratio does not change a glass frame on a 1x view', (WidgetTester tester) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetDevicePixelRatio);

    const Widget scene = DesignFrame(
      width: 64,
      height: 48,
      fill: <Fill>[.solid(HexColor(0x303030))],
      children: <Widget>[
        FrameChild(x: 0.4, child: DesignRectangle(width: 25.3, height: 48, fill: <Fill>[.solid(HexColor(0xFF5500))])),
        FrameChild(x: 8.7, y: 5.2, child: DesignFrame(width: 35, height: 30, effects: <ShapeEffect>[Glass(frost: 2)])),
      ],
    );

    final Uint8List expected = await drawnScene(tester, scene);
    final Uint8List overridden = await drawnScene(
      tester,
      const MediaQuery(data: MediaQueryData(devicePixelRatio: 3), child: scene),
    );
    await tester.pumpWidget(const SizedBox.shrink());
    expect(overridden, orderedEquals(expected));
  });

  group('a frame that reads below', () {
    const Glass glass = Glass(light: GlassLight(intensity: 0), dispersion: 0, frost: 2);
    const Key sibling = ValueKey<String>('sibling');

    Widget scene(Widget effect, {Widget? under, Widget? beside}) => Align(
      alignment: .topLeft,
      child: Stack(
        alignment: .topLeft,
        children: <Widget>[
          DesignFrame(
            width: 60,
            height: 48,
            fill: const <Fill>[_gray],
            children: <Widget>[
              FrameChild(x: 8, y: 8, child: under ?? _rectangle(0x2050C0, 20, 20)),
              FrameChild(x: 12, y: 12, child: effect),
            ],
          ),
          if (beside != null) Positioned(left: 70, child: beside),
        ],
      ),
    );

    const Widget glassShape = DesignRectangle(width: 24, height: 20, effects: <ShapeEffect>[glass]);

    testWidgets('a throw in a glass-free drawing leaves the next glass visible', (tester) async {
      // The upper glass is over a glass, so the layers under it are painted again without their glasses.
      Widget glasses({required bool throwing, bool glazed = true}) => DesignFrame(
        width: 60,
        height: 48,
        fill: const <Fill>[_gray],
        children: <Widget>[
          FrameChild(x: 8, y: 8, child: _rectangle(0x2050C0, 20, 20)),
          FrameChild(x: 12, y: 12, child: glazed ? glassShape : const DesignRectangle(width: 24, height: 20)),
          FrameChild(x: 2, y: 2, child: _ThrowsWithoutGlasses(throwing)),
          FrameChild(x: 20, y: 16, child: glazed ? glassShape : const DesignRectangle(width: 24, height: 20)),
        ],
      );

      final Uint8List expected = await drawnScene(tester, glasses(throwing: false));
      expect(expected, isNot(orderedEquals(await drawnScene(tester, glasses(throwing: false, glazed: false)))));

      await tester.pumpWidget(const SizedBox.shrink());
      await drawnScene(tester, glasses(throwing: true));
      expect(tester.takeException(), isStateError);
      expect(await drawnScene(tester, glasses(throwing: false)), orderedEquals(expected));
    });

    final Map<String, Widget> layers = <String, Widget>{
      'glass': glassShape,
      'background blur': const DesignRectangle(
        width: 24,
        height: 20,
        fill: <Fill>[.solid(HexColor(0xFFFFFF, opacity: 50))],
        effects: <ShapeEffect>[BackgroundBlur(UniformBlur(4))],
      ),
      'Plus darker': _rectangle(0xE0B080, 24, 20, blendMode: .plusDarker),
      'Soft light': _rectangle(0xE0B080, 24, 20, blendMode: .softLight),
    };
    for (final MapEntry<String, Widget>(:key, :value) in layers.entries) {
      testWidgets('a sibling repaint takes no more offscreen pictures for $key', (tester) async {
        final List<int> paints = <int>[0];
        final int before = debugRenderWorkCounts.offscreenPictures;
        await tester.pumpWidget(
          scene(
            value,
            beside: SizedBox(key: sibling, child: _Counted(paints, const Color(0xFF20A060))),
          ),
        );
        final int first = debugRenderWorkCounts.offscreenPictures;
        expect(first, greaterThan(before), reason: 'the effect drew');
        expect(paints.single, 1);
        tester.renderObject<RenderBox>(find.byKey(sibling)).markNeedsPaint();
        await tester.pump();
        expect(paints.single, 2);
        expect(debugRenderWorkCounts.offscreenPictures - first, 0);
      });
    }

    for (final bool composites in <bool>[false, true]) {
      testWidgets('glass draws again when its ${composites ? 'compositing' : 'plain'} backdrop changes', (
        tester,
      ) async {
        const Color blue = Color(0xFF2050C0), red = Color(0xFFE04020);
        const Size size = Size(60, 48);
        final ValueNotifier<Color> color = ValueNotifier<Color>(blue);
        addTearDown(color.dispose);
        Widget under(Widget child) {
          final Widget box = SizedBox(width: 20, height: 20, child: child);
          return composites ? RepaintBoundary(child: box) : box;
        }

        final Uint8List before = await drawnScene(
          tester,
          scene(
            glassShape,
            under: under(
              ValueListenableBuilder<Color>(
                valueListenable: color,
                builder: (_, value, _) => ColoredBox(color: value),
              ),
            ),
          ),
          size: size,
        );
        final int first = debugRenderWorkCounts.offscreenPictures;
        expect(tester.binding.hasScheduledFrame, isFalse);
        color.value = red;
        await tester.pump();
        expect(debugRenderWorkCounts.offscreenPictures, greaterThan(first));
        final Uint8List updated = (await capturePixels(tester, find.byKey(captureKey))).rgba;
        expect(updated, isNot(orderedEquals(before)));
        await tester.pumpWidget(const SizedBox.shrink());
        final Uint8List fresh = await drawnScene(
          tester,
          scene(glassShape, under: under(const ColoredBox(color: red))),
          size: size,
        );
        expect(updated, orderedEquals(fresh));
      });
    }

    for (final bool nested in <bool>[false, true]) {
      testWidgets('a frame changes its boundary when a ${nested ? 'nested' : 'direct'} layer reads below', (
        tester,
      ) async {
        final ValueNotifier<LayerBlendMode> mode = ValueNotifier<LayerBlendMode>(.normal);
        addTearDown(mode.dispose);
        final Widget layer = ValueListenableBuilder<LayerBlendMode>(
          valueListenable: mode,
          builder: (_, value, _) => _rectangle(0xE0B080, 24, 20, blendMode: value),
        );
        await tester.pumpWidget(
          scene(nested ? DesignFrame(width: 24, height: 20, children: <Widget>[FrameChild(child: layer)]) : layer),
        );
        final List<RenderDesignFrame> frames = tester.allRenderObjects.whereType<RenderDesignFrame>().toList();
        final RenderDesignFrame outer = frames.first;
        expect(frames.map((frame) => frame.isRepaintBoundary), everyElement(isFalse));
        mode.value = .plusDarker;
        await tester.pump();
        expect(outer.isRepaintBoundary, isTrue);
        expect(frames.skip(1).map((frame) => frame.isRepaintBoundary), everyElement(isFalse));
        mode.value = .normal;
        await tester.pump();
        expect(frames.map((frame) => frame.isRepaintBoundary), everyElement(isFalse));
      });
    }

    testWidgets('an isolated frame keeps its own glass when a later glass samples its bare painting', (tester) async {
      Widget overlappingGlasses({required bool upper}) => DesignFrame(
        width: 60,
        height: 48,
        fill: const <Fill>[_gray],
        children: <Widget>[
          FrameChild(
            child: DesignFrame(
              width: 32,
              height: 30,
              appearance: const ShapeAppearance(blendMode: .normal),
              fill: const <Fill>[.solid(HexColor(0xFFFFFF))],
              children: <Widget>[
                FrameChild(child: _rectangle(0x000000, 12, 30)),
                const FrameChild(x: 4, y: 4, child: glassShape),
                FrameChild(x: 2, y: 24, child: _rectangle(0xE0B080, 10, 5, blendMode: .plusDarker)),
              ],
            ),
          ),
          if (upper) const FrameChild(x: 35, y: 10, child: glassShape),
        ],
      );
      const Size size = Size(60, 48);
      final Uint8List only = await drawnScene(tester, overlappingGlasses(upper: false), size: size);
      await tester.pumpWidget(const SizedBox.shrink());
      final Uint8List both = await drawnScene(tester, overlappingGlasses(upper: true), size: size);
      List<int> left(Uint8List pixels) => <int>[
        for (int y = 0; y < 30; y++) ...pixels.getRange(y * 60 * 4, (y * 60 + 32) * 4),
      ];
      expect(left(both), orderedEquals(left(only)));
    });

    group('a glass under a glass', () {
      const Glass frosted = Glass(light: GlassLight(intensity: 0), refraction: 0, dispersion: 0, frost: 12);
      const Glass clear = Glass(light: GlassLight(intensity: 0), refraction: 0, dispersion: 0, frost: 0);
      const Size size = Size(100, 80);
      // The lower glass covers 15 to 65 both ways, the upper one 30 to 90 across and 30 to 70 down.
      const Widget lower = FrameChild(
        x: 5,
        y: 5,
        child: DesignRectangle(width: 50, height: 50, effects: <ShapeEffect>[frosted]),
      );
      const Rect underBoth = Rect.fromLTRB(32, 32, 63, 63);
      const Rect underLowerOnly = Rect.fromLTRB(17, 17, 28, 63);

      Widget striped(Widget holder, {bool upper = true}) => DesignFrame(
        width: 100,
        height: 80,
        fill: const <Fill>[_gray],
        children: <Widget>[
          for (int i = 0; i < 10; i++) FrameChild(x: i * 10, child: _rectangle(i.isEven ? 0xFF2020 : 0x2020FF, 10, 80)),
          FrameChild(x: 10, y: 10, child: holder),
          if (upper)
            const FrameChild(
              x: 30,
              y: 30,
              child: DesignRectangle(width: 60, height: 40, effects: <ShapeEffect>[clear]),
            ),
        ],
      );

      Future<List<int>> drawn(WidgetTester tester, Widget scene, Rect area) async {
        await tester.pumpWidget(const SizedBox.shrink());
        final Uint8List pixels = await drawnScene(tester, scene, size: size);
        return <int>[
          for (int y = area.top.toInt(); y < area.bottom; y++)
            ...pixels.getRange((y * 100 + area.left.toInt()) * 4, (y * 100 + area.right.toInt()) * 4),
        ];
      }

      testWidgets('stays out of the upper glass when its frame casts a shadow', (tester) async {
        const Widget plain = DesignFrame(width: 60, height: 60, children: <Widget>[lower]);
        const Widget shadowed = DesignFrame(
          width: 60,
          height: 60,
          effects: <ShapeEffect>[DropShadow(y: 2, blur: 4)],
          children: <Widget>[lower],
        );
        final List<int> expected = await drawn(tester, striped(plain), underBoth);
        expect(await drawn(tester, striped(shadowed), underBoth), orderedEquals(expected));
      });

      testWidgets('stays on the screen in a faded group', (tester) async {
        const Widget faded = DesignGroup(
          width: 60,
          height: 60,
          appearance: GroupAppearance(opacity: 50),
          children: <Widget>[lower],
        );
        const Widget empty = DesignGroup(width: 60, height: 60, appearance: GroupAppearance(opacity: 50));
        final List<int> alone = await drawn(tester, striped(faded, upper: false), underLowerOnly);
        expect(alone, isNot(orderedEquals(await drawn(tester, striped(empty, upper: false), underLowerOnly))));
        expect(await drawn(tester, striped(faded), underLowerOnly), orderedEquals(alone));
      });
    });
  });

  group('a mixing frame obeys its ancestors', () {
    const Size sceneSize = Size(120, 120);
    const Offset blue = Offset(35, 25);
    const Offset green = Offset(45, 35);
    const Offset white = Offset(8, 25);
    const Offset clear = Offset(53, 35);

    (int, int, int, int) pixel(Uint8List pixels, Offset at) {
      final int i = (at.dy.toInt() * sceneSize.width.toInt() + at.dx.toInt()) * 4;
      return (pixels[i], pixels[i + 1], pixels[i + 2], pixels[i + 3]);
    }

    void check(Uint8List pixels, Offset Function(Offset) place, {Offset beyond = clear}) {
      expect(
        (
          pixel(pixels, place(blue)),
          pixel(pixels, place(green)),
          pixel(pixels, place(white)),
          pixel(pixels, place(beyond)),
        ),
        ((0, 0, 255, 255), (0, 255, 0, 255), (255, 255, 255, 255), (0, 0, 0, 0)),
        reason: 'the blue blend, green layer, white fill and area beyond the clip',
      );
    }

    Widget scaled(Widget child) => Align(
      alignment: .topLeft,
      child: Transform.scale(scale: 2, alignment: .topLeft, child: child),
    );

    for (final bool turned in <bool>[false, true]) {
      final String layer = turned ? 'turned layer' : 'clipped layer';
      testWidgets('scale places a mixing frame and its $layer at twice their size', (WidgetTester tester) async {
        final Uint8List pixels = await drawnScene(tester, scaled(_frameUnderAncestor(turned: turned)), size: sceneSize);
        check(pixels, (Offset at) => at * 2);
      });

      testWidgets('an ancestor ClipRect clips a mixing frame with a $layer', (WidgetTester tester) async {
        final Uint8List pixels = await drawnScene(
          tester,
          Align(
            alignment: .topLeft,
            child: ClipRect(
              clipper: const _LeftClip(),
              child: _frameUnderAncestor(turned: turned),
            ),
          ),
          size: sceneSize,
        );
        check(pixels, (Offset at) => at, beyond: const Offset(48, 35));
      });

      testWidgets('an ancestor rotation turns a mixing frame and its $layer', (WidgetTester tester) async {
        final Uint8List pixels = await drawnScene(
          tester,
          Padding(
            padding: const EdgeInsets.only(left: 65, top: 8),
            child: Align(
              alignment: .topLeft,
              child: Transform.rotate(
                angle: math.pi / 2,
                alignment: .topLeft,
                child: _frameUnderAncestor(turned: turned),
              ),
            ),
          ),
          size: sceneSize,
        );
        check(pixels, (Offset at) => Offset(65 - at.dy, 8 + at.dx));
      });

      testWidgets('a scrolled ListView places a mixing frame and its $layer', (WidgetTester tester) async {
        final ScrollController scroll = ScrollController(initialScrollOffset: 20);
        addTearDown(scroll.dispose);
        final Uint8List pixels = await drawnScene(
          tester,
          ListView(
            controller: scroll,
            primary: false,
            padding: EdgeInsets.zero,
            children: <Widget>[
              const SizedBox(height: 30),
              Align(
                alignment: .topLeft,
                child: _frameUnderAncestor(turned: turned),
              ),
              const SizedBox(height: 140),
            ],
          ),
          size: sceneSize,
        );
        expect(scroll.offset, 20);
        check(pixels, (Offset at) => at.translate(0, 10));
      });
    }

    testWidgets('changing a layer to Plus darker keeps the ancestor transform', (WidgetTester tester) async {
      await drawnScene(tester, scaled(_frameUnderAncestor(turned: true, mode: .passThrough)), size: sceneSize);
      final Uint8List pixels = await drawnScene(tester, scaled(_frameUnderAncestor(turned: true)), size: sceneSize);
      check(pixels, (Offset at) => at * 2);
    });
  });

  group('each layer of a frame is painted once a frame, however many layers mix with what\'s below', () {
    for (final int count in <int>[1, 2, 4]) {
      testWidgets('$count mixed', (WidgetTester tester) async {
        final List<List<int>> mixed = <List<int>>[
          for (int i = 0; i < count; i++) <int>[0],
        ];
        final List<List<int>> plain = <List<int>>[
          for (int i = 0; i <= count; i++) <int>[0],
        ];
        await tester.pumpWidget(
          Align(
            alignment: .topLeft,
            child: DesignFrame(
              width: 100,
              height: 100,
              fill: const <Fill>[_gray],
              children: <Widget>[
                for (int i = 0; i < count; i++) ...<Widget>[
                  FrameChild(x: 4.0 * i, y: 4.0 * i, child: _Counted(plain[i], const Color(0xFF3060C0))),
                  FrameChild(
                    x: 6 + 5.0 * i,
                    y: 6 + 5.0 * i,
                    child: _Counted(
                      mixed[i],
                      const Color(0xFFE0A040),
                      mode: i.isEven ? LayerBlendMode.softLight : LayerBlendMode.plusDarker,
                    ),
                  ),
                ],
                FrameChild(x: 50, y: 50, child: _Counted(plain[count], const Color(0xFF20B090))),
              ],
            ),
          ),
        );
        List<int> counts() => <int>[
          for (final List<int> c in <List<int>>[...plain, ...mixed]) c[0],
        ];
        expect(counts(), everyElement(1), reason: 'the first frame');
        for (final List<int> c in <List<int>>[...plain, ...mixed]) {
          c[0] = 0;
        }
        tester.renderObject<RenderBox>(find.byType(_Counted).first).markNeedsPaint();
        await tester.pump();
        expect(counts(), everyElement(1), reason: 'a frame repainted');
      });
    }
  });

  group('a frame draws its mixed layers, background blurs and glasses as it did when it painted what\'s below each '
      'again', () {
    for (final MapEntry<String, Widget>(key: String name, value: Widget scene) in scenes.entries) {
      for (final double ratio in <double>[1, 2]) {
        testWidgets('$name, at ${ratio}x', (WidgetTester tester) async {
          final Uint8List drawn = await drawnScene(tester, scene, ratio: ratio);
          final Uint8List expected = await drawnScene(tester, _Replayed(scene, ratio), ratio: ratio);
          expect(drawn.length, expected.length);
          int differing = 0, most = 0;
          for (int i = 0; i < drawn.length; i++) {
            final int d = (drawn[i] - expected[i]).abs();
            if (d == 0) continue;
            differing++;
            if (d > most) most = d;
          }
          expect(differing, 0, reason: '$differing channels differ, by up to $most levels');
        });
      }
    }
  });
}
