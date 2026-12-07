import 'dart:convert';
import 'dart:typed_data';

import 'package:csv/csv.dart';

import '../model/exam_question_model.dart';

class ExamCsvDatasource {
  const ExamCsvDatasource();

  /// Header with question numbers (preferred).
  static const List<String> headerWithNumber = [
    'question_no',
    'question',
    'option_a',
    'option_b',
    'option_c',
    'option_d',
    'correct_answer',
  ];

  /// Header without question numbers – rows are numbered 1, 2, 3… (H12).
  static const List<String> headerWithoutNumber = [
    'question',
    'option_a',
    'option_b',
    'option_c',
    'option_d',
    'correct_answer',
  ];

  /// Text shown on the upload screen and in errors.
  static String get formatHint =>
      'Format (first row): ${headerWithNumber.join(', ')}\n'
      'question_no is optional – rows are numbered automatically if it is missing.';

  List<ExamQuestionModel> parseCsv(Uint8List bytes) {
    String csvString;
    try {
      csvString = utf8.decode(bytes);
    } on FormatException {
      throw const FormatException(
        'Could not read the file. Please save it as "CSV UTF-8".',
      );
    }

    // H12: Excel "CSV UTF-8" adds a BOM (\uFEFF) that broke the header check.
    if (csvString.startsWith('\uFEFF')) {
      csvString = csvString.substring(1);
    }

    // Normalize Windows / Mac line endings.
    csvString = csvString.replaceAll('\r\n', '\n').replaceAll('\r', '\n');

    final rows = const CsvToListConverter(
      shouldParseNumbers: false,
      eol: '\n',
    ).convert(csvString);

    if (rows.isEmpty) {
      throw const FormatException('CSV file is empty.');
    }

    final hasNumberColumn = _validateHeader(rows.first);

    final questions = <ExamQuestionModel>[];
    var autoNumber = 0;

    for (int i = 1; i < rows.length; i++) {
      final row = rows[i];

      if (row.isEmpty ||
          row.every((value) => value.toString().trim().isEmpty)) {
        continue;
      }

      autoNumber++;
      final fullRow = hasNumberColumn ? row : <dynamic>['$autoNumber', ...row];

      try {
        final question = ExamQuestionModel.fromCsvRow(fullRow);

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

  /// Returns true when the file has a question_no column.
  bool _validateHeader(List<dynamic> header) {
    final actual = header
        .map((h) => h.toString().replaceAll('\uFEFF', '').trim().toLowerCase())
        .toList();

    final first = actual.isEmpty ? '' : actual.first;
    final expected = first == 'question_no'
        ? headerWithNumber
        : headerWithoutNumber;

    if (actual.length < expected.length) {
      throw FormatException(
        'The first row must have ${expected.length} columns: '
        '${expected.join(', ')}. Found ${actual.length}: ${actual.join(', ')}.',
      );
    }

    for (int i = 0; i < expected.length; i++) {
      if (actual[i] != expected[i]) {
        throw FormatException(
          'Column ${i + 1} of the first row should be "${expected[i]}" '
          'but is "${actual[i]}".',
        );
      }
    }

    return identical(expected, headerWithNumber);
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
