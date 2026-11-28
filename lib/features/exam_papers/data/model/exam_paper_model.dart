import 'package:cloud_firestore/cloud_firestore.dart';

class ExamPaperModel {
  final String id;
  final String title;
  final String subject;
  final String grade;
  final int year;
  final int durationMinutes;
  final int totalQuestions;
  final String createdBy;
  final String status;
  final DateTime createdAt;

  const ExamPaperModel({
    required this.id,
    required this.title,
    required this.subject,
    required this.grade,
    required this.year,
    required this.durationMinutes,
    required this.totalQuestions,
    required this.createdBy,
    required this.status,
    required this.createdAt,
  });

  Map<String, dynamic> toFirestore() {
    return {
      'title': title,
      'subject': subject,
      'grade': grade,
      'year': year,
      'durationMinutes': durationMinutes,
      'totalQuestions': totalQuestions,
      'createdBy': createdBy,
      'status': status,
      'createdAt': Timestamp.fromDate(createdAt),
    };
  }

  factory ExamPaperModel.fromFirestore(
    String id,
    Map<String, dynamic> data,
  ) {
    final createdAt = data['createdAt'];

    return ExamPaperModel(
      id: id,
      title: data['title'] ?? '',
      subject: data['subject'] ?? '',
      grade: data['grade'] ?? '',
      year: data['year'] ?? 0,
      durationMinutes: data['durationMinutes'] ?? 0,
      totalQuestions: data['totalQuestions'] ?? 0,
      createdBy: data['createdBy'] ?? '',
      status: data['status'] ?? 'draft',
      createdAt: createdAt is Timestamp
          ? createdAt.toDate()
          : DateTime.now(),
    );
  }
}