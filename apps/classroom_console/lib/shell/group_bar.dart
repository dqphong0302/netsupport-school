import 'package:flutter/material.dart';

import 'assets.dart';

class ShellGroup {
  const ShellGroup(this.id, this.name, this.members);
  final String id;
  final String name;
  final int members;
}

/// Tabs of Student groups ("Tất cả : 31"), v11 Group bar. [trailing] sits at
/// the right end (search box).
class ShellGroupBar extends StatelessWidget {
  const ShellGroupBar({
    super.key,
    required this.groups,
    required this.current,
    required this.onSelect,
    this.onContextMenu,
    this.trailing,
  });

  final List<ShellGroup> groups;
  final String current;
  final ValueChanged<String> onSelect;
  final void Function(String groupId, Offset position)? onContextMenu;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 30,
      color: const Color(0xff5b6472),
      padding: const EdgeInsets.only(left: 44, right: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (final g in groups)
            _GroupTab(
              key: ValueKey('group-${g.id}'),
              group: g,
              selected: g.id == current,
              onTap: () => onSelect(g.id),
              onContextMenu: onContextMenu == null
                  ? null
                  : (pos) => onContextMenu!(g.id, pos),
            ),
          const Spacer(),
          if (trailing != null)
            Padding(padding: const EdgeInsets.only(bottom: 3), child: trailing),
        ],
      ),
    );
  }
}

class _GroupTab extends StatelessWidget {
  const _GroupTab({
    super.key,
    required this.group,
    required this.selected,
    required this.onTap,
    this.onContextMenu,
  });

  final ShellGroup group;
  final bool selected;
  final VoidCallback onTap;
  final ValueChanged<Offset>? onContextMenu;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(right: 2),
    child: GestureDetector(
      onSecondaryTapDown: onContextMenu == null
          ? null
          : (d) => onContextMenu!(d.globalPosition),
      child: Material(
      color: selected ? Colors.white : const Color(0xffc9d0da),
      borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(6, 4, 10, 4),
          child: Row(
            children: [
              AssetIcon(ShellAssets.student('group_default', 16), size: 16),
              const SizedBox(width: 4),
              Text(
                '${group.name} : ${group.members}',
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.normal,
                ),
              ),
            ],
          ),
        ),
      ),
      ),
    ),
  );
}
