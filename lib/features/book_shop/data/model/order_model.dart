import 'package:cloud_firestore/cloud_firestore.dart';

class OrderModel {
  final String id;
  final String userId;

  final List<OrderItemModel> items;

  final double subtotal;
  final double deliveryFee;
  final double total;

  final String status;
  final String paymentStatus;

  /// 'cod' (Cash on Delivery) or 'bank_transfer' – H9.
  final String paymentMethod;

  /// Short, friendly number shown to people (L6), e.g. RR-261207-4F2A.
  final String? orderNumber;

  String get displayNumber =>
      orderNumber ??
      'RR-${id.length > 6 ? id.substring(0, 6).toUpperCase() : id.toUpperCase()}';

  String get paymentMethodLabel {
    switch (paymentMethod) {
      case 'bank_transfer':
        return 'Bank Transfer';
      case 'cod':
      default:
        return 'Cash on Delivery';
    }
  }

  final String customerName;
  final String customerPhone;
  final String deliveryAddress;

  final DateTime? createdAt;
  final DateTime? updatedAt;

  const OrderModel({
    required this.id,
    required this.userId,
    required this.items,
    required this.subtotal,
    required this.deliveryFee,
    required this.total,
    required this.status,
    required this.paymentStatus,
    this.paymentMethod = 'cod',
    this.orderNumber,
    required this.customerName,
    required this.customerPhone,
    required this.deliveryAddress,
    this.createdAt,
    this.updatedAt,
  });

  factory OrderModel.fromFirestore(
    String id,
    Map<String, dynamic> data,
  ) {
    final itemsData =
        data['items'] as List<dynamic>? ?? [];

    return OrderModel(
      id: id,
      userId: data['userId'] ?? '',
      items: itemsData.map((item) {
        return OrderItemModel.fromMap(
          Map<String, dynamic>.from(item),
        );
      }).toList(),
      subtotal:
          (data['subtotal'] as num?)?.toDouble() ?? 0,
      deliveryFee:
          (data['deliveryFee'] as num?)?.toDouble() ?? 0,
      total:
          (data['total'] as num?)?.toDouble() ?? 0,
      status: data['status'] ?? 'pending',
      paymentStatus:
          data['paymentStatus'] ?? 'pending',
      paymentMethod: data['paymentMethod'] as String? ?? 'cod',
      orderNumber: data['orderNumber'] as String?,
      customerName:
          data['customerName'] ?? '',
      customerPhone:
          data['customerPhone'] ?? '',
      deliveryAddress:
          data['deliveryAddress'] ?? '',
      createdAt:
          _parseDate(data['createdAt']),
      updatedAt:
          _parseDate(data['updatedAt']),
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'userId': userId,

      'items': items
          .map((item) => item.toMap())
          .toList(),

      'subtotal': subtotal,
      'deliveryFee': deliveryFee,
      'total': total,

      'status': status,
      'paymentStatus': paymentStatus,
      'paymentMethod': paymentMethod,
      'orderNumber': orderNumber,

      'customerName': customerName,
      'customerPhone': customerPhone,
      'deliveryAddress': deliveryAddress,

      'createdAt':
          createdAt != null
              ? Timestamp.fromDate(createdAt!)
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
}

// ============================================================
// ORDER ITEM
// ============================================================

class OrderItemModel {
  final String bookId;
  final String title;
  final String author;
  final String? imageUrl;

  final double price;
  final int quantity;

  const OrderItemModel({
    required this.bookId,
    required this.title,
    required this.author,
    this.imageUrl,
    required this.price,
    required this.quantity,
  });

  double get totalPrice =>
      price * quantity;

  factory OrderItemModel.fromMap(
    Map<String, dynamic> data,
  ) {
    return OrderItemModel(
      bookId: data['bookId'] ?? '',
      title: data['title'] ?? '',
      author: data['author'] ?? '',
      imageUrl: data['imageUrl'],
      price:
          (data['price'] as num?)?.toDouble() ?? 0,
      quantity:
          (data['quantity'] as num?)?.toInt() ?? 1,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'bookId': bookId,
      'title': title,
      'author': author,
      'imageUrl': imageUrl,
      'price': price,
      'quantity': quantity,
    };
  }
}