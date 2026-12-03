import 'dart:async';

import 'package:design_widgets/src/awaited_resource.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

const Color _fallback = Color(0xFFFF0000);
const Color _loaded = Color(0xFF00FF00);

/// An asset of its own, as an image fill's image will be: each load waits for a completer the test completes.
final class _FakeAsset extends LoadedResource {
  final List<Completer<Color>> fetches = <Completer<Color>>[];
  Color? _color;

  Color? get color {
    if (_color == null) AwaitedResource.readUnready(this);
    return _color;
  }

  @override
  String get description => 'a fake asset';

  @override
  Future<void> fetch() async {
    final Completer<Color> fetch = Completer<Color>();
    fetches.add(fetch);
    _color = await fetch.future;
  }

  @override
  late final _CountedListeners arrivals = _CountedListeners(super.arrivals);
}

final class _CountedListeners implements Listenable {
  _CountedListeners(this._inner);

  final Listenable _inner;
  int count = 0;

  @override
  void addListener(VoidCallback listener) {
    count++;
    _inner.addListener(listener);
  }

  @override
  void removeListener(VoidCallback listener) {
    count--;
    _inner.removeListener(listener);
  }
}

final class _AssetBox extends LeafRenderObjectWidget {
  const _AssetBox(this.asset);

  final _FakeAsset asset;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderAssetBox(asset);
}

/// Paints the asset's color, reading it twice as a fill and a stroke would, or the fallback until it's there.
final class _RenderAssetBox extends RenderBox with AwaitsDesignResources {
  _RenderAssetBox(this.asset);

  final _FakeAsset asset;
  final List<Color> painted = <Color>[];
  int arrived = 0;

  @override
  bool get sizedByParent => true;

  @override
  Size computeDryLayout(BoxConstraints constraints) => const Size(10, 10);

  @override
  void paint(PaintingContext context, Offset offset) => paintAwaiting(context, offset, (PaintingContext c, Offset o) {
    final Color color = asset.color ?? asset.color ?? _fallback;
    painted.add(color);
    c.canvas.drawRect(o & size, Paint()..color = color);
  });

  @override
  void arrivedForPaint() {
    arrived++;
    super.arrivedForPaint();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  _RenderAssetBox render(WidgetTester tester) => tester.renderObject<_RenderAssetBox>(find.byType(_AssetBox));

  testWidgets('a render object painting an asset before it has loaded paints the fallback, loads it once, and paints '
      'again once when it arrives', (WidgetTester tester) async {
    final _FakeAsset asset = _FakeAsset();
    await tester.pumpWidget(Center(child: _AssetBox(asset)));
    expect(render(tester).painted, <Color>[_fallback]);
    expect(asset.fetches, hasLength(1));
    expect(asset.arrivals.count, 1);

    render(tester).markNeedsPaint();
    await tester.pump();
    expect(render(tester).painted, <Color>[_fallback, _fallback]);
    expect(asset.fetches, hasLength(1), reason: 'the load already started');
    expect(asset.arrivals.count, 1);

    await tester.runAsync(() async {
      asset.fetches.single.complete(_loaded);
      await asset.load();
    });
    expect(render(tester).arrived, 1);
    expect(asset.arrivals.count, 0, reason: 'it no longer waits');
    expect(tester.binding.hasScheduledFrame, isTrue);
    await tester.pump();
    await tester.pump();
    expect(render(tester).painted, <Color>[_fallback, _fallback, _loaded]);
  });

  testWidgets('a load that fails is reported once and loaded again on the next paint that needs it', (
    WidgetTester tester,
  ) async {
    final _FakeAsset asset = _FakeAsset();
    await tester.pumpWidget(Center(child: _AssetBox(asset)));
    await tester.runAsync(() async {
      asset.fetches.single.completeError(Exception('gone'));
      await Future<void>.delayed(Duration.zero);
    });
    expect(tester.takeException().toString(), contains('gone'));
    expect(tester.takeException(), isNull);
    expect(render(tester).arrived, 0);
    expect(asset.isReady, isFalse);
    expect(asset.fetches, hasLength(1), reason: 'not loaded again until needed');

    render(tester).markNeedsPaint();
    await tester.pump();
    expect(asset.fetches, hasLength(2));
    expect(asset.arrivals.count, 1);
    await tester.runAsync(() async {
      asset.fetches.last.complete(_loaded);
      await asset.load();
    });
    expect(render(tester).arrived, 1);
    await tester.pump();
    expect(render(tester).painted, <Color>[_fallback, _fallback, _loaded]);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a render object removed while the asset loads holds no listener and isn\'t told', (
    WidgetTester tester,
  ) async {
    final _FakeAsset asset = _FakeAsset();
    await tester.pumpWidget(Center(child: _AssetBox(asset)));
    final _RenderAssetBox removed = render(tester);
    expect(asset.arrivals.count, 1);
    await tester.pumpWidget(const SizedBox());
    expect(asset.arrivals.count, 0);
    await tester.runAsync(() async {
      asset.fetches.single.complete(_loaded);
      await asset.load();
    });
    expect(removed.arrived, 0);
    expect(tester.takeException(), isNull);
  });

  test('a render object detached while the asset loads, attached again once it has, is drawn again then', () async {
    final _FakeAsset asset = _FakeAsset();
    final _RenderAssetBox box = _RenderAssetBox(asset);
    addTearDown(box.dispose);
    final PipelineOwner owner = PipelineOwner();
    addTearDown(owner.dispose);
    box.attach(owner);
    expect(box.readAwaiting(() => asset.color), isNull);
    expect(asset.arrivals.count, 1);
    box.detach();
    expect(asset.arrivals.count, 0);
    asset.fetches.single.complete(_loaded);
    await asset.load();
    expect(box.arrived, 0);
    box.attach(owner);
    expect(box.arrived, 1);
    expect(asset.arrivals.count, 0);
    expect(asset.fetches, hasLength(1));
    box.detach();
  });

  test('a read outside any render object\'s reading waits for nothing', () {
    final _FakeAsset asset = _FakeAsset();
    expect(asset.color, isNull);
    expect(asset.fetches, isEmpty);
    expect(asset.arrivals.count, 0);
  });
}
