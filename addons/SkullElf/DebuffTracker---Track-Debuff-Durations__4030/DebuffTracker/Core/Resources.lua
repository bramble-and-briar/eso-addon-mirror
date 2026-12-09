-- Unit resources (health / magicka / stamina / ultimate) and equipped gear sets.

local DT = DebuffTracker
local R = DT.Resources
local G = DT.Gear
local C = DT.Const

------------------------------------------------------------------------------
-- Ultimate spent (Master Architect's Slayer countdown). The Halls of Fabrication sets give
-- their buff for 1 s per 10 Ultimate SPENT, and no source we have names the buff's own ability ID on you
-- (Cooldowns' "JorvuldIds" 93120 & co. are its catalogue IDs, not the buff), so the countdown starts
-- from the spend itself: R.ultSpent = { at = time, amount = Ultimate spent }.
------------------------------------------------------------------------------

R.ultSpent = nil
R.ultGains = {}             -- { { time, gained }, ... } over the last 30 s

-- Ultimate gained per second over the last `window` seconds
function R.UltPerSecond(now, window)
    window = window or 10
    local sum = 0
    for _, g in ipairs(R.ultGains) do
        if now - g[1] <= window then sum = sum + g[2] end
    end
    return sum / window
end
local ULT_SPEND_MIN = 30      -- a cast (the cheapest ultimates cost more); smaller drops aren't a cast
function R.InitializeUltWatch()
    if not EVENT_POWER_UPDATE then return end
    local last
    local ns = "DebuffTracker5_UltSpend"
    EVENT_MANAGER:RegisterForEvent(ns, EVENT_POWER_UPDATE, function(_, unitTag, _, powerType, value)
        if powerType ~= POWERTYPE_ULTIMATE or (unitTag and unitTag ~= "player") then return end
        value = tonumber(value) or 0
        -- gains, for "Ultimate per second" (Stat tracker): measured, so every source counts (Hyperioxes' calculator
        -- adds them up from a list; here the game says what you actually got). Last 30 s kept.
        if last and value > last then
            local g, now = R.ultGains, DT.Util.Now()
            g[#g + 1] = { now, value - last }
            while g[1] and now - g[1][1] > 30 do table.remove(g, 1) end
        end
        if last and last - value >= ULT_SPEND_MIN then
            R.ultSpent = { at = DT.Util.Now(), amount = last - value }
            DT.Engine.RequestUpdate()
        end
        last = value
    end)
    -- only your ULTIMATE (as the game's own action bar does): unfiltered, every health / magicka / stamina
    -- change would reach us -- dozens a second in a fight
    EVENT_MANAGER:AddFilterForEvent(ns, EVENT_POWER_UPDATE, REGISTER_FILTER_POWER_TYPE, COMBAT_MECHANIC_FLAGS_ULTIMATE,
        REGISTER_FILTER_UNIT_TAG, "player")
end

------------------------------------------------------------------------------
-- Resources: read on demand (the engine evaluates ~10x per second; GetUnitPower is cheap)
------------------------------------------------------------------------------

function R.Tags(unit)
    if unit == "player" then return { "player" } end
    if unit == "target" then
        if DoesUnitExist("reticleover") then return { "reticleover" } end
        return {}
    end
    if unit == "boss" then return DT.Units.BossTags() end
    if unit == "group" then return DT.Units.GroupTags(true) end
    return {}
end

-- Shield, trauma and "can't be healed" (Ring of the Pale Order, the vampire toggle) on a unit's health. The game reports them as
-- attribute visuals on health (APIPatchNotesP34: EVENT_UNIT_ATTRIBUTE_VISUAL_ADDED / UPDATED / REMOVED;
-- GetAllUnitAttributeVisualizerEffectInfo(tag) = groups of six: visual, stat, attribute, power type, value, max) --
-- read the way LuiExtended's unit frames do (UnitAttributeVisuals/PowerShield.lua: ATTRIBUTE_VISUAL_POWER_SHIELDING,
-- ATTRIBUTE_VISUAL_TRAUMA, ATTRIBUTE_VISUAL_NO_HEALING on STAT_MITIGATION / ATTRIBUTE_HEALTH /
-- COMBAT_MECHANIC_FLAGS_HEALTH). Returns shield, trauma (amounts of health), whether healing is blocked and whether the
-- unit is invulnerable: ATTRIBUTE_VISUAL_UNWAVERING_POWER on its health, what the game's own bars show as the
-- "unwavering" overlay (esoui ingame/unitattributevisualizer/modules/unwavering.lua, same stat / attribute / power type).
function R.HealthVisuals(tag)
    local r = { GetAllUnitAttributeVisualizerEffectInfo(tag) }
    local shield, trauma, noHeal, invulnerable = 0, 0, false, false
    for i = 1, #r - 5, 6 do
        if r[i + 1] == STAT_MITIGATION and r[i + 2] == ATTRIBUTE_HEALTH and r[i + 3] == COMBAT_MECHANIC_FLAGS_HEALTH then
            local visual, value = r[i], tonumber(r[i + 4]) or 0
            if visual == ATTRIBUTE_VISUAL_POWER_SHIELDING then shield = shield + math.max(0, value)
            elseif visual == ATTRIBUTE_VISUAL_TRAUMA then trauma = trauma + math.max(0, value)
            elseif visual == ATTRIBUTE_VISUAL_NO_HEALING then noHeal = noHeal or value > 0
            elseif visual == ATTRIBUTE_VISUAL_UNWAVERING_POWER then invulnerable = invulnerable or value > 0 end
        end
    end
    return shield, trauma, noHeal, invulnerable
end

-- The changes are listened to only while a health bar shows them (Engine.Rebuild): an update right away instead of at
-- the next tick. Rare events (a shield going up or breaking), unfiltered by unit (any unit a tracker might show).
local visualWatch = false
local VISUAL_EVENTS = { EVENT_UNIT_ATTRIBUTE_VISUAL_ADDED, EVENT_UNIT_ATTRIBUTE_VISUAL_UPDATED, EVENT_UNIT_ATTRIBUTE_VISUAL_REMOVED }
function R.SetVisualWatch(on)
    on = on == true
    if on == visualWatch then return end
    visualWatch = on
    for i, ev in ipairs(VISUAL_EVENTS) do
        local ns = "DebuffTracker5_HealthVisual" .. i
        if on then
            EVENT_MANAGER:RegisterForEvent(ns, ev, function() DT.Engine.RequestUpdate() end)
        else
            EVENT_MANAGER:UnregisterForEvent(ns, ev)
        end
    end
end
function R.Read(tag, powerType)
    local current, max = GetUnitPower(tag, C.PowerConstant(powerType))
    current, max = current or 0, max or 0
    local pct = max > 0 and (current / max * 100) or 0
    return current, max, pct
end

------------------------------------------------------------------------------
-- Gear: pieces equipped per set id (for the "set equipped" load condition)
------------------------------------------------------------------------------

G.counts = {}
G.countsAll = {}    -- including the other weapon bar
G.max = {}          -- [setId] = pieces for the full bonus (sets you're wearing)
G.names = {}        -- [setId] = set name in the game's language
G.icons = {}        -- [setId] = icon of a worn piece of the set (armour first, then weapons, jewelry last)

-- Which worn piece stands for a set: the game has no set icon, so a piece's icon is used. Armour and
-- weapons look like the set (dropped sets have their own style); jewelry icons are the same for every
-- set, so they're only used when nothing else of the set is worn.
local ICON_SLOT_PRIORITY = {}
for i, slot in ipairs({
    EQUIP_SLOT_HEAD, EQUIP_SLOT_SHOULDERS, EQUIP_SLOT_CHEST, EQUIP_SLOT_HAND, EQUIP_SLOT_WAIST, EQUIP_SLOT_LEGS,
    EQUIP_SLOT_FEET, EQUIP_SLOT_MAIN_HAND, EQUIP_SLOT_OFF_HAND, EQUIP_SLOT_BACKUP_MAIN, EQUIP_SLOT_BACKUP_OFF,
    EQUIP_SLOT_NECK, EQUIP_SLOT_RING1, EQUIP_SLOT_RING2,
}) do ICON_SLOT_PRIORITY[slot] = i end
G.version = 0       -- bumped on every refresh

local function SetOf(link)
    local hasSet, _, _, _, _, setId = GetItemLinkSetInfo(link, true)
    if hasSet then return setId end
end

function G.Refresh()
    local counts, maxes, names, icons, iconRank = {}, {}, {}, {}, {}
    for slot = 0, GetBagSize(BAG_WORN) - 1 do
        local link = GetItemLink(BAG_WORN, slot)
        if link and link ~= "" then
            local hasSet, setName, _, numEquipped, maxEquipped, setId, numPerfected = GetItemLinkSetInfo(link, true)
            if hasSet and setId then
                local n = (numEquipped or 0) + (numPerfected or 0)
                if n > (counts[setId] or 0) then counts[setId] = n end
                if (maxEquipped or 0) > (maxes[setId] or 0) then maxes[setId] = maxEquipped end
                if setName and setName ~= "" then names[setId] = DT.Util.CleanName(setName) end
                local rank = ICON_SLOT_PRIORITY[slot] or 99
                if rank < (iconRank[setId] or 100) then
                    local icon = GetItemLinkIcon(link)
                    if icon and icon ~= "" then icons[setId], iconRank[setId] = icon, rank end
                end
            end
        end
    end
    G.counts, G.max, G.names, G.icons = counts, maxes, names, icons
    G.version = G.version + 1
    -- the game counts only the active bar's weapons; add the other bar's (a 2-hander counts twice)
    local all = {}
    for k, v in pairs(counts) do all[k] = v end
    local back = { EQUIP_SLOT_BACKUP_MAIN, EQUIP_SLOT_BACKUP_OFF }
    if GetActiveWeaponPairInfo() == ACTIVE_WEAPON_PAIR_BACKUP then
        back = { EQUIP_SLOT_MAIN_HAND, EQUIP_SLOT_OFF_HAND }
    end
    for _, slot in ipairs(back) do
        local link = GetItemLink(BAG_WORN, slot)
        local setId = link and link ~= "" and SetOf(link)
        if setId then
            local twoHanded = GetItemLinkEquipType(link) == EQUIP_TYPE_TWO_HAND
            all[setId] = (all[setId] or 0) + (twoHanded and 2 or 1)
        end
    end
    G.countsAll = all
    DT.Engine.StandingChanged()
end

-- the full bonus is on (both bars counted: the other bar's set is still "worn" for swapping)
function G.IsFull(setId)
    local max = G.max[setId]
    return max ~= nil and max > 0 and G.Pieces(setId, true) >= max
end

function G.Pieces(setId, includeOtherBar)
    if includeOtherBar then return G.countsAll[setId] or G.counts[setId] or 0 end
    return G.counts[setId] or 0
end

local refreshQueued = false
function G.Initialize()
    local function Queue()
        if refreshQueued then return end
        refreshQueued = true
        zo_callLater(function()
            refreshQueued = false
            G.Refresh()
            DT.Procs.OnLoadoutChanged()
            DT.Engine.RequestRebuildLoad()
        end, 200)
    end
    EVENT_MANAGER:RegisterForEvent("DebuffTracker5_Gear", EVENT_INVENTORY_SINGLE_SLOT_UPDATE, Queue)
    EVENT_MANAGER:AddFilterForEvent("DebuffTracker5_Gear", EVENT_INVENTORY_SINGLE_SLOT_UPDATE, REGISTER_FILTER_BAG_ID, BAG_WORN)
    EVENT_MANAGER:RegisterForEvent("DebuffTracker5_GearSwap", EVENT_ACTIVE_WEAPON_PAIR_CHANGED, Queue)
    -- armory loads swap everything at once
    EVENT_MANAGER:RegisterForEvent("DebuffTracker5_GearArmory", EVENT_ARMORY_BUILD_RESTORE_RESPONSE, Queue)
    G.Refresh()
end
