import 'configuration.dart';

/// Every failure the SDK reports. [code] is stable and safe to branch on —
/// one of [RevFoxErrorCode], or `http_<status>` when the backend answered
/// with an error and no recognisable body. [message] is for people.
class RevFoxException implements Exception {
  const RevFoxException(this.code, this.message, [this.userInfo = const {}]);

  final String code;
  final String message;
  final Map<String, String> userInfo;

  @override
  String toString() => 'RevFoxException($code: $message'
      '${userInfo.isEmpty ? '' : ', $userInfo'})';
}

/// The codes [RevFoxException.code] takes. Both stores report the same code
/// where they have an equivalent failure.
///
/// ```dart
/// try {
///   await RevFox.purchase(product);
/// } on RevFoxException catch (e) {
///   switch (e.code) {
///     case RevFoxErrorCode.productAlreadyPurchased:
///       await RevFox.restorePurchases();
///     case RevFoxErrorCode.networkFailure:
///       showOfflineNotice();
///     default:
///       showError(e.message);
///   }
/// }
/// ```
abstract final class RevFoxErrorCode {
  // Setup and identity.
  static const notInitialized = 'not_initialized';
  static const alreadyInitialized = 'already_initialized';
  static const alreadyAnonymous = 'already_anonymous';
  static const invalidApiKey = 'invalid_api_key';
  static const invalidBaseUrl = 'invalid_base_url';
  static const insecureUrl = 'insecure_url';
  static const invalidCustomerId = 'invalid_customer_id';

  // Products and offers.
  static const packageNotFound = 'package_not_found';
  static const productNotFound = 'product_not_found';
  static const offerNotFound = 'offer_not_found';
  static const storeProductsUnavailable = 'store_products_unavailable';

  /// **iOS.** The customer isn't eligible for the offer.
  static const offerIneligible = 'offer_ineligible';

  /// **iOS.** The App Store refused the offer: its identifier, price or
  /// signature is wrong.
  static const invalidOffer = 'invalid_offer';

  /// **iOS.** A promotional offer and a win-back offer were both passed.
  static const conflictingOffers = 'conflicting_offers';

  // Purchases.
  static const purchaseFailed = 'purchase_failed';
  static const purchaseInProgress = 'purchase_in_progress';
  static const purchasePending = 'purchase_pending';

  /// `purchase` was called with [RevFoxTransactionFinisher.manual].
  static const purchaseUnavailable = 'purchase_unavailable';
  static const productAlreadyPurchased = 'product_already_purchased';

  /// Purchases are turned off: by Screen Time on iOS, or Play Billing isn't
  /// available on the Android device or Google account.
  static const purchaseNotAllowed = 'purchase_not_allowed';

  /// The product isn't sold to this customer, for example in their country.
  static const productUnavailable = 'product_unavailable';

  /// The store had a problem. Retrying later can succeed.
  static const storeProblem = 'store_problem';

  /// **Android.** The device's Play Store is too old for the request.
  static const featureNotSupported = 'feature_not_supported';

  /// **Android.** Play refused the request as malformed, such as a
  /// replacement mode the plan does not allow. A bug to fix, not a message
  /// for the customer.
  static const invalidPurchase = 'invalid_purchase';

  /// **Android.** The subscription passed as `replacing` isn't owned on this
  /// Google account.
  static const oldSubscriptionNotFound = 'old_subscription_not_found';

  /// **iOS.** StoreKit's signature on a transaction didn't verify.
  static const transactionUnverified = 'transaction_unverified';

  /// **iOS, observer mode.** StoreKit has no transaction with that id.
  static const transactionNotFound = 'transaction_not_found';

  // Store sheets and app transaction (iOS).
  static const storeSheetFailed = 'store_sheet_failed';
  static const refundUnavailable = 'refund_unavailable';
  static const appTransactionUnavailable = 'app_transaction_unavailable';
  static const noWindowScene = 'no_window_scene';

  // Backend.
  static const networkFailure = 'network_failure';
  static const invalidResponse = 'invalid_response';
  static const receiptInvalid = 'receipt_invalid';
  static const receiptMalformed = 'receipt_malformed';
  static const receiptExpired = 'receipt_expired';
  static const storeMismatch = 'store_mismatch';
  static const productNotConfigured = 'product_not_configured';

  // The plugin.

  /// The call exists on the other platform only.
  static const unsupportedPlatform = 'unsupported_platform';

  /// **Android.** A purchase or store message needs a foreground activity.
  static const noActivity = 'no_activity';

  /// **iOS.** Saving to the keychain failed.
  static const keychainError = 'keychain_error';
}
