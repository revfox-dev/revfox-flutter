package com.revfox.flutter

import android.app.Activity
import android.content.Context
import android.os.Handler
import android.os.Looper
import com.android.billingclient.api.Purchase
import com.revfox.RevFox
import com.revfox.RevFoxConfiguration
import com.revfox.RevFoxEnvironment
import com.revfox.RevFoxError
import com.revfox.RevFoxLogHandler
import com.revfox.RevFoxLogLevel
import com.revfox.RevFoxPlatformInfo
import com.revfox.RevFoxProduct
import com.revfox.RevFoxTransactionFinisher
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.embedding.engine.plugins.activity.ActivityAware
import io.flutter.embedding.engine.plugins.activity.ActivityPluginBinding
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.MethodChannel.MethodCallHandler
import io.flutter.plugin.common.MethodChannel.Result
import java.util.concurrent.ConcurrentHashMap
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.cancel
import kotlinx.coroutines.launch
import org.json.JSONException

/** Bridges `package:revfox` to [RevFox.shared]. */
public class RevFoxFlutterPlugin : FlutterPlugin, MethodCallHandler, ActivityAware, EventChannel.StreamHandler {

    private companion object {
        /**
         * The arguments [RevFox.shared] was initialized with. It lives for the
         * whole process while a Flutter hot restart does not, so the same call
         * arriving again is answered as a success rather than
         * `already_initialized`.
         */
        @Volatile
        var initializedWith: Map<*, *>? = null

        /**
         * Products handed to Dart, by id. Dart only sends an id back, and
         * [RevFox.purchase] wants the product it came from.
         */
        val products = ConcurrentHashMap<String, RevFoxProduct>()
    }

    private lateinit var context: Context
    private lateinit var methods: MethodChannel
    private lateinit var events: EventChannel
    private lateinit var scope: CoroutineScope
    private val mainHandler = Handler(Looper.getMainLooper())
    private var activity: Activity? = null
    private var updates: Job? = null

    // region FlutterPlugin

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        context = binding.applicationContext
        // Main, because a Result must be answered on the platform thread.
        scope = CoroutineScope(SupervisorJob() + Dispatchers.Main.immediate)
        methods = MethodChannel(binding.binaryMessenger, "revfox")
        methods.setMethodCallHandler(this)
        events = EventChannel(binding.binaryMessenger, "revfox/customer_updates")
        events.setStreamHandler(this)
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        methods.setMethodCallHandler(null)
        events.setStreamHandler(null)
        scope.cancel()
    }

    // endregion

    // region ActivityAware

    override fun onAttachedToActivity(binding: ActivityPluginBinding) {
        activity = binding.activity
    }

    override fun onDetachedFromActivityForConfigChanges() {
        activity = null
    }

    override fun onReattachedToActivityForConfigChanges(binding: ActivityPluginBinding) {
        activity = binding.activity
    }

    override fun onDetachedFromActivity() {
        activity = null
    }

    // endregion

    // region StreamHandler

    override fun onListen(arguments: Any?, sink: EventChannel.EventSink) {
        // A hot restart listens again without cancelling the old Dart stream.
        updates?.cancel()
        updates = scope.launch {
            RevFox.shared.customerUpdates.collect { sink.success(it.encode()) }
        }
    }

    override fun onCancel(arguments: Any?) {
        updates?.cancel()
        updates = null
    }

    // endregion

    override fun onMethodCall(call: MethodCall, result: Result) {
        val revfox = RevFox.shared
        when (call.method) {
            "setLogLevel" -> respond(result) {
                RevFox.logLevel = RevFoxLogLevel.valueOf(call.argument<String>("level")!!)
                null
            }
            "setLogHandlerEnabled" -> respond(result) {
                RevFox.logHandler = if (call.argument<Boolean>("enabled") == true) dartLogHandler() else null
                null
            }
            "initialize" -> respond(result) { initialize(call.arguments as Map<*, *>) }
            "isInitialized" -> respond(result) { revfox.isInitialized }
            "currentCustomerId" -> respond(result) { revfox.currentCustomerId }
            "currentCustomer" -> respond(result) { revfox.currentCustomer?.encode() }
            "setCustomer" -> respond(result) { revfox.setCustomer(call.argument<String>("id")!!).encode() }
            "clearCustomer" -> respond(result) {
                revfox.clearCustomer()
                null
            }
            "setAttributes" -> respond(result) {
                revfox.setAttributes(call.argument<Map<String, String?>>("attributes")!!)
                null
            }
            "collectDeviceIdentifiers" -> respond(result) {
                revfox.collectDeviceIdentifiers()
                null
            }
            "setAutomaticDeviceIdentifierCollectionEnabled" -> respond(result) {
                revfox.automaticDeviceIdentifierCollectionEnabled = call.argument<Boolean>("enabled") ?: true
                null
            }
            // Apple Search Ads attribution has no Android counterpart.
            "enableAdServicesAttributionTokenCollection" -> respond(result) { null }
            "setAttribute" -> respond(result) {
                setAttribute(call.argument<String>("field")!!, call.argument<String>("value"))
                null
            }
            "fetchProducts" -> respond(result) {
                revfox.fetchProducts(call.argument<List<String>>("ids")!!).remembered().map { it.encode() }
            }
            "fetchPackage" -> respond(result) {
                val pkg = revfox.fetchPackage(call.argument<String>("id")!!)
                pkg.products.remembered()
                pkg.encode()
            }
            "purchase" -> respond(result) { purchase(call) }
            "submitPlayStorePurchase" -> respond(result) {
                val purchase = try {
                    Purchase(call.argument<String>("originalJson")!!, call.argument<String>("signature")!!)
                } catch (e: JSONException) {
                    throw RevFoxError("invalid_purchase", "originalJson is not a Play purchase: ${e.message}")
                }
                revfox.submitTransaction(purchase).encode()
            }
            "submitAppStoreTransaction" -> result.error(
                "unsupported_platform",
                "submitAppStoreTransaction is iOS only. Use submitPlayStorePurchase on Android.",
                null,
            )
            "restorePurchases" -> respond(result) { revfox.restorePurchases().encode() }
            else -> result.notImplemented()
        }
    }

    private fun initialize(arguments: Map<*, *>) {
        if (RevFox.shared.isInitialized && arguments == initializedWith) return

        // Customers report the plugin's version; it pins the native SDK's.
        (arguments["sdkVersion"] as String?)?.let { RevFox.setPlatformInfo(RevFoxPlatformInfo("flutter", it)) }

        RevFox.shared.initialize(
            context,
            RevFoxConfiguration(
                apiKey = arguments["apiKey"] as String,
                baseUrl = arguments["baseUrl"] as String,
                customerId = arguments["customerId"] as String?,
                transactionFinisher = RevFoxTransactionFinisher.valueOf(arguments["transactionFinisher"] as String),
                allowInsecure = arguments["allowInsecure"] as Boolean,
                environment = (arguments["environment"] as String?)?.let(RevFoxEnvironment::valueOf),
                consumableProductIds = (arguments["consumableProductIds"] as List<*>).map { it as String }.toSet(),
            ),
        )
        initializedWith = arguments
    }

    private fun setAttribute(field: String, value: String?) {
        val revfox = RevFox.shared
        when (field) {
            "email" -> revfox.setEmail(value)
            "displayName" -> revfox.setDisplayName(value)
            "phoneNumber" -> revfox.setPhoneNumber(value)
            "pushToken" -> revfox.setPushToken(value)
            "advertisingIdentifier" -> revfox.setAdvertisingIdentifier(value)
            // App Tracking Transparency has no Android counterpart.
            "trackingAuthorizationStatus" -> Unit
            "mediaSource" -> revfox.setMediaSource(value)
            "campaign" -> revfox.setCampaign(value)
            "adGroup" -> revfox.setAdGroup(value)
            "ad" -> revfox.setAd(value)
            "keyword" -> revfox.setKeyword(value)
            "creative" -> revfox.setCreative(value)
            "adjustID" -> revfox.setAdjustID(value)
            "appsflyerID" -> revfox.setAppsflyerID(value)
            "appstackID" -> revfox.setAppstackID(value)
            "fbAnonymousID" -> revfox.setFBAnonymousID(value)
            "firebaseAppInstanceID" -> revfox.setFirebaseAppInstanceID(value)
            "kochavaDeviceID" -> revfox.setKochavaDeviceID(value)
            "singularDeviceID" -> revfox.setSingularDeviceID(value)
            "tenjinAnalyticsInstallationID" -> revfox.setTenjinAnalyticsInstallationID(value)
            "airshipChannelID" -> revfox.setAirshipChannelID(value)
            "amplitudeDeviceID" -> revfox.setAmplitudeDeviceID(value)
            "amplitudeUserID" -> revfox.setAmplitudeUserID(value)
            "mixpanelDistinctID" -> revfox.setMixpanelDistinctID(value)
            "mparticleID" -> revfox.setMparticleID(value)
            "onesignalID" -> revfox.setOnesignalID(value)
            "onesignalUserID" -> revfox.setOnesignalUserID(value)
            "cleverTapID" -> revfox.setCleverTapID(value)
            "postHogUserID" -> revfox.setPostHogUserID(value)
            "customerioID" -> revfox.setCustomerioID(value)
            "iterableUserID" -> revfox.setIterableUserID(value)
            "iterableCampaignID" -> revfox.setIterableCampaignID(value)
            "iterableTemplateID" -> revfox.setIterableTemplateID(value)
            "brazeAliasName" -> revfox.setBrazeAliasName(value)
            "brazeAliasLabel" -> revfox.setBrazeAliasLabel(value)
            else -> throw RevFoxError("invalid_attribute", "Unknown attribute \"$field\".")
        }
    }

    private suspend fun purchase(call: MethodCall): Map<String, Any?> {
        val activity = activity ?: throw RevFoxError(
            "no_activity",
            "A purchase needs a foreground activity for Google Play to show its sheet over.",
        )
        // Dart says which package the product was shown in: the cache keeps
        // one product per id, however it was last fetched.
        val product = product(call.argument<String>("productId")!!).copy(packageId = call.argument<String>("packageId"))
        val offer = call.argument<String>("offerId")?.let { offerId ->
            (listOfNotNull(product.introductoryOffer) + product.promotionalOffers).firstOrNull { it.id == offerId }
                ?: throw RevFoxError(
                    "offer_not_found",
                    "\"${product.id}\" has no offer \"$offerId\" this customer is eligible for.",
                    mapOf("productId" to product.id, "offerId" to offerId),
                )
        }
        return RevFox.shared.purchase(
            activity,
            product,
            offer = offer,
            obfuscatedAccountId = call.argument<String>("obfuscatedAccountId"),
        ).encode()
    }

    private suspend fun product(id: String): RevFoxProduct =
        products[id]
            ?: RevFox.shared.fetchProducts(listOf(id)).remembered().firstOrNull { it.id == id }
            ?: throw RevFoxError(
                "product_not_found",
                "Google Play does not know a product \"$id\".",
                mapOf("productId" to id),
            )

    private fun List<RevFoxProduct>.remembered(): List<RevFoxProduct> = onEach { products[it.id] = it }

    private fun dartLogHandler() = RevFoxLogHandler { level, message ->
        mainHandler.post {
            methods.invokeMethod("onLog", mapOf("level" to level.name, "message" to message))
        }
    }

    /** Answers [result] with what [block] returns, or with the [RevFoxError] it throws. */
    private fun respond(result: Result, block: suspend () -> Any?) {
        scope.launch {
            val value = try {
                block()
            } catch (e: RevFoxError) {
                result.error(e.code, e.message, e.userInfo)
                return@launch
            } catch (e: CancellationException) {
                throw e
            } catch (e: Exception) {
                result.error("unknown", e.message ?: e.toString(), null)
                return@launch
            }
            result.success(value)
        }
    }
}
