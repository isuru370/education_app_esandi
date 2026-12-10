import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

/// Admin control of the AI Assistant.
///
/// * `app_config/settings.aiEnabled == false` → off for everyone.
/// * `users/{uid}.aiEnabled == false`         → off for that user.
///
/// The app checks this to show a friendly screen; the `askAI` Cloud
/// Function checks the same fields, so it cannot be bypassed.
class AiAccess {
  AiAccess._();

  static final FirebaseFirestore _db = FirebaseFirestore.instance;

  static DocumentReference<Map<String, dynamic>> get _settingsRef =>
      _db.collection('app_config').doc('settings');

  /// Returns null when the user may use the AI Assistant, otherwise the
  /// reason to show.
  static Future<String?> blockedReason() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return 'Please log in to use the AI Assistant.';

    try {
      final results = await Future.wait([
        _settingsRef.get(),
        _db.collection('users').doc(uid).get(),
      ]);
      final settings = results[0].data();
      final user = results[1].data();

      // Admins can always use it.
      if (user?['userType'] == 'admin') return null;

      if (settings?['aiEnabled'] == false) {
        return 'The AI Assistant is switched off right now. '
            'Please check again later.';
      }
      if (user?['aiEnabled'] == false) {
        return 'The AI Assistant is not enabled for your account. '
            'Please contact the admin.';
      }
      return null;
    } catch (_) {
      // If this check fails (e.g. offline) let the server decide.
      return null;
    }
  }

  /// Live value of the global switch (true when not set).
  static Stream<bool> globalEnabledStream() => _settingsRef
      .snapshots()
      .map((doc) => doc.data()?['aiEnabled'] != false);

  static Future<void> setGlobalEnabled(bool enabled) => _settingsRef.set({
    'aiEnabled': enabled,
    'updatedAt': FieldValue.serverTimestamp(),
  }, SetOptions(merge: true));

  static Future<void> setUserEnabled(String uid, bool enabled) =>
      _db.collection('users').doc(uid).set({
        'aiEnabled': enabled,
        'updatedAt': DateTime.now().toIso8601String(),
      }, SetOptions(merge: true));
}
