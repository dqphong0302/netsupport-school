import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import 'assets.dart';

/// The four List view styles of v11's Normal mode.
enum IconStyle {
  large('Biểu tượng lớn'),
  small('Biểu tượng nhỏ'),
  list('Danh sách'),
  details('Chi tiết'),
  layout('Sơ đồ phòng');

  const IconStyle(this.label);
  final String label;

  static IconStyle fromId(Object? id) => IconStyle.values.firstWhere(
    (s) => s.name == id,
    orElse: () => IconStyle.large,
  );
}

/// Selects on primary-button press, like Windows Explorer: no wait for a
/// possible double-click, and Ctrl/Shift are read while still held.
class SelectOnPress extends StatelessWidget {
  const SelectOnPress({super.key, required this.onSelect, required this.child});

  final VoidCallback onSelect;
  final Widget child;

  @override
  Widget build(BuildContext context) => Listener(
    onPointerDown: (e) {
      if (e.buttons == kPrimaryButton) onSelect();
    },
    child: child,
  );
}

/// What the icon view needs to know about one Student row.
class StudentLook {
  const StudentLook({
    required this.label,
    required this.avatar,
    this.badges = const [],
    this.details = const [],
  });

  final String label;

  /// Avatar base name, e.g. `student_online`.
  final String avatar;

  /// Badge base names, most important first.
  final List<String> badges;

  /// Cells after the name column in Details style.
  final List<String> details;
}

/// Student icons in Normal mode: avatar, name label and status badges.
/// Click selects (Ctrl/Cmd adds, Shift extends), double-click opens View,
/// right-click opens the Student menu, hovering shows the thumbnail.
class StudentIconView extends StatelessWidget {
  const StudentIconView({
    super.key,
    required this.rows,
    required this.style,
    required this.selected,
    required this.look,
    required this.onSelect,
    required this.onOpen,
    required this.onMenu,
    required this.onClear,
    this.thumbnail,
    this.detailHeaders = const [],
  });

  final List<Map<String, dynamic>> rows;
  final IconStyle style;
  final Set<String> selected;
  final StudentLook Function(Map<String, dynamic> row) look;
  final ValueChanged<String> onSelect;
  final ValueChanged<Map<String, dynamic>> onOpen;
  final void Function(Map<String, dynamic> row, Offset at) onMenu;
  final VoidCallback onClear;
  final Widget? Function(Map<String, dynamic> row)? thumbnail;
  final List<String> detailHeaders;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onClear,
      child: ColoredBox(
        color: Colors.white,
        child: switch (style) {
          IconStyle.details => _details(),
          IconStyle.list => LayoutBuilder(
            builder: (context, c) => SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.all(8),
              child: SizedBox(
                height: c.maxHeight - 16,
                child: Wrap(
                  direction: Axis.vertical,
                  spacing: 2,
                  runSpacing: 16,
                  children: [for (final r in rows) _item(r, small: true)],
                ),
              ),
            ),
          ),
          _ => GridView.builder(
            padding: const EdgeInsets.all(12),
            gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
              maxCrossAxisExtent: style == IconStyle.large ? 104 : 168,
              mainAxisExtent: style == IconStyle.large ? 86 : 26,
              crossAxisSpacing: style == IconStyle.large ? 10 : 4,
              mainAxisSpacing: style == IconStyle.large ? 14 : 4,
            ),
            itemCount: rows.length,
            itemBuilder: (_, i) => _item(rows[i], small: style == IconStyle.small),
          ),
        },
      ),
    );
  }

  /// One large icon with its interactions, for the classroom layout.
  Widget icon(Map<String, dynamic> r) => _item(r, small: false);

  Widget _interactive(Map<String, dynamic> r, Widget child) {
    final id = '${r['id']}';
    final thumb = thumbnail?.call(r);
    final body = SelectOnPress(
      onSelect: () => onSelect(id),
      child: GestureDetector(
        key: ValueKey('student-icon-$id'),
        behavior: HitTestBehavior.opaque,
        // Claims the tap so the background does not clear the selection;
        // selecting already happened on press.
        onTap: () {},
        onDoubleTap: () => onOpen(r),
        onSecondaryTapDown: (d) {
          if (!selected.contains(id)) onSelect(id);
          onMenu(r, d.globalPosition);
        },
        child: child,
      ),
    );
    if (thumb == null) return body;
    return Tooltip(
      waitDuration: const Duration(milliseconds: 450),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: const Color(0xff8a96a8)),
        boxShadow: const [BoxShadow(blurRadius: 6, color: Color(0x33000000))],
      ),
      padding: const EdgeInsets.all(3),
      richMessage: WidgetSpan(child: SizedBox(width: 240, child: thumb)),
      child: body,
    );
  }

  Widget _avatar(StudentLook l, double size) {
    final badgeSize = size >= 48 ? 16 : 12;
    final shown = size >= 32 ? l.badges.take(2).toList() : const <String>[];
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          AssetIcon(ShellAssets.student(l.avatar, size.toInt()), size: size),
          for (var i = 0; i < shown.length; i++)
            Positioned(
              right: -4.0 + i * (badgeSize - 2),
              bottom: -2,
              child: AssetIcon(
                ShellAssets.badge(shown[i], size: badgeSize),
                size: badgeSize.toDouble(),
              ),
            ),
        ],
      ),
    );
  }

  Widget _item(Map<String, dynamic> r, {required bool small}) {
    final l = look(r);
    final isSelected = selected.contains('${r['id']}');
    final label = Container(
      padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 1),
      decoration: BoxDecoration(
        color: isSelected ? const Color(0xff3874c8) : Colors.white,
        border: Border.all(
          color: isSelected ? const Color(0xff2a5ea8) : const Color(0xffa6b0bf),
          width: 0.8,
        ),
      ),
      child: Text(
        l.label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        textAlign: TextAlign.center,
        style: TextStyle(
          fontSize: 10.5,
          color: isSelected ? Colors.white : const Color(0xff1f2a37),
        ),
      ),
    );
    if (small) {
      return _interactive(
        r,
        SizedBox(
          width: 160,
          height: 22,
          child: Row(
            children: [
              _avatar(l, 16),
              const SizedBox(width: 4),
              Flexible(child: label),
              if (l.badges.isNotEmpty) ...[
                const SizedBox(width: 3),
                AssetIcon(ShellAssets.badge(l.badges.first), size: 12),
              ],
            ],
          ),
        ),
      );
    }
    return _interactive(
      r,
      SizedBox(
        width: 92,
        child: Column(
          children: [
            _avatar(l, 48),
            const SizedBox(height: 4),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 88),
              child: label,
            ),
          ],
        ),
      ),
    );
  }

  Widget _details() {
    const header = TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600);
    return Column(
      children: [
        Container(
          color: const Color(0xffeef1f5),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
          child: Row(
            children: [
              const SizedBox(width: 22),
              const Expanded(flex: 3, child: Text('Tên', style: header)),
              for (final h in detailHeaders)
                Expanded(flex: 2, child: Text(h, style: header)),
            ],
          ),
        ),
        Expanded(
          child: ListView.builder(
            itemCount: rows.length,
            itemExtent: 24,
            itemBuilder: (_, i) {
              final r = rows[i];
              final l = look(r);
              final isSelected = selected.contains('${r['id']}');
              return _interactive(
                r,
                Container(
                  color: isSelected ? const Color(0xffd5e4f7) : null,
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  child: DefaultTextStyle.merge(
                    style: const TextStyle(fontSize: 11.5),
                    child: Row(
                      children: [
                        _avatar(l, 16),
                        const SizedBox(width: 6),
                        Expanded(
                          flex: 3,
                          child: Text(l.label, overflow: TextOverflow.ellipsis),
                        ),
                        for (final d in l.details)
                          Expanded(
                            flex: 2,
                            child: Text(d, overflow: TextOverflow.ellipsis),
                          ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}
