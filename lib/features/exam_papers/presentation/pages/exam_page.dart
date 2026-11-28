import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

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

  String? _selectedAnswer;

  bool _isLoading = true;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _initializeExam();
  }

  Future<void> _initializeExam() async {
    try {
      final user = FirebaseAuth.instance.currentUser;

      if (user == null) {
        throw Exception('User is not logged in.');
      }

      final questions = await _questionDatasource.getQuestionsForExam(
        widget.paper.id,
      );

      if (questions.isEmpty) {
        throw Exception('No questions found for this exam.');
      }

      final attempt = await _attemptDatasource.getOrCreateAttempt(
        userId: user.uid,
        paperId: widget.paper.id,
      );

      final currentIndex = attempt.currentQuestionIndex.clamp(
        0,
        questions.length - 1,
      );

      final savedAnswer = await _attemptDatasource.getSavedAnswer(
        attemptId: attempt.id,
        questionId: questions[currentIndex].id,
      );

      if (!mounted) return;

      setState(() {
        _questions = questions;
        _attempt = attempt;
        _currentIndex = currentIndex;
        _selectedAnswer = savedAnswer;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _isLoading = false;
      });

      _showError(e.toString());
    }
  }

  Future<void> _nextQuestion() async {
    if (_isSaving || _attempt == null) return;

    if (_selectedAnswer == null) {
      _showError('Please select an answer.');
      return;
    }

    setState(() {
      _isSaving = true;
    });

    try {
      final currentQuestion = _questions[_currentIndex];

      // Save selected answer
      await _attemptDatasource.saveAnswer(
        attemptId: _attempt!.id,
        questionId: currentQuestion.id,
        selectedAnswer: _selectedAnswer!,
      );

      final nextIndex = _currentIndex + 1;

      // This should normally not happen because
      // the last question uses Submit Exam button.
      if (nextIndex >= _questions.length) {
        if (!mounted) return;

        setState(() {
          _isSaving = false;
        });

        return;
      }

      // Save next question position
      await _attemptDatasource.updateCurrentQuestion(
        attemptId: _attempt!.id,
        questionIndex: nextIndex,
      );

      // Load saved answer for next question
      final nextQuestion = _questions[nextIndex];

      final savedAnswer = await _attemptDatasource.getSavedAnswer(
        attemptId: _attempt!.id,
        questionId: nextQuestion.id,
      );

      if (!mounted) return;

      setState(() {
        _currentIndex = nextIndex;
        _selectedAnswer = savedAnswer;
        _isSaving = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _isSaving = false;
      });

      _showError(e.toString());
    }
  }

  Future<void> _previousQuestion() async {
    if (_isSaving || _currentIndex == 0) {
      return;
    }

    final previousIndex = _currentIndex - 1;

    try {
      setState(() {
        _isSaving = true;
      });

      await _attemptDatasource.updateCurrentQuestion(
        attemptId: _attempt!.id,
        questionIndex: previousIndex,
      );

      final previousQuestion = _questions[previousIndex];

      final savedAnswer = await _attemptDatasource.getSavedAnswer(
        attemptId: _attempt!.id,
        questionId: previousQuestion.id,
      );

      if (!mounted) return;

      setState(() {
        _currentIndex = previousIndex;
        _selectedAnswer = savedAnswer;
        _isSaving = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _isSaving = false;
      });

      _showError(e.toString());
    }
  }

  Future<void> _submitExam() async {
    if (_isSaving || _attempt == null) {
      return;
    }

    if (_selectedAnswer == null) {
      _showError('Please select an answer.');
      return;
    }

    final shouldSubmit = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Submit Exam?'),
          content: const Text(
            'Are you sure you want to submit this exam? '
            'You will not be able to change your answers after submission.',
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(context, false);
              },
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () {
                Navigator.pop(context, true);
              },
              child: const Text('Submit'),
            ),
          ],
        );
      },
    );

    if (shouldSubmit != true) {
      return;
    }

    setState(() {
      _isSaving = true;
    });

    try {
      final currentQuestion = _questions[_currentIndex];

      // Save last answer first.
      await _attemptDatasource.saveAnswer(
        attemptId: _attempt!.id,
        questionId: currentQuestion.id,
        selectedAnswer: _selectedAnswer!,
      );

      final result = await _attemptDatasource.submitExam(
        attemptId: _attempt!.id,
      );

      if (!mounted) return;

      setState(() {
        _isSaving = false;
      });

      _openResultPage(result);
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _isSaving = false;
      });

      _showError(e.toString().replaceFirst('Exception: ', ''));
    }
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message.replaceFirst('Exception: ', '')),
        backgroundColor: Colors.red,
      ),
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

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('You cannot leave the exam until you submit it.'),
          ),
        );
      },
      child: Scaffold(
        backgroundColor: Colors.grey.shade50,
        appBar: AppBar(
          title: Text(widget.paper.title),
          backgroundColor: Colors.white,
          elevation: 0,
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
                    onAnswerSelected: (answer) {
                      setState(() {
                        _selectedAnswer = answer;
                      });
                    },
                  ),
                ),
              ),

              _NavigationBar(
                currentIndex: _currentIndex,
                totalQuestions: _questions.length,
                isSaving: _isSaving,
                onPrevious: _previousQuestion,
                onNext: _nextQuestion,
                onSubmit: _submitExam,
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
              ? const Color(0xFF4F46E5).withOpacity(0.08)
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
