import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

/// In-app notifications.
///
/// `notifications/{id}`:
///   title, body, userId (a uid, or "all" for everyone), type, createdAt.
/// A user has read everything created before `users/{uid}.notificationsReadAt`.
class AppNotification {
  final String id;
  final String title;
  final String body;
  final String type;
  final DateTime? createdAt;

  const AppNotification({
    required this.id,
    required this.title,
    required this.body,
    required this.type,
    this.createdAt,
  });

  factory AppNotification.fromDoc(
    QueryDocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data();
    final ts = data['createdAt'];
    return AppNotification(
      id: doc.id,
      title: data['title']?.toString() ?? '',
      body: data['body']?.toString() ?? '',
      type: data['type']?.toString() ?? 'general',
      createdAt: ts is Timestamp ? ts.toDate() : null,
    );
  }
}

class NotificationService {
  NotificationService._();

  static final FirebaseFirestore _db = FirebaseFirestore.instance;

  static CollectionReference<Map<String, dynamic>> get _col =>
      _db.collection('notifications');

  /// Everyone's notifications ("all") plus this user's own, newest first.
  static Stream<List<AppNotification>> streamForCurrentUser() {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return Stream.value(const []);

    return _col
        .where('userId', whereIn: [uid, 'all'])
        .limit(100)
        .snapshots()
        .map((snapshot) {
          final items = snapshot.docs.map(AppNotification.fromDoc).toList();
          // Sorted here so no composite index is needed.
          items.sort((a, b) {
            final ta = a.createdAt ?? DateTime.now();
            final tb = b.createdAt ?? DateTime.now();
            return tb.compareTo(ta);
          });
          return items;
        });
  }

  /// When the user last opened the notifications page.
  static Stream<DateTime?> readAtStream() {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return Stream.value(null);
    return _db.collection('users').doc(uid).snapshots().map((doc) {
      final ts = doc.data()?['notificationsReadAt'];
      return ts is Timestamp ? ts.toDate() : null;
    });
  }

  static Future<void> markAllRead() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;
    await _db.collection('users').doc(uid).set({
      'notificationsReadAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  static int unreadCount(List<AppNotification> items, DateTime? readAt) {
    if (readAt == null) return items.length;
    return items
        .where((n) => n.createdAt != null && n.createdAt!.isAfter(readAt))
        .length;
  }

  /// Admin: send to everyone ([userId] = null) or to one user.
  static Future<void> send({
    required String title,
    required String body,
    String? userId,
    String type = 'general',
  }) {
    return _col.add(data(title: title, body: body, userId: userId, type: type));
  }

  /// Document data for a notification (also used inside transactions).
  static Map<String, dynamic> data({
    required String title,
    required String body,
    String? userId,
    String type = 'general',
  }) => {
    'title': title,
    'body': body,
    'userId': userId ?? 'all',
    'type': type,
    'createdAt': FieldValue.serverTimestamp(),
    'createdBy': FirebaseAuth.instance.currentUser?.uid,
  };

  /// Admin: notifications sent recently (for the send page history).
  static Future<List<Map<String, dynamic>>> recentSent({int limit = 20}) async {
    final snapshot = await _col
        .orderBy('createdAt', descending: true)
        .limit(limit)
        .get();
    return snapshot.docs.map((d) => {'id': d.id, ...d.data()}).toList();
  }

  static Future<void> delete(String id) => _col.doc(id).delete();
}
