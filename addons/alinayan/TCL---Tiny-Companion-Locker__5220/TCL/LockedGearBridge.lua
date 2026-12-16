-- Optional integration with Locked Gear 1.5.2 via LibFilters public API.
local A = AlinayanTinyCompanionLocker
local LG_TAG = "LockedGear_Visibility"
local TAG = "AlinayanTinyCompanionLocker_LockedGear_Visibility"
local lib
local kinds = {}
local function visible(row, slot)
    if IsInGamepadPreferredMode() then return true end
    local bag = row
    if type(row) == "table" then bag, slot = row.bagId, row.slotIndex end
    if type(bag) ~= "number" or type(slot) ~= "number" or bag < 0 or slot < 0
        or bag == BAG_WORN or bag == BAG_COMPANION_WORN then return true end
    return not A.IsLocked(bag, slot)
end
local function sync(kind)
    if type(kind) ~= "number" then return end
    kinds[kind] = true
    local wanted = lib:IsFilterRegistered(LG_TAG, kind)
    local exists = lib:IsFilterRegistered(TAG, kind)
    if wanted and not exists then
        lib:RegisterFilter(TAG, kind, function(row, slot)
            if not lib:IsFilterRegistered(LG_TAG, kind) then return true end
            return visible(row, slot)
        end)
    elseif exists and not wanted then
        lib:UnregisterFilter(TAG, kind)
    end
end
function A.RefreshLockedGear()
    if not lib then return end
    for kind in pairs(kinds) do
        if lib:IsFilterRegistered(LG_TAG, kind) then
            lib:RequestUpdate(kind)
        end
    end
end
function A.InitLockedGearBridge()
    if lib then return end
    local candidate = LibFilters3
    if not candidate or not candidate.RegisterFilter or not candidate.UnregisterFilter
        or not candidate.IsFilterRegistered or not candidate.RequestUpdate then return end
    -- Observe only the Locked Gear tag; never replace any existing callback or ESO API.
    lib = candidate
    SecurePostHook(lib, "RegisterFilter", function(_, tag, kind)
        if tag == LG_TAG then sync(kind) end
    end)
    SecurePostHook(lib, "UnregisterFilter", function(_, tag, kind)
        if tag ~= LG_TAG then return end
        if kind ~= nil then sync(kind) else
            for known in pairs(kinds) do sync(known) end
        end
    end)
    -- Catch a filter that was already registered before TCL initialized.
    for _, name in ipairs({
        "LF_INVENTORY", "LF_BANK_DEPOSIT", "LF_BANK_WITHDRAW",
        "LF_GUILDBANK_DEPOSIT", "LF_GUILDBANK_WITHDRAW",
        "LF_HOUSE_BANK_DEPOSIT", "LF_HOUSE_BANK_WITHDRAW",
        "LF_FURNITURE_VAULT_DEPOSIT", "LF_FURNITURE_VAULT_WITHDRAW",
        "LF_VENDOR_SELL", "LF_GUILDSTORE_SELL", "LF_FENCE_SELL", "LF_FENCE_LAUNDER",
        "LF_MAIL_SEND", "LF_TRADE", "LF_SMITHING_IMPROVEMENT", "LF_JEWELRY_IMPROVEMENT", "LF_RETRAIT",
    }) do
        local kind = _G[name]
        if type(kind) == "number" and lib:IsFilterRegistered(LG_TAG, kind) then
            sync(kind)
            lib:RequestUpdate(kind)
        end
    end
end
