import 'package:plugin_platform_interface/plugin_platform_interface.dart';

import 'configuration.dart';
import 'customer.dart';
import 'logging.dart';
import 'method_channel_revfox.dart';
import 'products.dart';
import 'purchase.dart';
import 'store.dart';

/// What every RevFox platform implementation provides. `package:revfox`
/// forwards each call to [instance].
///
/// Implementations extend this class rather than implement it, so methods
/// added later do not break them, and set [instance] in their
/// `registerWith`. The default, [MethodChannelRevFox], talks to the native
/// RevFox SDKs through the `revfox_android` and `revfox_ios` packages.
abstract class RevFoxPlatform extends PlatformInterface {
  RevFoxPlatform() : super(token: _token);

  static final Object _token = Object();

  static RevFoxPlatform _instance = MethodChannelRevFox();

  /// The implementation in use; [MethodChannelRevFox] unless a platform
  /// registered another.
  static RevFoxPlatform get instance => _instance;

  static set instance(RevFoxPlatform instance) {
    PlatformInterface.verify(instance, _token);
    _instance = instance;
  }

  // Logging

  Future<void> setLogLevel(RevFoxLogLevel level) =>
      throw UnimplementedError('setLogLevel');

  Future<void> setLogHandler(RevFoxLogHandler? handler) =>
      throw UnimplementedError('setLogHandler');

  // Lifecycle

  Future<void> configure(RevFoxConfiguration configuration) =>
      throw UnimplementedError('configure');

  Future<bool> isConfigured() => throw UnimplementedError('isConfigured');

  Future<String?> customerId() => throw UnimplementedError('customerId');

  Future<RevFoxCustomer?> customer() => throw UnimplementedError('customer');

  Stream<RevFoxCustomer> customerUpdates() =>
      throw UnimplementedError('customerUpdates');

  // Identity

  Future<RevFoxCustomer> logIn(String customerId) =>
      throw UnimplementedError('logIn');

  Future<void> logOut() => throw UnimplementedError('logOut');

  // Attributes

  Future<void> setAttributes(Map<String, String?> attributes) =>
      throw UnimplementedError('setAttributes');

  /// Sets one reserved attribute, named by its setter: `email`, `adjustID`,
  /// `trackingAuthorizationStatus` and so on.
  Future<void> setAttribute(String field, String? value) =>
      throw UnimplementedError('setAttribute');

  Future<void> collectDeviceIdentifiers() =>
      throw UnimplementedError('collectDeviceIdentifiers');

  Future<void> setAutomaticDeviceIdentifierCollectionEnabled(bool enabled) =>
      throw UnimplementedError('setAutomaticDeviceIdentifierCollectionEnabled');

  Future<void> enableAdServicesAttributionTokenCollection() =>
      throw UnimplementedError('enableAdServicesAttributionTokenCollection');

  // Products

  Future<RevFoxPackage> getPackage(String id) =>
      throw UnimplementedError('getPackage');

  Future<RevFoxPackages> getPackages() =>
      throw UnimplementedError('getPackages');

  Future<List<RevFoxProduct>> getProducts(List<String> ids) =>
      throw UnimplementedError('getProducts');

  // Purchases

  Future<RevFoxPurchaseResult> purchase(
    RevFoxProduct product, {
    RevFoxOffer? offer,
    RevFoxPromoOffer? promoOffer,
    String? appAccountToken,
    String? obfuscatedAccountId,
    bool isPersonalizedPrice = false,
    RevFoxSubscriptionReplacement? replacing,
  }) =>
      throw UnimplementedError('purchase');

  Future<List<RevFoxOffer>> eligibleWinBackOffers(RevFoxProduct product) =>
      throw UnimplementedError('eligibleWinBackOffers');

  Future<bool> isEligibleForIntroOffer(RevFoxProduct product) =>
      throw UnimplementedError('isEligibleForIntroOffer');

  Stream<RevFoxPurchaseIntent> purchaseIntents() =>
      throw UnimplementedError('purchaseIntents');

  Future<RevFoxCustomer> submitAppStoreTransaction(String transactionId) =>
      throw UnimplementedError('submitAppStoreTransaction');

  Future<RevFoxCustomer> submitPlayStorePurchase(
          {required String originalJson, required String signature}) =>
      throw UnimplementedError('submitPlayStorePurchase');

  Future<RevFoxCustomer> restorePurchases() =>
      throw UnimplementedError('restorePurchases');

  // Store UI

  Future<void> showStoreMessages(Set<RevFoxStoreMessageType>? types) =>
      throw UnimplementedError('showStoreMessages');

  Future<void> presentOfferCodeRedeemSheet() =>
      throw UnimplementedError('presentOfferCodeRedeemSheet');

  Future<void> showManageSubscriptions({String? subscriptionGroupId}) =>
      throw UnimplementedError('showManageSubscriptions');

  Future<RevFoxRefundRequestStatus> beginRefundRequest(
          RevFoxPurchaseStatus purchase) =>
      throw UnimplementedError('beginRefundRequest');

  Future<RevFoxAppTransaction> appTransaction() =>
      throw UnimplementedError('appTransaction');
}
