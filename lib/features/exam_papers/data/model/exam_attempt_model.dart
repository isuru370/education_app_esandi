import 'package:cloud_firestore/cloud_firestore.dart';

class ExamAttemptModel {
  final String id;
  final String userId;
  final String paperId;
  final int currentQuestionIndex;
  final String status;
  final DateTime startedAt;
  final DateTime updatedAt;

  const ExamAttemptModel({
    required this.id,
    required this.userId,
    required this.paperId,
    required this.currentQuestionIndex,
    required this.status,
    required this.startedAt,
    required this.updatedAt,
  });

  Map<String, dynamic> toFirestore() {
    return {
      'userId': userId,
      'paperId': paperId,
      'currentQuestionIndex': currentQuestionIndex,
      'status': status,
      'startedAt': Timestamp.fromDate(startedAt),
      'updatedAt': Timestamp.fromDate(updatedAt),
    };
  }

  factory ExamAttemptModel.fromFirestore(
    String id,
    Map<String, dynamic> data,
  ) {
    final startedAt = data['startedAt'];
    final updatedAt = data['updatedAt'];

    return ExamAttemptModel(
      id: id,
      userId: data['userId'] ?? '',
      paperId: data['paperId'] ?? '',
      currentQuestionIndex:
          data['currentQuestionIndex'] ?? 0,
      status: data['status'] ?? 'in_progress',
      startedAt: startedAt is Timestamp
          ? startedAt.toDate()
          : DateTime.now(),
      updatedAt: updatedAt is Timestamp
          ? updatedAt.toDate()
          : DateTime.now(),
    );
  }

  ExamAttemptModel copyWith({
    int? currentQuestionIndex,
    String? status,
    DateTime? updatedAt,
  }) {
    return ExamAttemptModel(
      id: id,
      userId: userId,
      paperId: paperId,
      currentQuestionIndex:
          currentQuestionIndex ?? this.currentQuestionIndex,
      status: status ?? this.status,
      startedAt: startedAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}