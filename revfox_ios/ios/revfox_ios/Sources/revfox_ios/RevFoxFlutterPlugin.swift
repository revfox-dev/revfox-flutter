@preconcurrency import Flutter
import Foundation
import RevFox
import StoreKit
#if os(iOS)
    import UIKit
#endif

/// Bridges `package:revfox` to `RevFox.shared`.
public final class RevFoxFlutterPlugin: NSObject, FlutterPlugin, FlutterStreamHandler {

    /// The arguments `RevFox.shared` was initialized with. It lives for the
    /// whole process while a Flutter hot restart does not, so the same call
    /// arriving again is answered as a success rather than
    /// `already_initialized`.
    @MainActor private static var initializedWith: NSDictionary?

    /// Products handed to Dart, by id. Dart only sends an id back, and
    /// `RevFox.purchase` wants the product it came from — which it cannot
    /// build itself.
    @MainActor private static var products: [String: RevFoxProduct] = [:]

    private let methods: FlutterMethodChannel
    private var updates: Task<Void, Never>?

    init(methods: FlutterMethodChannel) {
        self.methods = methods
    }

    public static func register(with registrar: FlutterPluginRegistrar) {
        let methods = FlutterMethodChannel(
            name: "revfox",
            binaryMessenger: registrar.messenger()
        )
        let instance = RevFoxFlutterPlugin(methods: methods)
        registrar.addMethodCallDelegate(instance, channel: methods)

        let events = FlutterEventChannel(
            name: "revfox/customer_updates",
            binaryMessenger: registrar.messenger()
        )
        events.setStreamHandler(instance)

        let intents = FlutterEventChannel(
            name: "revfox/purchase_intents",
            binaryMessenger: registrar.messenger()
        )
        intents.setStreamHandler(PurchaseIntents())
    }

    // MARK: - FlutterStreamHandler

    public func onListen(
        withArguments arguments: Any?,
        eventSink events: @escaping FlutterEventSink
    ) -> FlutterError? {
        // A hot restart listens again without cancelling the old Dart stream.
        updates?.cancel()
        updates = Task { @MainActor in
            for await customer in RevFox.shared.customerUpdates {
                events(customer.encoded)
            }
        }
        return nil
    }

    public func onCancel(withArguments arguments: Any?) -> FlutterError? {
        updates?.cancel()
        updates = nil
        return nil
    }

    private final class PurchaseIntents: NSObject, FlutterStreamHandler {
        private var intents: Task<Void, Never>?

        func onListen(
            withArguments arguments: Any?,
            eventSink events: @escaping FlutterEventSink
        ) -> FlutterError? {
            intents?.cancel()
            intents = Task { @MainActor in
                for await intent in RevFox.shared.purchaseIntents {
                    RevFoxFlutterPlugin.remember([intent.product])
                    events(intent.encoded)
                }
            }
            return nil
        }

        func onCancel(withArguments arguments: Any?) -> FlutterError? {
            intents?.cancel()
            intents = nil
            return nil
        }
    }

    // MARK: - Method calls

    public func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
        let args = call.arguments as? [String: Any] ?? [:]
        let revfox = RevFox.shared

        switch call.method {
        case "setLogLevel":
            respond(result) {
                RevFox.logLevel = try Self.logLevel(args["level"])
                return nil
            }
        case "setLogHandlerEnabled":
            respond(result) {
                RevFox.logHandler = args["enabled"] as? Bool == true ? self.dartLogHandler() : nil
                return nil
            }
        case "initialize":
            respond(result) {
                try Self.initialize(args)
                return nil
            }
        case "isInitialized":
            respond(result) { revfox.isInitialized }
        case "currentCustomerId":
            respond(result) { revfox.currentCustomerId }
        case "currentCustomer":
            respond(result) { revfox.currentCustomer?.encoded }
        case "setCustomer":
            respond(result) {
                try await revfox.setCustomer(id: Self.string(args, "id")).encoded
            }
        case "clearCustomer":
            respond(result) {
                try revfox.clearCustomer()
                return nil
            }
        case "setAttributes":
            respond(result) {
                let attributes = args["attributes"] as? [String: Any] ?? [:]
                revfox.setAttributes(attributes.mapValues { $0 as? String })
                return nil
            }
        case "setAutomaticDeviceIdentifierCollectionEnabled":
            respond(result) {
                revfox.automaticDeviceIdentifierCollectionEnabled =
                    args["enabled"] as? Bool ?? true
                return nil
            }
        case "collectDeviceIdentifiers":
            respond(result) {
                revfox.collectDeviceIdentifiers()
                return nil
            }
        case "enableAdServicesAttributionTokenCollection":
            respond(result) {
                revfox.enableAdServicesAttributionTokenCollection()
                return nil
            }
        case "setAttribute":
            respond(result) {
                try Self.setAttribute(
                    Self.string(args, "field"),
                    value: args["value"] as? String
                )
                return nil
            }
        case "fetchProducts":
            respond(result) {
                let ids = args["ids"] as? [String] ?? []
                return Self.remember(try await revfox.fetchProducts(ids: ids))
                    .map(\.encoded)
            }
        case "fetchPackage":
            respond(result) {
                let package = try await revfox.fetchPackage(id: Self.string(args, "id"))
                Self.remember(package.products)
                return package.encoded
            }
        case "fetchPackages":
            respond(result) {
                let packages = try await revfox.fetchPackages()
                for package in packages.all.values {
                    Self.remember(package.products)
                }
                var encoded: [String: Any] = ["all": packages.all.values.map(\.encoded)]
                if let current = packages.current?.id {
                    encoded["current"] = current
                }
                return encoded
            }
        case "purchase":
            respond(result) { try await Self.purchase(args).encoded }
        case "submitAppStoreTransaction":
            respond(result) {
                try await Self.submitTransaction(id: Self.string(args, "transactionId"))
                    .encoded
            }
        case "submitPlayStorePurchase":
            result(
                FlutterError(
                    code: "unsupported_platform",
                    message:
                        "submitPlayStorePurchase is Android only. Use submitAppStoreTransaction on iOS.",
                    details: nil
                )
            )
        case "restorePurchases":
            respond(result) { try await revfox.restorePurchases().encoded }
        case "eligibleWinBackOffers":
            respond(result) {
                let product = try await Self.product(id: Self.string(args, "productId"))
                return try await revfox.eligibleWinBackOffers(for: product).map(\.encoded)
            }
        case "isEligibleForIntroOffer":
            respond(result) {
                let product = try await Self.product(id: Self.string(args, "productId"))
                return try await revfox.isEligibleForIntroOffer(product)
            }
        case "appTransaction":
            respond(result) { try await revfox.appTransaction().encoded }
        #if os(iOS)
            case "showStoreMessages":
                respond(result) {
                    let types = try (args["types"] as? [String]).map(Self.storeMessageTypes)
                    revfox.showStoreMessages(
                        types: types ?? Set(RevFoxStoreMessageType.allCases),
                        in: try Self.windowScene()
                    )
                    return nil
                }
            case "presentOfferCodeRedeemSheet":
                respond(result) {
                    try await revfox.presentOfferCodeRedeemSheet(in: Self.windowScene())
                    return nil
                }
            case "showManageSubscriptions":
                respond(result) {
                    try await revfox.showManageSubscriptions(
                        in: Self.windowScene(),
                        subscriptionGroupId: args["subscriptionGroupId"] as? String
                    )
                    return nil
                }
            case "beginRefundRequest":
                respond(result) {
                    try await Self.beginRefundRequest(purchaseId: Self.string(args, "purchaseId"))
                        .rawValue
                }
        #endif
        default:
            result(FlutterMethodNotImplemented)
        }
    }

    // MARK: - Calls

    @MainActor
    private static func initialize(_ args: [String: Any]) throws {
        let arguments = args as NSDictionary
        if RevFox.shared.isInitialized, arguments == initializedWith { return }

        // Customers report the plugin's version; it pins the native SDK's.
        if let version = args["sdkVersion"] as? String {
            RevFox.setPlatformInfo(RevFoxPlatformInfo(flavor: "flutter", version: version))
        }

        guard let baseURL = URL(string: try string(args, "baseUrl")) else {
            throw RevFoxError(
                code: "invalid_base_url",
                message: "baseUrl is not a valid URL."
            )
        }
        let finisher = RevFoxTransactionFinisher(
            rawValue: args["transactionFinisher"] as? String ?? ""
        ) ?? .automatic

        try RevFox.shared.initialize(
            RevFoxConfiguration(
                apiKey: try string(args, "apiKey"),
                baseURL: baseURL,
                customerId: args["customerId"] as? String,
                transactionFinisher: finisher,
                allowInsecure: args["allowInsecure"] as? Bool ?? false,
                showStoreMessagesAutomatically: args["showStoreMessagesAutomatically"] as? Bool
                    ?? true
            )
        )
        initializedWith = arguments
    }

    private static func setAttribute(_ field: String, value: String?) throws {
        let revfox = RevFox.shared
        switch field {
        case "email": revfox.setEmail(value)
        case "displayName": revfox.setDisplayName(value)
        case "phoneNumber": revfox.setPhoneNumber(value)
        case "pushToken": revfox.setPushToken(try value.map(pushToken))
        case "advertisingIdentifier": revfox.setAdvertisingIdentifier(value)
        case "trackingAuthorizationStatus":
            revfox.setTrackingAuthorizationStatus(try trackingStatus(value))
        case "mediaSource": revfox.setMediaSource(value)
        case "campaign": revfox.setCampaign(value)
        case "adGroup": revfox.setAdGroup(value)
        case "ad": revfox.setAd(value)
        case "keyword": revfox.setKeyword(value)
        case "creative": revfox.setCreative(value)
        case "adjustID": revfox.setAdjustID(value)
        case "appsflyerID": revfox.setAppsflyerID(value)
        case "appstackID": revfox.setAppstackID(value)
        case "fbAnonymousID": revfox.setFBAnonymousID(value)
        case "firebaseAppInstanceID": revfox.setFirebaseAppInstanceID(value)
        case "kochavaDeviceID": revfox.setKochavaDeviceID(value)
        case "singularDeviceID": revfox.setSingularDeviceID(value)
        case "tenjinAnalyticsInstallationID": revfox.setTenjinAnalyticsInstallationID(value)
        case "airshipChannelID": revfox.setAirshipChannelID(value)
        case "amplitudeDeviceID": revfox.setAmplitudeDeviceID(value)
        case "amplitudeUserID": revfox.setAmplitudeUserID(value)
        case "mixpanelDistinctID": revfox.setMixpanelDistinctID(value)
        case "mparticleID": revfox.setMparticleID(value)
        case "onesignalID": revfox.setOnesignalID(value)
        case "onesignalUserID": revfox.setOnesignalUserID(value)
        case "cleverTapID": revfox.setCleverTapID(value)
        case "postHogUserID": revfox.setPostHogUserID(value)
        case "customerioID": revfox.setCustomerioID(value)
        case "iterableUserID": revfox.setIterableUserID(value)
        case "iterableCampaignID": revfox.setIterableCampaignID(value)
        case "iterableTemplateID": revfox.setIterableTemplateID(value)
        case "brazeAliasName": revfox.setBrazeAliasName(value)
        case "brazeAliasLabel": revfox.setBrazeAliasLabel(value)
        default:
            throw RevFoxError(
                code: "invalid_attribute",
                message: "Unknown attribute \"\(field)\"."
            )
        }
    }

    @MainActor
    private static func purchase(_ args: [String: Any]) async throws -> RevFoxPurchaseResult {
        // Dart says which package the product was shown in: the cache keeps
        // one product per id, however it was last fetched.
        let product = try await product(id: string(args, "productId"))
            .shown(inPackage: args["packageId"] as? String)
        let offer = try (args["promoOffer"] as? [String: Any]).map(promoOffer)
        let token = try (args["appAccountToken"] as? String).map { value in
            guard let uuid = UUID(uuidString: value) else {
                throw RevFoxError(
                    code: "invalid_app_account_token",
                    message: "appAccountToken must be a UUID."
                )
            }
            return uuid
        }
        guard let offerId = args["offerId"] as? String else {
            return try await RevFox.shared.purchase(product, offer: offer, appAccountToken: token)
        }
        switch args["offerKind"] as? String {
        case RevFoxOfferKind.winBack.rawValue:
            return try await RevFox.shared.purchase(
                product,
                offer: offer,
                winBackOffer: try Self.offer(offerId, in: product.winBackOffers, of: product),
                appAccountToken: token
            )
        case RevFoxOfferKind.promotional.rawValue:
            if offer != nil {
                throw RevFoxError(
                    code: "conflicting_offers",
                    message: "A purchase can apply a promotional offer or a win-back offer, not both."
                )
            }
            return try await RevFox.shared.purchase(
                product,
                promotionalOffer: try Self.offer(offerId, in: product.promotionalOffers, of: product),
                appAccountToken: token
            )
        default:
            return try await RevFox.shared.purchase(product, offer: offer, appAccountToken: token)
        }
    }

    private static func offer(
        _ id: String,
        in offers: [RevFoxOffer],
        of product: RevFoxProduct
    ) throws -> RevFoxOffer {
        guard let offer = offers.first(where: { $0.id == id }) else {
            throw RevFoxError(
                code: "offer_not_found",
                message: "\"\(product.id)\" has no offer \"\(id)\".",
                userInfo: ["productId": product.id, "offerId": id]
            )
        }
        return offer
    }

    #if os(iOS)
        @MainActor
        private static func beginRefundRequest(
            purchaseId: String
        ) async throws -> RevFoxRefundRequestStatus {
            guard
                let purchase = RevFox.shared.currentCustomer?.purchases
                    .first(where: { $0.id == purchaseId })
            else {
                throw RevFoxError(
                    code: "refund_unavailable",
                    message: "No purchase \"\(purchaseId)\" on the current customer.",
                    userInfo: ["purchaseId": purchaseId]
                )
            }
            return try await RevFox.shared.beginRefundRequest(for: purchase, in: windowScene())
        }

        @MainActor
        private static func windowScene() throws -> UIWindowScene {
            guard
                let scene = UIApplication.shared.connectedScenes
                    .compactMap({ $0 as? UIWindowScene })
                    .first(where: { $0.activationState == .foregroundActive })
            else {
                throw RevFoxError(
                    code: "no_window_scene",
                    message: "No foreground window scene to show the sheet in."
                )
            }
            return scene
        }

        private static func storeMessageTypes(_ names: [String]) throws -> Set<RevFoxStoreMessageType> {
            Set(
                try names.map { name in
                    guard let type = RevFoxStoreMessageType(rawValue: name) else {
                        throw RevFoxError(
                            code: "invalid_arguments",
                            message: "Unknown store message type \"\(name)\"."
                        )
                    }
                    return type
                }
            )
        }
    #endif

    /// Finds the transaction StoreKit holds under `id` and submits it. The
    /// unfinished list is checked first: in observer mode the app has usually
    /// not finished it yet.
    private static func submitTransaction(id: String) async throws -> RevFoxCustomer {
        guard let transactionId = UInt64(id) else {
            throw RevFoxError(
                code: "invalid_transaction_id",
                message: "\"\(id)\" is not a StoreKit transaction id."
            )
        }
        for await verification in Transaction.unfinished
        where verification.unsafePayloadValue.id == transactionId {
            return try await RevFox.shared.submitTransaction(verification)
        }
        for await verification in Transaction.all
        where verification.unsafePayloadValue.id == transactionId {
            return try await RevFox.shared.submitTransaction(verification)
        }
        throw RevFoxError(
            code: "transaction_not_found",
            message: "StoreKit has no transaction \(id) on this device.",
            userInfo: ["transactionId": id]
        )
    }

    // MARK: - Helpers

    @MainActor
    private static func product(id: String) async throws -> RevFoxProduct {
        if let product = products[id] { return product }
        guard
            let product = remember(try await RevFox.shared.fetchProducts(ids: [id]))
                .first(where: { $0.id == id })
        else {
            throw RevFoxError(
                code: "product_not_found",
                message: "The App Store does not know a product \"\(id)\".",
                userInfo: ["productId": id]
            )
        }
        return product
    }

    @MainActor
    @discardableResult
    private static func remember(_ fetched: [RevFoxProduct]) -> [RevFoxProduct] {
        for product in fetched { products[product.id] = product }
        return fetched
    }

    private static func promoOffer(_ map: [String: Any]) throws -> RevFoxPromoOffer {
        guard
            let id = map["id"] as? String,
            let keyId = map["keyId"] as? String,
            let nonce = (map["nonce"] as? String).flatMap(UUID.init(uuidString:)),
            let signature = map["signature"] as? FlutterStandardTypedData,
            let timestamp = map["timestamp"] as? NSNumber
        else {
            throw RevFoxError(
                code: "invalid_promo_offer",
                message: "A promo offer needs an id, keyId, UUID nonce, signature and timestamp."
            )
        }
        return RevFoxPromoOffer(
            id: id,
            keyId: keyId,
            nonce: nonce,
            signature: signature.data,
            timestamp: timestamp.intValue
        )
    }

    /// APNs tokens reach Dart as hex, which is what the native SDK re-encodes
    /// the raw bytes into anyway.
    private static func pushToken(_ hex: String) throws -> Data {
        let invalid = RevFoxError(
            code: "invalid_push_token",
            message: "On iOS the push token must be the APNs device token in hex."
        )
        guard hex.count.isMultiple(of: 2) else { throw invalid }
        var data = Data(capacity: hex.count / 2)
        var index = hex.startIndex
        while index < hex.endIndex {
            let next = hex.index(index, offsetBy: 2)
            guard let byte = UInt8(hex[index..<next], radix: 16) else { throw invalid }
            data.append(byte)
            index = next
        }
        return data
    }

    private static func trackingStatus(_ name: String?) throws -> RevFoxTrackingAuthorizationStatus {
        switch name {
        case "authorized": return .authorized
        case "denied": return .denied
        case "restricted": return .restricted
        case "notDetermined": return .notDetermined
        default:
            throw RevFoxError(
                code: "invalid_attribute",
                message: "Unknown tracking authorization status \"\(name ?? "nil")\"."
            )
        }
    }

    private static func logLevel(_ name: Any?) throws -> RevFoxLogLevel {
        guard let level = RevFoxLogLevel.allCases.first(where: { $0.description == name as? String })
        else {
            throw RevFoxError(code: "invalid_log_level", message: "Unknown log level \(String(describing: name)).")
        }
        return level
    }

    private static func string(_ args: [String: Any], _ key: String) throws -> String {
        guard let value = args[key] as? String else {
            throw RevFoxError(code: "invalid_arguments", message: "\"\(key)\" must be a string.")
        }
        return value
    }

    private func dartLogHandler() -> RevFoxLogHandler {
        { [weak methods] level, message in
            DispatchQueue.main.async {
                methods?.invokeMethod(
                    "onLog",
                    arguments: ["level": level.description, "message": message]
                )
            }
        }
    }

    /// Answers `result` on the main thread with what `body` returns, or with
    /// the `RevFoxError` it throws.
    private func respond(
        _ result: @escaping FlutterResult,
        _ body: @escaping @MainActor () async throws -> Any?
    ) {
        Task { @MainActor in
            do {
                result(try await body())
            } catch let error as RevFoxError {
                result(FlutterError(code: error.code, message: error.message, details: error.userInfo))
            } catch {
                result(FlutterError(code: "unknown", message: String(describing: error), details: nil))
            }
        }
    }
}
