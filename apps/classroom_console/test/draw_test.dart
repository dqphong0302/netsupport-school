import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:classroom_console/draw/draw_window.dart';
import 'package:classroom_console/draw/sketch.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('strokes, eraser, clear and undo', () {
    final c = SketchController();
    c.begin(const Offset(10, 10));
    c.extend(const Offset(20, 20));
    c.extend(const Offset(30, 30));
    c.end();
    expect(c.strokes.single.points, hasLength(4));
    c.select(tool: SketchTool.rect);
    c.begin(const Offset(100, 100));
    c.extend(const Offset(200, 150));
    c.end();
    expect(c.strokes.last.points, [
      const Offset(100, 100),
      const Offset(200, 150),
    ]);
    c.select(tool: SketchTool.eraser);
    c.erase(const Offset(150, 100)); // on the rectangle's top edge
    expect(c.strokes, hasLength(1));
    c.erase(const Offset(500, 500)); // nothing there
    expect(c.strokes, hasLength(1));
    c.clear();
    expect(c.strokes, isEmpty);
    c.undo();
    expect(c.strokes, hasLength(1));
    c.undo();
    expect(c.strokes, hasLength(2));
    c.select(tool: SketchTool.highlighter, width: 6);
    c.begin(const Offset(0, 0));
    expect(c.strokes.last.width, 18);
    expect(c.strokes.last.color.a, lessThan(1));
  });

  testWidgets('draw, change tool, add text, undo and close', (tester) async {
    tester.view.physicalSize = const Size(1200, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    var closed = false;
    await tester.pumpWidget(
      MaterialApp(
        home: DrawWindow(annotate: false, onClose: () => closed = true),
      ),
    );
    final canvas = find.byKey(const ValueKey('sketch-canvas'));
    await tester.dragFrom(const Offset(300, 400), const Offset(200, 50));
    await tester.pumpAndSettle();
    final painter =
        tester
                .widget<CustomPaint>(
                  find.descendant(
                    of: canvas,
                    matching: find.byType(CustomPaint),
                  ),
                )
                .painter
            as SketchPainter;
    final c = painter.controller;
    expect(c.strokes, hasLength(1));
    await tester.tap(find.byKey(const ValueKey('sketch-ellipse')));
    await tester.tap(
      find.byKey(
        ValueKey('sketch-color-${const Color(0xff1c7ed6).toARGB32()}'),
      ),
    );
    await tester.pumpAndSettle();
    await tester.dragFrom(const Offset(600, 400), const Offset(120, 80));
    await tester.pumpAndSettle();
    expect(c.strokes.last.tool, SketchTool.ellipse);
    expect(c.strokes.last.color, const Color(0xff1c7ed6));
    await tester.tap(find.byKey(const ValueKey('sketch-text')));
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(500, 600));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Câu 1');
    await tester.tap(find.text('Thêm'));
    await tester.pumpAndSettle();
    expect(c.strokes.last.text, 'Câu 1');
    await tester.tap(find.byKey(const ValueKey('sketch-undo')));
    await tester.pumpAndSettle();
    expect(c.strokes, hasLength(2));
    await tester.tap(find.byKey(const ValueKey('sketch-close')));
    expect(closed, isTrue);
  });
}
