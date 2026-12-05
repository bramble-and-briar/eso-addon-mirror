-- Strendant's Runes - profiles and presets, slash commands, start-up
-- (the other files: see Shared.lua)

local R = StrendantsRunes
local I = R.I
local Say, Lower, st = I.Say, I.Lower, I.st
local V, view, ctl = I.V, I.view, I.ctl
local compassTargets, quest, ActiveQuest = I.compassTargets, I.quest, I.ActiveQuest
local JOG_SPEED, SPRINT_SPEED, mapCal = I.JOG_SPEED, I.SPRINT_SPEED, I.mapCal
local IsFood, ScanFood, Poll = I.IsFood, I.ScanFood, I.Poll
local CreateWorld = I.CreateWorld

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
    R.RefreshHud()
end

local function PresetChanged()
    R.InvalidateCaches()
    R.selRing, R.selSlot = 1, 1
    R.RefreshSetup()
    R.RefreshHud()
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
    Say(string.format("combat %s, hidden %s, drawing %s", tostring(st.combat), tostring(st.hidden), I.Awake() and "on" or "asleep"))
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
        Say("Your buffs (name / id / minutes / icon, food = counted as food):")
        for i = 1, GetNumBuffs("player") do
            local name, startT, endT, _, _, icon, _, _, _, _, id = GetUnitBuffInfo("player", i)
            local mins = (endT - startT) / 60
            Say(string.format("  %s / %s / %.0f min / %s%s", name, tostring(id), mins, icon,
                IsFood(Lower(name), icon, startT, endT) and "  = food" or ""))
        end
    elseif cmd == "effects" then
        -- every effect on you and what the effect rings make of it
        Say("Effects on you (name / id / buff type / status type / seconds / what the effect rings see):")
        for i = 1, GetNumBuffs("player") do
            local name, startT, endT, _, _, _, _, _, _, statusType, id = GetUnitBuffInfo("player", i)
            local p = R.ParseEffect(id, name)
            local dur = (endT or 0) - (startT or 0)
            local what = "-"
            if p then
                what = p.key .. (p.tier == 2 and " major" or (p.tier == 1 and " minor" or ""))
                if dur <= 0 then what = what .. " (no duration: never shown)" end
            end
            Say(string.format("  %s / %s / %s / %d / %.0f s / %s", name, tostring(id),
                id and tostring(GetAbilityBuffType(id, "player")) or "-", statusType, dur, what))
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
        R.RefreshSetup()
        Say("Settings of this character reset.")
    else
        Say("/runes (setup), /runes preset N, /runes buffs, /runes debug, /runes reset")
    end
end

-- Settings are kept per server (EU / NA / PTS: the profile is GetWorldName()). 3.21 moves the
-- settings saved before (under "Default", shared by all servers) to the server you log in to;
-- each server gets its own copy, so neither loses them.
local SV_DEFAULTS = { chars = {} }
local function LoadSettings()
    local sv = ZO_SavedVars:NewAccountWide("StrendantsRunes_SV", 1, nil, SV_DEFAULTS, GetWorldName())
    if not sv.migrated then
        sv.migrated = true
        local old = StrendantsRunes_SV.Default
        old = old and old[GetDisplayName()]
        old = old and old["$AccountWide"]
        if old then
            for k, v in pairs(old) do
                if k ~= "version" and k ~= "migrated" then sv[k] = R.Copy(v) end
            end
        end
    end
    return sv
end

local function OnLoaded(_, addon)
    if addon ~= R.name then return end
    EVENT_MANAGER:UnregisterForEvent(R.name, EVENT_ADD_ON_LOADED)

    R.sv = LoadSettings()
    local p = R.sv.chars[CharId()]
    if type(p) ~= "table" or not p.rings then p = R.DefaultProfile() end
    R.Migrate(p)
    R.UseProfile(p)

    CreateWorld()
    R.InitHud()
    -- the game was closed with the setup open: put the player's camera offset back
    if R.P.camRestore and R.RestoreCamera then R.RestoreCamera() end
    st.combat = IsUnitInCombat("player")
    st.zoneAt = GetGameTimeMilliseconds()
    ScanFood()
    I.CheckGear()
    Poll()

    -- always on (rare events): combat state wakes the drawing, zoning, the action bars
    local em = EVENT_MANAGER
    em:RegisterForEvent(R.name .. "Combat", EVENT_PLAYER_COMBAT_STATE, function(_, inCombat)
        st.combat = inCombat
        I.Wake()
    end)
    em:RegisterForEvent(R.name .. "Act", EVENT_PLAYER_ACTIVATED, function()
        st.combat = IsUnitInCombat("player")
        st.zoneAt = GetGameTimeMilliseconds()
        ScanFood()
        I.Wake()
    end)
    em:RegisterForEvent(R.name .. "Slots1", EVENT_ACTION_SLOTS_ALL_HOTBARS_UPDATED, R.InvalidateSlots)
    em:RegisterForEvent(R.name .. "Slots2", EVENT_ACTION_SLOT_UPDATED, R.InvalidateSlots)
    em:RegisterForEvent(R.name .. "Slots3", EVENT_ACTIVE_WEAPON_PAIR_CHANGED, R.InvalidateSlots)
    -- the rest is registered only while a rune or an option needs it (Events.lua: I.UpdateEvents)
    I.UpdateEvents()
    I.Wake()                    -- (starts only if the runes' fragment is already shown)

    SLASH_COMMANDS["/runes"] = OnSlash
    SLASH_COMMANDS["/strendantsrunes"] = OnSlash
end

EVENT_MANAGER:RegisterForEvent(R.name, EVENT_ADD_ON_LOADED, OnLoaded)
