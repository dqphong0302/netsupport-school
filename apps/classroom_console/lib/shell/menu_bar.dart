import 'package:flutter/material.dart';

import 'toolbar.dart';

/// One drop-down of the menu bar (School, Student, Group, View ...).
class ShellMenu {
  const ShellMenu(this.title, this.entries);
  final String title;
  final List<ToolEntry> entries;
}

/// The v11 menu bar. Menus without any entry are left out.
class ShellMenuBar extends StatelessWidget {
  const ShellMenuBar({super.key, required this.menus});

  final List<ShellMenu> menus;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 26,
      color: const Color(0xfff3f5f8),
      alignment: Alignment.centerLeft,
      child: MenuBar(
        style: const MenuStyle(
          elevation: WidgetStatePropertyAll(0),
          backgroundColor: WidgetStatePropertyAll(Colors.transparent),
          padding: WidgetStatePropertyAll(EdgeInsets.zero),
        ),
        children: [
          for (final menu in menus)
            if (menu.entries.isNotEmpty)
              SubmenuButton(
                key: ValueKey('menu-${menu.title}'),
                style: const ButtonStyle(
                  padding: WidgetStatePropertyAll(
                    EdgeInsets.symmetric(horizontal: 8),
                  ),
                  textStyle: WidgetStatePropertyAll(TextStyle(fontSize: 12.5)),
                ),
                menuChildren: buildMenuEntries(menu.entries),
                child: Text(menu.title),
              ),
        ],
      ),
    );
  }
}
