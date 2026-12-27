local ADDON_ID = "NeptuneRadial"
local ADDON_NAME = "Neptune Radial"
local SNUGPOD_HOUSE_ID = 13
local AUTO_DISMISS_RAGPICKER = true

local MERCHANT_IDS = {
    [301] = true,
    [6378] = true,
    [8995] = true,
    [9743] = true,
    [11876] = true,
    [12414] = true,
}

local RAGPICKER_IDS = {
    [10184] = true,
    [10618] = true,
    [11877] = true,
}

local COMBAT_PET_ABILITY_IDS = {
    [23304] = true, [23316] = true, [23319] = true,
    [24613] = true, [24636] = true, [24639] = true,
    [85982] = true, [85986] = true, [85990] = true,
}

local awaitingRagpickerDecon = false

local function GetUnlockedCollectibleFromSet(idSet)
    for collectibleId in pairs(idSet) do
        if IsCollectibleUnlocked(collectibleId) then
            return collectibleId
        end
    end
    return nil
end

local function TravelToPrimaryHouse()
    local primaryHouseId = GetHousingPrimaryHouse()
    if primaryHouseId and primaryHouseId > 0 then
        RequestJumpToHouse(primaryHouseId, false)
    else
        d("[" .. ADDON_NAME .. "] No primary house set.")
    end
end

local function TravelOutsideSnugpod()
    RequestJumpToHouse(SNUGPOD_HOUSE_ID, true)
end

local function OpenHomeToursFavorites()
    if IsInGamepadPreferredMode() then
        SCENE_MANAGER:Show("gamepad_house_tours")
    else
        SCENE_MANAGER:Show("houseTours")
    end
end

local function LeaveCurrentInstance()
    ExitInstanceImmediately()
end

local function ResetInstance()
    if IsUnitGrouped("player") and not IsUnitGroupLeader("player") then
        d("[" .. ADDON_NAME .. "] Only the group leader can reset the instance.")
        return
    end
    local currentVet = IsUnitUsingVeteranDifficulty("player")
    SetVeteranDifficulty(not currentVet)
    zo_callLater(function()
        SetVeteranDifficulty(currentVet)
    end, 1500)
end

local function DismissAll()
    local numBuffs = GetNumBuffs("player")
    for i = numBuffs, 1, -1 do
        local _, _, _, buffSlot, _, _, _, _, _, _, abilityId, canClickOff = GetUnitBuffInfo("player", i)
        if canClickOff and COMBAT_PET_ABILITY_IDS[abilityId] then
            CancelBuff(buffSlot)
        end
    end

    local activeAssistant = GetActiveCollectibleByType(COLLECTIBLE_CATEGORY_TYPE_ASSISTANT)
    if activeAssistant and activeAssistant > 0 then
        UseCollectible(activeAssistant)
    end
end

local function JumpToLeader()
    if IsUnitGrouped("player") then
        JumpToGroupLeader()
    else
        d("[" .. ADDON_NAME .. "] You are not in a group.")
    end
end

local function FreeWayshrinePort()
    local myDisplayName = GetDisplayName()
    local currentZoneId = GetUnitWorldPosition("player")
    local fallbackMember = nil

    for guildIndex = 1, GetNumGuilds() do
        local guildId = GetGuildId(guildIndex)
        for memberIndex = 1, GetNumGuildMembers(guildId) do
            local displayName, _, _, playerStatus = GetGuildMemberInfo(guildId, memberIndex)
            if displayName ~= myDisplayName and playerStatus ~= PLAYER_STATUS_OFFLINE then
                local hasCharacter, _, _, _, _, _, _, zoneId = GetGuildMemberCharacterInfo(guildId, memberIndex)
                if hasCharacter then
                    if zoneId == currentZoneId then
                        JumpToGuildMember(displayName)
                        return
                    elseif not fallbackMember then
                        fallbackMember = displayName
                    end
                end
            end
        end
    end

    if fallbackMember then
        JumpToGuildMember(fallbackMember)
    else
        d("[" .. ADDON_NAME .. "] No online guild members found.")
    end
end

local function TriggerReadyCheck()
    if IsUnitGrouped("player") then
        ZO_SendReadyCheck()
    else
        d("[" .. ADDON_NAME .. "] You are not in a group.")
    end
end

local function LeaveCurrentGroup()
    if IsUnitGrouped("player") then
        GroupLeave()
    end
end

local function OnCloseStore()
    local activeAssistant = GetActiveCollectibleByType(COLLECTIBLE_CATEGORY_TYPE_ASSISTANT)
    if not activeAssistant or not MERCHANT_IDS[activeAssistant] then
        return
    end

    local ragpickerId = GetUnlockedCollectibleFromSet(RAGPICKER_IDS)
    if not ragpickerId then
        return
    end

    awaitingRagpickerDecon = true
    zo_callLater(function()
        if not IsUnitInCombat("player") then
            UseCollectible(ragpickerId)
        end
    end, 400)
end

local function OnEndCraftingStation()
    if not awaitingRagpickerDecon then
        return
    end
    awaitingRagpickerDecon = false

    if AUTO_DISMISS_RAGPICKER then
        zo_callLater(function()
            local activeAssistant = GetActiveCollectibleByType(COLLECTIBLE_CATEGORY_TYPE_ASSISTANT)
            if activeAssistant and RAGPICKER_IDS[activeAssistant] then
                UseCollectible(activeAssistant)
            end
        end, 400)
    end
end

local function RegisterRadialEntries()
    if not LibRadialMenu then
        return
    end

    LibRadialMenu:RegisterAddon(ADDON_ID, ADDON_NAME)

    LibRadialMenu:RegisterEntry(
        ADDON_ID, "Primary House", "primary_house",
        "EsoUI/Art/Icons/poi/poi_group_house_owned.dds",
        TravelToPrimaryHouse,
        "Teleport inside your primary residence."
    )
    LibRadialMenu:RegisterEntry(
        ADDON_ID, "Snugpod (Outside)", "snugpod_outside",
        "EsoUI/Art/Icons/poi/poi_wayshrine_complete.dds",
        TravelOutsideSnugpod,
        "Teleport outside Snugpod in Elden Root."
    )
    LibRadialMenu:RegisterEntry(
        ADDON_ID, "Home Tours", "home_tours",
        "EsoUI/Art/Icons/housing_gen_inc_trophy_001.dds",
        OpenHomeToursFavorites,
        "Open the Home Tours menu."
    )
    LibRadialMenu:RegisterEntry(
        ADDON_ID, "Leave Instance", "leave_instance",
        "EsoUI/Art/Icons/poi/poi_portal_complete.dds",
        LeaveCurrentInstance,
        "Exit the current dungeon or arena instance."
    )
    LibRadialMenu:RegisterEntry(
        ADDON_ID, "Reset Instance", "reset_instance",
        "EsoUI/Art/Icons/ability_u23_bloodball_chokeonit.dds",
        ResetInstance,
        "Toggle Normal/Veteran difficulty to reset your instance."
    )
    LibRadialMenu:RegisterEntry(
        ADDON_ID, "Dismiss All", "dismiss_all",
        "EsoUI/Art/Icons/ability_sorcerer_unstable_familiar.dds",
        DismissAll,
        "Dismiss all active combat pets and your active assistant."
    )
    LibRadialMenu:RegisterEntry(
        ADDON_ID, "Jump to Leader", "jump_leader",
        "EsoUI/Art/Icons/lfg_indexicon_group_up.dds",
        JumpToLeader,
        "Fast travel to your group leader."
    )
    LibRadialMenu:RegisterEntry(
        ADDON_ID, "Free Wayshrine", "free_wayshrine",
        "EsoUI/Art/Icons/poi/poi_wayshrine_incomplete.dds",
        FreeWayshrinePort,
        "Port to an online guildmate in your current zone."
    )
    LibRadialMenu:RegisterEntry(
        ADDON_ID, "Ready Check", "ready_check",
        "EsoUI/Art/Icons/lfg_roleicon_dps_up.dds",
        TriggerReadyCheck,
        "Start a group ready check."
    )
    LibRadialMenu:RegisterEntry(
        ADDON_ID, "Leave Group", "leave_group",
        "EsoUI/Art/Icons/lfg_indexicon_leave_up.dds",
        LeaveCurrentGroup,
        "Leave your current group."
    )
end

local function OnAddOnLoaded(_, addonName)
    if addonName ~= ADDON_ID then
        return
    end
    EVENT_MANAGER:UnregisterForEvent(ADDON_ID, EVENT_ADD_ON_LOADED)

    RegisterRadialEntries()
    EVENT_MANAGER:RegisterForEvent(ADDON_ID, EVENT_CLOSE_STORE, OnCloseStore)
    EVENT_MANAGER:RegisterForEvent(ADDON_ID, EVENT_END_CRAFTING_STATION_INTERACT, OnEndCraftingStation)
end

EVENT_MANAGER:RegisterForEvent(ADDON_ID, EVENT_ADD_ON_LOADED, OnAddOnLoaded)