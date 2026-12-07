/// Book subjects shared by the shop filter and the admin Add/Edit Book
/// forms (M3). Admins pick from this list, so the shop filter always matches.
class BookSubjects {
  BookSubjects._();

  static const List<String> all = [
    'Mathematics',
    'Science',
    'English',
    'Sinhala',
    'Tamil',
    'History',
    'ICT',
    'Physics',
    'Chemistry',
    'Biology',
    'Commerce',
    'Arts',
    'Other',
  ];

  /// Matches old free-text values too (case / spaces ignored).
  static bool matches(String bookSubject, String selected) =>
      bookSubject.trim().toLowerCase() == selected.trim().toLowerCase();
}
