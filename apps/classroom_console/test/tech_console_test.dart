import 'package:classroom_console/class/tech_console.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('TechConsoleView lists inventory and dispatches multi-host command',
      (tester) async {
    String? ranCmd;
    List<String>? ranTargets;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: TechConsoleView(
            machines: const [
              TechMachineInventory(
                id: 'pc-1',
                name: 'A505-PC01',
                os: 'Windows 10 Pro',
                cpuCores: 8,
                ramMb: 12288,
                printBlocked: true,
                opticalBlocked: true,
              ),
              TechMachineInventory(
                id: 'pc-2',
                name: 'A505-PC02',
                os: 'Windows 11 Pro',
                cpuCores: 16,
                ramMb: 16384,
              ),
            ],
            onRunMultiCommand: (cmd, targets) {
              ranCmd = cmd;
              ranTargets = targets;
            },
          ),
        ),
      ),
    );
    expect(find.text('A505-PC01'), findsOneWidget);
    expect(find.text('NoPrint · NoCD'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'hostname');
    await tester.tap(find.text('Chạy (2 máy)'));
    await tester.pump();
    expect(ranCmd, 'hostname');
    expect(ranTargets, ['pc-1', 'pc-2']);
  });
}
