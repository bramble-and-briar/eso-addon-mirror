local Data = AriesHousingAssistant.Data
local leadList, leadsByItem

function Data.InitLeadList()
    leadList = rawget(_G, "ILeadList")
end

function Data.IsLeadListAvailable()
    return type(leadList) == "table" and type(leadList.Locations) == "table"
end

local function GetRewardItemId(antiquityId)
    local setId = GetAntiquitySetId(antiquityId)
    local rewardId
    if setId and setId > 0 then
        rewardId = GetAntiquitySetRewardId(setId)
    else
        rewardId = GetAntiquityRewardId(antiquityId)
    end
    if not rewardId or rewardId == 0 or GetRewardType(rewardId) ~= REWARD_ENTRY_TYPE_ITEM then return end

    local link = GetItemRewardItemLink(rewardId)
    if link and link ~= "" and IsItemLinkPlaceableFurniture(link) then
        return GetItemLinkItemId(link)
    end
end

-- Build once, only when a player requests locations for the first time.
local function IndexLeads()
    local index = {}
    local id = GetNextAntiquityId()
    while id and id ~= 0 do
        local itemId = GetRewardItemId(id)
        if itemId and itemId > 0 then
            index[itemId] = index[itemId] or {}
            table.insert(index[itemId], id)
        end
        id = GetNextAntiquityId(id)
    end
    return index
end

local function GetDropZone(id)
    local zoneId = leadList.FindScryDifferentZones and leadList.FindScryDifferentZones[id]
    zoneId = zoneId or GetAntiquityZoneId(id)
    if not zoneId or zoneId == 0 or zoneId == leadList.ZONEID_UNKNOWN then return "" end
    if leadList.ZONEID_ALLZONES and zoneId >= leadList.ZONEID_ALLZONES then
        return leadList.ZONENAME_SPECIAL and leadList.ZONENAME_SPECIAL[zoneId] or ""
    end
    return zo_strformat("<<C:1>>", GetZoneNameById(zoneId))
end

local function GetLocationHint(id)
    local location = leadList.Locations[id]
    if not location then return end
    -- Lead List stores the full hint at [1] and the short list text at [3].
    local hint = location[1]
    if not hint or hint == "" or hint == leadList.UNKNOWN then hint = location[3] end
    if hint and hint ~= "" and hint ~= leadList.UNKNOWN then return hint end
end

function Data.GetLeadLocations(itemId)
    if not Data.IsLeadListAvailable() then return end
    leadsByItem = leadsByItem or IndexLeads()
    local ids = leadsByItem[itemId]
    if not ids then return end

    if #ids > 1 then
        local collected = 0
        for _, id in ipairs(ids) do
            if GetNumAntiquitiesRecovered(id) > 0 or DoesAntiquityHaveLead(id) then
                collected = collected + 1
            end
        end
        return zo_strformat(GetString(SI_NAME__AHA__SOURCES_TEXT__LEAD_COUNT), collected, #ids)
    end

    local hint = GetLocationHint(ids[1])
    if not hint then return end
    local zone = GetDropZone(ids[1])
    if zone ~= "" then hint = zone .. " — " .. hint end
    return GetString(SI_NAME__AHA__SOURCES_TEXT__LEAD) .. ": " .. hint
end
