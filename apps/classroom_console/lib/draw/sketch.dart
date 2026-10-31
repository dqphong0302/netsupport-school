import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../shell/assets.dart';

/// Drawing tools of the v11 Annotate toolbar [M141].
enum SketchTool {
  pen('draw_pen', 'Bút'),
  highlighter('draw_highlighter', 'Bút dạ quang'),
  line('draw_line', 'Đường thẳng'),
  arrow('draw_arrow', 'Mũi tên'),
  rect('draw_rect', 'Hình chữ nhật'),
  ellipse('draw_ellipse', 'Hình ellipse'),
  text('draw_text', 'Chữ'),
  eraser('draw_eraser', 'Tẩy (xoá nét)');

  const SketchTool(this.icon, this.label);
  final String icon;
  final String label;

  bool get freehand => this == pen || this == highlighter;
}

const sketchColors = [
  Color(0xffe03131),
  Color(0xff1c7ed6),
  Color(0xff2f9e44),
  Color(0xfff08c00),
  Color(0xfffab005),
  Color(0xff7048e8),
  Color(0xff212529),
  Color(0xffffffff),
];

const sketchWidths = [3.0, 6.0, 12.0];

/// One finished or in-progress mark.
class Stroke {
  Stroke({
    required this.tool,
    required this.color,
    required this.width,
    required this.points,
    this.text = '',
  });

  final SketchTool tool;
  final Color color;
  final double width;

  /// Freehand: every sample. Shapes: start and end. Text: anchor.
  final List<Offset> points;
  final String text;

  Rect get bounds {
    if (tool == SketchTool.text && points.isNotEmpty) {
      return points.first & Size(text.length * width * 3 + 20, width * 6 + 10);
    }
    var r = Rect.fromPoints(points.first, points.last);
    for (final p in points) {
      r = r.expandToInclude(Rect.fromCircle(center: p, radius: 0));
    }
    return r.inflate(width + 4);
  }

  /// Whether a point is on this mark, for the eraser.
  bool hits(Offset p) {
    if (tool == SketchTool.text) return bounds.contains(p);
    final reach = width / 2 + 8;
    final pts = switch (tool) {
      SketchTool.rect => () {
        final r = Rect.fromPoints(points.first, points.last);
        return [r.topLeft, r.topRight, r.bottomRight, r.bottomLeft, r.topLeft];
      }(),
      SketchTool.ellipse => [
        for (var i = 0; i <= 36; i++)
          () {
            final r = Rect.fromPoints(points.first, points.last);
            final a = i * math.pi / 18;
            return r.center +
                Offset(math.cos(a) * r.width / 2, math.sin(a) * r.height / 2);
          }(),
      ],
      _ => points,
    };
    if (pts.length == 1) return (pts.first - p).distance <= reach;
    for (var i = 1; i < pts.length; i++) {
      if (_segmentDistance(p, pts[i - 1], pts[i]) <= reach) return true;
    }
    return false;
  }
}

double _segmentDistance(Offset p, Offset a, Offset b) {
  final ab = b - a;
  final length = ab.distanceSquared;
  if (length == 0) return (p - a).distance;
  final t = (((p - a).dx * ab.dx + (p - a).dy * ab.dy) / length).clamp(0, 1);
  return (p - (a + ab * t.toDouble())).distance;
}

/// Marks, current tool and undo history.
class SketchController extends ChangeNotifier {
  final strokes = <Stroke>[];

  /// Each entry undoes one action: a list of strokes to restore.
  final _undo = <List<Stroke>>[];
  SketchTool tool = SketchTool.pen;
  Color color = sketchColors.first;
  double width = sketchWidths[1];
  Stroke? _active;

  bool get canUndo => _undo.isNotEmpty;

  void select({SketchTool? tool, Color? color, double? width}) {
    this.tool = tool ?? this.tool;
    this.color = color ?? this.color;
    this.width = width ?? this.width;
    notifyListeners();
  }

  void begin(Offset at) {
    if (tool == SketchTool.eraser) {
      erase(at);
      return;
    }
    if (tool == SketchTool.text) return;
    _undo.add([...strokes]);
    _active = Stroke(
      tool: tool,
      color: tool == SketchTool.highlighter ? color.withAlpha(90) : color,
      width: tool == SketchTool.highlighter ? width * 3 : width,
      points: [at, at],
    );
    strokes.add(_active!);
    notifyListeners();
  }

  void extend(Offset at) {
    if (tool == SketchTool.eraser) {
      erase(at);
      return;
    }
    final active = _active;
    if (active == null) return;
    if (active.tool.freehand) {
      active.points.add(at);
    } else {
      active.points[1] = at;
    }
    notifyListeners();
  }

  void end() => _active = null;

  void addText(Offset at, String text) {
    if (text.trim().isEmpty) return;
    _undo.add([...strokes]);
    strokes.add(
      Stroke(
        tool: SketchTool.text,
        color: color,
        width: width,
        points: [at],
        text: text.trim(),
      ),
    );
    notifyListeners();
  }

  void erase(Offset at) {
    final hit = strokes.lastIndexWhere((s) => s.hits(at));
    if (hit < 0) return;
    _undo.add([...strokes]);
    strokes.removeAt(hit);
    notifyListeners();
  }

  void clear() {
    if (strokes.isEmpty) return;
    _undo.add([...strokes]);
    strokes.clear();
    notifyListeners();
  }

  void undo() {
    if (_undo.isEmpty) return;
    strokes
      ..clear()
      ..addAll(_undo.removeLast());
    _active = null;
    notifyListeners();
  }
}

class SketchPainter extends CustomPainter {
  SketchPainter(this.controller) : super(repaint: controller);
  final SketchController controller;

  @override
  void paint(Canvas canvas, Size size) {
    for (final s in controller.strokes) {
      final paint = Paint()
        ..color = s.color
        ..strokeWidth = s.width
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..style = PaintingStyle.stroke;
      final a = s.points.first, b = s.points.last;
      switch (s.tool) {
        case SketchTool.pen || SketchTool.highlighter:
          final path = Path()..moveTo(a.dx, a.dy);
          for (final p in s.points.skip(1)) {
            path.lineTo(p.dx, p.dy);
          }
          canvas.drawPath(path, paint);
        case SketchTool.line:
          canvas.drawLine(a, b, paint);
        case SketchTool.arrow:
          canvas.drawLine(a, b, paint);
          final angle = (b - a).direction;
          final head = 10 + s.width * 2;
          for (final turn in const [2.6, -2.6]) {
            canvas.drawLine(
              b,
              b + Offset.fromDirection(angle + turn, head),
              paint,
            );
          }
        case SketchTool.rect:
          canvas.drawRect(Rect.fromPoints(a, b), paint);
        case SketchTool.ellipse:
          canvas.drawOval(Rect.fromPoints(a, b), paint);
        case SketchTool.text:
          TextPainter(
              text: TextSpan(
                text: s.text,
                style: TextStyle(
                  color: s.color,
                  fontSize: 12 + s.width * 2,
                  fontWeight: FontWeight.w600,
                ),
              ),
              textDirection: TextDirection.ltr,
            )
            ..layout(maxWidth: math.max(1, size.width - a.dx))
            ..paint(canvas, a);
        case SketchTool.eraser:
          break;
      }
    }
  }

  @override
  bool shouldRepaint(SketchPainter oldDelegate) => true;
}

/// The drawing surface; text asks for its words where the Teacher clicks.
class SketchCanvas extends StatelessWidget {
  const SketchCanvas({super.key, required this.controller});
  final SketchController controller;

  Future<void> _text(BuildContext context, Offset at) async {
    final text = await showDialog<String>(
      context: context,
      builder: (context) => const _TextPrompt(),
    );
    if (text != null) controller.addText(at, text);
  }

  @override
  Widget build(BuildContext context) => GestureDetector(
    key: const ValueKey('sketch-canvas'),
    behavior: HitTestBehavior.opaque,
    onTapUp: (d) {
      if (controller.tool == SketchTool.text) {
        _text(context, d.localPosition);
      } else if (controller.tool == SketchTool.eraser) {
        controller.erase(d.localPosition);
      }
    },
    onPanStart: (d) => controller.begin(d.localPosition),
    onPanUpdate: (d) => controller.extend(d.localPosition),
    onPanEnd: (_) => controller.end(),
    child: CustomPaint(painter: SketchPainter(controller), size: Size.infinite),
  );
}

class _TextPrompt extends StatefulWidget {
  const _TextPrompt();

  @override
  State<_TextPrompt> createState() => _TextPromptState();
}

class _TextPromptState extends State<_TextPrompt> {
  final controller = TextEditingController();

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Thêm chữ'),
    content: TextField(
      key: const ValueKey('sketch-text'),
      controller: controller,
      autofocus: true,
      maxLength: 200,
      onSubmitted: (v) => Navigator.pop(context, v),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Hủy'),
      ),
      FilledButton(
        onPressed: () => Navigator.pop(context, controller.text),
        child: const Text('Thêm'),
      ),
    ],
  );
}

String _modeIcon(String name) => 'assets/modes/whiteboard/$name.png';

/// The annotate toolbar: tools, colours, widths, undo, clear, close.
class SketchToolbar extends StatelessWidget {
  const SketchToolbar({
    super.key,
    required this.controller,
    required this.onClose,
    this.vertical = false,
  });

  final SketchController controller;
  final VoidCallback onClose;
  final bool vertical;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: controller,
    builder: (context, _) {
      Widget tool(
        String key,
        String icon,
        String tip,
        bool on,
        VoidCallback? f,
      ) => Tooltip(
        message: tip,
        child: InkWell(
          key: ValueKey('sketch-$key'),
          onTap: f,
          child: Container(
            padding: const EdgeInsets.all(5),
            decoration: on
                ? BoxDecoration(
                    color: const Color(0x332b6cb0),
                    border: Border.all(color: const Color(0xff7aa7d6)),
                    borderRadius: BorderRadius.circular(4),
                  )
                : null,
            child: AssetIcon(icon, size: 24, enabled: f != null),
          ),
        ),
      );
      final children = <Widget>[
        for (final t in SketchTool.values)
          tool(
            t.name,
            _modeIcon(t.icon),
            t.label,
            controller.tool == t,
            () => controller.select(tool: t),
          ),
        const SizedBox(width: 6, height: 6),
        for (final c in sketchColors)
          InkWell(
            key: ValueKey('sketch-color-${c.toARGB32()}'),
            onTap: () => controller.select(color: c),
            child: Container(
              width: 20,
              height: 20,
              margin: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                color: c,
                shape: BoxShape.circle,
                border: Border.all(
                  color: controller.color == c
                      ? const Color(0xff1c7ed6)
                      : const Color(0xff868e96),
                  width: controller.color == c ? 3 : 1,
                ),
              ),
            ),
          ),
        const SizedBox(width: 6, height: 6),
        for (final w in sketchWidths)
          InkWell(
            key: ValueKey('sketch-width-$w'),
            onTap: () => controller.select(width: w),
            child: Container(
              width: 28,
              height: 28,
              alignment: Alignment.center,
              decoration: controller.width == w
                  ? BoxDecoration(
                      color: const Color(0x332b6cb0),
                      borderRadius: BorderRadius.circular(4),
                    )
                  : null,
              child: Container(
                width: 20,
                height: w,
                color: const Color(0xff343a40),
              ),
            ),
          ),
        const SizedBox(width: 6, height: 6),
        tool(
          'undo',
          _modeIcon('draw_undo'),
          'Hoàn tác',
          false,
          controller.canUndo ? controller.undo : null,
        ),
        tool(
          'clear',
          _modeIcon('draw_clear'),
          'Xoá hết',
          false,
          controller.strokes.isEmpty ? null : controller.clear,
        ),
        IconButton(
          key: const ValueKey('sketch-close'),
          tooltip: 'Đóng',
          onPressed: onClose,
          icon: const Icon(Icons.close),
        ),
      ];
      return Material(
        elevation: 6,
        color: const Color(0xfff8f9fb),
        borderRadius: BorderRadius.circular(8),
        child: Padding(
          padding: const EdgeInsets.all(4),
          child: vertical
              ? Column(mainAxisSize: MainAxisSize.min, children: children)
              : Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: children,
                ),
        ),
      );
    },
  );
}
