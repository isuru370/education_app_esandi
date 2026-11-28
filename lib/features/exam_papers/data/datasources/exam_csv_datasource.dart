import 'dart:convert';
import 'dart:typed_data';

import 'package:csv/csv.dart';

import '../model/exam_question_model.dart';

class ExamCsvDatasource {
  const ExamCsvDatasource();

  List<ExamQuestionModel> parseCsv(Uint8List bytes) {
    // Normalize Windows / Mac line endings.
    final csvString = utf8
        .decode(bytes)
        .replaceAll('\r\n', '\n')
        .replaceAll('\r', '\n');

    final rows = const CsvToListConverter(
      shouldParseNumbers: false,
      eol: '\n',
    ).convert(csvString);

    if (rows.isEmpty) {
      throw const FormatException('CSV file is empty.');
    }

    _validateHeader(rows.first);

    final questions = <ExamQuestionModel>[];

    for (int i = 1; i < rows.length; i++) {
      final row = rows[i];

      if (row.isEmpty ||
          row.every((value) => value.toString().trim().isEmpty)) {
        continue;
      }

      try {
        final question = ExamQuestionModel.fromCsvRow(row);

        questions.add(question);
      } on FormatException catch (e) {
        throw FormatException('CSV row ${i + 1}: ${e.message}');
      }
    }

    if (questions.isEmpty) {
      throw const FormatException('No questions found in CSV file.');
    }

    _validateQuestionNumbers(questions);

    return questions;
  }

  void _validateHeader(List<dynamic> header) {
    const expectedHeader = [
      'question_no',
      'question',
      'option_a',
      'option_b',
      'option_c',
      'option_d',
      'correct_answer',
    ];

    if (header.length < expectedHeader.length) {
      throw const FormatException('Invalid CSV header.');
    }

    for (int i = 0; i < expectedHeader.length; i++) {
      final actual = header[i].toString().trim().toLowerCase();

      if (actual != expectedHeader[i]) {
        throw FormatException(
          'Invalid column ${i + 1}. '
          'Expected "${expectedHeader[i]}", found "$actual".',
        );
      }
    }
  }

  void _validateQuestionNumbers(List<ExamQuestionModel> questions) {
    final numbers = questions.map((question) => question.questionNo).toList();

    final sortedNumbers = [...numbers]..sort();

    for (int i = 0; i < sortedNumbers.length; i++) {
      final expected = i + 1;

      if (sortedNumbers[i] != expected) {
        throw FormatException(
          'Question numbers must be continuous. '
          'Expected $expected but found ${sortedNumbers[i]}.',
        );
      }
    }
  }
}
