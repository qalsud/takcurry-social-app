import 'package:razorpay_flutter/razorpay_flutter.dart';

typedef PaymentSuccessCallback = void Function(PaymentSuccessResponse response);

class PaymentService {
  PaymentService._();

  static final PaymentService instance = PaymentService._();

  Razorpay? _razorpay;
  PaymentSuccessCallback? _successCallback;
  void Function(PaymentFailureResponse response)? _failureCallback;
  void Function(ExternalWalletResponse response)? _walletCallback;

  void initialize() {
    if (_razorpay != null) {
      return;
    }
    final razorpay = Razorpay();
    razorpay.on(Razorpay.EVENT_PAYMENT_SUCCESS, _handlePaymentSuccess);
    razorpay.on(Razorpay.EVENT_PAYMENT_ERROR, _handlePaymentFailure);
    razorpay.on(Razorpay.EVENT_EXTERNAL_WALLET, _handleExternalWallet);
    _razorpay = razorpay;
  }

  void openCheckout({
    required double amount,
    required String eventTitle,
    required String hostName,
    required String userEmail,
    required String userPhone,
    required PaymentSuccessCallback onPaymentSuccess,
    void Function(PaymentFailureResponse response)? onPaymentFailure,
    void Function(ExternalWalletResponse response)? onExternalWallet,
  }) {
    // Ensure Razorpay SDK is initialized
    initialize();
    _successCallback = onPaymentSuccess;
    _failureCallback = onPaymentFailure;
    _walletCallback = onExternalWallet;

    // ---------------------------------------------------------------------
    // 1️⃣ Currency – adjust to match your Razorpay dashboard configuration.
    //    Change 'INR' to 'MYR' (or any other) if your merchant account uses a
    //    different currency.
    const String currency = 'MYR';

    // 2️⃣ Amount – convert to the smallest currency unit (e.g. paise for INR).
    //    Using .toInt() guarantees an integer – Razorpay expects an int value.
    final int amountInSmallestUnit = (amount * 100).toInt();

    // 3️⃣ Prefill – both contact and email must be non‑empty strings.
    //    Provide sensible fallbacks if the caller supplies empty values.
    final String safeContact = (userPhone.isNotEmpty) ? userPhone : '9999999999';
    final String safeEmail = (userEmail.isNotEmpty) ? userEmail : 'buyer@takcurry.com';

    // 4️⃣ Options map – includes a timeout (seconds) for extra safety.
    final Map<String, dynamic> options = <String, dynamic>{
      'key': 'rzp_test_SwHeWjpcb4AmZJ',
      'amount': amountInSmallestUnit,
      'currency': currency,
      'name': 'takCurry',
      'description': 'Entry for $eventTitle hosted by $hostName',
      'prefill': {'contact': safeContact, 'email': safeEmail},
      'theme': {'color': '#E85D04'},
      'timeout': 300, // seconds before checkout auto‑closes
    };

    // Open Razorpay checkout UI.
    _razorpay!.open(options);
  }

  void dispose() {
    _razorpay?.clear();
    _razorpay = null;
    _successCallback = null;
    _failureCallback = null;
    _walletCallback = null;
  }

  void _handlePaymentSuccess(PaymentSuccessResponse response) {
    _successCallback?.call(response);
  }

  void _handlePaymentFailure(PaymentFailureResponse response) {
    _failureCallback?.call(response);
  }

  void _handleExternalWallet(ExternalWalletResponse response) {
    _walletCallback?.call(response);
  }
}
