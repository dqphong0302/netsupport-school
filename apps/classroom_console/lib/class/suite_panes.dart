import 'dart:io';
import 'package:flutter/material.dart';

import 'room_management.dart';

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
