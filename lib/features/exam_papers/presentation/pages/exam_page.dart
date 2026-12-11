import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/error/error_messages.dart';
import '../../../../core/routes/app_routes.dart';

import '../../data/datasources/exam_attempt_remote_datasource.dart';
import '../../data/datasources/exam_question_remote_datasource.dart';
import '../../data/model/exam_attempt_model.dart';
import '../../data/model/exam_paper_model.dart';
import '../../data/model/exam_question_for_exam_model.dart';
import 'exam_result_page.dart';

class ExamPage extends StatefulWidget {
  final ExamPaperModel paper;

  const ExamPage({super.key, required this.paper});

  @override
  State<ExamPage> createState() => _ExamPageState();
}

class _ExamPageState extends State<ExamPage> {
  final ExamQuestionRemoteDatasource _questionDatasource =
      ExamQuestionRemoteDatasource();

  final ExamAttemptRemoteDatasource _attemptDatasource =
      ExamAttemptRemoteDatasource();

  List<ExamQuestionForExamModel> _questions = [];

  ExamAttemptModel? _attempt;

  int _currentIndex = 0;

  /// All answers of this attempt, kept locally (questionId -> A/B/C/D).
  /// Loaded once at start, so moving between questions is instant (M14).
  final Map<String, String> _answers = {};

  String? get _selectedAnswer =>
      _questions.isEmpty ? null : _answers[_questions[_currentIndex].id];

  bool _isLoading = true;
  bool _isSaving = false;
  bool _isSubmitting = false;

  // ---- Timer (H5) ----
  Timer? _timer;
  DateTime? _deadline;
  Duration _remaining = Duration.zero;
  bool _warned5 = false;
  bool _warned1 = false;

  /// N5: time-up auto-submit must start only once.
  bool _autoSubmitStarted = false;

  bool get _hasTimer => widget.paper.durationMinutes > 0;

  @override
  void initState() {
    super.initState();
    _initializeExam();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _initializeExam() async {
    try {
      final user = FirebaseAuth.instance.currentUser;

      if (user == null) {
        throw const AppException('Please log in again to start the exam.');
      }

      final questions = await _questionDatasource.getQuestionsForExam(
        widget.paper.id,
      );

      if (questions.isEmpty) {
        throw const AppException('No questions found for this exam.');
      }

      final attempt = await _attemptDatasource.getOrCreateAttempt(
        userId: user.uid,
        paperId: widget.paper.id,
      );

      final savedAnswers = await _attemptDatasource.getAllAnswers(attempt.id);

      final currentIndex = attempt.currentQuestionIndex.clamp(
        0,
        questions.length - 1,
      );

      if (!mounted) return;

      setState(() {
        _questions = questions;
        _attempt = attempt;
        _currentIndex = currentIndex;
        _answers
          ..clear()
          ..addAll(savedAnswers);
        _isLoading = false;
      });

      _startTimer(attempt.startedAt);
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _isLoading = false;
      });

      _showError(friendlyErrorMessage(e));
    }
  }

  // ============================================================
  // TIMER (H5)
  // ============================================================
  void _startTimer(DateTime startedAt) {
    if (!_hasTimer) return;

    _deadline = startedAt.add(Duration(minutes: widget.paper.durationMinutes));
    _tick();
    // N5: if time was already over, _tick() has started the auto-submit –
    // don't start a periodic timer that would submit a second time.
    if (_autoSubmitStarted) return;
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
  }

  void _tick() {
    final deadline = _deadline;
    if (deadline == null || !mounted) return;

    final remaining = deadline.difference(DateTime.now());

    setState(() {
      _remaining = remaining.isNegative ? Duration.zero : remaining;
    });

    if (!_warned5 &&
        remaining <= const Duration(minutes: 5) &&
        remaining > const Duration(minutes: 1) &&
        widget.paper.durationMinutes > 5) {
      _warned5 = true;
      _showInfo('5 minutes left!');
    }
    if (!_warned1 &&
        remaining <= const Duration(minutes: 1) &&
        remaining > Duration.zero) {
      _warned1 = true;
      _showInfo('1 minute left! The exam will be submitted automatically.');
    }

    if (remaining <= Duration.zero && !_autoSubmitStarted) {
      _autoSubmitStarted = true;
      _timer?.cancel();
      _submitExam(autoSubmit: true);
    }
  }

  String _formatDuration(Duration d) {
    final h = d.inHours;
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return h > 0 ? '$h:$m:$s' : '$m:$s';
  }

  // ============================================================
  // ANSWERS / NAVIGATION
  // ============================================================
  void _selectAnswer(String answer) {
    if (_isSubmitting) return;
    final question = _questions[_currentIndex];
    setState(() {
      _answers[question.id] = answer;
    });
  }

  /// Saves the current question's answer (if any) and the new position in
  /// parallel – one round trip instead of 2–3 sequential ones (M14).
  Future<void> _persist({required int newIndex}) async {
    final attempt = _attempt;
    if (attempt == null) return;

    final question = _questions[_currentIndex];
    final answer = _answers[question.id];

    await Future.wait([
      if (answer != null)
        _attemptDatasource.saveAnswer(
          attemptId: attempt.id,
          questionId: question.id,
          selectedAnswer: answer,
        ),
      if (newIndex != _currentIndex)
        _attemptDatasource.updateCurrentQuestion(
          attemptId: attempt.id,
          questionIndex: newIndex,
        ),
    ]);
  }

  Future<void> _goTo(int newIndex) async {
    if (_isSaving || _attempt == null) return;
    if (newIndex < 0 || newIndex >= _questions.length) return;

    final previousIndex = _currentIndex;

    // Move immediately; save in the background (answers are kept locally).
    setState(() {
      _currentIndex = newIndex;
    });

    try {
      final attempt = _attempt!;
      final question = _questions[previousIndex];
      final answer = _answers[question.id];
      await Future.wait([
        if (answer != null)
          _attemptDatasource.saveAnswer(
            attemptId: attempt.id,
            questionId: question.id,
            selectedAnswer: answer,
          ),
        _attemptDatasource.updateCurrentQuestion(
          attemptId: attempt.id,
          questionIndex: newIndex,
        ),
      ]);
    } catch (e) {
      if (!mounted) return;
      _showError(
        friendlyErrorMessage(
          e,
          fallback: 'Could not save your answer. Check your connection.',
        ),
      );
    }
  }

  Future<void> _nextQuestion() async {
    if (_selectedAnswer == null) {
      _showError('Please select an answer.');
      return;
    }
    await _goTo(_currentIndex + 1);
  }

  /// H4: the current selection is saved before moving back.
  Future<void> _previousQuestion() async {
    if (_currentIndex == 0) return;
    await _goTo(_currentIndex - 1);
  }

  // ============================================================
  // SUBMIT
  // ============================================================
  Future<void> _submitExam({bool autoSubmit = false}) async {
    if (_isSubmitting || _attempt == null) {
      return;
    }

    if (!autoSubmit) {
      if (_selectedAnswer == null) {
        _showError('Please select an answer.');
        return;
      }

      final unanswered =
          _questions.where((q) => !_answers.containsKey(q.id)).length;

      final shouldSubmit = await showDialog<bool>(
        context: context,
        builder: (context) {
          return AlertDialog(
            title: const Text('Submit Exam?'),
            content: Text(
              '${unanswered > 0 ? 'You have $unanswered unanswered question(s). ' : ''}'
              'You will not be able to change your answers after submission.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Cancel'),
              ),
              ElevatedButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Submit'),
              ),
            ],
          );
        },
      );

      if (shouldSubmit != true || !mounted) {
        return;
      }
    }

    setState(() {
      _isSaving = true;
      _isSubmitting = true;
    });

    try {
      // Save the last answer first.
      await _persist(newIndex: _currentIndex);

      final result = await _attemptDatasource.submitExam(
        attemptId: _attempt!.id,
      );

      if (!mounted) return;

      _timer?.cancel();
      setState(() {
        _isSaving = false;
        _isSubmitting = false;
      });

      _openResultPage(result);
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _isSaving = false;
        _isSubmitting = false;
      });

      // C1/C2: never trap the user. Explain and offer a way out.
      await _showSubmitFailedDialog(
        friendlyErrorMessage(
          e,
          fallback: 'We could not submit your exam right now.',
        ),
        timeIsUp: autoSubmit,
      );
    }
  }

  Future<void> _showSubmitFailedDialog(
    String message, {
    required bool timeIsUp,
  }) async {
    final exit = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        title: const Text('Submission failed'),
        content: Text(
          '$message\n\nYour answers are saved. You can try again, '
          'or exit and continue later from Exam History.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Save & Exit'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Try Again'),
          ),
        ],
      ),
    );

    if (!mounted) return;
    if (exit == true) {
      _leaveExam();
    } else {
      _submitExam(autoSubmit: timeIsUp);
    }
  }

  // ============================================================
  // EXIT (C2)
  // ============================================================
  Future<void> _confirmExit() async {
    if (_isSubmitting) return;

    final leave = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Leave exam?'),
        content: Text(
          _hasTimer
              ? 'Your answers are saved and you can continue later. '
                    'The timer keeps running while you are away.'
              : 'Your answers are saved and you can continue later.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Stay'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Save & Exit'),
          ),
        ],
      ),
    );

    if (leave != true || !mounted) return;

    setState(() => _isSaving = true);
    try {
      await _persist(newIndex: _currentIndex);
    } catch (_) {
      // Leaving must always work – earlier answers are already saved.
    }
    if (!mounted) return;
    _leaveExam();
  }

  void _leaveExam() {
    _timer?.cancel();
    final navigator = Navigator.of(context);
    if (navigator.canPop()) {
      navigator.pop();
    } else {
      context.go(AppRoutes.dashboard);
    }
  }

  void _showError(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: Colors.red),
    );
  }

  void _showInfo(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: Colors.orange),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    if (_questions.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: const Text('Exam')),
        body: const Center(child: Text('No questions available.')),
      );
    }

    final question = _questions[_currentIndex];
    final lowTime = _hasTimer && _remaining <= const Duration(minutes: 1);

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        // C2: system Back asks to Save & Exit instead of blocking.
        _confirmExit();
      },
      child: Scaffold(
        backgroundColor: Colors.grey.shade50,
        appBar: AppBar(
          leading: IconButton(
            tooltip: 'Save & Exit',
            icon: const Icon(Icons.close),
            onPressed: _isSubmitting ? null : _confirmExit,
          ),
          title: Text(widget.paper.title),
          backgroundColor: Colors.white,
          elevation: 0,
          actions: [
            if (_hasTimer)
              Padding(
                padding: const EdgeInsets.only(right: 16),
                child: Center(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: lowTime
                          ? Colors.red.shade50
                          : const Color(0xFF4F46E5).withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.timer_outlined,
                          size: 18,
                          color: lowTime
                              ? Colors.red
                              : const Color(0xFF4F46E5),
                        ),
                        const SizedBox(width: 4),
                        Text(
                          _formatDuration(_remaining),
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontFeatures: const [FontFeature.tabularFigures()],
                            color: lowTime
                                ? Colors.red
                                : const Color(0xFF4F46E5),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
        body: SafeArea(
          child: Column(
            children: [
              _ExamHeader(current: _currentIndex + 1, total: _questions.length),

              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(20),
                  child: _QuestionSection(
                    question: question,
                    selectedAnswer: _selectedAnswer,
                    onAnswerSelected: _selectAnswer,
                  ),
                ),
              ),

              _NavigationBar(
                currentIndex: _currentIndex,
                totalQuestions: _questions.length,
                isSaving: _isSaving,
                onPrevious: _previousQuestion,
                onNext: _nextQuestion,
                onSubmit: () => _submitExam(),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _openResultPage(Map<String, dynamic> result) {
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => ExamResultPage(
          paperId: widget.paper.id,
          paperTitle: widget.paper.title,
          result: result,
        ),
      ),
    );
  }
}

class _ExamHeader extends StatelessWidget {
  final int current;
  final int total;

  const _ExamHeader({required this.current, required this.total});

  @override
  Widget build(BuildContext context) {
    final progress = current / total;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 14),
      color: Colors.white,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Question $current of $total',
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              Text(
                '${(progress * 100).round()}%',
                style: TextStyle(color: Colors.grey.shade600, fontSize: 13),
              ),
            ],
          ),
          const SizedBox(height: 10),
          LinearProgressIndicator(
            value: progress,
            minHeight: 6,
            borderRadius: BorderRadius.circular(10),
          ),
        ],
      ),
    );
  }
}

class _QuestionSection extends StatelessWidget {
  final ExamQuestionForExamModel question;
  final String? selectedAnswer;
  final ValueChanged<String> onAnswerSelected;

  const _QuestionSection({
    required this.question,
    required this.selectedAnswer,
    required this.onAnswerSelected,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          question.question,
          style: const TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w600,
            height: 1.4,
          ),
        ),

        const SizedBox(height: 28),

        _AnswerOption(
          label: 'A',
          text: question.optionA,
          selected: selectedAnswer == 'A',
          onTap: () => onAnswerSelected('A'),
        ),

        _AnswerOption(
          label: 'B',
          text: question.optionB,
          selected: selectedAnswer == 'B',
          onTap: () => onAnswerSelected('B'),
        ),

        _AnswerOption(
          label: 'C',
          text: question.optionC,
          selected: selectedAnswer == 'C',
          onTap: () => onAnswerSelected('C'),
        ),

        _AnswerOption(
          label: 'D',
          text: question.optionD,
          selected: selectedAnswer == 'D',
          onTap: () => onAnswerSelected('D'),
        ),
      ],
    );
  }
}

class _AnswerOption extends StatelessWidget {
  final String label;
  final String text;
  final bool selected;
  final VoidCallback onTap;

  const _AnswerOption({
    required this.label,
    required this.text,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        width: double.infinity,
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: selected
              ? const Color(0xFF4F46E5).withValues(alpha: 0.08)
              : Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? const Color(0xFF4F46E5) : Colors.grey.shade300,
            width: selected ? 2 : 1,
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: selected
                    ? const Color(0xFF4F46E5)
                    : Colors.grey.shade100,
              ),
              child: Text(
                label,
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: selected ? Colors.white : Colors.grey.shade700,
                ),
              ),
            ),

            const SizedBox(width: 14),

            Expanded(
              child: Text(
                text,
                style: const TextStyle(fontSize: 15, height: 1.3),
              ),
            ),

            if (selected)
              const Icon(Icons.check_circle, color: Color(0xFF4F46E5)),
          ],
        ),
      ),
    );
  }
}

class _NavigationBar extends StatelessWidget {
  final int currentIndex;
  final int totalQuestions;
  final bool isSaving;
  final VoidCallback onPrevious;
  final VoidCallback onNext;
  final VoidCallback onSubmit;

  const _NavigationBar({
    required this.currentIndex,
    required this.totalQuestions,
    required this.isSaving,
    required this.onPrevious,
    required this.onNext,
    required this.onSubmit,
  });

  @override
  Widget build(BuildContext context) {
    final isFirst = currentIndex == 0;
    final isLast = currentIndex == totalQuestions - 1;

    return Container(
      padding: const EdgeInsets.all(16),
      color: Colors.white,
      child: Row(
        children: [
          Expanded(
            child: OutlinedButton(
              onPressed: isSaving || isFirst ? null : onPrevious,
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
              ),
              child: const Text('Previous'),
            ),
          ),

          const SizedBox(width: 12),

          Expanded(
            child: ElevatedButton(
              onPressed: isSaving
                  ? null
                  : isLast
                  ? onSubmit
                  : onNext,
              style: ElevatedButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
              ),
              child: isSaving
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Text(isLast ? 'Submit Exam' : 'Next'),
            ),
          ),
        ],
      ),
    );
  }
}
