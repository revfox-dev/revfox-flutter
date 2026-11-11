import 'customer.dart';
import 'products.dart';
import 'purchase.dart';
import 'store.dart';

// Decodes what the native side sends over the method channel. Maps arrive as
// `Map<Object?, Object?>`; enums as the native SDKs' SCREAMING_SNAKE names;
// dates as milliseconds since the epoch; decimals as strings.

typedef Json = Map<Object?, Object?>;

/// `autoRenewableSubscription` → `AUTO_RENEWABLE_SUBSCRIPTION`.
String wireName(Enum value) => value.name
    .replaceAllMapped(RegExp('[A-Z]'), (m) => '_${m[0]}')
    .toUpperCase();

T _enum<T extends Enum>(List<T> values, Object? wire) =>
    values.firstWhere((v) => wireName(v) == wire);

DateTime? _date(Object? millis) => millis == null
    ? null
    : DateTime.fromMillisecondsSinceEpoch((millis as num).toInt());

double _decimal(Object? value) => switch (value) {
      num n => n.toDouble(),
      String s => double.parse(s),
      _ => throw FormatException('not a decimal: $value'),
    };

double? _double(Object? value) => (value as num?)?.toDouble();

List<String> _strings(Object? list) =>
    (list as List<Object?>? ?? const []).cast<String>();

List<T> _list<T>(Object? list, T Function(Json) decode) =>
    (list as List<Object?>? ?? const []).map((e) => decode(e as Json)).toList();

RevFoxCustomer decodeCustomer(Json map) => RevFoxCustomer(
      id: map['id'] as String,
      isAnonymous: map['isAnonymous'] as bool,
      benefits: _strings(map['benefits']),
      purchases: _list(map['purchases'], decodePurchaseStatus),
    );

RevFoxPurchaseStatus decodePurchaseStatus(Json map) => RevFoxPurchaseStatus(
      id: map['id'] as String,
      productId: map['productId'] as String,
      store: map['store'] as String,
      environment: _enum(RevFoxEnvironment.values, map['environment']),
      benefits: _strings(map['benefits']),
      isActive: map['isActive'] as bool,
      willRenew: map['willRenew'] as bool,
      inGracePeriod: map['inGracePeriod'] as bool,
      ownership: _enum(RevFoxOwnershipKind.values, map['ownership']),
      purchasedAt: _date(map['purchasedAt'])!,
      renewedAt: _date(map['renewedAt']),
      expiresAt: _date(map['expiresAt']),
      unsubscribedAt: _date(map['unsubscribedAt']),
      billingIssueDetectedAt: _date(map['billingIssueDetectedAt']),
      gracePeriodExpiresAt: _date(map['gracePeriodExpiresAt']),
      // A value this version does not know is treated as full price.
      periodType: RevFoxPeriodType.values.firstWhere(
          (v) => wireName(v) == map['periodType'],
          orElse: () => RevFoxPeriodType.normal),
      managementUrl: switch (map['managementUrl']) {
        String url => Uri.tryParse(url),
        _ => null,
      },
      pendingProductId: map['pendingProductId'] as String?,
    );

RevFoxSubscriptionPeriod? _period(Object? value) {
  if (value == null) return null;
  final map = value as Json;
  return RevFoxSubscriptionPeriod(
    unit: _enum(RevFoxPeriodUnit.values, map['unit']),
    value: map['value'] as int,
  );
}

RevFoxOffer decodeOffer(Json map) {
  final first = _phase(map);
  final phases = _list(map['phases'], _phase);
  return RevFoxOffer(
    id: map['id'] as String?,
    kind: _enum(RevFoxOfferKind.values, map['kind']),
    paymentMode: first.paymentMode,
    price: first.price,
    displayPrice: first.displayPrice,
    period: first.period,
    periodCount: first.periodCount,
    tags: _strings(map['tags']),
    phases: phases.isEmpty ? [first] : phases,
  );
}

RevFoxOfferPhase _phase(Json map) => RevFoxOfferPhase(
      paymentMode: _enum(RevFoxOfferPaymentMode.values, map['paymentMode']),
      price: _decimal(map['price']),
      displayPrice: map['displayPrice'] as String,
      period: _period(map['period'])!,
      periodCount: map['periodCount'] as int,
    );

RevFoxProduct decodeProduct(Json map) => RevFoxProduct(
      id: map['id'] as String,
      kind: _enum(RevFoxProductKind.values, map['kind']),
      title: map['title'] as String,
      description: map['description'] as String,
      price: _decimal(map['price']),
      displayPrice: map['displayPrice'] as String,
      currencyCode: map['currencyCode'] as String?,
      currencySymbol: map['currencySymbol'] as String?,
      subscriptionPeriod: _period(map['subscriptionPeriod']),
      subscriptionGroupId: map['subscriptionGroupId'] as String?,
      isFamilyShareable: map['isFamilyShareable'] as bool,
      introductoryOffer: map['introductoryOffer'] == null
          ? null
          : decodeOffer(map['introductoryOffer'] as Json),
      promotionalOffers: _list(map['promotionalOffers'], decodeOffer),
      winBackOffers: _list(map['winBackOffers'], decodeOffer),
      packageId: map['packageId'] as String?,
    );

List<RevFoxProduct> decodeProducts(Object? list) => _list(list, decodeProduct);

RevFoxPackage decodePackage(Json map) => RevFoxPackage(
      id: map['id'] as String,
      displayName: map['displayName'] as String?,
      products: decodeProducts(map['products']),
      metadata: (map['metadata'] as Json? ?? const {}).cast<String, String>(),
      packageProducts: _list(map['packageProducts'], decodePackageProduct),
    );

RevFoxPackageProduct decodePackageProduct(Json map) => RevFoxPackageProduct(
      identifier: map['identifier'] as String,
      // A type this version does not know is treated as custom.
      type: RevFoxPackageProductType.values.firstWhere(
          (v) => wireName(v) == map['type'],
          orElse: () => RevFoxPackageProductType.custom),
      displayName: map['displayName'] as String?,
      storeIds: (map['storeIds'] as List<Object?>? ?? const []).cast<String>(),
    );

RevFoxPackages decodePackages(Json map) {
  final all = {
    for (final package in _list(map['all'], decodePackage)) package.id: package,
  };
  return RevFoxPackages(current: all[map['current']], all: all);
}

RevFoxTransaction decodeTransaction(Json map) => RevFoxTransaction(
      id: map['id'] as String,
      originalTransactionId: map['originalTransactionId'] as String,
      customerId: map['customerId'] as String,
      ownerId: map['ownerId'] as String,
      accountId: map['accountId'] as String?,
      environment: map['environment'] as String,
      store: map['store'] as String,
      productId: map['productId'] as String,
      productDisplayName: map['productDisplayName'] as String?,
      country: map['country'] as String?,
      purchasedAt: _date(map['purchasedAt'])!,
      expiresAt: _date(map['expiresAt']),
      price: _double(map['price']),
      priceInPurchasedCurrency: _double(map['priceInPurchasedCurrency']),
      amountPaid: _double(map['amountPaid']),
      currency: map['currency'] as String?,
      type: map['type'] as String,
      renewalNumber: map['renewalNumber'] as int?,
      commissionPercentage: _double(map['commissionPercentage']),
      taxPercentage: _double(map['taxPercentage']),
      benefits: _strings(map['benefits']),
      jws: map['jws'] as String?,
      purchaseToken: map['purchaseToken'] as String?,
    );

List<RevFoxOffer> decodeOffers(Object? list) => _list(list, decodeOffer);

RevFoxPurchaseIntent decodePurchaseIntent(Json map) => RevFoxPurchaseIntent(
      product: decodeProduct(map['product'] as Json),
      offer: map['offer'] == null ? null : decodeOffer(map['offer'] as Json),
    );

RevFoxAppTransaction decodeAppTransaction(Json map) => RevFoxAppTransaction(
      originalAppVersion: map['originalAppVersion'] as String,
      originalPurchaseDate: _date(map['originalPurchaseDate'])!,
      appVersion: map['appVersion'] as String,
      environment: _enum(RevFoxEnvironment.values, map['environment']),
    );

RevFoxRefundRequestStatus decodeRefundRequestStatus(Object? wire) =>
    _enum(RevFoxRefundRequestStatus.values, wire);

RevFoxPurchaseResult decodePurchaseResult(Json map) => switch (map['status']) {
      'success' => RevFoxPurchaseSuccess(
          transaction: decodeTransaction(map['transaction'] as Json),
          customer: decodeCustomer(map['customer'] as Json),
        ),
      'userCancelled' => const RevFoxPurchaseCancelled(),
      'pending' => const RevFoxPurchasePending(),
      final status => throw FormatException('unknown purchase status $status'),
    };
