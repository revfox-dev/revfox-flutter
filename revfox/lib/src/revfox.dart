import 'dart:async';

import 'package:revfox_platform_interface/revfox_platform_interface.dart';

/// The RevFox SDK for Flutter. Everything is static:
///
/// ```dart
/// await RevFox.configure(
///   RevFoxConfiguration(apiKey: '...', baseUrl: 'https://revfox.example.com'),
/// );
/// final package = await RevFox.getPackage('default');
/// final result = await RevFox.purchase(package.products.first);
/// ```
///
/// Every call is forwarded to the native RevFox SDK — StoreKit 2 on iOS, Play
/// Billing on Android — so behaviour matches theirs exactly. Failures are
/// thrown as [RevFoxException].
abstract final class RevFox {
  static RevFoxPlatform get _platform => RevFoxPlatform.instance;

  // region Logging

  /// Minimum level the native SDK logs at. Defaults to [RevFoxLogLevel.info];
  /// set [RevFoxLogLevel.debug] while integrating to see every request and
  /// response. Set it before [configure] to capture startup.
  static Future<void> setLogLevel(RevFoxLogLevel level) =>
      _platform.setLogLevel(level);

  /// Routes native SDK log output into Dart, such as your own logger or crash
  /// reporter, instead of Console / Logcat. Set `null` to restore the
  /// default.
  static Future<void> setLogHandler(RevFoxLogHandler? handler) =>
      _platform.setLogHandler(handler);

  // endregion

  // region Lifecycle

  /// Configures the SDK. Call once, as early in launch as you can.
  ///
  /// Calling it again with the same configuration — as a hot restart does —
  /// is a no-op. A different configuration throws `already_initialized`;
  /// the native SDKs live for the whole process.
  static Future<void> configure(RevFoxConfiguration configuration) =>
      _platform.configure(configuration);

  /// Whether [configure] has been called.
  static Future<bool> get isConfigured => _platform.isConfigured();

  /// The ID of the customer RevFox is running as: yours after [logIn], or the
  /// anonymous one it generated.
  static Future<String?> get customerId => _platform.customerId();

  /// The latest customer snapshot, or `null` before the first one is known.
  static Future<RevFoxCustomer?> getCustomer() => _platform.customer();

  /// The customer, now and every time it changes. Starts with the cached
  /// snapshot when there is one, so a paywall can render before the network
  /// answers. Listen to it as many times as you like.
  static Stream<RevFoxCustomer> get customerUpdates =>
      _platform.customerUpdates();

  static final Map<void Function(RevFoxCustomer),
      StreamSubscription<RevFoxCustomer>> _listeners = {};

  /// Calls [listener] with the customer now and every time it changes, until
  /// [removeCustomerUpdateListener]. The callback form of [customerUpdates].
  static void addCustomerUpdateListener(
      void Function(RevFoxCustomer customer) listener) {
    _listeners[listener]?.cancel();
    _listeners[listener] = customerUpdates.listen(listener);
  }

  /// Stops calling a listener added with [addCustomerUpdateListener].
  static void removeCustomerUpdateListener(
      void Function(RevFoxCustomer customer) listener) {
    _listeners.remove(listener)?.cancel();
  }

  // endregion

  // region Identity

  /// Tells RevFox which of your customers is using the app.
  ///
  /// Call this when someone signs in. Anything bought while the app ran
  /// anonymously is carried over to the customer you name here. If this
  /// throws, RevFox is still running as whoever it was before; calling it
  /// again later carries the same purchases over.
  static Future<RevFoxCustomer> logIn(String customerId) =>
      _platform.logIn(customerId);

  /// Signs the current customer out, leaving RevFox running anonymously
  /// again. Entitlements stop being reported immediately.
  ///
  /// Throws `already_anonymous` if nobody is signed in.
  static Future<void> logOut() => _platform.logOut();

  // endregion

  // region Attributes
  //
  // Attributes describe a customer on the dashboard. App version and locale
  // are reported automatically; everything personal comes from these setters.
  // Values are saved straight away and sent with the next sync, and can be set
  // before `configure`. Passing `null` clears a value.

  /// Sets custom attributes. Keys starting with `$` are reserved for RevFox
  /// and are ignored; use the dedicated setters for those.
  static Future<void> setAttributes(Map<String, String?> attributes) =>
      _platform.setAttributes(attributes);

  /// The customer's email address.
  static Future<void> setEmail(String? email) =>
      _platform.setAttribute('email', email);

  /// The name shown as the customer's profile title.
  static Future<void> setDisplayName(String? displayName) =>
      _platform.setAttribute('displayName', displayName);

  /// In E.164 format, such as `+905551234567`.
  static Future<void> setPhoneNumber(String? phoneNumber) =>
      _platform.setAttribute('phoneNumber', phoneNumber);

  /// The push token for this install.
  ///
  /// On iOS, the APNs device token as a hex string — what
  /// `FirebaseMessaging.instance.getAPNSToken()` returns. On Android, the
  /// Firebase Cloud Messaging registration token.
  static Future<void> setPushToken(String? token) =>
      _platform.setAttribute('pushToken', token);

  /// The IDFA on iOS — only once App Tracking Transparency is authorized — or
  /// the Google advertising id on Android.
  static Future<void> setAdvertisingIdentifier(String? identifier) =>
      _platform.setAttribute('advertisingIdentifier', identifier);

  /// **iOS only**; ignored on Android.
  static Future<void> setTrackingAuthorizationStatus(
          RevFoxTrackingAuthorizationStatus status) =>
      _platform.setAttribute('trackingAuthorizationStatus', status.name);

  /// The attribution network or channel, for example from AppsFlyer or Adjust.
  static Future<void> setMediaSource(String? mediaSource) =>
      _platform.setAttribute('mediaSource', mediaSource);

  /// The attribution campaign.
  static Future<void> setCampaign(String? campaign) =>
      _platform.setAttribute('campaign', campaign);

  /// The attribution ad group or ad set.
  static Future<void> setAdGroup(String? adGroup) =>
      _platform.setAttribute('adGroup', adGroup);

  /// The attribution ad.
  static Future<void> setAd(String? ad) => _platform.setAttribute('ad', ad);

  /// The attribution keyword.
  static Future<void> setKeyword(String? keyword) =>
      _platform.setAttribute('keyword', keyword);

  /// The attribution creative.
  static Future<void> setCreative(String? creative) =>
      _platform.setAttribute('creative', creative);

  // The customer's or install's ID in other tools, so their integrations can
  // send purchase events to the right person. IDs of the install in
  // attribution tools (Adjust, AppsFlyer, Firebase, ...) are kept on sign-out
  // and also collect the device identifiers, unless
  // setAutomaticDeviceIdentifierCollectionEnabled(false); IDs of the user in
  // analytics and messaging tools belong to the customer.

  /// The Adjust device ID (`Adjust.adid`).
  static Future<void> setAdjustID(String? adjustID) =>
      _platform.setAttribute('adjustID', adjustID);

  /// The AppsFlyer ID (`AppsFlyerLib.getAppsFlyerUID`).
  static Future<void> setAppsflyerID(String? appsflyerID) =>
      _platform.setAttribute('appsflyerID', appsflyerID);

  /// The Appstack ID.
  static Future<void> setAppstackID(String? appstackID) =>
      _platform.setAttribute('appstackID', appstackID);

  /// The Facebook SDK's anonymous ID (`AppEvents.anonymousID`).
  static Future<void> setFBAnonymousID(String? fbAnonymousID) =>
      _platform.setAttribute('fbAnonymousID', fbAnonymousID);

  /// The Firebase Analytics app instance ID.
  static Future<void> setFirebaseAppInstanceID(String? firebaseAppInstanceID) =>
      _platform.setAttribute('firebaseAppInstanceID', firebaseAppInstanceID);

  /// The Kochava device ID.
  static Future<void> setKochavaDeviceID(String? kochavaDeviceID) =>
      _platform.setAttribute('kochavaDeviceID', kochavaDeviceID);

  /// The Singular device ID.
  static Future<void> setSingularDeviceID(String? singularDeviceID) =>
      _platform.setAttribute('singularDeviceID', singularDeviceID);

  /// The Tenjin analytics installation ID.
  static Future<void> setTenjinAnalyticsInstallationID(
          String? tenjinAnalyticsInstallationID) =>
      _platform.setAttribute(
          'tenjinAnalyticsInstallationID', tenjinAnalyticsInstallationID);

  /// The Airship channel ID.
  static Future<void> setAirshipChannelID(String? airshipChannelID) =>
      _platform.setAttribute('airshipChannelID', airshipChannelID);

  /// The Amplitude device ID.
  static Future<void> setAmplitudeDeviceID(String? amplitudeDeviceID) =>
      _platform.setAttribute('amplitudeDeviceID', amplitudeDeviceID);

  /// The Amplitude user ID.
  static Future<void> setAmplitudeUserID(String? amplitudeUserID) =>
      _platform.setAttribute('amplitudeUserID', amplitudeUserID);

  /// The Mixpanel distinct ID.
  static Future<void> setMixpanelDistinctID(String? mixpanelDistinctID) =>
      _platform.setAttribute('mixpanelDistinctID', mixpanelDistinctID);

  /// The mParticle ID (MPID).
  static Future<void> setMparticleID(String? mparticleID) =>
      _platform.setAttribute('mparticleID', mparticleID);

  /// The OneSignal ID.
  static Future<void> setOnesignalID(String? onesignalID) =>
      _platform.setAttribute('onesignalID', onesignalID);

  /// The OneSignal external user ID.
  static Future<void> setOnesignalUserID(String? onesignalUserID) =>
      _platform.setAttribute('onesignalUserID', onesignalUserID);

  /// The CleverTap ID.
  static Future<void> setCleverTapID(String? cleverTapID) =>
      _platform.setAttribute('cleverTapID', cleverTapID);

  /// The PostHog distinct ID.
  static Future<void> setPostHogUserID(String? postHogUserID) =>
      _platform.setAttribute('postHogUserID', postHogUserID);

  /// The Customer.io ID.
  static Future<void> setCustomerioID(String? customerioID) =>
      _platform.setAttribute('customerioID', customerioID);

  /// The Iterable user ID.
  static Future<void> setIterableUserID(String? iterableUserID) =>
      _platform.setAttribute('iterableUserID', iterableUserID);

  /// The Iterable campaign that led to the purchase.
  static Future<void> setIterableCampaignID(String? iterableCampaignID) =>
      _platform.setAttribute('iterableCampaignID', iterableCampaignID);

  /// The Iterable template that led to the purchase.
  static Future<void> setIterableTemplateID(String? iterableTemplateID) =>
      _platform.setAttribute('iterableTemplateID', iterableTemplateID);

  /// The Braze user alias name; set with [setBrazeAliasLabel].
  static Future<void> setBrazeAliasName(String? brazeAliasName) =>
      _platform.setAttribute('brazeAliasName', brazeAliasName);

  /// The Braze user alias label; set with [setBrazeAliasName].
  static Future<void> setBrazeAliasLabel(String? brazeAliasLabel) =>
      _platform.setAttribute('brazeAliasLabel', brazeAliasLabel);

  /// Sends the device's identifiers, for matching the customer in attribution
  /// and ad tools: the IP address and device model and OS version, plus on
  /// iOS the IDFV, and the IDFA with the tracking answer when the app links
  /// AdSupport and the user allowed tracking; on Android the Google
  /// advertising ID, when the app includes
  /// `com.google.android.gms:play-services-ads-identifier` and the user has
  /// not opted out. Off unless called.
  static Future<void> collectDeviceIdentifiers() =>
      _platform.collectDeviceIdentifiers();

  /// Whether setting an install's ID in an attribution tool, such as
  /// [setAdjustID] or [setAppsflyerID], also sends the device's identifiers,
  /// as [collectDeviceIdentifiers] does. On by default.
  static Future<void> setAutomaticDeviceIdentifierCollectionEnabled(
          bool enabled) =>
      _platform.setAutomaticDeviceIdentifierCollectionEnabled(enabled);

  /// Turns on Apple Search Ads attribution. **iOS only**; ignored on
  /// Android.
  ///
  /// Once per install, RevFox gets an attribution token from Apple's
  /// AdServices framework and sends it to the backend, which records the
  /// Apple Search Ads campaign, ad group and keyword on the customer. Enable
  /// Apple Search Ads under Integrations on the dashboard too. No App
  /// Tracking Transparency consent is needed. Call it on launch.
  static Future<void> enableAdServicesAttributionTokenCollection() =>
      _platform.enableAdServicesAttributionTokenCollection();

  // endregion

  // region Products

  /// Resolves a package configured on the RevFox dashboard into the products
  /// the store can sell right now. Prices always come from the store.
  static Future<RevFoxPackage> getPackage(String id) =>
      _platform.getPackage(id);

  /// Every package configured for this app, and the one marked current on the
  /// dashboard. Show [RevFoxPackages.current] on the paywall to change what it
  /// offers from the dashboard, without an app update.
  static Future<RevFoxPackages> getPackages() => _platform.getPackages();

  /// Fetches products from the store. Ids the store does not know about are
  /// dropped, so the result can be shorter than [ids]; order follows [ids].
  ///
  /// On Android a subscription id may name one base plan,
  /// `productId:basePlanId`, or the whole subscription, which returns every
  /// base plan it has.
  static Future<List<RevFoxProduct>> getProducts(List<String> ids) =>
      _platform.getProducts(ids);

  // endregion

  // region Purchases

  /// Buys a product and reports it to the backend.
  ///
  /// The store is the authority on whether a purchase happened: once it
  /// approves one, this returns [RevFoxPurchaseSuccess] even if the backend
  /// could not be reached. A purchase is never reported as failed because of
  /// a network problem.
  ///
  /// Not available with [RevFoxTransactionFinisher.manual]; throws
  /// `purchase_unavailable`.
  ///
  /// - [product]: from [getProducts] or [getPackage].
  /// - [offer]: one of the product's offers. Without it the
  ///   [RevFoxProduct.introductoryOffer] applies, if any.
  ///   - Android: any of its Play offers.
  ///   - iOS: a [RevFoxProduct.promotionalOffers] entry, which the RevFox
  ///     backend signs with the app's In-App Purchase key, or one of
  ///     [eligibleWinBackOffers]. Can't be combined with [promoOffer].
  /// - [promoOffer]: **iOS.** A promotional offer signed by your own server.
  /// - [appAccountToken]: **iOS.** A UUID tying the purchase to your own
  ///   account. Defaults to the anonymous customer id.
  /// - [obfuscatedAccountId]: **Android.** Ties the purchase to your own
  ///   account. Defaults to the anonymous customer id. No personal data.
  /// - [isPersonalizedPrice]: **Android.** Set when the price was
  ///   personalised by automated decision-making, so Google Play shows the
  ///   disclosure EU law requires.
  /// - [replacing]: **Android.** The subscription this one replaces, for an
  ///   upgrade, downgrade or base plan switch. Without it Google Play starts
  ///   a second subscription and bills for both. Throws
  ///   [RevFoxErrorCode.oldSubscriptionNotFound] when this Google account
  ///   doesn't own it.
  static Future<RevFoxPurchaseResult> purchase(
    RevFoxProduct product, {
    RevFoxOffer? offer,
    RevFoxPromoOffer? promoOffer,
    String? appAccountToken,
    String? obfuscatedAccountId,
    bool isPersonalizedPrice = false,
    RevFoxSubscriptionReplacement? replacing,
  }) =>
      _platform.purchase(
        product,
        offer: offer,
        promoOffer: promoOffer,
        appAccountToken: appAccountToken,
        obfuscatedAccountId: obfuscatedAccountId,
        isPersonalizedPrice: isPersonalizedPrice,
        replacing: replacing,
      );

  /// **iOS 18 and later.** The win-back offers this customer can redeem on
  /// [product], best first. Buy one with `purchase(product, offer: offer)`.
  /// Usually empty for someone subscribed now or never subscribed. Always
  /// empty on Android, where Play lists win-back offers with the others.
  static Future<List<RevFoxOffer>> eligibleWinBackOffers(
          RevFoxProduct product) =>
      _platform.eligibleWinBackOffers(product);

  /// Whether this customer can get [product]'s introductory offer (a free
  /// trial or an introductory price) right now, asking the store again.
  ///
  /// A product's `introductoryOffer` is already only set when the customer
  /// was eligible as it was fetched; use this to check again later, such as
  /// after a purchase. On iOS Apple allows one per subscription group. On
  /// Android it is whether Play lists an offer with a free or discounted
  /// phase on the base plan. Always `false` for one-time products.
  static Future<bool> isEligibleForIntroOffer(RevFoxProduct product) =>
      _platform.isEligibleForIntroOffer(product);

  /// **iOS 16.4 and later.** Purchases the customer started on the App
  /// Store, from a promoted in-app purchase or an in-app event. Listen from
  /// launch and buy each one when the app is ready to:
  ///
  /// ```dart
  /// RevFox.purchaseIntents.listen((intent) async {
  ///   await RevFox.purchase(intent.product, offer: intent.offer);
  /// });
  /// ```
  ///
  /// An intent that arrived before anyone listened goes to the first
  /// listener. Never emits on Android.
  static Stream<RevFoxPurchaseIntent> get purchaseIntents =>
      _platform.purchaseIntents();

  /// Re-attaches purchases the customer already owns to this install. Wire
  /// your "Restore Purchases" button to this.
  ///
  /// A customer with no purchases means the store reported nothing to
  /// restore, which is an answer rather than a failure.
  static Future<RevFoxCustomer> restorePurchases() =>
      _platform.restorePurchases();

  /// **iOS, observer mode.** Reports a StoreKit transaction your own code
  /// obtained, by its transaction id — for example
  /// `PurchaseDetails.purchaseID` from `in_app_purchase`. RevFox verifies and
  /// records it, and never finishes it.
  ///
  /// Throws `transaction_not_found` when StoreKit has no transaction with
  /// that id on this device.
  static Future<RevFoxCustomer> submitAppStoreTransaction(
          String transactionId) =>
      _platform.submitAppStoreTransaction(transactionId);

  /// **Android, observer mode.** Reports a Play purchase your own code
  /// obtained, once its state is `PURCHASED`. Pass the purchase's
  /// `originalJson` and `signature` — with `in_app_purchase`, both are on
  /// `GooglePlayPurchaseDetails.billingClientPurchase`. RevFox records it, and
  /// never acknowledges or consumes it.
  static Future<RevFoxCustomer> submitPlayStorePurchase(
          {required String originalJson, required String signature}) =>
      _platform.submitPlayStorePurchase(
          originalJson: originalJson, signature: signature);

  // endregion

  // region Store UI

  /// Shows the store's messages for the customer, when
  /// [RevFoxConfiguration.showStoreMessagesAutomatically] is `false`.
  ///
  /// On iOS 16 and later, the StoreKit messages held since launch, oldest
  /// first, limited to [types] when given. On Android, Google Play's in-app
  /// messages, such as a declined payment the customer can fix there; Play
  /// decides whether there is one, and [types] is ignored.
  static Future<void> showStoreMessages({Set<RevFoxStoreMessageType>? types}) =>
      _platform.showStoreMessages(types);

  /// **iOS.** Shows Apple's sheet for redeeming a subscription offer code. A
  /// redeemed code arrives through [customerUpdates].
  static Future<void> presentOfferCodeRedeemSheet() =>
      _platform.presentOfferCodeRedeemSheet();

  /// Shows where the customer manages their subscriptions: Apple's sheet on
  /// iOS, Google Play's subscriptions page on Android. Changes reach RevFox
  /// through the store; the customer is refreshed when the sheet closes on
  /// iOS, and when the app returns to the foreground on Android.
  ///
  /// [subscriptionGroupId] opens one subscription: a
  /// [RevFoxProduct.subscriptionGroupId], on iOS 17 and later or on Android.
  static Future<void> showManageSubscriptions({String? subscriptionGroupId}) =>
      _platform.showManageSubscriptions(
          subscriptionGroupId: subscriptionGroupId);

  /// **iOS.** Shows Apple's sheet for asking a refund of an App Store
  /// [purchase] from [RevFoxCustomer.purchases]. Apple decides, usually
  /// within 48 hours; a granted refund reaches [customerUpdates].
  static Future<RevFoxRefundRequestStatus> beginRefundRequest(
          RevFoxPurchaseStatus purchase) =>
      _platform.beginRefundRequest(purchase);

  /// **iOS 16 and later.** When and in which version this Apple ID first got
  /// the app. The first read can show an App Store sign-in, so call it only
  /// when you need it.
  static Future<RevFoxAppTransaction> appTransaction() =>
      _platform.appTransaction();

  // endregion
}
