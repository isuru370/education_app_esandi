import 'package:flutter/material.dart';

import '../../data/datasources/exam_question_remote_datasource.dart';
import '../../data/model/exam_question_for_exam_model.dart';
import '../../../../core/error/error_messages.dart';

class ExamAnswersPage extends StatefulWidget {
  final String paperId;
  final String paperTitle;

  const ExamAnswersPage({
    super.key,
    required this.paperId,
    required this.paperTitle,
  });

  @override
  State<ExamAnswersPage> createState() =>
      _ExamAnswersPageState();
}

class _ExamAnswersPageState extends State<ExamAnswersPage> {
  final ExamQuestionRemoteDatasource _datasource =
      ExamQuestionRemoteDatasource();

  List<ExamQuestionForExamModel> _questions = [];

  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadQuestions();
  }

  Future<void> _loadQuestions() async {
    try {
      debugPrint(
        '📚 Loading answers for paper: ${widget.paperId}',
      );

      final questions =
          await _datasource.getQuestionsForExam(
        widget.paperId,
      );

      debugPrint(
        '✅ Loaded ${questions.length} questions',
      );

      if (!mounted) return;

      setState(() {
        _questions = questions;
        _isLoading = false;
      });
    } catch (e, stackTrace) {
      debugPrint(
        '❌ Failed to load exam answers: $e',
      );
      debugPrint(
        'StackTrace: $stackTrace',
      );

      if (!mounted) return;

      setState(() {
        _isLoading = false;
        _error = friendlyErrorMessage(e);
      });
    }
  }

  String _getOptionText(
    ExamQuestionForExamModel question,
    String answer,
  ) {
    switch (answer.trim().toUpperCase()) {
      case 'A':
        return question.optionA;

      case 'B':
        return question.optionB;

      case 'C':
        return question.optionC;

      case 'D':
        return question.optionD;

      default:
        return '';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey.shade50,
      appBar: AppBar(
        title: const Text(
          'Answers & Explanations',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            color: Color(0xFF1E1B4B),
          ),
        ),
        centerTitle: true,
        backgroundColor: Colors.white,
        elevation: 0,
      ),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_isLoading) {
      return const Center(
        child: CircularProgressIndicator(
          color: Color(0xFF4F46E5),
        ),
      );
    }

    if (_error != null) {
      return _buildError();
    }

    if (_questions.isEmpty) {
      return const Center(
        child: Text(
          'No questions found for this paper.',
          style: TextStyle(
            fontSize: 16,
            color: Colors.grey,
          ),
        ),
      );
    }

    return Column(
      children: [
        _buildPaperHeader(),

        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.fromLTRB(
              16,
              16,
              16,
              30,
            ),
            itemCount: _questions.length,
            itemBuilder: (context, index) {
              final question = _questions[index];

              final correctAnswer =
                  question.correctAnswer
                      .trim()
                      .toUpperCase();

              final correctAnswerText =
                  _getOptionText(
                question,
                correctAnswer,
              );

              return _QuestionAnswerCard(
                question: question,
                correctAnswerText:
                    correctAnswerText,
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildError() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.error_outline_rounded,
              size: 60,
              color: Colors.red.shade400,
            ),

            const SizedBox(height: 16),

            const Text(
              'Unable to load answers',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),

            const SizedBox(height: 8),

            Text(
              _error!,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Colors.grey.shade600,
              ),
            ),

            const SizedBox(height: 20),

            ElevatedButton.icon(
              onPressed: () {
                setState(() {
                  _isLoading = true;
                  _error = null;
                });

                _loadQuestions();
              },
              icon: const Icon(
                Icons.refresh_rounded,
              ),
              label: const Text('Retry'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPaperHeader() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(
        20,
        18,
        20,
        18,
      ),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border(
          bottom: BorderSide(
            color: Colors.grey.shade200,
          ),
        ),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(11),
            decoration: BoxDecoration(
              color: const Color(0xFF4F46E5)
                  .withValues(alpha: 0.1),
              borderRadius:
                  BorderRadius.circular(12),
            ),
            child: const Icon(
              Icons.menu_book_rounded,
              color: Color(0xFF4F46E5),
              size: 25,
            ),
          ),

          const SizedBox(width: 12),

          Expanded(
            child: Column(
              crossAxisAlignment:
                  CrossAxisAlignment.start,
              children: [
                Text(
                  widget.paperTitle,
                  maxLines: 2,
                  overflow:
                      TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF1E1B4B),
                  ),
                ),

                const SizedBox(height: 4),

                Text(
                  '${_questions.length} Questions',
                  style: TextStyle(
                    fontSize: 13,
                    color: Colors.grey.shade600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _QuestionAnswerCard
    extends StatelessWidget {
  final ExamQuestionForExamModel question;
  final String correctAnswerText;

  const _QuestionAnswerCard({
    required this.question,
    required this.correctAnswerText,
  });

  @override
  Widget build(BuildContext context) {
    final correctAnswer =
        question.correctAnswer
            .trim()
            .toUpperCase();

    return Container(
      margin: const EdgeInsets.only(
        bottom: 16,
      ),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius:
            BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color:
                Colors.black.withValues(alpha: 0.04),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment:
            CrossAxisAlignment.start,
        children: [
          // Question number
          Row(
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFF4F46E5)
                      .withValues(alpha: 0.1),
                  borderRadius:
                      BorderRadius.circular(8),
                ),
                child: Text(
                  'Question ${question.questionNo}',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF4F46E5),
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 14),

          // Question
          Text(
            question.question,
            style: const TextStyle(
              fontSize: 16,
              height: 1.5,
              fontWeight: FontWeight.w600,
              color: Color(0xFF1E1B4B),
            ),
          ),

          const SizedBox(height: 16),

          // Options
          _OptionTile(
            label: 'A',
            text: question.optionA,
            isCorrect: correctAnswer == 'A',
          ),

          _OptionTile(
            label: 'B',
            text: question.optionB,
            isCorrect: correctAnswer == 'B',
          ),

          _OptionTile(
            label: 'C',
            text: question.optionC,
            isCorrect: correctAnswer == 'C',
          ),

          _OptionTile(
            label: 'D',
            text: question.optionD,
            isCorrect: correctAnswer == 'D',
          ),

          const SizedBox(height: 14),

          // Correct Answer
          _buildCorrectAnswer(),

          // Explanation
          if (question.explanation != null &&
              question.explanation!
                  .trim()
                  .isNotEmpty)
            _buildExplanation(),
        ],
      ),
    );
  }

  Widget _buildCorrectAnswer() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFF16A34A)
            .withValues(alpha: 0.08),
        borderRadius:
            BorderRadius.circular(12),
        border: Border.all(
          color: const Color(0xFF16A34A)
              .withValues(alpha: 0.2),
        ),
      ),
      child: Row(
        crossAxisAlignment:
            CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.check_circle_rounded,
            color: Color(0xFF16A34A),
            size: 22,
          ),

          const SizedBox(width: 10),

          Expanded(
            child: RichText(
              text: TextSpan(
                style: const TextStyle(
                  color: Color(0xFF166534),
                  fontSize: 14,
                ),
                children: [
                  const TextSpan(
                    text:
                        'Correct Answer\n',
                    style: TextStyle(
                      fontWeight:
                          FontWeight.bold,
                    ),
                  ),

                  TextSpan(
                    text:
                        '${question.correctAnswer}. '
                        '$correctAnswerText',
                    style: const TextStyle(
                      fontWeight:
                          FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildExplanation() {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(
        top: 12,
      ),
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: const Color(0xFF4F46E5)
            .withValues(alpha: 0.06),
        borderRadius:
            BorderRadius.circular(12),
        border: Border.all(
          color: const Color(0xFF4F46E5)
              .withValues(alpha: 0.12),
        ),
      ),
      child: Column(
        crossAxisAlignment:
            CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(
                Icons.lightbulb_rounded,
                color: Color(0xFF4F46E5),
                size: 20,
              ),

              SizedBox(width: 8),

              Text(
                'Explanation',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF4F46E5),
                ),
              ),
            ],
          ),

          const SizedBox(height: 9),

          Text(
            question.explanation!,
            style: TextStyle(
              fontSize: 14,
              height: 1.55,
              color: Colors.grey.shade800,
            ),
          ),
        ],
      ),
    );
  }
}

class _OptionTile extends StatelessWidget {
  final String label;
  final String text;
  final bool isCorrect;

  const _OptionTile({
    required this.label,
    required this.text,
    required this.isCorrect,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(
        bottom: 8,
      ),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isCorrect
            ? const Color(0xFF16A34A)
                .withValues(alpha: 0.08)
            : Colors.grey.shade50,
        borderRadius:
            BorderRadius.circular(11),
        border: Border.all(
          color: isCorrect
              ? const Color(0xFF16A34A)
                  .withValues(alpha: 0.4)
              : Colors.grey.shade200,
        ),
      ),
      child: Row(
        crossAxisAlignment:
            CrossAxisAlignment.start,
        children: [
          Container(
            width: 29,
            height: 29,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: isCorrect
                  ? const Color(0xFF16A34A)
                  : Colors.white,
              border: Border.all(
                color: isCorrect
                    ? const Color(0xFF16A34A)
                    : Colors.grey.shade300,
              ),
            ),
            child: Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.bold,
                color: isCorrect
                    ? Colors.white
                    : Colors.grey.shade700,
              ),
            ),
          ),

          const SizedBox(width: 10),

          Expanded(
            child: Text(
              text,
              style: TextStyle(
                fontSize: 14,
                height: 1.4,
                fontWeight: isCorrect
                    ? FontWeight.w600
                    : FontWeight.normal,
                color: isCorrect
                    ? const Color(0xFF166534)
                    : Colors.grey.shade800,
              ),
            ),
          ),

          if (isCorrect)
            const Padding(
              padding:
                  EdgeInsets.only(left: 8),
              child: Icon(
                Icons.check_circle_rounded,
                color: Color(0xFF16A34A),
                size: 20,
              ),
            ),
        ],
      ),
    );
  }
}