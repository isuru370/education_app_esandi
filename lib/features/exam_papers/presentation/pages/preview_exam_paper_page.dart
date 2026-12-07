import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../../../core/error/error_messages.dart';
import '../../data/datasources/exam_paper_remote_datasource.dart';
import '../../data/model/exam_paper_model.dart';
import '../../data/model/exam_question_model.dart';

class ExamQuestionsPreviewPage extends StatefulWidget {
  final String title;
  final String subject;
  final String grade;
  final int year;
  final int durationMinutes;
  final String category;
  final bool isPremium;
  final String fileName;
  final List<ExamQuestionModel> questions;

  const ExamQuestionsPreviewPage({
    super.key,
    required this.title,
    required this.subject,
    required this.grade,
    required this.year,
    required this.durationMinutes,
    required this.category,
    required this.isPremium,
    required this.fileName,
    required this.questions,
  });

  @override
  State<ExamQuestionsPreviewPage> createState() =>
      _ExamQuestionsPreviewPageState();
}

class _ExamQuestionsPreviewPageState extends State<ExamQuestionsPreviewPage> {
  final ExamPaperRemoteDatasource _datasource = ExamPaperRemoteDatasource();

  bool _isUploading = false;

  Future<void> _uploadPaper() async {
    if (_isUploading) return;

    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      _showError('Please login again.');
      return;
    }

    setState(() {
      _isUploading = true;
    });

    try {
      final paperId = DateTime.now().millisecondsSinceEpoch.toString();

      final paper = ExamPaperModel(
        id: paperId,
        title: widget.title,
        subject: widget.subject,
        grade: widget.grade,
        year: widget.year,
        durationMinutes: widget.durationMinutes,
        totalQuestions: widget.questions.length,
        createdBy: user.uid,
        status: 'published',
        createdAt: DateTime.now(),
        category: widget.category,
        isPremium: widget.isPremium,
      );

      await _datasource.uploadExamPaper(
        paper: paper,
        questions: widget.questions,
      );

      if (!mounted) return;

      setState(() {
        _isUploading = false;
      });

      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (context) {
          return AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
            ),
            title: Row(
              children: const [
                Icon(Icons.check_circle, color: Colors.green, size: 32),
                SizedBox(width: 12),
                Text('Upload Successful'),
              ],
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.title,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  '${widget.questions.length} questions uploaded successfully.',
                  style: TextStyle(color: Colors.grey.shade600),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () {
                  Navigator.of(context).pop();
                },
                style: TextButton.styleFrom(
                  foregroundColor: const Color(0xFF4F46E5),
                ),
                child: const Text('OK'),
              ),
            ],
          );
        },
      );

      if (!mounted) return;

      Navigator.of(context).pop();
      Navigator.of(context).pop();
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _isUploading = false;
      });

      _showError(
        'Failed to upload exam paper. ${friendlyErrorMessage(e)}',
      );
    }
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Colors.red,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey.shade50,
      appBar: AppBar(
        title: const Text(
          'Preview Questions',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        backgroundColor: Colors.white,
        elevation: 0,
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(height: 1, color: Colors.grey.shade200),
        ),
      ),
      body: Column(
        children: [
          // ✅ Paper Summary with better design
          _PaperSummary(
            title: widget.title,
            subject: widget.subject,
            grade: widget.grade,
            year: widget.year,
            durationMinutes: widget.durationMinutes,
            fileName: widget.fileName,
            questionCount: widget.questions.length,
          ),

          const Divider(height: 1, color: Colors.grey),

          // ✅ Question count header
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            color: Colors.white,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Icon(Icons.quiz_rounded, color: const Color(0xFF4F46E5)),
                    const SizedBox(width: 8),
                    Text(
                      'Questions',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: Colors.grey.shade700,
                      ),
                    ),
                  ],
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFF4F46E5).withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    '${widget.questions.length}',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: const Color(0xFF4F46E5),
                    ),
                  ),
                ),
              ],
            ),
          ),

          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: widget.questions.length,
              itemBuilder: (context, index) {
                return _QuestionCard(
                  question: widget.questions[index],
                  index: index,
                );
              },
            ),
          ),

          // ✅ Upload Button with better design
          SafeArea(
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.05),
                    blurRadius: 10,
                    offset: const Offset(0, -4),
                  ),
                ],
              ),
              child: Row(
                children: [
                  Expanded(
                    flex: 2,
                    child: ElevatedButton.icon(
                      onPressed: _isUploading ? null : _uploadPaper,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF4F46E5),
                        foregroundColor: Colors.white,
                        minimumSize: const Size.fromHeight(52),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                        elevation: 0,
                      ),
                      icon: _isUploading
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.cloud_upload_rounded, size: 22),
                      label: _isUploading
                          ? const Text('Uploading...')
                          : const Text(
                              'Confirm & Upload',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _isUploading
                          ? null
                          : () {
                              Navigator.pop(context);
                            },
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.grey.shade600,
                        minimumSize: const Size.fromHeight(52),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                        side: BorderSide(color: Colors.grey.shade300),
                      ),
                      icon: const Icon(Icons.arrow_back_rounded, size: 20),
                      label: const Text('Back'),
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
}

// ============================================================
// Paper Summary - Redesigned
// ============================================================
class _PaperSummary extends StatelessWidget {
  final String title;
  final String subject;
  final String grade;
  final int year;
  final int durationMinutes;
  final String fileName;
  final int questionCount;

  const _PaperSummary({
    required this.title,
    required this.subject,
    required this.grade,
    required this.year,
    required this.durationMinutes,
    required this.fileName,
    required this.questionCount,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      color: Colors.white,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: const Color(0xFF4F46E5).withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.description_rounded,
                  color: Color(0xFF4F46E5),
                  size: 24,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF1E1B4B),
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),

          const SizedBox(height: 14),

          // ✅ Info chips in grid layout
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _InfoChip(
                icon: Icons.book_rounded,
                text: subject,
                color: const Color(0xFF4F46E5),
              ),
              _InfoChip(
                icon: Icons.school_rounded,
                text: grade,
                color: const Color(0xFF059669),
              ),
              _InfoChip(
                icon: Icons.calendar_today_rounded,
                text: year.toString(),
                color: const Color(0xFFD97706),
              ),
              _InfoChip(
                icon: Icons.timer_rounded,
                text: '$durationMinutes min',
                color: const Color(0xFFDC2626),
              ),
              _InfoChip(
                icon: Icons.quiz_rounded,
                text: '$questionCount questions',
                color: const Color(0xFF7C3AED),
              ),
            ],
          ),

          const SizedBox(height: 10),

          // ✅ File name with icon
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: Colors.grey.shade50,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: Colors.grey.shade200),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.attach_file_rounded,
                  size: 16,
                  color: Colors.grey.shade600,
                ),
                const SizedBox(width: 6),
                Text(
                  fileName,
                  style: TextStyle(
                    fontSize: 12,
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

// ============================================================
// Info Chip - Redesigned
// ============================================================
class _InfoChip extends StatelessWidget {
  final IconData icon;
  final String text;
  final Color color;

  const _InfoChip({
    required this.icon,
    required this.text,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.2)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 6),
          Text(
            text,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

// ============================================================
// Question Card - Redesigned
// ============================================================
class _QuestionCard extends StatelessWidget {
  final ExamQuestionModel question;
  final int index;

  const _QuestionCard({
    required this.question,
    required this.index,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.grey.withValues(alpha: 0.06),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ✅ Question header
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: const Color(0xFF4F46E5).withValues(alpha: 0.05),
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(16),
                topRight: Radius.circular(16),
              ),
            ),
            child: Row(
              children: [
                Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    color: const Color(0xFF4F46E5),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Center(
                    child: Text(
                      '${index + 1}',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    question.question,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w500,
                      color: Color(0xFF1E1B4B),
                      height: 1.4,
                    ),
                  ),
                ),
              ],
            ),
          ),

          // ✅ Options
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                _Option(
                  label: 'A',
                  value: question.optionA,
                  correct: question.correctAnswer == 'A',
                ),
                const SizedBox(height: 8),
                _Option(
                  label: 'B',
                  value: question.optionB,
                  correct: question.correctAnswer == 'B',
                ),
                const SizedBox(height: 8),
                _Option(
                  label: 'C',
                  value: question.optionC,
                  correct: question.correctAnswer == 'C',
                ),
                const SizedBox(height: 8),
                _Option(
                  label: 'D',
                  value: question.optionD,
                  correct: question.correctAnswer == 'D',
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ============================================================
// Option - Redesigned
// ============================================================
class _Option extends StatelessWidget {
  final String label;
  final String value;
  final bool correct;

  const _Option({
    required this.label,
    required this.value,
    required this.correct,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: correct ? const Color(0xFF059669) : Colors.grey.shade200,
          width: correct ? 1.5 : 1,
        ),
        color: correct ? const Color(0xFF059669).withValues(alpha: 0.05) : null,
      ),
      child: Row(
        children: [
          Container(
            width: 24,
            height: 24,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: correct
                  ? const Color(0xFF059669)
                  : Colors.grey.shade100,
            ),
            child: Center(
              child: Text(
                label,
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 12,
                  color: correct ? Colors.white : Colors.grey.shade600,
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              value,
              style: TextStyle(
                fontSize: 14,
                color: correct ? const Color(0xFF059669) : Colors.grey.shade800,
              ),
            ),
          ),
          if (correct)
            const Icon(
              Icons.check_circle_rounded,
              color: Color(0xFF059669),
              size: 20,
            ),
        ],
      ),
    );
  }
}