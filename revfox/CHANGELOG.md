## Unreleased

* Renamed from `revfox_flutter` to `revfox`, and split into a federated plugin: `revfox`, `revfox_platform_interface`, `revfox_android` and `revfox_ios`. Apps still depend on `revfox` only.
* The API is static, like other subscription SDKs: `RevFox.configure`, `RevFox.logIn` / `RevFox.logOut`, `RevFox.getPackage`, `RevFox.getProducts`, `RevFox.getCustomer`, `RevFox.purchase`, and every setter as `RevFox.setEmail(...)`. `RevFox.addCustomerUpdateListener` joins `RevFox.customerUpdates`.
* Integration identifier setters (`setAdjustID`, `setAppsflyerID`, …), `collectDeviceIdentifiers`, `setAutomaticDeviceIdentifierCollectionEnabled` and `enableAdServicesAttributionTokenCollection`.
* Offers: `RevFoxOffer.phases` lists every discounted phase, `RevFoxOffer.tags` the Play Console tags, and `RevFoxProduct.isEligibleForIntroOffer` whether one applies. On Android `introductoryOffer` is now the most valuable eligible offer rather than Play's first.
* `purchase(offer:)` works on iOS too, for backend-signed promotional offers and win-back offers (`RevFoxOfferKind.winBack`, `RevFoxProduct.winBackOffers`, `RevFox.eligibleWinBackOffers`).
* Android: `purchase(replacing:)` for plan changes with a `RevFoxReplacementMode`, and `purchase(isPersonalizedPrice:)`.
* `RevFox.showStoreMessages` and `RevFoxConfiguration.showStoreMessagesAutomatically` for StoreKit messages and Play in-app messages. `RevFox.showManageSubscriptions` on both platforms.
* iOS: `presentOfferCodeRedeemSheet`, `beginRefundRequest`, `appTransaction`, and the `purchaseIntents` stream.
* `RevFoxErrorCode` constants for every error code, including the new store codes such as `purchase_not_allowed`, `product_unavailable` and `store_problem`.
* Products fetched with `getPackage` carry `packageId`, and buying one reports the package to the backend as `presented_package_id`. Needs the next RevFox iOS and Android releases.

## 0.1.0

* Initial release, wrapping RevFox iOS 0.1.0 and RevFox Android 0.1.0.
