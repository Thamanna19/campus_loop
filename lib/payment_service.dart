import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;

import 'razorpay_checkout.dart';

/// A lender asks a borrower to pay an exact amount for a listing.
/// Stored in `paymentRequests/{id}`; status: pending | paid | cancelled.
class PaymentService {
  // Empty = same origin (Vercel). Override for local dev:
  // flutter run -d chrome --dart-define=API_BASE=https://your-app.vercel.app
  static const String _apiBase = String.fromEnvironment('API_BASE');

  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  CollectionReference<Map<String, dynamic>> get _requests =>
      _firestore.collection('paymentRequests');

  String get _uid {
    final user = _auth.currentUser;
    if (user == null) throw Exception('Please log in first.');
    return user.uid;
  }

  // ---------------------------------------------------------------- lender

  /// Creates the request and drops a payment card into the chat.
  Future<void> createRequest({
    required String chatId,
    required String listingId,
    required String listingTitle,
    required String borrowerId,
    required String borrowerName,
    required int amountRupees,
  }) async {
    final lenderId = _uid;
    if (amountRupees < 1 || amountRupees > 50000) {
      throw Exception('Amount must be between ₹1 and ₹50,000.');
    }

    final requestRef = _requests.doc();
    final chatRef = _firestore.collection('chats').doc(chatId);
    final text = 'Payment request: ₹$amountRupees for $listingTitle';

    final batch = _firestore.batch();
    batch.set(requestRef, {
      'chatId': chatId,
      'listingId': listingId,
      'listingTitle': listingTitle,
      'lenderId': lenderId,
      'lenderName': _auth.currentUser?.displayName ?? 'Campus Member',
      'borrowerId': borrowerId,
      'borrowerName': borrowerName,
      'amount': amountRupees,
      'status': 'pending',
      'createdAt': FieldValue.serverTimestamp(),
    });
    batch.set(chatRef.collection('messages').doc(), {
      'senderId': lenderId,
      'type': 'payment_request',
      'requestId': requestRef.id,
      'text': text,
      'createdAt': FieldValue.serverTimestamp(),
    });
    batch.update(chatRef, {
      'lastMessage': text,
      'updatedAt': FieldValue.serverTimestamp(),
    });
    await batch.commit();
  }

  Future<void> cancelRequest(String requestId) {
    return _requests.doc(requestId).update({'status': 'cancelled'});
  }

  // -------------------------------------------------------------- borrower

  Future<Map<String, dynamic>> _post(
    String path,
    Map<String, dynamic> body,
  ) async {
    final user = _auth.currentUser;
    if (user == null) throw Exception('Please log in first.');
    final token = await user.getIdToken();

    final res = await http.post(
      Uri.parse('$_apiBase$path'),
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
      body: jsonEncode(body),
    );

    Map<String, dynamic> data = {};
    try {
      data = jsonDecode(res.body) as Map<String, dynamic>;
    } catch (_) {}

    if (res.statusCode >= 400) {
      throw Exception(data['error'] ?? 'Request failed (${res.statusCode})');
    }
    return data;
  }

  /// Pays a request: server makes the order (amount comes from the request),
  /// Razorpay checkout opens, server verifies, then the request is marked paid.
  /// Throws [CheckoutCancelled] if the user closes the checkout window.
  Future<void> payRequest(String requestId) async {
    final user = _auth.currentUser;
    if (user == null) throw Exception('Please log in first.');

    final order = await _post('/api/create-order', {'requestId': requestId});

    final result = await openRazorpayCheckout(
      keyId: order['keyId'] as String,
      orderId: order['orderId'] as String,
      amountPaise: order['amount'] as int,
      description: (order['description'] as String?) ?? 'CampusLoop payment',
      email: user.email,
    );

    final verify = await _post('/api/verify-payment', {
      'requestId': requestId,
      'orderId': result.orderId,
      'paymentId': result.paymentId,
      'signature': result.signature,
    });
    if (verify['verified'] != true) {
      throw Exception('Payment could not be verified. Contact support.');
    }

    await _requests.doc(requestId).update({
      'status': 'paid',
      'orderId': result.orderId,
      'paymentId': result.paymentId,
      'paidAt': FieldValue.serverTimestamp(),
    });
  }

  // --------------------------------------------------------------- queries

  Stream<DocumentSnapshot<Map<String, dynamic>>> watchRequest(String id) =>
      _requests.doc(id).snapshots();

  /// Requests addressed to me (I pay) when [asBorrower], otherwise requests I
  /// sent (I get paid). Newest first, sorted on the client so no Firestore
  /// composite index is needed.
  Stream<List<Map<String, dynamic>>> myRequests({required bool asBorrower}) {
    final uid = _auth.currentUser?.uid;
    if (uid == null) return const Stream.empty();

    return _requests
        .where(asBorrower ? 'borrowerId' : 'lenderId', isEqualTo: uid)
        .snapshots()
        .map((snap) {
      final list = snap.docs.map((d) => {...d.data(), 'id': d.id}).toList();
      int t(Map<String, dynamic> m) =>
          (m['createdAt'] as Timestamp?)?.millisecondsSinceEpoch ?? 1 << 52;
      list.sort((a, b) => t(b).compareTo(t(a)));
      return list;
    });
  }
}
