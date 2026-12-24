import 'package:classroom_console/class/batch_summary.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('BatchSummaryBar reports counts and retries failed machines', (tester) async {
    final statuses = <String, String>{
      for (var i = 1; i <= 195; i++) 'pc-$i': 'complete',
      'pc-196': 'pending',
      'pc-197': 'running',
      'pc-198': 'error',
      'pc-199': 'timeout',
      'pc-200': 'failed',
    };
    final summary = BatchCommandSummary.fromStatuses('Khoá màn hình', statuses);
    expect(summary.total, 200);
    expect(summary.succeeded, 195);
    expect(summary.pending, 2);
    expect(summary.failed, 3);

    List<String>? retried;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: BatchSummaryBar(
            summary: summary,
            onRetryFailed: (ids) => retried = ids,
          ),
        ),
      ),
    );
    expect(find.textContaining('195/200 thành công'), findsOneWidget);
    expect(find.textContaining('2 chờ'), findsOneWidget);
    expect(find.textContaining('3 lỗi'), findsOneWidget);

    await tester.tap(find.text('Thử lại máy lỗi'));
    await tester.pump();
    expect(retried, ['pc-198', 'pc-199', 'pc-200']);
  });
}
