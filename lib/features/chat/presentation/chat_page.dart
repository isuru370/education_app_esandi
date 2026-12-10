// lib/features/chat/presentation/chat_page.dart

import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/error/error_messages.dart';
import '../../../core/services/ai_access.dart';
import '../../../core/services/ai_service.dart';

/// AI Assistant.
///
/// H3: the app no longer needs a Gemini key. Messages go to the `askAI`
/// Cloud Function, which keeps the key on the server. If a developer build
/// was started with --dart-define=API_KEY=..., the local [AIService] is used
/// instead (handy for testing).
class ChatPage extends StatefulWidget {
  const ChatPage({super.key});

  @override
  State<ChatPage> createState() => _ChatPageState();
}

class _ChatPageState extends State<ChatPage> {
  final TextEditingController _controller = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final FocusNode _focusNode = FocusNode();
  final List<ChatMessage> _messages = [];
  bool _isLoading = false;
  final AIService _aiService = AIService();

  /// Admin on/off check: null = allowed.
  bool _checkingAccess = true;
  String? _blockedReason;

  @override
  void initState() {
    super.initState();
    _checkAccess();
  }

  Future<void> _checkAccess() async {
    final reason = await AiAccess.blockedReason();
    if (!mounted) return;
    setState(() {
      _blockedReason = reason;
      _checkingAccess = false;
    });
  }

  static const List<String> _suggestions = [
    'Explain photosynthesis simply',
    'How do I solve quadratic equations?',
    'Give me 5 tips to study for exams',
    'What is Newton\'s second law?',
  ];

  @override
  void dispose() {
    _controller.dispose();
    _scrollController.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('AI Assistant'),
        backgroundColor: Colors.blue,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _messages.isEmpty ? null : _resetChat,
            tooltip: 'Reset Chat',
          ),
        ],
      ),
      body: SafeArea(
        child: _checkingAccess
            ? const Center(child: CircularProgressIndicator())
            : _blockedReason != null
            ? _buildBlocked(_blockedReason!)
            : Column(
          children: [
            Expanded(
              child: _messages.isEmpty
                  ? _buildEmptyState()
                  : ListView.builder(
                      controller: _scrollController,
                      padding: const EdgeInsets.all(16),
                      itemCount: _messages.length,
                      itemBuilder: (context, index) {
                        return _buildMessage(_messages[index]);
                      },
                    ),
            ),
            if (_isLoading) _buildLoadingIndicator(),
            _buildInputField(),
          ],
        ),
      ),
    );
  }

  /// Shown when the admin has switched the AI Assistant off.
  Widget _buildBlocked(String reason) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.block, size: 56, color: Colors.grey.shade400),
            const SizedBox(height: 16),
            Text(
              reason,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 16, color: Colors.grey.shade700),
            ),
            const SizedBox(height: 20),
            OutlinedButton(
              onPressed: () {
                setState(() => _checkingAccess = true);
                _checkAccess();
              },
              child: const Text('Check again'),
            ),
          ],
        ),
      ),
    );
  }

  /// L7: welcome text + suggestions instead of a blank screen.
  Widget _buildEmptyState() {
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        const SizedBox(height: 24),
        const Icon(Icons.auto_awesome, size: 56, color: Colors.blue),
        const SizedBox(height: 12),
        const Text(
          'Hi! I\'m your study assistant.',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 6),
        Text(
          'Ask any question about your lessons.',
          textAlign: TextAlign.center,
          style: TextStyle(color: Colors.grey.shade600),
        ),
        const SizedBox(height: 24),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          alignment: WrapAlignment.center,
          children: _suggestions
              .map(
                (s) => ActionChip(
                  label: Text(s),
                  onPressed: () {
                    _controller.text = s;
                    _sendMessage();
                  },
                ),
              )
              .toList(),
        ),
      ],
    );
  }

  Widget _buildMessage(ChatMessage message) {
    final isUser = message.isUser;

    return Align(
      alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: isUser
              ? Colors.blue
              : (message.isError ? Colors.red.shade50 : Colors.grey.shade200),
          borderRadius: BorderRadius.circular(16),
          border: isUser
              ? null
              : Border.all(
                  color: message.isError
                      ? Colors.red.shade100
                      : Colors.grey.shade300,
                ),
        ),
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width * 0.8,
        ),
        child: message.isLoading
            ? const SizedBox(
                height: 16,
                width: 16,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : SelectableText(
                message.text,
                style: TextStyle(
                  color: isUser
                      ? Colors.white
                      : (message.isError
                            ? Colors.red.shade700
                            : Colors.black87),
                  fontSize: 15,
                  height: 1.5,
                ),
              ),
      ),
    );
  }

  Widget _buildLoadingIndicator() {
    return const Padding(
      padding: EdgeInsets.symmetric(horizontal: 8),
      child: LinearProgressIndicator(
        backgroundColor: Colors.transparent,
        color: Colors.blue,
      ),
    );
  }

  Widget _buildInputField() {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.grey.withValues(alpha: 0.1),
            blurRadius: 8,
            offset: const Offset(0, -2),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            // L7: Enter sends, Shift+Enter makes a new line (hardware
            // keyboards). On phones the keyboard's Send button sends.
            child: CallbackShortcuts(
              bindings: {
                const SingleActivator(LogicalKeyboardKey.enter): _sendMessage,
              },
              child: TextField(
                controller: _controller,
                focusNode: _focusNode,
                decoration: InputDecoration(
                  hintText: 'Ask me anything...',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(24),
                    borderSide: BorderSide.none,
                  ),
                  filled: true,
                  fillColor: Colors.grey.shade100,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                ),
                minLines: 1,
                maxLines: 5,
                keyboardType: TextInputType.text,
                textInputAction: TextInputAction.send,
                onSubmitted: (_) => _sendMessage(),
              ),
            ),
          ),
          const SizedBox(width: 8),
          CircleAvatar(
            backgroundColor: Colors.blue,
            child: IconButton(
              icon: const Icon(Icons.send, color: Colors.white, size: 20),
              onPressed: _isLoading ? null : _sendMessage,
            ),
          ),
        ],
      ),
    );
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _sendMessage() async {
    final text = _controller.text.trim();
    if (text.isEmpty || _isLoading) return;

    _controller.clear();

    // History of finished turns (sent to the server for context).
    final history = _messages
        .where((m) => !m.isLoading && !m.isError && m.text.isNotEmpty)
        .map((m) => {'role': m.isUser ? 'user' : 'model', 'text': m.text})
        .toList();

    setState(() {
      _messages.add(ChatMessage(text: text, isUser: true));
      _messages.add(ChatMessage(text: '', isUser: false, isLoading: true));
      _isLoading = true;
    });
    final answerIndex = _messages.length - 1;
    _scrollToBottom();

    try {
      if (_aiService.isInitialized) {
        // Developer build with a local key.
        String fullResponse = '';
        await for (final chunk in _aiService.sendChatMessageStream(text)) {
          fullResponse += chunk;
          if (!mounted) return;
          setState(() {
            _messages[answerIndex] = ChatMessage(
              text: fullResponse,
              isUser: false,
            );
          });
          _scrollToBottom();
        }
      } else {
        final callable = FirebaseFunctions.instanceFor(
          region: 'asia-south1',
        ).httpsCallable(
          'askAI',
          options: HttpsCallableOptions(timeout: const Duration(seconds: 90)),
        );
        final result = await callable.call({
          'message': text,
          'history': history,
        });
        final data = Map<String, dynamic>.from(result.data as Map);
        if (!mounted) return;
        setState(() {
          _messages[answerIndex] = ChatMessage(
            text: (data['text'] as String?) ?? '',
            isUser: false,
          );
        });
      }
    } catch (e) {
      debugPrint('❌ AI error: $e');
      if (!mounted) return;
      if (e is FirebaseFunctionsException &&
          (e.code == 'permission-denied' ||
              e.code == 'failed-precondition')) {
        setState(() {
          _blockedReason = friendlyErrorMessage(e);
          _isLoading = false;
        });
        return;
      }
      setState(() {
        _messages[answerIndex] = ChatMessage(
          text: friendlyErrorMessage(
            e,
            fallback:
                'The AI Assistant is not available right now. Please try again later.',
          ),
          isUser: false,
          isError: true,
        );
      });
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
        _scrollToBottom();
      }
    }
  }

  void _resetChat() {
    _aiService.resetChat();
    setState(() {
      _messages.clear();
      _isLoading = false;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Chat history cleared'),
        duration: Duration(seconds: 1),
      ),
    );
  }
}

class ChatMessage {
  final String text;
  final bool isUser;
  final bool isLoading;
  final bool isError;

  ChatMessage({
    required this.text,
    required this.isUser,
    this.isLoading = false,
    this.isError = false,
  });
}
