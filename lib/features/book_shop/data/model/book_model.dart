import 'package:cloud_firestore/cloud_firestore.dart';

class BookModel {
  final String id;
  final String title;
  final String author;
  final String description;
  final String subject;
  final String grade;
  final double price;
  final int stock;
  final String? imageUrl;
  final bool isActive;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const BookModel({
    required this.id,
    required this.title,
    required this.author,
    required this.description,
    required this.subject,
    required this.grade,
    required this.price,
    required this.stock,
    this.imageUrl,
    required this.isActive,
    this.createdAt,
    this.updatedAt,
  });

  factory BookModel.fromFirestore(
    String id,
    Map<String, dynamic> data,
  ) {
    return BookModel(
      id: id,
      title: data['title']?.toString() ?? '',
      author: data['author']?.toString() ?? '',
      description:
          data['description']?.toString() ?? '',
      subject: data['subject']?.toString() ?? '',
      grade: data['grade']?.toString() ?? '',
      price: (data['price'] as num?)?.toDouble() ?? 0,
      stock: (data['stock'] as num?)?.toInt() ?? 0,
      imageUrl: data['imageUrl']?.toString(),
      isActive: data['isActive'] as bool? ?? true,
      createdAt: _dateFromFirestore(
        data['createdAt'],
      ),
      updatedAt: _dateFromFirestore(
        data['updatedAt'],
      ),
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'title': title,
      'author': author,
      'description': description,
      'subject': subject,
      'grade': grade,
      'price': price,
      'stock': stock,
      'imageUrl': imageUrl,
      'isActive': isActive,
      'createdAt': createdAt != null
          ? Timestamp.fromDate(createdAt!)
          : FieldValue.serverTimestamp(),
      'updatedAt': updatedAt != null
          ? Timestamp.fromDate(updatedAt!)
          : FieldValue.serverTimestamp(),
    };
  }

  static DateTime? _dateFromFirestore(
    dynamic value,
  ) {
    if (value is Timestamp) {
      return value.toDate();
    }

    if (value is DateTime) {
      return value;
    }

    return null;
  }

  BookModel copyWith({
    String? id,
    String? title,
    String? author,
    String? description,
    String? subject,
    String? grade,
    double? price,
    int? stock,
    String? imageUrl,
    bool? isActive,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return BookModel(
      id: id ?? this.id,
      title: title ?? this.title,
      author: author ?? this.author,
      description:
          description ?? this.description,
      subject: subject ?? this.subject,
      grade: grade ?? this.grade,
      price: price ?? this.price,
      stock: stock ?? this.stock,
      imageUrl: imageUrl ?? this.imageUrl,
      isActive: isActive ?? this.isActive,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}