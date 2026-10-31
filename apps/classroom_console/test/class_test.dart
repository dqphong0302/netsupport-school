import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:classroom_console/main.dart';
import 'package:classroom_console/agent.dart';

import 'support/shell.dart';

class ClassAgent extends Agent {
  ClassAgent() : super([]);
  final requests = <(String, List<String>, Map<String, dynamic>?)>[];
  @override
  bool get connected => true;
  String? observed;
  @override
  Future<void> openObserve(Map<String, dynamic> row) async {
    observed = row['id'] as String;
  }

  @override
  Future<Map<String, dynamic>> request(
    String action, {
    Iterable<String> selected = const [],
    Map<String, dynamic>? input,
    Duration timeout = const Duration(seconds: 5),
  }) async {
    requests.add((action, selected.toList(), input));
    return {'ok': true, 'job_id': 'job'};
  }
}

Map<String, dynamic> student(int i, {bool online = true}) => {
  'id': '$i',
  'name': 'Máy ${i + 1}',
  'ip': '10.0.55.${i + 11}',
  'online': online,
  'monitoring': 'ready',
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  Future<ClassAgent> pump(
    WidgetTester tester, {
    Map<String, dynamic> tools = const {},
  }) async {
    tester.view.physicalSize = const Size(1500, 850);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final agent = ClassAgent()
      ..state = {
        'phase': 'idle',
        'students': [for (var i = 0; i < 4; i++) student(i)],
        'tools': {
          'ready': ['0', '1', '2', '3'],
          'capabilities': {
            for (var i = 0; i < 3; i++) '$i': {'notes': 1, 'blank': 1},
          },
          ...tools,
        },
      };
    await tester.pumpWidget(ClassroomApp(agent: agent));
    await tester.pumpAndSettle();
    return agent;
  }

  Future<void> openMenu(WidgetTester tester, String title) async {
    await tester.tap(find.byKey(ValueKey('menu-$title')));
    await tester.pumpAndSettle();
  }

  testWidgets('groups: create from selection, filter, rename, delete', (
    tester,
  ) async {
    final agent = await pump(tester);
    await tester.tap(find.text('Máy 1'));
    await ctrlTap(tester, find.text('Máy 2'));
    await openMenu(tester, 'Nhóm');
    await tapMenuItem(tester, 'Tạo nhóm từ máy đã chọn…');
    await tester.enterText(find.byKey(const ValueKey('group-name')), 'Bàn 1');
    await tester.tap(find.text('Lưu'));
    await tester.pumpAndSettle();
    expect(find.text('Bàn 1 : 2'), findsWidgets);
    expect(find.text('Máy 3'), findsNothing);
    expect((agent.preferences['groups'] as List).single['members'], ['0', '1']);
    // Without a selection, commands go to the open group only.
    await openTool(tester, 'communicate');
    await tapMenuItem(tester, 'Chat…');
    expect(find.textContaining('nhóm Bàn 1 (2 máy online)'), findsOneWidget);
    await tester.enterText(
      find.byKey(const ValueKey('chat-input')),
      'Xin chào',
    );
    await tester.tap(find.byKey(const ValueKey('chat-send')));
    await tester.pumpAndSettle();
    expect(agent.requests.last.$1, 'tool_chat');
    expect(agent.requests.last.$2, ['0', '1']);
    await tester.tap(find.text('Đóng'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('group-all')));
    await tester.pumpAndSettle();
    expect(find.text('Máy 3'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('group-g1')));
    await tester.pumpAndSettle();
    await openMenu(tester, 'Nhóm');
    await tapMenuItem(tester, 'Xoá nhóm');
    expect(agent.preferences['groups'], isEmpty);
    expect(find.text('Máy 3'), findsOneWidget);
    await settleTimers(tester);
  });

  testWidgets('classroom layout: drag places an icon and lock stops it', (
    tester,
  ) async {
    final agent = await pump(tester);
    await openMenu(tester, 'Bố cục');
    await tapMenuItem(tester, 'Hiện sơ đồ phòng');
    final icon = find.byKey(const ValueKey('layout-0'));
    final before = tester.getTopLeft(icon);
    await tester.drag(icon, const Offset(300, 200));
    await tester.pumpAndSettle();
    final moved = tester.getTopLeft(icon);
    expect(moved.dx, greaterThan(before.dx + 250));
    expect((agent.preferences['layout_positions'] as Map).keys, ['0']);
    await openMenu(tester, 'Bố cục');
    await tapMenuItem(tester, 'Khóa bố cục');
    await tester.drag(icon, const Offset(-200, 0));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(icon), moved);
    await settleTimers(tester);
  });

  testWidgets('Blank sends the blank power command and shows its badge', (
    tester,
  ) async {
    final agent = await pump(
      tester,
      tools: {
        'blanked': ['2'],
        'locked': ['2'],
      },
    );
    expect(
      find.byWidgetPredicate(
        (w) =>
            w is Image &&
            w.image is AssetImage &&
            (w.image as AssetImage).assetName.endsWith('badge_blank.png'),
      ),
      findsOneWidget,
    );
    await openTool(tester, 'blank');
    expect(agent.requests.first.$1, 'tool_power');
    expect(agent.requests.first.$3?['op'], 'blank');
    await tester.pump(const Duration(seconds: 10));
    await settleTimers(tester);
  });

  testWidgets('raised hands are announced, listed and cleared', (tester) async {
    final agent = await pump(tester);
    // The first snapshot is the baseline: what is already there is not announced.
    agent.notifyListeners();
    await tester.pump();
    (agent.state['tools'] as Map)['help_requests'] = {
      '1': {'ms': 1, 'text': 'Máy không vào được web'},
    };
    agent.notifyListeners();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.textContaining('Máy 2 đang giơ tay'), findsOneWidget);
    await openTool(tester, 'help');
    expect(find.text('Máy không vào được web'), findsOneWidget);
    await tester.tap(find.text('Xem máy'));
    await tester.pumpAndSettle();
    expect(agent.observed, '1');
    await tester.tap(find.text('Đã xử lý'));
    await tester.pumpAndSettle();
    expect(agent.requests.last.$1, 'tool_help_clear');
    expect(agent.requests.last.$2, ['1']);
    await settleTimers(tester);
  });

  testWidgets('register: only new Students are asked; names replace labels', (
    tester,
  ) async {
    final agent = await pump(
      tester,
      tools: {
        'register': {
          '0': {'name': 'Nguyễn Văn An', 'ms': 1},
        },
        'chat': [
          {'from': 'student', 'student': '1', 'text': 'Em xong rồi', 'ms': 1},
        ],
      },
    );
    expect(find.text('Nguyễn Văn An'), findsOneWidget);
    await openTool(tester, 'register');
    await tapMenuItem(tester, 'Yêu cầu học viên điểm danh');
    expect(agent.requests.last.$1, 'tool_register');
    expect(agent.requests.last.$2, ['0', '1', '2']);
    await tester.pumpAndSettle();
    expect(find.textContaining('1 máy bản cũ bỏ qua'), findsOneWidget);
    await openTool(tester, 'communicate');
    await tapMenuItem(tester, 'Chat…');
    expect(find.text('Em xong rồi'), findsOneWidget);
    await settleTimers(tester);
  });

  testWidgets('Scan cycles through the online Students', (tester) async {
    await pump(tester);
    await openTool(tester, 'scan');
    expect(find.textContaining('1/4'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('scan-next')));
    await tester.pumpAndSettle();
    expect(find.textContaining('2/4'), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
    expect(find.textContaining('3/4'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('scan-auto')));
    await tester.pump(const Duration(seconds: 10));
    expect(find.textContaining('3/4'), findsOneWidget);
    await tester.tap(find.byTooltip('Đóng'));
    await settleTimers(tester);
  });

  testWidgets('Wake-on-LAN uses the MAC a Student reported while online', (
    tester,
  ) async {
    final agent = await pump(
      tester,
      tools: {
        'capabilities': {
          '0': {'mac': 'aa:bb:cc:dd:ee:01'},
          '3': {'mac': 'aa:bb:cc:dd:ee:04'},
        },
      },
    );
    agent.notifyListeners();
    await tester.pump();
    agent.notifyListeners();
    await tester.pump();
    expect(agent.preferences['macs'], {
      '0': 'aa:bb:cc:dd:ee:01',
      '3': 'aa:bb:cc:dd:ee:04',
    });
    // Máy 4 goes offline; the MAC stays known and wakes it.
    (agent.state['students'] as List)[3]['online'] = false;
    ((agent.state['tools'] as Map)['capabilities'] as Map).remove('3');
    agent.notifyListeners();
    await tester.pumpAndSettle();
    await openTool(tester, 'manage');
    await tapMenuItem(tester, 'Bật máy (Wake-on-LAN)');
    expect(agent.requests.last.$1, 'wake');
    expect(agent.requests.last.$3?['macs'], ['aa:bb:cc:dd:ee:04']);
    expect(
      find.textContaining('Đã gửi lệnh bật máy tới 1 máy'),
      findsOneWidget,
    );
    await settleTimers(tester);
  });

  testWidgets('right-click on an icon still opens the Student menu', (
    tester,
  ) async {
    await pump(tester);
    await tester.tap(find.text('Máy 1'), buttons: kSecondaryMouseButton);
    await tester.pumpAndSettle();
    expect(find.text('Quan sát màn hình'), findsOneWidget);
    await settleTimers(tester);
  });
}
