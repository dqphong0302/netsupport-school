import 'package:flutter/material.dart';

import 'assets.dart';

/// v11 floating Tutor Toolbar shown when the main Console window is minimised.
/// Covers Mute, Notes, Scan, Chat, Message, Announce, Show, Lock, Blank All,
/// Block Internet and Restore (docs/32 [M48], docs/42 P1.1).
class TutorToolbar extends StatelessWidget {
  const TutorToolbar({
    super.key,
    required this.sharing,
    required this.locked,
    required this.blanked,
    required this.webBlocked,
    required this.canShow,
    required this.toolsEnabled,
    required this.onlineCount,
    required this.onNotes,
    required this.onScan,
    required this.onChat,
    required this.onMessage,
    required this.onShow,
    required this.onLock,
    required this.onBlankAll,
    required this.onBlockInternet,
    required this.onRestore,
  });

  final bool sharing;
  final bool locked;
  final bool blanked;
  final bool webBlocked;
  final bool canShow;
  final bool toolsEnabled;
  final int onlineCount;
  final VoidCallback onNotes;
  final VoidCallback? onScan;
  final VoidCallback? onChat;
  final VoidCallback? onMessage;
  final VoidCallback? onShow;
  final VoidCallback? onLock;
  final VoidCallback? onBlankAll;
  final VoidCallback? onBlockInternet;
  final VoidCallback onRestore;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const ValueKey('tutor-toolbar'),
      height: 62,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xfff7f9fc), Color(0xffe1e8f2)],
        ),
        border: Border(bottom: BorderSide(color: Color(0xffb5c0d0))),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            const _TutorButton(
              id: 'mute',
              icon: 'tb_mute',
              tooltip: 'Tắt tiếng (chưa hỗ trợ âm thanh ở Phase 1)',
              onPressed: null,
            ),
            _TutorButton(
              id: 'notes',
              icon: 'tt_notes',
              tooltip: 'Ghi chú bài giảng',
              onPressed: onNotes,
            ),
            _TutorButton(
              id: 'scan',
              icon: 'tb_scan',
              tooltip: onlineCount == 0
                  ? 'Quét màn hình (chưa có máy online)'
                  : 'Quét màn hình lần lượt',
              onPressed: onScan,
            ),
            const _TutorDivider(),
            _TutorButton(
              id: 'chat',
              icon: 'mi_chat',
              tooltip: 'Trò chuyện với học sinh',
              onPressed: onChat,
            ),
            _TutorButton(
              id: 'message',
              icon: 'mi_message',
              tooltip: 'Gửi tin nhắn',
              onPressed: onMessage,
            ),
            const _TutorButton(
              id: 'announce',
              icon: 'mi_announce',
              tooltip: 'Thông báo giọng nói (chưa hỗ trợ âm thanh ở Phase 1)',
              onPressed: null,
            ),
            const _TutorDivider(),
            _TutorButton(
              id: 'show',
              icon: 'tb_show',
              tooltip: sharing ? 'Dừng trình chiếu' : 'Trình chiếu cho lớp',
              active: sharing,
              onPressed: canShow ? onShow : null,
            ),
            _TutorButton(
              id: 'lock',
              icon: 'tb_lock',
              tooltip: locked ? 'Mở khóa màn hình' : 'Khóa màn hình',
              active: locked,
              onPressed: toolsEnabled ? onLock : null,
            ),
            _TutorButton(
              id: 'blank_all',
              icon: 'tb_blank_all',
              tooltip: blanked ? 'Bật lại màn hình' : 'Tắt màn hình (Blank All)',
              active: blanked,
              onPressed: toolsEnabled ? onBlankAll : null,
            ),
            _TutorButton(
              id: 'block_internet',
              icon: 'tt_block_all_web',
              tooltip: webBlocked
                  ? 'Mở lại Internet cho lớp'
                  : 'Chặn tất cả Internet',
              active: webBlocked,
              onPressed: toolsEnabled ? onBlockInternet : null,
            ),
            const _TutorDivider(),
            _TutorButton(
              id: 'restore',
              icon: 'tt_restore',
              tooltip: 'Khôi phục cửa sổ chính ($onlineCount online)',
              onPressed: onRestore,
            ),
          ],
        ),
      ),
    );
  }
}

class _TutorDivider extends StatelessWidget {
  const _TutorDivider();

  @override
  Widget build(BuildContext context) => Container(
    width: 1,
    height: 36,
    margin: const EdgeInsets.symmetric(horizontal: 4),
    color: const Color(0xffbcc6d4),
  );
}

class _TutorButton extends StatelessWidget {
  const _TutorButton({
    required this.id,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.active = false,
  });

  final String id;
  final String icon;
  final String tooltip;
  final VoidCallback? onPressed;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null;
    return Tooltip(
      message: tooltip,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 2),
        child: Material(
          color: active ? const Color(0xffd2e3fc) : Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(5),
            side: active
                ? const BorderSide(color: Color(0xff3874c8))
                : BorderSide.none,
          ),
          child: InkWell(
            key: ValueKey('tutor-toolbar-$id'),
            borderRadius: BorderRadius.circular(5),
            onTap: onPressed,
            child: SizedBox(
              width: 44,
              height: 44,
              child: Center(
                child: AssetIcon(
                  ShellAssets.tutorToolbar(icon),
                  size: 30,
                  enabled: enabled,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Quick persistent notes dialog for the teacher (saved in preferences).
Future<String?> showTutorNotesDialog(BuildContext context, String initial) =>
    showDialog<String>(
      context: context,
      builder: (context) => _TutorNotesDialog(initial: initial),
    );

class _TutorNotesDialog extends StatefulWidget {
  const _TutorNotesDialog({required this.initial});
  final String initial;

  @override
  State<_TutorNotesDialog> createState() => _TutorNotesDialogState();
}

class _TutorNotesDialogState extends State<_TutorNotesDialog> {
  late final controller = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Ghi chú giảng viên'),
    content: SizedBox(
      width: 440,
      child: TextField(
        key: const ValueKey('tutor-notes-field'),
        controller: controller,
        autofocus: true,
        maxLines: 8,
        decoration: const InputDecoration(
          hintText: 'Ghi chú nhanh cho buổi học…',
          border: OutlineInputBorder(),
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Hủy'),
      ),
      FilledButton(
        onPressed: () => Navigator.pop(context, controller.text),
        child: const Text('Lưu'),
      ),
    ],
  );
}
