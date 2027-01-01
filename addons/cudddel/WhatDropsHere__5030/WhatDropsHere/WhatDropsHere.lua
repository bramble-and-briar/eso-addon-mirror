-- WhatDropsHere.lua
-- Main logic of the addon (recording, categories, debug output)
--
-- Flow of a loot session:
--   1. EVENT_LOOT_UPDATED (first)   -> remember the source (GetLootTargetInfo), read the list
--   2. EVENT_LOOT_UPDATED (further) -> only add new lootIds
--      (auto-loot addons take items, the list gets shorter, the event fires again)
--   3. EVENT_LOOT_CLOSED            -> write the session to SV
--   4. EVENT_LOOT_RECEIVED          -> leads (antiquities), pickpocketing and
--                                      loot without a loot window (see below)
--
-- Loot without a loot window: critters (butterflies, jellyfish, moths ...) and single
-- items go straight into the inventory with "Take". The source is remembered
-- when the interact key is pressed (hook on INTERACTIVE_WHEEL_MANAGER:StartInteraction,
-- which keyboard and gamepad call before GameCameraInteractStart according to bindings.xml).
-- All items arriving shortly afterwards form one session.
--
-- What gets recorded is what the source OFFERED, not what was taken.
-- This way the filters of auto-loot addons (MSAL, Smarter AutoLoot) do not skew the statistics.
--
-- Exception leads: the loot window has no antiquity ID for leads.
-- It only comes with EVENT_LOOT_RECEIVED (itemId = antiquityId). Leads are therefore
-- skipped in the loot window and assigned to the running or last session on receipt.
--
-- Data model (per server and account):
--   WhatDropsHere_Saved[GetWorldName()][GetDisplayName()] = SV
--   SV.zones[zoneId][key] = source
--     zoneId 0      = containers from the inventory (same everywhere)
--     key           = lower-case name, "#lock<n>" for locked containers (lock quality n, before "#theft"),
--                     "#theft" for someone else's property, "pickpocket:" for pickpocketing
--                     ("#aoe" was collective loot of corpses, removed in version 5)
--   SV.lang          = client language of the last login (GetCVar("language.2"))
--   SV.contributorId = random ID for sharing data later (no relation to the @account)
--   source = { name, kind, lang, loots, gold, targetType, last, type, lock, fishing, critter, collective, digs, sets = {}, items = {}, cats = {} }
--     fishing    = true for fishing holes (since 0.6.0, set on the next catch)
--     critter    = true for critters collected alive, e.g. butterflies (since 0.7.0, set on the next catch)
--     lock       = lock quality of a locked container (1 simple ... 4 master, SI_LOCKQUALITY<n>)
--     lang       = client language of the name (since 0.5.0; missing in older sources)
--     collective = collective record (stolen loose items of the zone, key LOOSE_THEFT_KEY)
--     digs       = { [antiquityId] = count } for dig sites (the antiquity itself is not counted as loot)
--     items[itemId] = Stat + cat (every find; "lead:<antiquityId>" or "n:<name>" for non-items)
--     cats[key]     = Stat (category key from WDH_Categories.lua, all finds of the category)
--     sets[setId]   = Stat + slots[slot] = count (set gear, additionally per set)
--   Whether something is shown by name or as category is decided by the display only.
--   Stat = { n = total count, hits = loots with a hit, min, max, q = { [quality] = count } }

local ADDON_NAME         = "WhatDropsHere"
local SAVED_VERSION      = 5  -- 2: every find with item ID, threshold only for the display
                              -- 3: items lying around are no longer sources of their own
                              -- 4: locked chests per lock quality, old mixed chest records deleted
local LOOSE_THEFT_KEY    = "#loose#theft"  -- collective record per zone for stolen loose items without a loot window
local RECEIVED_GRACE_MS  = 2000  -- ms after LOOT_CLOSED in which LOOT_RECEIVED still belongs to the session
local SESSION_TIMEOUT_MS = 5000  -- ms without LOOT_UPDATED after which a session without LOOT_CLOSED is saved
local INTERACT_VALID_MS  = 3000  -- ms after the interaction in which loot without a loot window is assigned to it
local TYPE_VALID_MS      = 10000 -- ms after the interaction in which its type still decides the source type (harvesting ore can take longer than 3 s)
local DIRECT_COMMIT_MS   = 1000  -- ms after the last item after which a session without a loot window is saved
local HARVEST_GRACE_MS   = 2000  -- ms after the end of a harvest in which its loot may still arrive (lag)
local INTERACT_POLL_MS   = 100   -- poll interval for the interaction type after pressing E
local REOPEN_VALID_MS    = 600000 -- ms after the last loot window in which the same source can be reopened
local REOPEN_RANGE       = 800    -- max. distance (cm) to the place of the last loot window for a reopen
local CONTAINER_VALID_MS = 3000  -- ms between using a container from the backpack and its nameless loot window
local LOCK_VALID_MS      = 60000 -- ms after "Unlock" in which the loot window still belongs to that lock (lockpicking takes a while)

-- -----------------------------------------------------------------------------
-- Addon object
-- -----------------------------------------------------------------------------
-- WhatDropsHere is the addon's only global variable (created in lang/en.lua)
local WDH = WhatDropsHere
WDH.VERSION = "0.7.2-beta"  -- same as "## Version" in the manifest
local CAT = WDH.Categories
local WDH_STRINGS, WDH_SLOT_NAMES, WDH_CAT_NAMES = WDH.L, WDH.SLOT_NAMES, WDH.CAT_NAMES

-- Threshold per source type: display off for this type
local SHOW_OFF = -1

-- Account-wide settings
local DEFAULT_ACCOUNT = {
    debug         = false,                        -- debug output in chat (/wdh_debug, menu)
}

-- Display settings, stored per character (everything is always recorded)
local DEFAULT_DISPLAY = {
    hud           = true,                         -- crosshair display
    hudUnits      = true,                         -- also for living targets (enemies, animals, NPCs)
    nameQuality   = ITEM_DISPLAY_QUALITY_ARCANE,  -- at the crosshair by name from blue up, below that as category
    hudMaxLines   = 6,                            -- entries at the crosshair, the rest as "+N more"
    -- display threshold per source type (quality or SHOW_OFF); from white = trash hidden
    showEnemy     = ITEM_DISPLAY_QUALITY_NORMAL,  -- enemies: corpses and living targets
    showContainer = ITEM_DISPLAY_QUALITY_NORMAL,  -- chests and containers
    showResource  = ITEM_DISPLAY_QUALITY_NORMAL,  -- resource nodes
    showOther     = ITEM_DISPLAY_QUALITY_NORMAL,  -- critters, loose items, other
    showTheft     = ITEM_DISPLAY_QUALITY_NORMAL,  -- theft from someone else's property
    showExcavation = ITEM_DISPLAY_QUALITY_NORMAL, -- dig sites (bonus loot)
    aoeHint       = true,                         -- hint at corpses while the game setting "area loot" is on
    resourceAllZones = true,                      -- resource nodes: statistics of all zones combined
    -- window with the sets of the current zone (WDH_ZoneSets.lua)
    zoneSets      = true,
    zoneSetsOverland = true,                      -- groups in the window: dropped in the open world
    zoneSetsAntiquity = true,                     -- mythic items from antiquities
    zoneSetsCrafted  = false,                     -- crafted at stations in the zone
    zoneSetsDungeon  = true,                      -- dungeons and arenas (only inside)
    zoneSetsTrial    = true,                      -- trials (only inside)
    zoneSetsX     = 40,                           -- position (left, top) on the screen
    zoneSetsY     = 300,
}

-- All thresholds per type (for /wdh_show)
local TYPE_THRESHOLDS = { "showEnemy", "showContainer", "showResource", "showOther", "showTheft", "showExcavation" }

-- Up to 0.2: one switch per type + one shared threshold (account-wide)
local LEGACY_TYPE_SWITCH = {
    showEnemy     = "hudEnemies",
    showContainer = "hudContainers",
    showResource  = "hudResources",
    showOther     = "hudOther",
    showTheft     = "hudTheft",
}

local function FillDefaults(target, defaults)
    for k, v in pairs(defaults) do
        if target[k] == nil then target[k] = v end
    end
end

local function CopyDisplay(source)
    local copy = {}
    for k in pairs(DEFAULT_DISPLAY) do copy[k] = source[k] end
    FillDefaults(copy, DEFAULT_DISPLAY)
    return copy
end

-- -----------------------------------------------------------------------------
-- Internal state
-- -----------------------------------------------------------------------------

-- Saved data of this account on this server (part of WhatDropsHere_Saved, see OpenSaved)
local SV = nil

-- Running loot session (nil if no loot window is open)
local WDH_Session = nil

-- Finished loot window that was already empty when we could read it:
-- an auto-loot addon (e.g. Much Smarter AutoLoot) was faster, took everything and closed the
-- window. The loot still arrives afterwards through LOOT_RECEIVED or CURRENCY_UPDATE
-- and is collected here before the session is saved.
local WDH_Pending = nil

-- Container last used from the backpack (name of the item), for nameless loot windows:
-- addons like SimpleDailyCraft empty the window before the game reports its source
local WDH_UsedContainer = { name = nil, at = 0 }

-- Last saved source, for late leads and /wdh without an argument
local WDH_Last = {
    zoneId   = nil,
    key      = nil,
    closedAt = 0,
    itemIds  = {},  -- item IDs of the last loot list, to match a later LOOT_RECEIVED
    -- Last loot window, to detect the same source being reopened (leftovers an auto-loot addon
    -- or the player left behind). lootIds change on reopening (test 2026-12-04), so the leftovers
    -- are compared by item link and count, plus place and time.
    lootKey  = nil, -- key of the source
    lootLeft = nil, -- { [itemLink or "n:<name>"] = count } still in the window when it was closed
    lootPos  = nil, -- { x, y, z } of the player (GetUnitRawWorldPosition)
    lootAt   = 0,
}

-- Last interaction (E key / gamepad), source for loot without a loot window,
-- plus what tells the source type (see DetermineSourceType)
local WDH_Interact = {
    name    = nil,
    action  = nil,
    at      = 0,
    monster = false,  -- IsGameCameraInteractableUnitMonster(): corpse of a creature/NPC
    critter = false,  -- IsCritterTarget(): critter collected alive
    owned   = false,  -- belongs to someone (theft), from GetGameCameraInteractableActionInfo()
    itype   = nil,    -- first GetInteractionType() after the interaction (e.g. INTERACTION_HARVEST)
    lock    = nil,    -- lock quality of a locked container (ADDITIONAL_INTERACT_INFO_LOCKED)
}

-- Current or last harvest, measured from pressing the interact key until the loot arrives.
-- Kept apart from WDH_Interact: pressing the key for the next node during a harvest (nodes of a
-- survey stand close together) must not rename the loot of the running one.
-- { name, at (key pressed), running, endedAt, lootedAt }
local WDH_Harvest = nil

-- Running session without a loot window (critters, loose items)
local WDH_Direct = nil

local WDH_Initialized = false

-- -----------------------------------------------------------------------------
-- Helpers
-- -----------------------------------------------------------------------------

local function dbg(msg)
    if not SV or not SV.settings.debug then return end
    d(WDH_STRINGS.DEBUG_PREFIX .. msg)
end

local function Now()
    return GetGameTimeMilliseconds()
end

local function CurrentZoneId()
    return GetZoneId(GetUnitZoneIndex("player"))
end

local function ZoneName(zoneId)
    if zoneId == 0 then return WDH_STRINGS.ZONE_ANYWHERE end
    return zo_strformat("<<C:1>>", GetZoneNameById(zoneId))
end

-- Format the source name as in the loot window (removes e.g. gender suffixes like ^n)
local function FormatTargetName(name, targetType)
    if name == nil or name == "" then return "" end
    if targetType == INTERACT_TARGET_TYPE_ITEM then
        return zo_strformat(SI_TOOLTIP_ITEM_NAME, name)
    elseif targetType == INTERACT_TARGET_TYPE_OBJECT then
        return zo_strformat(SI_LOOT_OBJECT_NAME, name)
    elseif targetType == INTERACT_TARGET_TYPE_FIXTURE then
        return zo_strformat(SI_TOOLTIP_FIXTURE_INSTANCE, name)
    end
    return zo_strformat("<<C:1>>", name)
end

local function MakeKey(name)
    return zo_strlower(name)
end

-- Game setting "area loot": looting one corpse also gives the loot of the corpses around it, in one
-- window with the name of the corpse clicked. The game does not tell whether that happened: targetType
-- stays the same as for a single corpse (test 2026-12-29). So corpses are only counted with the
-- setting off; then the loot belongs to exactly this corpse. The addon never changes the setting
-- by itself, only with the button in the menu.
local function IsAoeSettingOn()
    return GetSetting(SETTING_TYPE_LOOT, LOOT_SETTING_AOE_LOOT) == "1"
end

-- Name of the setting as in the game's options ("Consolidate Area Loot")
local function AoeSettingName()
    return GetString(SI_INTERFACE_OPTIONS_LOOT_USE_AOELOOT)
end

local function QualityName(quality)
    return GetString("SI_ITEMDISPLAYQUALITY", quality)
end

local function ColorByQuality(quality, text)
    return GetItemQualityColor(quality):Colorize(text)
end

local function CatName(key)
    return WDH_CAT_NAMES[key] or key
end

local function SetName(setId)
    local name = GetItemSetName and GetItemSetName(setId) or ""
    if name == "" then return string.format(WDH_STRINGS.SET_UNKNOWN, setId) end
    return zo_strformat("<<C:1>>", name)
end

-- Display name for an items key (item ID, "lead:<id>" or "n:<name>")
local function ItemLinkFromId(itemId)
    return string.format("|H1:item:%d:30:1:0:0:0:0:0:0:0:0:0:0:0:0:0:0:0:0:0:0|h|h", itemId)
end

local function ItemName(id)
    if type(id) == "number" then
        return zo_strformat(SI_TOOLTIP_ITEM_NAME, GetItemLinkName(ItemLinkFromId(id)))
    end
    local leadId = id:match("^lead:(%d+)$")
    if leadId then
        -- Mark as lead: the name is the antiquity's, which still has to be excavated
        return string.format(WDH_STRINGS.LEAD_NAME,
            zo_strformat(SI_TOOLTIP_ITEM_NAME, GetAntiquityName(tonumber(leadId))))
    end
    return (id:gsub("^n:", ""))
end

-- -----------------------------------------------------------------------------
-- Statistics building blocks
-- -----------------------------------------------------------------------------

-- Adds a quantity to a session statistic. cat = category (items only)
local function AddStat(t, id, quantity, quality, cat)
    local s = t[id]
    if not s then
        s = { n = 0, q = {}, cat = cat }
        t[id] = s
    end
    s.n = s.n + quantity
    s.q[quality] = (s.q[quality] or 0) + quantity
    return s
end

-- Merges a session statistic into the stored statistic
local function MergeStat(dst, id, src)
    local s = dst[id]
    if not s then
        s = { n = 0, hits = 0, max = 0, q = {} }
        dst[id] = s
    end
    s.n    = s.n + src.n
    s.hits = s.hits + 1
    s.cat  = src.cat or s.cat
    s.min  = s.min and math.min(s.min, src.n) or src.n
    s.max  = math.max(s.max, src.n)
    for quality, count in pairs(src.q) do
        s.q[quality] = (s.q[quality] or 0) + count
    end
    if src.slots then
        s.slots = s.slots or {}
        for slot, count in pairs(src.slots) do
            s.slots[slot] = (s.slots[slot] or 0) + count
        end
    end
end

-- -----------------------------------------------------------------------------
-- Storage
-- -----------------------------------------------------------------------------

-- Display name of a source; collective records in the client language
-- Name with lock quality, e.g. "Chest (simple)" (the game's own text in the client language)
local function LockedName(name, lock)
    if not lock then return name end
    return string.format("%s (%s)", name, GetString("SI_LOCKQUALITY", lock))
end

local function RecordName(rec)
    if rec.collective then return WDH_STRINGS.RECORD_LOOSE end
    return LockedName(rec.name, rec.lock)
end

local function GetRecord(zoneId, key, name, kind)
    local zones = SV.zones
    zones[zoneId] = zones[zoneId] or {}
    local rec = zones[zoneId][key]
    if not rec then
        -- lang: client language the name was recorded in (the key depends on it)
        rec = { name = name, kind = kind, lang = SV.lang, loots = 0, gold = 0, sets = {}, items = {}, cats = {} }
        zones[zoneId][key] = rec
    end
    return rec
end

local function FindRecord(zoneId, key)
    local zone = SV.zones[zoneId]
    return zone and zone[key]
end

-- Merges one stored source into another (migration, combined display). src stays untouched.
-- skipLeads: leave out leads (they belong to a zone)
local function MergeRecord(dst, src, skipLeads)
    dst.loots = dst.loots + src.loots
    dst.gold  = dst.gold + src.gold
    dst.last  = math.max(dst.last or 0, src.last or 0)
    for _, field in ipairs({ "sets", "items", "cats" }) do
        for id, s in pairs(src[field]) do
            local d = dst[field][id]
            local skip = skipLeads and (id == "LEAD" or s.cat == "LEAD")
            if not d and not skip then
                dst[field][id] = ZO_DeepTableCopy(s)
            elseif not skip then
                d.n    = d.n + s.n
                d.hits = d.hits + s.hits
                d.cat  = d.cat or s.cat
                d.min  = (d.min and s.min) and math.min(d.min, s.min) or d.min or s.min
                d.max  = math.max(d.max or 0, s.max or 0)
                for quality, count in pairs(s.q) do d.q[quality] = (d.q[quality] or 0) + count end
                for slot, count in pairs(s.slots or {}) do
                    d.slots = d.slots or {}
                    d.slots[slot] = (d.slots[slot] or 0) + count
                end
            end
        end
    end
end

-- Resource node (not a fishing hole)
local function IsNode(rec)
    return rec.type == "resource" and not rec.fishing
end

-- Critter collected alive (butterfly, torchbug ...): the game reports a creature like for a corpse,
-- but the action is "Take" or "Capture" instead of "Search". Compared by exclusion, because the
-- action differs between critters and languages.
local function IsCritterTarget(action)
    return action ~= nil and IsGameCameraInteractableUnitMonster()
        and action ~= GetString(SI_GAMECAMERAACTIONTYPE1)   -- Search
        and action ~= GetString(SI_GAMECAMERAACTIONTYPE2)   -- Talk
end

-- Corpse of a creature/NPC that can be searched
local function IsCorpseTarget(action)
    return IsGameCameraInteractableUnitMonster() and action == GetString(SI_GAMECAMERAACTIONTYPE1)  -- Search
end

-- Record to display for a source: resource nodes and critters combined over all zones (setting resourceAllZones),
-- everything else the record of the zone. Display only, the data stays stored per zone.
--   Leads only drop in certain zones: only those of zoneId, their share refers to the loots there (s.loots).
--   Never combined: theft and locked containers (key with "#"), fishing holes, zone 0 (inventory).
--   Nodes recorded as "container" by older versions have the same key and are included.
--   Critters are recorded as "enemy": known by critter (target at the crosshair) or rec.critter in any zone.
-- The combined record has zones = number of zones.
local function DisplayRecord(zoneId, key, critter)
    local here = FindRecord(zoneId, key)
    if not WDH.Settings().resourceAllZones or zoneId == 0 or key:find("#", 1, true) then return here end
    for id, zone in pairs(SV.zones) do
        if critter then break end
        critter = id ~= 0 and zone[key] ~= nil and zone[key].critter
    end
    if here and not critter and not IsNode(here) and here.type ~= "container" then return here end

    local parts, node = {}, false
    for id, zone in pairs(SV.zones) do
        local rec = id ~= 0 and zone[key]
        if rec and not rec.fishing and (critter or IsNode(rec) or rec.type == "container") then
            parts[#parts + 1] = rec
            node = node or critter or IsNode(rec)
        end
    end
    if not node or (#parts == 1 and here) then return here end

    local first = here or parts[1]
    local all = { name = first.name, kind = first.kind, type = critter and first.type or "resource", zones = #parts,
                  loots = 0, gold = 0, sets = {}, items = {}, cats = {} }
    for _, rec in ipairs(parts) do MergeRecord(all, rec, true) end
    if here then
        for _, field in ipairs({ "items", "cats" }) do
            for id, s in pairs(here[field]) do
                if id == "LEAD" or s.cat == "LEAD" then
                    all[field][id] = ZO_DeepTableCopy(s)
                    all[field][id].loots = here.loots
                end
            end
        end
    end
    return all
end

-- All records of a zone ({ [key] = rec }) or nil
local function ZoneRecords(zoneId)
    return SV.zones[zoneId]
end

-- -----------------------------------------------------------------------------
-- Source type (only for the display filters, everything is always recorded)
-- -----------------------------------------------------------------------------
--   enemy     -> corpse of a creature/NPC (IsGameCameraInteractableUnitMonster, like ZO_PlayLootWindowSound)
--   resource  -> resource node (GetInteractionType() == INTERACTION_HARVEST shortly after the interaction,
--                like HarvestMap)
--   container -> chests, sacks, barrels, crates, backpacks ... (all other loot windows)
--   theft     -> theft from someone else's property (isOwned): containers, safeboxes, loose items
--   other     -> pickpocketing and "Take" without a loot window (critters, loose items)
--   excavation -> dig sites (bonus loot of the excavation, without the antiquity itself)

local function IsRecentInteraction(name)
    return WDH_Interact.name == name and Now() - WDH_Interact.at <= TYPE_VALID_MS
end

-- Loot from a fishing hole ("Fish", then "Reel In" on the same hole)
local function IsFishing(name)
    return IsRecentInteraction(name) and WDH_Interact.itype == INTERACTION_FISH
end

-- Harvest whose loot has not arrived yet. No fixed limit for its duration: that depends on the
-- node and on champion points.
local function HarvestAwaitingLoot()
    local h = WDH_Harvest
    if h and not h.lootedAt and (h.running or Now() - h.endedAt <= HARVEST_GRACE_MS) then return h end
    return nil
end

local function DetermineSourceType(name, kind)
    if kind == "dig" then return "excavation" end
    local harvest = kind == "loot" and HarvestAwaitingLoot()
    if harvest and harvest.name == name then return "resource" end
    local recent = IsRecentInteraction(name)
    if recent and (WDH_Interact.itype == INTERACTION_HARVEST or WDH_Interact.itype == INTERACTION_FISH) then
        return "resource"
    end
    if kind == "pickpocket" then return "other" end
    if kind == "theft" then return "theft" end
    -- With loot windows the corpse is still the camera target (the game uses this for the loot sound too)
    if (kind == "loot" and IsGameCameraInteractableUnitMonster()) or (recent and WDH_Interact.monster) then
        return "enemy"
    end
    if kind == "take" then return "other" end
    return "container"
end

-- -----------------------------------------------------------------------------
-- Session
-- -----------------------------------------------------------------------------

-- Key of a source: lower-case name, locked containers per lock quality,
-- theft from someone else's property kept separate.
-- Also used by the display (target at the crosshair with isOwned and lock).
local function RecordKey(name, isOwned, lock)
    local key = MakeKey(name)
    if lock then key = key .. "#lock" .. lock end
    if isOwned then key = key .. "#theft" end
    return key
end

-- Lock quality of the container just unlocked with this name, if any
local function InteractLock(name)
    if WDH_Interact.lock and WDH_Interact.name == name and Now() - WDH_Interact.at <= LOCK_VALID_MS then
        return WDH_Interact.lock
    end
    return nil
end

-- kind: "loot" (loot window), "take" ("Take" without a window), "pickpocket", "dig" (excavation)
-- isOwned: source belongs to someone (theft) -> separate record
local function NewSession(name, targetType, kind, isOwned)
    local fromWindow = kind == "loot"
    if isOwned and kind ~= "pickpocket" then kind = "theft" end
    local sourceType = DetermineSourceType(name, kind)
    local zoneId = (targetType == INTERACT_TARGET_TYPE_ITEM) and 0 or CurrentZoneId()
    local critter = (kind == "loot" or kind == "take") and IsRecentInteraction(name) and WDH_Interact.critter
    local aoe    = kind == "loot" and sourceType == "enemy" and not critter
                   and targetType ~= INTERACT_TARGET_TYPE_ITEM and IsAoeSettingOn()
    local lock   = (kind == "loot" or kind == "theft") and InteractLock(name) or nil
    local key    = RecordKey(name, kind == "theft", lock)
    if kind == "pickpocket" then
        key = "pickpocket:" .. key
    end
    return {
        name       = name,
        key        = key,
        lock       = lock,
        kind       = kind,
        fromWindow = fromWindow,
        sourceType = sourceType,
        fishing    = IsFishing(name),
        critter    = critter,
        zoneId     = zoneId,
        targetType = targetType,
        aoe        = aoe,  -- corpse looted with area loot on: followed, but not counted
        startedAt  = Now(),
        gold       = 0,
        seen       = {},
        itemIds    = {},  -- offered item IDs (to match LOOT_RECEIVED)
        sets       = {},
        items      = {},
        cats       = {},
        lines      = {},  -- debug lines, printed when the session is finished
    }
end

-- Adds an item to the session. The item (item ID) and its category are always
-- stored, for set gear also the set.
-- Which of it is shown by name is decided by the display only.
local function AddItem(session, itemLink, quantity)
    local entry = CAT.Classify(itemLink)
    local quality = entry.quality
    session.itemIds[entry.itemId] = true

    AddStat(session.items, entry.itemId, quantity, quality, entry.key)
    AddStat(session.cats, entry.key, quantity, quality)
    if entry.setId then
        local s = AddStat(session.sets, entry.setId, quantity, quality)
        s.slots = s.slots or {}
        s.slots[entry.slot] = (s.slots[entry.slot] or 0) + quantity
    end

    session.lines[#session.lines + 1] = string.format(WDH_STRINGS.DEBUG_ITEM,
        itemLink, quantity, CatName(entry.key))
end

-- Entry without an item ID (lead, collectible): id = "lead:<id>" or "n:<name>"
local function AddNonItem(session, id, quantity, quality, cat)
    AddStat(session.items, id, quantity, quality, cat)
    AddStat(session.cats, cat, quantity, quality)
    session.lines[#session.lines + 1] = string.format(WDH_STRINGS.DEBUG_ITEM,
        ItemName(id), quantity, CatName(cat))
end

local function AddLead(session, antiquityId)
    AddNonItem(session, "lead:" .. antiquityId, 1, GetAntiquityQuality(antiquityId), "LEAD")
end

-- Gold in the loot window, own and stolen together (same source as Much Smarter AutoLoot)
local function ReadLootGold()
    local info = LOOT_SHARED:GetLootCurrencyInformation()[CURT_MONEY]
    if not info then return 0 end
    return (info.currencyAmount or 0) + (info.stolenCurrencyAmount or 0)
end

-- What the loot window offers right now: { [itemLink or "n:<name>"] = count }
local function LootListContent()
    local content = {}
    for i = 1, GetNumLootItems() do
        local lootId, name, _, count = GetLootItemInfo(i)
        local link = lootId and GetLootItemLink(lootId, LINK_STYLE_DEFAULT)
        local id = (link and link ~= "") and link or ("n:" .. tostring(name))
        content[id] = (content[id] or 0) + (count or 1)
    end
    return content
end

local function SameContent(a, b)
    for id, count in pairs(a) do if b[id] ~= count then return false end end
    for id in pairs(b) do if a[id] == nil then return false end end
    return true
end

local function ReadLootList(session)
    local content = LootListContent()
    -- First look at the window: exactly the leftovers of the last source, no gold -> reopened
    if session.prevLeft and not session.reopenChecked then
        session.reopenChecked = true
        session.reopened = ReadLootGold() == 0 and SameContent(content, session.prevLeft)
    end
    session.left = content
    for i = 1, GetNumLootItems() do
        local lootId, name, _, count, _, _, isQuest, _, lootType = GetLootItemInfo(i)
        if lootId and session.reopened then
            -- Leftovers, already counted when this source was opened before.
            -- Known item IDs only, so that LOOT_RECEIVED does not report them as foreign loot.
            session.seen[lootId] = true
            session.itemIds[GetItemLinkItemId(GetLootItemLink(lootId, LINK_STYLE_DEFAULT))] = true
        elseif lootId and not session.seen[lootId] then
            session.seen[lootId] = true
            -- Quest items belong to the quest, not to the source.
            -- Leads arrive with their antiquity ID through EVENT_LOOT_RECEIVED.
            local skip = isQuest or lootType == LOOT_TYPE_QUEST_ITEM or lootType == LOOT_TYPE_ANTIQUITY_LEAD
            if not skip then
                local itemLink = GetLootItemLink(lootId, LINK_STYLE_DEFAULT)
                if itemLink and itemLink ~= "" then
                    AddItem(session, itemLink, count)
                else
                    -- Not an item (e.g. collectible): store by name
                    AddNonItem(session, "n:" .. zo_strformat("<<C:1>>", name), count,
                        ITEM_DISPLAY_QUALITY_NORMAL, "NO_ITEM")
                end
            end
        end
    end

    -- Gold: remember the highest value seen (after looting it reads 0).
    -- For a reopened source, leftover gold has already been counted.
    if not session.reopened then
        local gold = ReadLootGold()
        if gold > session.gold then session.gold = gold end
    end
end

-- Did a reopened source offer nothing new?
local function IsPureReopen(session)
    return session.reopened == true
end

-- A container used from the backpack shortly before is the source of a nameless loot window
local function NameFromContainer(session)
    local used = WDH_UsedContainer
    if not used.name or math.abs(used.at - session.startedAt) > CONTAINER_VALID_MS then return false end
    session.name       = used.name
    session.key        = RecordKey(used.name)
    session.aoe        = false
    session.zoneId     = 0
    session.targetType = INTERACT_TARGET_TYPE_ITEM
    session.sourceType = "container"
    used.name = nil
    session.lines[#session.lines + 1] = string.format(WDH_STRINGS.DEBUG_FROM_CONTAINER, session.name)
    return true
end

local function CommitSession(session)
    if session.name == "" and not NameFromContainer(session) then
        dbg(WDH_STRINGS.DEBUG_NO_NAME)
        for _, line in ipairs(session.lines) do dbg(line) end
        return
    end

    -- Remember the leftovers, so that reopening the same source is detected (loot windows only)
    if session.fromWindow then
        WDH_Last.lootKey  = session.key
        -- A fishing hole stays and gives the same fish again and again: never a reopen.
        -- (session.left is the last list read; after auto-loot it still holds the fish.)
        WDH_Last.lootLeft = not session.fishing and session.left and next(session.left) and session.left or nil
        local _, x, y, z  = GetUnitRawWorldPosition("player")
        WDH_Last.lootPos  = { x, y, z }
        WDH_Last.lootAt   = Now()
    end

    -- Area loot: discard. Leads and items arriving late belong to this window as well,
    -- not to the source counted before (WDH_Last.key, still shown by /wdh).
    WDH_Last.discarded = session.aoe
    if session.aoe then
        WDH_Last.closedAt = Now()
        WDH_Last.itemIds  = session.itemIds
        dbg(string.format(WDH_STRINGS.DEBUG_AOE_SKIPPED, session.name, AoeSettingName()))
        for _, line in ipairs(session.lines) do dbg(line) end
        return
    end

    if IsPureReopen(session) then
        WDH_Last.closedAt = Now()
        dbg(string.format(WDH_STRINGS.DEBUG_REOPEN, session.name))
        return
    end

    local rec = GetRecord(session.zoneId, session.key, session.name, session.kind)
    if session.collective then rec.collective = true end
    rec.lock       = session.lock
    if session.fishing then rec.fishing = true end
    if session.critter then rec.critter = true end
    rec.loots      = rec.loots + 1
    rec.gold       = rec.gold + session.gold
    rec.targetType = session.targetType
    -- "container" is the fallback when nothing more specific was detected:
    -- a type detected once (enemy, resource) is not overwritten by it
    if session.sourceType ~= "container" or rec.type == nil then
        rec.type = session.sourceType
    end
    rec.last       = GetTimeStamp()
    -- Excavation: the antiquity dug up (not counted as loot)
    if session.antiquityId then
        rec.digs = rec.digs or {}
        rec.digs[session.antiquityId] = (rec.digs[session.antiquityId] or 0) + 1
    end

    for id, s in pairs(session.sets)  do MergeStat(rec.sets,  id, s) end
    for id, s in pairs(session.items) do MergeStat(rec.items, id, s) end
    for id, s in pairs(session.cats)  do MergeStat(rec.cats,  id, s) end

    WDH_Last.zoneId   = session.zoneId
    WDH_Last.key      = session.key
    -- Grace period only for loot windows: loot without a window (stealing several items from a
    -- table, pickpocketing) does not arrive late and must not swallow the next one
    if session.fromWindow then
        WDH_Last.closedAt = Now()
        WDH_Last.itemIds  = session.itemIds
    end
    -- Remember for /wdh without an argument, also across restarts
    SV.last = { zoneId = session.zoneId, key = session.key }

    dbg(string.format(WDH_STRINGS.DEBUG_SESSION,
        LockedName(session.name, session.lock), ZoneName(session.zoneId), tostring(session.targetType),
        tostring(IsAoeSettingOn()), session.gold, tostring(session.sourceType)))
    for _, line in ipairs(session.lines) do dbg(line) end

    -- Rebuild the crosshair display on the next frame
    if WDH.Hud then WDH.Hud:Invalidate() end
    if WDH.ZoneSets then WDH.ZoneSets:Invalidate() end
end

-- Assign a lead that arrives after the loot window closed
local function AddLeadToLastRecord(antiquityId)
    if WDH_Last.discarded then return false end
    local rec = WDH_Last.key and FindRecord(WDH_Last.zoneId, WDH_Last.key)
    if not rec then return false end
    local quality = GetAntiquityQuality(antiquityId)
    MergeStat(rec.items, "lead:" .. antiquityId, { n = 1, q = { [quality] = 1 }, cat = "LEAD" })
    MergeStat(rec.cats, "LEAD", { n = 1, q = { [quality] = 1 } })
    dbg(string.format(WDH_STRINGS.DEBUG_ITEM, ItemName("lead:" .. antiquityId), 1, rec.name))
    return true
end

-- -----------------------------------------------------------------------------
-- Event-Handler
-- -----------------------------------------------------------------------------

-- Session that takes loot from LOOT_RECEIVED/CURRENCY_UPDATE (only for a window found empty)
local function LateTarget()
    if WDH_Session then
        return WDH_Session.emptyWindow and WDH_Session or nil
    end
    return WDH_Pending
end

-- Gold changes are only needed while such a session exists:
-- EVENT_MONEY_UPDATE is only registered then (otherwise it would run on every purchase, sale, repair ...)
local OnMoneyUpdate  -- defined below
local moneyWatched = false
local function UpdateMoneyWatch()
    local needed = LateTarget() ~= nil
    if needed == moneyWatched then return end
    moneyWatched = needed
    if needed then
        EVENT_MANAGER:RegisterForEvent(ADDON_NAME .. "_Money", EVENT_MONEY_UPDATE, OnMoneyUpdate)
    else
        EVENT_MANAGER:UnregisterForEvent(ADDON_NAME .. "_Money", EVENT_MONEY_UPDATE)
    end
end

-- Save the running session (LOOT_CLOSED, timeout, loading screen)
local function FinishPending()
    EVENT_MANAGER:UnregisterForUpdate(ADDON_NAME .. "_Pending")
    if not WDH_Pending then return end
    local session = WDH_Pending
    WDH_Pending = nil
    CommitSession(session)
    UpdateMoneyWatch()
end

local function FinishSession()
    EVENT_MANAGER:UnregisterForUpdate(ADDON_NAME .. "_SessionTimeout")
    if not WDH_Session then return end
    local session = WDH_Session
    WDH_Session = nil
    if session.emptyWindow then
        -- Loot is still on its way: collect briefly, then save
        FinishPending()
        WDH_Pending = session
        EVENT_MANAGER:RegisterForUpdate(ADDON_NAME .. "_Pending", RECEIVED_GRACE_MS, FinishPending)
    else
        CommitSession(session)
    end
    UpdateMoneyWatch()
end

-- In tests LOOT_CLOSED did not always arrive (probably when an auto-loot addon closes the window).
-- Without this safeguard the session would stay open until the next loot
-- and would be lost on /reloadui.
-- If the loot window is still visible, the session goes on (otherwise double counting
-- when another LOOT_UPDATED for the same source follows).
local function IsLootWindowShowing()
    return SCENE_MANAGER:IsShowing("loot") or SCENE_MANAGER:IsShowing("lootGamepad")
end

local function ArmSessionTimeout()
    EVENT_MANAGER:UnregisterForUpdate(ADDON_NAME .. "_SessionTimeout")
    EVENT_MANAGER:RegisterForUpdate(ADDON_NAME .. "_SessionTimeout", SESSION_TIMEOUT_MS, function()
        if IsLootWindowShowing() then return end
        dbg(WDH_STRINGS.DEBUG_TIMEOUT)
        FinishSession()
    end)
end

-- Same name as the last loot window with leftovers, shortly afterwards and at the same place.
-- A picked lock stays open: reopening the chest says "Use" without a lock,
-- so the last key is compared without its lock quality too.
local function IsReopenCandidate(key)
    local last = WDH_Last.lootKey
    if not last or not WDH_Last.lootLeft or Now() - WDH_Last.lootAt > REOPEN_VALID_MS then return false end
    if last ~= key and (last:gsub("#lock%d+", "")) ~= key then return false end
    local _, x, y, z = GetUnitRawWorldPosition("player")
    local p = WDH_Last.lootPos
    if not (x and p[1]) then return false end
    local dist = math.sqrt((x - p[1]) ^ 2 + (y - p[2]) ^ 2 + (z - p[3]) ^ 2)
    dbg(string.format(WDH_STRINGS.DEBUG_PREV, last, dist / 100))
    return dist <= REOPEN_RANGE
end

-- Source of a loot window without a name: a harvest waiting for its loot, otherwise the last
-- interaction. Returns name and time of the interaction, or nil.
local function NamelessSource()
    local h = HarvestAwaitingLoot()
    if h then return h.name, h.at end
    if not WDH_Interact.name or Now() - WDH_Interact.at > INTERACT_VALID_MS then return nil end
    -- A harvest gives loot only once
    h = WDH_Harvest
    if h and h.lootedAt and h.name == WDH_Interact.name and WDH_Interact.at <= h.lootedAt then return nil end
    return WDH_Interact.name, WDH_Interact.at
end

-- Another empty, nameless update for a harvest whose loot is still being collected (WDH_Pending):
-- a new session would count the harvest twice, once without its loot
local function IsRepeatedHarvestWindow(rawName)
    return rawName == "" and GetNumLootItems() == 0 and not WDH_Session
        and WDH_Pending ~= nil and WDH_Pending.harvest and not HarvestAwaitingLoot()
        and WDH_Interact.at <= WDH_Pending.startedAt
        and not (WDH_UsedContainer.name and WDH_UsedContainer.at > WDH_Pending.startedAt)
end

local function OnLootUpdated()
    local rawName, targetType, _, isOwned = GetLootTargetInfo()
    if IsRepeatedHarvestWindow(rawName) then return end
    local name = FormatTargetName(rawName, targetType)

    -- Some containers give no name in the loot window (e.g. the Dark Anchor chest).
    -- If there was no new interaction since the open session started, it is the same window
    -- (e.g. update after taking an item); otherwise use the last interaction.
    if name == "" then
        local sourceName, sourceAt = NamelessSource()
        if WDH_Session and not (sourceName and sourceAt > WDH_Session.startedAt) then
            name = WDH_Session.name
        elseif sourceName then
            name = sourceName
        end
    end

    if WDH_Session and WDH_Session.name ~= name then
        dbg(WDH_STRINGS.DEBUG_NEW_TARGET)
        FinishSession()
    end
    if not WDH_Session then
        FinishPending()
        WDH_Session = NewSession(name, targetType, "loot", isOwned)
        local harvest = HarvestAwaitingLoot()
        if harvest and harvest.name == name then
            harvest.lootedAt = Now()
            WDH_Session.harvest = true
            WDH_Session.lines[#WDH_Session.lines + 1] =
                string.format(WDH_STRINGS.DEBUG_HARVEST, (harvest.lootedAt - harvest.at) / 1000)
        end
        -- Window without target and content: an auto-loot addon emptied and closed it before us
        if rawName == "" and GetNumLootItems() == 0 then
            WDH_Session.emptyWindow = true
            WDH_Session.lines[#WDH_Session.lines + 1] = WDH_STRINGS.DEBUG_LATE
        end
        -- Possibly the same source as last time: do not count leftovers again (see ReadLootList)
        if not WDH_Session.fishing and IsReopenCandidate(WDH_Session.key) then
            WDH_Session.prevLeft = WDH_Last.lootLeft
        end
    end
    ReadLootList(WDH_Session)
    if WDH_Session.emptyWindow and (next(WDH_Session.seen) or WDH_Session.gold > 0) then
        WDH_Session.emptyWindow = false
    end
    UpdateMoneyWatch()
    ArmSessionTimeout()
end

local function OnLootClosed()
    FinishSession()
end

-- Item lying around ("Take" without a window): weapon/armor (the interaction is called e.g. "Shield",
-- the item "Nightwood Shield") or an item named like the source. Critters give other loot.
local function IsLooseItem(itemLink, sourceName)
    local itemType = GetItemLinkItemType(itemLink)
    if itemType == ITEMTYPE_WEAPON or itemType == ITEMTYPE_ARMOR then return true end
    return MakeKey(zo_strformat(SI_TOOLTIP_ITEM_NAME, GetItemLinkName(itemLink))) == MakeKey(sourceName)
end

local function FinishDirectSession()
    EVENT_MANAGER:UnregisterForUpdate(ADDON_NAME .. "_DirectCommit")
    local session = WDH_Direct
    if not session then return end
    WDH_Direct = nil
    if session.kind == "theft" then
        -- Stolen loose items: one collective record per zone instead of one source per item
        session.key        = LOOSE_THEFT_KEY
        session.name       = WDH_STRINGS.RECORD_LOOSE
        session.collective = true
    elseif session.loose then
        -- Weapons/armor lying around in the open world: trash, do not store
        dbg(string.format(WDH_STRINGS.DEBUG_LOOSE_IGNORED, session.name))
        for _, line in ipairs(session.lines) do dbg(line) end
        return
    end
    CommitSession(session)
end

-- Assign loot without a loot window to the last interaction.
-- Returns false if there is no matching interaction.
local function AddDirectLoot(itemLink, quantity)
    if not WDH_Interact.name or Now() - WDH_Interact.at > INTERACT_VALID_MS then
        return false
    end
    -- New interaction since the running session: save the old one first
    if WDH_Direct and WDH_Direct.interactAt ~= WDH_Interact.at then
        FinishDirectSession()
    end
    if not WDH_Direct then
        WDH_Direct = NewSession(WDH_Interact.name, nil, "take", WDH_Interact.owned)
        WDH_Direct.interactAt = WDH_Interact.at
    end
    WDH_Direct.loose = WDH_Direct.loose ~= false and IsLooseItem(itemLink, WDH_Direct.name)
    AddItem(WDH_Direct, itemLink, quantity)

    EVENT_MANAGER:UnregisterForUpdate(ADDON_NAME .. "_DirectCommit")
    EVENT_MANAGER:RegisterForUpdate(ADDON_NAME .. "_DirectCommit", DIRECT_COMMIT_MS, FinishDirectSession)
    return true
end

-- After the interaction, briefly watch which kind of interaction the game starts
-- (harvesting, lockpicking ...). The loot window itself (INTERACTION_LOOT) does not count.
-- Follow the harvest from start to end. Returns true while the game is still busy with a harvest
-- that began before the last key press.
local function TrackHarvest(itype)
    local h = WDH_Harvest
    if itype ~= INTERACTION_HARVEST then
        if h and h.running then
            h.running = false
            h.endedAt = Now()
        end
        return false
    end
    if h and h.running and (not h.lootedAt or WDH_Interact.at <= h.lootedAt) then
        return WDH_Interact.at ~= h.at
    end
    if WDH_Interact.name and not (h and h.at == WDH_Interact.at) then
        WDH_Harvest = { name = WDH_Interact.name, at = WDH_Interact.at, running = true }
    end
    return false
end

local function PollInteractionType()
    local itype = GetInteractionType()
    if TrackHarvest(itype) then return end
    if itype ~= INTERACTION_NONE and itype ~= INTERACTION_LOOT and not WDH_Interact.itype then
        WDH_Interact.itype = itype
        -- A dialog (e.g. the delivery crate of crafting writs) is no loot source: loot right after it
        -- comes from elsewhere (reward containers opened from the inventory by a writ addon)
        if itype == INTERACTION_CONVERSATION or itype == INTERACTION_QUEST then
            dbg(string.format(WDH_STRINGS.DEBUG_INTERACT_DIALOG, tostring(WDH_Interact.name)))
            WDH_Interact.name = nil
        end
    end
    local harvesting = WDH_Harvest and WDH_Harvest.running
    if not harvesting and (WDH_Interact.itype or Now() - WDH_Interact.at > TYPE_VALID_MS) then
        EVENT_MANAGER:UnregisterForUpdate(ADDON_NAME .. "_InteractType")
    end
end

local function OnInteractionStart()
    local action, name, _, isOwned, addInfo, ctxInfo = GetGameCameraInteractableActionInfo()
    if not name or name == "" then return end
    name = zo_strformat("<<C:1>>", name)
    -- "Reel In" is a new interaction with the same hole: it stays a fishing interaction
    -- (GetInteractionType() may already have moved on to the loot window)
    local reelIn = WDH_Interact.itype == INTERACTION_FISH and WDH_Interact.name == name
    WDH_Interact.name    = name
    WDH_Interact.action  = action
    WDH_Interact.at      = Now()
    WDH_Interact.monster = IsGameCameraInteractableUnitMonster()
    WDH_Interact.critter = IsCritterTarget(action)
    WDH_Interact.owned   = isOwned == true
    WDH_Interact.itype   = reelIn and INTERACTION_FISH or nil
    WDH_Interact.lock    = addInfo == ADDITIONAL_INTERACT_INFO_LOCKED and ctxInfo or nil
    EVENT_MANAGER:UnregisterForUpdate(ADDON_NAME .. "_InteractType")
    EVENT_MANAGER:RegisterForUpdate(ADDON_NAME .. "_InteractType", INTERACT_POLL_MS, PollInteractionType)
    -- addInfo/ctxInfo: e.g. ADDITIONAL_INTERACT_INFO_LOCKED with the lock quality (checking chest kinds)
    dbg(string.format(WDH_STRINGS.DEBUG_INTERACT, tostring(action), WDH_Interact.name,
        tostring(addInfo), tostring(ctxInfo), tostring(GetUnitName("reticleover"))))
end

-- -----------------------------------------------------------------------------
-- Excavations
-- Excavation loot does not come through EVENT_LOOT_RECEIVED (test 2026-11-17), and the list
-- of the summary screen (GetDigSpotBonusLootRewardInfo) is not available to addons.
-- Therefore: whatever goes into the inventory or craft bag, is added as gold or acquired as a lead
-- between start and exit of the excavation (plus a short grace period) is its bonus loot.
-- The antiquity itself is certain through the lead and not bonus loot: not counted (nor its
-- reward, e.g. a furnishing), only its ID in rec.digs.
-- Only successful excavations count.
-- The events are only registered during an excavation.
-- -----------------------------------------------------------------------------

local DIG_NAME_VALID_MS = 30000  -- "Excavate" interaction until the excavation starts (3.8 s in the test)
local DIG_GRACE_MS      = 2000   -- grace period after leaving the excavation

local DigSession = nil
local OnDigItem, OnDigGold, OnDigLead  -- defined below

local function SetDigWatch(on)
    local ns = ADDON_NAME .. "_DigLoot"
    EVENT_MANAGER:UnregisterForEvent(ns .. "Bag",   EVENT_INVENTORY_SINGLE_SLOT_UPDATE)
    EVENT_MANAGER:UnregisterForEvent(ns .. "Craft", EVENT_INVENTORY_SINGLE_SLOT_UPDATE)
    EVENT_MANAGER:UnregisterForEvent(ns .. "Gold",  EVENT_MONEY_UPDATE)
    EVENT_MANAGER:UnregisterForEvent(ns .. "Lead",  EVENT_ANTIQUITY_LEAD_ACQUIRED)
    if not on then return end
    for suffix, bag in pairs({ Bag = BAG_BACKPACK, Craft = BAG_VIRTUAL }) do
        EVENT_MANAGER:RegisterForEvent(ns .. suffix, EVENT_INVENTORY_SINGLE_SLOT_UPDATE, OnDigItem)
        EVENT_MANAGER:AddFilterForEvent(ns .. suffix, EVENT_INVENTORY_SINGLE_SLOT_UPDATE,
            REGISTER_FILTER_BAG_ID, bag,
            REGISTER_FILTER_INVENTORY_UPDATE_REASON, INVENTORY_UPDATE_REASON_DEFAULT)
    end
    EVENT_MANAGER:RegisterForEvent(ns .. "Gold", EVENT_MONEY_UPDATE, OnDigGold)
    EVENT_MANAGER:RegisterForEvent(ns .. "Lead", EVENT_ANTIQUITY_LEAD_ACQUIRED, OnDigLead)
end

-- Item ID the antiquity itself gives as reward (not counted as bonus loot)
local function AntiquityRewardItemId(antiquityId)
    local rewardId = GetAntiquityRewardId(antiquityId)
    if rewardId and rewardId ~= 0 and GetRewardType(rewardId) == REWARD_ENTRY_TYPE_ITEM then
        return GetItemRewardItemId(rewardId)
    end
end

function OnDigItem(_, bagId, slotIndex, _, _, _, stackCountChange)
    if not DigSession or not stackCountChange or stackCountChange <= 0 then return end
    local itemLink = GetItemLink(bagId, slotIndex)
    if itemLink == "" then return end
    if GetItemLinkItemId(itemLink) == DigSession.rewardItemId then
        dbg(string.format(WDH_STRINGS.DEBUG_DIG_REWARD, itemLink))
        return
    end
    AddItem(DigSession, itemLink, stackCountChange)
end

function OnDigGold(_, newMoney, oldMoney)
    if DigSession and newMoney > oldMoney then
        DigSession.gold = DigSession.gold + (newMoney - oldMoney)
    end
end

function OnDigLead(_, antiquityId)
    if DigSession then AddLead(DigSession, antiquityId) end
end

local function FinishDig()
    EVENT_MANAGER:UnregisterForUpdate(ADDON_NAME .. "_DigFinish")
    SetDigWatch(false)
    local session = DigSession
    DigSession = nil
    if not session then return end
    if not session.victory then
        dbg(string.format(WDH_STRINGS.DEBUG_DIG_FAILED, tostring(session.gameOverFlags)))
        for _, line in ipairs(session.lines) do dbg(line) end
        return
    end
    CommitSession(session)
end

local function OnDigReady()
    FinishDig()  -- previous excavation, in case its end never arrived
    local name = WDH_Interact.name
    if not name or Now() - WDH_Interact.at > DIG_NAME_VALID_MS then name = WDH_STRINGS.DIG_SITE end
    local antiquityId = GetDigSpotAntiquityId()
    DigSession = NewSession(name, nil, "dig")
    DigSession.antiquityId  = antiquityId
    DigSession.rewardItemId = AntiquityRewardItemId(antiquityId)
    SetDigWatch(true)
    dbg(string.format(WDH_STRINGS.DEBUG_DIG_START, name,
        zo_strformat(SI_TOOLTIP_ITEM_NAME, GetAntiquityName(antiquityId))))
end

local function OnDigGameOver(_, gameOverFlags)
    if not DigSession then return end
    DigSession.victory       = gameOverFlags == ANTIQUITY_DIGGING_GAME_OVER_FLAGS_VICTORY
    DigSession.gameOverFlags = gameOverFlags
end

-- Excavation left: grace period, then save
local function OnDigExit(_, accept)
    if not DigSession or not accept then return end
    EVENT_MANAGER:UnregisterForUpdate(ADDON_NAME .. "_DigFinish")
    EVENT_MANAGER:RegisterForUpdate(ADDON_NAME .. "_DigFinish", DIG_GRACE_MS, FinishDig)
end

-- Gold an auto-loot addon took from a window found empty
function OnMoneyUpdate(_, newMoney, oldMoney, reason)
    if reason ~= CURRENCY_CHANGE_REASON_LOOT and reason ~= CURRENCY_CHANGE_REASON_LOOT_STOLEN then return end
    local late = LateTarget()
    if late and newMoney > oldMoney then
        late.gold = late.gold + (newMoney - oldMoney)
    end
end

-- Items that reached the bag are no leftovers. The last list read can still contain them if the
-- window closed without another update; the next node or corpse with the same loot right beside it
-- would then be taken for the same source reopened (see IsReopenCandidate).
local function RemoveFromLeftovers(itemId, quantity)
    local left
    if WDH_Session then
        left = WDH_Session.left
    elseif Now() - WDH_Last.lootAt <= RECEIVED_GRACE_MS then
        left = WDH_Last.lootLeft
    end
    if not left then return end
    for link, count in pairs(left) do
        if count == quantity and link:sub(1, 2) ~= "n:" and GetItemLinkItemId(link) == itemId then
            left[link] = nil
            break
        end
    end
    if left == WDH_Last.lootLeft and not next(left) then WDH_Last.lootLeft = nil end
end

local function OnLootReceived(_, _, itemLink, quantity, _, lootType, isSelf, isPickpocketLoot, _, itemId)
    if not isSelf then return end

    -- Leads: itemId is the antiquity ID here
    if lootType == LOOT_TYPE_ANTIQUITY_LEAD then
        local late = LateTarget()
        if late then
            AddLead(late, itemId)
        elseif WDH_Session then
            AddLead(WDH_Session, itemId)
        elseif Now() - WDH_Last.closedAt <= RECEIVED_GRACE_MS then
            AddLeadToLastRecord(itemId)
        else
            dbg(string.format(WDH_STRINGS.DEBUG_NO_WINDOW, ItemName("lead:" .. itemId), 1))
        end
        return
    end

    -- Pickpocketing: no loot window. The victim is the last interaction,
    -- otherwise the target under the crosshair
    if isPickpocketLoot then
        local target
        if WDH_Interact.name and Now() - WDH_Interact.at <= INTERACT_VALID_MS then
            target = WDH_Interact.name
        else
            target = GetUnitName("reticleover")
        end
        if target == nil or target == "" then target = WDH_STRINGS.PICKPOCKET_UNKNOWN end
        local session = NewSession(zo_strformat("<<C:1>>", target), nil, "pickpocket")
        if lootType == LOOT_TYPE_ITEM then
            AddItem(session, itemLink, quantity)
        end
        CommitSession(session)
        return
    end

    if lootType == LOOT_TYPE_ITEM then RemoveFromLeftovers(itemId, quantity) end

    -- Loot window was already empty: count the loot here
    local late = LateTarget()
    if late then
        if lootType == LOOT_TYPE_ITEM then AddItem(late, itemLink, quantity) end
        return
    end

    -- Loot without a loot window (e.g. critters with "Take")
    if not WDH_Session and Now() - WDH_Last.closedAt > RECEIVED_GRACE_MS then
        if lootType == LOOT_TYPE_ITEM and AddDirectLoot(itemLink, quantity) then return end
        dbg(string.format(WDH_STRINGS.DEBUG_NO_WINDOW, tostring(itemLink), quantity))
    elseif WDH_Session and not WDH_Session.itemIds[itemId] then
        -- While a loot window is open, but not in its list.
        -- Possible hint at AoE loot: loot of other corpses going straight into the inventory?
        dbg(string.format(WDH_STRINGS.DEBUG_DURING_WINDOW, tostring(itemLink), quantity, WDH_Session.name))
    elseif not WDH_Session and not WDH_Last.itemIds[itemId] then
        -- Shortly after a loot window, but not in its list: should not happen.
        -- (Items from the list regularly arrive only after LOOT_CLOSED; those are already counted.)
        dbg(string.format(WDH_STRINGS.DEBUG_AFTER_WINDOW, tostring(itemLink), quantity))
    end
end

-- -----------------------------------------------------------------------------
-- Output
-- -----------------------------------------------------------------------------

local function QualityList(q)
    local parts = {}
    local highest = ITEM_DISPLAY_QUALITY_MYTHIC_OVERRIDE or ITEM_DISPLAY_QUALITY_LEGENDARY
    for quality = ITEM_DISPLAY_QUALITY_TRASH, highest do
        if q[quality] then
            parts[#parts + 1] = ColorByQuality(quality, string.format("%s %d", QualityName(quality), q[quality]))
        end
    end
    return table.concat(parts, ", ")
end

local function BestQuality(q)
    local best = ITEM_DISPLAY_QUALITY_NORMAL
    for quality in pairs(q) do
        if quality > best then best = quality end
    end
    return best
end

-- -----------------------------------------------------------------------------
-- Interface for WDH_Hud.lua
-- -----------------------------------------------------------------------------

WDH.CurrentZoneId  = CurrentZoneId
WDH.ZoneName       = ZoneName
WDH.MakeKey        = MakeKey
WDH.RecordKey      = RecordKey
WDH.FindRecord     = FindRecord
WDH.DisplayRecord  = DisplayRecord
WDH.IsCritterTarget = IsCritterTarget
WDH.IsAoeSettingOn = IsAoeSettingOn
WDH.AoeSettingName = AoeSettingName
WDH.IsCorpseTarget = IsCorpseTarget
WDH.ZoneRecords    = ZoneRecords
WDH.ItemName       = ItemName
WDH.SetName        = SetName
WDH.CatName        = CatName
WDH.ColorByQuality = ColorByQuality
WDH.BestQuality    = BestQuality
WDH.QualityName    = QualityName
WDH.SHOW_OFF       = SHOW_OFF

-- Display settings of the logged-in character
function WDH.Settings()
    return SV.chars[WDH.charId].settings
end

-- Other characters of the account with stored settings: names and IDs, sorted.
-- Deleted characters drop out, renamed ones appear with their current name.
function WDH.OtherCharacters()
    local list = {}
    for i = 1, GetNumCharacters() do
        local name, _, _, _, _, _, id = GetCharacterInfo(i)
        if id ~= WDH.charId and SV.chars[id] then
            list[#list + 1] = { name = zo_strformat("<<1>>", name), id = id }
        end
    end
    table.sort(list, function(a, b) return a.name < b.name end)
    local names, ids = {}, {}
    for _, c in ipairs(list) do
        names[#names + 1] = c.name
        ids[#ids + 1]     = c.id
    end
    return names, ids
end

-- Copies the display settings of another character
function WDH.CopySettingsFrom(charId)
    local source = SV.chars[charId]
    if not source or charId == WDH.charId then return false end
    SV.chars[WDH.charId].settings = CopyDisplay(source.settings)
    if WDH.Hud then WDH.Hud:Invalidate() end
    if WDH.ZoneSets then WDH.ZoneSets:ApplySettings() end
    return true
end

function WDH:PrintRecord(zoneId, rec)
    local place  = rec.zones and string.format(WDH_STRINGS.RECORD_ALL_ZONES, rec.zones) or ZoneName(zoneId)
    local header = string.format(WDH_STRINGS.RECORD_HEADER, RecordName(rec), place, rec.loots, rec.gold)
    if rec.kind == "pickpocket" then header = header .. WDH_STRINGS.RECORD_PICKPOCKET end
    if rec.kind == "theft" then header = header .. WDH_STRINGS.RECORD_THEFT end
    d(WDH_STRINGS.PREFIX .. header)

    for setId, s in pairs(rec.sets) do
        local slots = {}
        for slot, count in pairs(s.slots or {}) do
            slots[#slots + 1] = string.format("%s %d", WDH_SLOT_NAMES[slot] or slot, count)
        end
        d(string.format(WDH_STRINGS.RECORD_SET,
            ColorByQuality(BestQuality(s.q), SetName(setId)), table.concat(slots, ", "),
            s.n, s.hits, rec.loots, QualityList(s.q)))
    end
    -- Categories, with their items indented below (set pieces are already listed per set above)
    local itemsByCat = {}
    for id, s in pairs(rec.items) do
        local cat = s.cat or ""
        if cat ~= "SET" then
            itemsByCat[cat] = itemsByCat[cat] or {}
            table.insert(itemsByCat[cat], { id = id, s = s })
        end
    end
    local function PrintItems(list, format)
        for _, e in ipairs(list or {}) do
            d(string.format(format, ColorByQuality(BestQuality(e.s.q), ItemName(e.id)),
                e.s.n, e.s.hits, e.s.loots or rec.loots, QualityList(e.s.q)))
        end
    end
    for key, s in pairs(rec.cats) do
        if key ~= "SET" then
            d(string.format(WDH_STRINGS.RECORD_LINE, CatName(key), s.n, s.hits, s.loots or rec.loots, QualityList(s.q)))
            PrintItems(itemsByCat[key], WDH_STRINGS.RECORD_ITEM)
            itemsByCat[key] = nil
        end
    end
    -- Items without a category (data from version 0.1, before all item IDs were stored)
    for _, list in pairs(itemsByCat) do
        PrintItems(list, WDH_STRINGS.RECORD_LINE)
    end
end

local function SearchZones(needle, zoneIds, found)
    for _, zoneId in ipairs(zoneIds) do
        for key, rec in pairs(SV.zones[zoneId] or {}) do
            if zo_plainstrfind(key, needle) or (rec.collective and zo_plainstrfind(MakeKey(RecordName(rec)), needle)) then
                found[#found + 1] = { zoneId = zoneId, key = key, rec = rec }
            end
        end
    end
end

-- Finds sources whose name contains the search text: first the current zone and
-- inventory containers, without hits there in all zones
local function SearchRecords(text)
    local needle = zo_strlower(text)
    local found  = {}
    local here   = CurrentZoneId()
    SearchZones(needle, { here, 0 }, found)
    if #found == 0 then
        local others = {}
        for zoneId in pairs(SV.zones) do
            if zoneId ~= here and zoneId ~= 0 then others[#others + 1] = zoneId end
        end
        SearchZones(needle, others, found)
    end
    return found
end

-- List zones with stored data in chat (/wdh_zones, menu)
function WDH:PrintZones()
    d(WDH_STRINGS.ZONES_HEADER)
    local any = false
    for zoneId, zone in pairs(SV.zones) do
        local sources, loots = 0, 0
        for _, rec in pairs(zone) do
            sources = sources + 1
            loots   = loots + rec.loots
        end
        if sources > 0 then
            any = true
            d(string.format(WDH_STRINGS.ZONES_ENTRY, ZoneName(zoneId), sources, loots))
        end
    end
    if not any then d(WDH_STRINGS.RECORD_NONE) end
end

-- Delete all collected data, settings stay (/wdh_reset yes, menu)
function WDH:ResetData()
    SV.zones = {}
    SV.last  = nil
    WDH_Last.zoneId, WDH_Last.key = nil, nil
    WDH_Last.lootKey, WDH_Last.lootLeft = nil, nil
    WDH.Hud:Invalidate()
    WDH.ZoneSets:Invalidate()
    d(WDH_STRINGS.RESET_DONE)
end

-- -----------------------------------------------------------------------------
-- Slash commands
-- -----------------------------------------------------------------------------

local function RegisterSlashCommands()
    SLASH_COMMANDS["/wdh"] = function(args)
        args = args and zo_strtrim(args) or ""
        if args == "" then
            local rec = WDH_Last.key and DisplayRecord(WDH_Last.zoneId, WDH_Last.key)
            if not rec then
                d(WDH_STRINGS.RECORD_NO_LAST)
                return
            end
            WDH:PrintRecord(WDH_Last.zoneId, rec)
            return
        end
        local found = SearchRecords(args)
        if #found == 0 then
            d(WDH_STRINGS.RECORD_NONE)
            return
        end
        -- Combined sources are found once per zone, but printed only once
        local printed = {}
        for _, entry in ipairs(found) do
            local rec = DisplayRecord(entry.zoneId, entry.key)
            if not rec.zones or not printed[entry.key] then
                WDH:PrintRecord(entry.zoneId, rec)
                if rec.zones then printed[entry.key] = true end
            end
        end
    end

    SLASH_COMMANDS["/wdh_zone"] = function()
        local zoneId = CurrentZoneId()
        d(string.format(WDH_STRINGS.ZONE_HEADER, ZoneName(zoneId)))
        local zone = SV.zones[zoneId]
        if not zone or next(zone) == nil then
            d(WDH_STRINGS.RECORD_NONE)
            return
        end
        for _, rec in pairs(zone) do
            local name = RecordName(rec)
            if rec.kind == "pickpocket" then name = name .. WDH_STRINGS.RECORD_PICKPOCKET end
            if rec.kind == "theft" then name = name .. WDH_STRINGS.RECORD_THEFT end
            d(string.format(WDH_STRINGS.ZONE_ENTRY, name, rec.loots))
        end
    end

    SLASH_COMMANDS["/wdh_zones"] = function()
        WDH:PrintZones()
    end

    SLASH_COMMANDS["/wdh_hud"] = function()
        WDH.Settings().hud = not WDH.Settings().hud
        d(WDH.Settings().hud and WDH_STRINGS.HUD_ON or WDH_STRINGS.HUD_OFF)
    end

    SLASH_COMMANDS["/wdh_sets"] = function()
        WDH.ToggleZoneSets()
        d(WDH.Settings().zoneSets and WDH_STRINGS.SETS_ON or WDH_STRINGS.SETS_OFF)
    end

    SLASH_COMMANDS["/wdh_units"] = function()
        WDH.Settings().hudUnits = not WDH.Settings().hudUnits
        WDH.Hud:Invalidate()
        d(WDH.Settings().hudUnits and WDH_STRINGS.HUD_UNITS_ON or WDH_STRINGS.HUD_UNITS_OFF)
    end

    SLASH_COMMANDS["/wdh_show"] = function(args)
        local quality = tonumber(args)
        if not quality or quality < ITEM_DISPLAY_QUALITY_TRASH or quality > ITEM_DISPLAY_QUALITY_LEGENDARY then
            d(WDH_STRINGS.SHOW_USAGE)
            return
        end
        -- Applies to all enabled types; individually in the menu
        local settings = WDH.Settings()
        for _, key in ipairs(TYPE_THRESHOLDS) do
            if settings[key] ~= SHOW_OFF then settings[key] = quality end
        end
        WDH.Hud:Invalidate()
        d(string.format(WDH_STRINGS.SHOW_SET, ColorByQuality(quality, QualityName(quality))))
    end

    SLASH_COMMANDS["/wdh_debug"] = function()
        SV.settings.debug = not SV.settings.debug
        d(SV.settings.debug and WDH_STRINGS.DEBUG_ON or WDH_STRINGS.DEBUG_OFF)
    end

    SLASH_COMMANDS["/wdh_names"] = function(args)
        local quality = tonumber(args)
        if not quality or quality < ITEM_DISPLAY_QUALITY_TRASH or quality > ITEM_DISPLAY_QUALITY_LEGENDARY then
            d(WDH_STRINGS.NAMES_USAGE)
            return
        end
        WDH.Settings().nameQuality = quality
        WDH.Hud:Invalidate()
        d(string.format(WDH_STRINGS.NAMES_SET, ColorByQuality(quality, QualityName(quality))))
    end

    SLASH_COMMANDS["/wdh_reset"] = function(args)
        -- "yes" works in every language, plus the word of the client language ("ja")
        local answer = zo_strlower(zo_strtrim(args or ""))
        if answer ~= "yes" and answer ~= WDH_STRINGS.RESET_CONFIRM then
            d(WDH_STRINGS.RESET_USAGE)
            return
        end
        WDH:ResetData()
    end
end

-- -----------------------------------------------------------------------------
-- Initialization
-- -----------------------------------------------------------------------------

-- Up to 0.2 the display settings were account-wide in SV.settings.
-- They become the template every character starts with on its first login.
local function MigrateAccountDisplay()
    local old = SV.settings
    if old.showQuality == nil and old.hud == nil then return end
    local template = {}
    for k in pairs(DEFAULT_DISPLAY) do template[k] = old[k] end
    for key, switch in pairs(LEGACY_TYPE_SWITCH) do
        if old[switch] == false then
            template[key] = SHOW_OFF
        else
            template[key] = old.showQuality
        end
        old[switch] = nil
    end
    for k in pairs(DEFAULT_DISPLAY) do old[k] = nil end
    old.showQuality = nil
    SV.template = CopyDisplay(template)
end

-- Source from "Take" without a window that only holds items lying around (see IsLooseItem)
local function IsLooseRecord(rec)
    if next(rec.items) == nil then return false end
    for id in pairs(rec.items) do
        if type(id) ~= "number" or not IsLooseItem(ItemLinkFromId(id), rec.name) then return false end
    end
    return true
end

-- Up to 0.3.0 every item lying around became a source of its own.
-- Without a loot window targetType is missing. Stolen -> collective record of the zone, otherwise delete.
local function MigrateLooseItems()
    for zoneId, zone in pairs(SV.zones) do
        local stolen = {}
        for key, rec in pairs(zone) do
            if rec.targetType == nil and not rec.collective then
                if rec.kind == "theft" then
                    stolen[#stolen + 1] = key
                elseif rec.kind == "take" and IsLooseRecord(rec) then
                    zone[key] = nil
                end
            end
        end
        for _, key in ipairs(stolen) do
            local rec = zone[key]
            zone[key] = nil
            local dst = GetRecord(zoneId, LOOSE_THEFT_KEY, WDH_STRINGS.RECORD_LOOSE, "theft")
            dst.collective = true
            dst.type       = "theft"
            MergeRecord(dst, rec)
        end
    end
end

-- Up to 0.4.0 locked chests of all lock qualities, chests after world events (Dark Anchors) and
-- other unlocked chests shared one record "chest". They cannot be split afterwards: delete them.
-- Only the chest names of the supported languages; the key is the name in the client language.
local OLD_CHEST_KEYS = { "truhe", "truhe#theft", "chest", "chest#theft" }
local function MigrateChests()
    for _, zone in pairs(SV.zones) do
        for _, key in ipairs(OLD_CHEST_KEYS) do zone[key] = nil end
    end
end

-- Corpses looted with area loot on were stored as collective loot (key "#aoe").
-- Since 0.7.0 they are not counted at all: delete them.
local function MigrateAoeRecords()
    for _, zone in pairs(SV.zones) do
        for key in pairs(zone) do
            if key:sub(-4) == "#aoe" then zone[key] = nil end
        end
    end
    if SV.last and SV.last.key and SV.last.key:sub(-4) == "#aoe" then SV.last = nil end
end

-- Up to 0.3.1 the SavedVariable was called WDH_Saved and covered all servers and accounts.
-- Now: WhatDropsHere_Saved[server][@account]. The first account logging in after the update
-- takes over the old data (every account wrote into the same table anyway);
-- afterwards WDH_Saved is cleared and removed from the file on the next save.
local function OpenSaved()
    if type(WhatDropsHere_Saved) ~= "table" then WhatDropsHere_Saved = {} end
    local world, account = GetWorldName(), GetDisplayName()
    local root = WhatDropsHere_Saved
    root[world] = root[world] or {}
    local data = root[world][account]
    if not data then
        data = type(WDH_Saved) == "table" and WDH_Saved or {}
        root[world][account] = data
    end
    WDH_Saved = nil
    return data
end

-- Random ID for sharing data later (community data): identifies the uploads of this
-- server/account pair so that a new upload replaces the old one. No relation to the @account.
local function NewContributorId()
    local parts = { string.format("%08x", GetTimeStamp() % 0x100000000) }
    for _ = 1, 4 do
        parts[#parts + 1] = string.format("%04x", math.random(0, 0xffff))
    end
    parts[#parts + 1] = string.format("%04x", GetGameTimeMilliseconds() % 0x10000)
    return table.concat(parts, "-")
end

local function InitSaved()
    SV = OpenSaved()
    WDH.sv = SV
    SV.zones = SV.zones or {}
    -- Client language of the current session; new sources store it as rec.lang.
    -- Older sources have no lang: they were most likely recorded in this language too.
    SV.lang = GetCVar("language.2")
    SV.contributorId = SV.contributorId or NewContributorId()
    if (SV.version or SAVED_VERSION) < 3 then MigrateLooseItems() end
    if (SV.version or SAVED_VERSION) < 4 then MigrateChests() end
    if (SV.version or SAVED_VERSION) < 5 then MigrateAoeRecords() end
    SV.version  = SAVED_VERSION
    SV.settings = SV.settings or {}
    MigrateAccountDisplay()
    FillDefaults(SV.settings, DEFAULT_ACCOUNT)

    -- Display settings per character (the ID stays the same on renaming)
    SV.chars = SV.chars or {}
    local charId = GetCurrentCharacterId()
    local char = SV.chars[charId]
    if not char then
        char = { settings = CopyDisplay(SV.template or DEFAULT_DISPLAY) }
        SV.chars[charId] = char
    end
    char.name = zo_strformat("<<1>>", GetUnitName("player"))
    FillDefaults(char.settings, DEFAULT_DISPLAY)
    WDH.charId = charId

    SV.zones = SV.zones or {}
    if SV.last then
        WDH_Last.zoneId = SV.last.zoneId
        WDH_Last.key    = SV.last.key
    end
end

local CONTAINER_TYPES = {
    [ITEMTYPE_CONTAINER] = true, [ITEMTYPE_CONTAINER_CURRENCY] = true, [ITEMTYPE_CONTAINER_STACKABLE] = true,
}
local function OnBackpackSlotUpdate(bagId, slotIndex, previousSlotData)
    if bagId ~= BAG_BACKPACK or not previousSlotData or not CONTAINER_TYPES[previousSlotData.itemType] then return end
    if GetSlotStackSize(bagId, slotIndex) >= (previousSlotData.stackCount or 0) then return end
    WDH_UsedContainer.name = FormatTargetName(previousSlotData.rawName or previousSlotData.name or "",
        INTERACT_TARGET_TYPE_ITEM)
    WDH_UsedContainer.at   = Now()
end

local function RegisterLootTracking()
    EVENT_MANAGER:RegisterForEvent(ADDON_NAME .. "_LootUpdated",  EVENT_LOOT_UPDATED,  OnLootUpdated)
    EVENT_MANAGER:RegisterForEvent(ADDON_NAME .. "_LootClosed",   EVENT_LOOT_CLOSED,   OnLootClosed)
    EVENT_MANAGER:RegisterForEvent(ADDON_NAME .. "_LootReceived", EVENT_LOOT_RECEIVED, OnLootReceived)
    -- EVENT_MONEY_UPDATE only when needed, see UpdateMoneyWatch
    -- Save open sessions before loading screens, /reloadui and logout
    EVENT_MANAGER:RegisterForEvent(ADDON_NAME .. "_Deactivated",  EVENT_PLAYER_DEACTIVATED, function()
        FinishSession()
        FinishPending()
        FinishDirectSession()
        FinishDig()
    end)
    -- Remember the source for loot without a loot window. The hook returns nothing,
    -- so the interaction continues normally.
    ZO_PreHook(INTERACTIVE_WHEEL_MANAGER, "StartInteraction", OnInteractionStart)
    -- Containers used from the backpack (previousSlotData: the slot before the update)
    SHARED_INVENTORY:RegisterCallback("SingleSlotInventoryUpdate", OnBackpackSlotUpdate)
    -- Excavations
    EVENT_MANAGER:RegisterForEvent(ADDON_NAME .. "_DigReady",    EVENT_ANTIQUITY_DIGGING_READY_TO_PLAY, OnDigReady)
    EVENT_MANAGER:RegisterForEvent(ADDON_NAME .. "_DigGameOver", EVENT_ANTIQUITY_DIGGING_GAME_OVER,     OnDigGameOver)
    EVENT_MANAGER:RegisterForEvent(ADDON_NAME .. "_DigExit",     EVENT_ANTIQUITY_DIGGING_EXIT_RESPONSE, OnDigExit)
end

EVENT_MANAGER:RegisterForEvent(
    ADDON_NAME .. "_Loaded",
    EVENT_ADD_ON_LOADED,
    function(_, addonName)
        if addonName ~= ADDON_NAME then return end
        EVENT_MANAGER:UnregisterForEvent(ADDON_NAME .. "_Loaded", EVENT_ADD_ON_LOADED)
        if WDH_Initialized then return end
        WDH_Initialized = true

        InitSaved()
        RegisterLootTracking()
        RegisterSlashCommands()
        WDH.Hud:Init()
        WDH.ZoneSets:Init()
        WDH.Menu:Init()
    end
)
