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
import 'revfox_platform.dart';
import 'store.dart';
import 'version.dart';

/// The default [RevFoxPlatform]: forwards every call over a method channel to
/// the native RevFox SDK — StoreKit 2 on iOS, Play Billing on Android — that
/// `revfox_ios` and `revfox_android` register. Native failures are thrown as
/// [RevFoxException].
class MethodChannelRevFox extends RevFoxPlatform {
  MethodChannelRevFox()
      : this.withChannels(
            const MethodChannel('revfox'),
            const EventChannel('revfox/customer_updates'),
            const EventChannel('revfox/purchase_intents'));

  @visibleForTesting
  MethodChannelRevFox.withChannels(this.methodChannel, this.eventChannel,
      [this.purchaseIntentChannel =
          const EventChannel('revfox/purchase_intents')]) {
    methodChannel.setMethodCallHandler(_handleNativeCall);
  }

  @visibleForTesting
  final MethodChannel methodChannel;

  @visibleForTesting
  final EventChannel eventChannel;

  @visibleForTesting
  final EventChannel purchaseIntentChannel;

  late final Stream<RevFoxPurchaseIntent> _purchaseIntents =
      purchaseIntentChannel
          .receiveBroadcastStream()
          .map((event) => decodePurchaseIntent(event as Json));

  // One native subscription, shared by every Dart listener. The native side
  // holds a single event sink per channel, so a second
  // `receiveBroadcastStream()` would steal the first one's events.
  late final Stream<RevFoxCustomer> _nativeUpdates = eventChannel
      .receiveBroadcastStream()
      .map((event) => decodeCustomer(event as Json));

  RevFoxLogHandler? _logHandler;

  Future<Object?> _handleNativeCall(MethodCall call) async {
    if (call.method == 'onLog') {
      final args = call.arguments as Json;
      final level =
          RevFoxLogLevel.values.byName((args['level'] as String).toLowerCase());
      _logHandler?.call(level, args['message'] as String);
    }
    return null;
  }

  @override
  Future<void> setLogLevel(RevFoxLogLevel level) =>
      _invoke('setLogLevel', {'level': level.name.toUpperCase()});

  @override
  Future<void> setLogHandler(RevFoxLogHandler? handler) {
    _logHandler = handler;
    return _invoke('setLogHandlerEnabled', {'enabled': handler != null});
  }

  @override
  Future<void> configure(RevFoxConfiguration configuration) =>
      _invoke('initialize', {
        ...configuration.toMap(),
        // Customers report this plugin's version, not the native SDK's alone.
        'sdkVersion': revfoxFlutterVersion,
      });

  @override
  Future<bool> isConfigured() async =>
      await _invoke<bool>('isInitialized') ?? false;

  @override
  Future<String?> customerId() => _invoke<String>('currentCustomerId');

  @override
  Future<RevFoxCustomer?> customer() async {
    final map = await _invoke<Json>('currentCustomer');
    return map == null ? null : decodeCustomer(map);
  }

  @override
  Stream<RevFoxCustomer> customerUpdates() {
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
        final current = await customer();
        if (!received && current != null && !controller.isClosed) {
          controller.add(current);
        }
      },
      onCancel: () => subscription?.cancel(),
    );
    return controller.stream;
  }

  @override
  Future<RevFoxCustomer> logIn(String customerId) async =>
      decodeCustomer((await _invoke<Json>('setCustomer', {'id': customerId}))!);

  @override
  Future<void> logOut() => _invoke('clearCustomer');

  @override
  Future<void> setAttributes(Map<String, String?> attributes) =>
      _invoke('setAttributes', {'attributes': attributes});

  @override
  Future<void> setAttribute(String field, String? value) =>
      _invoke('setAttribute', {'field': field, 'value': value});

  @override
  Future<void> collectDeviceIdentifiers() =>
      _invoke('collectDeviceIdentifiers');

  @override
  Future<void> setAutomaticDeviceIdentifierCollectionEnabled(bool enabled) =>
      _invoke('setAutomaticDeviceIdentifierCollectionEnabled',
          {'enabled': enabled});

  @override
  Future<void> enableAdServicesAttributionTokenCollection() =>
      _invoke('enableAdServicesAttributionTokenCollection');

  @override
  Future<RevFoxPackage> getPackage(String id) async =>
      decodePackage((await _invoke<Json>('fetchPackage', {'id': id}))!);

  @override
  Future<RevFoxPackages> getPackages() async =>
      decodePackages((await _invoke<Json>('fetchPackages'))!);

  @override
  Future<List<RevFoxProduct>> getProducts(List<String> ids) async =>
      decodeProducts(
          await _invoke<List<Object?>>('fetchProducts', {'ids': ids}));

  @override
  Future<RevFoxPurchaseResult> purchase(
    RevFoxProduct product, {
    RevFoxOffer? offer,
    RevFoxPromoOffer? promoOffer,
    String? appAccountToken,
    String? obfuscatedAccountId,
    bool isPersonalizedPrice = false,
    RevFoxSubscriptionReplacement? replacing,
  }) async =>
      decodePurchaseResult((await _invoke<Json>('purchase', {
        'productId': product.id,
        // The native product is looked up by id; the package it was shown in
        // travels with it so the purchase reports it.
        'packageId': product.packageId,
        'offerId': offer?.id,
        'offerKind': offer == null ? null : wireName(offer.kind),
        'promoOffer': promoOffer?.toMap(),
        'appAccountToken': appAccountToken,
        'obfuscatedAccountId': obfuscatedAccountId,
        'isPersonalizedPrice': isPersonalizedPrice,
        'replacing': replacing?.toMap(),
      }))!);

  @override
  Future<List<RevFoxOffer>> eligibleWinBackOffers(
          RevFoxProduct product) async =>
      decodeOffers(await _invoke<List<Object?>>(
          'eligibleWinBackOffers', {'productId': product.id}));

  @override
  Future<bool> isEligibleForIntroOffer(RevFoxProduct product) async =>
      await _invoke<bool>(
          'isEligibleForIntroOffer', {'productId': product.id}) ??
      false;

  @override
  Stream<RevFoxPurchaseIntent> purchaseIntents() => _purchaseIntents;

  @override
  Future<RevFoxCustomer> submitAppStoreTransaction(
          String transactionId) async =>
      decodeCustomer((await _invoke<Json>(
          'submitAppStoreTransaction', {'transactionId': transactionId}))!);

  @override
  Future<RevFoxCustomer> submitPlayStorePurchase(
          {required String originalJson, required String signature}) async =>
      decodeCustomer((await _invoke<Json>('submitPlayStorePurchase', {
        'originalJson': originalJson,
        'signature': signature,
      }))!);

  @override
  Future<RevFoxCustomer> restorePurchases() async =>
      decodeCustomer((await _invoke<Json>('restorePurchases'))!);

  @override
  Future<void> showStoreMessages(Set<RevFoxStoreMessageType>? types) =>
      _invoke('showStoreMessages', {'types': types?.map(wireName).toList()});

  @override
  Future<void> presentOfferCodeRedeemSheet() =>
      _invoke('presentOfferCodeRedeemSheet');

  @override
  Future<void> showManageSubscriptions({String? subscriptionGroupId}) =>
      _invoke('showManageSubscriptions',
          {'subscriptionGroupId': subscriptionGroupId});

  @override
  Future<RevFoxRefundRequestStatus> beginRefundRequest(
          RevFoxPurchaseStatus purchase) async =>
      decodeRefundRequestStatus(await _invoke<String>(
          'beginRefundRequest', {'purchaseId': purchase.id}));

  @override
  Future<RevFoxAppTransaction> appTransaction() async =>
      decodeAppTransaction((await _invoke<Json>('appTransaction'))!);

  Future<T?> _invoke<T>(String method,
      [Map<String, Object?>? arguments]) async {
    try {
      return await methodChannel.invokeMethod<T>(method, arguments);
    } on PlatformException catch (e) {
      throw RevFoxException(
        e.code,
        e.message ?? e.code,
        (e.details as Json?)?.cast<String, String>() ?? const {},
      );
    }
  }
}
