# RevFox for Flutter

Open-source in-app purchase and subscription infrastructure for Flutter.

This plugin is a thin bridge to the native RevFox SDKs —
[revfox-ios](https://github.com/RevenueFox/revfox-ios) (StoreKit 2) and
[revfox-android](https://github.com/RevenueFox/revfox-android) (Play Billing 8). They
report purchases to a RevFox backend **you** run, and tell you what each customer is
entitled to. There is no vendor in the middle: you point the SDK at your own server with
one URL, and the data stays yours.

It is headless by design — no paywall UI. You get products, entitlements and a stream of
customer updates, and you build whatever screen you want on top.

## Requirements

- Flutter 3.24+
- iOS 16.0+
- Android 6.0 (API 24, Flutter's own minimum)+
- A running [RevFox backend](https://github.com/RevenueFox/revfox)

## Installation

```yaml
dependencies:
  revfox_flutter: ^0.1.0
```

**iOS.** RevFox is StoreKit 2 only, so raise the platform in `ios/Podfile`:

```ruby
platform :ios, '16.0'
```

**Android.** Nothing to do. The native SDK comes from [JitPack](https://jitpack.io), and
the plugin adds that repository to your build itself. If your
`settings.gradle(.kts)` sets `RepositoriesMode.FAIL_ON_PROJECT_REPOS`, add
`maven("https://jitpack.io")` to its `dependencyResolutionManagement` repositories.

## Quick start

Configure once, as early in launch as you can:

```dart
import 'package:revfox_flutter/revfox_flutter.dart';

if (kDebugMode) {
  await RevFox.setLogLevel(RevFoxLogLevel.debug); // every request and response
}

await RevFox.shared.initialize(
  RevFoxConfiguration(
    apiKey: Platform.isIOS ? 'your-ios-api-key' : 'your-android-api-key',
    baseUrl: 'https://revfox.your-domain.com',
  ),
);
```

Fetch what you sell, and sell it:

```dart
final package = await RevFox.shared.fetchPackage('default');

switch (await RevFox.shared.purchase(package.products.first)) {
  case RevFoxPurchaseSuccess(:final customer):
    print('unlocked ${customer.benefits}');
  case RevFoxPurchaseCancelled():
    break;
  case RevFoxPurchasePending():
    print('waiting for payment');
}
```

React to what the customer is entitled to, from anywhere:

```dart
RevFox.shared.customerUpdates.listen((customer) {
  setState(() => isPro = customer.benefits.contains('pro'));
});
```

And when they sign in, carry their purchases over:

```dart
await RevFox.shared.setCustomer('user_123');
// ...and when they sign out:
await RevFox.shared.clearCustomer();
```

Describe the customer on the dashboard. Device, app version, locale and storefront are
reported automatically; anything personal is only sent when you set it:

```dart
await RevFox.shared.setEmail('ada@example.com');
await RevFox.shared.setPushToken(token);
await RevFox.shared.setAttributes({'plan': 'team'});
```

Every failure is a `RevFoxException` whose `code` matches the native SDKs
(`not_initialized`, `purchase_failed`, `package_not_found`, …).

## Observer mode

Keep your own purchase code (for example `in_app_purchase`), set
`transactionFinisher: RevFoxTransactionFinisher.manual`, and report each completed
purchase. RevFox then never finishes, acknowledges or consumes anything.

```dart
// iOS: the StoreKit transaction id
await RevFox.shared.submitAppStoreTransaction(details.purchaseID!);

// Android: the Play purchase, once its state is PURCHASED
final purchase = (details as GooglePlayPurchaseDetails).billingClientPurchase;
await RevFox.shared.submitPlayStorePurchase(
  originalJson: purchase.originalJson,
  signature: purchase.signature,
);
```

## Platform differences

The Dart API covers both SDKs. Where they differ, the parameter is documented as iOS- or
Android-only and ignored on the other platform.

| | iOS | Android |
|---|---|---|
| Product ids | App Store product id | `productId:basePlanId` per subscription base plan; plain id for one-time products |
| `purchase(offer:)` | — | One of the product's Play offers; defaults to its `introductoryOffer` |
| `purchase(promoOffer:)` | Server-signed promotional offer | — |
| Account link | `appAccountToken` (a UUID) | `obfuscatedAccountId` |
| `RevFoxConfiguration.environment` | — (from the signature) | Overrides debuggable → sandbox, release → production |
| `consumableProductIds` | — (StoreKit knows) | Products RevFox consumes rather than acknowledges |
| `setPushToken` | APNs token as hex (`FirebaseMessaging.getAPNSToken()`) | FCM registration token |
| `setTrackingAuthorizationStatus` | ATT status | ignored |
| `enableAdServicesAttributionTokenCollection` | Apple Search Ads attribution | ignored |

## Developing against local SDK checkouts

Until the native SDKs are tagged, the example app builds against sibling checkouts:

```
revfox/
├── revfox-android/
├── revfox-flutter/
└── revfox-ios/
```

- **iOS** — `example/ios/Podfile` uses `../revfox-ios` when it exists, or
  `REVFOX_IOS_PATH`.
- **Android** — `example/android/gradle.properties` sets `revfox.useMavenLocal=true`;
  publish the SDK first with
  `./gradlew :revfox:publishReleasePublicationToMavenLocal` in `revfox-android`.

Then:

```sh
cd example
flutter run --dart-define=REVFOX_API_KEY=... --dart-define=REVFOX_BASE_URL=http://127.0.0.1:8081
```

Google Play only returns products to the app that owns them. To buy from the example on
Android, set `revfox.applicationId` in `~/.gradle/gradle.properties` to your Play Console
package name.

## License

MIT. See [LICENSE](LICENSE).
