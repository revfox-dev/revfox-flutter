/// Which store environment a purchase was made against.
///
/// Xcode, TestFlight and Play license-tester purchases are all [sandbox].
enum RevFoxEnvironment { production, sandbox }

/// The pricing phase of a purchase's latest period.
enum RevFoxPeriodType {
  /// Full price, or a one-time purchase.
  normal,

  /// A free trial.
  trial,

  /// An introductory price.
  intro,

  /// A promotional offer, offer code or win-back offer, or access granted
  /// from the RevFox panel or server API.
  promotional,

  /// A Google Play prepaid plan.
  prepaid,
}

enum RevFoxOwnershipKind {
  purchased,

  /// Shared through Apple Family Sharing. Never reported on Android.
  familyShared,
}

/// A customer and everything they are entitled to.
class RevFoxCustomer {
  const RevFoxCustomer({
    required this.id,
    required this.isAnonymous,
    required this.benefits,
    required this.purchases,
  });

  final String id;

  /// `true` until `RevFox.logIn` names who is using the app.
  final bool isAnonymous;

  /// The benefits (entitlements) the customer has right now. Branch your
  /// paywall on these.
  final List<String> benefits;

  final List<RevFoxPurchaseStatus> purchases;

  @override
  String toString() =>
      'RevFoxCustomer(id: $id, isAnonymous: $isAnonymous, benefits: $benefits, '
      'purchases: ${purchases.length})';
}

/// The state of one purchase as the backend sees it.
class RevFoxPurchaseStatus {
  const RevFoxPurchaseStatus({
    required this.id,
    required this.productId,
    required this.store,
    required this.environment,
    required this.benefits,
    required this.isActive,
    required this.willRenew,
    required this.inGracePeriod,
    required this.ownership,
    required this.purchasedAt,
    this.renewedAt,
    this.expiresAt,
    this.unsubscribedAt,
    this.billingIssueDetectedAt,
    this.gracePeriodExpiresAt,
    this.periodType = RevFoxPeriodType.normal,
    this.managementUrl,
    this.pendingProductId,
  });

  final String id;
  final String productId;
  final String store;

  /// A sandbox purchase never grants anything in a production build, and the
  /// reverse is equally true.
  final RevFoxEnvironment environment;
  final List<String> benefits;
  final bool isActive;
  final bool willRenew;
  final bool inGracePeriod;
  final RevFoxOwnershipKind ownership;
  final DateTime purchasedAt;
  final DateTime? renewedAt;
  final DateTime? expiresAt;
  final DateTime? unsubscribedAt;
  final DateTime? billingIssueDetectedAt;

  /// When the grace period of a failed renewal ends, while [inGracePeriod] is
  /// true. The customer keeps access until then.
  final DateTime? gracePeriodExpiresAt;

  /// The pricing phase of the latest period: a free trial, an introductory
  /// price, a promotional offer, a prepaid plan, or full price.
  final RevFoxPeriodType periodType;

  /// The store page where the customer manages the subscription, or `null`
  /// for a one-time purchase or access granted from the RevFox panel. A
  /// subscription bought on the other platform links to that platform's
  /// store.
  final Uri? managementUrl;

  /// The product a subscription that will renew changes to at the end of its
  /// period, or `null` without a scheduled change: an App Store downgrade, or
  /// a Google Play deferred plan change (`productId:basePlanId`). Once the
  /// change takes effect, [productId] is the new product.
  final String? pendingProductId;
}

/// The App Tracking Transparency answer, as reported by
/// `ATTrackingManager.trackingAuthorizationStatus`.
enum RevFoxTrackingAuthorizationStatus {
  authorized,
  denied,
  restricted,
  notDetermined,
}
