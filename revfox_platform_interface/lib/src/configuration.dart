import 'customer.dart';

/// Whether RevFox finishes store transactions itself, or your code does.
enum RevFoxTransactionFinisher {
  /// Managed mode. RevFox drives purchases and finishes (iOS), or
  /// acknowledges and consumes (Android), every transaction.
  automatic,

  /// Observer mode. Your own purchase code runs the store and reports each
  /// result with `submitAppStoreTransaction` / `submitPlayStorePurchase`.
  manual,
}

/// How RevFox talks to your backend.
class RevFoxConfiguration {
  const RevFoxConfiguration({
    required this.apiKey,
    required this.baseUrl,
    this.customerId,
    this.transactionFinisher = RevFoxTransactionFinisher.automatic,
    this.allowInsecure = false,
    this.environment,
    this.consumableProductIds = const {},
    this.showStoreMessagesAutomatically = true,
  });

  /// The app's API key from the RevFox dashboard. Use the key of the app for
  /// the platform you are running on.
  final String apiKey;

  /// Where your RevFox backend runs, such as `https://revfox.your-domain.com`.
  final String baseUrl;

  /// Your own id for the signed-in customer, when you know it at launch.
  /// Leave it `null` to start anonymously.
  final String? customerId;

  final RevFoxTransactionFinisher transactionFinisher;

  /// Permits an `http` [baseUrl]. Local development only.
  final bool allowInsecure;

  /// **Android only.** Which entitlements this build reads. `null` picks
  /// sandbox for debuggable builds and production otherwise. On iOS the
  /// environment always comes from how the app was signed.
  final RevFoxEnvironment? environment;

  /// **Android only.** One-time products that can be bought again. Google
  /// Play does not say which products are consumable, so RevFox consumes
  /// exactly these and acknowledges every other purchase. On iOS StoreKit
  /// already knows.
  final Set<String> consumableProductIds;

  /// Whether the store's own messages show without you asking: on iOS,
  /// StoreKit messages such as price-increase consent or a billing problem,
  /// as soon as the app opens; on Android, Google Play's in-app messages,
  /// such as a declined payment, once an activity resumes. Set `false` to
  /// show them with `RevFox.showStoreMessages` when the app is ready, for
  /// example after onboarding.
  final bool showStoreMessagesAutomatically;

  Map<String, Object?> toMap() => {
        'apiKey': apiKey,
        'baseUrl': baseUrl,
        'customerId': customerId,
        'transactionFinisher': transactionFinisher.name.toUpperCase(),
        'allowInsecure': allowInsecure,
        'environment': environment?.name.toUpperCase(),
        'consumableProductIds': consumableProductIds.toList(),
        'showStoreMessagesAutomatically': showStoreMessagesAutomatically,
      };
}
