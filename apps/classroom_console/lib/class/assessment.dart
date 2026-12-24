import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';

enum AssessmentQuestionType {
  multipleChoice,
  trueFalse,
  shortAnswer,
  textHighlight,
}

class AssessmentQuestion {
  const AssessmentQuestion({
    required this.id,
    required this.type,
    required this.prompt,
    this.options = const [],
    this.correctAnswer = '',
    this.points = 1,
  });

  final String id;
  final AssessmentQuestionType type;
  final String prompt;
  final List<String> options;
  final String correctAnswer;
  final int points;
}

/// Import questions from CSV (`id,type,prompt,options(|-separated),answer,points`).
List<AssessmentQuestion> importQuestionsCsv(String csv) {
  final lines = const LineSplitter()
      .convert(csv)
      .where((l) => l.trim().isNotEmpty)
      .toList();
  if (lines.length <= 1) return const [];
  final out = <AssessmentQuestion>[];
  for (final line in lines.skip(1)) {
    final cols = line.split(',');
    if (cols.length < 5) continue;
    final type = AssessmentQuestionType.values.firstWhere(
      (t) => t.name.toLowerCase() == cols[1].trim().toLowerCase(),
      orElse: () => AssessmentQuestionType.multipleChoice,
    );
    out.add(AssessmentQuestion(
      id: cols[0].trim(),
      type: type,
      prompt: cols[2].trim(),
      options: cols[3].trim().isEmpty
          ? const []
          : cols[3].split('|').map((s) => s.trim()).toList(),
      correctAnswer: cols[4].trim(),
      points: cols.length > 5 ? (int.tryParse(cols[5].trim()) ?? 1) : 1,
    ));
  }
  return out;
}

/// Export exam grades to CSV for Excel/LMS import.
String exportExamResultsCsv(List<Map<String, dynamic>> rows) {
  final buf = StringBuffer('student_id,name,earned_points,total_points,percent\n');
  for (final r in rows) {
    final earned = (r['earned_points'] as num?)?.toDouble() ?? 0;
    final total = (r['total_points'] as num?)?.toDouble() ?? 1;
    final pct = total > 0 ? (earned * 100 / total).toStringAsFixed(1) : '0.0';
    buf.writeln('${r['student_id']},${r['name'] ?? ''},${earned.toInt()},${total.toInt()},$pct');
  }
  return buf.toString();
}

/// Generate a valid minimal PDF 1.4 Student Journal containing lesson summary,
/// notes, survey/exam results, and teacher remarks (ASCII-safe with escaping).
Uint8List generateStudentJournalPdf({
  required String studentName,
  required String lessonTitle,
  required List<String> lines,
}) {
  String pdfEscape(String s) {
    final ascii = s.runes.map((r) => (r >= 32 && r <= 126) ? String.fromCharCode(r) : '?').join();
    return ascii
        .replaceAll(r'\', r'\\')
        .replaceAll('(', r'\(')
        .replaceAll(')', r'\)');
  }

  final stream = StringBuffer()
    ..writeln('BT')
    ..writeln('/F1 16 Tf')
    ..writeln('50 760 Td')
    ..writeln('(${pdfEscape("Classroom Student Journal")}) Tj')
    ..writeln('/F1 11 Tf')
    ..writeln('0 -24 Td')
    ..writeln('(${pdfEscape("Student: $studentName")}) Tj')
    ..writeln('0 -16 Td')
    ..writeln('(${pdfEscape("Lesson: $lessonTitle")}) Tj')
    ..writeln('0 -24 Td');
  for (final line in lines.take(35)) {
    stream
      ..writeln('(${pdfEscape(line)}) Tj')
      ..writeln('0 -15 Td');
  }
  stream.writeln('ET');
  final contentBytes = ascii.encode(stream.toString());

  final objects = <String>[
    '1 0 obj << /Type /Catalog /Pages 2 0 R >> endobj\n',
    '2 0 obj << /Type /Pages /Kids [3 0 R] /Count 1 >> endobj\n',
    '3 0 obj << /Type /Page /Parent 2 0 R /MediaBox [0 0 612 792] '
        '/Resources << /Font << /F1 4 0 R >> >> /Contents 5 0 R >> endobj\n',
    '4 0 obj << /Type /Font /Subtype /Type1 /BaseFont /Helvetica >> endobj\n',
    '5 0 obj << /Length ${contentBytes.length} >> stream\n${stream}endstream endobj\n',
  ];

  final out = StringBuffer('%PDF-1.4\n');
  final offsets = <int>[0];
  for (final obj in objects) {
    offsets.add(out.length);
    out.write(obj);
  }
  final xrefPos = out.length;
  out.writeln('xref');
  out.writeln('0 ${objects.length + 1}');
  out.writeln('0000000000 65535 f ');
  for (var i = 1; i < offsets.length; i++) {
    out.writeln('${offsets[i].toString().padLeft(10, '0')} 00000 n ');
  }
  out
    ..writeln('trailer << /Size ${objects.length + 1} /Root 1 0 R >>')
    ..writeln('startxref')
    ..writeln('$xrefPos')
    ..writeln('%%EOF');
  return Uint8List.fromList(utf8.encode(out.toString()));
}

/// Live Survey results bar chart widget.
class SurveyResultsView extends StatelessWidget {
  const SurveyResultsView({
    super.key,
    required this.question,
    required this.counts,
  });

  final String question;
  final Map<String, int> counts;

  @override
  Widget build(BuildContext context) {
    final total = counts.values.fold<int>(0, (a, b) => a + b);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(question, style: const TextStyle(fontWeight: FontWeight.w600)),
        const SizedBox(height: 8),
        for (final entry in counts.entries)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: Row(
              children: [
                SizedBox(width: 110, child: Text(entry.key, overflow: TextOverflow.ellipsis)),
                Expanded(
                  child: LinearProgressIndicator(
                    value: total > 0 ? entry.value / total : 0,
                  ),
                ),
                const SizedBox(width: 8),
                Text('${entry.value}'),
              ],
            ),
          ),
      ],
    );
  }
}
