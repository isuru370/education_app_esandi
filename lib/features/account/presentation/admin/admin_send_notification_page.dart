import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../../../../core/error/error_messages.dart';
import '../../../../core/services/notification_service.dart';

/// Admin: send an in-app notification to everyone or to one user.
class AdminSendNotificationPage extends StatefulWidget {
  /// Pre-selected user (from Manage Users).
  final String? userId;
  final String? userLabel;

  const AdminSendNotificationPage({super.key, this.userId, this.userLabel});

  @override
  State<AdminSendNotificationPage> createState() =>
      _AdminSendNotificationPageState();
}

class _AdminSendNotificationPageState extends State<AdminSendNotificationPage> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _bodyController = TextEditingController();
  final _emailController = TextEditingController();

  /// 'all' or 'one'
  late String _target;
  bool _sending = false;
  List<Map<String, dynamic>> _recent = [];

  @override
  void initState() {
    super.initState();
    _target = widget.userId != null ? 'one' : 'all';
    _emailController.text = widget.userLabel ?? '';
    _loadRecent();
  }

  @override
  void dispose() {
    _titleController.dispose();
    _bodyController.dispose();
    _emailController.dispose();
    super.dispose();
  }

  Future<void> _loadRecent() async {
    try {
      final items = await NotificationService.recentSent();
      if (mounted) setState(() => _recent = items);
    } catch (_) {}
  }

  Future<String?> _findUserId() async {
    if (widget.userId != null &&
        _emailController.text == (widget.userLabel ?? '')) {
      return widget.userId;
    }
    final email = _emailController.text.trim();
    final snapshot = await FirebaseFirestore.instance
        .collection('users')
        .where('email', isEqualTo: email)
        .limit(1)
        .get();
    return snapshot.docs.isEmpty ? null : snapshot.docs.first.id;
  }

  Future<void> _send() async {
    if (!_formKey.currentState!.validate()) return;

    final toAll = _target == 'all';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Send notification?'),
        content: Text(
          toAll
              ? 'This will be shown to ALL users.'
              : 'This will be shown to ${_emailController.text.trim()}.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Send'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    setState(() => _sending = true);
    try {
      String? userId;
      if (!toAll) {
        userId = await _findUserId();
        if (userId == null) {
          throw const AppException('No user found with this email.');
        }
      }
      await NotificationService.send(
        title: _titleController.text.trim(),
        body: _bodyController.text.trim(),
        userId: userId,
      );
      if (!mounted) return;
      _titleController.clear();
      _bodyController.clear();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Notification sent'),
          backgroundColor: Colors.green,
        ),
      );
      _loadRecent();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(friendlyErrorMessage(e)),
          backgroundColor: Colors.red,
        ),
      );
    }
    if (mounted) setState(() => _sending = false);
  }

  Future<void> _delete(String id) async {
    try {
      await NotificationService.delete(id);
      _loadRecent();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(friendlyErrorMessage(e))),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Send Notification')),
      body: Form(
        key: _formKey,
        autovalidateMode: AutovalidateMode.onUserInteraction,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(
                  value: 'all',
                  label: Text('All users'),
                  icon: Icon(Icons.groups_outlined),
                ),
                ButtonSegment(
                  value: 'one',
                  label: Text('One user'),
                  icon: Icon(Icons.person_outline),
                ),
              ],
              selected: {_target},
              onSelectionChanged: (value) =>
                  setState(() => _target = value.first),
            ),
            const SizedBox(height: 16),
            if (_target == 'one') ...[
              TextFormField(
                controller: _emailController,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(
                  labelText: 'User email',
                  prefixIcon: Icon(Icons.email_outlined),
                  border: OutlineInputBorder(),
                ),
                validator: (v) => _target == 'one' &&
                        (v == null || !v.contains('@'))
                    ? 'Enter the user\'s email'
                    : null,
              ),
              const SizedBox(height: 16),
            ],
            TextFormField(
              controller: _titleController,
              maxLength: 60,
              decoration: const InputDecoration(
                labelText: 'Title',
                hintText: 'e.g. New past papers added!',
                border: OutlineInputBorder(),
              ),
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'Enter a title' : null,
            ),
            const SizedBox(height: 8),
            TextFormField(
              controller: _bodyController,
              maxLength: 300,
              minLines: 3,
              maxLines: 6,
              decoration: const InputDecoration(
                labelText: 'Message',
                alignLabelWithHint: true,
                border: OutlineInputBorder(),
              ),
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'Enter a message' : null,
            ),
            const SizedBox(height: 12),
            SizedBox(
              height: 50,
              child: ElevatedButton.icon(
                onPressed: _sending ? null : _send,
                icon: _sending
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.send),
                label: const Text('Send'),
              ),
            ),
            const SizedBox(height: 28),
            const Text(
              'Recently sent',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            if (_recent.isEmpty)
              Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  'Nothing sent yet',
                  style: TextStyle(color: Colors.grey.shade600),
                ),
              )
            else
              ..._recent.map(
                (n) => ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(
                    n['userId'] == 'all'
                        ? Icons.groups_outlined
                        : Icons.person_outline,
                  ),
                  title: Text(n['title']?.toString() ?? ''),
                  subtitle: Text(
                    n['body']?.toString() ?? '',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  trailing: IconButton(
                    tooltip: 'Delete',
                    icon: const Icon(Icons.delete_outline),
                    onPressed: () => _delete(n['id'] as String),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
