enum RazorpayCheckoutOutcome { success, failed, cancelled, unsupported }

class RazorpayCheckoutResult {
  const RazorpayCheckoutResult({
    required this.outcome,
    this.paymentId = '',
    this.orderId = '',
    this.signature = '',
    this.errorMessage = '',
  });

  final RazorpayCheckoutOutcome outcome;
  final String paymentId;
  final String orderId;
  final String signature;
  final String errorMessage;
}
