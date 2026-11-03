import 'package:flutter/material.dart';

import 'assets.dart';

/// One row of a dropdown or menu-bar menu.
class ToolEntry {
  const ToolEntry(
    this.label, {
    this.onPressed,
    this.icon,
    this.checked,
    this.children,
  }) : divider = false;

  const ToolEntry.divider()
    : label = '',
      onPressed = null,
      icon = null,
      checked = null,
      children = null,
      divider = true;

  final String label;

  /// Null disables the entry.
  final VoidCallback? onPressed;

  /// Optional 16 px drawn icon path.
  final String? icon;

  /// Non-null shows a check mark column.
  final bool? checked;

  /// Non-null turns the entry into a submenu.
  final List<ToolEntry>? children;
  final bool divider;
}

/// A large toolbar button: 32 px drawn icon over a short label, v11 style.
class ToolButton {
  const ToolButton({
    required this.id,
    required this.icon,
    required this.label,
    required this.tooltip,
    this.onPressed,
    this.entries,
    this.badge = 0,
    this.active = false,
  });

  /// Stable id, also used as the widget key (`tool-<id>`).
  final String id;
  final String icon;
  final String label;
  final String tooltip;
  final VoidCallback? onPressed;

  /// When set, pressing opens this dropdown instead of [onPressed].
  final List<ToolEntry>? entries;
  final int badge;

  /// Highlights a toggle that is currently on.
  final bool active;

  bool get enabled =>
      entries != null ? entries!.any(_entryEnabled) : onPressed != null;
}

bool _entryEnabled(ToolEntry e) =>
    !e.divider &&
    (e.onPressed != null || (e.children?.any(_entryEnabled) ?? false));

/// Builds menu rows shared by toolbar dropdowns, the overflow menu and the
/// menu bar.
List<Widget> buildMenuEntries(List<ToolEntry> entries) => [
  for (final e in entries)
    if (e.divider)
      const Divider(height: 8)
    else if (e.children != null)
      SubmenuButton(
        leadingIcon: _leading(e),
        menuChildren: buildMenuEntries(e.children!),
        child: Text(e.label),
      )
    else
      MenuItemButton(
        leadingIcon: _leading(e),
        onPressed: e.onPressed,
        child: Text(e.label),
      ),
];

Widget? _leading(ToolEntry e) {
  if (e.checked != null) {
    return SizedBox(
      width: 16,
      child: e.checked! ? const Icon(Icons.check, size: 16) : null,
    );
  }
  if (e.icon != null) {
    return AssetIcon(e.icon!, size: 16, enabled: _entryEnabled(e));
  }
  return null;
}

const _buttonWidth = 66.0;
const _separatorWidth = 9.0;
const _overflowWidth = 26.0;

/// The v11 main toolbar. `null` items are group separators. Buttons that do
/// not fit move into a trailing ► menu.
class ShellToolbar extends StatelessWidget {
  const ShellToolbar({
    super.key,
    required this.items,
    this.onCustomize,
    this.onPin,
  });

  final List<ToolButton?> items;

  /// Right-click on the toolbar opens the customise dialog.
  final VoidCallback? onCustomize;

  /// Pins a dropdown into a floating panel.
  final ValueChanged<ToolButton>? onPin;

  @override
  Widget build(BuildContext context) {
    final bar = Container(
      height: 62,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xfffbfcfe), Color(0xffe4e9f1)],
        ),
        border: Border(bottom: BorderSide(color: Color(0xffb9c3d1))),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final shown = <ToolButton?>[];
          final hidden = <ToolButton>[];
          var used = 0.0;
          final total = items.fold<double>(
            0,
            (w, i) => w + (i == null ? _separatorWidth : _buttonWidth),
          );
          final limit = total <= constraints.maxWidth
              ? constraints.maxWidth
              : constraints.maxWidth - _overflowWidth;
          for (final item in items) {
            final w = item == null ? _separatorWidth : _buttonWidth;
            if (hidden.isEmpty && used + w <= limit) {
              shown.add(item);
              used += w;
            } else if (item != null) {
              hidden.add(item);
            }
          }
          while (shown.isNotEmpty && shown.last == null) {
            shown.removeLast();
          }
          return Row(
            children: [
              for (final item in shown)
                item == null
                    ? const _Separator()
                    : _ToolbarButton(
                        key: ValueKey('tool-${item.id}'),
                        item,
                        onPin: onPin,
                      ),
              const Spacer(),
              if (hidden.isNotEmpty) _OverflowButton(hidden),
            ],
          );
        },
      ),
    );
    return bar;
  }
}

class _Separator extends StatelessWidget {
  const _Separator();

  @override
  Widget build(BuildContext context) => const SizedBox(
    width: _separatorWidth,
    child: VerticalDivider(
      width: _separatorWidth,
      indent: 8,
      endIndent: 8,
      color: Color(0xffc3ccd8),
    ),
  );
}

class _ToolbarButton extends StatelessWidget {
  const _ToolbarButton(this.item, {super.key, this.onPin});

  final ToolButton item;
  final ValueChanged<ToolButton>? onPin;

  @override
  Widget build(BuildContext context) {
    final enabled = item.enabled;
    Widget face(VoidCallback? onTap) => Tooltip(
      message: item.tooltip,
      waitDuration: const Duration(milliseconds: 500),
      child: InkWell(
        onTap: enabled ? onTap : null,
        onLongPress: item.entries != null && onPin != null
            ? () => onPin!(item)
            : null,
        borderRadius: BorderRadius.circular(3),
        hoverColor: const Color(0x332b6cb0),
        child: Container(
          width: _buttonWidth,
          padding: const EdgeInsets.only(top: 3),
          decoration: item.active
              ? BoxDecoration(
                  color: const Color(0x332b6cb0),
                  border: Border.all(color: const Color(0xff7aa7d6)),
                  borderRadius: BorderRadius.circular(3),
                )
              : null,
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Badge(
                    isLabelVisible: item.badge > 0,
                    label: Text('${item.badge}'),
                    child: AssetIcon(item.icon, size: 32, enabled: enabled),
                  ),
                  if (item.entries != null)
                    Icon(
                      Icons.arrow_drop_down,
                      size: 14,
                      color: enabled ? Colors.black54 : Colors.black26,
                    ),
                ],
              ),
              const SizedBox(height: 1),
              Text(
                item.label,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 10.5,
                  height: 1.05,
                  color: enabled ? const Color(0xff1f2a37) : Colors.black38,
                ),
              ),
            ],
          ),
        ),
      ),
    );
    final entries = item.entries;
    if (entries == null) return face(item.onPressed);
    return MenuAnchor(
      menuChildren: buildMenuEntries(entries),
      builder: (context, controller, _) => face(
        () => controller.isOpen ? controller.close() : controller.open(),
      ),
    );
  }
}

class _OverflowButton extends StatelessWidget {
  const _OverflowButton(this.hidden);

  final List<ToolButton> hidden;

  @override
  Widget build(BuildContext context) => MenuAnchor(
    menuChildren: buildMenuEntries([
      for (final b in hidden)
        ToolEntry(
          b.label.replaceAll('\n', ' '),
          icon: b.icon,
          onPressed: b.entries == null ? b.onPressed : null,
          children: b.entries,
        ),
    ]),
    builder: (context, controller, _) => Tooltip(
      message: 'Thêm công cụ',
      child: InkWell(
        key: const ValueKey('tool-overflow'),
        onTap: () => controller.isOpen ? controller.close() : controller.open(),
        child: const SizedBox(
          width: _overflowWidth,
          height: 56,
          child: Icon(Icons.play_arrow, size: 16),
        ),
      ),
    ),
  );
}

/// A dropdown pinned into a floating, draggable panel (v11 toolbar pin).
class PinnedToolbarPanel extends StatefulWidget {
  const PinnedToolbarPanel({
    super.key,
    required this.title,
    required this.entries,
    required this.onClose,
  });

  final String title;
  final List<ToolEntry> entries;
  final VoidCallback onClose;

  @override
  State<PinnedToolbarPanel> createState() => _PinnedToolbarPanelState();
}

class _PinnedToolbarPanelState extends State<PinnedToolbarPanel> {
  Offset position = const Offset(220, 120);

  @override
  Widget build(BuildContext context) {
    return Positioned(
      left: position.dx,
      top: position.dy,
      child: Material(
        elevation: 10,
        borderRadius: BorderRadius.circular(4),
        child: SizedBox(
          width: 270,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onPanUpdate: (d) => setState(() => position += d.delta),
                child: Container(
                  height: 28,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  color: const Color(0xff3874c8),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          widget.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 11.5,
                          ),
                        ),
                      ),
                      InkWell(
                        key: const ValueKey('pinned-close'),
                        onTap: widget.onClose,
                        child: const Icon(
                          Icons.close,
                          size: 15,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Flexible(
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final e in buildMenuEntries(widget.entries))
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          child: e,
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
