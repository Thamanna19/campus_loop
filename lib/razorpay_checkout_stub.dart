class CheckoutResult {
  final String paymentId;
  final String orderId;
  final String signature;
  const CheckoutResult(this.paymentId, this.orderId, this.signature);
}

class CheckoutCancelled implements Exception {
  @override
  String toString() => 'Payment cancelled';
}

Future<CheckoutResult> openRazorpayCheckout({
  required String keyId,
  required String orderId,
  required int amountPaise,
  required String description,
  String? email,
}) {
  throw UnsupportedError('Razorpay checkout is only available on web.');
}
