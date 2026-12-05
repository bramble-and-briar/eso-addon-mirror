-- Fury's Tank Tools - tank meter
-- A small box with the numbers a tank cares about: physical and spell resistance (colored
-- against the cap), block mitigation and block cost, and stamina and magicka regen (red when
-- it stops), and the damage you take blocking and not blocking (the same numbers as the tank
-- page), and the big hits you took without blocking. Each part is its own switch. Written from scratch.
--
-- The numbers are the game's own (the same ones the character screen shows), read every 250 ms
-- while the box is showing. Regen "stopped" means the game's regen number is 0. With "Also
-- watch the bar" on, a bar that is not full and has not gone up for a little over two seconds
-- counts as stopped too.

local TT = FurysTankTools

local RESIST_CAP = 33100          -- 50% damage reduction
TT.RESIST_CAP = RESIST_CAP
local OVER_SMALL = 1000           -- up to this much over the cap: green (close enough)
local OVER_BIG   = 3000           -- more than this over the cap: red (clearly wasted)
local BAR_WAIT   = 2200           -- ms a bar may go without rising before it counts as stopped

local TICK = 250
local UPDATE_NAME = "FurysTankTools_Meter"
-- 1.0.25: 290 wide (was 260) for the wider digits of the header font.
local ROW_H, WIDTH, PAD = 22, 290, 8
local BLOCK_CAP = 90             -- block mitigation cap, percent

local win, box, hud, closeX
local rows = {}          -- key -> { name = label, value = label }
local order = {}         -- keys of the rows in use, top to bottom
local running = false
local meterFragment
local inInventory = false
local debugOn = false
local lastZero = {}      -- debug: what was last said per regen line

-- Bar watch: per power type, the last value seen and when it last went up.
local bars = {
    [POWERTYPE_STAMINA] = { last = 0, rose = 0 },
    [POWERTYPE_MAGICKA] = { last = 0, rose = 0 },
}

-- Block mitigation against its cap: white under, green at it, red over it (wasted).
local function BlockColor(value)
    local T = TT.Theme
    if value < BLOCK_CAP - 0.05 then return T.TEXT end
    if value <= BLOCK_CAP + 0.05 then return T.GOOD end
    return T.BAD
end

-- 47,816 -> "47.8k"
local function Short(n)
    if n >= 1000 then return string.format("%.1fk", n / 1000) end
    return tostring(zo_round(n))
end

local function Fmt(n)
    return ZO_CommaDelimitNumber(zo_round(n or 0))
end

local function ResistColor(value)
    local T = TT.Theme
    if value < RESIST_CAP then return T.TEXT end
    if value <= RESIST_CAP + OVER_SMALL then return T.GOOD end
    if value <= RESIST_CAP + OVER_BIG then return T.WARN end
    return T.BAD
end

-- How far each resistance is past the cap plus the "close enough" margin (0 when not), for the
-- Command Center tile.
function TT.ResistWaste()
    local physical = GetPlayerStat(STAT_PHYSICAL_RESIST)
    local spell = GetPlayerStat(STAT_SPELL_RESIST)
    return math.max(physical - RESIST_CAP, 0), math.max(spell - RESIST_CAP, 0), OVER_SMALL
end

-- True when this bar is below full and has not gone up for BAR_WAIT ms.
local function BarStopped(powerType, now)
    local bar = bars[powerType]
    local current, maximum = GetUnitPower("player", powerType)
    if bar.rose == 0 or current > bar.last or current >= maximum then bar.rose = now end
    bar.last = current
    return current < maximum and now - bar.rose > BAR_WAIT
end

local function DebugSay(key, text)
    if not debugOn or lastZero[key] == text then return end
    lastZero[key] = text
    TT.Msg(string.format("[%.1fs] %s", GetFrameTimeMilliseconds() / 1000, text))
end

local function SetRow(key, text, color)
    local row = rows[key]
    if not row then return end
    -- 1.0.17: only what changed since the last read is sent to the game.
    if row.text ~= text then
        row.text = text
        row.value:SetText(text)
    end
    if row.color ~= color then
        row.color = color
        TT.Theme.Paint(row.value, color)
    end
end

local function RegenRow(key, label, stat, powerType, now)
    local T = TT.Theme
    local value = GetPlayerStat(stat)
    local statZero = value <= 0
    local barStopped = TT.SV().meterWatchBar and BarStopped(powerType, now)
    if statZero or barStopped then
        SetRow(key, "Stopped", T.BAD)
    else
        SetRow(key, Fmt(value), T.TEXT)
    end
    DebugSay(key, string.format("%s: game number %s%s", label, Fmt(value),
        barStopped and ", bar not filling" or ""))
end

local function Update()
    local sv = TT.SV()
    local T = TT.Theme
    local now = GetFrameTimeMilliseconds()
    if not sv.meterOn and not sv.moving then
        box:SetHidden(true)
        closeX:SetHidden(true)
        return
    end
    if sv.meterResist then
        local physical = GetPlayerStat(STAT_PHYSICAL_RESIST)
        local spell = GetPlayerStat(STAT_SPELL_RESIST)
        SetRow("physical", Fmt(physical), ResistColor(physical))
        SetRow("spell", Fmt(spell), ResistColor(spell))
    end
    if sv.meterExtra then
        local _, maxHealth = GetUnitPower("player", POWERTYPE_HEALTH)
        SetRow("health", Fmt(maxHealth), T.TEXT)
        SetRow("critresist", Fmt(GetPlayerStat(STAT_CRITICAL_RESISTANCE)), T.TEXT)
    end
    if sv.meterBlock then
        local _, _, mitigation = GetAdvancedStatValue(ADVANCED_STAT_DISPLAY_TYPE_BLOCK_MITIGATION)
        local _, cost = GetAdvancedStatValue(ADVANCED_STAT_DISPLAY_TYPE_BLOCK_COST)
        SetRow("mitigation", string.format("%.1f%%", mitigation or 0), BlockColor(mitigation or 0))
        SetRow("cost", Fmt(cost), T.TEXT)
    end
    if sv.meterMitigation then
        local m = TT.Mitigation()
        SetRow("physStop", string.format("%.1f%% / %.1f%%", m.physOpen * 100, m.physBlock * 100), T.GOOD)
        SetRow("spellStop", string.format("%.1f%% / %.1f%%", m.spellOpen * 100, m.spellBlock * 100), T.GOOD)
        SetRow("physHit", Short(100000 * (1 - m.physOpen)) .. " / " .. Short(100000 * (1 - m.physBlock)), T.TEXT)
        SetRow("spellHit", Short(100000 * (1 - m.spellOpen)) .. " / " .. Short(100000 * (1 - m.spellBlock)), T.TEXT)
    end
    if sv.meterMissed then
        SetRow("missed", TT.MissedLine(false))
    end
    if sv.meterRegen then
        RegenRow("stamina", "Stamina regen", STAT_STAMINA_REGEN_COMBAT, POWERTYPE_STAMINA, now)
        RegenRow("magicka", "Magicka regen", STAT_MAGICKA_REGEN_COMBAT, POWERTYPE_MAGICKA, now)
    end
    local roleOk = not sv.meterTankOnly or TT.IsTankRole()
    local hide = not sv.moving and (not roleOk
        or (sv.meterCombatOnly and not IsUnitInCombat("player") and not TT.BoxesHeld()))
    box:SetHidden(hide or #order == 0)
    closeX:SetHidden(not (roleOk and sv.meterCombatOnly and TT.CloseXShown()))
end

-- Every line, with the part switch it belongs to, for the per-line switches in the settings.
TT.METER_LINES = {
    { key = "physical",   label = "Physical resist",   part = "meterResist" },
    { key = "spell",      label = "Spell resist",      part = "meterResist" },
    { key = "health",     label = "Max health",        part = "meterExtra" },
    { key = "critresist", label = "Crit resistance",   part = "meterExtra" },
    { key = "mitigation", label = "Block mitigation",  part = "meterBlock" },
    { key = "cost",       label = "Block cost",        part = "meterBlock" },
    { key = "physStop",   label = "Physical stopped",  part = "meterMitigation" },
    { key = "spellStop",  label = "Spell stopped",     part = "meterMitigation" },
    { key = "physHit",    label = "100k physical hit", part = "meterMitigation" },
    { key = "spellHit",   label = "100k spell hit",    part = "meterMitigation" },
    { key = "stamina",    label = "Stamina regen",     part = "meterRegen" },
    { key = "magicka",    label = "Magicka regen",     part = "meterRegen" },
}

local function Row(key, text, tip)
    -- A line turned off on its own in the settings (Meter lines) is left out.
    if TT.SV().meterHide[key] then return end
    local row = rows[key]
    if not row then
        local T = TT.Theme
        row = {}
        row.name = WINDOW_MANAGER:CreateControl("FurysTankTools_Meter" .. key .. "Name", box, CT_LABEL)
        row.name:SetFont("$(ANTIQUE_FONT)|18|soft-shadow-thin")
        T.Paint(row.name, T.SUB)
        row.value = WINDOW_MANAGER:CreateControl("FurysTankTools_Meter" .. key .. "Value", box, CT_LABEL)
        row.value:SetFont("$(ANTIQUE_FONT)|18|soft-shadow-thick")
        row.value:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
        T.Paint(row.value, T.TEXT)
        rows[key] = row
    end
    row.name:SetText(text)
    row.name:SetMouseEnabled(true)
    TT.Theme.Tip(row.name, tip)
    order[#order + 1] = key
    return row
end

-- Rebuilds the rows for the parts that are on.
local function Layout()
    local sv = TT.SV()
    for _, row in pairs(rows) do
        row.name:SetHidden(true)
        row.value:SetHidden(true)
    end
    order = {}
    -- 1.0.29: with the meter's switch off, no rows (unlocked to move, it shows its frame only).
    if not sv.meterOn then
        win:SetDimensions(WIDTH, PAD * 2)
        return
    end
    if sv.meterResist then
        Row("physical", "Physical resist", "Your physical resistance. The cap is 33,100 (50% less damage). White: under the cap. Green: at the cap. Yellow: over it. Red: far over it, so those stats are wasted.")
        Row("spell", "Spell resist", "Your spell resistance. The cap is 33,100 (50% less damage). White: under the cap. Green: at the cap. Yellow: over it. Red: far over it, so those stats are wasted.")
    end
    if sv.meterExtra then
        Row("health", "Max health", "Your maximum health right now, with all buffs.")
        Row("critresist", "Crit resistance", "Your critical resistance: it lowers the extra damage you take from critical hits.")
    end
    if sv.meterBlock then
        Row("mitigation", "Block mitigation", "How much of a hit your block stops, as the game's advanced stats show it. The cap is 90%. White: under the cap. Green: at the cap. Red: over it, so those stats are wasted.")
        Row("cost", "Block cost", "What one blocked hit costs you.")
    end
    if sv.meterMitigation then
        local both = " First number: not blocking. Second: blocking. Counts resistance, block, Major/Minor Protection and your defensive champion stars, like the tank page (/ftank)."
        Row("physStop", "Physical stopped", "How much of a physical, bleed, poison or disease hit you don't take." .. both)
        Row("spellStop", "Spell stopped", "How much of a flame, frost, shock or magic hit you don't take." .. both)
        Row("physHit", "100k physical hit", "What is left of a 100,000 physical hit." .. both)
        Row("spellHit", "100k spell hit", "What is left of a 100,000 spell hit." .. both)
    end
    if sv.meterMissed then
        Row("missed", "Missed blocks", TT.MissedTip)
    end
    if sv.meterRegen then
        Row("stamina", "Stamina regen", "Your stamina regen in combat. Red and Stopped when it is 0, for example while you block with stamina.")
        Row("magicka", "Magicka regen", "Your magicka regen in combat. Red and Stopped when it is 0, for example while you block with a destruction staff and Tri Focus.")
    end
    for index, key in ipairs(order) do
        local row = rows[key]
        local y = PAD + (index - 1) * ROW_H
        row.name:ClearAnchors()
        row.name:SetAnchor(TOPLEFT, box, TOPLEFT, PAD, y)
        row.value:ClearAnchors()
        row.value:SetAnchor(TOPRIGHT, box, TOPRIGHT, -PAD, y)
        row.name:SetHidden(false)
        row.value:SetHidden(false)
    end
    win:SetDimensions(WIDTH, PAD * 2 + #order * ROW_H)
end

local function StartLoop()
    if running then return end
    running = true
    EVENT_MANAGER:RegisterForUpdate(UPDATE_NAME, TICK, Update)
end

local function StopLoop()
    if not running then return end
    running = false
    EVENT_MANAGER:UnregisterForUpdate(UPDATE_NAME)
end

local function OnCombat()
    TT.RefreshMeter()
end

-- Applies the saved parts, look and place, and starts or stops the reading.
local Build
local PARTS = { "meterResist", "meterExtra", "meterBlock", "meterMitigation", "meterRegen", "meterMissed" }

-- Is any part of the meter turned on? (1.0.27)
function TT.MeterPartsOn()
    local sv = TT.SV()
    if not sv.meterOn then return false end   -- 1.0.29: the meter's own on/off switch
    for _, field in ipairs(PARTS) do
        if sv[field] then return true end
    end
    return false
end

function TT.RefreshMeter()
    local sv = TT.SV()
    TT.WatchAfterFight()
    -- 1.0.27: nothing is made until a part of the meter is turned on (or the boxes are unlocked)
    if not win then
        if not (sv.moving or TT.MeterPartsOn()) then return end
        Build()
    end
    Layout()
    -- Also on the inventory screen, so gear swaps show at once.
    local inventory = SCENE_MANAGER:GetScene("inventory")
    if sv.meterInventory and not inInventory then
        inventory:AddFragment(meterFragment)
        inInventory = true
    elseif not sv.meterInventory and inInventory then
        inventory:RemoveFragment(meterFragment)
        inInventory = false
    end
    local scale = sv.meterScale / 100
    win:SetScale(scale)
    -- Keep the whole box on screen, also at sizes above 100%.
    local halfW = WIDTH * scale / 2
    local halfH = win:GetHeight() * scale / 2
    local maxX = GuiRoot:GetWidth() / 2 - halfW
    local maxY = GuiRoot:GetHeight() / 2 - halfH
    sv.meterX = zo_clamp(sv.meterX, -maxX, maxX)
    sv.meterY = zo_clamp(sv.meterY, -maxY, maxY)
    win:ClearAnchors()
    win:SetAnchor(CENTER, GuiRoot, CENTER, sv.meterX, sv.meterY)
    win:SetMouseEnabled(sv.moving)
    win:SetMovable(sv.moving)
    -- 1.0.20: the shared floating panel look (Theme.lua, T.Hud): violet line on top, thin frame,
    -- and a violet frame with "Unlocked: drag to move" above it while the boxes are unlocked.
    hud.Set(sv.meterBg, sv.moving)

    local anyOn = #order > 0
    EVENT_MANAGER:UnregisterForEvent(UPDATE_NAME, EVENT_PLAYER_COMBAT_STATE)
    if anyOn and sv.meterCombatOnly then
        EVENT_MANAGER:RegisterForEvent(UPDATE_NAME, EVENT_PLAYER_COMBAT_STATE, OnCombat)
    end
    local needed = anyOn and (sv.moving or not sv.meterCombatOnly or IsUnitInCombat("player") or TT.BoxesHeld())
    if needed then StartLoop() else StopLoop() end
    Update()
end

local function OnMoveStop()
    local sv = TT.SV()
    local x, y = win:GetCenter()
    local cx, cy = GuiRoot:GetCenter()
    sv.meterX, sv.meterY = zo_round(x - cx), zo_round(y - cy)
    TT.RefreshMeter()
end

-- /ftank debug: prints the regen numbers to chat every time they change between zero and not
-- zero (and when the bar stops filling), so a block test shows what the game reports.
function TT.MeterDebug()
    debugOn = not debugOn
    lastZero = {}
    if debugOn then
        TT.Msg("Debug on: regen changes are printed to chat. Turn on Regen in the meter first. Type /ftank debug again to stop.")
        TT.Msg(string.format("Now: stamina regen %s (idle %s), magicka regen %s (idle %s).",
            Fmt(GetPlayerStat(STAT_STAMINA_REGEN_COMBAT)), Fmt(GetPlayerStat(STAT_STAMINA_REGEN_IDLE)),
            Fmt(GetPlayerStat(STAT_MAGICKA_REGEN_COMBAT)), Fmt(GetPlayerStat(STAT_MAGICKA_REGEN_IDLE))))
    else
        TT.Msg("Debug off.")
    end
end

-- Made the first time a part is turned on or the boxes are unlocked (1.0.27; before, at load).
Build = function()
    local T = TT.Theme
    win = WINDOW_MANAGER:CreateTopLevelWindow("FurysTankTools_Meter")
    win:SetClampedToScreen(true)
    win:SetHandler("OnMoveStop", OnMoveStop)
    box = WINDOW_MANAGER:CreateControl("FurysTankTools_MeterBox", win, CT_CONTROL)
    box:SetAnchorFill(win)
    hud = T.Hud("FurysTankTools_Meter", box)
    closeX = TT.AddCloseX(box, "FurysTankTools_MeterClose")

    -- Only on the game screen (with or without the mouse cursor), never in menus.
    local fragment = ZO_HUDFadeSceneFragment:New(win)
    HUD_SCENE:AddFragment(fragment)
    HUD_UI_SCENE:AddFragment(fragment)
    meterFragment = fragment
end

function TT.InitMeter()
    TT.RefreshMeter()
end
