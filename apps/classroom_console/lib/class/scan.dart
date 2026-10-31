import 'dart:async';

import 'package:flutter/material.dart';

import '../agent.dart';
import 'visibility.dart';

/// v11 Scan [M108]: cycles through the Students' screens, one or several at a
/// time, using the live thumbnails the Teacher already receives.
Future<void> showScan(
  BuildContext context,
  Agent agent, {
  required List<String> ids,
  required String title,
  required void Function(Map<String, dynamic> row) onView,
}) => showDialog<void>(
  context: context,
  builder: (context) => Dialog(
    insetPadding: const EdgeInsets.all(24),
    child: SizedBox(
      width: 960,
      height: 640,
      child: ScanView(agent: agent, ids: ids, title: title, onView: onView),
    ),
  ),
);

class ScanView extends StatefulWidget {
  const ScanView({
    super.key,
    required this.agent,
    required this.ids,
    required this.title,
    required this.onView,
  });

  final Agent agent;

  /// Students to scan, in display order.
  final List<String> ids;
  final String title;
  final void Function(Map<String, dynamic> row) onView;

  @override
  State<ScanView> createState() => _ScanViewState();
}

class _ScanViewState extends State<ScanView> {
  int screens = 1;
  int seconds = 5;
  int start = 0;
  bool auto = true;
  Timer? timer;

  List<Map<String, dynamic>> get rows => [
    for (final id in widget.ids)
      ...widget.agent.students.where(
        (r) => r['id'] == id && r['online'] == true,
      ),
  ];

  @override
  void initState() {
    super.initState();
    widget.agent.addListener(_changed);
    _schedule();
  }

  @override
  void dispose() {
    timer?.cancel();
    widget.agent.removeListener(_changed);
    super.dispose();
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  void _schedule() {
    timer?.cancel();
    if (auto) {
      timer = Timer.periodic(Duration(seconds: seconds), (_) => _step(1));
    }
  }

  void _step(int direction) {
    final n = rows.length;
    if (n == 0) return;
    setState(() => start = (start + direction * screens) % n);
  }

  @override
  Widget build(BuildContext context) {
    final all = rows;
    final shown = [
      for (var i = 0; i < screens && i < all.length; i++)
        all[(start + i) % all.length],
    ];
    return Column(
      children: [
        Container(
          color: const Color(0xffeef1f5),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          child: Row(
            children: [
              Text(
                '${widget.title} · ${all.isEmpty ? 0 : start % all.length + 1}/${all.length}',
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              const Spacer(),
              IconButton(
                key: const ValueKey('scan-previous'),
                tooltip: 'Trước',
                onPressed: all.isEmpty ? null : () => _step(-1),
                icon: const Icon(Icons.skip_previous),
              ),
              IconButton(
                key: const ValueKey('scan-auto'),
                tooltip: auto ? 'Tạm dừng tự động' : 'Tự động',
                isSelected: auto,
                onPressed: () {
                  setState(() => auto = !auto);
                  _schedule();
                },
                icon: Icon(auto ? Icons.pause : Icons.play_arrow),
              ),
              IconButton(
                key: const ValueKey('scan-next'),
                tooltip: 'Sau',
                onPressed: all.isEmpty ? null : () => _step(1),
                icon: const Icon(Icons.skip_next),
              ),
              const SizedBox(width: 8),
              DropdownButton<int>(
                value: seconds,
                underline: const SizedBox(),
                items: [
                  for (final s in const [3, 5, 10, 15, 30])
                    DropdownMenuItem(value: s, child: Text('$s giây')),
                ],
                onChanged: (v) {
                  setState(() => seconds = v ?? seconds);
                  _schedule();
                },
              ),
              const SizedBox(width: 8),
              SegmentedButton<int>(
                showSelectedIcon: false,
                segments: const [
                  ButtonSegment(value: 1, label: Text('1')),
                  ButtonSegment(value: 2, label: Text('2')),
                  ButtonSegment(value: 4, label: Text('4')),
                ],
                selected: {screens},
                onSelectionChanged: (v) => setState(() => screens = v.first),
              ),
              IconButton(
                tooltip: 'Đóng',
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.close),
              ),
            ],
          ),
        ),
        Expanded(
          child: all.isEmpty
              ? const Center(child: Text('Không có máy học viên online'))
              : GridView.count(
                  padding: const EdgeInsets.all(8),
                  crossAxisCount: screens == 1 ? 1 : 2,
                  childAspectRatio: 16 / 9 * (screens == 2 ? 0.5 : 1),
                  mainAxisSpacing: 8,
                  crossAxisSpacing: 8,
                  children: [for (final r in shown) _screen(r)],
                ),
        ),
      ],
    );
  }

  Widget _screen(Map<String, dynamic> r) {
    final bytes = widget.agent.images[r['id']];
    return ThumbnailOnScreen(
      key: ValueKey('scan-shown-${r['id']}'),
      agent: widget.agent,
      id: '${r['id']}',
      child: GestureDetector(
        onDoubleTap: () => widget.onView(r),
        child: Stack(
          fit: StackFit.expand,
          children: [
            ColoredBox(
              color: const Color(0xff1f2a37),
              child: bytes == null
                  ? const Icon(
                      Icons.desktop_windows_outlined,
                      color: Colors.white54,
                    )
                  : Image.memory(
                      bytes,
                      fit: BoxFit.contain,
                      gaplessPlayback: true,
                    ),
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: Container(
                color: const Color(0xaa000000),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${r['name']}',
                        style: const TextStyle(color: Colors.white),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    TextButton(
                      onPressed: () => widget.onView(r),
                      child: const Text('Xem máy'),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
