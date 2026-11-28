// lib/core/services/ai_service.dart

import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:google_generative_ai/google_generative_ai.dart';

class AIService {
  static final AIService _instance = AIService._internal();
  factory AIService() => _instance;

  AIService._internal();

  late GenerativeModel _model;
  late ChatSession _chatSession;
  bool _isInitialized = false;
  String? _apiKey;
  String? _modelName;

  // ✅ Only gemini-2.5-pro
  static const String defaultModel = 'gemini-2.5-pro';

  void initialize({
    required String apiKey,
    String model = defaultModel, // ✅ Only gemini-2.5-pro
    double temperature = 0.7,
    int maxOutputTokens = 2048,
  }) {
    if (_isInitialized) return;

    // ✅ Force to use gemini-2.5-pro
    final String finalModel = defaultModel;

    _apiKey = apiKey;
    _modelName = finalModel;

    _model = GenerativeModel(
      model: finalModel,
      apiKey: apiKey,
      generationConfig: GenerationConfig(
        temperature: temperature,
        maxOutputTokens: maxOutputTokens,
      ),
    );

    _chatSession = _model.startChat();
    _isInitialized = true;

    debugPrint('✅ Gemini AI initialized successfully');
    debugPrint('📦 Model: $_modelName');
  }

  // ============================================================
  // ✅ GETTERS
  // ============================================================

  String get modelName => _modelName ?? 'Unknown';

  String get modelDisplayName {
    switch (_modelName) {
      case 'gemini-2.5-pro':
        return 'gemini-2.5 Pro';

      case 'gemini-2.5-pro':
        return 'Gemini 2.5 Pro';

      default:
        return _modelName ?? 'Unknown Model';
    }
  }

  List<String> get modelCapabilities {
    return [
      'Text Generation',
      'Streaming',
      'Multimodal',
      'Structured Output',
      'Code Execution',
      'Long Context (2M tokens)',
    ];
  }

  bool get isInitialized => _isInitialized;

  // ============================================================
  // 1. BASIC TEXT GENERATION
  // ============================================================
  Future<String> generateText(String prompt) async {
    if (!_isInitialized) {
      throw Exception('AI Service not initialized. Call initialize() first.');
    }

    try {
      final response = await _model.generateContent([Content.text(prompt)]);

      if (response.text != null) {
        return response.text!;
      } else {
        throw Exception('No response generated');
      }
    } catch (e) {
      debugPrint('❌ Generate text error: $e');
      throw Exception('Failed to generate text: $e');
    }
  }

  // ============================================================
  // 2. STREAMING RESPONSE
  // ============================================================
  Stream<String> generateTextStream(String prompt) async* {
    if (!_isInitialized) {
      throw Exception('AI Service not initialized.');
    }

    try {
      final stream = _model.generateContentStream([Content.text(prompt)]);

      await for (final chunk in stream) {
        if (chunk.text != null) {
          yield chunk.text!;
        }
      }
    } catch (e) {
      debugPrint('❌ Stream error: $e');
      throw Exception('Failed to stream response: $e');
    }
  }

  // ============================================================
  // 3. CHAT CONVERSATION
  // ============================================================
  Future<String> sendChatMessage(String message) async {
    if (!_isInitialized) {
      throw Exception('AI Service not initialized.');
    }

    try {
      final response = await _chatSession.sendMessage(Content.text(message));

      if (response.text != null) {
        return response.text!;
      } else {
        throw Exception('No response generated');
      }
    } catch (e) {
      debugPrint('❌ Chat error: $e');
      throw Exception('Failed to send message: $e');
    }
  }

  // ============================================================
  // 4. STREAMING CHAT
  // ============================================================
  Stream<String> sendChatMessageStream(String message) async* {
    if (!_isInitialized) {
      throw Exception('AI Service not initialized.');
    }

    try {
      final stream = _chatSession.sendMessageStream(Content.text(message));

      await for (final chunk in stream) {
        if (chunk.text != null) {
          yield chunk.text!;
        }
      }
    } catch (e) {
      debugPrint('❌ Chat stream error: $e');
      throw Exception('Failed to stream chat: $e');
    }
  }

  // ============================================================
  // 5. STRUCTURED OUTPUT (JSON)
  // ============================================================
  Future<T> generateStructuredOutput<T>({
    required String prompt,
    required Map<String, dynamic> schema,
  }) async {
    if (!_isInitialized) {
      throw Exception('AI Service not initialized.');
    }

    try {
      final model = GenerativeModel(
        model: defaultModel, // ✅ Use gemini-2.5-pro
        apiKey: _apiKey!,
        generationConfig: GenerationConfig(
          temperature: 0.0,
          maxOutputTokens: 2048,
          responseMimeType: 'application/json',
          responseSchema: Schema(
            SchemaType.object,
            properties: schema.map(
              (key, value) => MapEntry(key, _parseSchema(value)),
            ),
            requiredProperties: schema.keys
                .where(
                  (key) => (schema[key] as Map)['required'] as bool? ?? false,
                )
                .toList(),
          ),
        ),
      );

      final response = await model.generateContent([Content.text(prompt)]);

      if (response.text != null) {
        return (response.text! as T);
      } else {
        throw Exception('No response generated');
      }
    } catch (e) {
      debugPrint('❌ Structured output error: $e');
      throw Exception('Failed to generate structured output: $e');
    }
  }

  // ✅ Helper to parse schema
  Schema _parseSchema(dynamic value) {
    if (value is Map) {
      final type = value['type'] as String? ?? 'string';
      SchemaType schemaType;
      switch (type) {
        case 'string':
          schemaType = SchemaType.string;
          break;
        case 'number':
          schemaType = SchemaType.number;
          break;
        case 'integer':
          schemaType = SchemaType.integer;
          break;
        case 'boolean':
          schemaType = SchemaType.boolean;
          break;
        case 'array':
          schemaType = SchemaType.array;
          break;
        case 'object':
          schemaType = SchemaType.object;
          break;
        default:
          schemaType = SchemaType.string;
      }
      return Schema(
        schemaType,
        description: value['description'] as String?,
        properties: value['properties'] != null
            ? (value['properties'] as Map).map(
                (key, val) => MapEntry(key as String, _parseSchema(val)),
              )
            : null,
        requiredProperties: value['required'] as List<String>?,
        items: value['items'] != null ? _parseSchema(value['items']) : null,
      );
    }
    return Schema(SchemaType.string);
  }

  // ============================================================
  // 6. MULTIMODAL (Image + Text)
  // ============================================================
  Future<String> analyzeImage({
    required String prompt,
    required String imageBase64,
    String mimeType = 'image/jpeg',
  }) async {
    if (!_isInitialized) {
      throw Exception('AI Service not initialized.');
    }

    try {
      final imageBytes = base64Decode(imageBase64);

      final content = [
        Content.text(prompt),
        Content.data(mimeType, imageBytes),
      ];

      final response = await _model.generateContent(content);

      if (response.text != null) {
        return response.text!;
      } else {
        throw Exception('No response generated');
      }
    } catch (e) {
      debugPrint('❌ Image analysis error: $e');
      throw Exception('Failed to analyze image: $e');
    }
  }

  // ============================================================
  // 7. WITH GOOGLE SEARCH (Requires paid tier)
  // ============================================================
  Future<String> generateWithSearch(String prompt) async {
    if (!_isInitialized) {
      throw Exception('AI Service not initialized.');
    }

    try {
      // Note: Google Search grounding requires specific setup
      final response = await _model.generateContent([Content.text(prompt)]);
      return response.text ?? 'No response';
    } catch (e) {
      debugPrint('❌ Search error: $e');
      throw Exception('Failed to generate with search: $e');
    }
  }

  // ============================================================
  // 8. RESET CHAT HISTORY
  // ============================================================
  void resetChat() {
    if (_isInitialized) {
      _chatSession = _model.startChat();
      debugPrint('🔄 Chat history reset');
    }
  }

  // ============================================================
  // 9. GET CHAT HISTORY
  // ============================================================
  List<Content> getChatHistory() {
    if (!_isInitialized) {
      return [];
    }
    return _chatSession.history.toList();
  }

  // ============================================================
  // 10. GET CHAT HISTORY AS JSON
  // ============================================================
  List<Map<String, dynamic>> getChatHistoryAsJson() {
    if (!_isInitialized) {
      return [];
    }

    return _chatSession.history.map((content) {
      return {
        'role': content.role,
        'parts': content.parts.map((part) {
          if (part is TextPart) {
            return {'text': part.text};
          }
          return {};
        }).toList(),
      };
    }).toList();
  }

  // ============================================================
  // 11. GENERATE WITH SYSTEM INSTRUCTION
  // ============================================================
  Future<String> generateWithSystemInstruction({
    required String prompt,
    required String systemInstruction,
  }) async {
    if (!_isInitialized) {
      throw Exception('AI Service not initialized.');
    }

    try {
      final model = GenerativeModel(
        model: defaultModel, // ✅ Use gemini-2.5-pro
        apiKey: _apiKey!,
        systemInstruction: Content.text(systemInstruction),
      );

      final response = await model.generateContent([Content.text(prompt)]);

      if (response.text != null) {
        return response.text!;
      } else {
        throw Exception('No response generated');
      }
    } catch (e) {
      debugPrint('❌ System instruction error: $e');
      throw Exception('Failed to generate with system instruction: $e');
    }
  }

  // ============================================================
  // 12. CONVENIENCE METHODS
  // ============================================================

  bool isFreeTierAvailable() {
    return true;
  }

  String getModelInfo() {
    return 'Model: ${_modelName ?? "Unknown"} (Initialized: $_isInitialized)';
  }
}

// ============================================================
// EXTENSION: Easy JSON Schema Creation
// ============================================================

extension SchemaBuilder on Map<String, dynamic> {
  Schema toSchema() {
    return Schema(
      SchemaType.object,
      properties: map(
        (key, value) => MapEntry(key, _buildSchemaFromJson(value)),
      ),
      requiredProperties: keys
          .where(
            (key) => this[key] is Map && (this[key] as Map)['required'] == true,
          )
          .toList(),
    );
  }

  Schema _buildSchemaFromJson(dynamic value) {
    if (value is Map) {
      final type = value['type'] as String? ?? 'string';
      SchemaType schemaType;
      switch (type) {
        case 'string':
          schemaType = SchemaType.string;
          break;
        case 'number':
          schemaType = SchemaType.number;
          break;
        case 'integer':
          schemaType = SchemaType.integer;
          break;
        case 'boolean':
          schemaType = SchemaType.boolean;
          break;
        case 'array':
          schemaType = SchemaType.array;
          break;
        case 'object':
          schemaType = SchemaType.object;
          break;
        default:
          schemaType = SchemaType.string;
      }
      return Schema(
        schemaType,
        description: value['description'] as String?,
        properties: value['properties'] != null
            ? (value['properties'] as Map).map(
                (key, val) =>
                    MapEntry(key as String, _buildSchemaFromJson(val)),
              )
            : null,
        requiredProperties: value['required'] as List<String>?,
        items: value['items'] != null
            ? _buildSchemaFromJson(value['items'])
            : null,
      );
    }
    return Schema(SchemaType.string);
  }
}
