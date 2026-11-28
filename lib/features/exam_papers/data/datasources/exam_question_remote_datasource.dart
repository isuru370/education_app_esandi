import 'package:cloud_firestore/cloud_firestore.dart';

import '../model/exam_question_for_exam_model.dart';

class ExamQuestionRemoteDatasource {
  final FirebaseFirestore _firestore;

  ExamQuestionRemoteDatasource({
    FirebaseFirestore? firestore,
  }) : _firestore =
            firestore ?? FirebaseFirestore.instance;

  Future<List<ExamQuestionForExamModel>>
      getQuestionsForExam(
    String paperId,
  ) async {
    final snapshot = await _firestore
        .collection('exam_papers')
        .doc(paperId)
        .collection('questions')
        .orderBy('questionNo')
        .get();

    return snapshot.docs.map((doc) {
      return ExamQuestionForExamModel.fromFirestore(
        doc.id,
        doc.data(),
      );
    }).toList();
  }
}