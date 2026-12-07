import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../../core/constants/exam_categories.dart';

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

  /// One of [ExamCategories.all]. Old papers without it are "Past Papers".
  final String category;

  /// Premium-only paper (free users see it locked) – H6.
  final bool isPremium;

  /// True if free users may NOT open this paper.
  bool get requiresPremium =>
      isPremium || ExamCategories.isPremiumCategory(category);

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
    this.category = ExamCategories.pastPapers,
    this.isPremium = false,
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
      'category': category,
      'isPremium': isPremium,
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
      category: (data['category'] as String?)?.isNotEmpty == true
          ? data['category'] as String
          : ExamCategories.pastPapers,
      isPremium: data['isPremium'] as bool? ?? false,
    );
  }
}