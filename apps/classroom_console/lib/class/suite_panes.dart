import 'dart:io';
import 'package:flutter/material.dart';

import '../agent.dart';
import 'room_management.dart';
import 'show_audio.dart';
import 'tech_console.dart';

/// Print & Optical-drive control mode pane (M6), wired live to `tool_print_policy`
/// and `tool_optical_policy`.
class PrintModePane extends StatefulWidget {
  const PrintModePane({
    super.key,
    required this.agent,
    required this.studentIds,
    required this.audience,
  });

  final Agent agent;
  final List<String> studentIds;
  final String audience;

  @override
  State<PrintModePane> createState() => _PrintModePaneState();
}

class _PrintModePaneState extends State<PrintModePane> {
  bool _printBlocked = false;
  bool _opticalBlocked = false;
  String _status = '';

  Future<void> _setPrint(bool block) async {
    setState(() {
      _printBlocked = block;
      _status = block ? 'Đang gửi lệnh chặn in…' : 'Đang gửi lệnh mở in…';
    });
    await widget.agent.request(
      'tool_print_policy',
      selected: widget.studentIds,
      input: {'allow_printing': !block},
    );
    if (mounted) {
      setState(() => _status = block ? 'Đã chặn in (${widget.audience})' : 'Đã cho phép in (${widget.audience})');
    }
  }

  Future<void> _setOptical(bool block) async {
    setState(() {
      _opticalBlocked = block;
      _status = block ? 'Đang gửi lệnh chặn ổ CD/DVD…' : 'Đang gửi lệnh mở ổ CD/DVD…';
    });
    await widget.agent.request(
      'tool_optical_policy',
      selected: widget.studentIds,
      input: {'block_optical': block},
    );
    if (mounted) {
      setState(() => _status = block ? 'Đã chặn CD/DVD (${widget.audience})' : 'Đã mở CD/DVD (${widget.audience})');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Quản lý in ấn & Ổ đĩa quang — ${widget.audience}',
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
          const SizedBox(height: 12),
          Wrap(
            spacing: 10,
            runSpacing: 8,
            children: [
              FilledButton.icon(
                onPressed: widget.studentIds.isEmpty ? null : () => _setPrint(!_printBlocked),
                icon: Icon(_printBlocked ? Icons.print : Icons.print_disabled, size: 18),
                label: Text(_printBlocked ? 'Cho phép in lại' : 'Tạm dừng / Chặn in'),
              ),
              OutlinedButton.icon(
                onPressed: widget.studentIds.isEmpty ? null : () => _setOptical(!_opticalBlocked),
                icon: const Icon(Icons.album, size: 18),
                label: Text(_opticalBlocked ? 'Mở ổ CD/DVD' : 'Chặn ổ CD/DVD'),
              ),
            ],
          ),
          if (_status.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(_status, style: const TextStyle(color: Color(0xff1e3a5f))),
          ],
        ],
      ),
    );
  }
}

/// Live Audio control mode pane (M4), wired to `tool_audio_policy`.
class AudioModePane extends StatefulWidget {
  const AudioModePane({
    super.key,
    required this.agent,
    required this.studentIds,
    required this.audience,
  });

  final Agent agent;
  final List<String> studentIds;
  final String audience;

  @override
  State<AudioModePane> createState() => _AudioModePaneState();
}

class _AudioModePaneState extends State<AudioModePane> {
  var _state = const ClassroomAudioState();
  String _status = '';

  Future<void> _toggleMute() async {
    final next = !_state.classMuted;
    setState(() {
      _state = _state.copyWith(classMuted: next);
      _status = next ? 'Đang tắt tiếng máy học viên…' : 'Đang mở tiếng máy học viên…';
    });
    await widget.agent.request(
      'tool_audio_policy',
      selected: widget.studentIds,
      input: {'muted': next},
    );
    if (mounted) {
      setState(() => _status = next
          ? 'Đã gửi lệnh tắt tiếng loa (${widget.audience})'
          : 'Đã gửi lệnh mở tiếng loa (${widget.audience})');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Điều khiển âm thanh lớp học — ${widget.audience}',
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
          const SizedBox(height: 12),
          AudioControlBar(
            state: _state,
            selectedStudentId:
                widget.studentIds.length == 1 ? widget.studentIds.first : null,
            onToggleMute: _toggleMute,
            onToggleAnnounce: () => setState(() {
              _state = _state.copyWith(announcing: !_state.announcing);
              _status = _state.announcing
                  ? 'Đang bật chế độ thông báo (RTP audio port +10)'
                  : 'Đã tắt thông báo';
            }),
            onToggleShowAudio: () => setState(() {
              _state = _state.copyWith(showAudioEnabled: !_state.showAudioEnabled);
            }),
            onToggleListen: (id) => setState(() {
              _state = id == null
                  ? _state.copyWith(clearListening: true)
                  : _state.copyWith(listeningStudentId: id);
            }),
          ),
          if (_status.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(_status, style: const TextStyle(color: Color(0xff1e3a5f))),
          ],
        ],
      ),
    );
  }
}

/// Live Tech Console mode pane (M6): hardware inventory + multi-host command runner.
class TechConsoleModePane extends StatefulWidget {
  const TechConsoleModePane({
    super.key,
    required this.agent,
    required this.rows,
  });

  final Agent agent;
  final List<Map<String, dynamic>> rows;

  @override
  State<TechConsoleModePane> createState() => _TechConsoleModePaneState();
}

class _TechConsoleModePaneState extends State<TechConsoleModePane> {
  String _status = '';

  Future<void> _refreshInventory() async {
    final ids = widget.rows
        .where((r) => r['online'] == true)
        .map((r) => '${r['id']}')
        .toList();
    if (ids.isEmpty) return;
    await widget.agent.request('tool_tech_inventory', selected: ids, input: {});
    if (mounted) {
      setState(() => _status = 'Đã gửi yêu cầu kiểm kê phần cứng tới ${ids.length} máy online.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final machines = widget.rows
        .map((r) => TechMachineInventory(
              id: '${r['id'] ?? ''}',
              name: '${r['name'] ?? r['hostname'] ?? ''}',
              os: '${r['os'] ?? 'Windows'}',
              cpuCores: (r['cpu_cores'] as num?)?.toInt() ?? 4,
              ramMb: (r['ram_mb'] as num?)?.toInt() ?? 8192,
            ))
        .toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
          child: Row(
            children: [
              const Expanded(
                child: Text(
                  'Tech Console — Kiểm kê phần cứng & Chạy lệnh hàng loạt',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                ),
              ),
              OutlinedButton.icon(
                onPressed: _refreshInventory,
                icon: const Icon(Icons.refresh, size: 16),
                label: const Text('Quét kiểm kê'),
              ),
            ],
          ),
        ),
        if (_status.isNotEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
            child: Text(_status, style: const TextStyle(fontSize: 12, color: Color(0xff1e3a5f))),
          ),
        Expanded(
          child: TechConsoleView(
            machines: machines,
            onRunMultiCommand: (cmd, targets) async {
              await widget.agent.request(
                'tool_multi_cmd',
                selected: targets,
                input: {'command': cmd},
              );
              if (mounted) {
                setState(() => _status = 'Đã gửi lệnh "$cmd" tới ${targets.length} máy.');
              }
            },
          ),
        ),
      ],
    );
  }
}

/// Dialog wrapper for Room Management (200+ machines) accessible from Lớp học menu.
Future<void> showRoomManagementDialog(
  BuildContext context,
  List<Map<String, dynamic>> rows,
) {
  final machines = rows.map(ManagedMachine.fromMap).toList();
  return showDialog<void>(
    context: context,
    builder: (context) => Dialog(
      child: SizedBox(
        width: 820,
        height: 520,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 8, 4),
              child: Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Quản lý phòng máy (200+ máy)',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),
            Expanded(
              child: RoomManagementPage(
                machines: machines,
                onExportCsv: (csv) async {
                  final path =
                      '${Directory.systemTemp.path}${Platform.pathSeparator}classroom_rooms.csv';
                  await File(path).writeAsString(csv);
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('Đã xuất CSV: $path')),
                    );
                  }
                },
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
