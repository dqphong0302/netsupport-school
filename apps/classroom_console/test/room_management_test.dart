import 'package:classroom_console/class/room_management.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('CSV export/import and settings password hash round-trip', () {
    final machines = [
      const ManagedMachine(
        id: 'm1',
        name: 'A505-PC01',
        ip: '10.0.55.11',
        mac: 'AA:BB:CC:DD:EE:01',
        os: 'Windows 10',
        version: '1.2.0',
        room: 'A505',
        online: true,
      ),
      const ManagedMachine(
        id: 'm2',
        name: 'A505-PC02',
        ip: '10.0.55.12',
        os: 'Windows 11',
        version: '1.1.0',
        room: 'A505',
        online: false,
        error: 'Timeout, retry',
      ),
    ];
    final csv = exportMachinesCsv(machines);
    final parsed = importMachinesCsv(csv);
    expect(parsed.length, 2);
    expect(parsed[0].ip, '10.0.55.11');
    expect(parsed[1].error, 'Timeout, retry');

    final hash = hashSettingsPassword('secret-123');
    expect(verifySettingsPassword('secret-123', hash), isTrue);
    expect(verifySettingsPassword('wrong', hash), isFalse);
  });

  testWidgets('RoomManagementPage filters 200 machines and exports CSV', (tester) async {
    final machines = List.generate(
      200,
      (i) => ManagedMachine(
        id: 'pc-${i + 1}',
        name: 'PC-${i + 1}',
        ip: '10.0.55.${i + 10}',
        version: i < 195 ? '1.2.0' : '1.1.0',
        room: 'A505',
        online: i < 190,
      ),
    );
    String? exported;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: RoomManagementPage(
            machines: machines,
            latestVersion: '1.2.0',
            onExportCsv: (csv) => exported = csv,
          ),
        ),
      ),
    );
    expect(find.text('Xuất CSV (200)'), findsOneWidget);
    await tester.tap(find.text('Xuất CSV (200)'));
    expect(exported, isNotNull);
    expect(exported!.split('\n').where((l) => l.isNotEmpty).length, 201);
  });
}
