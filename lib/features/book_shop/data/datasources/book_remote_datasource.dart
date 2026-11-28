import 'package:cloud_firestore/cloud_firestore.dart';

import '../model/book_model.dart';

class BookRemoteDatasource {
  final FirebaseFirestore _firestore;

  BookRemoteDatasource({FirebaseFirestore? firestore})
    : _firestore = firestore ?? FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> get _booksCollection =>
      _firestore.collection('books');

  // ============================================================
  // ADD BOOK
  // ============================================================

  Future<BookModel> addBook({
    String? bookId,
    required String title,
    required String author,
    required String description,
    required String subject,
    required String grade,
    required double price,
    required int stock,
    String? imageUrl,
  }) async {
    final docRef = bookId != null
        ? _booksCollection.doc(bookId)
        : _booksCollection.doc();

    final now = DateTime.now();

    final book = BookModel(
      id: docRef.id,
      title: title.trim(),
      author: author.trim(),
      description: description.trim(),
      subject: subject.trim(),
      grade: grade.trim(),
      price: price,
      stock: stock,
      imageUrl: imageUrl,
      isActive: true,
      createdAt: now,
      updatedAt: now,
    );

    await docRef.set(book.toFirestore());

    return book;
  }

  // ============================================================
  // GET ALL BOOKS
  // ============================================================

  Future<List<BookModel>> getAllBooks() async {
    final snapshot = await _booksCollection
        .orderBy('createdAt', descending: true)
        .get();

    return snapshot.docs.map((doc) {
      return BookModel.fromFirestore(doc.id, doc.data());
    }).toList();
  }

  // ============================================================
  // GET ACTIVE BOOKS
  // ============================================================

  Future<List<BookModel>> getActiveBooks() async {
    final snapshot = await _booksCollection
        .where('isActive', isEqualTo: true)
        .orderBy('createdAt', descending: true)
        .get();

    return snapshot.docs.map((doc) {
      return BookModel.fromFirestore(doc.id, doc.data());
    }).toList();
  }

  // ============================================================
  // GET SINGLE BOOK
  // ============================================================

  Future<BookModel?> getBookById(String bookId) async {
    final doc = await _booksCollection.doc(bookId).get();

    if (!doc.exists) {
      return null;
    }

    final data = doc.data();

    if (data == null) {
      return null;
    }

    return BookModel.fromFirestore(doc.id, data);
  }

  // ============================================================
  // UPDATE BOOK
  // ============================================================

  Future<void> updateBook({
    required String bookId,
    required String title,
    required String author,
    required String description,
    required String subject,
    required String grade,
    required double price,
    required int stock,
    String? imageUrl,
    required bool isActive,
  }) async {
    await _booksCollection.doc(bookId).update({
      'title': title.trim(),
      'author': author.trim(),
      'description': description.trim(),
      'subject': subject.trim(),
      'grade': grade.trim(),
      'price': price,
      'stock': stock,
      'imageUrl': imageUrl,
      'isActive': isActive,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  // ============================================================
  // UPDATE STOCK
  // ============================================================

  Future<void> updateStock({required String bookId, required int stock}) async {
    await _booksCollection.doc(bookId).update({
      'stock': stock,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  // ============================================================
  // ACTIVATE BOOK
  // ============================================================

  Future<void> activateBook(String bookId) async {
    await _booksCollection.doc(bookId).update({
      'isActive': true,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  // ============================================================
  // DEACTIVATE BOOK
  // ============================================================

  Future<void> deactivateBook(String bookId) async {
    await _booksCollection.doc(bookId).update({
      'isActive': false,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  // ============================================================
  // DELETE BOOK
  // ============================================================

  Future<void> deleteBook(String bookId) async {
    await _booksCollection.doc(bookId).delete();
  }
}
