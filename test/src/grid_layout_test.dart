import 'dart:ui';

import 'package:design_widgets/design_widgets.dart';
import 'package:design_widgets/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

/// What [layOutGrid] gives.
typedef _Laid = ({
  double width,
  double height,
  List<GridTrack> rows,
  List<double> columnSizes,
  List<double> rowSizes,
  List<(GridPlace, Rect)?> placed,
  bool turnedOver,
});

/// `layOutGrid`, the grid a frame lays its layers out by: layers are 20 × 20 unless said, places from the frame's
/// top-left.
void main() {
  test('a fixed grid track rejects a negative size', () {
    expect(
      () => GridTrack.fixed(-1),
      throwsA(isA<AssertionError>().having((AssertionError e) => e.message, 'message', 'size must be >= 0')),
    );
  });

  test('a filling grid track requires a positive fraction', () {
    final Matcher invalid = throwsA(
      isA<AssertionError>().having((AssertionError e) => e.message, 'message', 'fraction must be > 0'),
    );
    expect(() => GridTrack.fillContainer(0), invalid);
    expect(() => GridTrack.fillContainer(-1), invalid);
  });

  GridItem item({
    double width = 20,
    double height = 20,
    int row = -1,
    int column = -1,
    int rowSpan = 1,
    int columnSpan = 1,
    bool fillsWidth = false,
    bool fillsHeight = false,
  }) => (
    named: (row: row, column: column, rowSpan: rowSpan, columnSpan: columnSpan),
    width: width,
    height: height,
    fillsWidth: fillsWidth,
    fillsHeight: fillsHeight,
    text: false,
  );

  /// Each item's area's top-left, null for one with no cell.
  List<Offset?> placesOf(_Laid laid) => <Offset?>[for (final (GridPlace, Rect)? p in laid.placed) p?.$2.topLeft];

  test('layers take the free cells row by row; one more than a full grid fits makes a new row', () {
    final laid = layOutGrid(
      const GridLayout(),
      <GridItem>[item(), item(width: 30, height: 10), item(width: 10, height: 30)],
      width: 200,
      height: 100,
    );
    expect(placesOf(laid), const <Offset>[Offset(0, 0), Offset(100, 0), Offset(0, 50)]);
    expect((laid.width, laid.height), (200, 100));

    final fifth = layOutGrid(const GridLayout(), List<GridItem>.generate(5, (_) => item()), width: 200, height: 100);
    expect((fifth.rows.length, fifth.height), (3, 150));
    expect(placesOf(fifth).last, const Offset(0, 100));
  });

  test('a layer named to a cell keeps it; the others take the first free ones', () {
    final laid = layOutGrid(
      const GridLayout(),
      <GridItem>[item(row: 1, column: 1), item(), item()],
      width: 200,
      height: 100,
    );
    expect(placesOf(laid), const <Offset>[Offset(100, 50), Offset(0, 0), Offset(100, 0)]);
  });

  test('gaps between columns and rows, and padding on each side', () {
    final laid = layOutGrid(
      const GridLayout(
        gapBetweenColumns: 10,
        gapBetweenRows: 6,
        leftPadding: 8,
        topPadding: 4,
        rightPadding: 12,
        bottomPadding: 16,
      ),
      List<GridItem>.generate(4, (_) => item()),
      width: 200,
      height: 100,
    );
    expect(placesOf(laid), const <Offset>[Offset(8, 4), Offset(103, 4), Offset(8, 47), Offset(103, 47)]);
    expect(laid.columnSizes, <double>[85, 85]);
    expect(laid.rowSizes, <double>[37, 37]);
  });

  group('track sizes', () {
    test('fixed tracks keep their size, fill container ones share the rest by their fractions', () {
      final laid = layOutGrid(
        const GridLayout(
          columns: <GridTrack>[.fixed(50), .fillContainer()],
          rows: <GridTrack>[.fixed(30), .fillContainer(2)],
        ),
        List<GridItem>.generate(4, (_) => item()),
        width: 200,
        height: 100,
      );
      expect(placesOf(laid), const <Offset>[Offset(0, 0), Offset(50, 0), Offset(0, 30), Offset(50, 30)]);
      final thirds = layOutGrid(
        const GridLayout(
          columns: <GridTrack>[.fillContainer(), .fillContainer(3)],
          rows: <GridTrack>[.fillContainer()],
        ),
        <GridItem>[item(), item()],
        width: 200,
        height: 100,
      );
      expect(placesOf(thirds)[1], const Offset(50, 0));
    });

    test('a layer wider than its fill container column leaves the column as it is', () {
      final laid = layOutGrid(const GridLayout(), <GridItem>[item(width: 150), item()], width: 200, height: 100);
      expect(placesOf(laid)[1], const Offset(100, 0));
    });

    test('a hug contents track is its largest layer; an empty one shares the room as Fill container 1 would', () {
      final hugging = layOutGrid(
        const GridLayout(columns: <GridTrack>[.hugContents(), .fillContainer()], rows: <GridTrack>[.fillContainer()]),
        <GridItem>[item(width: 30), item()],
        width: 200,
        height: 100,
      );
      expect(placesOf(hugging)[1], const Offset(30, 0));
      double lastColumnBeside(GridTrack other) => placesOf(
        layOutGrid(
          GridLayout(columns: <GridTrack>[const .hugContents(), other], rows: const <GridTrack>[.fillContainer()]),
          <GridItem>[item(row: 0, column: 1)],
          width: 200,
          height: 100,
        ),
      ).single!.dx;
      expect(lastColumnBeside(const .fillContainer()), 100);
      expect(lastColumnBeside(const .fillContainer(3)), 50);
      expect(lastColumnBeside(const .fixed(50)), 150);
      final twoEmpty = layOutGrid(
        const GridLayout(
          columns: <GridTrack>[.hugContents(), .hugContents(), .fillContainer()],
          rows: <GridTrack>[.fillContainer()],
        ),
        <GridItem>[item(row: 0, column: 2)],
        width: 200,
        height: 100,
      );
      expect(placesOf(twoEmpty).single!.dx, closeTo(133.33, 0.01));
    });
  });

  group('spanning', () {
    test('a layer spanning both columns takes a row; the next ones go on', () {
      final laid = layOutGrid(
        const GridLayout(),
        <GridItem>[item(columnSpan: 2), item(), item()],
        width: 200,
        height: 100,
      );
      expect(placesOf(laid), const <Offset>[Offset(0, 0), Offset(0, 50), Offset(100, 50)]);
      expect(laid.placed.first!.$2.size, const Size(200, 50));
    });

    test('hugging, a layer spanning grows the columns evenly by what it needs more', () {
      for (final (double width, double third) in <(double, double)>[(30, 15), (50, 25)]) {
        final laid = layOutGrid(
          const GridLayout(horizontalResizing: .hugContents, verticalResizing: .hugContents),
          <GridItem>[
            item(width: width, height: 10, columnSpan: 2),
            item(width: 10, height: 10),
            item(width: 10, height: 10),
          ],
          width: 200,
          height: 100,
        );
        expect((laid.width, laid.height), (width, 20), reason: '$width wide spanning');
        expect(placesOf(laid)[2]!.dx, third);
      }
    });

    test('a spanning layer grows the hug contents tracks it spans unless it fills that way or spans a fill track', () {
      ({double lastColumn, double area}) spanning(List<GridTrack> columns, {required bool fills}) {
        final laid = layOutGrid(
          GridLayout(columns: columns, rows: const <GridTrack>[.hugContents()], gapBetweenColumns: 7),
          <GridItem>[item(width: 70, row: 0, column: 0, columnSpan: 2, fillsWidth: fills), item(row: 0, column: 2)],
          width: 200,
          height: 100,
        );
        return (lastColumn: placesOf(laid)[1]!.dx, area: laid.placed.first!.$2.width);
      }

      const List<GridTrack> hugFixed = <GridTrack>[.hugContents(), .fixed(20), .fillContainer()];
      expect(spanning(hugFixed, fills: false), (lastColumn: 77, area: 70));
      expect(spanning(hugFixed, fills: true).area, 27, reason: '0 + 7 + 20');
      const List<GridTrack> twoHug = <GridTrack>[.hugContents(), .hugContents(), .fillContainer()];
      expect(spanning(twoHug, fills: false).lastColumn, 77);
      expect(spanning(twoHug, fills: true).area, 7);
    });
  });

  group('hugging', () {
    test('both ways: each track hugs its layers', () {
      final laid = layOutGrid(
        const GridLayout(horizontalResizing: .hugContents, verticalResizing: .hugContents),
        <GridItem>[item(width: 30), item(height: 40), item(width: 44, height: 10)],
        width: 200,
        height: 100,
      );
      expect((laid.width, laid.height), (64, 50));
      expect(placesOf(laid), const <Offset>[Offset(0, 0), Offset(44, 0), Offset(0, 40)]);
    });

    test('its width only, with a gap and padding', () {
      final laid = layOutGrid(
        const GridLayout(horizontalResizing: .hugContents, gapBetweenColumns: 10, leftPadding: 5, rightPadding: 7),
        <GridItem>[item(width: 30), item(), item(width: 44)],
        width: 200,
        height: 100,
      );
      expect((laid.width, laid.height), (86, 100));
      expect(placesOf(laid), const <Offset>[Offset(5, 0), Offset(59, 0), Offset(5, 50)]);
    });

    test('an empty row keeps the room it had, and the grid only grows past it', () {
      double lastTop(double height, {double first = 30}) => placesOf(
        layOutGrid(
          const GridLayout(
            columns: <GridTrack>[.fixed(80)],
            rows: <GridTrack>[.fillContainer(), .fillContainer(), .fillContainer()],
            verticalResizing: .hugContents,
          ),
          <GridItem>[item(height: first, row: 0, column: 0), item(height: 10, row: 2, column: 0)],
          width: 80,
          height: height,
        ),
      )[1]!.dy;
      expect(lastTop(120), 110);
      expect(lastTop(20), 30);
      expect(lastTop(20, first: 50), 50);
    });
  });

  group('automatic positioning and auto rows', () {
    test('placed automatically, the layers flow into the cells in their order, whatever cells they name', () {
      final laid = layOutGrid(
        const GridLayout(automaticPositioning: true),
        <GridItem>[item(row: 1, column: 1), item(row: 0, column: 0), item(row: 0, column: 1), item(row: 1, column: 0)],
        width: 80,
        height: 80,
      );
      expect(placesOf(laid), const <Offset>[Offset(0, 0), Offset(40, 0), Offset(0, 40), Offset(40, 40)]);
    });

    test('with auto rows, a fifth layer in a 2 × 2 makes a third row, the grid growing from 80 to 120', () {
      final laid = layOutGrid(
        const GridLayout(automaticPositioning: true, autoRows: true),
        List<GridItem>.generate(5, (_) => item()),
        width: 80,
        height: 80,
      );
      expect((laid.rows.length, laid.height), (3, 120));
      expect(placesOf(laid).last, const Offset(0, 80));
    });

    test('without auto rows, the layers past the last cell aren\'t placed and the grid keeps its size', () {
      final laid = layOutGrid(
        const GridLayout(automaticPositioning: true),
        List<GridItem>.generate(5, (_) => item()),
        width: 120,
        height: 80,
      );
      expect((laid.rows.length, laid.width, laid.height), (2, 120, 80));
      expect(laid.placed.last, isNull);
    });

    test('auto rows take the empty rows away from a fixed height, one at a time from the last', () {
      double heightOf(List<GridTrack> rows, double gap) => layOutGrid(
        GridLayout(columns: const <GridTrack>[.fillContainer()], rows: rows, gapBetweenRows: gap, autoRows: true),
        <GridItem>[item(row: 0, column: 0)],
        width: 200,
        height: 100,
      ).height;
      expect(heightOf(const <GridTrack>[.fixed(30), .fixed(30), .fixed(30)], 5), 30);
      expect(heightOf(const <GridTrack>[.fillContainer(), .fillContainer(2), .fillContainer()], 6), 22);
      expect(heightOf(const <GridTrack>[.fixed(40), .fillContainer(), .fixed(70)], 4), 22);
      expect(heightOf(const <GridTrack>[.hugContents(), .hugContents(), .hugContents()], 4), 20);
      final twoByTwo = layOutGrid(const GridLayout(autoRows: true), <GridItem>[item()], width: 80, height: 80);
      expect((twoByTwo.rows.length, twoByTwo.height), (1, 40));
    });

    test('a height taken below 0 turns the grid over and is taken the other way up', () {
      final laid = layOutGrid(
        const GridLayout(
          columns: <GridTrack>[.fillContainer()],
          rows: <GridTrack>[.fixed(80), .fixed(80), .fixed(80)],
          autoRows: true,
        ),
        <GridItem>[item(row: 0, column: 0)],
        width: 200,
        height: 100,
      );
      expect((laid.height, laid.turnedOver), (60, true));
    });
  });

  test('a side its parent holds to one length is fixed at it, whatever its resizing says', () {
    final laid = layOutGrid(
      const GridLayout(
        rows: <GridTrack>[.fillContainer()],
        horizontalResizing: .hugContents,
        verticalResizing: .hugContents,
      ),
      <GridItem>[item(width: 30), item()],
      width: 200,
      height: 100,
      widthHeld: true,
    );
    expect((laid.width, laid.height), (200, 20));
  });
}
