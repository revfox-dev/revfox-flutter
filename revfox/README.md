# RevFox for Flutter

Open-source in-app purchase and subscription infrastructure for Flutter.

This plugin is a thin bridge to the native RevFox SDKs —
[revfox-ios](https://github.com/revfox-dev/revfox-ios) (StoreKit 2) and
[revfox-android](https://github.com/revfox-dev/revfox-android) (Play Billing 8). They
report purchases to a RevFox backend **you** run, and tell you what each customer is
entitled to. There is no vendor in the middle: you point the SDK at your own server with
one URL, and the data stays yours.

It is headless by design — no paywall UI. You get products, entitlements and a stream of
customer updates, and you build whatever screen you want on top.

## Requirements

- Flutter 3.24+
- iOS 15.0+
- Android 6.0 (API 24, Flutter's own minimum)+
- A running [RevFox backend](https://github.com/revfox-dev/revfox)

## Installation

```yaml
dependencies:
  revfox: ^0.1.0
```

**iOS.** RevFox is StoreKit 2 only, so the app needs iOS 15 or later. Flutter installs the native
SDK with Swift Package Manager, which it uses by default, from
[revfox-ios](https://github.com/revfox-dev/revfox-ios) on GitHub.

If your app has Swift Package Manager turned off and uses CocoaPods, add RevFox to `ios/Podfile`
yourself, since it is not on CocoaPods trunk, and raise the platform:

```ruby
platform :ios, '15.0'

target 'Runner' do
  use_frameworks!
  pod 'RevFox', :git => 'https://github.com/revfox-dev/revfox-ios.git', :tag => '0.1.0'
  # ...
end
```

**Android.** Nothing to do. The native SDK comes from Maven Central, which Flutter apps
already use. To take it from [JitPack](https://jitpack.io) instead, add this to
`android/gradle.properties`:

```properties
revfox.useJitPack=true
```

The plugin then adds the JitPack repository itself. If your `settings.gradle(.kts)` sets
`RepositoriesMode.FAIL_ON_PROJECT_REPOS`, add `maven("https://jitpack.io")` to its
`dependencyResolutionManagement` repositories.

## Quick start

Configure once, as early in launch as you can:

```dart
import 'package:revfox/revfox.dart';

if (kDebugMode) {
  await RevFox.setLogLevel(RevFoxLogLevel.debug); // every request and response
}

await RevFox.configure(
  RevFoxConfiguration(
    apiKey: Platform.isIOS ? 'your-ios-api-key' : 'your-android-api-key',
    baseUrl: 'https://revfox.your-domain.com',
  ),
);
```

Fetch what you sell, and sell it:

```dart
final package = (await RevFox.getPackages()).current!;

switch (await RevFox.purchase(package.monthly!)) {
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
RevFox.customerUpdates.listen((customer) {
  setState(() => isPro = customer.benefits.contains('pro'));
});
```

Or with a callback, if you prefer:

```dart
void onCustomer(RevFoxCustomer customer) => setState(() => isPro = customer.benefits.contains('pro'));

RevFox.addCustomerUpdateListener(onCustomer);
// ...and in dispose():
RevFox.removeCustomerUpdateListener(onCustomer);
```

And when they sign in, carry their purchases over:

```dart
await RevFox.logIn('user_123');
// ...and when they sign out:
await RevFox.logOut();
```

Describe the customer on the dashboard. App version, locale and storefront are reported
automatically; anything personal is only sent when you set it:

```dart
await RevFox.setEmail('ada@example.com');
await RevFox.setPushToken(token);
await RevFox.setAttributes({'plan': 'team'});
```

Every failure is a `RevFoxException` whose `code` matches the native SDKs. `RevFoxErrorCode`
has a constant for each, such as `RevFoxErrorCode.purchaseNotAllowed` or
`RevFoxErrorCode.storeProblem`, and both stores report the same code where they have an
equivalent failure.

## Offers and plan changes

`product.introductoryOffer` is what a purchase applies by default, present only while the
customer can take it (`product.isEligibleForIntroOffer`). Each offer lists its discounted
`phases`, and on Android its Play Console `tags`. Pass any offer as `purchase(product, offer:)`:

- **Android:** any of the product's Play offers.
- **iOS:** a promotional offer, which your RevFox server signs, or one of
  `RevFox.eligibleWinBackOffers(product)` (iOS 18 and later).

On Android, change plan by passing the subscription being replaced. Without it Play starts a
second subscription:

```dart
await RevFox.purchase(
  yearly,
  replacing: const RevFoxSubscriptionReplacement(
    oldProductId: 'pro:monthly',
    mode: RevFoxReplacementMode.withTimeProration,
  ),
);
```

## Store sheets and messages

- `RevFox.showStoreMessages()`: StoreKit messages on iOS, Google Play's in-app messages (such
  as a declined payment) on Android. They show on their own unless
  `showStoreMessagesAutomatically: false`.
- `RevFox.showManageSubscriptions()`: Apple's sheet, or Play's subscriptions page.
- iOS only: `presentOfferCodeRedeemSheet()`, `beginRefundRequest(purchase)`,
  `appTransaction()`, and `RevFox.purchaseIntents` for purchases started on the App Store.
  These throw `unsupported_platform` on Android, and `purchaseIntents` never emits there.

## Observer mode

Keep your own purchase code (for example `in_app_purchase`), set
`transactionFinisher: RevFoxTransactionFinisher.manual`, and report each completed
purchase. RevFox then never finishes, acknowledges or consumes anything.

```dart
// iOS: the StoreKit transaction id
await RevFox.submitAppStoreTransaction(details.purchaseID!);

// Android: the Play purchase, once its state is PURCHASED
final purchase = (details as GooglePlayPurchaseDetails).billingClientPurchase;
await RevFox.submitPlayStorePurchase(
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
| `purchase(offer:)` | A promotional offer your RevFox server signs, or a win-back offer | One of the product's Play offers |
| `purchase(promoOffer:)` | Promotional offer signed by your own server | — |
| `purchase(isPersonalizedPrice:, replacing:)` | ignored | Personalised-price disclosure; plan change |
| `introductoryOffer` | App Store introductory offer, while eligible | Eligible offer with the longest free trial, then the lowest intro cost |
| Offer `phases`, `tags` | One phase; no tags | Up to two discounted phases; Play Console tags |
| Account link | `appAccountToken` (a UUID) | `obfuscatedAccountId` |
| `RevFoxConfiguration.environment` | — (from the signature) | Overrides debuggable → sandbox, release → production |
| `consumableProductIds` | — (StoreKit knows) | Products RevFox consumes rather than acknowledges |
| `setPushToken` | APNs token as hex (`FirebaseMessaging.getAPNSToken()`) | FCM registration token |
| `setTrackingAuthorizationStatus` | ATT status | ignored |
| `enableAdServicesAttributionTokenCollection` | Apple Search Ads attribution | ignored |
| `collectDeviceIdentifiers` | IDFV, plus IDFA and tracking answer with AdSupport and permission | Google advertising ID, with `play-services-ads-identifier` |
| `setAutomaticDeviceIdentifierCollectionEnabled` | Whether attribution ID setters also collect device identifiers (on by default) | same |

## Privacy

The iOS SDK ships a privacy manifest for what it collects on its own (purchase history, not linked
to the user's identity, not used for tracking). Your own customer IDs and `collectDeviceIdentifiers`
(the IDFV) are yours to declare, like other data you pass in. So is data you pass to
setters such as `setEmail` or the attribution and integration ID setters, in App Store Connect and
Google Play's Data safety form; the
[iOS](https://github.com/revfox-dev/revfox-ios#privacy) and
[Android](https://github.com/revfox-dev/revfox-android#privacy) READMEs list the category for each.

## Developing against local SDK checkouts

- **iOS** — with Swift Package Manager, which Flutter uses by default, the example takes revfox-ios
  from its GitHub tag. With Swift Package Manager off, `revfox/example/ios/Podfile` uses
  `../revfox-ios` (a sibling of this repository) when it exists, or `REVFOX_IOS_PATH`.
- **Android** — until revfox-android is on Maven Central, the example builds it from a sibling
  checkout. `revfox/example/android/gradle.properties` sets `revfox.useMavenLocal=true`; publish
  the SDK first with `./gradlew :revfox:publishToMavenLocal` in `revfox-android`.

Then:

```sh
cd revfox/example
flutter run --dart-define=REVFOX_API_KEY=... --dart-define=REVFOX_BASE_URL=http://127.0.0.1:8081
```

Google Play only returns products to the app that owns them. To buy from the example on
Android, set `revfox.applicationId` in `~/.gradle/gradle.properties` to your Play Console
package name.

## Documentation

The full guide is at [revfox.dev/docs-flutter.html](https://revfox.dev/docs-flutter.html), and the
[RevFox docs](https://revfox.dev/docs.html) cover the server, webhooks and the server API.

## License

MIT, copyright (c) 2026 The RevFox Authors, listed in [AUTHORS](AUTHORS). See [LICENSE](LICENSE).

Contributions are welcome under the MIT license; see [CONTRIBUTING.md](CONTRIBUTING.md).
