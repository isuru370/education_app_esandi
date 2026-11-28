import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

class FirebaseInitializer {
  static Future<void> init() async {
    try {
      await Firebase.initializeApp(
        options: const FirebaseOptions(
          apiKey: 'AIzaSyD8K6xz-gaPSZtIMcBDoyrMyPhsYQoYUSQ',
          appId: '1:46828243179:android:7095e51cfc9d4cdf8a56ae',
          messagingSenderId: '46828243179',
          projectId: 'rank-rise-60e6d',
          storageBucket: 'rank-rise-60e6d.firebasestorage.app',
        ),
      );
      if (kDebugMode) {
        print('Firebase initialized successfully');
      }
    } catch (e) {
      if (kDebugMode) {
        print('Error initializing Firebase: $e');
      }
      rethrow;
    }
  }
}