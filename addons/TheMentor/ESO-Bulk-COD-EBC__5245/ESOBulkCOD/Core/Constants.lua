ESOBulkCOD = {
    name = "ESOBulkCOD",
    version = "1.0.0",
    controlledQA = false, -- private test configuration remains available in source
    publicMailEnabled = true, -- assisted sending; each letter requires manual confirmation
    schemaVersion = 1,
    auditLimit = 100,
    maxPricingGold = 1000000000000, -- local arithmetic guard, not an ESO COD limit
    initialized = false,
    mailEnabled = false,
}

function ESOBulkCOD.DefaultSettings()
    return {
        language = "en",
        priceProvider = "TTC_IF_AVAILABLE",
        valuation = "SUGGESTED",
        marketPercentage = 100,
        postageMode = "SELLER_PAYS",
        debug = false,
    }
end
