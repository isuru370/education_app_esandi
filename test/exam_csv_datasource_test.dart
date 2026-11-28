import 'dart:convert';
import 'dart:typed_data';

import 'package:education_app/features/exam_papers/data/datasources/exam_csv_datasource.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('CSV should parse questions correctly', () {
    final csv = [
      'question_no,question,option_a,option_b,option_c,option_d,correct_answer',
      '1,"What is 2 + 2?","2","3","4","5","C"',
      '2,"What is 5 x 3?","10","15","20","25","B"',
      '3,"Which number is prime?","4","6","7","9","C"',
    ].join('\n');

    const datasource = ExamCsvDatasource();

    final questions = datasource.parseCsv(Uint8List.fromList(utf8.encode(csv)));

    expect(questions.length, 3);

    expect(questions[0].question, 'What is 2 + 2?');

    expect(questions[0].correctAnswer, 'C');

    expect(questions[1].optionB, '15');

    expect(questions[2].correctAnswer, 'C');
  });
}
