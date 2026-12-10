import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/error/error_messages.dart';
import '../../../../core/routes/app_routes.dart';
import '../../../../core/services/auth_session.dart';

import '../../data/datasources/exam_attempt_remote_datasource.dart';
import '../../data/datasources/bookmark_remote_datasource.dart';
import '../../data/datasources/exam_paper_remote_datasource.dart';
import '../../data/model/exam_attempt_model.dart';
import '../../data/model/exam_paper_model.dart';
import 'exam_page.dart';
import 'exam_result_page.dart';

class ExamPapersPage extends StatefulWidget {
  /// When set (from a dashboard category tile) only papers of this
  /// category are shown (H6).
  final String? category;

  /// When set (from "Recent Papers") only this paper is shown (M1).
  final String? paperId;

  /// Bookmarks page: only the user's bookmarked papers.
  final bool bookmarkedOnly;

  const ExamPapersPage({
    super.key,
    this.category,
    this.paperId,
    this.bookmarkedOnly = false,
  });

  @override
  State<ExamPapersPage> createState() => _ExamPapersPageState();
}

class _ExamPapersPageState extends State<ExamPapersPage> {
  final ExamPaperRemoteDatasource _datasource = ExamPaperRemoteDatasource();
  final BookmarkRemoteDatasource _bookmarkDatasource =
      BookmarkRemoteDatasource();

  /// IDs of the papers this user bookmarked.
  Set<String> _bookmarkedIds = {};

  List<ExamPaperModel> _allPapers = [];
  List<ExamPaperModel> _filteredPapers = [];
  bool _isLoading = true;
  final bool _isSearching = false;

  // ✅ Filter controllers
  final TextEditingController _searchController = TextEditingController();
  String _selectedSubject = 'All';
  String _selectedGrade = 'All';
  int? _selectedYear;

  // ✅ Filter options
  List<String> _subjects = ['All'];
  List<String> _grades = ['All'];
  List<int> _years = [];

  @override
  void initState() {
    super.initState();
    _loadPapers();
    _searchController.addListener(_onSearchChanged);
  }

  @override
  void dispose() {
    _searchController.removeListener(_onSearchChanged);
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _toggleBookmark(ExamPaperModel paper) async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;

    final wasBookmarked = _bookmarkedIds.contains(paper.id);

    // Update the screen first, then save.
    setState(() {
      if (wasBookmarked) {
        _bookmarkedIds.remove(paper.id);
        if (widget.bookmarkedOnly) {
          _allPapers.removeWhere((p) => p.id == paper.id);
          _filteredPapers.removeWhere((p) => p.id == paper.id);
        }
      } else {
        _bookmarkedIds.add(paper.id);
      }
    });

    try {
      if (wasBookmarked) {
        await _bookmarkDatasource.removeBookmark(uid, paper.id);
      } else {
        await _bookmarkDatasource.addBookmark(uid, paper);
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            wasBookmarked ? 'Removed from bookmarks' : 'Added to bookmarks',
          ),
          duration: const Duration(seconds: 1),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      // Undo on failure.
      setState(() {
        if (wasBookmarked) {
          _bookmarkedIds.add(paper.id);
        } else {
          _bookmarkedIds.remove(paper.id);
        }
      });
      _showError(friendlyErrorMessage(e));
      if (widget.bookmarkedOnly) _loadPapers();
    }
  }

  Future<void> _loadPapers() async {
    setState(() {
      _isLoading = true;
    });

    try {
      final uid = FirebaseAuth.instance.currentUser?.uid;
      final results = await Future.wait([
        _datasource.getPublishedExamPapers(),
        uid == null
            ? Future.value(<String>{})
            : _bookmarkDatasource
                  .getBookmarkedIds(uid)
                  .catchError((_) => <String>{}),
      ]);
      final allPapers = results[0] as List<ExamPaperModel>;
      final bookmarkedIds = results[1] as Set<String>;
      final category = widget.category;
      final paperId = widget.paperId;
      final papers = allPapers.where((p) {
        if (widget.bookmarkedOnly) return bookmarkedIds.contains(p.id);
        if (paperId != null) return p.id == paperId;
        if (category != null) return p.category == category;
        return true;
      }).toList();
      _bookmarkedIds = bookmarkedIds;

      final subjects = {'All'};
      final grades = {'All'};
      final years = <int>{};

      for (final paper in papers) {
        subjects.add(paper.subject);
        grades.add(paper.grade);
        years.add(paper.year);
      }

      if (!mounted) return;
      setState(() {
        _allPapers = papers;
        _filteredPapers = papers;
        _subjects = subjects.toList()..sort();
        _grades = grades.toList()..sort();
        _years = years.toList()..sort((a, b) => b.compareTo(a));
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
      });
      _showError(friendlyErrorMessage(e));
    }
  }

  void _onSearchChanged() {
    _applyFilters();
  }

  void _applyFilters() {
    final query = _searchController.text.toLowerCase().trim();

    setState(() {
      _filteredPapers = _allPapers.where((paper) {
        final matchesSearch =
            query.isEmpty ||
            paper.title.toLowerCase().contains(query) ||
            paper.subject.toLowerCase().contains(query) ||
            paper.grade.toLowerCase().contains(query) ||
            paper.year.toString().contains(query);

        final matchesSubject =
            _selectedSubject == 'All' || paper.subject == _selectedSubject;

        final matchesGrade =
            _selectedGrade == 'All' || paper.grade == _selectedGrade;

        final matchesYear =
            _selectedYear == null || paper.year == _selectedYear;

        return matchesSearch && matchesSubject && matchesGrade && matchesYear;
      }).toList();
    });
  }

  void _clearFilters() {
    setState(() {
      _searchController.clear();
      _selectedSubject = 'All';
      _selectedGrade = 'All';
      _selectedYear = null;
      _filteredPapers = _allPapers;
    });
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: Colors.red),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey.shade50,
      appBar: AppBar(
        title: Text(
          widget.bookmarkedOnly
              ? 'Bookmarks'
              : (widget.category ?? 'Exam Papers'),
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        backgroundColor: Colors.white,
        elevation: 0,
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(height: 1, color: Colors.grey.shade200),
        ),
        // ❌ Removed filter icon button from AppBar
        actions: const [],
      ),
      body: Column(
        children: [
          // ✅ Search Bar with Filter Button
          _buildSearchBar(),

          // ✅ Active Filters
          if (_selectedSubject != 'All' ||
              _selectedGrade != 'All' ||
              _selectedYear != null)
            _buildActiveFilters(),

          // ✅ Results count
          _buildResultsCount(),

          // ✅ Papers List
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _filteredPapers.isEmpty
                ? _buildEmptySearchState()
                : RefreshIndicator(
                    onRefresh: _loadPapers,
                    child: ListView.builder(
                      padding: const EdgeInsets.all(16),
                      itemCount: _filteredPapers.length,
                      itemBuilder: (context, index) {
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: _ExamPaperCard(
                            key: ValueKey(_filteredPapers[index].id),
                            paper: _filteredPapers[index],
                            isBookmarked: _bookmarkedIds.contains(
                              _filteredPapers[index].id,
                            ),
                            onToggleBookmark: () =>
                                _toggleBookmark(_filteredPapers[index]),
                          ),
                        );
                      },
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildSearchBar() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      color: Colors.white,
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: _searchController,
              decoration: InputDecoration(
                hintText: 'Search papers by title, subject, grade...',
                prefixIcon: const Icon(Icons.search, color: Colors.grey),
                suffixIcon: _searchController.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear, size: 20),
                        onPressed: () {
                          _searchController.clear();
                        },
                      )
                    : null,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
                filled: true,
                fillColor: Colors.grey.shade50,
                contentPadding: const EdgeInsets.symmetric(vertical: 0),
                hintStyle: TextStyle(fontSize: 14, color: Colors.grey.shade400),
              ),
            ),
          ),
          const SizedBox(width: 8),
          // ✅ Filter button in search bar
          IconButton(
            onPressed: () {
              _showFilterBottomSheet();
            },
            icon: Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.grey.shade50,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                Icons.filter_list,
                color:
                    _selectedSubject != 'All' ||
                        _selectedGrade != 'All' ||
                        _selectedYear != null
                    ? const Color(0xFF4F46E5)
                    : Colors.grey,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActiveFilters() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      color: Colors.white,
      child: Row(
        children: [
          const Text(
            'Filters:',
            style: TextStyle(fontSize: 12, color: Colors.grey),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  if (_selectedSubject != 'All')
                    _FilterChip(
                      label: _selectedSubject,
                      onDelete: () {
                        setState(() {
                          _selectedSubject = 'All';
                          _applyFilters();
                        });
                      },
                    ),
                  if (_selectedGrade != 'All')
                    _FilterChip(
                      label: _selectedGrade,
                      onDelete: () {
                        setState(() {
                          _selectedGrade = 'All';
                          _applyFilters();
                        });
                      },
                    ),
                  if (_selectedYear != null)
                    _FilterChip(
                      label: _selectedYear.toString(),
                      onDelete: () {
                        setState(() {
                          _selectedYear = null;
                          _applyFilters();
                        });
                      },
                    ),
                ],
              ),
            ),
          ),
          TextButton(
            onPressed: _clearFilters,
            style: TextButton.styleFrom(
              minimumSize: const Size(40, 30),
              padding: EdgeInsets.zero,
            ),
            child: const Text('Clear All', style: TextStyle(fontSize: 12)),
          ),
        ],
      ),
    );
  }

  Widget _buildResultsCount() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      color: Colors.white,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            _filteredPapers.length == 1
                ? '1 paper found'
                : '${_filteredPapers.length} papers found',
            style: TextStyle(
              fontSize: 13,
              color: Colors.grey.shade600,
              fontWeight: FontWeight.w500,
            ),
          ),
          if (_isSearching)
            const SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
        ],
      ),
    );
  }

  Widget _buildEmptySearchState() {
    if (widget.bookmarkedOnly && _allPapers.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.bookmark_border, size: 70, color: Colors.grey.shade300),
              const SizedBox(height: 16),
              const Text(
                'No bookmarks yet',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              Text(
                'Tap the bookmark icon on a paper to save it here.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.grey.shade600),
              ),
            ],
          ),
        ),
      );
    }
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.search_off, size: 70, color: Colors.grey.shade300),
            const SizedBox(height: 16),
            const Text(
              'No papers found',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Text(
              'Try adjusting your search or filters',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.grey.shade600),
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: _clearFilters,
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF4F46E5),
                foregroundColor: Colors.white,
              ),
              child: const Text('Clear Filters'),
            ),
          ],
        ),
      ),
    );
  }

  void _showFilterBottomSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) {
        // ✅ Local variables for temp selection
        String tempSubject = _selectedSubject;
        String tempGrade = _selectedGrade;
        int? tempYear = _selectedYear;

        return StatefulBuilder(
          builder: (context, setStateBottomSheet) {
            return Container(
              padding: const EdgeInsets.all(20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Filter Papers',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      TextButton(
                        onPressed: () {
                          setStateBottomSheet(() {
                            tempSubject = 'All';
                            tempGrade = 'All';
                            tempYear = null;
                          });
                        },
                        child: const Text('Reset All'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),

                  // ✅ Subject Filter
                  _buildFilterSection(
                    title: 'Subject',
                    options: _subjects,
                    selected: tempSubject,
                    onChanged: (value) {
                      setStateBottomSheet(() {
                        tempSubject = value!;
                      });
                    },
                  ),

                  const SizedBox(height: 16),

                  // ✅ Grade Filter
                  _buildFilterSection(
                    title: 'Grade',
                    options: _grades,
                    selected: tempGrade,
                    onChanged: (value) {
                      setStateBottomSheet(() {
                        tempGrade = value!;
                      });
                    },
                  ),

                  const SizedBox(height: 16),

                  // ✅ Year Filter
                  _buildYearFilterSection(
                    title: 'Year',
                    options: _years,
                    selected: tempYear,
                    onChanged: (value) {
                      setStateBottomSheet(() {
                        tempYear = value;
                      });
                    },
                  ),

                  const SizedBox(height: 24),

                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () {
                            Navigator.pop(context);
                          },
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size.fromHeight(48),
                          ),
                          child: const Text('Cancel'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: ElevatedButton(
                          onPressed: () {
                            // ✅ Apply filters using main setState
                            setState(() {
                              _selectedSubject = tempSubject;
                              _selectedGrade = tempGrade;
                              _selectedYear = tempYear;
                              _applyFilters();
                            });
                            Navigator.pop(context);
                          },
                          style: ElevatedButton.styleFrom(
                            minimumSize: const Size.fromHeight(48),
                            backgroundColor: const Color(0xFF4F46E5),
                            foregroundColor: Colors.white,
                          ),
                          child: const Text('Apply Filters'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildFilterSection({
    required String title,
    required List<String> options,
    required String selected,
    required ValueChanged<String?> onChanged,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: options.map((option) {
            final isSelected = option == selected;
            return FilterChip(
              label: Text(option),
              selected: isSelected,
              onSelected: (_) {
                onChanged(option);
              },
              backgroundColor: Colors.grey.shade100,
              selectedColor: const Color(0xFF4F46E5).withValues(alpha: 0.1),
              checkmarkColor: const Color(0xFF4F46E5),
              labelStyle: TextStyle(
                color: isSelected
                    ? const Color(0xFF4F46E5)
                    : Colors.grey.shade700,
                fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
              ),
              side: isSelected
                  ? const BorderSide(color: Color(0xFF4F46E5), width: 1.5)
                  : null,
            );
          }).toList(),
        ),
      ],
    );
  }

  Widget _buildYearFilterSection({
    required String title,
    required List<int> options,
    required int? selected,
    required ValueChanged<int?> onChanged,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            FilterChip(
              label: const Text('All'),
              selected: selected == null,
              onSelected: (_) {
                onChanged(null);
              },
              backgroundColor: Colors.grey.shade100,
              selectedColor: const Color(0xFF4F46E5).withValues(alpha: 0.1),
              checkmarkColor: const Color(0xFF4F46E5),
              labelStyle: TextStyle(
                color: selected == null
                    ? const Color(0xFF4F46E5)
                    : Colors.grey.shade700,
                fontWeight: selected == null
                    ? FontWeight.w600
                    : FontWeight.w400,
              ),
              side: selected == null
                  ? const BorderSide(color: Color(0xFF4F46E5), width: 1.5)
                  : null,
            ),
            ...options.map((option) {
              final isSelected = selected == option;
              return FilterChip(
                label: Text(option.toString()),
                selected: isSelected,
                onSelected: (_) {
                  onChanged(option);
                },
                backgroundColor: Colors.grey.shade100,
                selectedColor: const Color(0xFF4F46E5).withValues(alpha: 0.1),
                checkmarkColor: const Color(0xFF4F46E5),
                labelStyle: TextStyle(
                  color: isSelected
                      ? const Color(0xFF4F46E5)
                      : Colors.grey.shade700,
                  fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
                ),
                side: isSelected
                    ? const BorderSide(color: Color(0xFF4F46E5), width: 1.5)
                    : null,
              );
            }),
          ],
        ),
      ],
    );
  }
}

// ============================================================
// Filter Chip Widget
// ============================================================
class _FilterChip extends StatelessWidget {
  final String label;
  final VoidCallback onDelete;

  const _FilterChip({required this.label, required this.onDelete});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(right: 6),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: const Color(0xFF4F46E5).withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFF4F46E5).withValues(alpha: 0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 11,
              color: Color(0xFF4F46E5),
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(width: 4),
          GestureDetector(
            onTap: onDelete,
            child: const Icon(Icons.close, size: 14, color: Color(0xFF4F46E5)),
          ),
        ],
      ),
    );
  }
}

// ============================================================
// Exam Paper Card
// ============================================================
class _ExamPaperCard extends StatefulWidget {
  final ExamPaperModel paper;
  final bool isBookmarked;
  final VoidCallback onToggleBookmark;

  const _ExamPaperCard({
    super.key,
    required this.paper,
    required this.isBookmarked,
    required this.onToggleBookmark,
  });

  @override
  State<_ExamPaperCard> createState() => _ExamPaperCardState();
}

class _ExamPaperCardState extends State<_ExamPaperCard> {
  final ExamAttemptRemoteDatasource _attemptDatasource =
      ExamAttemptRemoteDatasource();

  ExamAttemptModel? _activeAttempt;
  ExamAttemptModel? _completedAttempt;
  bool _isLoadingAttempt = true;

  @override
  void initState() {
    super.initState();
    _loadAttempt();
  }

  Future<void> _loadAttempt() async {
    try {
      final user = FirebaseAuth.instance.currentUser;

      if (user == null) {
        if (!mounted) return;
        setState(() {
          _isLoadingAttempt = false;
        });
        return;
      }

      final results = await Future.wait([
        _attemptDatasource.getActiveAttempt(
          userId: user.uid,
          paperId: widget.paper.id,
        ),
        _attemptDatasource.getCompletedAttempt(
          userId: user.uid,
          paperId: widget.paper.id,
        ),
      ]);

      if (!mounted) return;

      setState(() {
        _activeAttempt = results[0];
        _completedAttempt = results[1];
        _isLoadingAttempt = false;
      });
    } catch (e) {
      debugPrint('❌ Failed to load exam attempts: $e');
      if (!mounted) return;
      setState(() {
        _isLoadingAttempt = false;
      });
    }
  }

  /// H6: free users cannot open premium papers.
  bool get _isLocked =>
      widget.paper.requiresPremium &&
      !AuthSession.instance.isPremium &&
      !AuthSession.instance.isAdmin;

  void _showPremiumRequired() {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Premium paper'),
        content: const Text(
          'This paper is available for Premium members. '
          'Upgrade to unlock all papers.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Not now'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(dialogContext);
              context.push(AppRoutes.subscription);
            },
            child: const Text('Upgrade'),
          ),
        ],
      ),
    );
  }

  void _openExam() {
    if (_isLocked) {
      _showPremiumRequired();
      return;
    }
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => ExamPage(paper: widget.paper)),
    ).then((_) {
      _loadAttempt();
    });
  }

  void _openResult() async {
    if (_completedAttempt == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No completed exam found.'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    try {
      final resultData = await _attemptDatasource.getResultByAttemptId(
        _completedAttempt!.id,
      );

      if (!mounted) return;

      if (resultData == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Result data not found.'),
            backgroundColor: Colors.red,
          ),
        );
        return;
      }

      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => ExamResultPage(
            paperId: widget.paper.id,
            paperTitle: widget.paper.title,
            result: resultData,
          ),
        ),
      );
    } catch (e) {
      debugPrint('❌ Error opening result: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Failed to load result.'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  String _getButtonText() {
    if (_completedAttempt != null) return 'View Result';
    if (_isLocked) return '🔒 Premium – Upgrade to unlock';
    if (_activeAttempt != null) return 'Continue Exam';
    return 'Start Exam';
  }

  Color _getButtonColor() {
    if (_completedAttempt != null) return const Color(0xFF059669);
    if (_isLocked) return const Color(0xFFD97706);
    if (_activeAttempt != null) return const Color(0xFFD97706);
    return const Color(0xFF4F46E5);
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.grey.withValues(alpha: 0.08),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 50,
                height: 50,
                decoration: BoxDecoration(
                  color: const Color(0xFF4F46E5).withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.description_outlined,
                  color: Color(0xFF4F46E5),
                  size: 26,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.paper.title,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF1E1B4B),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '${widget.paper.subject} • '
                      '${widget.paper.grade} • '
                      '${widget.paper.year}',
                      style: TextStyle(
                        fontSize: 13,
                        color: Colors.grey.shade600,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                onPressed: widget.onToggleBookmark,
                tooltip: widget.isBookmarked
                    ? 'Remove bookmark'
                    : 'Bookmark',
                visualDensity: VisualDensity.compact,
                icon: Icon(
                  widget.isBookmarked
                      ? Icons.bookmark
                      : Icons.bookmark_border,
                  color: widget.isBookmarked
                      ? const Color(0xFF4F46E5)
                      : Colors.grey.shade500,
                ),
              ),
              if (_completedAttempt != null)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFF059669).withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Text(
                    'Completed ✅',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF059669),
                    ),
                  ),
                )
              else if (_activeAttempt != null)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFD97706).withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Text(
                    'In Progress ⏳',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFFD97706),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              _InfoItem(
                icon: Icons.quiz_outlined,
                text: '${widget.paper.totalQuestions} Questions',
              ),
              const SizedBox(width: 16),
              _InfoItem(
                icon: Icons.timer_outlined,
                text: '${widget.paper.durationMinutes} Minutes',
              ),
            ],
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            height: 46,
            child: ElevatedButton(
              onPressed: _isLoadingAttempt
                  ? null
                  : () {
                      if (_completedAttempt != null) {
                        _openResult();
                      } else {
                        _openExam();
                      }
                    },
              style: ElevatedButton.styleFrom(
                backgroundColor: _getButtonColor(),
                foregroundColor: Colors.white,
                disabledBackgroundColor: Colors.grey.shade300,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: _isLoadingAttempt
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : Text(
                      _getButtonText(),
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
            ),
          ),
          if (_completedAttempt != null) ...[
            const SizedBox(height: 8),
            Text(
              '📊 You have already completed this exam. View your results above.',
              style: TextStyle(
                fontSize: 12,
                color: Colors.grey.shade600,
                fontStyle: FontStyle.italic,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

// ============================================================
// Helper Widgets
// ============================================================
class _InfoItem extends StatelessWidget {
  final IconData icon;
  final String text;

  const _InfoItem({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 18, color: Colors.grey.shade600),
        const SizedBox(width: 6),
        Text(
          text,
          style: TextStyle(
            fontSize: 12,
            color: Colors.grey.shade600,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }
}
