import 'package:flutter/material.dart';

import '../../../../../core/error/error_messages.dart';
import '../../../../../core/services/payment_settings.dart';

/// N3: admin enters the bank account shown for Bank Transfer orders.
class AdminPaymentSettingsPage extends StatefulWidget {
  const AdminPaymentSettingsPage({super.key});

  @override
  State<AdminPaymentSettingsPage> createState() =>
      _AdminPaymentSettingsPageState();
}

class _AdminPaymentSettingsPageState extends State<AdminPaymentSettingsPage> {
  final _formKey = GlobalKey<FormState>();
  final _bankName = TextEditingController();
  final _branch = TextEditingController();
  final _accountName = TextEditingController();
  final _accountNumber = TextEditingController();
  final _receiptContact = TextEditingController();

  bool _loading = true;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    for (final c in [
      _bankName,
      _branch,
      _accountName,
      _accountNumber,
      _receiptContact,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final bank = await PaymentSettings.getBankDetails();
      _bankName.text = bank.bankName;
      _branch.text = bank.branch;
      _accountName.text = bank.accountName;
      _accountNumber.text = bank.accountNumber;
      _receiptContact.text = bank.receiptContact;
    } catch (_) {}
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      await PaymentSettings.saveBankDetails(
        BankDetails(
          bankName: _bankName.text,
          branch: _branch.text,
          accountName: _accountName.text,
          accountNumber: _accountNumber.text,
          receiptContact: _receiptContact.text,
        ),
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Bank details saved'),
          backgroundColor: Colors.green,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(friendlyErrorMessage(e)),
          backgroundColor: Colors.red,
        ),
      );
    }
    if (mounted) setState(() => _saving = false);
  }

  Widget _field(
    TextEditingController controller,
    String label, {
    IconData? icon,
    bool required = true,
    TextInputType? keyboardType,
    String? hint,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: TextFormField(
        controller: controller,
        keyboardType: keyboardType,
        decoration: InputDecoration(
          labelText: label,
          hintText: hint,
          prefixIcon: icon == null ? null : Icon(icon),
          border: const OutlineInputBorder(),
        ),
        validator: (v) => required && (v == null || v.trim().isEmpty)
            ? 'Please enter $label'
            : null,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Payment Settings')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Form(
              key: _formKey,
              autovalidateMode: AutovalidateMode.onUserInteraction,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Text(
                    'Shown to customers who choose Bank Transfer.',
                    style: TextStyle(color: Colors.grey.shade700),
                  ),
                  const SizedBox(height: 16),
                  _field(_bankName, 'Bank name', icon: Icons.account_balance),
                  _field(_branch, 'Branch', icon: Icons.place_outlined),
                  _field(
                    _accountName,
                    'Account name',
                    icon: Icons.person_outline,
                  ),
                  _field(
                    _accountNumber,
                    'Account number',
                    icon: Icons.numbers,
                    keyboardType: TextInputType.number,
                  ),
                  _field(
                    _receiptContact,
                    'Send receipt to',
                    icon: Icons.chat_outlined,
                    hint: 'WhatsApp 07X XXX XXXX or email',
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    height: 50,
                    child: ElevatedButton(
                      onPressed: _saving ? null : _save,
                      child: _saving
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Text('Save'),
                    ),
                  ),
                  const SizedBox(height: 24),
                  const Text(
                    'Preview',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  const BankDetailsCard(orderNumber: 'RR-YYMMDD-XXXX'),
                ],
              ),
            ),
    );
  }
}
