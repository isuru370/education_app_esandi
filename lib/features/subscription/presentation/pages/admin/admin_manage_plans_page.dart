import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../../../../../core/error/error_messages.dart';

/// H11: real admin page for plans (replaces the empty "Add Plan"
/// placeholder and the student purchase page used as "Manage Plans").
///
/// Prices and billing periods of Google Play subscriptions can only be
/// changed in Google Play Console, so this page:
///  * explains where the plan (`premium_monthly`) is configured, and
///  * lets an admin see premium members and grant / remove premium by email.
class AdminManagePlansPage extends StatefulWidget {
  const AdminManagePlansPage({super.key});

  @override
  State<AdminManagePlansPage> createState() => _AdminManagePlansPageState();
}

class _AdminManagePlansPageState extends State<AdminManagePlansPage> {
  final _firestore = FirebaseFirestore.instance;
  final _emailController = TextEditingController();

  bool _loading = true;
  bool _working = false;

  /// N9: shown under the email field.
  String? _emailError;
  List<Map<String, dynamic>> _premiumUsers = [];

  @override
  void initState() {
    super.initState();
    _loadPremiumUsers();
  }

  @override
  void dispose() {
    _emailController.dispose();
    super.dispose();
  }

  Future<void> _loadPremiumUsers() async {
    setState(() => _loading = true);
    try {
      final snapshot = await _firestore
          .collection('users')
          .where('isPremium', isEqualTo: true)
          .limit(200)
          .get();
      if (!mounted) return;
      setState(() {
        _premiumUsers = snapshot.docs
            .map((d) => <String, dynamic>{'id': d.id, ...d.data()})
            .toList();
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      _toast(friendlyErrorMessage(e), error: true);
    }
  }

  Future<void> _setPremiumByEmail(bool premium) async {
    final email = _emailController.text.trim();
    if (email.isEmpty || !email.contains('@')) {
      setState(() {
        _emailError = email.isEmpty
            ? 'Enter a user email'
            : 'Enter a valid email address';
      });
      return;
    }
    setState(() {
      _emailError = null;
      _working = true;
    });
    try {
      final snapshot = await _firestore
          .collection('users')
          .where('email', isEqualTo: email)
          .limit(1)
          .get();
      if (snapshot.docs.isEmpty) {
        if (mounted) {
          setState(() => _emailError = 'No user found with this email');
        }
      } else {
        await _setPremium(snapshot.docs.first.id, premium);
        _emailController.clear();
      }
    } catch (e) {
      _toast(friendlyErrorMessage(e), error: true);
    }
    if (mounted) setState(() => _working = false);
  }

  Future<void> _setPremium(String uid, bool premium) async {
    try {
      await _firestore.collection('users').doc(uid).set({
        'isPremium': premium,
        'premiumGrantedManually': premium,
        'updatedAt': DateTime.now().toIso8601String(),
      }, SetOptions(merge: true));
      _toast(premium ? 'Premium granted' : 'Premium removed');
      _loadPremiumUsers();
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
    return Scaffold(
      appBar: AppBar(title: const Text('Manage Plans')),
      body: RefreshIndicator(
        onRefresh: _loadPremiumUsers,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const Card(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Subscription plan',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    SizedBox(height: 8),
                    Text('Product ID: premium_monthly'),
                    SizedBox(height: 8),
                    Text(
                      'Price, billing period and free trial are set in '
                      'Google Play Console → Monetize → Products → '
                      'Subscriptions. Changes there appear in the app '
                      'automatically.',
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      'Grant / remove premium',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _emailController,
                      keyboardType: TextInputType.emailAddress,
                      onChanged: (_) {
                        if (_emailError != null) {
                          setState(() => _emailError = null);
                        }
                      },
                      decoration: InputDecoration(
                        labelText: 'User email',
                        border: const OutlineInputBorder(),
                        errorText: _emailError,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: _working
                                ? null
                                : () => _setPremiumByEmail(false),
                            child: const Text('Remove'),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: ElevatedButton(
                            onPressed: _working
                                ? null
                                : () => _setPremiumByEmail(true),
                            child: const Text('Grant premium'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Premium members (${_premiumUsers.length})',
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            if (_loading)
              const Padding(
                padding: EdgeInsets.all(24),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_premiumUsers.isEmpty)
              const Padding(
                padding: EdgeInsets.all(24),
                child: Center(child: Text('No premium members yet')),
              )
            else
              ..._premiumUsers.map(
                (u) => ListTile(
                  leading: const Icon(Icons.workspace_premium),
                  title: Text(u['fullName']?.toString() ?? ''),
                  subtitle: Text(u['email']?.toString() ?? ''),
                  trailing: IconButton(
                    tooltip: 'Remove premium',
                    icon: const Icon(Icons.remove_circle_outline),
                    onPressed: () => _setPremium(u['id'] as String, false),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
