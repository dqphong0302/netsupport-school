import 'package:flutter/material.dart';

/// Student groups (v11 Group bar). Members are Student IDs, which survive IP
/// changes; groups are kept in the Teacher preferences under `groups`.
class StudentGroup {
  const StudentGroup(this.id, this.name, this.members);

  final String id;
  final String name;
  final Set<String> members;

  StudentGroup copyWith({String? name, Set<String>? members}) =>
      StudentGroup(id, name ?? this.name, members ?? this.members);

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'members': members.toList()..sort(),
  };

  static StudentGroup? fromJson(Object? value) {
    if (value is! Map) return null;
    final id = value['id'];
    final name = value['name'];
    final members = value['members'];
    if (id is! String || name is! String || members is! List) return null;
    return StudentGroup(id, name, {for (final m in members) '$m'});
  }
}

List<StudentGroup> groupsFromPreferences(Object? value) => [
  if (value is List)
    for (final g in value) ?StudentGroup.fromJson(g),
];

List<Map<String, dynamic>> groupsToPreferences(List<StudentGroup> groups) => [
  for (final g in groups) g.toJson(),
];

/// A new group id that is not used yet.
String newGroupId(List<StudentGroup> groups) {
  var n = groups.length + 1;
  while (groups.any((g) => g.id == 'g$n')) {
    n++;
  }
  return 'g$n';
}

/// Asks for a group name; null when cancelled or left empty.
Future<String?> askGroupName(
  BuildContext context,
  String title, [
  String initial = '',
]) async {
  final name = await showDialog<String>(
    context: context,
    builder: (context) => _GroupNameDialog(title: title, initial: initial),
  );
  final trimmed = name?.trim() ?? '';
  return trimmed.isEmpty ? null : trimmed;
}

/// Owns its text controller so it is disposed only after the dialog closes.
class _GroupNameDialog extends StatefulWidget {
  const _GroupNameDialog({required this.title, required this.initial});

  final String title;
  final String initial;

  @override
  State<_GroupNameDialog> createState() => _GroupNameDialogState();
}

class _GroupNameDialogState extends State<_GroupNameDialog> {
  late final controller = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.title),
    content: TextField(
      key: const ValueKey('group-name'),
      controller: controller,
      autofocus: true,
      maxLength: 40,
      decoration: const InputDecoration(labelText: 'Tên nhóm'),
      onSubmitted: (v) => Navigator.pop(context, v),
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
