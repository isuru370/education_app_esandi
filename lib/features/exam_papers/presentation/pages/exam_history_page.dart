import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../data/datasources/exam_attempt_remote_datasource.dart';
import '../../data/datasources/exam_paper_remote_datasource.dart';
import '../../data/model/exam_attempt_model.dart';
import '../../data/model/exam_paper_model.dart';
import '../pages/exam_page.dart';
import '../pages/exam_result_page.dart';

class ExamHistoryPage extends StatefulWidget {
  const ExamHistoryPage({super.key});

  @override
  State<ExamHistoryPage> createState() => _ExamHistoryPageState();
}

class _ExamHistoryPageState extends State<ExamHistoryPage> {
  final ExamAttemptRemoteDatasource _attemptDatasource =
      ExamAttemptRemoteDatasource();
  final ExamPaperRemoteDatasource _paperDatasource =
      ExamPaperRemoteDatasource();

  List<ExamAttemptModel> _attempts = [];
  Map<String, String> _paperTitles = {};
  Map<String, ExamPaperModel> _papers = {};

  bool _isLoading = true;
  bool _isLoadingResults = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadHistory();
  }

  Future<void> _loadHistory() async {
    try {
      final user = FirebaseAuth.instance.currentUser;

      if (user == null) {
        setState(() {
          _isLoading = false;
          _error = 'Please login to view exam history.';
        });
        return;
      }

      // M12: show in-progress attempts (with Continue) as well as
      // completed ones. Both queries run in parallel.
      final results = await Future.wait([
        _attemptDatasource.getUserActiveAttempts(user.uid),
        _attemptDatasource.getUserCompletedAttempts(user.uid),
      ]);
      final active = results[0]..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
      final completed = results[1]..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
      final attempts = [...active, ...completed];

      // Load all papers at once (Firestore "whereIn" takes max 30 ids).
      final paperIds = attempts.map((a) => a.paperId).toSet().toList();
      final papers = <String, ExamPaperModel>{};
      for (var i = 0; i < paperIds.length; i += 30) {
        final chunk = paperIds.sublist(
          i,
          i + 30 > paperIds.length ? paperIds.length : i + 30,
        );
        try {
          for (final paper in await _paperDatasource.getPapersByIds(chunk)) {
            papers[paper.id] = paper;
          }
        } catch (e) {
          debugPrint('⚠️ Could not load some papers: $e');
        }
      }
      final titles = <String, String>{
        for (final id in paperIds) id: papers[id]?.title ?? 'Unknown Paper',
      };

      if (!mounted) return;

      setState(() {
        _attempts = attempts;
        _paperTitles = titles;
        _papers = papers;
        _error = null;
        _isLoading = false;
      });
    } catch (e) {
      debugPrint('❌ Failed to load exam history: $e');

      if (!mounted) return;

      setState(() {
        _isLoading = false;
        _error = 'Failed to load exam history.';
      });
    }
  }

  Future<void> _viewResult(ExamAttemptModel attempt) async {
    setState(() {
      _isLoadingResults = true;
    });

    try {
      // ✅ Get result data by attemptId
      final resultData = await _attemptDatasource.getResultByAttemptId(
        attempt.id,
      );

      if (!mounted) return;

      if (resultData == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Result data not found.'),
            backgroundColor: Colors.red,
          ),
        );
        setState(() {
          _isLoadingResults = false;
        });
        return;
      }

      final paperTitle = _paperTitles[attempt.paperId] ?? 'Exam Paper';

      // ✅ Navigate to ExamResultPage
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => ExamResultPage(
            paperId: attempt.paperId,
            paperTitle: paperTitle,
            result: resultData,
          ),
        ),
      ).then((_) {
        setState(() {
          _isLoadingResults = false;
        });
      });
    } catch (e) {
      debugPrint('❌ Error loading result: $e');

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Failed to load result.'),
          backgroundColor: Colors.red,
        ),
      );

      setState(() {
        _isLoadingResults = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey.shade50,
      appBar: AppBar(
        title: const Text(
          'Exam History',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            color: Color(0xFF1E1B4B),
          ),
        ),
        centerTitle: true,
        backgroundColor: Colors.white,
        elevation: 0,
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(height: 1, color: Colors.grey.shade200),
        ),
      ),
      body: _isLoadingResults
          ? const Center(child: CircularProgressIndicator())
          : _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_isLoading) {
      return const Center(
        child: CircularProgressIndicator(color: Color(0xFF4F46E5)),
      );
    }

    if (_error != null) {
      return _ErrorView(message: _error!, onRetry: _loadHistory);
    }

    if (_attempts.isEmpty) {
      return const _EmptyHistoryView();
    }

    return RefreshIndicator(
      onRefresh: _loadHistory,
      color: const Color(0xFF4F46E5),
      child: ListView.separated(
        padding: const EdgeInsets.all(16),
        itemCount: _attempts.length,
        separatorBuilder: (_, __) => const SizedBox(height: 12),
        itemBuilder: (context, index) {
          final attempt = _attempts[index];
          final paperTitle = _paperTitles[attempt.paperId] ?? 'Unknown Paper';

          final paper = _papers[attempt.paperId];

          return _HistoryCard(
            attempt: attempt,
            paperTitle: paperTitle,
            onViewResult: () => _viewResult(attempt),
            onContinue: paper == null
                ? null
                : () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => ExamPage(paper: paper)),
                    ).then((_) => _loadHistory());
                  },
          );
        },
      ),
    );
  }
}

// ============================================================
// History Card - Redesigned
// ============================================================
class _HistoryCard extends StatelessWidget {
  final ExamAttemptModel attempt;
  final String paperTitle;
  final VoidCallback onViewResult;
  final VoidCallback? onContinue;

  const _HistoryCard({
    required this.attempt,
    required this.paperTitle,
    required this.onViewResult,
    this.onContinue,
  });

  bool get _inProgress => attempt.status == 'in_progress';

  @override
  Widget build(BuildContext context) {
    final date = _formatDate(attempt.startedAt);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.grey.withValues(alpha: 0.06),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ✅ Header Row
          Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF4F46E5), Color(0xFF7C3AED)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Center(
                  child: Icon(
                    Icons.assignment_turned_in_rounded,
                    color: Colors.white,
                    size: 24,
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      paperTitle,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF1E1B4B),
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      date,
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey.shade600,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: (_inProgress
                          ? const Color(0xFFD97706)
                          : const Color(0xFF059669))
                      .withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      _inProgress
                          ? Icons.timelapse_rounded
                          : Icons.check_circle_rounded,
                      size: 12,
                      color: _inProgress
                          ? const Color(0xFFD97706)
                          : const Color(0xFF059669),
                    ),
                    const SizedBox(width: 4),
                    Text(
                      _inProgress ? 'In Progress' : 'Completed',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                        color: _inProgress
                            ? const Color(0xFFD97706)
                            : const Color(0xFF059669),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 14),

          // ✅ Stats Row
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.grey.shade50,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                Expanded(
                  child: _HistoryInfo(
                    title: _inProgress ? 'Started' : 'Completed',
                    value: _formatTime(
                      _inProgress ? attempt.startedAt : attempt.updatedAt,
                    ),
                    icon: Icons.calendar_today_rounded,
                  ),
                ),
                Container(width: 1, height: 32, color: Colors.grey.shade200),
                Expanded(
                  child: _HistoryInfo(
                    title: _inProgress ? 'Question' : 'Date',
                    value: _inProgress
                        ? '${attempt.currentQuestionIndex + 1}'
                        : '${attempt.updatedAt.day}/${attempt.updatedAt.month}/${attempt.updatedAt.year}',
                    icon: _inProgress
                        ? Icons.format_list_numbered_rounded
                        : Icons.event_rounded,
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 14),

          // ✅ View Result Button
          SizedBox(
            width: double.infinity,
            height: 46,
            child: ElevatedButton.icon(
              onPressed: _inProgress ? onContinue : onViewResult,
              style: ElevatedButton.styleFrom(
                backgroundColor: _inProgress
                    ? const Color(0xFFD97706)
                    : const Color(0xFF4F46E5),
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              icon: Icon(
                _inProgress
                    ? Icons.play_arrow_rounded
                    : Icons.analytics_rounded,
                size: 20,
              ),
              label: Text(
                _inProgress ? 'Continue Exam' : 'View Result',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _formatDate(DateTime date) {
    final now = DateTime.now();
    final difference = now.difference(date);

    if (difference.inDays == 0) {
      return 'Today';
    } else if (difference.inDays == 1) {
      return 'Yesterday';
    } else if (difference.inDays < 7) {
      return '${difference.inDays} days ago';
    } else {
      return '${date.day}/${date.month}/${date.year}';
    }
  }

  String _formatTime(DateTime date) {
    final hour = date.hour.toString().padLeft(2, '0');
    final minute = date.minute.toString().padLeft(2, '0');
    return '$hour:$minute';
  }
}

// ============================================================
// History Info Widget
// ============================================================
class _HistoryInfo extends StatelessWidget {
  final String title;
  final String value;
  final IconData icon;

  const _HistoryInfo({
    required this.title,
    required this.value,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: const Color(0xFF4F46E5).withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(icon, size: 16, color: const Color(0xFF4F46E5)),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  fontSize: 10,
                  color: Colors.grey.shade600,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                value,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF1E1B4B),
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// ============================================================
// Empty History View
// ============================================================
class _EmptyHistoryView extends StatelessWidget {
  const _EmptyHistoryView();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 120,
              height: 120,
              decoration: BoxDecoration(
                color: const Color(0xFF4F46E5).withValues(alpha: 0.05),
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.history_rounded,
                size: 60,
                color: Colors.grey.shade300,
              ),
            ),
            const SizedBox(height: 20),
            const Text(
              'No Exam History',
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.bold,
                color: Color(0xFF1E1B4B),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Complete your first exam to see\nhistory here.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 14,
                color: Colors.grey.shade600,
                height: 1.5,
              ),
            ),
            const SizedBox(height: 24),
            ElevatedButton.icon(
              onPressed: () {
                Navigator.pop(context);
              },
              icon: const Icon(Icons.arrow_back_rounded),
              label: const Text('Back to Dashboard'),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF4F46E5),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ============================================================
// Error View
// ============================================================
class _ErrorView extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;

  const _ErrorView({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Colors.red.withValues(alpha: 0.05),
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.error_outline_rounded,
                size: 60,
                color: Colors.red.shade300,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Something went wrong',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: Colors.grey.shade800,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 14, color: Colors.grey.shade600),
            ),
            const SizedBox(height: 20),
            ElevatedButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Try Again'),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF4F46E5),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
