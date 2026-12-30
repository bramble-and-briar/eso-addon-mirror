-- Pixel Set Tracker: group set buffs first, with your own sets in a small box beside them.
local P = PixelSetTracker
local EM = EVENT_MANAGER
local NAME = "PixelSetTracker"

P.defaults = {
    x = 420, y = 260, locked = false,
    pve = true, pvp = true, combatOnly = false,
    idle = "--", names = "account", linger = 60,
    size = 100, columns = 2, maxLines = 12, width = 250,
    solo = true, soloX = 420, soloY = 120, soloSize = 100, soloColumns = 2, soloWidth = 220, fullOnly = true,
    textSize = 14, barHeight = 9, gap = 10,
    smooth = true, motion = "left", effect = "shine", speed = 100, tip = false, blend = false,
    colorMode = "one", nameMatch = true, theme = "purple", setColors = {},
    showIcon = true, showCorners = true, showDivider = true, showBar = true, showOutline = true,
    cSet = { 0.74, 0.52, 0.86, 1 }, cName = { 0.86, 0.86, 0.86, 1 },
    cCount = { 0.38, 0.80, 0.22, 1 }, cTime = { 0.86, 0.68, 0.30, 1 },
    cBar = { 0.62, 0.22, 0.90, 1 }, cBar2 = { 0.95, 0.45, 0.85, 1 }, cSolo = { 0.62, 0.22, 0.90, 1 },
    cCool = { 0.62, 0.62, 0.72, 1 }, cLine = { 0.50, 0.10, 0.78, 1 }, cCorner = { 0.62, 0.22, 0.90, 1 },
    cTrack = { 0, 0, 0, 0.35 }, cBack = { 0, 0, 0, 0.45 },
}
P.charDefaults = { watch = {} }

P.sets = {}      -- ordered list of sets to draw
P.units = {}     -- ordered list of { tag, name }; the player is first
P.state = {}     -- state[setId][unitTag] = { fx = { [abilityId] = {s,e,n,perm} }, cd = {s,e} }
P.preview = false
P.found = {}     -- group sets seen lately: found[setId] = last time somebody had it

local lookup = {}       -- abilityId -> setId, for the sets being tracked
local registered = {}   -- event namespaces in use
local passive = {}      -- effects that only mean "the set is worn"
local seen = {}         -- ability ids already checked by name
local quietUntil = 0    -- bar swaps, gear changes and zoning re-apply passives; these are not procs
local listening = false
local nameSets = {}     -- sets with no known ids, matched by effect name
local RebuildSoon

local function Now() return GetFrameTimeSeconds() end
P.Now = Now

local function Quiet(seconds)
    quietUntil = math.max(quietUntil, Now() + seconds)
end

local function Clean(name)
    name = zo_strlower(zo_strformat("<<1>>", name or ""))
    return (name:gsub("^perfected ", ""))
end

------------------------------------------------------------------ worn sets
local BODY = {
    EQUIP_SLOT_HEAD, EQUIP_SLOT_SHOULDERS, EQUIP_SLOT_CHEST, EQUIP_SLOT_HAND, EQUIP_SLOT_WAIST,
    EQUIP_SLOT_LEGS, EQUIP_SLOT_FEET, EQUIP_SLOT_NECK, EQUIP_SLOT_RING1, EQUIP_SLOT_RING2,
}
local FRONT = { EQUIP_SLOT_MAIN_HAND, EQUIP_SLOT_OFF_HAND }
local BACK = { EQUIP_SLOT_BACKUP_MAIN, EQUIP_SLOT_BACKUP_OFF }

-- "once every 8 seconds" from the set's own tooltip, so balance changes are picked up.
local function CooldownFromText(link, numBonuses)
    local found
    for i = 1, numBonuses do
        local _, text = GetItemLinkSetBonusInfo(link, false, i)
        text = zo_strlower((text or ""):gsub("|c%x%x%x%x%x%x", ""):gsub("|r", ""))
        local s = text:match("once every (%d+%.?%d*) second") or text:match("cooldown of (%d+%.?%d*) second")
            or text:match("(%d+%.?%d*) second cooldown")
        found = tonumber(s) or found
    end
    return found
end

-- Every set title gets an icon: a piece of the set, else its buff, else a plain armour icon.
local PLAIN_ICON = "/esoui/art/icons/ability_armor_013.dds"
local buffIcons = {}    -- setId -> icon of the buff, noted when somebody gets it

local function Usable(icon)
    return icon and icon ~= "" and not icon:find("icon_missing", 1, true) and icon or nil
end

local function IconFor(id, icon)
    icon = Usable(icon) or buffIcons[id]
    if icon then return icon end
    for _, abilityId in ipairs(P.setAbilities[id] or {}) do
        icon = Usable(GetAbilityIcon(abilityId))
        if icon then return icon end
    end
    return PLAIN_ICON
end

local function ReadWorn()
    local worn, order = {}, {}
    local function Add(slots, field)
        for _, slot in ipairs(slots) do
            local link = GetItemLink(BAG_WORN, slot, LINK_STYLE_DEFAULT)
            if link and link ~= "" then
                local has, name, numBonuses, _, maxEquipped, setId = GetItemLinkSetInfo(link, false)
                if has then
                    local base = GetItemSetUnperfectedSetId(setId)
                    local id = (base and base > 0) and base or setId
                    local w = worn[id]
                    if not w then
                        w = { id = id, name = zo_strformat("<<1>>", name), max = maxEquipped, body = 0, front = 0, back = 0,
                              icon = IconFor(id, GetItemLinkIcon(link)), cooldown = CooldownFromText(link, numBonuses), worn = true }
                        worn[id] = w
                        order[#order + 1] = w
                    end
                    local two = GetItemLinkEquipType(link) == EQUIP_TYPE_TWO_HAND
                    w[field] = w[field] + (two and 2 or 1)
                end
            end
        end
    end
    Add(BODY, "body")
    Add(FRONT, "front")
    Add(BACK, "back")
    for _, w in ipairs(order) do
        w.pieces = math.min(w.max, w.body + math.max(w.front, w.back))
    end
    return worn, order
end

local function WatchedSet(id)
    local name = GetItemSetName(id)
    if not name or name == "" then return end
    local icon
    local piece = GetItemSetCollectionPieceInfo(id, 1)
    if piece and piece > 0 then
        icon = GetItemLinkIcon(GetItemSetCollectionPieceItemLink(piece, LINK_STYLE_DEFAULT, ITEM_TRAIT_TYPE_NONE))
    end
    return { id = id, name = zo_strformat("<<1>>", name), icon = IconFor(id, icon), max = 0, pieces = 0, worn = false }
end

------------------------------------------------------------------ state
function P.StateFor(setId, tag, create)
    local s = P.state[setId]
    if not s then
        if not create then return end
        s = {}
        P.state[setId] = s
    end
    local u = s[tag]
    if not u and create then
        u = { fx = {} }
        s[tag] = u
    end
    return u
end

-- Best thing to show on one line: "on" (start, finish, stacks), "aura", "cd" (start, finish) or nil.
function P.Best(setId, tag, now)
    local u = P.StateFor(setId, tag)
    if not u then return end
    local best
    for id, fx in pairs(u.fx) do
        if fx.perm then
            return "aura", 0, 0, fx.n
        elseif fx.e <= now then
            u.fx[id] = nil
        elseif not best or fx.e > best.e then
            best = fx
        end
    end
    if best then return "on", best.s, best.e, best.n end
    if u.cd and u.cd.e > now then return "cd", u.cd.s, u.cd.e, 0 end
end

local function SetById(id)
    for _, s in ipairs(P.sets) do
        if s.id == id then return s end
    end
end

local function StartCooldown(set, abilityId)
    local length = set.cooldown
    if not length then
        local ms = GetAbilityCooldown(abilityId, "player")
        length = ms and ms >= 1000 and ms / 1000
    end
    if not length or length < 1 then return end
    local u = P.StateFor(set.id, "player", true)
    local now = Now()
    if not u.cd or u.cd.e <= now then
        u.cd = { s = now, e = now + length }
    end
end

------------------------------------------------------------------ events
local IGNORE = {}
for _, key in ipairs({ "ACTION_RESULT_EFFECT_FADED", "ACTION_RESULT_DOT_TICK", "ACTION_RESULT_DOT_TICK_CRITICAL",
    "ACTION_RESULT_HOT_TICK", "ACTION_RESULT_HOT_TICK_CRITICAL" }) do
    if _G[key] then IGNORE[_G[key]] = true end
end

local function OnCombat(_, result, isError, _, _, _, _, _, _, _, hitValue, _, _, _, _, _, abilityId)
    local setId = lookup[abilityId]
    if not setId or isError or IGNORE[result] or passive[abilityId] then return end
    if result == ACTION_RESULT_EFFECT_GAINED and Now() < quietUntil then return end
    local set = SetById(setId)
    if not set or not set.worn then return end
    if result == ACTION_RESULT_EFFECT_GAINED_DURATION and hitValue >= 500 and hitValue <= 120000 then
        local now = Now()
        P.StateFor(setId, "player", true).fx["cast" .. abilityId] = { s = now, e = now + hitValue / 1000, n = 0 }
    end
    StartCooldown(set, abilityId)
    P.Wake()
end

local function Track(abilityId, setId)
    lookup[abilityId] = setId
    local ns = NAME .. "_A" .. abilityId
    if registered[ns] then return end
    registered[ns] = true
    EM:RegisterForEvent(ns, EVENT_COMBAT_EVENT, OnCombat)
    EM:AddFilterForEvent(ns, EVENT_COMBAT_EVENT, REGISTER_FILTER_ABILITY_ID, abilityId,
        REGISTER_FILTER_SOURCE_COMBAT_UNIT_TYPE, COMBAT_UNIT_TYPE_PLAYER, REGISTER_FILTER_IS_ERROR, false)
end

-- Sets missing from SetData.lua are recognised when an effect carries the set's name.
local function MatchByName(abilityId, abilityName)
    if seen[abilityId] or not abilityName or abilityName == "" then return end
    seen[abilityId] = true
    local a = Clean(abilityName)
    if #a < 5 then return end
    for _, set in ipairs(nameSets) do
        local b = set.clean
        if a == b or (#b >= 5 and a:find(b, 1, true)) or (#a >= 8 and b:find(a, 1, true)) then
            if set.worn then Track(abilityId, set.id) else lookup[abilityId] = set.id end
            return set.id
        end
    end
end

local function OnAnyCombat(event, result, isError, abilityName, ...)
    local abilityId = select(13, ...)
    if not lookup[abilityId] and MatchByName(abilityId, abilityName) then
        OnCombat(event, result, isError, abilityName, ...)
    end
end

local function ApplyEffect(tag, abilityId, name, s, e, stacks)
    local setId = lookup[abilityId] or MatchByName(abilityId, name)
    if not setId then return end
    if not buffIcons[setId] then
        buffIcons[setId] = Usable(GetAbilityIcon(abilityId))
        local set = SetById(setId)
        if set and set.icon == PLAIN_ICON and buffIcons[setId] then
            set.icon = buffIcons[setId]
            P.Layout()
        end
    end
    local perm = not (e > s)
    if perm and not (P.auras[abilityId] or P.auraSets[setId]) then
        -- No timer: this is the set's "worn" passive, never a proc.
        passive[abilityId] = true
        return
    end
    if P.cooldownEffects[abilityId] then
        P.StateFor(setId, tag, true).cd = { s = s, e = e }
        return true
    end
    P.StateFor(setId, tag, true).fx[abilityId] = { s = s, e = e, n = stacks or 0, perm = perm }
    if P.groupSets[setId] then
        P.found[setId] = Now()
        if not SetById(setId) then RebuildSoon() end
    end
    return true
end

local function OnEffect(_, change, _, name, tag, s, e, stacks, _, _, _, _, _, _, _, abilityId)
    if tag ~= "player" and AreUnitsEqual(tag, "player") then return end
    if change == EFFECT_RESULT_FADED then
        local setId = lookup[abilityId]
        local u = setId and P.StateFor(setId, tag)
        if not u then return end
        u.fx[abilityId] = nil
        u.fx["cast" .. abilityId] = nil
        P.Wake()
    elseif ApplyEffect(tag, abilityId, name, s, e, stacks) then
        P.Wake()
    end
end

local function ScanBuffs()
    for _, unit in ipairs(P.units) do
        for i = 1, GetNumBuffs(unit.tag) do
            local name, s, e, _, stacks, _, _, _, _, _, abilityId = GetUnitBuffInfo(unit.tag, i)
            ApplyEffect(unit.tag, abilityId, name, s, e, stacks)
        end
    end
end

------------------------------------------------------------------ rebuild
local function UnitName(tag)
    local name
    if P.sv.names == "account" then name = GetUnitDisplayName(tag) end
    if not name or name == "" then name = zo_strformat("<<1>>", GetUnitName(tag)) end
    return name
end

local function ReadGroup()
    P.units = { { tag = "player", name = UnitName("player") } }
    for i = 1, GetGroupSize() do
        local tag = GetGroupUnitTagByIndex(i)
        if tag and IsUnitPlayer(tag) and not AreUnitsEqual(tag, "player") then
            P.units[#P.units + 1] = { tag = tag, name = UnitName(tag) }
        end
    end
end

function P.WatchMode(id) return P.char.watch[id] or "auto" end

function P.Rebuild()
    for ns in pairs(registered) do EM:UnregisterForEvent(ns, EVENT_COMBAT_EVENT) end
    registered, lookup, seen, nameSets, P.sets = {}, {}, {}, {}, {}
    local worn, order = ReadWorn()
    local unknown = false

    local function Learn(set)
        local ids = P.setAbilities[set.id]
        if ids then
            for _, id in ipairs(ids) do
                if set.worn then Track(id, set.id) else lookup[id] = set.id end
            end
        else
            set.clean = Clean(set.name)
            nameSets[#nameSets + 1] = set
            unknown = unknown or set.worn
        end
    end

    -- Group sets: always, when worn, or as soon as anybody has the buff.
    for _, id in ipairs(P.watchList) do
        local mode = P.WatchMode(id)
        if mode ~= "never" then
            local full = worn[id] and worn[id].pieces >= worn[id].max
            local set = worn[id] or WatchedSet(id)
            if set then
                set.group = true
                Learn(set)
                if mode == "always" or full or P.found[id] then P.sets[#P.sets + 1] = set end
            end
        end
    end
    -- Your own sets.
    if P.sv.solo then
        for _, set in ipairs(order) do
            if not P.groupSets[set.id] and (not P.sv.fullOnly or set.pieces >= set.max) then
                Learn(set)
                P.sets[#P.sets + 1] = set
            end
        end
    end
    if unknown ~= listening then
        listening = unknown
        local ns = NAME .. "_Names"
        if unknown then
            EM:RegisterForEvent(ns, EVENT_COMBAT_EVENT, OnAnyCombat)
            EM:AddFilterForEvent(ns, EVENT_COMBAT_EVENT, REGISTER_FILTER_SOURCE_COMBAT_UNIT_TYPE, COMBAT_UNIT_TYPE_PLAYER,
                REGISTER_FILTER_IS_ERROR, false)
        else
            EM:UnregisterForEvent(ns, EVENT_COMBAT_EVENT)
        end
    end

    ReadGroup()
    -- Group tags get reused when people leave, so only your own timers are kept.
    for _, s in pairs(P.state) do
        for tag in pairs(s) do
            if tag ~= "player" then s[tag] = nil end
        end
    end
    ScanBuffs()
    P.Layout()
end

-- Many events can arrive together (outfit swaps, group forming); do the work once.
function RebuildSoon()
    EM:UnregisterForUpdate(NAME .. "_Soon")
    EM:RegisterForUpdate(NAME .. "_Soon", 250, function()
        EM:UnregisterForUpdate(NAME .. "_Soon")
        P.Rebuild()
    end)
end

-- A group set nobody has had for a while leaves the screen again.
local function DropQuietSets()
    local now, changed = Now(), false
    for id, last in pairs(P.found) do
        local up = false
        for _, unit in ipairs(P.units) do
            local kind = P.Best(id, unit.tag, now)
            if kind == "on" or kind == "aura" then up = true end
        end
        if up then
            P.found[id] = now
        elseif now - last >= P.sv.linger then
            P.found[id] = nil
            changed = true
        end
    end
    if changed then RebuildSoon() end
end

------------------------------------------------------------------ start
local function OnLoaded(_, addon)
    if addon ~= NAME then return end
    EM:UnregisterForEvent(NAME, EVENT_ADD_ON_LOADED)
    P.sv = ZO_SavedVars:NewAccountWide("PixelSetTrackerSV", 2, "look", P.defaults)
    P.char = ZO_SavedVars:NewCharacterIdSettings("PixelSetTrackerSV", 2, "character", P.charDefaults)
    P.CreateView()
    P.CreateSettings()

    EM:RegisterForEvent(NAME, EVENT_PLAYER_ACTIVATED, function() Quiet(3) RebuildSoon() end)
    EM:RegisterForEvent(NAME, EVENT_INVENTORY_SINGLE_SLOT_UPDATE, function() Quiet(1.5) RebuildSoon() end)
    EM:AddFilterForEvent(NAME, EVENT_INVENTORY_SINGLE_SLOT_UPDATE, REGISTER_FILTER_BAG_ID, BAG_WORN,
        REGISTER_FILTER_INVENTORY_UPDATE_REASON, INVENTORY_UPDATE_REASON_DEFAULT)
    EM:RegisterForEvent(NAME, EVENT_ACTIVE_WEAPON_PAIR_CHANGED, function() Quiet(0.8) end)
    EM:RegisterForEvent(NAME, EVENT_PLAYER_ALIVE, function() Quiet(1.5) end)
    EM:RegisterForEvent(NAME, EVENT_PLAYER_COMBAT_STATE, function() P.UpdateVisible() end)
    for _, event in ipairs({ EVENT_GROUP_MEMBER_JOINED, EVENT_GROUP_MEMBER_LEFT, EVENT_GROUP_UPDATE,
        EVENT_GROUP_MEMBER_CONNECTED_STATUS }) do
        EM:RegisterForEvent(NAME, event, RebuildSoon)
    end
    EM:RegisterForEvent(NAME .. "_Me", EVENT_EFFECT_CHANGED, OnEffect)
    EM:AddFilterForEvent(NAME .. "_Me", EVENT_EFFECT_CHANGED, REGISTER_FILTER_UNIT_TAG, "player")
    EM:RegisterForEvent(NAME .. "_Group", EVENT_EFFECT_CHANGED, OnEffect)
    EM:AddFilterForEvent(NAME .. "_Group", EVENT_EFFECT_CHANGED, REGISTER_FILTER_UNIT_TAG_PREFIX, "group")

    EM:RegisterForUpdate(NAME .. "_Quiet", 5000, DropQuietSets)

    SLASH_COMMANDS["/pst"] = function(arg)
        if arg == "lock" then
            P.sv.locked = not P.sv.locked
            P.Layout()
        elseif arg == "place" then
            P.StartPlacing()
        elseif arg == "solo" then
            P.sv.solo = not P.sv.solo
            P.Rebuild()
        else
            P.SetPreview(not P.preview)
        end
    end
end
EM:RegisterForEvent(NAME, EVENT_ADD_ON_LOADED, OnLoaded)
