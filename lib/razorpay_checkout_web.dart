import 'dart:async';
import 'dart:js_interop';

import 'razorpay_checkout_stub.dart' show CheckoutResult, CheckoutCancelled;

export 'razorpay_checkout_stub.dart' show CheckoutResult, CheckoutCancelled;

@JS()
extension type _Prefill._(JSObject _) implements JSObject {
  external factory _Prefill({String email});
}

@JS()
extension type _Modal._(JSObject _) implements JSObject {
  external factory _Modal({JSFunction ondismiss});
}

@JS()
extension type _Options._(JSObject _) implements JSObject {
  external factory _Options({
    String key,
    int amount,
    String currency,
    String name,
    String description,
    String order_id,
    JSFunction handler,
    _Prefill prefill,
    _Modal modal,
    JSObject theme,
  });
}

@JS()
extension type _Theme._(JSObject _) implements JSObject {
  external factory _Theme({String color});
}

@JS()
extension type _SuccessResponse._(JSObject _) implements JSObject {
  @JS('razorpay_payment_id')
  external String get paymentId;
  @JS('razorpay_order_id')
  external String get orderId;
  @JS('razorpay_signature')
  external String get signature;
}

@JS()
extension type _FailedError._(JSObject _) implements JSObject {
  external String? get description;
}

@JS()
extension type _FailedResponse._(JSObject _) implements JSObject {
  external _FailedError? get error;
}

// Provided by https://checkout.razorpay.com/v1/checkout.js (see web/index.html)
@JS('Razorpay')
extension type _Razorpay._(JSObject _) implements JSObject {
  external _Razorpay(_Options options);
  external void open();
  external void on(String event, JSFunction callback);
}

Future<CheckoutResult> openRazorpayCheckout({
  required String keyId,
  required String orderId,
  required int amountPaise,
  required String description,
  String? email,
}) {
  final completer = Completer<CheckoutResult>();

  final options = _Options(
    key: keyId,
    amount: amountPaise,
    currency: 'INR',
    name: 'CampusLoop',
    description: description,
    order_id: orderId,
    prefill: _Prefill(email: email ?? ''),
    theme: _Theme(color: '#52796F'),
    handler: ((_SuccessResponse r) {
      if (!completer.isCompleted) {
        completer.complete(CheckoutResult(r.paymentId, r.orderId, r.signature));
      }
    }).toJS,
    modal: _Modal(
      ondismiss: (() {
        if (!completer.isCompleted) completer.completeError(CheckoutCancelled());
      }).toJS,
    ),
  );

  final rzp = _Razorpay(options);
  rzp.on(
    'payment.failed',
    ((_FailedResponse r) {
      if (!completer.isCompleted) {
        completer.completeError(
          Exception(r.error?.description ?? 'Payment failed'),
        );
      }
    }).toJS,
  );
  rzp.open();

  return completer.future;
}
