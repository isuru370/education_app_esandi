import 'package:cloud_firestore/cloud_firestore.dart';

import '../model/exam_paper_model.dart';

/// Bookmarked exam papers: users/{uid}/bookmarks/{paperId}.
class BookmarkRemoteDatasource {
  final FirebaseFirestore _firestore;

  BookmarkRemoteDatasource({FirebaseFirestore? firestore})
    : _firestore = firestore ?? FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> _ref(String userId) =>
      _firestore.collection('users').doc(userId).collection('bookmarks');

  /// IDs of all bookmarked papers (one query).
  Future<Set<String>> getBookmarkedIds(String userId) async {
    final snapshot = await _ref(userId).get();
    return snapshot.docs.map((d) => d.id).toSet();
  }

  Future<void> addBookmark(String userId, ExamPaperModel paper) {
    return _ref(userId).doc(paper.id).set({
      'paperId': paper.id,
      'title': paper.title,
      'subject': paper.subject,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> removeBookmark(String userId, String paperId) {
    return _ref(userId).doc(paperId).delete();
  }
}
