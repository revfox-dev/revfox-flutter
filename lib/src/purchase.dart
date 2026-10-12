import 'customer.dart';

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

/// What `RevFox.purchase` ended with. Switch over it exhaustively:
///
/// ```dart
/// switch (await RevFox.shared.purchase(product)) {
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
