import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'razorpay_checkout_types.dart';

@JS('Razorpay')
extension type _RazorpayJs._(JSObject _) implements JSObject {
  external factory _RazorpayJs(JSObject options);
  external void open();
  external void on(JSString event, JSFunction handler);
}

bool get isRazorpayWebSupported => true;

const _razorpayScriptUrl = 'https://checkout.razorpay.com/v1/checkout.js';

Future<bool> _ensureRazorpayLoaded() async {
  if (globalContext.has('Razorpay')) return true;

  final document = globalContext['document'] as JSObject?;
  if (document == null) return false;

  final completer = Completer<bool>();
  void finish(bool loaded) {
    if (!completer.isCompleted) {
      completer.complete(loaded);
    }
  }

  final existing = document.callMethod<JSObject?>(
    'querySelector'.toJS,
    'script[src="$_razorpayScriptUrl"]'.toJS,
  );

  final JSObject script;
  if (existing != null) {
    script = existing;
  } else {
    script = document.callMethod<JSObject>('createElement'.toJS, 'script'.toJS);
    script['src'] = _razorpayScriptUrl.toJS;
    script['async'] = true.toJS;
  }

  final pollTimer = Timer.periodic(const Duration(milliseconds: 100), (timer) {
    if (globalContext.has('Razorpay')) {
      timer.cancel();
      finish(true);
    }
  });
  final timeoutTimer = Timer(const Duration(seconds: 12), () {
    finish(globalContext.has('Razorpay'));
  });
  unawaited(
    completer.future.whenComplete(() {
      pollTimer.cancel();
      timeoutTimer.cancel();
    }),
  );

  script.callMethod<JSAny?>(
    'addEventListener'.toJS,
    'load'.toJS,
    (() => finish(globalContext.has('Razorpay'))).toJS,
  );
  script.callMethod<JSAny?>(
    'addEventListener'.toJS,
    'error'.toJS,
    (() {
      script.callMethod<JSAny?>('remove'.toJS);
      finish(false);
    }).toJS,
  );

  if (existing == null) {
    final container =
        (document['head'] as JSObject?) ?? (document['body'] as JSObject?);
    if (container == null) {
      pollTimer.cancel();
      timeoutTimer.cancel();
      return false;
    }
    container.callMethod<JSAny?>('appendChild'.toJS, script);
  }

  return completer.future;
}

Future<RazorpayCheckoutResult> openRazorpayWebCheckout({
  required String keyId,
  required String orderId,
  required int amountPaise,
  required String currency,
  required String schoolName,
  required String description,
  String customerName = '',
  String customerEmail = '',
  String customerPhone = '',
}) async {
  final loaded = await _ensureRazorpayLoaded();
  if (!loaded) {
    return const RazorpayCheckoutResult(
      outcome: RazorpayCheckoutOutcome.unsupported,
      errorMessage:
          'Razorpay Checkout could not load. Please refresh the page or check your internet connection and ad blocker.',
    );
  }

  final completer = Completer<RazorpayCheckoutResult>();

  void finish(RazorpayCheckoutResult result) {
    if (!completer.isCompleted) {
      completer.complete(result);
    }
  }

  final prefill = JSObject();
  if (customerName.isNotEmpty) prefill['name'] = customerName.toJS;
  if (customerEmail.isNotEmpty) prefill['email'] = customerEmail.toJS;
  if (customerPhone.isNotEmpty) prefill['contact'] = customerPhone.toJS;

  final theme = JSObject()..['color'] = '#0D9488'.toJS;

  final modal = JSObject()
    ..['ondismiss'] = (() {
      finish(
        RazorpayCheckoutResult(
          outcome: RazorpayCheckoutOutcome.cancelled,
          orderId: orderId,
          errorMessage: 'Payment cancelled by user.',
        ),
      );
    }).toJS;

  final options = JSObject()
    ..['key'] = keyId.toJS
    ..['amount'] = amountPaise.toJS
    ..['order_id'] = orderId.toJS
    ..['name'] = (schoolName.isEmpty ? 'Educript School' : schoolName).toJS
    ..['description'] = description.toJS
    ..['currency'] = (currency.isEmpty ? 'INR' : currency).toJS
    ..['prefill'] = prefill
    ..['theme'] = theme
    ..['modal'] = modal
    ..['handler'] = ((JSObject response) {
      final paymentId = (response['razorpay_payment_id'] as JSString?)?.toDart ?? '';
      final respOrderId = (response['razorpay_order_id'] as JSString?)?.toDart ?? orderId;
      final signature = (response['razorpay_signature'] as JSString?)?.toDart ?? '';
      finish(
        RazorpayCheckoutResult(
          outcome: RazorpayCheckoutOutcome.success,
          paymentId: paymentId,
          orderId: respOrderId.isNotEmpty ? respOrderId : orderId,
          signature: signature,
        ),
      );
    }).toJS;

  try {
    final instance = _RazorpayJs(options);
    instance.on(
      'payment.failed'.toJS,
      ((JSObject response) {
        final err = response['error'] as JSObject?;
        final desc = (err?['description'] as JSString?)?.toDart.trim() ?? '';
        finish(
          RazorpayCheckoutResult(
            outcome: RazorpayCheckoutOutcome.failed,
            orderId: orderId,
            errorMessage: desc.isNotEmpty ? desc : 'Razorpay payment failed.',
          ),
        );
      }).toJS,
    );
    instance.open();
  } catch (err) {
    finish(
      RazorpayCheckoutResult(
        outcome: RazorpayCheckoutOutcome.failed,
        orderId: orderId,
        errorMessage: err.toString(),
      ),
    );
  }

  return completer.future;
}
