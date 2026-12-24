import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';

/// Machine record shown in the Room Management inventory table (supports 200+ PCs).
class ManagedMachine {
  const ManagedMachine({
    required this.id,
    required this.name,
    required this.ip,
    this.mac = '',
    this.os = '',
    this.version = '',
    this.room = '',
    this.online = false,
    this.lastOnline = '',
    this.error = '',
  });

  final String id;
  final String name;
  final String ip;
  final String mac;
  final String os;
  final String version;
  final String room;
  final bool online;
  final String lastOnline;
  final String error;

  factory ManagedMachine.fromMap(Map<String, dynamic> m) => ManagedMachine(
    id: '${m['id'] ?? ''}',
    name: '${m['name'] ?? m['hostname'] ?? ''}',
    ip: '${m['ip'] ?? ''}',
    mac: '${m['mac'] ?? ''}',
    os: '${m['os'] ?? ''}',
    version: '${m['version'] ?? m['build_version'] ?? ''}',
    room: '${m['room'] ?? ''}',
    online: m['online'] == true,
    lastOnline: '${m['last_online'] ?? ''}',
    error: '${m['error'] ?? ''}',
  );

  Map<String, dynamic> toMap() => {
    'id': id,
    'name': name,
    'ip': ip,
    'mac': mac,
    'os': os,
    'version': version,
    'room': room,
    'online': online,
    'last_online': lastOnline,
    'error': error,
  };
}

/// Export machines to RFC-4180 CSV for IT administration.
String exportMachinesCsv(List<ManagedMachine> machines) {
  String esc(String v) =>
      (v.contains(',') || v.contains('"') || v.contains('\n'))
          ? '"${v.replaceAll('"', '""')}"'
          : v;
  final buf = StringBuffer('id,name,ip,mac,os,version,room,online,last_online,error\n');
  for (final m in machines) {
    buf.writeln([
      m.id, m.name, m.ip, m.mac, m.os, m.version, m.room,
      m.online ? '1' : '0', m.lastOnline, m.error,
    ].map(esc).join(','));
  }
  return buf.toString();
}

/// Import machines from CSV exported by [exportMachinesCsv].
List<ManagedMachine> importMachinesCsv(String csv) {
  final lines = const LineSplitter()
      .convert(csv)
      .where((l) => l.trim().isNotEmpty)
      .toList();
  if (lines.length <= 1) return const [];
  final out = <ManagedMachine>[];
  for (final line in lines.skip(1)) {
    final cols = _parseCsvRow(line);
    if (cols.length < 3) continue;
    String at(int i) => i < cols.length ? cols[i].trim() : '';
    out.add(ManagedMachine(
      id: at(0),
      name: at(1),
      ip: at(2),
      mac: at(3),
      os: at(4),
      version: at(5),
      room: at(6),
      online: at(7) == '1' || at(7).toLowerCase() == 'true',
      lastOnline: at(8),
      error: at(9),
    ));
  }
  return out;
}

List<String> _parseCsvRow(String line) {
  final out = <String>[];
  final cur = StringBuffer();
  var inQuotes = false;
  for (var i = 0; i < line.length; i++) {
    final ch = line[i];
    if (inQuotes) {
      if (ch == '"' && i + 1 < line.length && line[i + 1] == '"') {
        cur.write('"');
        i++;
      } else if (ch == '"') {
        inQuotes = false;
      } else {
        cur.write(ch);
      }
    } else if (ch == '"') {
      inQuotes = true;
    } else if (ch == ',') {
      out.add(cur.toString());
      cur.clear();
    } else {
      cur.write(ch);
    }
  }
  out.add(cur.toString());
  return out;
}

/// Salted SHA-256 hash for settings-password protection.
String hashSettingsPassword(String password, {String salt = 'classroom-v1'}) =>
    sha256.convert(utf8.encode('$salt:$password')).toString();

bool verifySettingsPassword(String password, String expectedHash,
        {String salt = 'classroom-v1'}) =>
    expectedHash.isEmpty || hashSettingsPassword(password, salt: salt) == expectedHash;

/// Virtualized Room Management page for 200+ machines with search & filter.
class RoomManagementPage extends StatefulWidget {
  const RoomManagementPage({
    super.key,
    required this.machines,
    this.latestVersion = '',
    this.onExportCsv,
  });

  final List<ManagedMachine> machines;
  final String latestVersion;
  final ValueChanged<String>? onExportCsv;

  @override
  State<RoomManagementPage> createState() => _RoomManagementPageState();
}

class _RoomManagementPageState extends State<RoomManagementPage> {
  String _query = '';
  String _filter = 'all'; // all | online | offline | outdated | error

  List<ManagedMachine> get _filtered {
    final q = _query.trim().toLowerCase();
    return widget.machines.where((m) {
      if (_filter == 'online' && !m.online) return false;
      if (_filter == 'offline' && m.online) return false;
      if (_filter == 'error' && m.error.isEmpty) return false;
      if (_filter == 'outdated' &&
          (widget.latestVersion.isEmpty || m.version == widget.latestVersion)) {
        return false;
      }
      if (q.isEmpty) return true;
      return m.name.toLowerCase().contains(q) ||
          m.ip.toLowerCase().contains(q) ||
          m.mac.toLowerCase().contains(q) ||
          m.room.toLowerCase().contains(q);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final rows = _filtered;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(8),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  decoration: const InputDecoration(
                    hintText: 'Tìm theo tên, IP, MAC, phòng...',
                    isDense: true,
                    prefixIcon: Icon(Icons.search, size: 16),
                    border: OutlineInputBorder(),
                  ),
                  onChanged: (v) => setState(() => _query = v),
                ),
              ),
              const SizedBox(width: 8),
              DropdownButton<String>(
                value: _filter,
                items: const [
                  DropdownMenuItem(value: 'all', child: Text('Tất cả')),
                  DropdownMenuItem(value: 'online', child: Text('Trực tuyến')),
                  DropdownMenuItem(value: 'offline', child: Text('Ngoại tuyến')),
                  DropdownMenuItem(value: 'outdated', child: Text('Cần cập nhật')),
                  DropdownMenuItem(value: 'error', child: Text('Có lỗi')),
                ],
                onChanged: (v) => setState(() => _filter = v ?? 'all'),
              ),
              const SizedBox(width: 8),
              OutlinedButton.icon(
                onPressed: () => widget.onExportCsv?.call(exportMachinesCsv(rows)),
                icon: const Icon(Icons.download, size: 16),
                label: Text('Xuất CSV (${rows.length})'),
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView.builder(
            itemCount: rows.length,
            itemExtent: 30,
            itemBuilder: (_, i) {
              final m = rows[i];
              return Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: Row(
                  children: [
                    Icon(
                      Icons.circle,
                      size: 8,
                      color: m.online ? Colors.green : Colors.grey,
                    ),
                    const SizedBox(width: 6),
                    Expanded(flex: 2, child: Text(m.name, overflow: TextOverflow.ellipsis)),
                    Expanded(flex: 2, child: Text(m.ip, overflow: TextOverflow.ellipsis)),
                    Expanded(flex: 2, child: Text(m.version, overflow: TextOverflow.ellipsis)),
                    Expanded(flex: 2, child: Text(m.os, overflow: TextOverflow.ellipsis)),
                    Expanded(flex: 2, child: Text(m.room, overflow: TextOverflow.ellipsis)),
                    Expanded(
                      flex: 2,
                      child: Text(
                        m.error.isEmpty ? 'OK' : m.error,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: m.error.isEmpty ? Colors.green.shade700 : Colors.red.shade700,
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}
