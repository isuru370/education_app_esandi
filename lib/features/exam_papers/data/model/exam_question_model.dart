class ExamQuestionModel {
  final int questionNo;
  final String question;
  final String optionA;
  final String optionB;
  final String optionC;
  final String optionD;
  final String correctAnswer;
  final String? explanation;

  const ExamQuestionModel({
    required this.questionNo,
    required this.question,
    required this.optionA,
    required this.optionB,
    required this.optionC,
    required this.optionD,
    required this.correctAnswer,
    this.explanation,
  });

  factory ExamQuestionModel.fromCsvRow(List<dynamic> row) {
    if (row.length < 7) {
      throw const FormatException(
        'Invalid CSV row. Expected at least 7 columns.',
      );
    }

    final questionNo = int.tryParse(
      row[0].toString().trim(),
    );

    if (questionNo == null) {
      throw FormatException(
        'Invalid question number: ${row[0]}',
      );
    }

    final correctAnswer = row[6]
        .toString()
        .trim()
        .toUpperCase();

    if (!['A', 'B', 'C', 'D'].contains(correctAnswer)) {
      throw FormatException(
        'Invalid correct answer at question $questionNo. '
        'Expected A, B, C or D.',
      );
    }

    // Explanation is optional
    final explanation =
        row.length > 7 &&
                row[7].toString().trim().isNotEmpty
            ? row[7].toString().trim()
            : null;

    return ExamQuestionModel(
      questionNo: questionNo,
      question: row[1].toString().trim(),
      optionA: row[2].toString().trim(),
      optionB: row[3].toString().trim(),
      optionC: row[4].toString().trim(),
      optionD: row[5].toString().trim(),
      correctAnswer: correctAnswer,
      explanation: explanation,
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'questionNo': questionNo,
      'question': question,
      'optionA': optionA,
      'optionB': optionB,
      'optionC': optionC,
      'optionD': optionD,
      'correctAnswer': correctAnswer,
      'explanation': explanation,
    };
  }

  factory ExamQuestionModel.fromFirestore(
    Map<String, dynamic> data,
  ) {
    return ExamQuestionModel(
      questionNo: data['questionNo'] as int,
      question: data['question'] as String,
      optionA: data['optionA'] as String,
      optionB: data['optionB'] as String,
      optionC: data['optionC'] as String,
      optionD: data['optionD'] as String,
      correctAnswer: data['correctAnswer'] as String,
      explanation: data['explanation'] as String?,
    );
  }
}