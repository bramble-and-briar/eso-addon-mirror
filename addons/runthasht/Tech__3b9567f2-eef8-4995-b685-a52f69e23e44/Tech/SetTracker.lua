--[[
    Tech - SetTracker.lua
    ------------------------------------------------------------------
    Gear set procs: buff duration, cooldown and the re-proc window, for
    YOUR OWN procs of the sets in AbilityData (Data.SETS).

    Per set
      buffEnd   when the buff (or effect window) ends
      cdEnd     when the set can proc again
      stacks    buff stack count (Mechanical Acuity, Gorethief)

    Sources, most exact first
      * buffIds on you (EVENT_EFFECT_CHANGED, unit "player", cast by you):
        exact begin / end times of the buff.
      * cooldownIds on you: an effect that marks the cooldown itself
        (Mechanical Acuity), exact end time.
      * procIds (EVENT_COMBAT_EVENT, source = you): the moment of the proc.
        Several of these fire for one proc (area, self, damage...), so a
        proc that lands while the set is on cooldown is the same proc.
      A set without a buff on you (Dark Convergence, Roar of Alkosh) uses
      the proc time plus its duration.

    Display (icons, no bars). One icon per running set, in Data.SET_ORDER
    order. The icon is the set's own buff icon, the same picture the game
    shows on your buff bar (Rallying Cry: ability_healer_005), read from the
    game by ability ID. Dark Convergence has no buff icon, so it shows the
    game's picture for its explosion (fixedIcon in AbilityData). The
    countdown is drawn over the icon (IconTile.lua).
      buff running       full-colour icon, buff time in the middle,
                         cooldown (if any) small in the bottom-right
                         corner. The border fades green -> orange -> red
                         as the buff runs out (or set colour, Settings).
      RE-PROC window     cooldown over, buff still running: green pulsing
                         glow around the icon and green countdown.
                         Optional sound and centre-screen text (Settings).
      cooldown only      grey, darker icon counting the cooldown down
      FULL STACKS        a set with fullText (Gorethief, 10 stacks): gold
                         pulsing glow and the word on the icon ("BASH").
                         Its stacks show as "7/10" in the top-left corner.

    Runs in every zone while enabled (sets like Alkosh are used in PvE too),
    and only listens to your own events, so it costs very little.
]]

local Tech = Tech
Tech.Sets = Tech.Sets or {}
local Sets = Tech.Sets

local WM = WINDOW_MANAGER
local EM = EVENT_MANAGER

local NS           = Tech.name .. "Set"
local MAX_TILES    = 0     -- one per set in Data.SET_ORDER (set in CreateWindow)
local SAME_PROC    = 1.0   -- seconds: proc events this close belong together
local FADE_SETTLE  = 0.3   -- seconds: a fade followed by a gain is a refresh
local REPROC_COLOR = { 0.2, 1, 0.45 }
local FULL_COLOR   = { 1, 0.82, 0.2 }      -- full stacks: glow, countdown, word
local CD_COLOR     = { 0.42, 0.45, 0.5 }   -- border while on cooldown
local CD_TEXT      = { 0.78, 0.8, 0.84 }   -- countdown while on cooldown

local state = {}           -- [setKey] = { buffEnd, buffDur, cdEnd, cdDur, stacks, procAt, reprocShown }
local regs = {}            -- registered event names, for cleanup
local active = false
local win = { tiles = {} }
local L                    -- Tech.lookups

local RESULT_EFFECT_FADED = ACTION_RESULT_EFFECT_FADED or 2250
-- Damage / heal ticks of an existing proc are not new procs.
local TICK_RESULTS = {}
do
    local ticks = {
        ACTION_RESULT_DOT_TICK, ACTION_RESULT_DOT_TICK_CRITICAL,
        ACTION_RESULT_HOT_TICK, ACTION_RESULT_HOT_TICK_CRITICAL,
        RESULT_EFFECT_FADED,
    }
    for i = 1, #ticks do
        if ticks[i] then
            TICK_RESULTS[ticks[i]] = true
        end
    end
end

local function Now()
    return GetFrameTimeSeconds()
end

local function GetState(key)
    local st = state[key]
    if not st then
        st = { buffEnd = 0, buffDur = 0, cdEnd = 0, cdDur = 0, stacks = 0, procAt = -100 }
        state[key] = st
    end
    return st
end

local function IsSetEnabled(key)
    local items = Tech.sv.sets.items
    local cfg = items and items[key]
    return cfg == nil or cfg.enabled ~= false
end

-- Your own buff? A groupmate wearing the same set gives you the same
-- buff, with a group source. Some area buffs report no source, so those
-- count when your own proc event fired just before.
local function IsOwnBuff(set, st, sourceType, now)
    if set.selfOnly or sourceType == COMBAT_UNIT_TYPE_PLAYER then
        return true
    end
    if sourceType == nil or sourceType == COMBAT_UNIT_TYPE_NONE then
        return (now - st.procAt) <= SAME_PROC * 1.5
    end
    return false
end

-- A set with fullText is only on you while it has a stack, so a buff
-- reported without a count is the first one.
local function ReadStacks(set, stackCount)
    stackCount = stackCount or 0
    if set.fullText and stackCount < 1 then
        return 1
    end
    return stackCount
end

local function StartCooldown(set, st, startAt)
    if (set.cooldown or 0) > 0 then
        st.cdEnd = startAt + set.cooldown
        st.cdDur = set.cooldown
        st.reprocShown = false
    end
end

----------------------------------------------------------------------
-- Event handlers
----------------------------------------------------------------------
local function OnProc(eventCode, result, isError, abilityName, abilityGraphic, abilityActionSlotType,
                      sourceName, sourceType, targetName, targetType, hitValue, powerType, damageType,
                      log, sourceUnitId, targetUnitId, abilityId)
    if isError or TICK_RESULTS[result] then
        return
    end
    local key = L.setByProcId[abilityId]
    local set = key and Tech.Data.SETS[key]
    if not set or not IsSetEnabled(key) then
        return
    end
    local now = Now()
    local st = GetState(key)
    if (now - st.procAt) < SAME_PROC then
        return -- another event of the same proc
    end
    if set.cooldown > 0 and st.cdEnd > now + SAME_PROC then
        return -- still on cooldown: part of the proc already counted
    end
    st.procAt = now
    if not set.cooldownOnFade then
        StartCooldown(set, st, now)
    end
    -- Sets with a buff on you get the exact time from the effect event.
    if not set.buffIds then
        st.buffEnd = now + set.duration
        st.buffDur = set.duration
    end
    Tech.UI.RequestUpdate()
end

local function OnBuff(eventCode, changeType, effectSlot, effectName, unitTag, beginTime, endTime,
                      stackCount, iconName, deprecatedBuffType, effectType, abilityType, statusEffectType,
                      unitName, unitId, abilityId, sourceType)
    local key = L.setByBuffId[abilityId]
    local set = key and Tech.Data.SETS[key]
    if not set or not IsSetEnabled(key) then
        return
    end
    local now = Now()
    local st = GetState(key)
    if not IsOwnBuff(set, st, sourceType, now) then
        return
    end

    if changeType == EFFECT_RESULT_FADED then
        st.buffEnd = math.min(st.buffEnd, now)
        st.stacks = 0
        -- The game can send "faded" then "gained" in the same frame when a
        -- buff refreshes, so the cooldown waits a moment (see Sets.Update).
        if set.cooldownOnFade and st.cdEnd <= now then
            st.fadePendingAt = now
        end
        Tech.UI.RequestUpdate()
        return
    end

    if changeType ~= EFFECT_RESULT_GAINED and changeType ~= EFFECT_RESULT_UPDATED then
        return
    end
    local length = (endTime or 0) - (beginTime or 0)
    if length > 0 then
        st.buffEnd = endTime
        st.buffDur = math.max(length, set.duration)
    else
        st.buffEnd = now + set.duration
        st.buffDur = set.duration
    end
    st.stacks = ReadStacks(set, stackCount)
    st.fadePendingAt = nil

    -- A fresh buff is a proc: starts the cooldown if the proc event was
    -- missed (and is ignored if it already started it).
    if not set.cooldownOnFade and set.cooldown > 0 and st.cdEnd <= now + SAME_PROC
       and (now - (beginTime or now)) <= SAME_PROC then
        st.procAt = now
        StartCooldown(set, st, beginTime or now)
    end
    -- Mechanical Acuity: the cooldown starts at max stacks.
    if set.cooldownOnFade and set.maxStacks and st.stacks >= set.maxStacks and st.cdEnd <= now then
        StartCooldown(set, st, now)
    end
    Tech.UI.RequestUpdate()
end

local function OnCooldownMarker(eventCode, changeType, effectSlot, effectName, unitTag, beginTime, endTime,
                                stackCount, iconName, deprecatedBuffType, effectType, abilityType,
                                statusEffectType, unitName, unitId, abilityId)
    local key = L.setByCooldownId[abilityId]
    local set = key and Tech.Data.SETS[key]
    if not set or not IsSetEnabled(key) then
        return
    end
    local st = GetState(key)
    if changeType == EFFECT_RESULT_FADED then
        st.cdEnd = math.min(st.cdEnd, Now())
    elseif (endTime or 0) > (beginTime or 0) then
        st.cdEnd = endTime
        st.cdDur = endTime - beginTime
        st.reprocShown = false
    end
    Tech.UI.RequestUpdate()
end

----------------------------------------------------------------------
-- Registration (one event name per ID: each name holds one filter)
----------------------------------------------------------------------
local function Listen(name, event, callback, ...)
    EM:RegisterForEvent(name, event, Tech.Guard("Tech set tracker", callback))
    local n = select("#", ...)
    for i = 1, n, 2 do
        EM:AddFilterForEvent(name, event, select(i, ...), select(i + 1, ...))
    end
    regs[#regs + 1] = name
    regs[#regs + 1] = event
end

local function UnlistenAll()
    for i = 1, #regs, 2 do
        EM:UnregisterForEvent(regs[i], regs[i + 1])
    end
    ZO_ClearNumericallyIndexedTable(regs)
end

-- findByName sets (Gorethief). The game names the buff after its set, in
-- every language, so the listed ID can be checked at load. If a game
-- update ever changes it, this watches your own effects for the set's
-- name, learns the new ID and goes back to the cheap per-ID listener.
local function CleanName(name)
    return zo_strformat("<<1>>", name or "")
end

-- The set's name in the game's language when no listed ID carries it, or
-- nil when an ID matches (nothing to search for).
local function NameToFind(set)
    local hasSet, setName = GetItemSetInfo(set.setId)
    setName = hasSet and CleanName(setName) or ""
    if setName == "" then
        return nil
    end
    for id in pairs(set.buffIds) do
        if CleanName(GetAbilityName(id)) == setName then
            return nil
        end
    end
    return setName
end

local function OnUnknownEffect(eventCode, changeType, effectSlot, effectName, unitTag, beginTime, endTime,
                               stackCount, iconName, deprecatedBuffType, effectType, abilityType,
                               statusEffectType, unitName, unitId, abilityId, sourceType)
    if changeType == EFFECT_RESULT_FADED or sourceType ~= COMBAT_UNIT_TYPE_PLAYER
       or (endTime or 0) <= (beginTime or 0) then
        return
    end
    local order = Tech.Data.SET_ORDER
    for i = 1, #order do
        local set = Tech.Data.SETS[order[i]]
        if set.nameToFind and not set.buffIds[abilityId] and CleanName(effectName) == set.nameToFind then
            set.buffIds[abilityId] = true
            L.setByBuffId[abilityId] = order[i]
            Sets.RefreshRegistrations() -- by ID from now on; reads the running buff
            return
        end
    end
end

local function RegisterAll()
    local sets = Tech.Data.SETS
    local searching = false
    for key, set in pairs(sets) do
        if IsSetEnabled(key) then
            if set.procIds then
                for id in pairs(set.procIds) do
                    Listen(NS .. "C" .. id, EVENT_COMBAT_EVENT, OnProc,
                        REGISTER_FILTER_ABILITY_ID, id,
                        REGISTER_FILTER_SOURCE_COMBAT_UNIT_TYPE, COMBAT_UNIT_TYPE_PLAYER,
                        REGISTER_FILTER_IS_ERROR, false)
                end
            end
            if set.buffIds then
                for id in pairs(set.buffIds) do
                    Listen(NS .. "B" .. id, EVENT_EFFECT_CHANGED, OnBuff,
                        REGISTER_FILTER_ABILITY_ID, id,
                        REGISTER_FILTER_UNIT_TAG, "player")
                end
            end
            if set.cooldownIds then
                for id in pairs(set.cooldownIds) do
                    Listen(NS .. "K" .. id, EVENT_EFFECT_CHANGED, OnCooldownMarker,
                        REGISTER_FILTER_ABILITY_ID, id,
                        REGISTER_FILTER_UNIT_TAG, "player")
                end
            end
            if set.findByName then
                set.nameToFind = NameToFind(set)
                searching = searching or set.nameToFind ~= nil
            end
        else
            set.nameToFind = nil
        end
    end
    if searching then
        Listen(NS .. "ByName", EVENT_EFFECT_CHANGED, OnUnknownEffect, REGISTER_FILTER_UNIT_TAG, "player")
    end
end

-- Restores running buffs / cooldowns after a zone change or reload.
local function ScanPlayer()
    if not active then
        return
    end
    local now = Now()
    for i = 1, GetNumBuffs("player") do
        local _, timeStarted, timeEnding, _, stackCount, _, _, _, _, _, abilityId, _, castByPlayer = GetUnitBuffInfo("player", i)
        local buffKey = L.setByBuffId[abilityId]
        local cdKey = L.setByCooldownId[abilityId]
        if buffKey and castByPlayer and IsSetEnabled(buffKey) and timeEnding > now then
            local set = Tech.Data.SETS[buffKey]
            local st = GetState(buffKey)
            st.buffEnd = timeEnding
            st.buffDur = math.max(timeEnding - timeStarted, set.duration)
            st.stacks = ReadStacks(set, stackCount)
        elseif cdKey and IsSetEnabled(cdKey) and timeEnding > now then
            local st = GetState(cdKey)
            st.cdEnd = timeEnding
            st.cdDur = timeEnding - timeStarted
        end
    end
    Tech.UI.RequestUpdate()
end

-- Called by Core.RefreshActivation. force re-registers (a set was
-- switched on or off in the settings).
function Sets.SetActive(on, force)
    on = on and true or false
    if on == active and not force then
        return
    end
    UnlistenAll()
    active = on
    if on then
        RegisterAll()
        Listen(NS .. "Full", EVENT_EFFECTS_FULL_UPDATE, ScanPlayer)
        ScanPlayer()
    else
        ZO_ClearTable(state)
    end
    Tech.UI.RequestUpdate()
end

function Sets.RefreshRegistrations()
    if active then
        Sets.SetActive(true, true)
    end
end

function Sets.GetListenerCount()
    return #regs / 2
end

-- Zone change: keep nothing stale, then read what is really on you.
function Sets.Reset()
    ZO_ClearTable(state)
    ScanPlayer()
end

----------------------------------------------------------------------
-- Set icons: the set's own buff icon
----------------------------------------------------------------------
local Tile = Tech.IconTile
local iconCache = {}       -- [setKey] = icon path, found once

-- First real icon (not a placeholder) of the abilities in one ID list.
local function AbilityListIcon(ids)
    if not ids then
        return nil
    end
    for id in pairs(ids) do
        local path = GetAbilityIcon(id)
        if Tile.IsRealIcon(path) then
            return path
        end
    end
    return nil
end

local function IsGearIcon(path)
    local name = Tech.Data.IconKey(path)
    return name ~= nil and name:sub(1, 5) == "gear_"
end

-- 1. set.fixedIcon, 2. the set's own buff / proc icon from the game
-- (iconIds, then buffIds, then procIds), 3. the same icon's path stored in
-- AbilityData (set.icon), 4. the game's "missing" icon. Found once per
-- set, then cached. A gear piece from step 2 gives way to a set.icon that
-- is not one.
local function GetSetIcon(key, set)
    local icon = iconCache[key]
    if icon then
        return icon
    end
    icon = set.fixedIcon or AbilityListIcon(set.iconIds) or AbilityListIcon(set.buffIds) or AbilityListIcon(set.procIds)
    if Tile.IsRealIcon(set.icon) and (not icon or (IsGearIcon(icon) and not IsGearIcon(set.icon))) then
        icon = set.icon
    end
    icon = icon or Tile.FALLBACK_ICON
    iconCache[key] = icon
    return icon
end

-- One line for /tech status, to check a set's ID and picture in game.
function Sets.GetStatusText(key)
    local set = Tech.Data.SETS[key]
    local names = {}
    for id in pairs(set.buffIds) do
        names[#names + 1] = string.format("%d (%s)", id, CleanName(GetAbilityName(id)))
    end
    return string.format("%s: %s | picture %s%s", set.label, table.concat(names, ", "),
        tostring(Tech.Data.IconKey(GetSetIcon(key, set))), set.nameToFind and " | searching by name" or "")
end

----------------------------------------------------------------------
-- Window: one icon per running set, in Data.SET_ORDER order
----------------------------------------------------------------------
local function CreateWindow()
    local frame = Tech.UI.CreateFrame("sets", "Set procs", "TechSetsWindow")
    win.frame = frame
    win.tlw = frame.tlw
    MAX_TILES = #Tech.Data.SET_ORDER
    for i = 1, MAX_TILES do
        win.tiles[i] = Tile.Create(win.tlw, "$(parent)Tile" .. i)
    end
end

function Sets.ApplyLayout()
    if not win.tlw then
        return
    end
    local cfg = Tech.sv.sets
    local s = cfg.scale or 1
    local size = math.max(16, zo_round(cfg.iconSize * s))
    local spacing = zo_round(cfg.spacing * s)
    local fontSize = math.max(8, zo_round(cfg.fontSize * s))
    local long = MAX_TILES * size + (MAX_TILES - 1) * spacing

    if cfg.vertical then
        win.tlw:SetDimensions(size, long)
    else
        win.tlw:SetDimensions(long, size)
    end
    win.tlw:ClearAnchors()
    win.tlw:SetAnchor(CENTER, GuiRoot, CENTER, cfg.offsetX, cfg.offsetY)
    for i = 1, MAX_TILES do
        local tile = win.tiles[i]
        Tile.Layout(tile, size, fontSize)
        Tile.Place(tile, win.tlw, i, size, spacing, cfg.vertical)
    end
end

----------------------------------------------------------------------
-- Drawing
----------------------------------------------------------------------
-- "x3", or "7/10" for a set with fullText. Built once each and reused.
local stackTexts = {}      -- [setKey] = { [stacks] = text }
local function StackText(key, set, stacks)
    local texts = stackTexts[key]
    if not texts then
        texts = {}
        stackTexts[key] = texts
    end
    local text = texts[stacks]
    if not text then
        text = set.fullText and (stacks .. "/" .. set.maxStacks) or ("x" .. stacks)
        texts[stacks] = text
    end
    return text
end

-- mode: "BUFF"   buff running (cooldown, if any, in the corner)
--       "REPROC" cooldown over while the buff still runs: green pulsing
--                glow and green countdown
--       "FULL"   all stacks of a fullText set: gold pulsing glow, gold
--                countdown and the word ("BASH") along the bottom
--       "CD"     only the cooldown left: grey icon, grey countdown
-- While the buff runs the border fades green -> orange -> red with the
-- time left (buffTotal = the buff's full length). With that option off
-- the border is the set colour (green in the re-proc window).
local function DrawTile(tile, key, set, mode, buffLeft, buffTotal, cdLeft, stacks, now)
    Tile.SetIcon(tile, GetSetIcon(key, set))
    if mode == "CD" then
        Tile.SetDimmed(tile, true)
        Tile.SetBorderColor(tile, CD_COLOR[1], CD_COLOR[2], CD_COLOR[3])
        Tile.SetTime(tile, Tile.FormatTime(cdLeft), CD_TEXT[1], CD_TEXT[2], CD_TEXT[3])
        Tile.SetCorner(tile, "")
        Tile.SetGlow(tile, nil)
    else
        Tile.SetDimmed(tile, false)
        local c = Tech.sv.sets.timeColors and Tile.TimeLeftColor(buffLeft, buffTotal)
        if c then
            Tile.SetBorderColor(tile, c[1], c[2], c[3])
        elseif mode == "REPROC" then
            Tile.SetBorderColor(tile, REPROC_COLOR[1], REPROC_COLOR[2], REPROC_COLOR[3])
        else
            Tile.SetBorderColor(tile, set.r, set.g, set.b)
        end
        local cue = (mode == "REPROC" and REPROC_COLOR) or (mode == "FULL" and FULL_COLOR)
        if cue then
            Tile.SetTime(tile, Tile.FormatTime(buffLeft), cue[1], cue[2], cue[3])
            -- Pulse: easy to catch from the corner of the eye.
            Tile.SetGlow(tile, 0.45 + 0.55 * math.abs(math.sin(now * 6)), cue[1], cue[2], cue[3])
        else
            Tile.SetTime(tile, Tile.FormatTime(buffLeft))
            Tile.SetGlow(tile, nil)
        end
        Tile.SetCorner(tile, cdLeft > 0 and Tile.FormatTime(cdLeft) or "")
    end
    if set.showStacks and stacks and stacks > 0 and mode ~= "CD" then
        Tile.SetStacks(tile, StackText(key, set, stacks))
    else
        Tile.SetStacks(tile, "")
    end
    Tile.SetCaption(tile, mode == "FULL" and set.fullText or "", FULL_COLOR[1], FULL_COLOR[2], FULL_COLOR[3])
    Tile.Show(tile)
end

local function HideUnusedTiles(from)
    for i = from, MAX_TILES do
        Tile.Hide(win.tiles[i])
    end
end

-- The re-proc window just opened.
local function OnReprocWindow(key, set)
    local cfg = Tech.sv.sets
    if cfg.reprocSound and cfg.reprocSound ~= "NONE" and SOUNDS[cfg.reprocSound] then
        PlaySound(SOUNDS[cfg.reprocSound])
    end
    if cfg.reprocAlert and Tech.UI.CanShowAlert(5) then
        Tech.UI.ShowAlert("RE-PROC: " .. string.upper(set.label), REPROC_COLOR[1], REPROC_COLOR[2], REPROC_COLOR[3], 5)
    end
end

-- Sample tiles while positioning / previewing.
local SAMPLES = {
    RALLYING_CRY      = { mode = "REPROC", buff = 3.6, cd = 0 },
    DARK_CONVERGENCE  = { mode = "CD", buff = 0, cd = 17.2 },
    POWERFUL_ASSAULT  = { mode = "BUFF", buff = 9.4, cd = 0 },
    ROAR_OF_ALKOSH    = { mode = "BUFF", buff = 6.1, cd = 0 },
    MECHANICAL_ACUITY = { mode = "BUFF", buff = 2.2, cd = 0, stacks = 3 },
    GORETHIEF         = { mode = "FULL", buff = 26, cd = 0, stacks = 10 },
}

-- Called by the UI update loop. Returns true while something is running.
function Sets.Update(now)
    if not win.tlw then
        return false
    end
    local cfg = Tech.sv.sets
    local order = Tech.Data.SET_ORDER
    local sets = Tech.Data.SETS
    local shown = 0
    local busy = false

    if active and cfg.enabled and Tech.sv.enabled then
        for i = 1, #order do
            local key = order[i]
            local st = state[key]
            local set = sets[key]
            if st and set and IsSetEnabled(key) then
                -- A fade that was not followed by a refresh: the cooldown
                -- of a cooldownOnFade set starts from the fade.
                if st.fadePendingAt and (now - st.fadePendingAt) >= FADE_SETTLE then
                    local fadedAt = st.fadePendingAt
                    st.fadePendingAt = nil
                    if st.buffEnd <= now and st.cdEnd <= fadedAt then
                        StartCooldown(set, st, fadedAt)
                    end
                end
                local buffLeft = st.buffEnd - now
                local cdLeft = st.cdEnd - now
                if buffLeft > 0 or cdLeft > 0 then
                    busy = true
                    local mode
                    if buffLeft > 0 then
                        if set.cooldown > 0 and cdLeft <= 0 and st.cdDur > 0 then
                            mode = "REPROC"
                            if not st.reprocShown then
                                st.reprocShown = true
                                OnReprocWindow(key, set)
                            end
                        elseif set.fullText and st.stacks >= set.maxStacks then
                            mode = "FULL"
                        else
                            mode = "BUFF"
                        end
                    else
                        mode = "CD"
                    end
                    if shown < MAX_TILES then
                        shown = shown + 1
                        DrawTile(win.tiles[shown], key, set, mode, math.max(0, buffLeft), st.buffDur,
                            math.max(0, cdLeft), st.stacks, now)
                    end
                elseif st.fadePendingAt then
                    busy = true -- keep the loop running until it settles
                else
                    -- Done: forget it so the icon goes away.
                    state[key] = nil
                end
            end
        end
    end

    if shown == 0 and (Tech.IsLayoutMode() or Tech.state.preview) and cfg.enabled then
        for i = 1, #order do
            local key = order[i]
            local sample = SAMPLES[key]
            if sample and IsSetEnabled(key) and shown < MAX_TILES then
                shown = shown + 1
                DrawTile(win.tiles[shown], key, sets[key], sample.mode, sample.buff, sets[key].duration,
                    sample.cd, sample.stacks, now)
            end
        end
    end

    HideUnusedTiles(shown + 1)
    return busy
end

function Sets.Initialize()
    L = Tech.lookups
    CreateWindow()
end
