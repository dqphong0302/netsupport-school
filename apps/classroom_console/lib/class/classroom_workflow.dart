import 'package:flutter/material.dart';

/// Expiration presets for Internet / Application / VS Code block rules.
enum RuleDuration {
  untilRemoved('Đến khi gỡ'),
  endOfDay('Đến hết ngày'),
  minutes30('30 phút'),
  minutes60('60 phút'),
  minutes90('90 phút'),
  minutes120('2 giờ');

  const RuleDuration(this.label);
  final String label;

  DateTime? expiresAt(DateTime now) => switch (this) {
    RuleDuration.untilRemoved => null,
    RuleDuration.endOfDay => DateTime(now.year, now.month, now.day, 23, 59, 59),
    RuleDuration.minutes30 => now.add(const Duration(minutes: 30)),
    RuleDuration.minutes60 => now.add(const Duration(minutes: 60)),
    RuleDuration.minutes90 => now.add(const Duration(minutes: 90)),
    RuleDuration.minutes120 => now.add(const Duration(minutes: 120)),
  };

  static bool isExpired(DateTime? expiresAt, DateTime now) =>
      expiresAt != null && !now.isBefore(expiresAt);
}

enum EndOfLessonAction {
  none('Không làm gì'),
  notify('Thông báo hết giờ'),
  unlockAll('Mở khoá cả lớp'),
  collectWork('Thu bài học viên'),
  shutdown('Tắt máy học viên');

  const EndOfLessonAction(this.label);
  final String label;
}

class LessonStep {
  const LessonStep({
    required this.title,
    this.minutes = 15,
    this.completed = false,
  });

  final String title;
  final int minutes;
  final bool completed;

  LessonStep copyWith({String? title, int? minutes, bool? completed}) =>
      LessonStep(
        title: title ?? this.title,
        minutes: minutes ?? this.minutes,
        completed: completed ?? this.completed,
      );

  Map<String, dynamic> toJson() => {
    'title': title,
    'minutes': minutes,
    'completed': completed,
  };

  factory LessonStep.fromJson(Map<String, dynamic> j) => LessonStep(
    title: '${j['title'] ?? ''}',
    minutes: (j['minutes'] as num?)?.toInt() ?? 15,
    completed: j['completed'] == true,
  );
}

class StudentResource {
  const StudentResource({
    required this.title,
    required this.target,
    this.isUrl = true,
  });

  final String title;
  final String target;
  final bool isUrl;

  Map<String, dynamic> toJson() => {
    'title': title,
    'target': target,
    'is_url': isUrl,
  };

  factory StudentResource.fromJson(Map<String, dynamic> j) => StudentResource(
    title: '${j['title'] ?? ''}',
    target: '${j['target'] ?? ''}',
    isUrl: j['is_url'] != false,
  );
}

class CustomUserTool {
  const CustomUserTool({
    required this.label,
    required this.command,
    this.args = const [],
  });

  final String label;
  final String command;
  final List<String> args;

  Map<String, dynamic> toJson() => {
    'label': label,
    'command': command,
    'args': args,
  };

  factory CustomUserTool.fromJson(Map<String, dynamic> j) => CustomUserTool(
    label: '${j['label'] ?? ''}',
    command: '${j['command'] ?? ''}',
    args: (j['args'] as List?)?.map((e) => '$e').toList() ?? const [],
  );
}

class TeacherProfile {
  const TeacherProfile({
    this.name = '',
    this.department = '',
    this.locale = 'vi',
    this.confirmDangerousActions = true,
    this.safeSearchEnabled = false,
    this.groupLeaders = const {},
    this.customTools = const [],
    this.favoriteFolders = const [],
    this.recentFiles = const [],
  });

  final String name;
  final String department;
  final String locale; // 'vi' | 'en'
  final bool confirmDangerousActions;
  final bool safeSearchEnabled;
  /// groupName -> studentId of group leader
  final Map<String, String> groupLeaders;
  final List<CustomUserTool> customTools;
  final List<String> favoriteFolders;
  final List<String> recentFiles;

  Map<String, dynamic> toJson() => {
    'name': name,
    'department': department,
    'locale': locale,
    'confirm_dangerous_actions': confirmDangerousActions,
    'safe_search_enabled': safeSearchEnabled,
    'group_leaders': groupLeaders,
    'custom_tools': customTools.map((t) => t.toJson()).toList(),
    'favorite_folders': favoriteFolders,
    'recent_files': recentFiles,
  };

  factory TeacherProfile.fromJson(Map<String, dynamic> j) => TeacherProfile(
    name: '${j['name'] ?? ''}',
    department: '${j['department'] ?? ''}',
    locale: '${j['locale'] ?? 'vi'}',
    confirmDangerousActions: j['confirm_dangerous_actions'] != false,
    safeSearchEnabled: j['safe_search_enabled'] == true,
    groupLeaders: Map<String, String>.from(j['group_leaders'] as Map? ?? const {}),
    customTools: (j['custom_tools'] as List? ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(CustomUserTool.fromJson)
        .toList(),
    favoriteFolders: (j['favorite_folders'] as List? ?? const []).map((e) => '$e').toList(),
    recentFiles: (j['recent_files'] as List? ?? const []).map((e) => '$e').toList(),
  );
}

class LessonPlan {
  const LessonPlan({
    required this.title,
    this.teacherName = '',
    this.steps = const [],
    this.resources = const [],
    this.endAction = EndOfLessonAction.notify,
  });

  final String title;
  final String teacherName;
  final List<LessonStep> steps;
  final List<StudentResource> resources;
  final EndOfLessonAction endAction;

  int get totalMinutes => steps.fold(0, (sum, s) => sum + s.minutes);
  int get completedSteps => steps.where((s) => s.completed).length;

  Map<String, dynamic> toJson() => {
    'title': title,
    'teacher_name': teacherName,
    'steps': steps.map((s) => s.toJson()).toList(),
    'resources': resources.map((r) => r.toJson()).toList(),
    'end_action': endAction.name,
  };
}

/// Export chat transcript as clean timestamped Markdown.
String exportChatHistoryMarkdown(List<Map<String, dynamic>> entries) {
  final buf = StringBuffer('# Lịch sử trò chuyện lớp học\n\n');
  for (final e in entries) {
    final ts = '${e['time'] ?? ''}';
    final from = '${e['from'] ?? 'Unknown'}';
    final text = '${e['text'] ?? ''}';
    buf.writeln('- **[$ts] $from**: $text');
  }
  return buf.toString();
}

/// SafeSearch CNAME / host enforcement pairs for Google, Bing, and YouTube.
const Map<String, String> safeSearchMappings = {
  'www.google.com': 'forcesafesearch.google.com',
  'www.bing.com': 'strict.bing.com',
  'www.youtube.com': 'restrict.youtube.com',
};

/// Minimal bilingual (`vi` / `en`) string lookup for M3 i18n.
class ClassroomStrings {
  const ClassroomStrings(this.locale);
  final String locale;

  static const _en = {
    'class_wizard': 'Class Wizard',
    'lesson_plan': 'Lesson Plan',
    'resources': 'Student Resources',
    'start_class': 'Start Class',
    'end_action': 'End-of-lesson action',
  };
  static const _vi = {
    'class_wizard': 'Trình hướng dẫn buổi học',
    'lesson_plan': 'Giáo án buổi học',
    'resources': 'Tài nguyên học viên',
    'start_class': 'Bắt đầu buổi học',
    'end_action': 'Hành động khi hết giờ',
  };

  String t(String key) =>
      (locale == 'en' ? _en[key] : _vi[key]) ?? _vi[key] ?? key;
}

/// Class Wizard dialog to configure Room, Lesson Plan, and Student Resources.
class ClassWizardDialog extends StatefulWidget {
  const ClassWizardDialog({
    super.key,
    this.initialLocale = 'vi',
    required this.onStart,
  });

  final String initialLocale;
  final ValueChanged<LessonPlan> onStart;

  @override
  State<ClassWizardDialog> createState() => _ClassWizardDialogState();
}

class _ClassWizardDialogState extends State<ClassWizardDialog> {
  final _title = TextEditingController();
  final _teacher = TextEditingController();
  EndOfLessonAction _endAction = EndOfLessonAction.notify;
  final List<LessonStep> _steps = [
    const LessonStep(title: 'Giới thiệu bài học', minutes: 10),
    const LessonStep(title: 'Thực hành trên máy', minutes: 30),
  ];

  @override
  void dispose() {
    _title.dispose();
    _teacher.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = ClassroomStrings(widget.initialLocale);
    return AlertDialog(
      title: Text(s.t('class_wizard')),
      content: SizedBox(
        width: 440,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: _title,
              decoration: InputDecoration(labelText: s.t('lesson_plan')),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _teacher,
              decoration: const InputDecoration(labelText: 'Giảng viên'),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<EndOfLessonAction>(
              initialValue: _endAction,
              decoration: InputDecoration(labelText: s.t('end_action')),
              items: [
                for (final a in EndOfLessonAction.values)
                  DropdownMenuItem(value: a, child: Text(a.label)),
              ],
              onChanged: (v) {
                if (v != null) setState(() => _endAction = v);
              },
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Huỷ'),
        ),
        FilledButton(
          onPressed: () {
            widget.onStart(LessonPlan(
              title: _title.text.trim().isEmpty ? 'Buổi học mới' : _title.text.trim(),
              teacherName: _teacher.text.trim(),
              steps: List.of(_steps),
              endAction: _endAction,
            ));
            Navigator.of(context).pop();
          },
          child: Text(s.t('start_class')),
        ),
      ],
    );
  }
}
