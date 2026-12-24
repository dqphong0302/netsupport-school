import 'package:flutter/material.dart';

/// Aggregate outcome of a class-wide command across up to 200+ Students.
class BatchCommandSummary {
  const BatchCommandSummary({
    required this.commandLabel,
    required this.succeeded,
    required this.pending,
    required this.failedIds,
  });

  final String commandLabel;
  final int succeeded;
  final int pending;
  final List<String> failedIds;

  int get failed => failedIds.length;
  int get total => succeeded + pending + failed;

  /// Compute summary from a map of `studentId -> status` (`complete`/`ok`,
  /// `pending`/`queued`/`running`, or anything else treated as failed).
  factory BatchCommandSummary.fromStatuses(
    String commandLabel,
    Map<String, String> statuses,
  ) {
    var ok = 0;
    var wait = 0;
    final failed = <String>[];
    for (final entry in statuses.entries) {
      final s = entry.value.toLowerCase();
      if (s == 'complete' || s == 'completed' || s == 'ok' || s == 'done') {
        ok++;
      } else if (s == 'pending' || s == 'queued' || s == 'running') {
        wait++;
      } else {
        failed.add(entry.key);
      }
    }
    return BatchCommandSummary(
      commandLabel: commandLabel,
      succeeded: ok,
      pending: wait,
      failedIds: failed,
    );
  }
}

/// Compact bar summarizing a class-wide command with a Retry Failed action.
class BatchSummaryBar extends StatelessWidget {
  const BatchSummaryBar({
    super.key,
    required this.summary,
    this.onRetryFailed,
    this.onDismiss,
  });

  final BatchCommandSummary summary;
  final ValueChanged<List<String>>? onRetryFailed;
  final VoidCallback? onDismiss;

  @override
  Widget build(BuildContext context) {
    final hasFailure = summary.failed > 0;
    return Material(
      color: hasFailure ? const Color(0xfffff4e5) : const Color(0xffeef6ee),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        child: Row(
          children: [
            Icon(
              hasFailure ? Icons.warning_amber_rounded : Icons.check_circle_outline,
              size: 16,
              color: hasFailure ? const Color(0xffb45309) : const Color(0xff15803d),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                '${summary.commandLabel}: ${summary.succeeded}/${summary.total} thành công'
                '${summary.pending > 0 ? ' · ${summary.pending} chờ' : ''}'
                '${summary.failed > 0 ? ' · ${summary.failed} lỗi' : ''}',
                style: const TextStyle(fontSize: 12),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            if (hasFailure && onRetryFailed != null)
              TextButton(
                onPressed: () => onRetryFailed!(summary.failedIds),
                child: const Text('Thử lại máy lỗi'),
              ),
            if (onDismiss != null)
              IconButton(
                icon: const Icon(Icons.close, size: 16),
                tooltip: 'Đóng',
                onPressed: onDismiss,
              ),
          ],
        ),
      ),
    );
  }
}
