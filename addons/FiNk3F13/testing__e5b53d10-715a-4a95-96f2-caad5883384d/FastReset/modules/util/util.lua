FastReset = FastReset or {}
FastReset.util = FastReset.util or {}

function FastReset.debug(str)
    if FastReset.savedVariables.verboseModeEnabled then
        d("|c" .. FastReset.color .. "FastReset: " .. tostring(type(str)=="number" and GetString(str) or str) .. "|r")
    end
end

function FastReset.util.filterName(unfiltered)
    local i, j = string.find(unfiltered, "%^")
    if i == nil then
        return unfiltered
    end
    return string.sub(unfiltered, 1, i-1)
end

function FastReset.util.getHouseNameById(id)
    if id == 0 then return GetString(FASTRESET_ERROR_ZONEISNOTHOME) end
    local h = GetCollectibleName(GetCollectibleIdForHouse(id))
    return FastReset.util.filterName(h)
end

function FastReset.util.getUltimateCost()
    local ult1 = GetSlotBoundId(ACTION_BAR_ULTIMATE_SLOT_INDEX + 1, HOTBAR_CATEGORY_BACKUP)
    local ult2 = GetSlotBoundId(ACTION_BAR_ULTIMATE_SLOT_INDEX + 1, HOTBAR_CATEGORY_PRIMARY)

    local powerType=COMBAT_MECHANIC_FLAGS_ULTIMATE or POWERTYPE_ULTIMATE
    local primaryUltCost
    local backupUltCost
    if GetSlotAbilityCost then
        primaryUltCost=GetSlotAbilityCost(ACTION_BAR_ULTIMATE_SLOT_INDEX + 1,powerType,HOTBAR_CATEGORY_PRIMARY)
        backupUltCost=GetSlotAbilityCost(ACTION_BAR_ULTIMATE_SLOT_INDEX + 1,powerType,HOTBAR_CATEGORY_BACKUP)
    else
        primaryUltCost=GetAbilityCost(ult2,powerType)
        backupUltCost=GetAbilityCost(ult1,powerType)
    end

    local ultiNeeded = math.max(tonumber(primaryUltCost) or 0, tonumber(backupUltCost) or 0)
    local current, maximum, effectiveMaximum = GetUnitPower("player", powerType)
    maximum=math.max(tonumber(maximum) or 0,tonumber(effectiveMaximum) or 0)

    return current, ultiNeeded, maximum
end

function FastReset.util.getUltimateTarget()
    local current,cost,maximum=FastReset.util.getUltimateCost()
    local needed=FastReset.savedVariables.autoPortToUltiHouseWithMaxUltimate and math.min(maximum,400) or cost
    -- Empty slots or a loading screen must never count as a full ultimate pool.
    if type(current)~='number' or type(needed)~='number' or needed<=0 then
        return current,nil
    end
    return current,needed
end

