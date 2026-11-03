import 'customer.dart';

/// Why the App Store wants to show the customer a message. **iOS**; Google
/// Play's in-app messages have no types.
enum RevFoxStoreMessageType {
  /// A renewal failed; the customer can update their payment method.
  billingIssue,

  /// A subscription's price is going up and needs the customer's consent.
  priceIncreaseConsent,

  /// A win-back offer for a lapsed subscriber. iOS 18 and later.
  winBackOffer,

  /// Any other reason.
  generic,
}

/// What the customer did on the refund request sheet.
enum RevFoxRefundRequestStatus {
  /// The request went to Apple, which decides the refund.
  success,
  userCancelled,
}

/// **iOS 16 and later.** Apple's signed record of this Apple ID getting the
/// app.
class RevFoxAppTransaction {
  const RevFoxAppTransaction({
    required this.originalAppVersion,
    required this.originalPurchaseDate,
    required this.appVersion,
    required this.environment,
  });

  /// The `CFBundleVersion` the customer first downloaded. Apps that moved
  /// from paid to subscriptions compare it to keep paying customers' access.
  /// Always `"1.0"` in the sandbox.
  final String originalAppVersion;
  final DateTime originalPurchaseDate;

  /// The `CFBundleVersion` installed now.
  final String appVersion;
  final RevFoxEnvironment environment;
}
