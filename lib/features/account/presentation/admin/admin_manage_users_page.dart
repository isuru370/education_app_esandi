import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/error/error_messages.dart';
import '../../../../core/routes/app_routes.dart';
import '../../../../core/services/ai_access.dart';

/// Admin: see users and switch the AI Assistant on / off
/// for everyone or for each user.
class AdminManageUsersPage extends StatefulWidget {
  const AdminManageUsersPage({super.key});

  @override
  State<AdminManageUsersPage> createState() => _AdminManageUsersPageState();
}

class _AdminManageUsersPageState extends State<AdminManageUsersPage> {
  final _searchController = TextEditingController();

  List<Map<String, dynamic>> _users = [];
  bool _loading = true;
  String? _error;

  /// uid -> saving in progress
  final Set<String> _saving = {};

  @override
  void initState() {
    super.initState();
    _load();
    _searchController.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final snapshot = await FirebaseFirestore.instance
          .collection('users')
          .limit(1000)
          .get();
      final users = snapshot.docs
          .map((d) => <String, dynamic>{'id': d.id, ...d.data()})
          .toList();
      users.sort(
        (a, b) => (a['fullName'] ?? a['email'] ?? '')
            .toString()
            .toLowerCase()
            .compareTo(
              (b['fullName'] ?? b['email'] ?? '').toString().toLowerCase(),
            ),
      );
      if (!mounted) return;
      setState(() {
        _users = users;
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

  List<Map<String, dynamic>> get _visibleUsers {
    final q = _searchController.text.trim().toLowerCase();
    if (q.isEmpty) return _users;
    return _users.where((u) {
      final name = (u['fullName'] ?? '').toString().toLowerCase();
      final email = (u['email'] ?? '').toString().toLowerCase();
      return name.contains(q) || email.contains(q);
    }).toList();
  }

  Future<void> _setUserAi(Map<String, dynamic> user, bool enabled) async {
    final uid = user['id'] as String;
    setState(() {
      _saving.add(uid);
      user['aiEnabled'] = enabled;
    });
    try {
      await AiAccess.setUserEnabled(uid, enabled);
    } catch (e) {
      if (!mounted) return;
      setState(() => user['aiEnabled'] = !enabled);
      _toast(friendlyErrorMessage(e), error: true);
    }
    if (mounted) setState(() => _saving.remove(uid));
  }

  Future<void> _setAllUsersAi(bool enabled) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(
          enabled ? 'Turn AI on for everyone?' : 'Turn AI off for everyone?',
        ),
        content: Text(
          enabled
              ? 'All users will be able to use the AI Assistant '
                    '(users you switched off one by one stay off).'
              : 'Nobody (except admins) will be able to use the AI Assistant.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(enabled ? 'Turn on' : 'Turn off'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await AiAccess.setGlobalEnabled(enabled);
      _toast(enabled ? 'AI Assistant is on' : 'AI Assistant is off');
    } catch (e) {
      _toast(friendlyErrorMessage(e), error: true);
    }
  }

  void _toast(String message, {bool error = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: error ? Colors.red : Colors.green,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final users = _visibleUsers;

    return Scaffold(
      appBar: AppBar(title: const Text('Manage Users')),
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
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  // Global switch
                  StreamBuilder<bool>(
                    stream: AiAccess.globalEnabledStream(),
                    builder: (context, snapshot) {
                      final on = snapshot.data ?? true;
                      return Card(
                        color: on ? null : Colors.red.shade50,
                        child: SwitchListTile(
                          secondary: Icon(
                            Icons.smart_toy_outlined,
                            color: on ? const Color(0xFF7C3AED) : Colors.red,
                          ),
                          title: const Text(
                            'AI Assistant for all users',
                            style: TextStyle(fontWeight: FontWeight.bold),
                          ),
                          subtitle: Text(
                            on
                                ? 'On – users switched off below stay off'
                                : 'Off for everyone',
                          ),
                          value: on,
                          onChanged: snapshot.hasData ? _setAllUsersAi : null,
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _searchController,
                    decoration: InputDecoration(
                      hintText: 'Search by name or email',
                      hintStyle: TextStyle(color: Colors.grey.shade500),
                      prefixIcon: const Icon(Icons.search),
                      border: const OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    '${users.length} user${users.length == 1 ? '' : 's'}',
                    style: TextStyle(color: Colors.grey.shade600),
                  ),
                  const SizedBox(height: 4),
                  ...users.map(_buildUserTile),
                ],
              ),
            ),
    );
  }

  Widget _buildUserTile(Map<String, dynamic> user) {
    final uid = user['id'] as String;
    final name = (user['fullName'] ?? '').toString();
    final email = (user['email'] ?? '').toString();
    final isAdmin = user['userType'] == 'admin';
    final isPremium = user['isPremium'] == true;
    final aiOn = user['aiEnabled'] != false;

    Widget chip(String text, Color color) => Container(
      margin: const EdgeInsets.only(right: 6, top: 4),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(text, style: TextStyle(fontSize: 11, color: color)),
    );

    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 4, 8),
        child: Row(
          children: [
            CircleAvatar(
              backgroundColor: const Color(0xFF4F46E5),
              child: Text(
                (name.isNotEmpty ? name : email).isNotEmpty
                    ? (name.isNotEmpty ? name : email)[0].toUpperCase()
                    : '?',
                style: const TextStyle(color: Colors.white),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name.isNotEmpty ? name : email,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  if (name.isNotEmpty)
                    Text(
                      email,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey.shade600,
                      ),
                    ),
                  Wrap(
                    children: [
                      if (isAdmin) chip('Admin', Colors.red),
                      if (isPremium) chip('Premium', Colors.amber.shade800),
                      if (!aiOn) chip('AI off', Colors.grey.shade700),
                    ],
                  ),
                ],
              ),
            ),
            IconButton(
              tooltip: 'Send notification',
              icon: const Icon(Icons.campaign_outlined),
              onPressed: () => context.push(
                Uri(
                  path: AppRoutes.adminSendNotification,
                  queryParameters: {'userId': uid, 'user': email},
                ).toString(),
              ),
            ),
            Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Switch(
                  value: aiOn,
                  onChanged: isAdmin || _saving.contains(uid)
                      ? null
                      : (value) => _setUserAi(user, value),
                ),
                Text(
                  'AI',
                  style: TextStyle(fontSize: 10, color: Colors.grey.shade600),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
