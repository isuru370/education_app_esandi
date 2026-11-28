import 'package:cloud_firestore/cloud_firestore.dart';

import '../model/book_model.dart';
import '../model/cart_item_model.dart';

class CartRemoteDatasource {
  final FirebaseFirestore _firestore;

  CartRemoteDatasource({FirebaseFirestore? firestore})
    : _firestore = firestore ?? FirebaseFirestore.instance;

  // ============================================================
  // CART REFERENCE
  // ============================================================

  CollectionReference<Map<String, dynamic>> _cartCollection(String userId) {
    return _firestore.collection('users').doc(userId).collection('cart');
  }

  // ============================================================
  // ADD TO CART
  // ============================================================

  Future<void> addToCart({
    required String userId,
    required BookModel book,
    int quantity = 1,
  }) async {
    if (quantity <= 0) {
      throw Exception('Quantity must be greater than 0.');
    }

    if (book.stock <= 0) {
      throw Exception('This book is out of stock.');
    }

    final cartRef = _cartCollection(userId);

    final itemRef = cartRef.doc(book.id);

    final existingItem = await itemRef.get();

    if (existingItem.exists) {
      final data = existingItem.data();

      final currentQuantity = (data?['quantity'] ?? 0) as int;

      final newQuantity = currentQuantity + quantity;

      if (newQuantity > book.stock) {
        throw Exception('Only ${book.stock} copies are available.');
      }

      await itemRef.update({
        'quantity': newQuantity,
        'price': book.price,
        'title': book.title,
        'author': book.author,
        'imageUrl': book.imageUrl,
        'updatedAt': FieldValue.serverTimestamp(),
      });

      return;
    }

    if (quantity > book.stock) {
      throw Exception('Only ${book.stock} copies are available.');
    }

    final cartItem = CartItemModel(
      id: book.id,
      userId: userId,
      bookId: book.id,
      title: book.title,
      author: book.author,
      imageUrl: book.imageUrl,
      price: book.price,
      quantity: quantity,
      addedAt: DateTime.now(),
      updatedAt: DateTime.now(),
    );

    await itemRef.set(cartItem.toFirestore());
  }

  // ============================================================
  // GET CART
  // ============================================================

  Future<List<CartItemModel>> getCart(String userId) async {
    final snapshot = await _cartCollection(
      userId,
    ).orderBy('addedAt', descending: true).get();

    return snapshot.docs.map((doc) {
      return CartItemModel.fromFirestore(doc.id, doc.data());
    }).toList();
  }

  // ============================================================
  // GET SINGLE CART ITEM
  // ============================================================

  Future<CartItemModel?> getCartItem({
    required String userId,
    required String bookId,
  }) async {
    final doc = await _cartCollection(userId).doc(bookId).get();

    if (!doc.exists) {
      return null;
    }

    return CartItemModel.fromFirestore(doc.id, doc.data()!);
  }

  // ============================================================
  // UPDATE QUANTITY
  // ============================================================

  Future<void> updateQuantity({
    required String userId,
    required String bookId,
    required int quantity,
  }) async {
    if (quantity <= 0) {
      await removeFromCart(userId: userId, bookId: bookId);
      return;
    }

    final bookDoc = await _firestore.collection('books').doc(bookId).get();

    if (!bookDoc.exists) {
      throw Exception('Book no longer exists.');
    }

    final bookData = bookDoc.data()!;

    final stock = (bookData['stock'] ?? 0) as int;

    final isActive = bookData['isActive'] ?? false;

    if (!isActive) {
      throw Exception('This book is no longer available.');
    }

    if (stock <= 0) {
      throw Exception('This book is out of stock.');
    }

    if (quantity > stock) {
      throw Exception('Only $stock copies are available.');
    }

    await _cartCollection(userId).doc(bookId).update({
      'quantity': quantity,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  // ============================================================
  // INCREASE QUANTITY
  // ============================================================

  Future<void> increaseQuantity({
    required String userId,
    required String bookId,
  }) async {
    final item = await getCartItem(userId: userId, bookId: bookId);

    if (item == null) {
      throw Exception('Cart item not found.');
    }

    await updateQuantity(
      userId: userId,
      bookId: bookId,
      quantity: item.quantity + 1,
    );
  }

  // ============================================================
  // DECREASE QUANTITY
  // ============================================================

  Future<void> decreaseQuantity({
    required String userId,
    required String bookId,
  }) async {
    final item = await getCartItem(userId: userId, bookId: bookId);

    if (item == null) {
      throw Exception('Cart item not found.');
    }

    if (item.quantity <= 1) {
      await removeFromCart(userId: userId, bookId: bookId);

      return;
    }

    await updateQuantity(
      userId: userId,
      bookId: bookId,
      quantity: item.quantity - 1,
    );
  }

  // ============================================================
  // REMOVE FROM CART
  // ============================================================

  Future<void> removeFromCart({
    required String userId,
    required String bookId,
  }) async {
    await _cartCollection(userId).doc(bookId).delete();
  }

  // ============================================================
  // CLEAR CART
  // ============================================================

  Future<void> clearCart(String userId) async {
    final snapshot = await _cartCollection(userId).get();

    if (snapshot.docs.isEmpty) {
      return;
    }

    final batch = _firestore.batch();

    for (final doc in snapshot.docs) {
      batch.delete(doc.reference);
    }

    await batch.commit();
  }

  // ============================================================
  // CART COUNT
  // ============================================================

  Future<int> getCartItemCount(String userId) async {
    final snapshot = await _cartCollection(userId).get();

    int count = 0;

    for (final doc in snapshot.docs) {
      final quantity = (doc.data()['quantity'] ?? 0) as int;

      count += quantity;
    }

    return count;
  }

  // ============================================================
  // CART TOTAL
  // ============================================================

  Future<double> getCartTotal(String userId) async {
    final items = await getCart(userId);

    double total = 0;

    for (final item in items) {
      total += item.totalPrice;
    }

    return total;
  }
}
