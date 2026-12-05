local DT = DebuffTracker
local M = DT.Migration
local U = DT.Util
local S = DT.Schema
local L = DT.L
local C = DT.Const
local ThisAccount, Walk, Mine = M.ThisAccount, M.Walk, M.Mine

------------------------------------------------------------------------------
-- Combat Metronome / GCD Bar / Global Cooldown Monitor -> "Global cooldown" trackers (/dt gcd). Whichever is
-- installed (enabled once); each becomes its own tracker where its bar was.
--   CombatMetronomeSavedVars (ZO_SavedVars v2, per character or "$AccountWide"): .Progressbar = { xOffset, yOffset
--     (top left), width, height, progressColor, pingColor, channelColor + changeOnChanneled, dontShowPing, maxLatency,
--     globalAbilityAdjust, globalHeavyAdjust, stopHATracking, dontHide, sound tick / tock (+ effect: a SOUNDS value) }
--   GCDBarSavedVars (per character): frameX, frameY (top left), width, height, color, reverse
--   GCDMonitor_Settings (namespace "Settings"): FrameLeft / FrameTop, FrameSize, CDColor, AlertColor, LATime,
--     cTimeAdd, AutoHide (a radial icon -> an icon here)
------------------------------------------------------------------------------


local function SoundKey(value)
    if type(value) ~= "string" or not SOUNDS then return nil end
    if SOUNDS[value] then return value end
    for k, v in pairs(SOUNDS) do if v == value then return k end end
    return nil
end

local function Col(c, d) return (type(c) == "table" and tonumber(c[1])) and { tonumber(c[1]), tonumber(c[2]) or 0, tonumber(c[3]) or 0, tonumber(c[4]) or 1 } or U.Copy(d) end

function M.FindGcdAddons()
    local out = {}
    local cm = rawget(_G, "CombatMetronomeSavedVars")
    if type(cm) == "table" then
        local l = Walk(cm, 1, function(v) return type(v.Progressbar) == "table" end, {})
        l.raw = cm
        if #l > 0 then out.metronome = Mine(l).Progressbar end
    end
    local live = rawget(_G, "CombatMetronome")
    if not out.metronome and type(live) == "table" and type(live.SV) == "table" and type(live.SV.Progressbar) == "table" then
        out.metronome = live.SV.Progressbar
    end
    local gb = rawget(_G, "GCDBarSavedVars")
    if type(gb) == "table" then
        local l = Walk(gb, 1, function(v) return v.frameX ~= nil and v.width ~= nil end, {})
        l.raw = gb
        if #l > 0 then out.gcdbar = Mine(l) end
    end
    local gm = rawget(_G, "GCDMonitor_Settings")
    if type(gm) == "table" then
        local l = Walk(gm, 1, function(v) return v.FrameSize ~= nil or v.LATime ~= nil end, {})
        l.raw = gm
        if #l > 0 then out.monitor = Mine(l) end
    end
    if not (out.metronome or out.gcdbar or out.monitor) then return nil end
    return out
end

function M.GcdTrackers(found)
    local cx, cy = (GuiRoot and GuiRoot:GetWidth() or 1920) / 2, (GuiRoot and GuiRoot:GetHeight() or 1080) / 2
    local list = {}
    local function Place(t, left, top)
        left, top = tonumber(left), tonumber(top)
        if left and top then
            local x, y = math.floor(left - cx + 0.5), math.floor(top - cy + 0.5)
            if x == 0 and y == 0 then x = 1 end
            t.position = { x = x, y = y }
        end
    end
    local function Get(m, k, d) if m[k] == nil then return d end return m[k] end
    local m = found.metronome
    if m then
        -- every Progressbar option (CMMiscellaneous.lua DEFAULT_SAVED_VARS for the ones never set)
        local t = DT.Presets.GcdBar()
        t.name = L("Global cooldown (Combat Metronome)")
        t.enabled = not (m.hide or m.hideProgressbar)
        local tr, ds = t.trigger, t.display
        ds.width, ds.height = tonumber(m.width) or 303, tonumber(m.height) or 30
        ds.colorSolid = Col(m.progressColor, { 1, 0.84, 0.24, 0.63 })
        ds.background = Col(m.backgroundColor, { 0, 0, 0, 0.5 })
        ds.zoneColor = Col(m.pingColor, { 1, 0, 0, 0.63 })
        local align = Get(m, "barAlign", "Center")
        ds.fillCenter, ds.fillReverse = align == "Center", align == "Right"
        if C.Find(C.FONT_FACES, m.labelFont) then ds.fontFace = m.labelFont end
        if C.Find(C.FONT_EFFECTS, m.fontStyle) then ds.fontEffect = m.fontStyle end
        if tonumber(m.spellSize) then ds.fontSize = tonumber(m.spellSize) end
        local showSpell = Get(m, "showSpell", true)
        ds.labelFormat = showSpell and "{name}" or ""
        ds.showRowIcon = showSpell
        ds.showTimer = Get(m, "showTimeRemaining", true)
        tr.gcdNames = (m.alwaysShowSpell or m.alwaysShowTimeRemaining) and "all" or "timed"
        tr.gcdHeavy = not m.stopHATracking
        tr.gcdHeavyNames = m.showHeavyDetails == true
        tr.gcdPing = not m.dontShowPing
        tr.gcdMaxPing = tonumber(Get(m, "maxLatency", 150)) or 150
        tr.gcdHeavyPing = Get(m, "displayPingOnHeavy", true) ~= false
        tr.gcdOtherPing = Get(m, "showPingOnGCD", true) ~= false
        tr.gcdAdjust = tonumber(Get(m, "gcdAdjust", 0)) or 0
        tr.gcdCastAdjust = tonumber(Get(m, "globalAbilityAdjust", 25)) or 25
        tr.gcdHeavyAdjust = tonumber(Get(m, "globalHeavyAdjust", 25)) or 25
        local per = {}
        for id, ms in pairs(type(m.abilityAdjusts) == "table" and m.abilityAdjusts or {}) do
            if tonumber(id) and tonumber(ms) then per[#per + 1] = { id = tonumber(id), ms = tonumber(ms) } end
        end
        table.sort(per, function(a, b) return a.id < b.id end)
        tr.gcdAbilityAdjust = per
        tr.gcdIdle = m.dontHide == true
        tr.gcdOther = m.trackGCD == true
        tr.gcdMountName = m.showMountNick == true
        -- the metronome
        tr.gcdTick, tr.gcdTock = m.soundTickEnabled == true, m.soundTockEnabled == true
        tr.gcdTickSound = SoundKey(m.soundTickEffect) or m.soundTickEffect or "Justice_PickpocketFailed"
        tr.gcdTockSound = SoundKey(m.soundTockEffect) or m.soundTockEffect or "Dialog_Decline"
        tr.gcdTickAt = m.forceTickMSBeforeEnd and "end" or (m.soundTickMidAbility and "mid" or "start")
        tr.gcdTickOffset = tonumber(Get(m, "soundTickOffset", 200)) or 200
        tr.gcdTickBeforeEnd = tonumber(Get(m, "forceTickTime", 500)) or 500
        tr.gcdTockOffset = tonumber(Get(m, "soundTockOffset", 300)) or 300
        tr.gcdTockForce = Get(m, "forceSoundTock", true) ~= false
        tr.gcdSoundHeavy = not m.noTickOnHeavy
        tr.gcdSoundLong = not m.noSoundOnLongAbilities
        tr.gcdSoundOOC = m.playSoundsOOC == true
        tr.gcdVolume = tonumber(Get(m, "tickVolume", 5)) or 5
        -- its colours: the channel colour only when it changed colour on channels; no heavy / green colours there
        t.conditions = {}
        if m.changeOnChanneled then
            t.conditions[1] = { prop = "gcdCasting", op = "==", value = "true", action = "color", arg = Col(m.channelColor, { 1, 0, 1, 0.63 }) }
        end
        local load = {}
        if not m.showOOC then load.combat = "in" end          -- abilities are tracked out of combat only with "Show OOC"
        if m.hideCMInPVP or m.hideInPVP then load.zoneTypes, load.never = { pvp = true }, { zones = true } end
        if next(load) then t.load = load end
        -- its spell icon sits outside the bar, on its left: the row here holds both, the bar keeps its length
        if showSpell then
            ds.width = ds.width + ds.height
            if tonumber(m.xOffset) then Place(t, tonumber(m.xOffset) - ds.height, m.yOffset) end
        else
            Place(t, m.xOffset, m.yOffset)
        end
        list[#list + 1] = t
    end
    local b = found.gcdbar
    if b then
        -- just the GCD, polled (no skill names, no casts, no heavies, no ping)
        local t = DT.Presets.GcdBar()
        t.name = L("Global cooldown (GCD Bar)")
        t.enabled = b.hideFrame ~= true
        local tr, ds = t.trigger, t.display
        ds.width, ds.height = tonumber(b.width) or 175, tonumber(b.height) or 50
        ds.colorSolid = Col(b.color, { 1, 0, 0, 0.7 })
        ds.background = { 0, 0, 0, 0.25 }
        ds.fillReverse = b.reverse == true
        ds.showRowIcon, ds.labelFormat, ds.showTimer = false, "", false
        ds.scale = tonumber(b.scale) or 1
        tr.gcdHeavy, tr.gcdCasts, tr.gcdChannels, tr.gcdPing, tr.gcdOther = false, false, false, false, true
        t.conditions = {}
        Place(t, b.frameX, b.frameY)
        list[#list + 1] = t
    end
    local g = found.monitor
    if g then
        -- a round sweep: the GCD, channels over 1 s + its delay; the alert colour for the last moments
        local t = DT.Presets.GcdBar()
        t.name = L("Global cooldown (Global Cooldown Monitor)")
        t.display = { type = "icons", showHeader = false, iconSize = tonumber(g.FrameSize) or 50, iconTimer = "sweep",
            showTimer = false, showName = false, colorSolid = Col(g.CDColor, { 1, 1, 1, 1 }),
            background = g.hideBG and { 0, 0, 0, 0 } or { 0.055, 0.067, 0.082, 0.82 } }
        local tr = t.trigger
        tr.gcdHeavy, tr.gcdCasts, tr.gcdChannels, tr.gcdPing, tr.gcdOther = false, false, true, false, true
        tr.gcdChannelExtra = tonumber(Get(g, "cTimeAdd", 100)) or 100
        local alert = Col(g.AlertColor, { 0, 1, 0, 1 })
        t.conditions = {
            { prop = "remaining", op = "<", value = (tonumber(Get(g, "LATime", 100)) or 100) / 1000, action = "glow", arg = alert,
              also = { prop = "gcdKind", op = "~=", value = "channel" } },
            { prop = "remaining", op = "<", value = (tonumber(Get(g, "cLATime", 100)) or 100) / 1000, action = "glow", arg = U.Copy(alert),
              also = { prop = "gcdKind", op = "==", value = "channel" } },
        }
        if g.AlertLong then
            -- "show alert colour after cooldown": the idle icon in the alert colour
            tr.gcdIdle = true
            t.conditions[#t.conditions + 1] = { prop = "gcdKind", op = "==", value = "idle", action = "glow", arg = U.Copy(alert) }
        end
        if g.AutoHide then t.load = { combat = "in" } end
        Place(t, g.FrameLeft, g.FrameTop)
        list[#list + 1] = t
    end
    for _, t in ipairs(list) do t.fromGcd = true end
    return list
end

function M.ImportGcd()
    local found = M.FindGcdAddons()
    if not found then
        return nil, L("None of Combat Metronome, GCD Bar or Global Cooldown Monitor is loaded. Enable the one you use in the add-ons list (just once, for the import), reload, and try again.")
    end
    local replaced = M.RemoveImported("fromGcd")
    local added = DT.Profiles.AddTrackers(M.GcdTrackers(found))
    local names = {}
    if found.metronome then names[#names + 1] = "Combat Metronome" end
    if found.gcdbar then names[#names + 1] = "GCD Bar" end
    if found.monitor then names[#names + 1] = "Global Cooldown Monitor" end
    return added, { replaced = replaced, from = table.concat(names, ", ") }
end

function M.RemoveGcdImport()
    return M.RemoveImported("fromGcd")
end
