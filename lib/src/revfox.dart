import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'codec.dart';
import 'configuration.dart';
import 'customer.dart';
import 'errors.dart';
import 'logging.dart';
import 'products.dart';
import 'purchase.dart';
import 'version.dart';

/// The SDK's entry point. Use [shared]:
///
/// ```dart
/// await RevFox.shared.initialize(
///   RevFoxConfiguration(apiKey: '...', baseUrl: 'https://revfox.example.com'),
/// );
/// ```
///
/// Every call is forwarded to the native RevFox SDK — StoreKit 2 on iOS, Play
/// Billing on Android — so behaviour matches theirs exactly. Failures are
/// thrown as [RevFoxException].
class RevFox {
  @visibleForTesting
  RevFox.withChannels(this._methods, this._events) {
    _methods.setMethodCallHandler(_handleNativeCall);
  }

  static final RevFox shared = RevFox.withChannels(
    const MethodChannel('revfox_flutter'),
    const EventChannel('revfox_flutter/customer_updates'),
  );

  final MethodChannel _methods;
  final EventChannel _events;

  // One native subscription, shared by every Dart listener. The native side
  // holds a single event sink per channel, so a second
  // `receiveBroadcastStream()` would steal the first one's events.
  late final Stream<RevFoxCustomer> _nativeUpdates = _events
      .receiveBroadcastStream()
      .map((event) => decodeCustomer(event as Json));

  // region Logging

  static RevFoxLogHandler? _logHandler;

  /// Minimum level the native SDK logs at. Defaults to [RevFoxLogLevel.info];
  /// set [RevFoxLogLevel.debug] while integrating to see every request and
  /// response. Set it before [initialize] to capture startup.
  static Future<void> setLogLevel(RevFoxLogLevel level) => shared._invoke(
        'setLogLevel',
        {'level': level.name.toUpperCase()},
      );

  /// Routes native SDK log output into Dart, such as your own logger or crash
  /// reporter, instead of Console / Logcat. Set `null` to restore the
  /// default.
  static Future<void> setLogHandler(RevFoxLogHandler? handler) {
    _logHandler = handler;
    return shared._invoke('setLogHandlerEnabled', {'enabled': handler != null});
  }

  Future<Object?> _handleNativeCall(MethodCall call) async {
    if (call.method == 'onLog') {
      final args = call.arguments as Json;
      final level = RevFoxLogLevel.values.byName(
        (args['level'] as String).toLowerCase(),
      );
      _logHandler?.call(level, args['message'] as String);
    }
    return null;
  }

  // endregion

  // region Lifecycle

  /// Configures the SDK. Call once, as early in launch as you can.
  ///
  /// Calling it again with the same configuration — as a hot restart does —
  /// is a no-op. A different configuration throws `already_initialized`;
  /// the native SDKs live for the whole process.
  Future<void> initialize(RevFoxConfiguration configuration) =>
      _invoke('initialize', {
        ...configuration.toMap(),
        // Customers report this plugin's version, not the native SDK's alone.
        'sdkVersion': revfoxFlutterVersion,
      });

  Future<bool> get isInitialized async =>
      await _invoke<bool>('isInitialized') ?? false;

  Future<String?> get currentCustomerId => _invoke<String>('currentCustomerId');

  /// The latest customer snapshot, or `null` before the first one is known.
  Future<RevFoxCustomer?> get currentCustomer async {
    final map = await _invoke<Json>('currentCustomer');
    return map == null ? null : decodeCustomer(map);
  }

  /// The customer, now and every time it changes. Starts with the cached
  /// snapshot when there is one, so a paywall can render before the network
  /// answers.
  ///
  /// Each listener gets its own subscription; listen to it as many times as
  /// you like. A listener can see the same snapshot twice when an update
  /// lands while it subscribes.
  Stream<RevFoxCustomer> get customerUpdates {
    StreamSubscription<RevFoxCustomer>? subscription;
    late final StreamController<RevFoxCustomer> controller;
    controller = StreamController<RevFoxCustomer>(
      onListen: () async {
        var received = false;
        subscription = _nativeUpdates.listen(
          (customer) {
            received = true;
            controller.add(customer);
          },
          onError: controller.addError,
        );
        // The shared native stream only replays the current customer to its
        // first listener; later ones are caught up here.
        final current = await currentCustomer;
        if (!received && current != null && !controller.isClosed) {
          controller.add(current);
        }
      },
      onCancel: () => subscription?.cancel(),
    );
    return controller.stream;
  }

  // endregion

  // region Identity

  /// Tells RevFox which of your customers is using the app.
  ///
  /// Call this when someone signs in. Anything bought while the app ran
  /// anonymously is carried over to the customer you name here. If this
  /// throws, RevFox is still running as whoever it was before; calling it
  /// again later carries the same purchases over.
  Future<RevFoxCustomer> setCustomer(String id) async =>
      decodeCustomer((await _invoke<Json>('setCustomer', {'id': id}))!);

  /// Signs the current customer out, leaving RevFox running anonymously
  /// again. Entitlements stop being reported immediately.
  ///
  /// Throws `already_anonymous` if nobody is signed in.
  Future<void> clearCustomer() => _invoke('clearCustomer');

  // endregion

  // region Attributes
  //
  // Attributes describe a customer on the dashboard. Device, app version and
  // locale are reported automatically; everything personal comes from these
  // setters. Values are saved straight away and sent with the next sync, and
  // can be set before `initialize`. Passing `null` clears a value.

  /// Sets custom attributes. Keys starting with `$` are reserved for RevFox
  /// and are ignored; use the dedicated setters for those.
  Future<void> setAttributes(Map<String, String?> attributes) =>
      _invoke('setAttributes', {'attributes': attributes});

  Future<void> setEmail(String? email) => _setAttribute('email', email);

  /// The name shown as the customer's profile title.
  Future<void> setDisplayName(String? displayName) =>
      _setAttribute('displayName', displayName);

  /// In E.164 format, such as `+905551234567`.
  Future<void> setPhoneNumber(String? phoneNumber) =>
      _setAttribute('phoneNumber', phoneNumber);

  /// The push token for this install.
  ///
  /// On iOS, the APNs device token as a hex string — what
  /// `FirebaseMessaging.instance.getAPNSToken()` returns. On Android, the
  /// Firebase Cloud Messaging registration token.
  Future<void> setPushToken(String? token) => _setAttribute('pushToken', token);

  /// The IDFA on iOS — only once App Tracking Transparency is authorized — or
  /// the Google advertising id on Android.
  Future<void> setAdvertisingIdentifier(String? identifier) =>
      _setAttribute('advertisingIdentifier', identifier);

  /// **iOS only**; ignored on Android.
  Future<void> setTrackingAuthorizationStatus(
    RevFoxTrackingAuthorizationStatus status,
  ) =>
      _setAttribute('trackingAuthorizationStatus', status.name);

  /// The attribution network or channel, for example from AppsFlyer or
  /// Adjust.
  Future<void> setMediaSource(String? mediaSource) =>
      _setAttribute('mediaSource', mediaSource);

  Future<void> setCampaign(String? campaign) =>
      _setAttribute('campaign', campaign);

  /// The attribution ad group or ad set.
  Future<void> setAdGroup(String? adGroup) => _setAttribute('adGroup', adGroup);

  /// The attribution ad or creative.
  Future<void> setAd(String? ad) => _setAttribute('ad', ad);

  /// The attribution keyword, for example from Apple Search Ads.
  Future<void> setKeyword(String? keyword) => _setAttribute('keyword', keyword);

  /// The attribution creative.
  Future<void> setCreative(String? creative) =>
      _setAttribute('creative', creative);

  // The customer's or install's ID in other tools, so their integrations can
  // send purchase events to the right person. IDs of the install in
  // attribution tools (Adjust, AppsFlyer, Firebase, ...) are kept on sign-out;
  // IDs of the user in analytics and messaging tools belong to the customer.

  /// The Adjust device ID (`Adjust.adid`).
  Future<void> setAdjustID(String? adjustID) =>
      _setAttribute('adjustID', adjustID);

  /// The AppsFlyer ID (`AppsFlyerLib.getAppsFlyerUID`).
  Future<void> setAppsflyerID(String? appsflyerID) =>
      _setAttribute('appsflyerID', appsflyerID);

  /// The Appstack ID.
  Future<void> setAppstackID(String? appstackID) =>
      _setAttribute('appstackID', appstackID);

  /// The Facebook SDK's anonymous ID (`AppEvents.anonymousID`).
  Future<void> setFBAnonymousID(String? fbAnonymousID) =>
      _setAttribute('fbAnonymousID', fbAnonymousID);

  /// The Firebase Analytics app instance ID.
  Future<void> setFirebaseAppInstanceID(String? firebaseAppInstanceID) =>
      _setAttribute('firebaseAppInstanceID', firebaseAppInstanceID);

  /// The Kochava device ID.
  Future<void> setKochavaDeviceID(String? kochavaDeviceID) =>
      _setAttribute('kochavaDeviceID', kochavaDeviceID);

  /// The Singular device ID.
  Future<void> setSingularDeviceID(String? singularDeviceID) =>
      _setAttribute('singularDeviceID', singularDeviceID);

  /// The Tenjin analytics installation ID.
  Future<void> setTenjinAnalyticsInstallationID(
          String? tenjinAnalyticsInstallationID) =>
      _setAttribute(
          'tenjinAnalyticsInstallationID', tenjinAnalyticsInstallationID);

  /// The Airship channel ID.
  Future<void> setAirshipChannelID(String? airshipChannelID) =>
      _setAttribute('airshipChannelID', airshipChannelID);

  /// The Amplitude device ID.
  Future<void> setAmplitudeDeviceID(String? amplitudeDeviceID) =>
      _setAttribute('amplitudeDeviceID', amplitudeDeviceID);

  /// The Amplitude user ID.
  Future<void> setAmplitudeUserID(String? amplitudeUserID) =>
      _setAttribute('amplitudeUserID', amplitudeUserID);

  /// The Mixpanel distinct ID.
  Future<void> setMixpanelDistinctID(String? mixpanelDistinctID) =>
      _setAttribute('mixpanelDistinctID', mixpanelDistinctID);

  /// The mParticle ID (MPID).
  Future<void> setMparticleID(String? mparticleID) =>
      _setAttribute('mparticleID', mparticleID);

  /// The OneSignal ID.
  Future<void> setOnesignalID(String? onesignalID) =>
      _setAttribute('onesignalID', onesignalID);

  /// The OneSignal external user ID.
  Future<void> setOnesignalUserID(String? onesignalUserID) =>
      _setAttribute('onesignalUserID', onesignalUserID);

  /// The CleverTap ID.
  Future<void> setCleverTapID(String? cleverTapID) =>
      _setAttribute('cleverTapID', cleverTapID);

  /// The PostHog distinct ID.
  Future<void> setPostHogUserID(String? postHogUserID) =>
      _setAttribute('postHogUserID', postHogUserID);

  /// The Customer.io ID.
  Future<void> setCustomerioID(String? customerioID) =>
      _setAttribute('customerioID', customerioID);

  /// The Iterable user ID.
  Future<void> setIterableUserID(String? iterableUserID) =>
      _setAttribute('iterableUserID', iterableUserID);

  /// The Iterable campaign that led to the purchase.
  Future<void> setIterableCampaignID(String? iterableCampaignID) =>
      _setAttribute('iterableCampaignID', iterableCampaignID);

  /// The Iterable template that led to the purchase.
  Future<void> setIterableTemplateID(String? iterableTemplateID) =>
      _setAttribute('iterableTemplateID', iterableTemplateID);

  /// The Braze user alias name; set with [setBrazeAliasLabel].
  Future<void> setBrazeAliasName(String? brazeAliasName) =>
      _setAttribute('brazeAliasName', brazeAliasName);

  /// The Braze user alias label; set with [setBrazeAliasName].
  Future<void> setBrazeAliasLabel(String? brazeAliasLabel) =>
      _setAttribute('brazeAliasLabel', brazeAliasLabel);

  /// Turns on Apple Search Ads attribution. **iOS only**; ignored on
  /// Android.
  ///
  /// Once per install, RevFox gets an attribution token from Apple's
  /// AdServices framework and sends it to the backend, which records the
  /// Apple Search Ads campaign, ad group and keyword on the customer. Enable
  /// Apple Search Ads under Integrations on the dashboard too. No App
  /// Tracking Transparency consent is needed. Call it on launch.
  Future<void> enableAdServicesAttributionTokenCollection() =>
      _invoke('enableAdServicesAttributionTokenCollection');

  Future<void> _setAttribute(String field, String? value) =>
      _invoke('setAttribute', {'field': field, 'value': value});

  // endregion

  // region Products

  /// Resolves a package configured on the RevFox dashboard into the products
  /// the store can sell right now. Prices always come from the store.
  Future<RevFoxPackage> fetchPackage(String id) async =>
      decodePackage((await _invoke<Json>('fetchPackage', {'id': id}))!);

  /// Fetches products from the store. Ids the store does not know about are
  /// dropped, so the result can be shorter than [ids]; order follows [ids].
  ///
  /// On Android a subscription id may name one base plan,
  /// `productId:basePlanId`, or the whole subscription, which returns every
  /// base plan it has.
  Future<List<RevFoxProduct>> fetchProducts(List<String> ids) async =>
      decodeProducts(
          await _invoke<List<Object?>>('fetchProducts', {'ids': ids}));

  // endregion

  // region Purchase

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
  /// - [product]: from [fetchProducts] or [fetchPackage].
  /// - [offer]: **Android.** One of the product's offers. Defaults to its
  ///   [RevFoxProduct.introductoryOffer] when the customer is eligible.
  /// - [promoOffer]: **iOS.** A promotional offer signed by your server.
  /// - [appAccountToken]: **iOS.** A UUID tying the purchase to your own
  ///   account. Defaults to the anonymous customer id.
  /// - [obfuscatedAccountId]: **Android.** Ties the purchase to your own
  ///   account. Defaults to the anonymous customer id. No personal data.
  Future<RevFoxPurchaseResult> purchase(
    RevFoxProduct product, {
    RevFoxOffer? offer,
    RevFoxPromoOffer? promoOffer,
    String? appAccountToken,
    String? obfuscatedAccountId,
  }) async =>
      decodePurchaseResult((await _invoke<Json>('purchase', {
        'productId': product.id,
        // The native product is looked up by id; the package it was shown in
        // travels with it so the purchase reports it.
        'packageId': product.packageId,
        'offerId': offer?.id,
        'promoOffer': promoOffer?.toMap(),
        'appAccountToken': appAccountToken,
        'obfuscatedAccountId': obfuscatedAccountId,
      }))!);

  /// **iOS, observer mode.** Reports a StoreKit transaction your own code
  /// obtained, by its transaction id — for example
  /// `PurchaseDetails.purchaseID` from `in_app_purchase`. RevFox verifies and
  /// records it, and never finishes it.
  ///
  /// Throws `transaction_not_found` when StoreKit has no transaction with
  /// that id on this device.
  Future<RevFoxCustomer> submitAppStoreTransaction(
          String transactionId) async =>
      decodeCustomer((await _invoke<Json>(
        'submitAppStoreTransaction',
        {'transactionId': transactionId},
      ))!);

  /// **Android, observer mode.** Reports a Play purchase your own code
  /// obtained, once its state is `PURCHASED`. Pass the purchase's
  /// `originalJson` and `signature` — with `in_app_purchase`, both are on
  /// `GooglePlayPurchaseDetails.billingClientPurchase`. RevFox records it, and
  /// never acknowledges or consumes it.
  Future<RevFoxCustomer> submitPlayStorePurchase({
    required String originalJson,
    required String signature,
  }) async =>
      decodeCustomer((await _invoke<Json>('submitPlayStorePurchase', {
        'originalJson': originalJson,
        'signature': signature,
      }))!);

  /// Re-attaches purchases the customer already owns to this install. Wire
  /// your "Restore Purchases" button to this.
  ///
  /// A customer with no purchases means the store reported nothing to
  /// restore, which is an answer rather than a failure.
  Future<RevFoxCustomer> restorePurchases() async =>
      decodeCustomer((await _invoke<Json>('restorePurchases'))!);

  // endregion

  Future<T?> _invoke<T>(String method,
      [Map<String, Object?>? arguments]) async {
    try {
      return await _methods.invokeMethod<T>(method, arguments);
    } on PlatformException catch (e) {
      throw RevFoxException(
        e.code,
        e.message ?? e.code,
        (e.details as Json?)?.cast<String, String>() ?? const {},
      );
    }
  }
}
