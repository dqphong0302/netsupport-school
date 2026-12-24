import 'dart:convert';
import 'package:classroom_console/class/assessment.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('CSV question import, results export, and Student Journal PDF generation', () {
    const csv = 'id,type,prompt,options,answer,points\n'
        'q1,multipleChoice,Port of HTTPS?,80|443|8080,443,2\n'
        'q2,trueFalse,UDP is connectionless?,True|False,True,1\n';
    final questions = importQuestionsCsv(csv);
    expect(questions.length, 2);
    expect(questions.first.options, ['80', '443', '8080']);
    expect(questions.first.points, 2);

    final gradesCsv = exportExamResultsCsv([
      {'student_id': 'pc-1', 'name': 'An', 'earned_points': 3, 'total_points': 3},
    ]);
    expect(gradesCsv, contains('pc-1,An,3,3,100.0'));

    final pdf = generateStudentJournalPdf(
      studentName: 'Nguyen Van An',
      lessonTitle: 'Network Lab 1',
      lines: ['Objective: Configure subnet', 'Score: 10/10'],
    );
    final text = utf8.decode(pdf);
    expect(text.startsWith('%PDF-1.4'), isTrue);
    expect(text, contains('Classroom Student Journal'));
    expect(text, contains('%%EOF'));
  });

  testWidgets('SurveyResultsView renders live vote counts', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: SurveyResultsView(
            question: 'Hiểu bài chưa?',
            counts: {'Rồi': 180, 'Cần giảng lại': 20},
          ),
        ),
      ),
    );
    expect(find.text('Hiểu bài chưa?'), findsOneWidget);
    expect(find.text('180'), findsOneWidget);
    expect(find.text('20'), findsOneWidget);
  });
}
