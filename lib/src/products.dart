import 'dart:typed_data';

enum RevFoxProductKind {
  consumable,
  nonConsumable,
  autoRenewableSubscription,
  nonRenewableSubscription,
}

enum RevFoxOfferKind { introductory, promotional }

enum RevFoxOfferPaymentMode { payAsYouGo, payUpFront, freeTrial }

enum RevFoxPeriodUnit { day, week, month, year }

class RevFoxSubscriptionPeriod {
  const RevFoxSubscriptionPeriod({required this.unit, required this.value});

  final RevFoxPeriodUnit unit;
  final int value;

  @override
  String toString() => '$value ${unit.name}';
}

/// Something the store can sell right now, with prices as the store reports
/// them.
///
/// On Android a Play subscription is sold through its base plans, so each
/// base plan is its own product with an id of the form
/// `productId:basePlanId`. One-time products keep their plain id.
class RevFoxProduct {
  const RevFoxProduct({
    required this.id,
    required this.kind,
    required this.title,
    required this.description,
    required this.price,
    required this.displayPrice,
    this.currencyCode,
    this.currencySymbol,
    this.subscriptionPeriod,
    this.subscriptionGroupId,
    required this.isFamilyShareable,
    this.introductoryOffer,
    this.promotionalOffers = const [],
    this.packageId,
  });

  final String id;
  final RevFoxProductKind kind;
  final String title;
  final String description;

  /// The price as a number, for arithmetic such as per-month comparisons.
  /// Show [displayPrice] to people.
  final double price;

  /// The price formatted by the store for the customer's storefront.
  final String displayPrice;
  final String? currencyCode;
  final String? currencySymbol;
  final RevFoxSubscriptionPeriod? subscriptionPeriod;

  /// The App Store subscription group, or on Android the Play subscription
  /// the base plan belongs to.
  final String? subscriptionGroupId;
  final bool isFamilyShareable;

  /// On Android, the offer `purchase` applies when you do not name one.
  final RevFoxOffer? introductoryOffer;
  final List<RevFoxOffer> promotionalOffers;

  /// The RevFox package this product was fetched through with
  /// [RevFox.fetchPackage], or `null` for a product fetched on its own.
  /// Buying the product reports it as the package the customer was shown.
  final String? packageId;

  @override
  String toString() => 'RevFoxProduct($id, $displayPrice)';
}

/// A discounted phase of a subscription.
class RevFoxOffer {
  const RevFoxOffer({
    this.id,
    required this.kind,
    required this.paymentMode,
    required this.price,
    required this.displayPrice,
    required this.period,
    required this.periodCount,
  });

  /// The App Store offer id, or the Play offer id.
  final String? id;
  final RevFoxOfferKind kind;
  final RevFoxOfferPaymentMode paymentMode;
  final double price;
  final String displayPrice;
  final RevFoxSubscriptionPeriod period;
  final int periodCount;
}

/// A package configured on the RevFox dashboard, resolved into the products
/// the store can sell right now.
class RevFoxPackage {
  const RevFoxPackage({
    required this.id,
    this.displayName,
    required this.products,
    this.metadata = const {},
  });

  final String id;
  final String? displayName;
  final List<RevFoxProduct> products;
  final Map<String, String> metadata;
}

/// **iOS only.** An App Store promotional offer, signed by your server.
class RevFoxPromoOffer {
  const RevFoxPromoOffer({
    required this.id,
    required this.keyId,
    required this.nonce,
    required this.signature,
    required this.timestamp,
  });

  final String id;
  final String keyId;

  /// A lowercase or uppercase UUID string.
  final String nonce;
  final Uint8List signature;

  /// Milliseconds since the epoch, as signed.
  final int timestamp;

  Map<String, Object?> toMap() => {
        'id': id,
        'keyId': keyId,
        'nonce': nonce,
        'signature': signature,
        'timestamp': timestamp,
      };
}
