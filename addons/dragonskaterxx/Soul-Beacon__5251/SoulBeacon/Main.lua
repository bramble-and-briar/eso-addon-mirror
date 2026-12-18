--[[
  Switching things on and off. Nothing runs unless the set is worn; the crosshair is only followed in combat.
]]
local SB = SoulBeacon
local EM = EVENT_MANAGER
local NS = SB.name
local S, T = SB.Soul, SB.Tracker
local COMBAT, EFFECT = EVENT_COMBAT_EVENT, EVENT_EFFECT_CHANGED
local LOOK_EVERY, PRUNE_EVERY = 33, 3000 -- milliseconds

-- only while the set is worn: name, event, handler, filter
local EVENTS = {
    { "_Soul", COMBAT, S.OnSoul, REGISTER_FILTER_ABILITY_ID, SB.SOUL_ID },
    { "_Buff", EFFECT, S.OnBuff, REGISTER_FILTER_ABILITY_ID, SB.BUFF_ID, REGISTER_FILTER_UNIT_TAG, "player" },
    { "_Died", COMBAT, S.OnDeath, REGISTER_FILTER_COMBAT_RESULT, ACTION_RESULT_DIED },
    { "_DiedXP", COMBAT, S.OnDeath, REGISTER_FILTER_COMBAT_RESULT, ACTION_RESULT_DIED_XP },
    { "_Killed", COMBAT, S.OnDeath, REGISTER_FILTER_COMBAT_RESULT, ACTION_RESULT_KILLING_BLOW },
    { "_Hit", COMBAT, S.OnMyHit, REGISTER_FILTER_SOURCE_COMBAT_UNIT_TYPE, COMBAT_UNIT_TYPE_PLAYER },
    { "_Mine", EFFECT, S.OnMyEffect, REGISTER_FILTER_SOURCE_COMBAT_UNIT_TYPE, COMBAT_UNIT_TYPE_PLAYER },
    { "_Target", EFFECT, function(_, _, _, _, _, _, _, _, _, _, _, _, _, unitName, unitId) T.OnTargetEffect(unitName, unitId) end,
        REGISTER_FILTER_UNIT_TAG, "reticleover" },
    { "_Reticle", EVENT_RETICLE_TARGET_CHANGED, T.ReticleChanged },
}

local listening, looking = false, false

local function SetListening(on)
    if on == listening then return end
    listening = on
    for _, e in ipairs(EVENTS) do
        local name, event = NS .. e[1], e[2]
        if on then
            EM:RegisterForEvent(name, event, e[3])
            if e[4] then EM:AddFilterForEvent(name, event, unpack(e, 4)) end
        else EM:UnregisterForEvent(name, event) end
    end
    if on then EM:RegisterForUpdate(NS .. "_Prune", PRUNE_EVERY, T.Prune)
    else
        EM:UnregisterForUpdate(NS .. "_Prune")
        S.Cancel() -- (nobody would notice its end)
        T.Clear()
    end
end

local function SetLooking(on)
    if on == looking then return end
    looking = on
    if on then EM:RegisterForUpdate(NS .. "_Look", LOOK_EVERY, T.Look) else EM:UnregisterForUpdate(NS .. "_Look") end
end

function SB.Refresh()
    local live = SB.Display.live
    local on = SB.sv.enabled and (SB.wearing or live) or false
    SetListening(on)
    -- after the last kill a soul can still lie there: keep looking while there is one
    SetLooking(on and (live or S.active ~= nil or IsUnitInCombat("player")))
end

-- pieces worn, both weapon bars counted
local function Pieces()
    local n = 0
    for slot = 0, GetBagSize(BAG_WORN) - 1 do
        local link = GetItemLink(BAG_WORN, slot)
        if link ~= "" then
            local hasSet, _, _, _, _, setId = GetItemLinkSetInfo(link, false)
            if hasSet and SB.SETS[setId] then n = n + 1 end
        end
    end
    return n
end

-- (three: five pieces can have two of them on the other bar)
local function CheckGear()
    SB.wearing = Pieces() >= 3
    SB.Refresh()
end

--------------------------------------------------------------------------------
-- /soul
--------------------------------------------------------------------------------
local function Stats()
    local st, recent = SB.sv.stats, SB.sv.recent
    if st.souls == 0 then SB.Print("no souls yet.") return end
    SB.Print("%d souls: %d picked up, %d missed (%.0f%%).", st.souls, st.picked, st.missed, 100 * st.missed / st.souls)
    if #recent == 0 then return end
    local known, dists = 0, {}
    for _, e in ipairs(recent) do
        if e.off <= S.SURE then
            known = known + 1
            dists[#dists + 1] = e.dist
        end
    end
    SB.Print("the last %d: place known for %d, guessed for %d.", #recent, known, #recent - known)
    if #dists > 0 then
        table.sort(dists)
        SB.Print("known places: you picked the soul up %.1f m from the beacon in the middle case, 9 out of 10 within %.1f m. (The soul reaches 2-3 m itself.)",
            dists[math.ceil(#dists * 0.5)], dists[math.ceil(#dists * 0.9)])
    end
end

local COMMANDS = {
    test = function() S.Test(false) end,
    guess = function() S.Test(true) end,
    look = function()
        SB.sv.style = SB.sv.style == "minimal" and "hologram" or "minimal"
        SB.Print("look: %s.", SB.sv.style)
        if not S.active and not IsUnitInCombat("player") then S.Test(false) end -- show it
    end,
    arrow = function()
        SB.sv.pointer = not SB.sv.pointer
        SB.Print("big arrow over the beacon: %s.", SB.sv.pointer and "on" or "off")
    end,
    live = function()
        SB.Display.live = not SB.Display.live
        SB.Refresh()
        if SB.Display.live then SB.Display.Run() end
        SB.Print(SB.Display.live and "live: the beacon shows where the enemy under your crosshair should be. Walk to it to check. /soul live again to stop." or "live: off.")
    end,
    stats = Stats,
    reset = function()
        SB.sv.stats, SB.sv.recent = { souls = 0, picked = 0, missed = 0 }, {}
        SB.Print("statistics cleared.")
    end,
}

local function Help()
    SB.Print("version %s. Sul-Xan pieces worn: %d, so it is %s.", SB.version, Pieces(),
        not SB.sv.enabled and "off (settings)" or SB.wearing and "on" or "asleep (needs 3)")
    d("  /soul test - a beacon 8 m ahead      /soul guess - how a guessed place looks")
    d("  /soul look - changes between minimal (a thin line and a circle) and hologram")
    d("  /soul arrow - the big arrow over the beacon on or off")
    d("  /soul live - shows the place of the enemy under your crosshair, to check it")
    d("  /soul stats - souls picked up and missed, and how good the places were      /soul reset - clear that")
end

--------------------------------------------------------------------------------
-- start
--------------------------------------------------------------------------------
EM:RegisterForEvent(NS, EVENT_ADD_ON_LOADED, function(_, addon)
    if addon ~= SB.name then return end
    EM:UnregisterForEvent(NS, EVENT_ADD_ON_LOADED)
    SB.sv = ZO_SavedVars:NewAccountWide("SoulBeacon_SV", 1, nil, SB.DEFAULTS)
    -- left over from test versions
    for _, key in ipairs({ "log", "probe", "compass", "mark", "markGroup", "sound", "look", "icon", "panel", "panelX", "panelY" }) do SB.sv[key] = nil end
    SB.Display.Init()
    SB.InitSettings()
    SLASH_COMMANDS["/soul"] = function(text) (COMMANDS[string.lower(string.match(text, "%S+") or "")] or Help)() end

    EM:RegisterForEvent(NS, EVENT_PLAYER_ACTIVATED, function()
        SB.Display.Rebuild()
        T.Clear()
        S.Cancel()
        CheckGear()
    end)
    EM:RegisterForEvent(NS, EVENT_PLAYER_COMBAT_STATE, SB.Refresh)
    local pending = false
    EM:RegisterForEvent(NS, EVENT_INVENTORY_SINGLE_SLOT_UPDATE, function(_, _, _, _, _, reason)
        -- (wear and weapon charges come all the time in a fight)
        if pending or reason == INVENTORY_UPDATE_REASON_DURABILITY_CHANGE or reason == INVENTORY_UPDATE_REASON_ITEM_CHARGE then return end
        pending = true
        zo_callLater(function() pending = false; CheckGear() end, 500)
    end)
    EM:AddFilterForEvent(NS, EVENT_INVENTORY_SINGLE_SLOT_UPDATE, REGISTER_FILTER_BAG_ID, BAG_WORN)
end)
