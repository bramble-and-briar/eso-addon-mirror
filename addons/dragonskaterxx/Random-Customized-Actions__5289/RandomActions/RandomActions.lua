-- Random Actions: rolls a new customized action (recall, mining, ...) after each use.
-- The look has to be set before the action starts, so the next one is always picked in advance.

RandomActions = {}
local RA = RandomActions

local NAME = "RandomActions"
local PLAYER = GAMEPLAY_ACTOR_CATEGORY_PLAYER
local FX_CATEGORY = COLLECTIBLE_CATEGORY_TYPE_PLAYER_FX_OVERRIDE

local TICK_MS = 500          -- how often waiting switches are tried
local SETTLE_MS = 1500       -- time the server gets to answer before a switch is checked
local ZONE_DELAY_MS = 2000   -- wait after a loading screen
local MAX_TRIES = 5

RA.MODE_ACTIONS = "actions"  -- only owned customized actions
RA.MODE_MIXED = "mixed"      -- owned customized actions and the default look
RA.DEFAULT_LOOK = 0          -- stands for "no customized action"

-- Saved names, so settings survive if the game renumbers its constants.
local HARVEST_KEYS = {
    [PLAYER_FX_WHILE_HARVESTING_TYPE_CHOPPING_WOOD] = "wood",
    [PLAYER_FX_WHILE_HARVESTING_TYPE_GATHERING_LEATHER] = "leather",
    [PLAYER_FX_WHILE_HARVESTING_TYPE_GATHERING_RUNE] = "rune",
    [PLAYER_FX_WHILE_HARVESTING_TYPE_GATHERING_WATER] = "water",
    [PLAYER_FX_WHILE_HARVESTING_TYPE_LOOTING_HERBALIST_SATCHEL] = "satchel",
    [PLAYER_FX_WHILE_HARVESTING_TYPE_MINING_ORE] = "mining",
    [PLAYER_FX_WHILE_HARVESTING_TYPE_PICKING_FLORA] = "flora",
}
local ABILITY_KEYS = {
    [PLAYER_FX_OVERRIDE_ABILITY_TYPE_BASH] = "bash",
    [PLAYER_FX_OVERRIDE_ABILITY_TYPE_BLOCK] = "block",
    [PLAYER_FX_OVERRIDE_ABILITY_TYPE_BREAK_FREE] = "breakfree",
    [PLAYER_FX_OVERRIDE_ABILITY_TYPE_WAYSHRINE] = "recall",
}

-- What was looted tells which kind of node was used.
local LOOT_KEYS = {
    [ITEMTYPE_BLACKSMITHING_RAW_MATERIAL] = { "mining" },
    [ITEMTYPE_JEWELRYCRAFTING_RAW_MATERIAL] = { "mining" },
    [ITEMTYPE_WOODWORKING_RAW_MATERIAL] = { "wood" },
    [ITEMTYPE_CLOTHIER_RAW_MATERIAL] = { "flora", "leather" },
    [ITEMTYPE_REAGENT] = { "flora", "satchel" },
    [ITEMTYPE_ENCHANTING_RUNE_ASPECT] = { "rune" },
    [ITEMTYPE_ENCHANTING_RUNE_ESSENCE] = { "rune" },
    [ITEMTYPE_ENCHANTING_RUNE_POTENCY] = { "rune" },
    [ITEMTYPE_POTION_BASE] = { "water" },
    [ITEMTYPE_POISON_BASE] = { "water" },
}

local sv
local groups            -- key -> { label, isHarvest, ids = { collectibleId, ... } }
local targets = {}      -- key -> look to switch to
local tries = {}        -- key -> switches attempted for that target
local pool = {}         -- reused by BuildPool
local nextUseMs = 0
local ticking = false

local function Print(text)
    CHAT_ROUTER:AddSystemMessage("|cC5C29E[Random Actions]|r " .. text)
end

local function Debug(text)
    if RA.debug then Print(text) end
end

------------------------------------------------------------------------
-- Collectibles
------------------------------------------------------------------------

-- Returns key, label, isHarvest. Collectibles with the same key replace each other.
local function DescribeCollectible(id)
    local fxType = GetCollectiblePlayerFxOverrideType(id)
    if fxType == PLAYER_FX_OVERRIDE_TYPE_HARVEST then
        local kind = GetCollectiblePlayerFxWhileHarvestingType(id)
        if kind and kind ~= PLAYER_FX_WHILE_HARVESTING_TYPE_NONE then
            return HARVEST_KEYS[kind] or ("harvest" .. kind), GetString("SI_PLAYERFXWHILEHARVESTINGTYPE", kind), true
        end
    elseif fxType == PLAYER_FX_OVERRIDE_TYPE_ABILITY then
        local kind = GetCollectiblePlayerFxOverrideAbilityType(id)
        if kind then
            return ABILITY_KEYS[kind] or ("ability" .. kind), GetString("SI_PLAYERFXOVERRIDEABILITYTYPE", kind), false
        end
    end
end

local function GetGroups()
    if groups then return groups end
    local found = {}
    for index = 1, GetTotalCollectiblesByCategoryType(FX_CATEGORY) do
        local id = GetCollectibleIdFromType(FX_CATEGORY, index)
        local key, label, isHarvest = DescribeCollectible(id)
        if key then
            local group = found[key]
            if not group then
                group = { label = label, isHarvest = isHarvest, ids = {} }
                found[key] = group
            end
            group.ids[#group.ids + 1] = id
        end
    end
    if next(found) then groups = found end -- the list can be empty this early; try again later
    return found
end

function RA.GetKey(collectibleId)
    return (DescribeCollectible(collectibleId))
end

function RA.GetLabel(key)
    local group = GetGroups()[key]
    return group and group.label or key
end

function RA.GetLookName(id)
    if id == RA.DEFAULT_LOOK then return "Default look" end
    return zo_strformat(SI_COLLECTIBLE_NAME_FORMATTER, GetCollectibleName(id))
end

local function GetActiveLook(key)
    local group = GetGroups()[key]
    if group then
        for _, id in ipairs(group.ids) do
            if IsCollectibleActive(id, PLAYER) then return id end
        end
    end
    return RA.DEFAULT_LOOK
end

-- Fills and returns the shared pool table: read it before the next call.
function RA.BuildPool(key, mode)
    ZO_ClearNumericallyIndexedTable(pool)
    local group = GetGroups()[key]
    if group then
        for _, id in ipairs(group.ids) do
            if not sv.excluded[id] and IsCollectibleUnlocked(id) and IsCollectibleValidForPlayer(id) then
                pool[#pool + 1] = id
            end
        end
    end
    if #pool > 0 and mode == RA.MODE_MIXED then
        pool[#pool + 1] = RA.DEFAULT_LOOK
    end
    return pool
end

-- The look that plays next: the one waiting to be set, else the active one.
function RA.GetNextLook(key)
    return targets[key] or GetActiveLook(key)
end

------------------------------------------------------------------------
-- Rolling and switching
------------------------------------------------------------------------

local function PickLook(key)
    local looks = RA.BuildPool(key, sv.modes[key])
    local count = #looks
    if count == 0 then return nil end
    if count > 2 then
        -- With three or more there is no need to show the same one twice in a row.
        local active = GetActiveLook(key)
        for index = 1, count do
            if looks[index] == active then
                table.remove(looks, index)
                count = count - 1
                break
            end
        end
    end
    return looks[zo_random(1, count)]
end

local function ClearTarget(key)
    targets[key] = nil
    tries[key] = nil
end

local function StopTicking()
    EVENT_MANAGER:UnregisterForUpdate(NAME)
    ticking = false
end

local function Tick()
    if IsUnitInCombat("player") then
        StopTicking() -- OnCombatState starts it again
        return
    end
    local now = GetGameTimeMilliseconds()
    if now < nextUseMs then return end
    -- Never switch while a node is being harvested or a window with an NPC is open.
    if IsPlayerInteractingWithObject() or IsInteracting() then return end

    for key, target in pairs(targets) do
        local active = GetActiveLook(key)
        if active == target then
            Debug(RA.GetLabel(key) .. ": " .. RA.GetLookName(target) .. " is set")
            ClearTarget(key)
        elseif tries[key] >= MAX_TRIES then
            Debug(RA.GetLabel(key) .. ": gave up on " .. RA.GetLookName(target))
            ClearTarget(key)
        else
            -- Using the active action turns it off, which brings back the default look.
            local id = target ~= RA.DEFAULT_LOOK and target or active
            local cooldownMs = GetCollectibleCooldownAndDuration(id)
            if cooldownMs <= 0 and not IsCollectibleBlocked(id, PLAYER) then
                tries[key] = tries[key] + 1
                nextUseMs = now + SETTLE_MS + GetLatency()
                UseCollectible(id, PLAYER)
                return
            end
        end
    end

    if not next(targets) then StopTicking() end
end

local function StartTicking()
    if not ticking then
        ticking = true
        EVENT_MANAGER:RegisterForUpdate(NAME, TICK_MS, Tick)
    end
end

function RA.Roll(key)
    if not sv.modes[key] then return end
    if targets[key] and tries[key] == 0 then return end -- already waiting for its switch
    local target = PickLook(key)
    if not target then
        ClearTarget(key)
        return
    end
    targets[key] = target
    tries[key] = 0
    StartTicking()
end

------------------------------------------------------------------------
-- Settings, used by the menu
------------------------------------------------------------------------

local UpdateEvents

function RA.GetMode(key)
    return sv.modes[key]
end

-- mode nil turns random off and keeps the current look.
function RA.SetMode(key, mode)
    sv.modes[key] = mode
    ClearTarget(key)
    UpdateEvents()
    RA.Roll(key)
end

function RA.IsExcluded(id)
    return sv.excluded[id] == true
end

function RA.SetExcluded(id, excluded)
    sv.excluded[id] = excluded or nil
    local key = RA.GetKey(id)
    if excluded and key and RA.GetNextLook(key) == id then
        ClearTarget(key)
        RA.Roll(key)
    end
end

------------------------------------------------------------------------
-- Events
------------------------------------------------------------------------

local function OnLootReceived(_, _, itemLink, _, _, lootType, isSelf)
    if not isSelf or lootType ~= LOOT_TYPE_ITEM then return end
    local keys = LOOT_KEYS[GetItemLinkItemType(itemLink)]
    if not keys then return end
    -- Raw materials out of a container in the bags are not a harvest.
    if SCENE_MANAGER:IsShowing("inventory") or SCENE_MANAGER:IsShowing("gamepad_inventory_root") then return end
    for _, key in ipairs(keys) do
        RA.Roll(key)
    end
end

local function OnPlayerActivated()
    nextUseMs = zo_max(nextUseMs, GetGameTimeMilliseconds() + ZONE_DELAY_MS)
    local all = GetGroups()
    for key in pairs(sv.modes) do
        -- Harvest kinds this version doesn't know have no loot rule, so they roll here too.
        local group = all[key]
        if group and (not group.isHarvest or key:find("^harvest")) then
            RA.Roll(key)
        end
    end
end

local function OnCombatState(_, inCombat)
    if inCombat then return end
    for key in pairs(sv.modes) do
        local group = GetGroups()[key]
        if group and not group.isHarvest and key ~= "recall" then
            RA.Roll(key)
        end
    end
    if next(targets) then StartTicking() end
end

-- With random off everywhere, the addon listens to nothing.
function UpdateEvents()
    if next(sv.modes) then
        EVENT_MANAGER:RegisterForEvent(NAME, EVENT_LOOT_RECEIVED, OnLootReceived)
        EVENT_MANAGER:RegisterForEvent(NAME, EVENT_PLAYER_ACTIVATED, OnPlayerActivated)
        EVENT_MANAGER:RegisterForEvent(NAME, EVENT_PLAYER_COMBAT_STATE, OnCombatState)
    else
        EVENT_MANAGER:UnregisterForEvent(NAME, EVENT_LOOT_RECEIVED)
        EVENT_MANAGER:UnregisterForEvent(NAME, EVENT_PLAYER_ACTIVATED)
        EVENT_MANAGER:UnregisterForEvent(NAME, EVENT_PLAYER_COMBAT_STATE)
    end
end

local function OnSlashCommand(text)
    if zo_strlower(text or "") == "debug" then
        RA.debug = not RA.debug
        Print("Messages for each switch are " .. (RA.debug and "on" or "off") .. " until the next reload.")
        return
    end
    local lines = {}
    for key, group in pairs(GetGroups()) do
        local mode = sv.modes[key]
        local owned = #RA.BuildPool(key)
        if owned > 0 then
            local state = mode == RA.MODE_MIXED and "random or default" or mode and "random" or "off"
            lines[#lines + 1] = zo_strformat("<<1>>: <<2>>, <<3>> in the mix, next: <<4>>", group.label, state, owned, RA.GetLookName(RA.GetNextLook(key)))
        end
    end
    table.sort(lines)
    if #lines == 0 then lines[1] = "You don't own any customized actions yet." end
    for _, line in ipairs(lines) do Print(line) end
end

local function OnAddOnLoaded(_, addOnName)
    if addOnName ~= NAME then return end
    EVENT_MANAGER:UnregisterForEvent(NAME, EVENT_ADD_ON_LOADED)
    sv = ZO_SavedVars:NewAccountWide("RandomActions_SV", 1, nil, { modes = {}, excluded = {} })

    UpdateEvents()
    SLASH_COMMANDS["/randomactions"] = OnSlashCommand
    RA.InitializeMenu()
end

EVENT_MANAGER:RegisterForEvent(NAME, EVENT_ADD_ON_LOADED, OnAddOnLoaded)
