/// Which store environment a purchase was made against.
///
/// Xcode, TestFlight and Play license-tester purchases are all [sandbox].
enum RevFoxEnvironment { production, sandbox }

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
}

/// The App Tracking Transparency answer, as reported by
/// `ATTrackingManager.trackingAuthorizationStatus`.
enum RevFoxTrackingAuthorizationStatus {
  authorized,
  denied,
  restricted,
  notDetermined,
}
