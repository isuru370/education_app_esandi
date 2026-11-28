// lib/core/extensions/generative_model_extensions.dart

import 'package:google_generative_ai/google_generative_ai.dart';

extension GenerativeModelExtensions on GenerativeModel {
  String get modelName {
    // Try to get model name from toString()
    final str = toString();
    final match = RegExp(r'GenerativeModel\(model: (.*?),').firstMatch(str);
    if (match != null) {
      return match.group(1) ?? 'Unknown';
    }
    return 'Unknown';
  }
}