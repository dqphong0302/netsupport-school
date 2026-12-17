import 'package:flutter/material.dart';

/// A known Student computer (tracked by instance ID and/or MAC address) with an
/// optional room assignment for Room mode (docs/42 P1.4).
class KnownMachine {
  const KnownMachine({
    required this.id,
    required this.name,
    this.mac = '',
    this.room = '',
  });

  final String id;
  final String name;
  final String mac;
  final String room;

  KnownMachine copyWith({String? name, String? mac, String? room}) =>
      KnownMachine(
        id: id,
        name: name ?? this.name,
        mac: mac ?? this.mac,
        room: room ?? this.room,
      );

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    if (mac.isNotEmpty) 'mac': mac,
    if (room.isNotEmpty) 'room': room,
  };

  static KnownMachine? fromJson(Object? value) {
    if (value is! Map) return null;
    final id = '${value['id'] ?? ''}'.trim();
    final mac = normalizeMac('${value['mac'] ?? ''}');
    if (id.isEmpty && mac.isEmpty) return null;
    return KnownMachine(
      id: id,
      name: '${value['name'] ?? (id.isNotEmpty ? id : mac)}'.trim(),
      mac: mac,
      room: '${value['room'] ?? ''}'.trim(),
    );
  }
}

String normalizeMac(String value) =>
    value.trim().toUpperCase().replaceAll('-', ':');

List<KnownMachine> knownMachinesFromPreferences(Object? value) => [
  if (value is List)
    for (final entry in value) ?KnownMachine.fromJson(entry),
];

List<Map<String, dynamic>> knownMachinesToPreferences(
  List<KnownMachine> machines,
) => [for (final m in machines) m.toJson()];

List<String> roomNamesOf(List<KnownMachine> machines) {
  final rooms = {
    for (final m in machines)
      if (m.room.trim().isNotEmpty) m.room.trim(),
  }.toList()..sort();
  return rooms;
}

/// Checks whether a roster row belongs to [activeRoom] (matching by ID or MAC).
bool studentInRoom(
  Map<String, dynamic> row, {
  required String activeRoom,
  required List<KnownMachine> machines,
  required Map<String, String> macs,
}) {
  final room = activeRoom.trim();
  if (room.isEmpty) return true;
  final id = '${row['id'] ?? ''}';
  final mac = normalizeMac(macs[id] ?? '${row['mac'] ?? ''}');
  for (final m in machines) {
    if (m.room.trim() != room) continue;
    if (m.id.isNotEmpty && m.id == id) return true;
    if (m.mac.isNotEmpty && mac.isNotEmpty && m.mac == mac) return true;
  }
  return false;
}

/// Dialog to manage known machines (by ID/MAC), assign rooms, and select the
/// active Room mode filter.
Future<({List<KnownMachine> machines, String activeRoom})?>
showKnownMachinesDialog(
  BuildContext context, {
  required List<KnownMachine> initialMachines,
  required String initialActiveRoom,
  required List<Map<String, dynamic>> liveStudents,
  required Map<String, String> knownMacs,
}) => showDialog<({List<KnownMachine> machines, String activeRoom})>(
  context: context,
  builder: (context) => _KnownMachinesDialog(
    initialMachines: initialMachines,
    initialActiveRoom: initialActiveRoom,
    liveStudents: liveStudents,
    knownMacs: knownMacs,
  ),
);

class _KnownMachinesDialog extends StatefulWidget {
  const _KnownMachinesDialog({
    required this.initialMachines,
    required this.initialActiveRoom,
    required this.liveStudents,
    required this.knownMacs,
  });

  final List<KnownMachine> initialMachines;
  final String initialActiveRoom;
  final List<Map<String, dynamic>> liveStudents;
  final Map<String, String> knownMacs;

  @override
  State<_KnownMachinesDialog> createState() => _KnownMachinesDialogState();
}

class _KnownMachinesDialogState extends State<_KnownMachinesDialog> {
  late List<KnownMachine> machines = _seedMachines();
  late String activeRoom = widget.initialActiveRoom;
  final idCtrl = TextEditingController();
  final nameCtrl = TextEditingController();
  final macCtrl = TextEditingController();
  final roomCtrl = TextEditingController();

  List<KnownMachine> _seedMachines() {
    final result = List<KnownMachine>.from(widget.initialMachines);
    for (final row in widget.liveStudents) {
      final id = '${row['id'] ?? ''}';
      if (id.isEmpty) continue;
      final name = '${row['name'] ?? id}';
      final mac = normalizeMac(widget.knownMacs[id] ?? '${row['mac'] ?? ''}');
      final idx = result.indexWhere(
        (m) => m.id == id || (mac.isNotEmpty && m.mac == mac),
      );
      if (idx < 0) {
        result.add(KnownMachine(id: id, name: name, mac: mac));
      } else {
        result[idx] = result[idx].copyWith(
          name: name,
          mac: mac.isNotEmpty ? mac : result[idx].mac,
        );
      }
    }
    return result;
  }

  @override
  void dispose() {
    idCtrl.dispose();
    nameCtrl.dispose();
    macCtrl.dispose();
    roomCtrl.dispose();
    super.dispose();
  }

  void addMachine() {
    final id = idCtrl.text.trim();
    final mac = normalizeMac(macCtrl.text);
    if (id.isEmpty && mac.isEmpty) return;
    final name = nameCtrl.text.trim().isEmpty
        ? (id.isNotEmpty ? id : mac)
        : nameCtrl.text.trim();
    final room = roomCtrl.text.trim();
    setState(() {
      final idx = machines.indexWhere(
        (m) =>
            (id.isNotEmpty && m.id == id) || (mac.isNotEmpty && m.mac == mac),
      );
      final entry = KnownMachine(id: id, name: name, mac: mac, room: room);
      if (idx >= 0) {
        machines[idx] = entry;
      } else {
        machines.add(entry);
      }
      idCtrl.clear();
      nameCtrl.clear();
      macCtrl.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    final rooms = roomNamesOf(machines);
    if (activeRoom.isNotEmpty && !rooms.contains(activeRoom)) {
      activeRoom = '';
    }
    return AlertDialog(
      title: const Text('Danh sách máy đã biết & Chế độ phòng'),
      content: SizedBox(
        width: 640,
        height: 460,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Text('Lọc theo phòng: '),
                const SizedBox(width: 8),
                DropdownButton<String>(
                  key: const ValueKey('room-mode-dropdown'),
                  value: activeRoom,
                  items: [
                    const DropdownMenuItem(
                      value: '',
                      child: Text('Tất cả phòng (tắt lọc)'),
                    ),
                    for (final r in rooms)
                      DropdownMenuItem(value: r, child: Text('Phòng $r')),
                  ],
                  onChanged: (v) => setState(() => activeRoom = v ?? ''),
                ),
              ],
            ),
            const Divider(),
            Expanded(
              child: machines.isEmpty
                  ? const Center(child: Text('Chưa có máy nào được lưu.'))
                  : ListView.builder(
                      itemCount: machines.length,
                      itemBuilder: (context, i) {
                        final m = machines[i];
                        return ListTile(
                          key: ValueKey('known-machine-${m.id.isNotEmpty ? m.id : m.mac}'),
                          dense: true,
                          title: Text(m.name),
                          subtitle: Text(
                            [
                              if (m.id.isNotEmpty) 'ID: ${m.id}',
                              if (m.mac.isNotEmpty) 'MAC: ${m.mac}',
                            ].join(' · '),
                          ),
                          trailing: SizedBox(
                            width: 190,
                            child: Row(
                              children: [
                                Expanded(
                                  child: TextFormField(
                                    key: ValueKey(
                                      'known-room-${m.id.isNotEmpty ? m.id : m.mac}',
                                    ),
                                    initialValue: m.room,
                                    decoration: const InputDecoration(
                                      hintText: 'Tên phòng',
                                      isDense: true,
                                    ),
                                    onChanged: (v) => setState(() {
                                      machines[i] = m.copyWith(room: v.trim());
                                    }),
                                  ),
                                ),
                                IconButton(
                                  tooltip: 'Xóa khỏi danh sách đã biết',
                                  icon: const Icon(Icons.delete_outline, size: 18),
                                  onPressed: () =>
                                      setState(() => machines.removeAt(i)),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
            ),
            const Divider(),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    key: const ValueKey('known-add-id'),
                    controller: idCtrl,
                    decoration: const InputDecoration(
                      labelText: 'ID máy',
                      isDense: true,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: TextField(
                    key: const ValueKey('known-add-mac'),
                    controller: macCtrl,
                    decoration: const InputDecoration(
                      labelText: 'MAC',
                      isDense: true,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: TextField(
                    key: const ValueKey('known-add-name'),
                    controller: nameCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Tên máy',
                      isDense: true,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                SizedBox(
                  width: 96,
                  child: TextField(
                    key: const ValueKey('known-add-room'),
                    controller: roomCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Phòng',
                      isDense: true,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                FilledButton.tonal(
                  key: const ValueKey('known-add-btn'),
                  onPressed: addMachine,
                  child: const Text('Thêm'),
                ),
              ],
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Hủy'),
        ),
        FilledButton(
          key: const ValueKey('known-save-btn'),
          onPressed: () => Navigator.pop(
            context,
            (machines: machines, activeRoom: activeRoom),
          ),
          child: const Text('Lưu'),
        ),
      ],
    );
  }
}
