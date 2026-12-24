import 'package:classroom_console/class/classroom_workflow.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('RuleDuration computes expirations and detects expiry', () {
    final now = DateTime(2026, 12, 24, 9, 0);
    expect(RuleDuration.untilRemoved.expiresAt(now), isNull);
    final exp30 = RuleDuration.minutes30.expiresAt(now)!;
    expect(exp30, DateTime(2026, 12, 24, 9, 30));
    expect(RuleDuration.isExpired(exp30, DateTime(2026, 12, 24, 9, 29)), isFalse);
    expect(RuleDuration.isExpired(exp30, DateTime(2026, 12, 24, 9, 30)), isTrue);
    final eod = RuleDuration.endOfDay.expiresAt(now)!;
    expect(eod, DateTime(2026, 12, 24, 23, 59, 59));
  });

  test('TeacherProfile JSON round-trip, chat export, and i18n', () {
    const profile = TeacherProfile(
      name: 'Thầy Phong',
      department: 'CNTT',
      locale: 'en',
      safeSearchEnabled: true,
      groupLeaders: {'Nhóm 1': 'pc-01'},
      customTools: [CustomUserTool(label: 'VS Code', command: 'code.exe')],
    );
    final roundTrip = TeacherProfile.fromJson(profile.toJson());
    expect(roundTrip.name, 'Thầy Phong');
    expect(roundTrip.groupLeaders['Nhóm 1'], 'pc-01');
    expect(roundTrip.customTools.single.command, 'code.exe');

    final md = exportChatHistoryMarkdown([
      {'time': '09:05', 'from': 'PC-01', 'text': 'Em cần hỗ trợ'},
    ]);
    expect(md, contains('**[09:05] PC-01**: Em cần hỗ trợ'));
    expect(const ClassroomStrings('en').t('start_class'), 'Start Class');
    expect(const ClassroomStrings('vi').t('start_class'), 'Bắt đầu buổi học');
  });

  testWidgets('ClassWizardDialog builds a LessonPlan', (tester) async {
    LessonPlan? started;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => ElevatedButton(
            onPressed: () => showDialog(
              context: context,
              builder: (_) => ClassWizardDialog(onStart: (p) => started = p),
            ),
            child: const Text('Open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'Lập trình Rust');
    await tester.tap(find.text('Bắt đầu buổi học'));
    await tester.pumpAndSettle();
    expect(started, isNotNull);
    expect(started!.title, 'Lập trình Rust');
    expect(started!.totalMinutes, 40);
  });
}
