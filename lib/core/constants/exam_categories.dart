/// Exam paper categories shared by the dashboard, the papers list and the
/// admin upload form (H6). Keep these names in one place.
class ExamCategories {
  ExamCategories._();

  static const String pastPapers = 'Past Papers';
  static const String modelPapers = 'Model Papers';
  static const String termTests = 'Term Tests';
  static const String practiceTests = 'Practice Tests';
  static const String mockExams = 'Mock Exams';

  static const List<String> all = [
    pastPapers,
    modelPapers,
    termTests,
    practiceTests,
    mockExams,
  ];

  /// Whole categories that only premium users (and admins) can open.
  static const Set<String> premiumOnly = {practiceTests, mockExams};

  static bool isPremiumCategory(String category) =>
      premiumOnly.contains(category);
}
