class ExamQuestionForExamModel {
  final String id;
  final int questionNo;
  final String question;
  final String optionA;
  final String optionB;
  final String optionC;
  final String optionD;
  final String correctAnswer;
  final String? explanation;

  const ExamQuestionForExamModel({
    required this.id,
    required this.questionNo,
    required this.question,
    required this.optionA,
    required this.optionB,
    required this.optionC,
    required this.optionD,
    required this.correctAnswer,
    this.explanation,
  });

  factory ExamQuestionForExamModel.fromFirestore(
    String id,
    Map<String, dynamic> data,
  ) {
    return ExamQuestionForExamModel(
      id: id,
      questionNo: data['questionNo'] ?? 0,
      question: data['question'] ?? '',
      optionA: data['optionA'] ?? '',
      optionB: data['optionB'] ?? '',
      optionC: data['optionC'] ?? '',
      optionD: data['optionD'] ?? '',
      correctAnswer: (data['correctAnswer'] ?? '')
          .toString()
          .trim()
          .toUpperCase(),
      explanation: data['explanation'] as String?,
    );
  }
}