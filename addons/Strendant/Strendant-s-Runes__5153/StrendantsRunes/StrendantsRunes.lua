-- Strendant's Runes - profiles and presets, slash commands, start-up
-- (the other files: see Shared.lua)

local R = StrendantsRunes
local I = R.I
local Say, Lower, st = I.Say, I.Lower, I.st
local V, view, ctl = I.V, I.view, I.ctl
local compassTargets, quest, ActiveQuest = I.compassTargets, I.quest, I.ActiveQuest
local AskQuestPositions, OnQuestPosition = I.AskQuestPositions, I.OnQuestPosition
local JOG_SPEED, SPRINT_SPEED, mapCal = I.JOG_SPEED, I.SPRINT_SPEED, I.mapCal
local IsFood, ScanFood, OnBagSlot, Poll = I.IsFood, I.ScanFood, I.OnBagSlot, I.Poll
local OnHit, OnOwn, OnSelfEffect, OnStunned, OnSlotUsed, OnPlayerEffect = I.OnHit, I.OnOwn, I.OnSelfEffect, I.OnStunned, I.OnSlotUsed, I.OnPlayerEffect
local Update, CreateWorld = I.Update, I.CreateWorld

---------------------------------------------------------------------------
-- Profiles (per character, stored account-wide so they can be copied)
---------------------------------------------------------------------------

local function CharId() return tostring(GetCurrentCharacterId()) end

function R.UseProfile(p)
    R.Migrate(p)
    R.sv.chars[CharId()] = p
    R.P = p
    p.charName = GetUnitName("player")
    R.InvalidateCaches()
    I.ResetRT()
    R.selRing, R.selSlot = 1, 1
    if R.RefreshHud then R.RefreshHud() end
end

local function PresetChanged()
    R.InvalidateCaches()
    R.selRing, R.selSlot = 1, 1
    if R.RefreshSetup then R.RefreshSetup() end
    if R.RefreshHud then R.RefreshHud() end
end

function R.SwitchPreset(i)
    local P = R.P
    if not P.presets[i] or i == P.preset then return end
    P.presets[P.preset].rings = P.rings
    P.rings = P.presets[i].rings or { R.NewRing() }
    P.presets[i].rings = nil
    P.preset = i
    R.Migrate(P)
    PresetChanged()
    Say("Preset: " .. P.presets[i].name)
end

-- a new preset starts as a copy of the current one
function R.NewPreset()
    local P = R.P
    local n = #P.presets + 1
    P.presets[n] = { name = "Preset " .. n, btn = R.NewPresetButton(n), rings = R.Copy(P.rings) }
    R.SwitchPreset(n)
end

function R.DeletePreset()
    local P = R.P
    if #P.presets <= 1 then Say("The last preset cannot be deleted.") return end
    table.remove(P.presets, P.preset)
    local nxt = math.min(P.preset, #P.presets)
    P.rings = P.presets[nxt].rings or { R.NewRing() }
    P.presets[nxt].rings = nil
    P.preset = nxt
    PresetChanged()
end

function R.OtherCharacters()
    local out = {}
    for id, p in pairs(R.sv.chars) do
        if id ~= CharId() and type(p) == "table" then out[#out + 1] = { id = id, name = p.charName or id } end
    end
    table.sort(out, function(a, b) return a.name < b.name end)
    return out
end

function R.CopyFrom(id)
    local src = R.sv.chars[id]
    if src then
        local p = R.Copy(src)
        R.Migrate(p)
        R.UseProfile(p)
    end
end

---------------------------------------------------------------------------
-- Commands and start-up
---------------------------------------------------------------------------

local function Debug()
    local v = view
    Say(string.format("speed: forward %.1f m/s, sideways %.1f m/s (jog ~%.1f, sprint ~%.1f)",
        v.mvF or 0, v.mvL or 0, JOG_SPEED, SPRINT_SPEED))
    Say(string.format("performance: %s, visible sprites %d, sparks flying %d, idle %s, heading learned %s",
        R.P.perf or "balanced", V.vis, V.live, tostring(v.idle), tostring(V.cal)))
    Say(string.format("camera %.2f m, heading cam %.2f char %s, map %s%s%s, hand %d",
        v.camDist or -1, v.camH or 0, v.charH and string.format("%.2f", v.charH) or "?",
        v.map and (v.map.sw and "swap" or "xz") or "?", v.map and (v.map.a > 0 and "+" or "-") or "",
        v.map and (v.map.b > 0 and "+" or "-") or "", v.hand or 0))
    Say(string.format("y raw %s, y world %s, camera y %.2f, jump %.2f m",
        tostring(v.rawY), tostring(v.worldY), v.camY or 0, v.jump or 0))
    Say(string.format("combat %s, hidden %s, 3D axes %s", tostring(st.combat), tostring(st.hidden), tostring(V.axes)))
    -- the runes' size on screen (bold textures below the setting)
    local lo, hi, nb, nm = nil, nil, 0, 0
    for _, row in pairs(ctl) do
        for _, c in pairs(row) do
            if c.px and c.px < 9000 and ((c.sym and c.sym.vis_) or (c.bg and c.bg.vis_)) then
                lo, hi = math.min(lo or c.px, c.px), math.max(hi or c.px, c.px)
                if c.lod == 2 then nb = nb + 1 elseif c.lod == 1 then nm = nm + 1 end
            end
        end
    end
    local lim = R.P.boldBelow or 60
    Say(string.format("runes on screen %s px; middle below %d px (%d now), bold below %d px (%d now)",
        lo and string.format("%.0f-%.0f", lo, hi) or "-", math.floor(lim * 1.6 + 0.5), nm, lim, nb))
    local kinds = {}
    for _, tg in ipairs(compassTargets) do kinds[#kinds + 1] = tg.key end
    Say("compass targets: " .. (#kinds > 0 and table.concat(kinds, ", ") or "none") ..
        string.format("  (quest %s, objectives %d)", tostring(ActiveQuest()), #quest.list))
    Say(string.format("compass: map heading %s (cw %.1f / ccw %.1f)", mapCal.cw > mapCal.ccw and "clockwise" or "counter-clockwise", mapCal.cw, mapCal.ccw))
end

local function OnSlash(text)
    local cmd = Lower((text or ""):match("^%s*(%S*)") or "")
    if cmd == "" or cmd == "setup" then
        R.OpenSetup()
    elseif cmd == "buffs" then
        Say("Your buffs (name / id / minutes, food = counted as food):")
        for i = 1, GetNumBuffs("player") do
            local name, startT, endT, _, _, icon, _, _, _, _, id = GetUnitBuffInfo("player", i)
            local mins = ((endT or 0) - (startT or 0)) / 60
            Say(string.format("  %s / %s / %.0f min%s", tostring(name), tostring(id), mins,
                IsFood(Lower(name), icon, startT, endT) and "  = food" or ""))
        end
    elseif cmd == "effects" then
        -- every effect on you and what the effect rings make of it
        Say("Effects on you (name / status type / seconds / what the effect rings see):")
        for i = 1, GetNumBuffs("player") do
            local name, startT, endT, _, _, _, _, _, _, statusType = GetUnitBuffInfo("player", i)
            local p = R.ParseEffect(name)
            local dur = (endT or 0) - (startT or 0)
            local what = "-"
            if p then
                what = p.key .. (p.tier == 2 and " major" or (p.tier == 1 and " minor" or ""))
                if dur <= 0 then what = what .. " (no duration: never shown)" end
            end
            Say(string.format("  %s / %s / %.0f s / %s", tostring(name), tostring(statusType), dur, what))
        end
    elseif cmd == "debug" then
        Debug()
    elseif cmd == "preset" then
        local arg = (text or ""):match("^%s*%S+%s+(.-)%s*$") or ""
        local P = R.P
        local n = tonumber(arg)
        if not n then
            for i, pr in ipairs(P.presets) do if Lower(pr.name) == Lower(arg) then n = i end end
        end
        if n and P.presets[n] then R.SwitchPreset(n)
        else
            local names = {}
            for i, pr in ipairs(P.presets) do names[#names + 1] = i .. " " .. pr.name end
            Say("Presets: " .. table.concat(names, ", ") .. "   (/runes preset 2  or  /runes preset name)")
        end
    elseif cmd == "reset" then
        R.UseProfile(R.DefaultProfile())
        if R.RefreshSetup then R.RefreshSetup() end
        Say("Settings of this character reset.")
    else
        Say("/runes (setup), /runes preset N, /runes buffs, /runes debug, /runes reset")
    end
end

local function OnLoaded(_, addon)
    if addon ~= R.name then return end
    EVENT_MANAGER:UnregisterForEvent(R.name, EVENT_ADD_ON_LOADED)

    R.sv = ZO_SavedVars:NewAccountWide("StrendantsRunes_SV", 1, nil, { chars = {} })
    -- settings from the old name (Ring of Runes), if its saved file was renamed to StrendantsRunes.lua
    if next(R.sv.chars) == nil and type(RingOfRunes_SV) == "table" then
        for _, acc in pairs(RingOfRunes_SV.Default or {}) do
            for _, data in pairs(acc) do
                if type(data) == "table" and type(data.chars) == "table" then
                    for id, prof in pairs(data.chars) do R.sv.chars[id] = R.Copy(prof) end
                end
            end
        end
    end
    local p = R.sv.chars[CharId()]
    if type(p) ~= "table" or not p.rings then p = R.DefaultProfile() end
    R.Migrate(p)
    R.UseProfile(p)

    CreateWorld()
    if R.InitHud then R.InitHud() end
    -- the game was closed with the setup open: put the player's camera offset back
    if R.P.camRestore and R.RestoreCamera then R.RestoreCamera() end
    st.combat = IsUnitInCombat("player") and true or false
    Poll()

    local em = EVENT_MANAGER
    em:RegisterForEvent(R.name .. "Combat", EVENT_PLAYER_COMBAT_STATE, function(_, inCombat)
        st.combat = inCombat and true or false
    end)
    em:RegisterForEvent(R.name .. "Act", EVENT_PLAYER_ACTIVATED, function()
        st.combat = IsUnitInCombat("player") and true or false
        st.zoneAt = GetGameTimeMilliseconds()
        ScanFood()
    end)
    st.zoneAt = GetGameTimeMilliseconds()
    ScanFood()
    if EVENT_INVENTORY_SINGLE_SLOT_UPDATE then
        em:RegisterForEvent(R.name .. "Bag", EVENT_INVENTORY_SINGLE_SLOT_UPDATE, OnBagSlot)
        if REGISTER_FILTER_BAG_ID then em:AddFilterForEvent(R.name .. "Bag", EVENT_INVENTORY_SINGLE_SLOT_UPDATE, REGISTER_FILTER_BAG_ID, BAG_BACKPACK) end
    end
    -- 3.20: worn gear (Stormweaver's Cavort makes blocking cost magicka)
    I.CheckGear()
    if EVENT_INVENTORY_SINGLE_SLOT_UPDATE and BAG_WORN then
        em:RegisterForEvent(R.name .. "Worn", EVENT_INVENTORY_SINGLE_SLOT_UPDATE, function() I.CheckGear() end)
        if REGISTER_FILTER_BAG_ID then em:AddFilterForEvent(R.name .. "Worn", EVENT_INVENTORY_SINGLE_SLOT_UPDATE, REGISTER_FILTER_BAG_ID, BAG_WORN) end
    end
    for i, ev in ipairs({ EVENT_ACTION_SLOTS_ALL_HOTBARS_UPDATED, EVENT_ACTION_SLOT_UPDATED, EVENT_ACTIVE_WEAPON_PAIR_CHANGED }) do
        if ev then em:RegisterForEvent(R.name .. "Slots" .. i, ev, R.InvalidateSlots) end
    end
    if EVENT_QUEST_POSITION_REQUEST_COMPLETE then
        em:RegisterForEvent(R.name .. "QPos", EVENT_QUEST_POSITION_REQUEST_COMPLETE, OnQuestPosition)
    end
    local function Request() AskQuestPositions() end
    for i, ev in ipairs({ EVENT_QUEST_ADDED, EVENT_QUEST_REMOVED, EVENT_QUEST_ADVANCED, EVENT_QUEST_CONDITION_COUNTER_CHANGED,
                          EVENT_QUEST_COMPLETE, EVENT_ZONE_CHANGED, EVENT_PLAYER_ACTIVATED }) do
        if ev then em:RegisterForEvent(R.name .. "Q" .. i, ev, Request) end
    end
    if type(CALLBACK_MANAGER) == "table" then
        CALLBACK_MANAGER:RegisterCallback("OnWorldMapChanged", Request)
        CALLBACK_MANAGER:RegisterCallback("QuestTrackerAssistStateChanged", Request)
    end
    em:RegisterForEvent(R.name .. "Hit", EVENT_COMBAT_EVENT, OnHit)
    em:AddFilterForEvent(R.name .. "Hit", EVENT_COMBAT_EVENT,
        REGISTER_FILTER_TARGET_COMBAT_UNIT_TYPE, COMBAT_UNIT_TYPE_PLAYER, REGISTER_FILTER_IS_ERROR, false)
    em:RegisterForEvent(R.name .. "Own", EVENT_COMBAT_EVENT, OnOwn)
    em:AddFilterForEvent(R.name .. "Own", EVENT_COMBAT_EVENT,
        REGISTER_FILTER_SOURCE_COMBAT_UNIT_TYPE, COMBAT_UNIT_TYPE_PLAYER, REGISTER_FILTER_IS_ERROR, false)
    em:RegisterForEvent(R.name .. "Self", EVENT_EFFECT_CHANGED, OnSelfEffect)
    em:AddFilterForEvent(R.name .. "Self", EVENT_EFFECT_CHANGED, REGISTER_FILTER_UNIT_TAG, "player")
    if EVENT_PLAYER_STUNNED_STATE_CHANGED then
        em:RegisterForEvent(R.name .. "Stun", EVENT_PLAYER_STUNNED_STATE_CHANGED, OnStunned)
    end
    if EVENT_ACTION_SLOT_ABILITY_USED then
        em:RegisterForEvent(R.name .. "Used", EVENT_ACTION_SLOT_ABILITY_USED, OnSlotUsed)
    end
    em:RegisterForEvent(R.name .. "Eff", EVENT_EFFECT_CHANGED, OnPlayerEffect)
    em:AddFilterForEvent(R.name .. "Eff", EVENT_EFFECT_CHANGED, REGISTER_FILTER_SOURCE_COMBAT_UNIT_TYPE, COMBAT_UNIT_TYPE_PLAYER)
    em:RegisterForUpdate(R.name .. "Poll", 100, Poll)
    em:RegisterForUpdate(R.name .. "Frame", 0, function()
        -- (/hud perf measures with the game's script profiler: no timing of its own here)
        local ok, err = pcall(Update)
        if not ok then
            em:UnregisterForUpdate(R.name .. "Frame")
            Say("Drawing stopped after an error: " .. tostring(err))
        end
    end)

    SLASH_COMMANDS["/runes"] = OnSlash
    SLASH_COMMANDS["/strendantsrunes"] = OnSlash
end

EVENT_MANAGER:RegisterForEvent(R.name, EVENT_ADD_ON_LOADED, OnLoaded)
