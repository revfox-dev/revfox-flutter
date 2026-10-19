# RevFox Example

A Flutter harness for exercising the plugin against a RevFox backend. It mirrors the
native [iOS](https://github.com/RevenueFox/revfox-ios/tree/main/Examples/RevFoxExample)
and [Android](https://github.com/RevenueFox/revfox-android/tree/main/sample) examples
screen for screen, and uses the same bundle id (`com.revfox.example`) and application id
(`com.revfox.sample`) so it works against the same backend apps.

It consumes the plugin from `..`, and the native SDKs from sibling checkouts (see the
repository README), so local changes to any of the three are picked up on the next build.

## Run the backend

From the [revfox](https://github.com/RevenueFox/revfox) checkout:

```bash
cd backend
go run ./cmd/revfox -target ingest -ingest-addr :8081 -config ../conf/revfox.ini
```

The first start creates and seeds `backend/data/revfox.db`. The seeded apps have no API
key, so give the App Store app one:

```bash
sqlite3 backend/data/revfox.db "UPDATE apps SET api_key='rf_ios_dev_local' WHERE id='app1';"
```

## Run the app

```bash
flutter run
```

Pick a log level, fill in the base URL, API key and (optionally) a customer ID, then tap
**Initialize**. The Status and Customer sections show what the SDK resolved and what the
backend returned. `initialize` runs once per process, so use **Reset local state** and
relaunch the app to replay a first launch. A hot restart doesn't count as a relaunch.

The app talks to the backend over plain http. iOS allows that through
`NSAllowsLocalNetworking` and Android through `usesCleartextTraffic`, and the example
passes `allowInsecure: true`. On the Android emulator the development machine is
`10.0.2.2`; on a phone use its LAN address, or `adb reverse tcp:8081 tcp:8081`.

## Products

### iOS

`ios/Runner/Products.storekit` is the native example's StoreKit configuration. It holds
the two subscriptions the seeded `pro` package maps to: `example_pro_monthly` and
`example_pro_weekly`. The Runner scheme applies it, so products are purchasable without
an App Store Connect app.

Xcode only applies a StoreKit configuration to builds it launches itself. **Run the app
from Xcode** (`open ios/Runner.xcworkspace`, then Run) to load products. Under
`flutter run`, StoreKit points at the real App Store and `fetchPackage` returns zero
products.

### Android

Google Play only returns products to the app that owns them. To fetch and buy your own
products, build the example as your Play Console app in `~/.gradle/gradle.properties`:

```properties
revfox.applicationId=com.your.app
# Only if Play complains about the version: one at or above what you uploaded.
revfox.versionCode=42
```

Your app needs a build on a testing track, and the Google account on the device must be a
license tester. Until then, **Fetch package** loads zero products.

Play also refuses purchases from a debug-signed build (`responseCode 5: Please ensure the
app is signed correctly`). Sign the example with your upload key instead:

```properties
revfox.signing.storeFile=/path/to/upload-keystore.jks
revfox.signing.storePassword=…
revfox.signing.keyAlias=upload
revfox.signing.keyPassword=…
```

## Driving it from the command line

The native examples take launch environment variables (iOS) and intent extras (Android).
Here the same keys are compile-time `--dart-define`s:

| Define | Effect |
| --- | --- |
| `REVFOX_BASE_URL` | Overrides the base URL field |
| `REVFOX_API_KEY` | Overrides the API key field |
| `REVFOX_CUSTOMER_ID` | Initializes as this customer instead of anonymously |
| `REVFOX_PACKAGE_ID` | Overrides the package identifier field |
| `REVFOX_LOG_LEVEL` | `VERBOSE`, `DEBUG`, `INFO`, `WARN` or `ERROR` |
| `REVFOX_RESET` | Clears stored SDK state before initializing |
| `REVFOX_AUTO_INITIALIZE` | Initializes on launch |
| `REVFOX_AUTO_FETCH_PACKAGE` | Fetches the package after initializing |
| `REVFOX_AUTO_PURCHASE` | Buys this product id from the fetched package |

```bash
flutter run \
  --dart-define=REVFOX_API_KEY=your-api-key \
  --dart-define=REVFOX_RESET=1 \
  --dart-define=REVFOX_AUTO_INITIALIZE=1 \
  --dart-define=REVFOX_AUTO_FETCH_PACKAGE=1
```

Harness events are logged where the native examples log them, next to the SDK's own
requests, raw response bodies and failures:

```bash
# iOS simulator
xcrun simctl spawn booted log show --last 2m --style compact \
  --predicate 'subsystem == "com.revfox.example" OR subsystem == "com.revfox.sdk"'

# Android
adb logcat -s RevFoxExample RevFox
```
