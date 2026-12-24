import 'dart:io';
import 'package:flutter/material.dart';

import '../agent.dart';
import 'assessment.dart';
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

/// Live Survey mode pane (M5), pushes `tool_survey` and renders live tally.
class SurveyModePane extends StatefulWidget {
  const SurveyModePane({
    super.key,
    required this.agent,
    required this.studentIds,
    required this.audience,
  });

  final Agent agent;
  final List<String> studentIds;
  final String audience;

  @override
  State<SurveyModePane> createState() => _SurveyModePaneState();
}

class _SurveyModePaneState extends State<SurveyModePane> {
  final _question = TextEditingController(text: 'Các em đã nắm rõ bài học hôm nay chưa?');
  final _options = TextEditingController(text: 'Đã hiểu rõ | Cần giảng lại | Chưa hiểu');
  final Map<String, int> _counts = {};
  String _status = '';

  @override
  void dispose() {
    _question.dispose();
    _options.dispose();
    super.dispose();
  }

  Future<void> _sendSurvey() async {
    final q = _question.text.trim();
    final opts = _options.text
        .split('|')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();
    if (q.isEmpty || opts.isEmpty) return;
    setState(() {
      _counts
        ..clear()
        ..addEntries(opts.map((o) => MapEntry(o, 0)));
      _status = 'Đang gửi khảo sát tới ${widget.audience}…';
    });
    await widget.agent.request(
      'tool_survey',
      selected: widget.studentIds,
      input: {'question': q, 'options': opts, 'text': '$q\n(${opts.join(' / ')})'},
    );
    if (mounted) {
      setState(() => _status = 'Đã gửi khảo sát tới ${widget.studentIds.length} máy.');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Khảo sát nhanh — ${widget.audience}',
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
          const SizedBox(height: 10),
          TextField(
            controller: _question,
            decoration: const InputDecoration(
              labelText: 'Câu hỏi khảo sát',
              border: OutlineInputBorder(),
              isDense: true,
            ),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _options,
            decoration: const InputDecoration(
              labelText: 'Các lựa chọn (ngăn cách bằng dấu |)',
              border: OutlineInputBorder(),
              isDense: true,
            ),
          ),
          const SizedBox(height: 10),
          FilledButton.icon(
            onPressed: widget.studentIds.isEmpty ? null : _sendSurvey,
            icon: const Icon(Icons.send, size: 16),
            label: const Text('Gửi khảo sát tới lớp'),
          ),
          if (_status.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(_status, style: const TextStyle(fontSize: 12)),
          ],
          if (_counts.isNotEmpty) ...[
            const SizedBox(height: 16),
            SurveyResultsView(question: _question.text.trim(), counts: _counts),
          ],
        ],
      ),
    );
  }
}

/// Live Q&A, Exam push, and Student Journal PDF export pane (M5).
class QaExamModePane extends StatefulWidget {
  const QaExamModePane({
    super.key,
    required this.agent,
    required this.studentIds,
    required this.audience,
  });

  final Agent agent;
  final List<String> studentIds;
  final String audience;

  @override
  State<QaExamModePane> createState() => _QaExamModePaneState();
}

class _QaExamModePaneState extends State<QaExamModePane> {
  final _title = TextEditingController(text: 'Kiểm tra 15 phút');
  final _prompt = TextEditingController(text: '1. Giao thức truyền tải nào không kết nối (TCP/UDP)?');
  String _status = '';

  @override
  void dispose() {
    _title.dispose();
    _prompt.dispose();
    super.dispose();
  }

  Future<void> _pushExam() async {
    await widget.agent.request(
      'tool_exam',
      selected: widget.studentIds,
      input: {'title': _title.text.trim(), 'text': '${_title.text.trim()}\n${_prompt.text.trim()}'},
    );
    if (mounted) {
      setState(() => _status = 'Đã phát đề "${_title.text.trim()}" tới ${widget.studentIds.length} máy.');
    }
  }

  Future<void> _exportJournalPdf() async {
    final pdf = generateStudentJournalPdf(
      studentName: widget.audience,
      lessonTitle: _title.text.trim(),
      lines: [_prompt.text.trim(), 'Generated by Classroom Teacher Console'],
    );
    final dir = Directory.systemTemp;
    final path = '${dir.path}${Platform.pathSeparator}classroom_journal_${DateTime.now().millisecondsSinceEpoch}.pdf';
    await File(path).writeAsBytes(pdf);
    if (mounted) {
      setState(() => _status = 'Đã xuất Nhật ký học viên PDF: $path');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Hỏi đáp, Kiểm tra & Nhật ký học viên — ${widget.audience}',
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
          const SizedBox(height: 10),
          TextField(
            controller: _title,
            decoration: const InputDecoration(
              labelText: 'Tên bài kiểm tra / câu hỏi',
              border: OutlineInputBorder(),
              isDense: true,
            ),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _prompt,
            maxLines: 3,
            decoration: const InputDecoration(
              labelText: 'Nội dung câu hỏi / đề thi',
              border: OutlineInputBorder(),
              isDense: true,
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 10,
            children: [
              FilledButton.icon(
                onPressed: widget.studentIds.isEmpty ? null : _pushExam,
                icon: const Icon(Icons.assignment_turned_in, size: 16),
                label: const Text('Phát câu hỏi / đề thi'),
              ),
              OutlinedButton.icon(
                onPressed: _exportJournalPdf,
                icon: const Icon(Icons.picture_as_pdf, size: 16),
                label: const Text('Xuất Nhật ký học viên (PDF)'),
              ),
            ],
          ),
          if (_status.isNotEmpty) ...[
            const SizedBox(height: 10),
            SelectableText(_status, style: const TextStyle(fontSize: 12)),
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
