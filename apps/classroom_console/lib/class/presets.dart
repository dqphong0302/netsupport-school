import 'package:flutter/material.dart';

import '../agent.dart';
import '../app_dialog.dart';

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
                    icon: const Icon(Icons.delete_outline, size: 18),
                  ),
                ),
            ],
          ),
        ),
      ],
    ),
  );
}
