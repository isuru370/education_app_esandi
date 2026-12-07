// lib/main.dart

import 'package:education_app/core/firebase/firebase_initializer.dart';
import 'package:flutter/material.dart';

// import 'package:flutter_dotenv/flutter_dotenv.dart';

import 'app.dart';
import 'core/di/injection_container.dart';
import 'core/services/ai_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Load .env
  // await dotenv.load(fileName: '.env');

  // Firebase Initialize
  await FirebaseInitializer.init();

  // Dependency Injection
  await init();

  // Initialize AI Service
  _initializeAIService();

  runApp(const App());
}

void _initializeAIService() {
  final String apiKey = const String.fromEnvironment('API_KEY');

  if (apiKey.isEmpty) {
    // H3: normal builds use the askAI Cloud Function (key stays on the
    // server). API_KEY is only for local testing.
    debugPrint('ℹ️ No local API_KEY – AI Assistant uses the askAI function');
    return;
  }

  try {
    // ✅ Only uses gemini-2.5-pro
    AIService().initialize(
      apiKey: apiKey,
      temperature: 0.7,
      maxOutputTokens: 2048,
    );
    debugPrint('✅ Gemini AI Service initialized');
    debugPrint('📦 Model: ${AIService().modelName}');
    debugPrint('📦 Display Name: ${AIService().modelDisplayName}');
    debugPrint('📦 Capabilities: ${AIService().modelCapabilities}');
  } catch (e) {
    debugPrint('❌ Failed to initialize AI Service: $e');
  }
}
