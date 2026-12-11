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

  /// Grades for books (M3) – same as exam papers, plus "All Grades".
  static const List<String> grades = [
    'Grade 6',
    'Grade 7',
    'Grade 8',
    'Grade 9',
    'Grade 10',
    'Grade 11',
    'Grade 12',
    'Grade 13',
    'All Grades',
  ];

  static bool _isKnown(String subject) => all.any(
    (s) => s.toLowerCase() == subject.trim().toLowerCase(),
  );

  /// Matches old free-text values too (case / spaces ignored).
  /// N6: books with an old / unknown subject (e.g. "matgs") show under
  /// "Other", so they are never hidden from every filter.
  static bool matches(String bookSubject, String selected) {
    if (selected == 'Other' && !_isKnown(bookSubject)) return true;
    return bookSubject.trim().toLowerCase() == selected.trim().toLowerCase();
  }
}
