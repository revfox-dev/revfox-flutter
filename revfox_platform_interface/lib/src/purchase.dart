import 'customer.dart';
import 'errors.dart';
import 'products.dart';

/// A transaction as the backend recorded it, or as the device saw it when the
/// backend could not be reached.
class RevFoxTransaction {
  const RevFoxTransaction({
    required this.id,
    required this.originalTransactionId,
    required this.customerId,
    required this.ownerId,
    this.accountId,
    required this.environment,
    required this.store,
    required this.productId,
    this.productDisplayName,
    this.country,
    required this.purchasedAt,
    this.expiresAt,
    this.price,
    this.priceInPurchasedCurrency,
    this.amountPaid,
    this.currency,
    required this.type,
    this.renewalNumber,
    this.commissionPercentage,
    this.taxPercentage,
    required this.benefits,
    this.jws,
    this.purchaseToken,
  });

  final String id;
  final String originalTransactionId;
  final String customerId;
  final String ownerId;
  final String? accountId;
  final String environment;
  final String store;
  final String productId;
  final String? productDisplayName;
  final String? country;
  final DateTime purchasedAt;
  final DateTime? expiresAt;
  final double? price;
  final double? priceInPurchasedCurrency;
  final double? amountPaid;
  final String? currency;
  final String type;
  final int? renewalNumber;
  final double? commissionPercentage;
  final double? taxPercentage;
  final List<String> benefits;

  /// **iOS only.** The signed StoreKit transaction.
  final String? jws;

  /// **Android only.** The Play purchase token the backend verified.
  final String? purchaseToken;
}

/// **Android.** Replaces a subscription the customer already has, for an
/// upgrade, downgrade or base plan switch. Without it Google Play starts a
/// second subscription and bills for both. On iOS the App Store handles plan
/// changes within a subscription group itself.
class RevFoxSubscriptionReplacement {
  const RevFoxSubscriptionReplacement({
    required this.oldProductId,
    required this.mode,
  });

  /// The subscription being replaced: `productId` or `productId:basePlanId`,
  /// as `RevFoxPurchaseStatus.productId` reports it.
  final String oldProductId;
  final RevFoxReplacementMode mode;

  Map<String, Object?> toMap() =>
      {'oldProductId': oldProductId, 'mode': _snake(mode.name)};
}

/// When a plan change takes effect and how it is charged. Google Play decides
/// which modes each change allows; switching to a prepaid plan allows only
/// [chargeFullPrice]. A mode it refuses throws
/// [RevFoxErrorCode.invalidPurchase].
enum RevFoxReplacementMode {
  /// Now. The unused time is credited towards the new plan.
  withTimeProration,

  /// Now, charging the price difference for the rest of the period.
  chargeProratedPrice,

  /// Now, charging the new plan's full price.
  chargeFullPrice,

  /// Now. The new price applies from the next renewal.
  withoutProration,

  /// At the next renewal. The purchase succeeds now, but the customer keeps
  /// the old plan's benefits until then.
  deferred,
}

String _snake(String name) =>
    name.replaceAllMapped(RegExp('[A-Z]'), (m) => '_${m[0]}').toUpperCase();

/// **iOS.** A purchase the customer started on the App Store, from a promoted
/// in-app purchase or an in-app event. Nothing is bought until you call
/// `RevFox.purchase(intent.product, offer: intent.offer)`.
class RevFoxPurchaseIntent {
  const RevFoxPurchaseIntent({required this.product, this.offer});

  final RevFoxProduct product;

  /// The offer the App Store promoted with the product, on iOS 18 and later.
  final RevFoxOffer? offer;
}

/// What `RevFox.purchase` ended with. Switch over it exhaustively:
///
/// ```dart
/// switch (await RevFox.purchase(product)) {
///   case RevFoxPurchaseSuccess(:final customer):
///     unlock(customer.benefits);
///   case RevFoxPurchaseCancelled():
///     break;
///   case RevFoxPurchasePending():
///     showPendingNotice();
/// }
/// ```
sealed class RevFoxPurchaseResult {
  const RevFoxPurchaseResult();
}

/// The store approved the purchase. This is returned even if the backend
/// could not be reached; the customer is then derived from what the device
/// can prove and the purchase is reported on a later launch.
final class RevFoxPurchaseSuccess extends RevFoxPurchaseResult {
  const RevFoxPurchaseSuccess({
    required this.transaction,
    required this.customer,
  });

  final RevFoxTransaction transaction;
  final RevFoxCustomer customer;
}

final class RevFoxPurchaseCancelled extends RevFoxPurchaseResult {
  const RevFoxPurchaseCancelled();
}

/// The payment needs the customer to finish it elsewhere, such as Ask to Buy
/// or cash at a store. It arrives through `RevFox.customerUpdates` once it
/// completes.
final class RevFoxPurchasePending extends RevFoxPurchaseResult {
  const RevFoxPurchasePending();
}
