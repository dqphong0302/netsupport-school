import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../agent.dart';
import '../app_dialog.dart';

Map _tools(Agent agent) => (agent.state['tools'] as Map?) ?? const {};

String _name(Agent agent, String id) {
  for (final s in agent.students) {
    if (s['id'] == id) return '${s['name']}';
  }
  return id;
}

String _clock(Object? ms) {
  if (ms is! num) return '';
  final t = DateTime.fromMillisecondsSinceEpoch(ms.toInt());
  String two(int n) => n.toString().padLeft(2, '0');
  return '${two(t.hour)}:${two(t.minute)}';
}

/// Open help requests ("raised hands"), newest first: id → {ms, text}.
List<(String, Map)> helpRequests(Agent agent) {
  final raw = _tools(agent)['help_requests'];
  if (raw is! Map) return const [];
  final list = [
    for (final e in raw.entries)
      if (e.value is Map) ('${e.key}', e.value as Map),
  ];
  list.sort(
    (a, b) => ((b.$2['ms'] as num?) ?? 0).compareTo((a.$2['ms'] as num?) ?? 0),
  );
  return list;
}

/// Name each Student entered for the register: id → name.
Map<String, String> registeredNames(Agent agent) {
  final raw = _tools(agent)['register'];
  if (raw is! Map) return const {};
  return {
    for (final e in raw.entries)
      if (e.value is Map && '${(e.value as Map)['name'] ?? ''}'.isNotEmpty)
        '${e.key}': '${(e.value as Map)['name']}',
  };
}

/// Students running a build that supports chat, register and help.
bool supportsNotes(Agent agent, String id) {
  final caps = _tools(agent)['capabilities'];
  return caps is Map && caps[id] is Map && (caps[id] as Map)['notes'] == 1;
}

/// v11 Help Requests [M172].
Future<void> showHelpRequests(
  BuildContext context,
  Agent agent, {
  required void Function(Map<String, dynamic> row) onView,
}) => showDialog<void>(
  context: context,
  builder: (context) => ListenableBuilder(
    listenable: agent,
    builder: (context, _) {
      final requests = helpRequests(agent);
      return AppDialog(
        icon: Icons.support_outlined,
        title: 'Yêu cầu trợ giúp',
        subtitle: requests.isEmpty
            ? 'Học viên chọn "Request help…" ở biểu tượng Classroom trên khay hệ thống.'
            : '${requests.length} học viên đang giơ tay',
        width: 560,
        height: 380,
        scrollable: false,
        actions: [
          AppDialog.cancel(context, label: 'Đóng'),
          AppDialog.primary(
            label: 'Xoá tất cả',
            icon: Icons.done_all,
            onPressed: requests.isEmpty
                ? null
                : () => agent.request('tool_help_clear'),
          ),
        ],
        child: requests.isEmpty
            ? const Center(child: Text('Chưa có yêu cầu nào'))
            : ListView.separated(
                itemCount: requests.length,
                separatorBuilder: (_, _) => const Divider(height: 1),
                itemBuilder: (context, i) {
                  final (id, request) = requests[i];
                  final text = '${request['text'] ?? ''}';
                  final row = agent.students
                      .where((s) => s['id'] == id)
                      .firstOrNull;
                  return ListTile(
                    key: ValueKey('help-$id'),
                    dense: true,
                    leading: const Icon(Icons.pan_tool_alt_outlined),
                    title: Text(
                      '${_name(agent, id)} · ${_clock(request['ms'])}',
                    ),
                    subtitle: text.isEmpty ? null : Text(text),
                    trailing: Wrap(
                      spacing: 4,
                      children: [
                        TextButton(
                          onPressed: row == null || row['online'] != true
                              ? null
                              : () => onView(row),
                          child: const Text('Xem máy'),
                        ),
                        TextButton(
                          onPressed: () =>
                              agent.request('tool_help_clear', selected: [id]),
                          child: const Text('Đã xử lý'),
                        ),
                      ],
                    ),
                  );
                },
              ),
      );
    },
  ),
);

/// v11 Chat [M165]: one conversation for the session; the Teacher writes to
/// the chosen Students, any Student may write back or start a message.
Future<void> showChat(
  BuildContext context,
  Agent agent, {
  required List<String> Function() recipients,
  required String audience,
}) => showDialog<void>(
  context: context,
  builder: (context) =>
      ChatPanel(agent: agent, recipients: recipients, audience: audience),
);

class ChatPanel extends StatefulWidget {
  const ChatPanel({
    super.key,
    required this.agent,
    required this.recipients,
    required this.audience,
  });

  final Agent agent;
  final List<String> Function() recipients;
  final String audience;

  @override
  State<ChatPanel> createState() => _ChatPanelState();
}

class _ChatPanelState extends State<ChatPanel> {
  final controller = TextEditingController();
  final scroll = ScrollController();
  String? error;
  bool sending = false;

  @override
  void dispose() {
    controller.dispose();
    scroll.dispose();
    super.dispose();
  }

  Future<void> send() async {
    final text = controller.text.trim();
    if (text.isEmpty) return;
    final agent = widget.agent;
    final ids = [
      for (final id in widget.recipients())
        if (supportsNotes(agent, id)) id,
    ];
    if (ids.isEmpty) {
      setState(
        () => error = 'Không có máy nào nhận được chat (cần bản Student mới).',
      );
      return;
    }
    setState(() {
      sending = true;
      error = null;
    });
    final result = await agent.request(
      'tool_chat',
      selected: ids,
      input: {'text': text},
    );
    if (!mounted) return;
    setState(() {
      sending = false;
      if (result['ok'] == true) {
        controller.clear();
      } else {
        error = agent.error ?? Agent.failure(result);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final agent = widget.agent;
    return ListenableBuilder(
      listenable: agent,
      builder: (context, _) {
        final raw = _tools(agent)['chat'];
        final lines = raw is List ? raw.whereType<Map>().toList() : const [];
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (scroll.hasClients) {
            scroll.jumpTo(scroll.position.maxScrollExtent);
          }
        });
        return AppDialog(
          icon: Icons.forum_outlined,
          title: 'Chat',
          subtitle: 'Gửi tới: ${widget.audience}',
          width: 620,
          height: 440,
          scrollable: false,
          footerLeading: error == null
              ? null
              : Text(error!, style: const TextStyle(color: Color(0xffb83b40))),
          actions: [AppDialog.cancel(context, label: 'Đóng')],
          child: Column(
            children: [
              Expanded(
                child: lines.isEmpty
                    ? const Center(child: Text('Chưa có tin nhắn'))
                    : ListView.builder(
                        controller: scroll,
                        itemCount: lines.length,
                        itemBuilder: (context, i) => _line(lines[i]),
                      ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      key: const ValueKey('chat-input'),
                      controller: controller,
                      maxLength: 2000,
                      decoration: const InputDecoration(
                        hintText: 'Nhập tin nhắn rồi nhấn Enter',
                        counterText: '',
                      ),
                      onSubmitted: (_) => send(),
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton.icon(
                    key: const ValueKey('chat-send'),
                    onPressed: sending ? null : send,
                    icon: const Icon(Icons.send, size: 16),
                    label: const Text('Gửi'),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _line(Map line) {
    final fromTeacher = line['from'] == 'teacher';
    final who = fromTeacher
        ? 'Giảng viên → ${(line['to'] as List? ?? const []).length} máy'
        : _name(widget.agent, '${line['student']}');
    return Align(
      alignment: fromTeacher ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 3),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        constraints: const BoxConstraints(maxWidth: 420),
        decoration: BoxDecoration(
          color: fromTeacher
              ? const Color(0xffdcebfa)
              : const Color(0xfff1f3f6),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '$who · ${_clock(line['ms'])}',
              style: const TextStyle(fontSize: 11, color: AppDialog.muted),
            ),
            Text('${line['text']}'),
          ],
        ),
      ),
    );
  }
}

/// v11 Student Register [M50]: asks the Students for their name.
Future<void> takeRegister(
  BuildContext context,
  Agent agent,
  List<String> ids,
) async {
  final capable = [
    for (final id in ids)
      if (supportsNotes(agent, id)) id,
  ];
  final messenger = ScaffoldMessenger.maybeOf(context);
  if (capable.isEmpty) {
    messenger?.showSnackBar(
      const SnackBar(
        content: Text(
          'Không có máy nào hỗ trợ điểm danh (cần bản Student mới)',
        ),
      ),
    );
    return;
  }
  final result = await agent.request(
    'tool_register',
    selected: capable,
    input: {'text': 'Nhập họ tên và mã số sinh viên của bạn.'},
  );
  messenger?.showSnackBar(
    SnackBar(
      content: Text(
        result['ok'] == true
            ? 'Đã gửi yêu cầu điểm danh tới ${capable.length} máy'
                  '${capable.length < ids.length ? ' (${ids.length - capable.length} máy bản cũ bỏ qua)' : ''}'
            : agent.error ?? Agent.failure(result),
      ),
    ),
  );
}

/// The register as CSV: computer, IP, name entered, time.
String registerCsv(Agent agent) {
  final raw = _tools(agent)['register'];
  final entries = raw is Map ? raw : const {};
  String cell(Object? v) => '"${'${v ?? ''}'.replaceAll('"', '""')}"';
  final out = StringBuffer('Máy,IP,Họ tên,Giờ\n');
  for (final s in agent.students) {
    final e = entries[s['id']];
    out.writeln(
      [
        cell(s['name']),
        cell(s['ip']),
        cell(e is Map ? e['name'] : ''),
        cell(e is Map ? _clock(e['ms']) : ''),
      ].join(','),
    );
  }
  return out.toString();
}

Future<void> showRegister(BuildContext context, Agent agent) =>
    showDialog<void>(
      context: context,
      builder: (context) => ListenableBuilder(
        listenable: agent,
        builder: (context, _) {
          final names = registeredNames(agent);
          final raw = _tools(agent)['register'];
          return AppDialog(
            icon: Icons.how_to_reg_outlined,
            title: 'Danh sách điểm danh',
            subtitle:
                '${names.length}/${agent.students.length} máy đã nhập tên',
            width: 620,
            height: 420,
            scrollable: false,
            actions: [
              AppDialog.cancel(context, label: 'Đóng'),
              AppDialog.primary(
                label: 'Sao chép CSV',
                icon: Icons.copy,
                onPressed: () =>
                    Clipboard.setData(ClipboardData(text: registerCsv(agent))),
              ),
            ],
            child: ListView(
              children: [
                for (final s in agent.students)
                  ListTile(
                    dense: true,
                    title: Text(names['${s['id']}'] ?? '—'),
                    subtitle: Text('${s['name']} · ${s['ip']}'),
                    trailing: Text(
                      raw is Map && raw[s['id']] is Map
                          ? _clock((raw[s['id']] as Map)['ms'])
                          : '',
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
