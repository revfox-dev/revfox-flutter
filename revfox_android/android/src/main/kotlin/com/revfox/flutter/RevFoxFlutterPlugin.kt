package com.revfox.flutter

import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Handler
import android.os.Looper
import com.android.billingclient.api.Purchase
import com.revfox.PurchasesCompletedBy
import com.revfox.RevFox
import com.revfox.RevFoxConfiguration
import com.revfox.RevFoxEnvironment
import com.revfox.RevFoxException
import com.revfox.RevFoxLogHandler
import com.revfox.RevFoxLogLevel
import com.revfox.RevFoxPlatformInfo
import com.revfox.RevFoxProduct
import com.revfox.RevFoxPurchaseResult
import com.revfox.RevFoxReplacementMode
import com.revfox.RevFoxSubscriptionReplacement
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
import kotlinx.coroutines.flow.filterNotNull
import kotlinx.coroutines.launch
import org.json.JSONException

/** Bridges `package:revfox` to [RevFox]. */
public class RevFoxFlutterPlugin : FlutterPlugin, MethodCallHandler, ActivityAware, EventChannel.StreamHandler {

    private companion object {
        /**
         * The arguments [RevFox] was initialized with. It lives for the
         * whole process while a Flutter hot restart does not, so the same call
         * arriving again is answered as a success rather than
         * `already_initialized`.
         */
        @Volatile
        var initializedWith: Map<*, *>? = null

        /**
         * Products handed to Dart, by id. Dart only sends an id back, and
         * [RevFox.purchase] wants the product or base plan it came from.
         */
        val products = ConcurrentHashMap<String, ChannelProduct>()
    }

    private lateinit var context: Context
    private lateinit var methods: MethodChannel
    private lateinit var events: EventChannel
    private lateinit var purchaseIntents: EventChannel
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
        purchaseIntents = EventChannel(binding.binaryMessenger, "revfox/purchase_intents")
        // Play has no purchases started from the store listing.
        purchaseIntents.setStreamHandler(object : EventChannel.StreamHandler {
            override fun onListen(arguments: Any?, sink: EventChannel.EventSink) = Unit
            override fun onCancel(arguments: Any?) = Unit
        })
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        methods.setMethodCallHandler(null)
        events.setStreamHandler(null)
        purchaseIntents.setStreamHandler(null)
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
            RevFox.customer.filterNotNull().collect { sink.success(it.encode()) }
        }
    }

    override fun onCancel(arguments: Any?) {
        updates?.cancel()
        updates = null
    }

    // endregion

    override fun onMethodCall(call: MethodCall, result: Result) {
        when (call.method) {
            "setLogLevel" -> respond(result) {
                RevFox.logLevel = RevFoxLogLevel.valueOf(call.argument<String>("level")!!)
                null
            }
            "setLogHandlerEnabled" -> respond(result) {
                RevFox.logHandler = if (call.argument<Boolean>("enabled") == true) dartLogHandler() else null
                null
            }
            "initialize" -> respond(result) {
                initialize(call.arguments as Map<*, *>)
                null
            }
            "isInitialized" -> respond(result) { RevFox.isInitialized }
            "currentCustomerId" -> respond(result) { RevFox.customerId }
            "currentCustomer" -> respond(result) { RevFox.customer.value?.encode() }
            "setCustomer" -> respond(result) { RevFox.setCustomer(call.argument<String>("id")!!).encode() }
            "clearCustomer" -> respond(result) {
                RevFox.clearCustomer()
                null
            }
            "setAttributes" -> respond(result) {
                RevFox.attributes.set(call.argument<Map<String, String?>>("attributes")!!)
                null
            }
            "collectDeviceIdentifiers" -> respond(result) {
                RevFox.attributes.collectDeviceIdentifiers()
                null
            }
            "setAutomaticDeviceIdentifierCollectionEnabled" -> respond(result) {
                RevFox.attributes.automaticDeviceIdentifierCollectionEnabled = call.argument<Boolean>("enabled") ?: true
                null
            }
            // Apple Search Ads attribution has no Android counterpart.
            "enableAdServicesAttributionTokenCollection" -> respond(result) { null }
            "setAttribute" -> respond(result) {
                setAttribute(call.argument<String>("field")!!, call.argument<String>("value"))
                null
            }
            "fetchProducts" -> respond(result) {
                val ids = call.argument<List<String>>("ids")!!
                RevFox.fetchProducts(ids).remembered().inRequestedOrder(ids).map { it.encode() }
            }
            "fetchPackage" -> respond(result) {
                val pkg = RevFox.fetchPackage(call.argument<String>("id")!!)
                pkg.encode(pkg.products.remembered())
            }
            "fetchPackages" -> respond(result) {
                val packages = RevFox.fetchPackages()
                mapOf(
                    "current" to packages.current?.id,
                    "all" to packages.all.values.map { it.encode(it.products.remembered()) },
                )
            }
            "purchase" -> respond(result) { purchase(call) }
            "submitPlayStorePurchase" -> respond(result) {
                val purchase = try {
                    Purchase(call.argument<String>("originalJson")!!, call.argument<String>("signature")!!)
                } catch (e: JSONException) {
                    throw PluginException("invalid_purchase", "originalJson is not a Play purchase: ${e.message}")
                }
                RevFox.syncPurchase(purchase).encode()
            }
            "submitAppStoreTransaction" -> result.error(
                "unsupported_platform",
                "submitAppStoreTransaction is iOS only. Use submitPlayStorePurchase on Android.",
                null,
            )
            "restorePurchases" -> respond(result) { RevFox.restorePurchases().encode() }
            // Play lists win-back offers with the base plan's other offers.
            "eligibleWinBackOffers" -> respond(result) { emptyList<Any>() }
            "isEligibleForIntroOffer" -> respond(result) {
                when (val product = product(call.argument<String>("productId")!!)) {
                    is ChannelProduct.BasePlan -> RevFox.isEligibleForIntroOffer(product.basePlan)
                    is ChannelProduct.OneTime -> false
                }
            }
            "showStoreMessages" -> respond(result) {
                RevFox.showInAppMessages(requireActivity("Google Play shows its messages over an activity."))
                null
            }
            "showManageSubscriptions" -> respond(result) {
                showManageSubscriptions(call.argument<String>("subscriptionGroupId"))
                null
            }
            "presentOfferCodeRedeemSheet", "beginRefundRequest", "appTransaction" -> result.error(
                "unsupported_platform",
                "${call.method} is iOS only.",
                null,
            )
            else -> result.notImplemented()
        }
    }

    private fun initialize(arguments: Map<*, *>) {
        if (RevFox.isInitialized && arguments == initializedWith) return

        // Customers report the plugin's version; it pins the native SDK's.
        (arguments["sdkVersion"] as String?)?.let { RevFox.setPlatformInfo(RevFoxPlatformInfo("flutter", it)) }

        RevFox.initialize(
            context,
            RevFoxConfiguration(
                apiKey = arguments["apiKey"] as String,
                baseUrl = arguments["baseUrl"] as String,
                customerId = arguments["customerId"] as String?,
                purchasesCompletedBy = when (val finisher = arguments["transactionFinisher"] as String) {
                    "AUTOMATIC" -> PurchasesCompletedBy.REVFOX
                    "MANUAL" -> PurchasesCompletedBy.MY_APP
                    else -> throw IllegalArgumentException("Unknown transactionFinisher \"$finisher\".")
                },
                allowInsecure = arguments["allowInsecure"] as Boolean,
                showInAppMessagesAutomatically = arguments["showStoreMessagesAutomatically"] as Boolean? ?: true,
                environment = (arguments["environment"] as String?)?.let(RevFoxEnvironment::valueOf),
                consumableProductIds = (arguments["consumableProductIds"] as List<*>).map { it as String }.toSet(),
            ),
        )
        initializedWith = arguments
    }

    private fun setAttribute(field: String, value: String?) {
        val attributes = RevFox.attributes
        when (field) {
            "email" -> attributes.setEmail(value)
            "displayName" -> attributes.setDisplayName(value)
            "phoneNumber" -> attributes.setPhoneNumber(value)
            "pushToken" -> attributes.setPushToken(value)
            "advertisingIdentifier" -> attributes.setAdvertisingId(value)
            // App Tracking Transparency has no Android counterpart.
            "trackingAuthorizationStatus" -> Unit
            "mediaSource" -> attributes.setMediaSource(value)
            "campaign" -> attributes.setCampaign(value)
            "adGroup" -> attributes.setAdGroup(value)
            "ad" -> attributes.setAd(value)
            "keyword" -> attributes.setKeyword(value)
            "creative" -> attributes.setCreative(value)
            "adjustID" -> attributes.setAdjustId(value)
            "appsflyerID" -> attributes.setAppsflyerId(value)
            "appstackID" -> attributes.setAppstackId(value)
            "fbAnonymousID" -> attributes.setFbAnonymousId(value)
            "firebaseAppInstanceID" -> attributes.setFirebaseAppInstanceId(value)
            "kochavaDeviceID" -> attributes.setKochavaDeviceId(value)
            "singularDeviceID" -> attributes.setSingularDeviceId(value)
            "tenjinAnalyticsInstallationID" -> attributes.setTenjinAnalyticsInstallationId(value)
            "airshipChannelID" -> attributes.setAirshipChannelId(value)
            "amplitudeDeviceID" -> attributes.setAmplitudeDeviceId(value)
            "amplitudeUserID" -> attributes.setAmplitudeUserId(value)
            "mixpanelDistinctID" -> attributes.setMixpanelDistinctId(value)
            "mparticleID" -> attributes.setMparticleId(value)
            "onesignalID" -> attributes.setOnesignalId(value)
            "onesignalUserID" -> attributes.setOnesignalUserId(value)
            "cleverTapID" -> attributes.setCleverTapId(value)
            "postHogUserID" -> attributes.setPostHogUserId(value)
            "customerioID" -> attributes.setCustomerioId(value)
            "iterableUserID" -> attributes.setIterableUserId(value)
            "iterableCampaignID" -> attributes.setIterableCampaignId(value)
            "iterableTemplateID" -> attributes.setIterableTemplateId(value)
            "brazeAliasName" -> attributes.setBrazeAliasName(value)
            "brazeAliasLabel" -> attributes.setBrazeAliasLabel(value)
            else -> throw PluginException("invalid_attribute", "Unknown attribute \"$field\".")
        }
    }

    private fun requireActivity(why: String): Activity =
        activity ?: throw PluginException("no_activity", "No foreground activity. $why")

    private fun showManageSubscriptions(productId: String?) {
        val url = Uri.parse("https://play.google.com/store/account/subscriptions").buildUpon()
            .apply {
                if (productId != null) {
                    appendQueryParameter("sku", productId)
                    appendQueryParameter("package", context.packageName)
                }
            }
            .build()
        val intent = Intent(Intent.ACTION_VIEW, url)
        val activity = activity
        try {
            if (activity != null) {
                activity.startActivity(intent)
            } else {
                context.startActivity(intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
            }
        } catch (e: ActivityNotFoundException) {
            throw PluginException("store_problem", "Nothing on this device can open Google Play's subscriptions page.")
        }
    }

    private suspend fun purchase(call: MethodCall): Map<String, Any?> {
        val activity = requireActivity("Google Play shows its purchase sheet over an activity.")
        // Dart says which package the product was shown in: the cache keeps
        // one product per id, however it was last fetched.
        val packageId = call.argument<String>("packageId")
        val offerId = call.argument<String>("offerId")
        val obfuscatedAccountId = call.argument<String>("obfuscatedAccountId")
        val isPersonalizedPrice = call.argument<Boolean>("isPersonalizedPrice") ?: false
        val result: RevFoxPurchaseResult = when (val product = product(call.argument<String>("productId")!!)) {
            is ChannelProduct.OneTime -> {
                if (offerId != null) throw offerNotFound(product.id, offerId)
                RevFox.purchase(
                    activity,
                    product.product.copy(packageId = packageId),
                    obfuscatedAccountId,
                    isPersonalizedPrice,
                )
            }
            is ChannelProduct.BasePlan -> {
                val basePlan = product.basePlan.copy(packageId = packageId)
                val offer = offerId?.let { id ->
                    basePlan.offers.firstOrNull { it.id == id } ?: throw offerNotFound(product.id, id)
                }
                RevFox.purchase(
                    activity,
                    basePlan,
                    offer,
                    obfuscatedAccountId,
                    isPersonalizedPrice,
                    replacing = call.argument<Map<String, String>>("replacing")?.let { replacement ->
                        RevFoxSubscriptionReplacement(
                            oldProductId = replacement.getValue("oldProductId"),
                            mode = RevFoxReplacementMode.valueOf(replacement.getValue("mode")),
                        )
                    },
                )
            }
        }
        return result.encode()
    }

    private fun offerNotFound(productId: String, offerId: String) = PluginException(
        "offer_not_found",
        "\"$productId\" has no offer \"$offerId\" this customer is eligible for.",
        mapOf("productId" to productId, "offerId" to offerId),
    )

    private suspend fun product(id: String): ChannelProduct =
        products[id]
            ?: RevFox.fetchProducts(listOf(id)).remembered().firstOrNull { it.id == id }
            ?: throw PluginException(
                "product_not_found",
                "Google Play does not know a product \"$id\".",
                mapOf("productId" to id),
            )

    private fun List<RevFoxProduct>.remembered(): List<ChannelProduct> =
        flatMap { it.flatten() }.onEach { products[it.id] = it }

    /** The SDK groups base plans under their subscription; Dart gets them in the order it asked for. */
    private fun List<ChannelProduct>.inRequestedOrder(ids: List<String>): List<ChannelProduct> =
        sortedBy { product -> ids.indexOfFirst { it == product.id || it == product.id.substringBefore(':') } }

    private fun dartLogHandler() = RevFoxLogHandler { level, message ->
        mainHandler.post {
            methods.invokeMethod("onLog", mapOf("level" to level.name, "message" to message))
        }
    }

    /** Answers [result] with what [block] returns, or with the [RevFoxException] it throws. */
    private fun respond(result: Result, block: suspend () -> Any?) {
        scope.launch {
            val value = try {
                block()
            } catch (e: RevFoxException) {
                result.error(e.channelCode, e.message, e.channelDetails())
                return@launch
            } catch (e: PluginException) {
                result.error(e.code, e.message, e.details)
                return@launch
            } catch (e: CancellationException) {
                throw e
            } catch (e: Exception) {
                result.error("unknown", e.message ?: e.toString(), null)
                return@launch
            }
            // A block that ends in a call returning nothing yields Unit, which the
            // channel cannot encode: Dart gets null for it.
            result.success(value.takeUnless { it == Unit })
        }
    }
}

/** A failure the plugin itself reports, under the same string codes as the SDK's. */
private class PluginException(
    val code: String,
    message: String,
    val details: Map<String, String> = emptyMap(),
) : Exception(message)
