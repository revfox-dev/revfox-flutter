import 'dart:typed_data';

enum RevFoxProductKind {
  consumable,
  nonConsumable,
  autoRenewableSubscription,
  nonRenewableSubscription,
}

enum RevFoxOfferKind {
  introductory,
  promotional,

  /// **iOS 18 and later.** For customers whose subscription lapsed.
  winBack,
}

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
    this.winBackOffers = const [],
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

  /// The offer `purchase` applies when you do not name one, or `null` when
  /// the customer is not eligible for any.
  ///
  /// On iOS, the App Store introductory offer, present only while the
  /// customer is eligible. On Android, the eligible Play offer with the
  /// longest free trial, then the one that costs least before the base price.
  final RevFoxOffer? introductoryOffer;

  /// On iOS, the App Store promotional offers; pass one to `purchase` and the
  /// RevFox backend signs it. On Android, the other eligible Play offers.
  final List<RevFoxOffer> promotionalOffers;

  /// **iOS 18 and later.** Every win-back offer configured for the product,
  /// eligible or not. Ask `RevFox.eligibleWinBackOffers` which ones the
  /// customer can redeem. Always empty on Android.
  final List<RevFoxOffer> winBackOffers;

  /// Whether a purchase applies an introductory offer, as of when the product
  /// was fetched. The stores already leave out offers the customer can't take,
  /// so this is `introductoryOffer != null`. `RevFox.isEligibleForIntroOffer`
  /// asks the store again.
  bool get isEligibleForIntroOffer => introductoryOffer != null;

  /// The RevFox package this product was fetched through with
  /// `RevFox.getPackage`, or `null` for a product fetched on its own.
  /// Buying the product reports it as the package the customer was shown.
  final String? packageId;

  @override
  String toString() => 'RevFoxProduct($id, $displayPrice)';
}

/// A discounted start to a subscription. The top-level price fields describe
/// its first phase; [phases] has all of them.
class RevFoxOffer {
  const RevFoxOffer({
    this.id,
    required this.kind,
    required this.paymentMode,
    required this.price,
    required this.displayPrice,
    required this.period,
    required this.periodCount,
    this.tags = const [],
    this.phases = const [],
  });

  /// The App Store offer id, or the Play offer id.
  final String? id;
  final RevFoxOfferKind kind;
  final RevFoxOfferPaymentMode paymentMode;
  final double price;
  final String displayPrice;
  final RevFoxSubscriptionPeriod period;
  final int periodCount;

  /// **Android.** The offer's tags from Play Console. Always empty on iOS.
  final List<String> tags;

  /// Every discounted phase, in order, before the base price applies. One on
  /// iOS; up to two on Android, such as a free week and then three months at
  /// half price.
  final List<RevFoxOfferPhase> phases;
}

/// One discounted phase of a [RevFoxOffer].
class RevFoxOfferPhase {
  const RevFoxOfferPhase({
    required this.paymentMode,
    required this.price,
    required this.displayPrice,
    required this.period,
    required this.periodCount,
  });

  final RevFoxOfferPaymentMode paymentMode;
  final double price;
  final String displayPrice;
  final RevFoxSubscriptionPeriod period;

  /// How many [period]s the phase lasts.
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
    this.packageProducts = const [],
  });

  final String id;
  final String? displayName;

  /// The store products the package sells, as the store returned them. On
  /// Android, each subscription base plan is one product.
  final List<RevFoxProduct> products;

  /// Text set on the package on the dashboard, such as a paywall's title.
  final Map<String, String> metadata;

  /// The package's products as configured on the dashboard, with their types.
  /// Look products up with [productOfType], [productWithIdentifier] or
  /// shorthands such as [monthly].
  final List<RevFoxPackageProduct> packageProducts;

  /// The store product of the package's product of this [type], or `null`
  /// when it has none or the store did not return it.
  RevFoxProduct? productOfType(RevFoxPackageProductType type) =>
      _storeProduct(packageProducts.where((p) => p.type == type));

  /// As [productOfType], by identifier: `monthly`, or a custom product's
  /// identifier.
  RevFoxProduct? productWithIdentifier(String identifier) =>
      _storeProduct(packageProducts.where((p) => p.identifier == identifier));

  RevFoxProduct? get monthly => productOfType(RevFoxPackageProductType.monthly);
  RevFoxProduct? get annual => productOfType(RevFoxPackageProductType.annual);
  RevFoxProduct? get sixMonth =>
      productOfType(RevFoxPackageProductType.sixMonth);
  RevFoxProduct? get threeMonth =>
      productOfType(RevFoxPackageProductType.threeMonth);
  RevFoxProduct? get twoMonth =>
      productOfType(RevFoxPackageProductType.twoMonth);
  RevFoxProduct? get weekly => productOfType(RevFoxPackageProductType.weekly);
  RevFoxProduct? get lifetime =>
      productOfType(RevFoxPackageProductType.lifetime);

  RevFoxProduct? _storeProduct(Iterable<RevFoxPackageProduct> matches) {
    if (matches.isEmpty) return null;
    final storeIds = matches.first.storeIds;
    for (final storeId in storeIds) {
      for (final product in products) {
        // A Play subscription linked as a whole matches each of its base
        // plans, which are named `productId:basePlanId`.
        if (product.id == storeId || product.id.split(':').first == storeId) {
          return product;
        }
      }
    }
    return null;
  }
}

/// The role a product has in its package, set on the RevFox dashboard. A
/// package has at most one product of each type except [custom].
enum RevFoxPackageProductType {
  monthly,
  annual,
  sixMonth,
  threeMonth,
  twoMonth,
  weekly,
  lifetime,

  /// Anything else, such as a consumable, found by its identifier.
  custom,
}

/// One of a package's products as configured on the RevFox dashboard: what it
/// is called and which store products it sells in this app. The products
/// themselves, with prices, are in [RevFoxPackage.products].
class RevFoxPackageProduct {
  const RevFoxPackageProduct({
    required this.identifier,
    required this.type,
    this.displayName,
    required this.storeIds,
  });

  /// How the package names the product: the type's name in lower case for
  /// the standard types (`monthly`, `annual`, `six_month`, …), or the
  /// identifier set on the dashboard for a custom product.
  final String identifier;
  final RevFoxPackageProductType type;
  final String? displayName;

  /// The store product ids linked to the product. On Android, a subscription
  /// base plan is `productId:basePlanId`.
  final List<String> storeIds;
}

/// Every package configured for the app, and the one marked current on the
/// RevFox dashboard. Returned by `RevFox.getPackages`.
class RevFoxPackages {
  const RevFoxPackages({required this.current, required this.all});

  /// The package marked current, or `null` when there is none or it sells
  /// nothing the store returned.
  final RevFoxPackage? current;

  /// Every package by identifier, the current one included.
  final Map<String, RevFoxPackage> all;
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
