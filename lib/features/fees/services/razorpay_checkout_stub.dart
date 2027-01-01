import 'razorpay_checkout_types.dart';

bool get isRazorpayWebSupported => false;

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
  return const RazorpayCheckoutResult(
    outcome: RazorpayCheckoutOutcome.unsupported,
    errorMessage: 'Web Razorpay checkout is unavailable on this platform.',
  );
}
