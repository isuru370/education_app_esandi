import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

/// N3: bank details for "Bank Transfer" orders.
/// Stored in app_config/settings (admin edits them in Payment Settings).
class BankDetails {
  final String bankName;
  final String accountName;
  final String accountNumber;
  final String branch;

  /// Where to send the receipt (WhatsApp number or email).
  final String receiptContact;

  const BankDetails({
    this.bankName = '',
    this.accountName = '',
    this.accountNumber = '',
    this.branch = '',
    this.receiptContact = '',
  });

  bool get isSet => accountNumber.trim().isNotEmpty;

  factory BankDetails.fromMap(Map<String, dynamic>? data) {
    final bank = (data?['bankDetails'] as Map?)?.cast<String, dynamic>() ?? {};
    String v(String key) => bank[key]?.toString() ?? '';
    return BankDetails(
      bankName: v('bankName'),
      accountName: v('accountName'),
      accountNumber: v('accountNumber'),
      branch: v('branch'),
      receiptContact: v('receiptContact'),
    );
  }

  Map<String, dynamic> toMap() => {
    'bankName': bankName.trim(),
    'accountName': accountName.trim(),
    'accountNumber': accountNumber.trim(),
    'branch': branch.trim(),
    'receiptContact': receiptContact.trim(),
  };
}

class PaymentSettings {
  PaymentSettings._();

  static DocumentReference<Map<String, dynamic>> get _ref =>
      FirebaseFirestore.instance.collection('app_config').doc('settings');

  static Future<BankDetails> getBankDetails() async {
    final doc = await _ref.get();
    return BankDetails.fromMap(doc.data());
  }

  static Future<void> saveBankDetails(BankDetails details) => _ref.set({
    'bankDetails': details.toMap(),
    'updatedAt': FieldValue.serverTimestamp(),
  }, SetOptions(merge: true));
}

/// Card that shows where to pay and where to send the receipt.
class BankDetailsCard extends StatelessWidget {
  /// Shown on the card so the bank reference matches the order.
  final String? orderNumber;

  const BankDetailsCard({super.key, this.orderNumber});

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<BankDetails>(
      future: PaymentSettings.getBankDetails(),
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Padding(
            padding: EdgeInsets.all(12),
            child: Center(
              child: SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            ),
          );
        }
        final bank = snapshot.data ?? const BankDetails();

        Widget row(String label, String value) {
          if (value.trim().isEmpty) return const SizedBox.shrink();
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 2),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 110,
                  child: Text(
                    label,
                    style: TextStyle(fontSize: 13, color: Colors.grey.shade700),
                  ),
                ),
                Expanded(
                  child: SelectableText(
                    value,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          );
        }

        return Container(
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: const Color(0xFF4F46E5).withValues(alpha: 0.06),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: const Color(0xFF4F46E5).withValues(alpha: 0.2),
            ),
          ),
          child: !bank.isSet
              ? Text(
                  'Bank details will be shared with you when we confirm '
                  'the order.',
                  style: TextStyle(fontSize: 13, color: Colors.grey.shade700),
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Pay to this account',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 6),
                    row('Bank', bank.bankName),
                    row('Branch', bank.branch),
                    row('Account name', bank.accountName),
                    row('Account no.', bank.accountNumber),
                    if (orderNumber != null) row('Reference', orderNumber!),
                    if (bank.receiptContact.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(
                        'Send the receipt to ${bank.receiptContact}'
                        '${orderNumber != null ? ' with order number $orderNumber' : ''}.',
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.grey.shade700,
                        ),
                      ),
                    ],
                  ],
                ),
        );
      },
    );
  }
}
