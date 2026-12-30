--[[
    Tech - RiposteTracker.lua
    ------------------------------------------------------------------
    The Riposte Champion star (Warfare, slottable) as one icon:
      "When you block an attack from an enemy within 7 meters, your next
      direct damage attack made within 5 seconds deals 33% additional
      damage. This effect can occur once every 5 seconds."

    Display (IconTile.lua)
      HIT        a block just armed it: full-colour icon, gold pulsing glow
                 and the countdown. Ends when your hit uses it up.
      cooldown   hit used, not ready yet: grey icon with the countdown
      READY      off cooldown: full-colour icon, green border, "READY"
                 (Settings: "Show Riposte while ready")

    When it shows: only while the star is slotted on the Champion bar, and
    not in a campaign that switches Champion Points off.

    Sources (IDs in AbilityData, Data.RIPOSTE)
      * buffIds on you (EVENT_EFFECT_CHANGED, unit "player"): the armed
        window, with its exact start time. The cooldown starts at the same
        moment. "Faded" before the 5 s are over means your hit used it.
      * the same IDs as a combat event (EVENT_COMBAT_EVENT, source = you):
        backup if the game ever sends no effect event for a proc.
      * EVENT_HOTBAR_SLOT_UPDATED / EVENT_ACTION_SLOTS_ALL_HOTBARS_UPDATED:
        the star was slotted or removed (the events the game's own
        Champion bar uses).

    Cost: nothing is listened to but the slot events while the star is not
    slotted, and the shared update loop only runs during the 5 s cooldown.
    READY is a still picture and does not keep the loop running.
]]

local Tech = Tech
Tech.Riposte = Tech.Riposte or {}
local Riposte = Tech.Riposte

local EM = EVENT_MANAGER
local Tile = Tech.IconTile

local NS          = Tech.name .. "Riposte"
local SAME_PROC   = 0.25                    -- seconds: two events of one proc
local HIT_COLOR   = { 1, 0.82, 0.2 }
local READY_COLOR = { 0.25, 0.85, 0.35 }
local CD_COLOR    = { 0.42, 0.45, 0.5 }     -- same greys as the set icons
local CD_TEXT     = { 0.78, 0.8, 0.84 }

local RESULT_EFFECT_GAINED          = ACTION_RESULT_EFFECT_GAINED or 2240
local RESULT_EFFECT_GAINED_DURATION = ACTION_RESULT_EFFECT_GAINED_DURATION or 2245

local data                 -- Tech.Data.RIPOSTE
local active = false       -- switched on in the settings
local slotted = false      -- the star is on the Champion bar and works here
local slotRegs = {}        -- { name, event, name, event, ... }
local procRegs = {}
local cdEnd = 0            -- when Riposte can trigger again
local hitEnd = 0           -- when the armed hit runs out (0 = none)
local hitSlot              -- effect slot of the armed hit
local win = {}
local iconPath

local function Now()
    return GetFrameTimeSeconds()
end

local function ClearTimers()
    cdEnd, hitEnd, hitSlot = 0, 0, nil
end

----------------------------------------------------------------------
-- Event handlers
----------------------------------------------------------------------
local function OnEffect(eventCode, changeType, effectSlot, effectName, unitTag, beginTime, endTime)
    local now = Now()
    if changeType == EFFECT_RESULT_FADED then
        -- Used up or ran out. A late "faded" of the previous proc has
        -- another slot and must not end the new one.
        if hitSlot == nil or hitSlot == effectSlot then
            hitEnd, hitSlot = 0, nil
        end
    elseif changeType == EFFECT_RESULT_GAINED or changeType == EFFECT_RESULT_UPDATED then
        local startAt = now
        if beginTime and beginTime > 0 and beginTime < now then
            startAt = beginTime
        end
        cdEnd = startAt + data.cooldown
        hitEnd = (endTime and endTime > now) and endTime or (startAt + data.duration)
        hitSlot = effectSlot
    end
    Tech.UI.RequestUpdate()
end

local function OnCombat(eventCode, result, isError)
    if isError or (result ~= RESULT_EFFECT_GAINED and result ~= RESULT_EFFECT_GAINED_DURATION) then
        return
    end
    local now = Now()
    if cdEnd > now + SAME_PROC then
        return -- the effect event already counted this proc
    end
    cdEnd = now + data.cooldown
    hitEnd = now + data.duration
    hitSlot = nil
    Tech.UI.RequestUpdate()
end

----------------------------------------------------------------------
-- Registration
----------------------------------------------------------------------
local function Listen(regs, name, event, callback, ...)
    EM:RegisterForEvent(name, event, Tech.Guard("Tech Riposte tracker", callback))
    for i = 1, select("#", ...), 2 do
        EM:AddFilterForEvent(name, event, select(i, ...), select(i + 1, ...))
    end
    regs[#regs + 1] = name
    regs[#regs + 1] = event
end

local function Unlisten(regs)
    for i = 1, #regs, 2 do
        EM:UnregisterForEvent(regs[i], regs[i + 1])
    end
    ZO_ClearNumericallyIndexedTable(regs)
end

-- Slotted on the Champion bar, and Champion Points count here?
local function ReadSlotted()
    if IsPlayerInAvAWorld() and not DoesCurrentCampaignRulesetAllowChampionPoints() then
        return false
    end
    local first, last = GetAssignableChampionBarStartAndEndSlots()
    if not first or not last then
        return false
    end
    for slot = first, last do
        local starId = GetSlotBoundId(slot, HOTBAR_CATEGORY_CHAMPION)
        if starId and starId ~= 0 and GetChampionAbilityId(starId) == data.starAbilityId then
            return true
        end
    end
    return false
end

-- Listens for procs only while the star is slotted.
local function RefreshSlotted()
    local isSlotted = active and ReadSlotted()
    if isSlotted ~= slotted then
        slotted = isSlotted
        ClearTimers()
        Unlisten(procRegs)
        if slotted then
            for id in pairs(data.buffIds) do
                Listen(procRegs, NS .. "E" .. id, EVENT_EFFECT_CHANGED, OnEffect,
                    REGISTER_FILTER_ABILITY_ID, id,
                    REGISTER_FILTER_UNIT_TAG, "player")
                Listen(procRegs, NS .. "C" .. id, EVENT_COMBAT_EVENT, OnCombat,
                    REGISTER_FILTER_ABILITY_ID, id,
                    REGISTER_FILTER_SOURCE_COMBAT_UNIT_TYPE, COMBAT_UNIT_TYPE_PLAYER,
                    REGISTER_FILTER_IS_ERROR, false)
            end
        end
    end
    Tech.UI.RequestUpdate()
end

local function OnHotbarSlotUpdated(eventCode, actionSlotIndex, hotbarCategory)
    if hotbarCategory == HOTBAR_CATEGORY_CHAMPION then
        RefreshSlotted()
    end
end

-- Called by Core.RefreshActivation (settings, zone changes).
function Riposte.SetActive(on)
    on = on and true or false
    if on ~= active then
        active = on
        Unlisten(slotRegs)
        if on then
            Listen(slotRegs, NS .. "Slot", EVENT_HOTBAR_SLOT_UPDATED, OnHotbarSlotUpdated)
            Listen(slotRegs, NS .. "Slots", EVENT_ACTION_SLOTS_ALL_HOTBARS_UPDATED, RefreshSlotted)
        end
    end
    RefreshSlotted()
end

function Riposte.GetListenerCount()
    return (#slotRegs + #procRegs) / 2
end

-- Zone change: no countdown survives a loading screen. Core calls
-- SetActive right after this, which reads the Champion bar again.
function Riposte.Reset()
    ClearTimers()
    Tech.UI.RequestUpdate()
end

----------------------------------------------------------------------
-- Icon and window
----------------------------------------------------------------------
-- The game's own icon of the Riposte effect (as on your buff bar), or the
-- same icon by path.
local function GetIcon()
    if not iconPath then
        for id in pairs(data.buffIds) do
            local path = GetAbilityIcon(id)
            if Tile.IsRealIcon(path) then
                iconPath = path
                break
            end
        end
        iconPath = iconPath or data.icon
    end
    return iconPath
end

-- One line for /tech status: is the ID right, and is the star slotted?
function Riposte.GetStatusText()
    local names = {}
    for id in pairs(data.buffIds) do
        names[#names + 1] = string.format("%d (%s)", id, zo_strformat("<<1>>", GetAbilityName(id)))
    end
    return string.format("%s: %s | picture %s | slotted: %s", data.label, table.concat(names, ", "),
        tostring(Tech.Data.IconKey(GetIcon())), tostring(slotted))
end

local function CreateWindow()
    local frame = Tech.UI.CreateFrame("riposte", "Riposte", "TechRiposteWindow")
    win.tlw = frame.tlw
    win.tile = Tile.Create(win.tlw, "$(parent)Tile")
end

function Riposte.ApplyLayout()
    if not win.tlw then
        return
    end
    local cfg = Tech.sv.riposte
    local s = cfg.scale or 1
    local size = math.max(16, zo_round(cfg.iconSize * s))
    win.tlw:SetDimensions(size, size)
    win.tlw:ClearAnchors()
    win.tlw:SetAnchor(CENTER, GuiRoot, CENTER, cfg.offsetX, cfg.offsetY)
    Tile.Layout(win.tile, size, math.max(8, zo_round(cfg.fontSize * s)))
    Tile.Place(win.tile, win.tlw, 1, size, 0, false)
end

----------------------------------------------------------------------
-- Drawing
----------------------------------------------------------------------
-- left: seconds until Riposte can trigger again (0 = ready).
-- armed: the empowered hit is waiting to be used.
local function DrawTile(left, armed, now)
    local tile = win.tile
    Tile.SetIcon(tile, GetIcon())
    Tile.SetCorner(tile, "")
    Tile.SetStacks(tile, "")
    if left <= 0 then
        Tile.SetDimmed(tile, false)
        Tile.SetBorderColor(tile, READY_COLOR[1], READY_COLOR[2], READY_COLOR[3])
        Tile.SetTime(tile, "")
        Tile.SetCaption(tile, "READY", READY_COLOR[1], READY_COLOR[2], READY_COLOR[3])
        Tile.SetGlow(tile, nil)
    elseif armed then
        Tile.SetDimmed(tile, false)
        local c = Tech.sv.riposte.timeColors and Tile.TimeLeftColor(left, data.cooldown) or HIT_COLOR
        Tile.SetBorderColor(tile, c[1], c[2], c[3])
        Tile.SetTime(tile, Tile.FormatTime(left))
        Tile.SetCaption(tile, "HIT", HIT_COLOR[1], HIT_COLOR[2], HIT_COLOR[3])
        Tile.SetGlow(tile, 0.45 + 0.55 * math.abs(math.sin(now * 6)), HIT_COLOR[1], HIT_COLOR[2], HIT_COLOR[3])
    else
        Tile.SetDimmed(tile, true)
        Tile.SetBorderColor(tile, CD_COLOR[1], CD_COLOR[2], CD_COLOR[3])
        Tile.SetTime(tile, Tile.FormatTime(left), CD_TEXT[1], CD_TEXT[2], CD_TEXT[3])
        Tile.SetCaption(tile, "")
        Tile.SetGlow(tile, nil)
    end
    Tile.Show(tile)
end

-- Called by the UI update loop. Returns true while the cooldown runs.
function Riposte.Update(now)
    if not win.tlw then
        return false
    end
    local cfg = Tech.sv.riposte
    local left = slotted and (cdEnd - now) or 0
    if left > 0 then
        DrawTile(left, hitEnd > now, now)
        return true
    end
    if cfg.enabled and (Tech.IsLayoutMode() or Tech.state.preview) then
        -- Sample while positioning / previewing: a 7 s loop through a
        -- block (HIT), the rest of the cooldown and READY.
        local t = now % 7
        DrawTile(math.max(0, data.cooldown - t), t < 2.5, now)
    elseif slotted and cfg.showReady then
        DrawTile(0, false, now)
    else
        Tile.Hide(win.tile)
    end
    return false
end

function Riposte.Initialize()
    data = Tech.Data.RIPOSTE
    CreateWindow()
end
