import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Switches the Console to Monitor mode (thumbnail cards).
Future<void> monitorMode(WidgetTester tester) async {
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const ValueKey('mode-monitor')));
  await tester.pumpAndSettle();
}

/// Opens a toolbar button's dropdown (or presses a plain button).
Future<void> openTool(WidgetTester tester, String id) async {
  await tester.tap(find.byKey(ValueKey('tool-$id')));
  await tester.pumpAndSettle();
}

Finder menuItem(String label) => find.widgetWithText(MenuItemButton, label);

bool menuItemEnabled(WidgetTester tester, String label) =>
    tester.widget<MenuItemButton>(menuItem(label)).onPressed != null;

Future<void> tapMenuItem(WidgetTester tester, String label) async {
  await tester.tap(menuItem(label));
  await tester.pumpAndSettle();
}

/// Closes open menus by clicking the empty lower part of the mode bar.
Future<void> closeMenus(WidgetTester tester) async {
  final height = tester.view.physicalSize.height / tester.view.devicePixelRatio;
  await tester.tapAt(Offset(8, height - 10));
  await tester.pumpAndSettle();
}

/// Ctrl-click: adds a Student to the selection.
Future<void> ctrlTap(WidgetTester tester, Finder target) async {
  await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
  await tester.tap(target);
  await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
  await tester.pumpAndSettle();
}

/// Shift-click: extends the selection from the last clicked Student.
Future<void> shiftTap(WidgetTester tester, Finder target) async {
  await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
  await tester.tap(target);
  await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
  await tester.pumpAndSettle();
}

/// Lets tooltip and double-tap timers run out before the test ends.
Future<void> settleTimers(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 2));
}
