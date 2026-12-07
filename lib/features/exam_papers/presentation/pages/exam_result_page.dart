import 'package:flutter/material.dart';
import 'exam_answers_page.dart'; // Make sure this path matches your project structure

class ExamResultPage extends StatelessWidget {
  final String paperId;
  final String paperTitle;
  final Map<String, dynamic> result;

  const ExamResultPage({
    super.key,
    required this.paperId,
    required this.paperTitle,
    required this.result,
  });

  @override
  Widget build(BuildContext context) {
    final int score = result['score'] ?? 0;
    final int totalQuestions = result['totalQuestions'] ?? 0;
    final int correctAnswers = result['correctAnswers'] ?? 0;
    final int wrongAnswers = result['wrongAnswers'] ?? 0;
    final int unanswered = result['unanswered'] ?? 0;
    final double percentage = (result['percentage'] ?? 0).toDouble();

    // ✅ Determine performance level
    final performance = _getPerformance(percentage);

    return Scaffold(
      backgroundColor: Colors.grey.shade50,
      appBar: AppBar(
        title: const Text(
          'Exam Result',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            color: Color(0xFF1E1B4B),
          ),
        ),
        centerTitle: true,
        backgroundColor: Colors.white,
        elevation: 0,
        automaticallyImplyLeading: false,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Color(0xFF1E1B4B)),
          onPressed: () {
            Navigator.pop(context);
          },
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            children: [
              const SizedBox(height: 10),

              // ✅ Animated Score Circle
              _buildScoreCircle(
                percentage: percentage,
                score: score,
                totalQuestions: totalQuestions,
                performance: performance,
              ),

              const SizedBox(height: 24),

              // ✅ Performance Message
              _buildPerformanceMessage(performance),

              const SizedBox(height: 24),

              // ✅ Statistics Grid
              _buildStatisticsGrid(
                correctAnswers: correctAnswers,
                wrongAnswers: wrongAnswers,
                unanswered: unanswered,
                totalQuestions: totalQuestions,
              ),

              const SizedBox(height: 30),

              // ✅ Action Buttons
              _buildActionButtons(context),

              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }

  // ✅ Score Circle Widget
  Widget _buildScoreCircle({
    required double percentage,
    required int score,
    required int totalQuestions,
    required _PerformanceData performance,
  }) {
    return Stack(
      alignment: Alignment.center,
      children: [
        // Shadow
        Container(
          width: 180,
          height: 180,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(
                color: performance.color.withValues(alpha: 0.3),
                blurRadius: 30,
                spreadRadius: 5,
              ),
            ],
          ),
        ),
        // Circular Progress
        SizedBox(
          width: 180,
          height: 180,
          child: CircularProgressIndicator(
            value: percentage / 100,
            strokeWidth: 12,
            backgroundColor: Colors.grey.shade100,
            valueColor: AlwaysStoppedAnimation<Color>(performance.color),
          ),
        ),
        // Center Content
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '${percentage.round()}%',
              style: TextStyle(
                fontSize: 40,
                fontWeight: FontWeight.bold,
                color: performance.color,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              '$score / $totalQuestions',
              style: TextStyle(
                fontSize: 16,
                color: Colors.grey.shade600,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ],
    );
  }

  // ✅ Performance Message Widget
  Widget _buildPerformanceMessage(_PerformanceData performance) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            performance.color.withValues(alpha: 0.1),
            performance.color.withValues(alpha: 0.05),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: performance.color.withValues(alpha: 0.2), width: 1),
      ),
      child: Row(
        children: [
          Text(
            performance.icon,
            style: const TextStyle(fontSize: 24, height: 1.0),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              performance.message,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: performance.color,
              ),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }

  // ✅ Statistics Grid
  Widget _buildStatisticsGrid({
    required int correctAnswers,
    required int wrongAnswers,
    required int unanswered,
    required int totalQuestions,
  }) {
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: _StatCard(
                icon: Icons.check_circle_rounded,
                title: 'Correct',
                value: correctAnswers.toString(),
                color: const Color(0xFF16A34A),
                bgColor: const Color(0xFF16A34A).withValues(alpha: 0.1),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _StatCard(
                icon: Icons.cancel_rounded,
                title: 'Wrong',
                value: wrongAnswers.toString(),
                color: const Color(0xFFDC2626),
                bgColor: const Color(0xFFDC2626).withValues(alpha: 0.1),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _StatCard(
                icon: Icons.remove_circle_rounded,
                title: 'Unanswered',
                value: unanswered.toString(),
                color: Colors.grey.shade600,
                bgColor: Colors.grey.shade100,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _StatCard(
                icon: Icons.quiz_rounded,
                title: 'Total Questions',
                value: totalQuestions.toString(),
                color: const Color(0xFF4F46E5),
                bgColor: const Color(0xFF4F46E5).withValues(alpha: 0.1),
              ),
            ),
          ],
        ),
      ],
    );
  }

  // ✅ Action Buttons - UPDATED with View Answers button
  Widget _buildActionButtons(BuildContext context) {
    return Column(
      children: [
        // ==============================
        // VIEW ANSWERS & EXPLANATIONS
        // ==============================
        SizedBox(
          width: double.infinity,
          height: 52,
          child: ElevatedButton.icon(
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => ExamAnswersPage(
                    paperId: paperId,
                    paperTitle: paperTitle,
                  ),
                ),
              );
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF7C3AED),
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            icon: const Icon(
              Icons.visibility_rounded,
              size: 20,
            ),
            label: const Text(
              'View Answers & Explanations',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),

        const SizedBox(height: 12),

        // ==============================
        // BACK TO DASHBOARD
        // ==============================
        SizedBox(
          width: double.infinity,
          height: 52,
          child: ElevatedButton.icon(
            onPressed: () {
              Navigator.of(context).popUntil(
                (route) => route.isFirst,
              );
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF4F46E5),
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            icon: const Icon(
              Icons.dashboard_rounded,
              size: 20,
            ),
            label: const Text(
              'Back to Dashboard',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),

        const SizedBox(height: 12),

        // ==============================
        // BACK TO EXAM PAPERS
        // ==============================
        SizedBox(
          width: double.infinity,
          height: 52,
          child: OutlinedButton.icon(
            onPressed: () {
              Navigator.pop(context);
            },
            style: OutlinedButton.styleFrom(
              foregroundColor: const Color(0xFF4F46E5),
              side: const BorderSide(
                color: Color(0xFF4F46E5),
                width: 1.5,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            icon: const Icon(
              Icons.arrow_back_rounded,
              size: 20,
            ),
            label: const Text(
              'Back to Exam Papers',
              style: TextStyle(
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
      ],
    );
  }

  // ✅ Performance helper
  _PerformanceData _getPerformance(double percentage) {
    if (percentage >= 90) {
      return _PerformanceData(
        icon: '🌟',
        message: 'Outstanding! Excellent work!',
        color: const Color(0xFF7C3AED),
      );
    } else if (percentage >= 80) {
      return _PerformanceData(
        icon: '🏆',
        message: 'Excellent! Keep it up!',
        color: const Color(0xFF059669),
      );
    } else if (percentage >= 70) {
      return _PerformanceData(
        icon: '👏',
        message: 'Good Job! Well done!',
        color: const Color(0xFFD97706),
      );
    } else if (percentage >= 60) {
      return _PerformanceData(
        icon: '💪',
        message: 'Nice Effort! Keep Going!',
        color: const Color(0xFF2563EB),
      );
    } else if (percentage >= 50) {
      return _PerformanceData(
        icon: '📚',
        message: 'Keep Practicing! You\'ll improve!',
        color: const Color(0xFF7C3AED),
      );
    } else if (percentage >= 40) {
      return _PerformanceData(
        icon: '📖',
        message: 'Review and Try Again!',
        color: const Color(0xFFD97706),
      );
    } else {
      return _PerformanceData(
        icon: '💡',
        message: 'Don\'t give up! Practice more!',
        color: const Color(0xFFDC2626),
      );
    }
  }
}

// ✅ Performance Data Model
class _PerformanceData {
  final String icon;
  final String message;
  final Color color;

  _PerformanceData({
    required this.icon,
    required this.message,
    required this.color,
  });
}

// ✅ Stat Card Widget
class _StatCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String value;
  final Color color;
  final Color bgColor;

  const _StatCard({
    required this.icon,
    required this.title,
    required this.value,
    required this.color,
    required this.bgColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: bgColor,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: color, size: 24),
          ),
          const SizedBox(height: 8),
          Text(
            value,
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
          Text(
            title,
            style: TextStyle(
              fontSize: 11,
              color: Colors.grey.shade600,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}