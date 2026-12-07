import 'package:cloud_firestore/cloud_firestore.dart';

import '../model/exam_paper_model.dart';
import '../model/exam_question_model.dart';

class ExamPaperRemoteDatasource {
  final FirebaseFirestore _firestore;

  ExamPaperRemoteDatasource({FirebaseFirestore? firestore})
    : _firestore = firestore ?? FirebaseFirestore.instance;

  Future<void> uploadExamPaper({
    required ExamPaperModel paper,
    required List<ExamQuestionModel> questions,
  }) async {
    final paperRef = _firestore.collection('exam_papers').doc(paper.id);

    final batch = _firestore.batch();

    // Create paper document.
    batch.set(paperRef, paper.toFirestore());

    // Create question documents.
    for (final question in questions) {
      final questionRef = paperRef.collection('questions').doc();

      batch.set(questionRef, question.toFirestore());
    }

    await batch.commit();
  }

  Future<List<ExamPaperModel>> getPublishedExamPapers() async {
    final snapshot = await _firestore
        .collection('exam_papers')
        .where('status', isEqualTo: 'published')
        .orderBy('createdAt', descending: true)
        .get();

    return snapshot.docs.map((doc) {
      // ✅ Fix: Use doc.data() directly (it returns Map<String, dynamic>)
      final data = doc.data();
      return ExamPaperModel.fromFirestore(doc.id, data);
    }).toList();
  }

  // ✅ New: Get paper by ID
  Future<ExamPaperModel> getPaperById(String paperId) async {
    final doc = await _firestore
        .collection('exam_papers')
        .doc(paperId)
        .get();

    if (!doc.exists) {
      throw Exception('Paper not found with ID: $paperId');
    }

    // ✅ Fix: Use doc.data() directly
    final data = doc.data();
    if (data == null) {
      throw Exception('Paper data is null for ID: $paperId');
    }

    return ExamPaperModel.fromFirestore(doc.id, data);
  }

  // ✅ New: Get papers by IDs (for multiple)
  Future<List<ExamPaperModel>> getPapersByIds(List<String> paperIds) async {
    if (paperIds.isEmpty) {
      return [];
    }

    final snapshot = await _firestore
        .collection('exam_papers')
        .where(FieldPath.documentId, whereIn: paperIds)
        .get();

    return snapshot.docs.map((doc) {
      final data = doc.data();
      return ExamPaperModel.fromFirestore(doc.id, data);
    }).toList();
  }

  // ✅ New: Get papers by subject
  Future<List<ExamPaperModel>> getPapersBySubject(String subject) async {
    final snapshot = await _firestore
        .collection('exam_papers')
        .where('status', isEqualTo: 'published')
        .where('subject', isEqualTo: subject)
        .orderBy('createdAt', descending: true)
        .get();

    return snapshot.docs.map((doc) {
      final data = doc.data();
      return ExamPaperModel.fromFirestore(doc.id, data);
    }).toList();
  }

  // ✅ New: Get papers by grade
  Future<List<ExamPaperModel>> getPapersByGrade(String grade) async {
    final snapshot = await _firestore
        .collection('exam_papers')
        .where('status', isEqualTo: 'published')
        .where('grade', isEqualTo: grade)
        .orderBy('createdAt', descending: true)
        .get();

    return snapshot.docs.map((doc) {
      final data = doc.data();
      return ExamPaperModel.fromFirestore(doc.id, data);
    }).toList();
  }

  // ✅ New: Update paper status
  Future<void> updatePaperStatus({
    required String paperId,
    required String status,
  }) async {
    await _firestore
        .collection('exam_papers')
        .doc(paperId)
        .update({
          'status': status,
          'updatedAt': FieldValue.serverTimestamp(),
        });
  }

  /// All papers (any status) for the admin management list (M4).
  Future<List<ExamPaperModel>> getAllExamPapers() async {
    final snapshot = await _firestore
        .collection('exam_papers')
        .orderBy('createdAt', descending: true)
        .get();

    return snapshot.docs
        .map((doc) => ExamPaperModel.fromFirestore(doc.id, doc.data()))
        .toList();
  }

  /// Updates editable fields of a paper (M4).
  Future<void> updatePaperDetails({
    required String paperId,
    required Map<String, dynamic> data,
  }) async {
    await _firestore.collection('exam_papers').doc(paperId).update({
      ...data,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  /// Deletes a paper together with its questions (M4).
  /// Firestore does not delete sub-collections automatically.
  Future<void> deletePaper(String paperId) async {
    final paperRef = _firestore.collection('exam_papers').doc(paperId);
    final questions = await paperRef.collection('questions').get();

    // Batches are limited to 500 writes.
    var batch = _firestore.batch();
    var count = 0;
    for (final doc in questions.docs) {
      batch.delete(doc.reference);
      count++;
      if (count == 450) {
        await batch.commit();
        batch = _firestore.batch();
        count = 0;
      }
    }
    batch.delete(paperRef);
    await batch.commit();
  }
}