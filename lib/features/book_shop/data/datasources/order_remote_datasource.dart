import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../../core/error/error_messages.dart';
import '../../../../core/services/notification_service.dart';
import '../model/cart_item_model.dart';
import '../model/order_model.dart';

class OrderRemoteDatasource {
  final FirebaseFirestore _firestore;

  OrderRemoteDatasource({FirebaseFirestore? firestore})
    : _firestore = firestore ?? FirebaseFirestore.instance;

  // ============================================================
  // CREATE ORDER
  // ============================================================

  /// Creates an order.
  ///
  /// H7: runs in ONE Firestore transaction that
  ///   * reads every book again (current price, active, stock),
  ///   * refuses the order when there is not enough stock,
  ///   * reduces the stock of each book,
  ///   * saves the order with prices taken from the book documents
  ///     (never from the client's cart).
  ///
  /// [directItems] is used by "Buy Now" (H8) – the cart is not touched.
  /// Otherwise the user's cart is ordered and then cleared.
  Future<OrderModel> createOrder({
    required String userId,
    required String customerName,
    required String customerPhone,
    required String deliveryAddress,
    double deliveryFee = 0,
    String paymentMethod = 'cod',
    List<CartItemModel>? directItems,
  }) async {
    const allowedPaymentMethods = ['cod', 'bank_transfer'];
    if (!allowedPaymentMethods.contains(paymentMethod)) {
      throw const AppException('Please choose a payment method.');
    }

    // ------------------------------------------------------------
    // 1. What is being ordered
    // ------------------------------------------------------------
    QuerySnapshot<Map<String, dynamic>>? cartSnapshot;
    List<CartItemModel> requestedItems;

    if (directItems != null) {
      requestedItems = directItems;
    } else {
      cartSnapshot = await _firestore
          .collection('users')
          .doc(userId)
          .collection('cart')
          .get();
      requestedItems = cartSnapshot.docs
          .map((doc) => CartItemModel.fromFirestore(doc.id, doc.data()))
          .toList();
    }

    if (requestedItems.isEmpty) {
      throw const AppException('Your cart is empty.');
    }

    // Merge duplicate lines of the same book.
    final quantities = <String, int>{};
    for (final item in requestedItems) {
      if (item.quantity <= 0) continue;
      quantities[item.bookId] = (quantities[item.bookId] ?? 0) + item.quantity;
    }
    if (quantities.isEmpty) {
      throw const AppException('Your cart is empty.');
    }

    final orderRef = _firestore.collection('orders').doc();
    final now = DateTime.now();

    // ------------------------------------------------------------
    // 2. Transaction: check stock, take prices, reduce stock, save
    // ------------------------------------------------------------
    final order = await _firestore.runTransaction<OrderModel>((tx) async {
      final bookRefs = {
        for (final bookId in quantities.keys)
          bookId: _firestore.collection('books').doc(bookId),
      };

      // All reads must happen before any write in a transaction.
      final bookSnaps = <String, DocumentSnapshot<Map<String, dynamic>>>{};
      for (final entry in bookRefs.entries) {
        bookSnaps[entry.key] = await tx.get(entry.value);
      }

      final orderItems = <OrderItemModel>[];
      double subtotal = 0;

      for (final entry in quantities.entries) {
        final snap = bookSnaps[entry.key]!;
        final data = snap.data();
        if (!snap.exists || data == null) {
          throw const AppException(
            'A book in your order is no longer available.',
          );
        }

        final title = data['title']?.toString() ?? 'Book';
        final isActive = data['isActive'] as bool? ?? true;
        final stock = (data['stock'] as num?)?.toInt() ?? 0;
        final price = (data['price'] as num?)?.toDouble() ?? 0;

        if (!isActive) {
          throw AppException('"$title" is no longer available.');
        }
        if (stock < entry.value) {
          throw AppException(
            stock <= 0
                ? '"$title" is out of stock.'
                : 'Only $stock copies of "$title" are left.',
          );
        }

        orderItems.add(
          OrderItemModel(
            bookId: entry.key,
            title: title,
            author: data['author']?.toString() ?? '',
            imageUrl: data['imageUrl'] as String?,
            price: price,
            quantity: entry.value,
          ),
        );
        subtotal += price * entry.value;
      }

      final newOrder = OrderModel(
        id: orderRef.id,
        userId: userId,
        items: orderItems,
        subtotal: subtotal,
        deliveryFee: deliveryFee,
        total: subtotal + deliveryFee,
        status: 'pending',
        paymentStatus: 'pending',
        paymentMethod: paymentMethod,
        orderNumber: _makeOrderNumber(orderRef.id, now),
        customerName: customerName,
        customerPhone: customerPhone,
        deliveryAddress: deliveryAddress,
        createdAt: now,
        updatedAt: now,
      );

      for (final entry in quantities.entries) {
        tx.update(bookRefs[entry.key]!, {
          'stock': FieldValue.increment(-entry.value),
          'updatedAt': FieldValue.serverTimestamp(),
        });
      }
      tx.set(orderRef, newOrder.toFirestore());

      return newOrder;
    });

    // ------------------------------------------------------------
    // 3. Clear the cart (only when the cart was ordered)
    // ------------------------------------------------------------
    if (cartSnapshot != null) {
      final batch = _firestore.batch();
      for (final doc in cartSnapshot.docs) {
        batch.delete(doc.reference);
      }
      await batch.commit();
    }

    return order;
  }

  String _makeOrderNumber(String id, DateTime date) {
    String two(int n) => n.toString().padLeft(2, '0');
    final datePart =
        '${two(date.year % 100)}${two(date.month)}${two(date.day)}';
    final idPart = id.length >= 4
        ? id.substring(id.length - 4).toUpperCase()
        : id.toUpperCase();
    return 'RR-$datePart-$idPart';
  }

  /// Puts the stock of a cancelled order back.
  void _restoreStock(Transaction tx, OrderModel order) {
    for (final item in order.items) {
      if (item.bookId.isEmpty || item.quantity <= 0) continue;
      tx.update(_firestore.collection('books').doc(item.bookId), {
        'stock': FieldValue.increment(item.quantity),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    }
  }

  // ============================================================
  // GET SINGLE ORDER
  // ============================================================

  Future<OrderModel?> getOrder(String orderId) async {
    final doc = await _firestore.collection('orders').doc(orderId).get();

    if (!doc.exists) {
      return null;
    }

    return OrderModel.fromFirestore(doc.id, doc.data()!);
  }

  // ============================================================
  // GET USER ORDERS
  // ============================================================

  Future<List<OrderModel>> getUserOrders(String userId) async {
    final snapshot = await _firestore
        .collection('orders')
        .where('userId', isEqualTo: userId)
        .orderBy('createdAt', descending: true)
        .get();

    return snapshot.docs.map((doc) {
      return OrderModel.fromFirestore(doc.id, doc.data());
    }).toList();
  }

  // ============================================================
  // CANCEL ORDER
  // ============================================================

  Future<void> cancelOrder({
    required String orderId,
    required String userId,
  }) async {
    final orderRef = _firestore.collection('orders').doc(orderId);

    await _firestore.runTransaction((tx) async {
      final doc = await tx.get(orderRef);

      if (!doc.exists) {
        throw const AppException('Order not found.');
      }

      final order = OrderModel.fromFirestore(doc.id, doc.data()!);

      if (order.userId != userId) {
        throw const AppException('You cannot cancel this order.');
      }

      if (order.status != 'pending') {
        throw const AppException('This order can no longer be cancelled.');
      }

      tx.update(orderRef, {
        'status': 'cancelled',
        'updatedAt': FieldValue.serverTimestamp(),
      });
      _restoreStock(tx, order);
    });
  }

  // ============================================================
  // GET ALL ORDERS - ADMIN
  // ============================================================

  Future<List<OrderModel>> getAllOrders() async {
    final snapshot = await _firestore
        .collection('orders')
        .orderBy('createdAt', descending: true)
        .get();

    return snapshot.docs.map((doc) {
      return OrderModel.fromFirestore(doc.id, doc.data());
    }).toList();
  }

  // ============================================================
  // GET ORDERS BY STATUS - ADMIN
  // ============================================================

  Future<List<OrderModel>> getOrdersByStatus(String status) async {
    final snapshot = await _firestore
        .collection('orders')
        .where('status', isEqualTo: status)
        .get();

    final orders = snapshot.docs.map((doc) {
      return OrderModel.fromFirestore(doc.id, doc.data());
    }).toList();

    orders.sort((a, b) {
      final aDate = a.createdAt;
      final bDate = b.createdAt;

      if (aDate == null && bDate == null) {
        return 0;
      }

      if (aDate == null) {
        return 1;
      }

      if (bDate == null) {
        return -1;
      }

      return bDate.compareTo(aDate);
    });

    return orders;
  }

  // ============================================================
  // UPDATE ORDER STATUS - ADMIN
  // ============================================================

  /// Allowed status changes (M5). Delivered and cancelled are final.
  static const Map<String, List<String>> allowedTransitions = {
    'pending': ['confirmed', 'cancelled'],
    'confirmed': ['processing', 'cancelled'],
    'processing': ['shipped', 'cancelled'],
    'shipped': ['delivered'],
    'delivered': [],
    'cancelled': [],
  };

  static List<String> nextStatuses(String current) =>
      allowedTransitions[current] ?? const [];

  static String _statusTitle(String status) {
    switch (status) {
      case 'confirmed':
        return 'Order confirmed';
      case 'processing':
        return 'Order is being prepared';
      case 'shipped':
        return 'Order shipped';
      case 'delivered':
        return 'Order delivered';
      case 'cancelled':
        return 'Order cancelled';
      default:
        return 'Order updated';
    }
  }

  static String _statusMessage(String status) {
    switch (status) {
      case 'confirmed':
        return 'we have confirmed your order.';
      case 'processing':
        return 'we are packing your books.';
      case 'shipped':
        return 'your books are on the way.';
      case 'delivered':
        return 'your books were delivered. Thank you!';
      case 'cancelled':
        return 'this order was cancelled.';
      default:
        return 'status changed to $status.';
    }
  }

  Future<void> updateOrderStatus({
    required String orderId,
    required String status,
  }) async {
    if (!allowedTransitions.containsKey(status)) {
      throw const AppException('Invalid order status.');
    }

    final orderRef = _firestore.collection('orders').doc(orderId);

    await _firestore.runTransaction((tx) async {
      final doc = await tx.get(orderRef);
      if (!doc.exists) {
        throw const AppException('Order not found.');
      }

      final order = OrderModel.fromFirestore(doc.id, doc.data()!);

      if (order.status == status) return;

      if (!nextStatuses(order.status).contains(status)) {
        throw AppException(
          'An order that is "${order.status}" cannot be changed to "$status".',
        );
      }

      final update = <String, dynamic>{
        'status': status,
        'updatedAt': FieldValue.serverTimestamp(),
      };
      // Cash on delivery is paid when the books are delivered.
      if (status == 'delivered' && order.paymentMethod == 'cod') {
        update['paymentStatus'] = 'paid';
      }
      tx.update(orderRef, update);

      if (status == 'cancelled') {
        _restoreStock(tx, order);
      }

      // Tell the customer (shows in their Notifications).
      tx.set(
        _firestore.collection('notifications').doc(),
        NotificationService.data(
          title: _statusTitle(status),
          body: 'Order ${order.displayNumber}: ${_statusMessage(status)}',
          userId: order.userId,
          type: 'order',
        ),
      );
    });
  }

  // ============================================================
  // UPDATE PAYMENT STATUS - ADMIN
  // ============================================================

  Future<void> updatePaymentStatus({
    required String orderId,
    required String paymentStatus,
  }) async {
    const allowedStatuses = ['pending', 'paid', 'failed'];

    if (!allowedStatuses.contains(paymentStatus)) {
      throw const AppException('Invalid payment status.');
    }

    final orderRef = _firestore.collection('orders').doc(orderId);
    await _firestore.runTransaction((tx) async {
      final doc = await tx.get(orderRef);
      if (!doc.exists) throw const AppException('Order not found.');
      final order = OrderModel.fromFirestore(doc.id, doc.data()!);

      tx.update(orderRef, {
        'paymentStatus': paymentStatus,
        'updatedAt': FieldValue.serverTimestamp(),
      });

      if (paymentStatus == 'paid') {
        tx.set(
          _firestore.collection('notifications').doc(),
          NotificationService.data(
            title: 'Payment received',
            body: 'Order ${order.displayNumber}: we received your payment. '
                'Thank you!',
            userId: order.userId,
            type: 'order',
          ),
        );
      }
    });
  }
}
