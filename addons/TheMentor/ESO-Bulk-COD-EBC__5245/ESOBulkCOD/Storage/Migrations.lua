local EBC = ESOBulkCOD

-- The only supported migration is an empty, fresh root to schema 1.
-- Never replace or reset an existing unknown schema.
function EBC.ValidateRoot(root)
    if type(root) ~= "table" then return false, "INVALID_ROOT" end
    if next(root) == nil then return true, "FRESH" end
    if root.schemaVersion ~= EBC.schemaVersion then
        return false, "UNSUPPORTED_SCHEMA"
    end
    if type(root.accounts) ~= "table" then return false, "INVALID_ACCOUNTS" end
    return true, "CURRENT"
end

function EBC.NewScope()
    return {
        settings = EBC.DefaultSettings(),
        packages = {},
        transactions = {},
        auditLog = {},
        recovery = {},
    }
end

function EBC.ValidateScope(scope)
    if type(scope) ~= "table" then return false end
    for _, key in ipairs({"settings", "packages", "transactions", "auditLog", "recovery"}) do
        if type(scope[key]) ~= "table" then return false end
    end
    local s = scope.settings
    if s.language ~= "en" or s.priceProvider ~= "TTC_IF_AVAILABLE" or not ({SUGGESTED=true,AVERAGE=true,MINIMUM=true,SALE_AVERAGE=true,MANUAL=true})[s.valuation]
        or type(s.marketPercentage)~="number" or s.marketPercentage<1 or s.marketPercentage>1000 or s.marketPercentage~=math.floor(s.marketPercentage)
        or (s.postageMode~="SELLER_PAYS" and s.postageMode~="BUYER_COVERS") or type(s.debug) ~= "boolean" then
        return false
    end
    local count = 0
    for k, v in pairs(scope.auditLog) do
        if type(k) ~= "number" or k < 1 or k > EBC.auditLimit or k ~= math.floor(k)
            or type(v) ~= "table" or type(v.event) ~= "string" or type(v.timestamp) ~= "number" then
            return false
        end
        count = count + 1
    end
    for i = 1, count do
        if scope.auditLog[i] == nil then return false end
    end
    return true
end
