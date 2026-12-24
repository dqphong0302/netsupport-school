/// Staged rolling update planner for up to 200+ classroom Students:
/// Wave 1 (1 canary) -> Wave 2 (10 pilot) -> Wave 3 (entire room).
/// Halts automatically and signals rollback if failures exceed the threshold.
enum RollingWaveStage { idle, canary, pilot, fullRoom, completed, haltedRollback }

class RollingUpdatePlan {
  RollingUpdatePlan({
    required this.targetVersion,
    required List<String> allStudentIds,
    this.canarySize = 1,
    this.pilotSize = 10,
    this.maxPilotFailureRate = 0.05,
  }) : _queue = List<String>.from(allStudentIds);

  final String targetVersion;
  final int canarySize;
  final int pilotSize;
  final double maxPilotFailureRate;
  final List<String> _queue;

  RollingWaveStage stage = RollingWaveStage.idle;
  final List<String> currentWave = [];
  final Set<String> succeeded = {};
  final Set<String> failed = {};
  String? haltReason;

  /// Advance to the next wave if the previous wave passed its health gate.
  /// Returns the student IDs to update in this wave (empty if done or halted).
  List<String> nextWave() {
    if (stage == RollingWaveStage.haltedRollback ||
        stage == RollingWaveStage.completed) {
      return const [];
    }
    if (stage != RollingWaveStage.idle) {
      // Evaluate previous wave before advancing.
      final waveTotal = currentWave.length;
      final waveFailed =
          currentWave.where((id) => failed.contains(id)).length;
      final waveSucceeded =
          currentWave.where((id) => succeeded.contains(id)).length;
      if (waveSucceeded + waveFailed < waveTotal) {
        return const []; // Still waiting for in-flight wave.
      }
      if (stage == RollingWaveStage.canary && waveFailed > 0) {
        stage = RollingWaveStage.haltedRollback;
        haltReason = 'Canary failed ($waveFailed/$waveTotal); halting rollout.';
        return const [];
      }
      if (stage == RollingWaveStage.pilot &&
          waveTotal > 0 &&
          waveFailed / waveTotal > maxPilotFailureRate) {
        stage = RollingWaveStage.haltedRollback;
        haltReason =
            'Pilot failure rate ${(waveFailed * 100 / waveTotal).toStringAsFixed(1)}% exceeded threshold; halting rollout.';
        return const [];
      }
    }

    if (_queue.isEmpty) {
      stage = RollingWaveStage.completed;
      currentWave.clear();
      return const [];
    }

    final take = switch (stage) {
      RollingWaveStage.idle => canarySize,
      RollingWaveStage.canary => pilotSize,
      _ => _queue.length,
    };
    stage = switch (stage) {
      RollingWaveStage.idle => RollingWaveStage.canary,
      RollingWaveStage.canary => RollingWaveStage.pilot,
      _ => RollingWaveStage.fullRoom,
    };
    final count = take.clamp(0, _queue.length);
    currentWave
      ..clear()
      ..addAll(_queue.take(count));
    _queue.removeRange(0, count);
    return List<String>.unmodifiable(currentWave);
  }

  void recordResult(String studentId, {required bool ok}) {
    if (ok) {
      succeeded.add(studentId);
      failed.remove(studentId);
    } else {
      failed.add(studentId);
      succeeded.remove(studentId);
    }
  }
}
