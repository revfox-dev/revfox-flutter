package com.revfox.flutter

import com.revfox.RevFoxCustomer
import com.revfox.RevFoxOffer
import com.revfox.RevFoxPackage
import com.revfox.RevFoxProduct
import com.revfox.RevFoxPurchaseResult
import com.revfox.RevFoxPurchaseStatus
import com.revfox.RevFoxSubscriptionPeriod
import com.revfox.RevFoxTransaction

// What crosses the method channel: maps of standard-codec values. Enums travel
// by name, dates as epoch milliseconds, decimals as plain strings so no
// precision is lost on the way.

internal fun RevFoxCustomer.encode(): Map<String, Any?> = mapOf(
    "id" to id,
    "isAnonymous" to isAnonymous,
    "benefits" to benefits,
    "purchases" to purchases.map { it.encode() },
)

private fun RevFoxPurchaseStatus.encode(): Map<String, Any?> = mapOf(
    "id" to id,
    "productId" to productId,
    "store" to store,
    "environment" to environment.name,
    "benefits" to benefits,
    "isActive" to isActive,
    "willRenew" to willRenew,
    "inGracePeriod" to inGracePeriod,
    "ownership" to ownership.name,
    "purchasedAt" to purchasedAt.time,
    "renewedAt" to renewedAt?.time,
    "expiresAt" to expiresAt?.time,
    "unsubscribedAt" to unsubscribedAt?.time,
    "billingIssueDetectedAt" to billingIssueDetectedAt?.time,
)

private fun RevFoxSubscriptionPeriod.encode(): Map<String, Any?> = mapOf(
    "unit" to unit.name,
    "value" to value,
)

private fun RevFoxOffer.encode(): Map<String, Any?> = mapOf(
    "id" to id,
    "kind" to kind.name,
    "paymentMode" to paymentMode.name,
    "price" to price.toPlainString(),
    "displayPrice" to displayPrice,
    "period" to period.encode(),
    "periodCount" to periodCount,
)

internal fun RevFoxProduct.encode(): Map<String, Any?> = mapOf(
    "id" to id,
    "kind" to kind.name,
    "title" to title,
    "description" to description,
    "price" to price.toPlainString(),
    "displayPrice" to displayPrice,
    "currencyCode" to currencyCode,
    "currencySymbol" to currencySymbol,
    "subscriptionPeriod" to subscriptionPeriod?.encode(),
    "subscriptionGroupId" to subscriptionGroupId,
    "isFamilyShareable" to isFamilyShareable,
    "introductoryOffer" to introductoryOffer?.encode(),
    "promotionalOffers" to promotionalOffers.map { it.encode() },
    "packageId" to packageId,
)

internal fun RevFoxPackage.encode(): Map<String, Any?> = mapOf(
    "id" to id,
    "displayName" to displayName,
    "products" to products.map { it.encode() },
    "metadata" to metadata,
)

private fun RevFoxTransaction.encode(): Map<String, Any?> = mapOf(
    "id" to id,
    "originalTransactionId" to originalTransactionId,
    "customerId" to customerId,
    "ownerId" to ownerId,
    "accountId" to accountId,
    "environment" to environment,
    "store" to store,
    "productId" to productId,
    "productDisplayName" to productDisplayName,
    "country" to country,
    "purchasedAt" to purchasedAt.time,
    "expiresAt" to expiresAt?.time,
    "price" to price,
    "priceInPurchasedCurrency" to priceInPurchasedCurrency,
    "amountPaid" to amountPaid,
    "currency" to currency,
    "type" to type,
    "renewalNumber" to renewalNumber,
    "commissionPercentage" to commissionPercentage,
    "taxPercentage" to taxPercentage,
    "benefits" to benefits,
    "purchaseToken" to purchaseToken,
)

internal fun RevFoxPurchaseResult.encode(): Map<String, Any?> = when (this) {
    is RevFoxPurchaseResult.Success -> mapOf(
        "status" to "success",
        "transaction" to transaction.encode(),
        "customer" to customer.encode(),
    )
    RevFoxPurchaseResult.UserCancelled -> mapOf("status" to "userCancelled")
    RevFoxPurchaseResult.Pending -> mapOf("status" to "pending")
}
