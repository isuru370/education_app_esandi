import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../../core/constants/exam_categories.dart';
import '../../../../../core/error/error_messages.dart';
import '../../../../../core/routes/app_routes.dart';
import '../../../data/datasources/exam_paper_remote_datasource.dart';
import '../../../data/model/exam_paper_model.dart';

/// M4: admins can edit, publish / unpublish and delete exam papers.
class AdminManagePapersPage extends StatefulWidget {
  const AdminManagePapersPage({super.key});

  @override
  State<AdminManagePapersPage> createState() => _AdminManagePapersPageState();
}

class _AdminManagePapersPageState extends State<AdminManagePapersPage> {
  final ExamPaperRemoteDatasource _datasource = ExamPaperRemoteDatasource();

  List<ExamPaperModel> _papers = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final papers = await _datasource.getAllExamPapers();
      if (!mounted) return;
      setState(() {
        _papers = papers;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = friendlyErrorMessage(e);
        _loading = false;
      });
    }
  }

  void _toast(String message, {bool error = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: error ? Colors.red : Colors.green,
      ),
    );
  }

  Future<void> _togglePublish(ExamPaperModel paper) async {
    final newStatus = paper.status == 'published' ? 'draft' : 'published';
    try {
      await _datasource.updatePaperStatus(paperId: paper.id, status: newStatus);
      _toast(newStatus == 'published' ? 'Paper published' : 'Paper unpublished');
      _load();
    } catch (e) {
      _toast(friendlyErrorMessage(e), error: true);
    }
  }

  Future<void> _delete(ExamPaperModel paper) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete paper?'),
        content: Text(
          '"${paper.title}" and all its questions will be deleted. '
          'This cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    try {
      await _datasource.deletePaper(paper.id);
      _toast('Paper deleted');
      _load();
    } catch (e) {
      _toast(friendlyErrorMessage(e), error: true);
    }
  }

  Future<void> _edit(ExamPaperModel paper) async {
    final changed = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _EditPaperSheet(paper: paper, datasource: _datasource),
    );
    if (changed == true) {
      _toast('Paper updated');
      _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Manage Exam Papers'),
        actions: [
          IconButton(
            tooltip: 'Upload paper',
            icon: const Icon(Icons.upload_file),
            onPressed: () async {
              await context.push(AppRoutes.adminUploadExamPaper);
              _load();
            },
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
          ? Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(_error!),
                  const SizedBox(height: 12),
                  ElevatedButton(onPressed: _load, child: const Text('Retry')),
                ],
              ),
            )
          : _papers.isEmpty
          ? const Center(child: Text('No exam papers yet'))
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView.separated(
                padding: const EdgeInsets.all(12),
                itemCount: _papers.length,
                separatorBuilder: (_, __) => const SizedBox(height: 8),
                itemBuilder: (context, index) {
                  final paper = _papers[index];
                  final published = paper.status == 'published';
                  return Card(
                    child: ListTile(
                      title: Text(
                        paper.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      subtitle: Text(
                        '${paper.subject} • ${paper.grade} • ${paper.year}\n'
                        '${paper.category}'
                        '${paper.requiresPremium ? ' • Premium' : ''}'
                        ' • ${paper.totalQuestions} questions',
                      ),
                      isThreeLine: true,
                      leading: Icon(
                        published ? Icons.public : Icons.visibility_off,
                        color: published ? Colors.green : Colors.grey,
                      ),
                      trailing: PopupMenuButton<String>(
                        onSelected: (value) {
                          switch (value) {
                            case 'edit':
                              _edit(paper);
                              break;
                            case 'publish':
                              _togglePublish(paper);
                              break;
                            case 'delete':
                              _delete(paper);
                              break;
                          }
                        },
                        itemBuilder: (_) => [
                          const PopupMenuItem(
                            value: 'edit',
                            child: ListTile(
                              leading: Icon(Icons.edit),
                              title: Text('Edit'),
                            ),
                          ),
                          PopupMenuItem(
                            value: 'publish',
                            child: ListTile(
                              leading: Icon(
                                published
                                    ? Icons.visibility_off
                                    : Icons.public,
                              ),
                              title: Text(published ? 'Unpublish' : 'Publish'),
                            ),
                          ),
                          const PopupMenuItem(
                            value: 'delete',
                            child: ListTile(
                              leading: Icon(Icons.delete, color: Colors.red),
                              title: Text(
                                'Delete',
                                style: TextStyle(color: Colors.red),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
    );
  }
}

class _EditPaperSheet extends StatefulWidget {
  final ExamPaperModel paper;
  final ExamPaperRemoteDatasource datasource;

  const _EditPaperSheet({required this.paper, required this.datasource});

  @override
  State<_EditPaperSheet> createState() => _EditPaperSheetState();
}

class _EditPaperSheetState extends State<_EditPaperSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _title;
  late final TextEditingController _duration;
  late String _category;
  late bool _isPremium;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _title = TextEditingController(text: widget.paper.title);
    _duration = TextEditingController(
      text: widget.paper.durationMinutes.toString(),
    );
    _category = ExamCategories.all.contains(widget.paper.category)
        ? widget.paper.category
        : ExamCategories.pastPapers;
    _isPremium = widget.paper.isPremium;
  }

  @override
  void dispose() {
    _title.dispose();
    _duration.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      await widget.datasource.updatePaperDetails(
        paperId: widget.paper.id,
        data: {
          'title': _title.text.trim(),
          'durationMinutes': int.parse(_duration.text.trim()),
          'category': _category,
          'isPremium':
              _isPremium || ExamCategories.isPremiumCategory(_category),
        },
      );
      if (!mounted) return;
      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(friendlyErrorMessage(e)),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 20,
        bottom: MediaQuery.of(context).viewInsets.bottom + 20,
      ),
      child: Form(
        key: _formKey,
        autovalidateMode: AutovalidateMode.onUserInteraction,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Edit paper',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _title,
              decoration: const InputDecoration(
                labelText: 'Title',
                border: OutlineInputBorder(),
              ),
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'Enter a title' : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _duration,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Duration (minutes)',
                border: OutlineInputBorder(),
              ),
              validator: (v) {
                final n = int.tryParse(v?.trim() ?? '');
                return (n == null || n <= 0) ? 'Enter a valid duration' : null;
              },
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: _category,
              decoration: const InputDecoration(
                labelText: 'Category',
                border: OutlineInputBorder(),
              ),
              items: ExamCategories.all
                  .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                  .toList(),
              onChanged: (v) => setState(() => _category = v ?? _category),
            ),
            if (!ExamCategories.isPremiumCategory(_category))
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Premium only'),
                value: _isPremium,
                onChanged: (v) => setState(() => _isPremium = v),
              ),
            const SizedBox(height: 12),
            ElevatedButton(
              onPressed: _saving ? null : _save,
              child: _saving
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Save'),
            ),
          ],
        ),
      ),
    );
  }
}
