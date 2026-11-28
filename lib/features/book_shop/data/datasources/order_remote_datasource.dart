import 'package:cloud_firestore/cloud_firestore.dart';

import '../model/cart_item_model.dart';
import '../model/order_model.dart';

class OrderRemoteDatasource {
  final FirebaseFirestore _firestore;

  OrderRemoteDatasource({FirebaseFirestore? firestore})
    : _firestore = firestore ?? FirebaseFirestore.instance;

  // ============================================================
  // CREATE ORDER
  // ============================================================

  Future<OrderModel> createOrder({
    required String userId,
    required String customerName,
    required String customerPhone,
    required String deliveryAddress,
    double deliveryFee = 0,
  }) async {
    // ------------------------------------------------------------
    // 1. Get current cart
    // ------------------------------------------------------------

    final cartSnapshot = await _firestore
        .collection('users')
        .doc(userId)
        .collection('cart')
        .get();

    if (cartSnapshot.docs.isEmpty) {
      throw Exception('Your cart is empty.');
    }

    // ------------------------------------------------------------
    // 2. Convert cart items
    // ------------------------------------------------------------

    final cartItems = cartSnapshot.docs.map((doc) {
      return CartItemModel.fromFirestore(doc.id, doc.data());
    }).toList();

    // ------------------------------------------------------------
    // 3. Calculate subtotal
    // ------------------------------------------------------------

    double subtotal = 0;

    for (final item in cartItems) {
      subtotal += item.totalPrice;
    }

    // ------------------------------------------------------------
    // 4. Convert CartItem → OrderItem
    // ------------------------------------------------------------

    final orderItems = cartItems.map((item) {
      return OrderItemModel(
        bookId: item.bookId,
        title: item.title,
        author: item.author,
        imageUrl: item.imageUrl,
        price: item.price,
        quantity: item.quantity,
      );
    }).toList();

    // ------------------------------------------------------------
    // 5. Calculate total
    // ------------------------------------------------------------

    final total = subtotal + deliveryFee;

    // ------------------------------------------------------------
    // 6. Create order document
    // ------------------------------------------------------------

    final orderRef = _firestore.collection('orders').doc();

    final now = DateTime.now();

    final order = OrderModel(
      id: orderRef.id,
      userId: userId,
      items: orderItems,
      subtotal: subtotal,
      deliveryFee: deliveryFee,
      total: total,
      status: 'pending',
      paymentStatus: 'pending',
      customerName: customerName,
      customerPhone: customerPhone,
      deliveryAddress: deliveryAddress,
      createdAt: now,
      updatedAt: now,
    );

    // ------------------------------------------------------------
    // 7. Save order
    // ------------------------------------------------------------

    await orderRef.set(order.toFirestore());

    // ------------------------------------------------------------
    // 8. Clear cart
    // ------------------------------------------------------------

    final batch = _firestore.batch();

    for (final doc in cartSnapshot.docs) {
      batch.delete(doc.reference);
    }

    await batch.commit();

    return order;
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

    final doc = await orderRef.get();

    if (!doc.exists) {
      throw Exception('Order not found.');
    }

    final data = doc.data()!;

    if (data['userId'] != userId) {
      throw Exception('You are not authorized to cancel this order.');
    }

    final status = data['status'] ?? 'pending';

    if (status != 'pending') {
      throw Exception('This order can no longer be cancelled.');
    }

    await orderRef.update({
      'status': 'cancelled',
      'updatedAt': FieldValue.serverTimestamp(),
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

  Future<void> updateOrderStatus({
    required String orderId,
    required String status,
  }) async {
    const allowedStatuses = [
      'pending',
      'confirmed',
      'processing',
      'shipped',
      'delivered',
      'cancelled',
    ];

    if (!allowedStatuses.contains(status)) {
      throw Exception('Invalid order status.');
    }

    await _firestore.collection('orders').doc(orderId).update({
      'status': status,
      'updatedAt': FieldValue.serverTimestamp(),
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
      throw Exception('Invalid payment status.');
    }

    await _firestore.collection('orders').doc(orderId).update({
      'paymentStatus': paymentStatus,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }
}
