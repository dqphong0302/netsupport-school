import 'dart:async';

import 'package:flutter/material.dart';

import '../agent.dart';
import '../app_dialog.dart';

/// The running lesson from the Teacher agent, or null.
Map? currentLesson(Agent agent) {
  final lesson = ((agent.state['tools'] as Map?) ?? const {})['lesson'];
  return lesson is Map ? lesson : null;
}

/// Reward stars per Student id.
Map<String, int> rewardStars(Agent agent) {
  final raw = ((agent.state['tools'] as Map?) ?? const {})['rewards'];
  return {
    if (raw is Map)
      for (final e in raw.entries)
        if (e.value is num) '${e.key}': (e.value as num).toInt(),
  };
}

String minutesLeft(Map lesson, DateTime now) {
  final ends = lesson['ends_ms'];
  if (ends is! num || ends <= 0) return '';
  final left = ((ends - now.millisecondsSinceEpoch) / 60000).ceil();
  return left <= 0 ? 'Hết giờ' : 'Còn $left phút';
}

/// v11 Lesson details [M62]: starts or edits the lesson shown on the Student
/// toolbars.
Future<void> showLessonDialog(BuildContext context, Agent agent) =>
    showDialog<void>(
      context: context,
      builder: (context) => _LessonDialog(agent: agent),
    );

class _LessonDialog extends StatefulWidget {
  const _LessonDialog({required this.agent});
  final Agent agent;

  @override
  State<_LessonDialog> createState() => _LessonDialogState();
}

class _LessonDialogState extends State<_LessonDialog> {
  late final Map? lesson = currentLesson(widget.agent);
  late final title = TextEditingController(text: '${lesson?['title'] ?? ''}');
  late final teacher = TextEditingController(
    text: '${lesson?['teacher'] ?? ''}',
  );
  late final objectives = TextEditingController(
    text: '${lesson?['objectives'] ?? ''}',
  );
  late final minutes = TextEditingController(text: '45');
  String? error;

  @override
  void dispose() {
    title.dispose();
    teacher.dispose();
    objectives.dispose();
    minutes.dispose();
    super.dispose();
  }

  Future<void> save() async {
    final result = await widget.agent.request(
      'lesson_set',
      input: {
        'lesson': {
          'title': title.text,
          'teacher': teacher.text,
          'objectives': objectives.text,
          'minutes': int.tryParse(minutes.text.trim()) ?? 0,
        },
      },
    );
    if (!mounted) return;
    if (result['ok'] == true) {
      Navigator.pop(context);
    } else {
      setState(() => error = widget.agent.error ?? Agent.failure(result));
    }
  }

  @override
  Widget build(BuildContext context) => AppDialog(
    icon: Icons.menu_book_outlined,
    title: lesson == null ? 'Bắt đầu bài học' : 'Sửa bài học',
    subtitle: 'Hiện trên thanh công cụ của học viên',
    width: 520,
    footerLeading: error == null
        ? null
        : Text(error!, style: const TextStyle(color: Color(0xffb83b40))),
    actions: [
      AppDialog.cancel(context),
      AppDialog.primary(label: 'Lưu', icon: Icons.check, onPressed: save),
    ],
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        TextField(
          key: const ValueKey('lesson-title'),
          controller: title,
          maxLength: 80,
          decoration: const InputDecoration(labelText: 'Lớp / môn học'),
        ),
        TextField(
          controller: teacher,
          maxLength: 60,
          decoration: const InputDecoration(labelText: 'Giảng viên'),
        ),
        TextField(
          controller: objectives,
          maxLength: 300,
          maxLines: 2,
          decoration: const InputDecoration(labelText: 'Mục tiêu bài học'),
        ),
        TextField(
          key: const ValueKey('lesson-minutes'),
          controller: minutes,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(
            labelText: 'Thời lượng (phút, 0 = không giới hạn)',
          ),
        ),
      ],
    ),
  );
}

/// v11 Lesson bar [M44]: the running lesson and its time left.
class LessonBar extends StatefulWidget {
  const LessonBar({super.key, required this.agent, required this.onEdit});
  final Agent agent;
  final VoidCallback onEdit;

  @override
  State<LessonBar> createState() => _LessonBarState();
}

class _LessonBarState extends State<LessonBar> {
  Timer? timer;

  @override
  void initState() {
    super.initState();
    timer = Timer.periodic(const Duration(seconds: 20), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final lesson = currentLesson(widget.agent);
    if (lesson == null) return const SizedBox.shrink();
    final left = minutesLeft(lesson, DateTime.now());
    final parts = [
      for (final key in const ['title', 'teacher', 'objectives'])
        if ('${lesson[key] ?? ''}'.isNotEmpty) '${lesson[key]}',
    ];
    return Container(
      key: const ValueKey('lesson-bar'),
      color: const Color(0xffe8f0fb),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      child: Row(
        children: [
          const Icon(Icons.menu_book_outlined, size: 16),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              parts.join('  ·  '),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 12),
            ),
          ),
          if (left.isNotEmpty)
            Text(
              left,
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
            ),
          TextButton(onPressed: widget.onEdit, child: const Text('Sửa')),
          TextButton(
            onPressed: () =>
                widget.agent.request('lesson_set', input: {'lesson': null}),
            child: const Text('Kết thúc'),
          ),
        ],
      ),
    );
  }
}

/// Saved preset messages (v11 [M170]).
List<String> presetMessages(Agent agent) {
  final raw = agent.preferences['preset_messages'];
  return raw is List
      ? [
          for (final m in raw)
            if (m is String && m.isNotEmpty) m,
        ]
      : const [
          'Hãy chú ý lên màn hình giảng viên.',
          'Còn 5 phút, hãy lưu bài.',
          'Hãy nộp bài ngay bây giờ.',
        ];
}

Future<void> managePresetMessages(BuildContext context, Agent agent) =>
    showDialog<void>(
      context: context,
      builder: (context) => _PresetDialog(agent: agent),
    );

class _PresetDialog extends StatefulWidget {
  const _PresetDialog({required this.agent});
  final Agent agent;

  @override
  State<_PresetDialog> createState() => _PresetDialogState();
}

class _PresetDialogState extends State<_PresetDialog> {
  late List<String> presets = [...presetMessages(widget.agent)];
  final controller = TextEditingController();

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  void save() => widget.agent.savePreferences({'preset_messages': presets});

  @override
  Widget build(BuildContext context) => AppDialog(
    icon: Icons.quickreply_outlined,
    title: 'Tin nhắn mẫu',
    width: 520,
    height: 360,
    scrollable: false,
    actions: [AppDialog.cancel(context, label: 'Đóng')],
    child: Column(
      children: [
        Row(
          children: [
            Expanded(
              child: TextField(
                key: const ValueKey('preset-input'),
                controller: controller,
                maxLength: 500,
                decoration: const InputDecoration(
                  hintText: 'Thêm tin nhắn mẫu',
                  counterText: '',
                ),
              ),
            ),
            IconButton(
              key: const ValueKey('preset-add'),
              tooltip: 'Thêm',
              onPressed: () {
                final text = controller.text.trim();
                if (text.isEmpty || presets.contains(text)) return;
                setState(() => presets = [...presets, text]);
                controller.clear();
                save();
              },
              icon: const Icon(Icons.add),
            ),
          ],
        ),
        Expanded(
          child: ListView(
            children: [
              for (final p in presets)
                ListTile(
                  dense: true,
                  title: Text(p),
                  trailing: IconButton(
                    tooltip: 'Xoá',
                    onPressed: () {
                      setState(
                        () => presets = [
                          for (final x in presets)
                            if (x != p) x,
                        ],
                      );
                      save();
                    },
                    icon: const Icon(Icons.delete_outline),
                  ),
                ),
            ],
          ),
        ),
      ],
    ),
  );
}
