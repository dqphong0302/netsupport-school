import 'package:classroom_console/class/rolling_update.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('RollingUpdatePlan advances 1 -> 10 -> rest on success', () {
    final ids = List.generate(50, (i) => 'pc-${i + 1}');
    final plan = RollingUpdatePlan(targetVersion: '1.3.0', allStudentIds: ids);

    final w1 = plan.nextWave();
    expect(plan.stage, RollingWaveStage.canary);
    expect(w1.length, 1);
    plan.recordResult(w1.first, ok: true);

    final w2 = plan.nextWave();
    expect(plan.stage, RollingWaveStage.pilot);
    expect(w2.length, 10);
    for (final id in w2) {
      plan.recordResult(id, ok: true);
    }

    final w3 = plan.nextWave();
    expect(plan.stage, RollingWaveStage.fullRoom);
    expect(w3.length, 39);
    for (final id in w3) {
      plan.recordResult(id, ok: true);
    }

    expect(plan.nextWave(), isEmpty);
    expect(plan.stage, RollingWaveStage.completed);
    expect(plan.succeeded.length, 50);
  });

  test('RollingUpdatePlan halts and flags rollback if canary fails', () {
    final ids = List.generate(20, (i) => 'pc-${i + 1}');
    final plan = RollingUpdatePlan(targetVersion: '1.3.0', allStudentIds: ids);
    final w1 = plan.nextWave();
    plan.recordResult(w1.first, ok: false);
    expect(plan.nextWave(), isEmpty);
    expect(plan.stage, RollingWaveStage.haltedRollback);
    expect(plan.haltReason, contains('Canary failed'));
  });
}
