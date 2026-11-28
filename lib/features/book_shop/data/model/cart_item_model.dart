import 'package:cloud_firestore/cloud_firestore.dart';

class CartItemModel {
  final String id;
  final String userId;
  final String bookId;

  final String title;
  final String author;
  final String? imageUrl;

  final double price;
  final int quantity;

  final DateTime? addedAt;
  final DateTime? updatedAt;

  const CartItemModel({
    required this.id,
    required this.userId,
    required this.bookId,
    required this.title,
    required this.author,
    this.imageUrl,
    required this.price,
    required this.quantity,
    this.addedAt,
    this.updatedAt,
  });

  double get totalPrice => price * quantity;

  factory CartItemModel.fromFirestore(
    String id,
    Map<String, dynamic> data,
  ) {
    return CartItemModel(
      id: id,
      userId: data['userId'] ?? '',
      bookId: data['bookId'] ?? '',
      title: data['title'] ?? '',
      author: data['author'] ?? '',
      imageUrl: data['imageUrl'],
      price: (data['price'] ?? 0).toDouble(),
      quantity: data['quantity'] ?? 1,
      addedAt: _parseDate(data['addedAt']),
      updatedAt: _parseDate(data['updatedAt']),
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'userId': userId,
      'bookId': bookId,
      'title': title,
      'author': author,
      'imageUrl': imageUrl,
      'price': price,
      'quantity': quantity,
      'addedAt':
          addedAt != null
              ? Timestamp.fromDate(addedAt!)
              : FieldValue.serverTimestamp(),
      'updatedAt':
          updatedAt != null
              ? Timestamp.fromDate(updatedAt!)
              : FieldValue.serverTimestamp(),
    };
  }

  static DateTime? _parseDate(dynamic value) {
    if (value is Timestamp) {
      return value.toDate();
    }

    if (value is DateTime) {
      return value;
    }

    return null;
  }

  CartItemModel copyWith({
    String? id,
    String? userId,
    String? bookId,
    String? title,
    String? author,
    String? imageUrl,
    double? price,
    int? quantity,
    DateTime? addedAt,
    DateTime? updatedAt,
  }) {
    return CartItemModel(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      bookId: bookId ?? this.bookId,
      title: title ?? this.title,
      author: author ?? this.author,
      imageUrl: imageUrl ?? this.imageUrl,
      price: price ?? this.price,
      quantity: quantity ?? this.quantity,
      addedAt: addedAt ?? this.addedAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}