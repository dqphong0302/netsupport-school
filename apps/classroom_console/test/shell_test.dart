import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:classroom_console/main.dart';
import 'package:classroom_console/agent.dart';
import 'package:classroom_console/shell/student_icons.dart';

import 'support/shell.dart';

class LiveAgent extends Agent {
  LiveAgent() : super([]);
  @override
  bool get connected => true;
  String? observed;
  final List<String> requests = [];
  @override
  Future<void> openObserve(Map<String, dynamic> row) async {
    observed = row['id'] as String;
  }

  @override
  Future<Map<String, dynamic>> request(
    String action, {
    Iterable<String> selected = const [],
    Map<String, dynamic>? input,
    Duration timeout = const Duration(seconds: 20),
  }) async {
    requests.add(action);
    return {'ok': true};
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
  Future<LiveAgent> pump(WidgetTester tester, Size size) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final agent = LiveAgent()
      ..state = {
        'phase': 'idle',
        'students': [for (var i = 0; i < 6; i++) student(i, online: i < 5)],
        'tools': {
          'ready': [for (var i = 0; i < 5; i++) '$i'],
          'locked': ['1'],
        },
      };
    await tester.pumpWidget(ClassroomApp(agent: agent));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 1));
    return agent;
  }

  testWidgets('v11 layout: menu bar, labelled toolbar, group bar, modes', (
    tester,
  ) async {
    // A 1920 px Teacher screen fits every toolbar button without overflow.
    await pump(tester, const Size(1920, 1000));
    for (final menu in ['Lớp học', 'Học viên', 'Xem', 'Trợ giúp']) {
      expect(find.byKey(ValueKey('menu-$menu')), findsOneWidget);
    }
    expect(find.text('Tất cả : 6'), findsNWidgets(2));
    expect(find.byKey(const ValueKey('mode-normal')), findsOneWidget);
    expect(find.byKey(const ValueKey('mode-monitor')), findsOneWidget);
    expect(find.byType(StudentIconView), findsOneWidget);
    expect(find.text('5/6 học viên kết nối'), findsOneWidget);
    expect(find.byKey(const ValueKey('tool-overflow')), findsNothing);
    // Same group order as the v11 toolbar: show/view, files, lock, access …
    double x(String id) =>
        tester.getTopLeft(find.byKey(ValueKey('tool-$id'))).dx;
    final order = [
      'show',
      'whiteboard',
      'view',
      'file',
      'collect',
      'lock',
      'unlock',
      'web',
      'apps',
      'manage',
      'communicate',
      'monitor',
      'launch',
      'settings',
    ].map(x).toList();
    expect(order, [...order]..sort());
    await settleTimers(tester);
  });

  testWidgets('click, Ctrl-click and Shift-click select like Windows', (
    tester,
  ) async {
    await pump(tester, const Size(1400, 800));
    await tester.tap(find.text('Máy 1'));
    await tester.pumpAndSettle();
    expect(find.text('Đã chọn : 1'), findsOneWidget);
    await ctrlTap(tester, find.text('Máy 3'));
    expect(find.text('Đã chọn : 2'), findsOneWidget);
    await tester.tap(find.text('Máy 2'));
    await tester.pumpAndSettle();
    await shiftTap(tester, find.text('Máy 4'));
    expect(find.text('Đã chọn : 3'), findsOneWidget);
    // Clicking empty space clears the selection.
    await tester.tapAt(const Offset(1300, 600));
    await tester.pumpAndSettle();
    expect(find.text('Tất cả : 6'), findsWidgets);
    expect(find.textContaining('Đã chọn'), findsNothing);
    await tester.tap(find.byKey(const ValueKey('menu-Học viên')));
    await tester.pumpAndSettle();
    await tapMenuItem(tester, 'Chọn tất cả máy online');
    expect(find.text('Đã chọn : 5'), findsOneWidget);
    await settleTimers(tester);
  });

  testWidgets('double-click opens View; locked Students show a badge', (
    tester,
  ) async {
    final agent = await pump(tester, const Size(1400, 800));
    await tester.tap(find.text('Máy 2'));
    await tester.pump(kDoubleTapMinTime);
    await tester.tap(find.text('Máy 2'));
    await tester.pumpAndSettle();
    expect(agent.observed, '1');
    expect(
      find.byWidgetPredicate(
        (w) =>
            w is Image &&
            w.image is AssetImage &&
            (w.image as AssetImage).assetName.endsWith('badge_locked.png'),
      ),
      findsOneWidget,
    );
    // Offline Students cannot be opened.
    await tester.tap(find.text('Máy 6'));
    await tester.pump(kDoubleTapMinTime);
    await tester.tap(find.text('Máy 6'));
    await tester.pumpAndSettle();
    expect(agent.observed, '1');
    await settleTimers(tester);
  });

  testWidgets('View menu switches icon styles and saves the mode', (
    tester,
  ) async {
    final agent = await pump(tester, const Size(1400, 800));
    for (final style in IconStyle.values) {
      await tester.tap(find.byKey(const ValueKey('menu-Xem')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Kiểu biểu tượng'));
      await tester.pumpAndSettle();
      await tapMenuItem(tester, style.label);
      expect(find.text('Máy 1'), findsOneWidget);
      expect(agent.preferences['icon_style'], style.name);
      if (style == IconStyle.details) {
        expect(find.text('Địa chỉ IP'), findsOneWidget);
      }
    }
    await monitorMode(tester);
    expect(agent.preferences['shell_mode'], 'monitor');
    expect(tester.takeException(), isNull);
    await settleTimers(tester);
  });

  testWidgets('narrow windows move tools into the overflow menu', (
    tester,
  ) async {
    await pump(tester, const Size(740, 520));
    expect(find.byKey(const ValueKey('tool-show')), findsOneWidget);
    expect(find.byKey(const ValueKey('tool-settings')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('tool-overflow')));
    await tester.pumpAndSettle();
    expect(find.text('Cài đặt'), findsOneWidget);
    await closeMenus(tester);
    await monitorMode(tester);
    expect(tester.takeException(), isNull);
    await settleTimers(tester);
  });

  testWidgets('Monitor mode keeps the per-Student menu and offline surface', (
    tester,
  ) async {
    await pump(tester, const Size(1280, 800));
    await monitorMode(tester);
    expect(find.byIcon(Icons.more_vert), findsNWidgets(6));
    Color? cardColor(String name) => tester
        .widget<Card>(
          find.ancestor(of: find.text(name), matching: find.byType(Card)).first,
        )
        .color;
    expect(cardColor('Máy 1'), isNull);
    expect(cardColor('Máy 6'), const Color(0xffd3dae1));
    await tester.tap(find.byIcon(Icons.more_vert).first);
    await tester.pumpAndSettle();
    expect(find.text('Quan sát màn hình'), findsOneWidget);
    await settleTimers(tester);
  });

  testWidgets('P1.1 Tutor Toolbar appears on minimize/menu and restores', (
    tester,
  ) async {
    final agent = await pump(tester, const Size(1280, 800));
    await tester.tap(find.byKey(const ValueKey('menu-Xem')));
    await tester.pumpAndSettle();
    await tapMenuItem(tester, 'Thu nhỏ thành Tutor Toolbar');
    expect(find.byKey(const ValueKey('tutor-toolbar')), findsOneWidget);
    for (final id in const [
      'mute',
      'notes',
      'scan',
      'chat',
      'message',
      'announce',
      'show',
      'lock',
      'blank_all',
      'block_internet',
      'restore',
    ]) {
      expect(find.byKey(ValueKey('tutor-toolbar-$id')), findsOneWidget);
    }
    // Audio buttons are disabled in Phase 1.
    expect(
      tester.widget<InkWell>(find.byKey(const ValueKey('tutor-toolbar-mute')))
          .onTap,
      isNull,
    );
    expect(
      tester
          .widget<InkWell>(find.byKey(const ValueKey('tutor-toolbar-announce')))
          .onTap,
      isNull,
    );
    // Block Internet toggles block_all directly from the floating bar.
    await tester.tap(find.byKey(const ValueKey('tutor-toolbar-block_internet')));
    await tester.pumpAndSettle();
    expect(agent.requests.last, 'tool_policy');
    // Restore brings back the full main window.
    await tester.tap(find.byKey(const ValueKey('tutor-toolbar-restore')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('tutor-toolbar')), findsNothing);
    expect(find.byKey(const ValueKey('menu-Xem')), findsOneWidget);
    await settleTimers(tester);
  });
}
