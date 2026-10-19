## Unreleased

* Renamed from `revfox_flutter` to `revfox`, and split into a federated plugin: `revfox`, `revfox_platform_interface`, `revfox_android` and `revfox_ios`. Apps still depend on `revfox` only.
* The API is static, like other subscription SDKs: `RevFox.configure`, `RevFox.logIn` / `RevFox.logOut`, `RevFox.getPackage`, `RevFox.getProducts`, `RevFox.getCustomer`, `RevFox.purchase`, and every setter as `RevFox.setEmail(...)`. `RevFox.addCustomerUpdateListener` joins `RevFox.customerUpdates`.
* Integration identifier setters (`setAdjustID`, `setAppsflyerID`, …), `collectDeviceIdentifiers`, `setAutomaticDeviceIdentifierCollectionEnabled` and `enableAdServicesAttributionTokenCollection`.
* Products fetched with `getPackage` carry `packageId`, and buying one reports the package to the backend as `presented_package_id`. Needs the next RevFox iOS and Android releases.

## 0.1.0

* Initial release, wrapping RevFox iOS 0.1.0 and RevFox Android 0.1.0.
