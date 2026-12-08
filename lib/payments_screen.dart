import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import 'main.dart' show primary, background, dark, muted, softGreen;
import 'payment_service.dart';
import 'razorpay_checkout.dart' show CheckoutCancelled;

/// Pays a request and reports the outcome in a snackbar. Shared by the
/// Payments page and the payment card in chat.
Future<void> payRequestWithFeedback(BuildContext context, String requestId) async {
  final messenger = ScaffoldMessenger.of(context);
  try {
    await PaymentService().payRequest(requestId);
    messenger.showSnackBar(const SnackBar(content: Text('Payment successful ✓')));
  } on CheckoutCancelled {
    // user closed the window; nothing to report
  } catch (e) {
    messenger.showSnackBar(SnackBar(content: Text('$e')));
  }
}

String formatDate(Timestamp? ts) {
  final d = ts?.toDate();
  return d == null ? 'Just now' : '${d.day}/${d.month}/${d.year}';
}

class PaymentsScreen extends StatefulWidget {
  const PaymentsScreen({super.key});

  @override
  State<PaymentsScreen> createState() => _PaymentsScreenState();
}

class _PaymentsScreenState extends State<PaymentsScreen> {
  final _service = PaymentService();
  String? _payingId;

  Future<void> _pay(String id) async {
    setState(() => _payingId = id);
    await payRequestWithFeedback(context, id);
    if (mounted) setState(() => _payingId = null);
  }

  Widget _sectionTitle(String text) => Padding(
        padding: const EdgeInsets.only(top: 8, bottom: 10),
        child: Text(
          text,
          style: const TextStyle(
              color: dark, fontWeight: FontWeight.bold, fontSize: 16),
        ),
      );

  Widget _empty(String text) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 14),
        child: Text(text, style: const TextStyle(color: muted)),
      );

  Widget _row({
    required IconData icon,
    required String title,
    required String subtitle,
    required String amount,
    Widget? action,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: softGreen,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: primary),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    style: const TextStyle(
                        color: dark, fontWeight: FontWeight.w600, fontSize: 13)),
                Text(subtitle,
                    style: const TextStyle(color: muted, fontSize: 11)),
              ],
            ),
          ),
          Text(amount,
              style: const TextStyle(
                  color: primary, fontWeight: FontWeight.bold, fontSize: 15)),
          if (action != null) ...[const SizedBox(width: 10), action],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: background,
      appBar: AppBar(
        backgroundColor: background,
        foregroundColor: dark,
        elevation: 0,
        title: const Text('Payments',
            style: TextStyle(fontWeight: FontWeight.bold)),
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          // Requests I need to pay + my payment history
          StreamBuilder<List<Map<String, dynamic>>>(
            stream: _service.myRequests(asBorrower: true),
            builder: (context, snap) {
              if (snap.hasError) {
                return Text('Could not load payments: ${snap.error}',
                    style: const TextStyle(color: muted));
              }
              if (!snap.hasData) {
                return const Padding(
                  padding: EdgeInsets.all(20),
                  child: Center(child: CircularProgressIndicator()),
                );
              }
              final all = snap.data!;
              final pending = all.where((r) => r['status'] == 'pending').toList();
              final paid = all.where((r) => r['status'] == 'paid').toList();

              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _sectionTitle('Waiting for you to pay'),
                  if (pending.isEmpty)
                    _empty(
                        'Nothing to pay. When a lender sends a payment request in chat, it shows up here.'),
                  ...pending.map((r) {
                    final busy = _payingId == r['id'];
                    return _row(
                      icon: Icons.request_quote_outlined,
                      title: '${r['listingTitle']}',
                      subtitle:
                          'From ${r['lenderName'] ?? 'lender'} · ${formatDate(r['createdAt'] as Timestamp?)}',
                      amount: '₹${r['amount']}',
                      action: ElevatedButton(
                        onPressed: _payingId != null ? null : () => _pay(r['id']),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: primary,
                          foregroundColor: Colors.white,
                        ),
                        child: busy
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Text('Pay'),
                      ),
                    );
                  }),
                  const SizedBox(height: 16),
                  _sectionTitle('You paid'),
                  if (paid.isEmpty) _empty('No payments yet.'),
                  ...paid.map((r) => _row(
                        icon: Icons.check_circle_outline,
                        title: '${r['listingTitle']}',
                        subtitle:
                            'To ${r['lenderName'] ?? 'lender'} · ${formatDate(r['paidAt'] as Timestamp?)}',
                        amount: '₹${r['amount']}',
                      )),
                ],
              );
            },
          ),
          const SizedBox(height: 16),
          // Requests I sent (as lender)
          StreamBuilder<List<Map<String, dynamic>>>(
            stream: _service.myRequests(asBorrower: false),
            builder: (context, snap) {
              final sent = snap.data ?? const <Map<String, dynamic>>[];
              if (sent.isEmpty) return const SizedBox.shrink();
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _sectionTitle('Requests you sent'),
                  ...sent.map((r) {
                    final status = '${r['status']}';
                    return _row(
                      icon: status == 'paid'
                          ? Icons.south_west
                          : Icons.hourglass_empty,
                      title: '${r['listingTitle']}',
                      subtitle:
                          '${status == 'paid' ? 'Received from' : 'Sent to'} ${r['borrowerName'] ?? 'borrower'} · ${status.toUpperCase()}',
                      amount: '₹${r['amount']}',
                    );
                  }),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}
