import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/material.dart';

import '../model/exam_attempt_model.dart';

class ExamAttemptRemoteDatasource {
  final FirebaseFirestore _firestore;

  ExamAttemptRemoteDatasource({FirebaseFirestore? firestore})
    : _firestore = firestore ?? FirebaseFirestore.instance;

  Future<ExamAttemptModel?> getActiveAttempt({
    required String userId,
    required String paperId,
  }) async {
    final snapshot = await _firestore
        .collection('exam_attempts')
        .where('userId', isEqualTo: userId)
        .where('paperId', isEqualTo: paperId)
        .where('status', isEqualTo: 'in_progress')
        .limit(1)
        .get();

    if (snapshot.docs.isEmpty) {
      return null;
    }

    final doc = snapshot.docs.first;

    return ExamAttemptModel.fromFirestore(doc.id, doc.data());
  }

  Future<ExamAttemptModel> createAttempt({
    required String userId,
    required String paperId,
  }) async {
    final docRef = _firestore.collection('exam_attempts').doc();

    final now = DateTime.now();

    final attempt = ExamAttemptModel(
      id: docRef.id,
      userId: userId,
      paperId: paperId,
      currentQuestionIndex: 0,
      status: 'in_progress',
      startedAt: now,
      updatedAt: now,
    );

    await docRef.set(attempt.toFirestore());

    return attempt;
  }

  Future<ExamAttemptModel> getOrCreateAttempt({
    required String userId,
    required String paperId,
  }) async {
    final existingAttempt = await getActiveAttempt(
      userId: userId,
      paperId: paperId,
    );

    if (existingAttempt != null) {
      return existingAttempt;
    }

    return createAttempt(userId: userId, paperId: paperId);
  }

  Future<void> updateCurrentQuestion({
    required String attemptId,
    required int questionIndex,
  }) async {
    await _firestore.collection('exam_attempts').doc(attemptId).update({
      'currentQuestionIndex': questionIndex,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> saveAnswer({
    required String attemptId,
    required String questionId,
    required String selectedAnswer,
  }) async {
    await _firestore
        .collection('exam_attempts')
        .doc(attemptId)
        .collection('answers')
        .doc(questionId)
        .set({
          'selectedAnswer': selectedAnswer,
          'answeredAt': FieldValue.serverTimestamp(),
        });
  }

  /// Loads every saved answer of an attempt in ONE query
  /// (questionId -> selected answer). Used to avoid a Firestore round trip
  /// on every Next / Previous (M14).
  Future<Map<String, String>> getAllAnswers(String attemptId) async {
    final snapshot = await _firestore
        .collection('exam_attempts')
        .doc(attemptId)
        .collection('answers')
        .get();

    final answers = <String, String>{};
    for (final doc in snapshot.docs) {
      final value = doc.data()['selectedAnswer'];
      if (value is String && value.isNotEmpty) {
        answers[doc.id] = value;
      }
    }
    return answers;
  }

  Future<String?> getSavedAnswer({
    required String attemptId,
    required String questionId,
  }) async {
    final doc = await _firestore
        .collection('exam_attempts')
        .doc(attemptId)
        .collection('answers')
        .doc(questionId)
        .get();

    if (!doc.exists) {
      return null;
    }

    final data = doc.data();

    return data?['selectedAnswer'] as String?;
  }

  Future<Map<String, dynamic>> submitExam({required String attemptId}) async {
    debugPrint('🚀 SUBMIT EXAM START');
    debugPrint('Attempt ID: $attemptId');

    final functions = FirebaseFunctions.instanceFor(region: 'asia-south1');

    final callable = functions.httpsCallable('submitExam');

    try {
      final result = await callable.call({'attemptId': attemptId});

      debugPrint('✅ SUBMIT EXAM SUCCESS');
      debugPrint('Result: ${result.data}');

      return Map<String, dynamic>.from(result.data as Map);
    } on FirebaseFunctionsException catch (e, stackTrace) {
      debugPrint('❌ FIREBASE FUNCTION ERROR');
      debugPrint('Code: ${e.code}');
      debugPrint('Message: ${e.message}');
      debugPrint('Details: ${e.details}');
      debugPrint('Stack: $stackTrace');

      rethrow;
    } catch (e, stackTrace) {
      debugPrint('❌ SUBMIT EXAM UNKNOWN ERROR');
      debugPrint('Error: $e');
      debugPrint('Stack: $stackTrace');

      rethrow;
    }
  }

  Future<ExamAttemptModel?> getCompletedAttempt({
    required String userId,
    required String paperId,
  }) async {
    final snapshot = await _firestore
        .collection('exam_attempts')
        .where('userId', isEqualTo: userId)
        .where('paperId', isEqualTo: paperId)
        .where('status', isEqualTo: 'completed')
        .limit(1)
        .get();

    if (snapshot.docs.isEmpty) {
      return null;
    }

    final doc = snapshot.docs.first;

    return ExamAttemptModel.fromFirestore(doc.id, doc.data());
  }

  Future<Map<String, dynamic>?> getResultByAttemptId(String attemptId) async {
    try {
      final snapshot = await _firestore
          .collection('exam_results')
          .where('attemptId', isEqualTo: attemptId)
          .limit(1)
          .get();

      if (snapshot.docs.isEmpty) {
        return null;
      }

      final doc = snapshot.docs.first;
      final data = doc.data();

      // Ensure all required fields exist
      return {
        'score': data['score'] ?? 0,
        'totalQuestions': data['totalQuestions'] ?? 0,
        'correctAnswers': data['correctAnswers'] ?? 0,
        'wrongAnswers': data['wrongAnswers'] ?? 0,
        'unanswered': data['unanswered'] ?? 0,
        'percentage': data['percentage'] ?? 0.0,
      };
    } catch (e) {
      debugPrint('❌ Error getting result by attemptId: $e');
      return null;
    }
  }
  // Add these methods to ExamAttemptRemoteDatasource

  Future<List<ExamAttemptModel>> getUserCompletedAttempts(String userId) async {
    final snapshot = await _firestore
        .collection('exam_attempts')
        .where('userId', isEqualTo: userId)
        .where('status', isEqualTo: 'completed')
        .get();

    return snapshot.docs.map((doc) {
      return ExamAttemptModel.fromFirestore(doc.id, doc.data());
    }).toList();
  }

  /// M6: real average percentage of all the user's results
  /// (null when the user has no results yet).
  Future<double?> getUserAveragePercentage(String userId) async {
    final snapshot = await _firestore
        .collection('exam_results')
        .where('userId', isEqualTo: userId)
        .get();

    if (snapshot.docs.isEmpty) return null;

    double total = 0;
    int count = 0;
    for (final doc in snapshot.docs) {
      final value = doc.data()['percentage'];
      if (value is num) {
        total += value.toDouble();
        count++;
      }
    }
    return count == 0 ? null : total / count;
  }

  Future<List<ExamAttemptModel>> getUserActiveAttempts(String userId) async {
    final snapshot = await _firestore
        .collection('exam_attempts')
        .where('userId', isEqualTo: userId)
        .where('status', isEqualTo: 'in_progress')
        .get();

    return snapshot.docs.map((doc) {
      return ExamAttemptModel.fromFirestore(doc.id, doc.data());
    }).toList();
  }
}
