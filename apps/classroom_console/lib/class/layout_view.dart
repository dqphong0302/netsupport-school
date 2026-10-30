import 'package:flutter/material.dart';

import '../shell/student_icons.dart';

/// Size of one Student icon on the classroom layout.
const layoutItemSize = Size(92, 78);

/// v11 Classroom Layout [M55]: Student icons placed freely on a room plan.
/// Positions are fractions of the free area (0–1), so they survive window
/// resizing; Students without a saved place fill a grid from the top left.
class ClassroomLayoutView extends StatefulWidget {
  const ClassroomLayoutView({
    super.key,
    required this.rows,
    required this.icons,
    required this.positions,
    required this.locked,
    required this.onMoved,
    required this.onClear,
    this.background,
  });

  final List<Map<String, dynamic>> rows;

  /// Builds each icon with the usual click / double-click / menu behaviour.
  final StudentIconView icons;
  final Map<String, Offset> positions;
  final bool locked;
  final String? background;
  final void Function(String id, Offset fraction) onMoved;
  final VoidCallback onClear;

  @override
  State<ClassroomLayoutView> createState() => _ClassroomLayoutViewState();
}

class _ClassroomLayoutViewState extends State<ClassroomLayoutView> {
  /// Pixel offset of the icon being dragged.
  String? dragging;
  Offset dragAt = Offset.zero;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        final free = Size(
          (c.maxWidth - layoutItemSize.width).clamp(1, double.infinity),
          (c.maxHeight - layoutItemSize.height).clamp(1, double.infinity),
        );
        final columns = (c.maxWidth / (layoutItemSize.width + 14))
            .floor()
            .clamp(1, 1000);
        var unplaced = 0;
        Offset place(String id) {
          final saved = widget.positions[id];
          if (saved != null) {
            return Offset(saved.dx * free.width, saved.dy * free.height);
          }
          final i = unplaced++;
          return Offset(
            12 + (i % columns) * (layoutItemSize.width + 14),
            12 + (i ~/ columns) * (layoutItemSize.height + 18),
          );
        }

        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.onClear,
          child: Stack(
            children: [
              Positioned.fill(
                child: widget.background == null
                    ? const ColoredBox(color: Colors.white)
                    : Image.asset(
                        widget.background!,
                        fit: BoxFit.fill,
                        opacity: const AlwaysStoppedAnimation(0.55),
                      ),
              ),
              for (final r in widget.rows)
                () {
                  final id = '${r['id']}';
                  final at = dragging == id ? dragAt : place(id);
                  return Positioned(
                    key: ValueKey('layout-$id'),
                    left: at.dx,
                    top: at.dy,
                    child: GestureDetector(
                      onPanStart: widget.locked
                          ? null
                          : (_) => setState(() {
                              dragging = id;
                              dragAt = at;
                            }),
                      onPanUpdate: widget.locked
                          ? null
                          : (d) => setState(
                              () => dragAt = Offset(
                                (dragAt.dx + d.delta.dx).clamp(0, free.width),
                                (dragAt.dy + d.delta.dy).clamp(0, free.height),
                              ),
                            ),
                      onPanEnd: widget.locked
                          ? null
                          : (_) {
                              widget.onMoved(
                                id,
                                Offset(
                                  dragAt.dx / free.width,
                                  dragAt.dy / free.height,
                                ),
                              );
                              setState(() => dragging = null);
                            },
                      child: widget.icons.icon(r),
                    ),
                  );
                }(),
            ],
          ),
        );
      },
    );
  }
}
