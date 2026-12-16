-- SurvivalMode_StatusBars.lua
-- The on-screen bars. Every element is its OWN top-level window, so each one
-- can be dragged anywhere and resized on its own:
--   * Hunger bar, Thirst bar, Fatigue bar  (full = good, empty = critical)
--   * Held-items bar: how many meals / drinks / potions you can still use,
--     as numbers (2/5) or as icons (full icons = held, greyed icons = free slots)
-- Position and size of each are saved (sv.settings.barLayout[key]). Drag a
-- window to move it; drag its edge to resize it (when the game supports the
-- resize handle) or use the width/height sliders in the settings. "Lock bars"
-- freezes both. Icons on the bars can be hidden in the settings.
--
-- Built on ESO's native CT_STATUSBAR (the type the game's own health bars use).

SurvivalMode = SurvivalMode or {}
local RN = SurvivalMode

local StatusBars = {}
RN.StatusBars = StatusBars

-- ============================================================
-- Hover tooltips. ZO_Tooltip is the keyboard/mouse tooltip; with the gamepad
-- interface active it can be uninitialised and InitializeTooltip then throws,
-- so both helpers are pcall-wrapped.
-- ============================================================
local function SafeShowTooltip(owner, offsetY, text)
    pcall(function()
        InitializeTooltip(ZO_Tooltip, owner, TOPLEFT, 0, offsetY)
        ZO_Tooltip:AddLine(text or "", "", 1, 1, 1)
    end)
end
local function SafeClearTooltip()
    pcall(ClearTooltip, ZO_Tooltip)
end

-- ============================================================
-- LOOK
-- ============================================================
local FRAME_COLOR = { r = 0.77, g = 0.69, b = 0.47, a = 0.8 }
local TRACK_COLOR = { r = 0.02, g = 0.02, b = 0.03, a = 0.65 }
local TEXT_COLOR  = { r = 0.93, g = 0.89, b = 0.76 }   -- warm parchment white
local TEXT_EMPTY  = { r = 0.55, g = 0.55, b = 0.55 }   -- nothing in stock
local ICON_PATH   = "SurvivalMode/textures/icons/"
local ICON_GAP    = 4

local NEEDS = { "hunger", "thirst", "fatigue" }
local NEED_COLORS = {
    hunger  = { r = 0.66, g = 0.36, b = 0.26 },  -- rusty brick
    thirst  = { r = 0.33, g = 0.52, b = 0.64 },  -- dusty steel blue
    fatigue = { r = 0.55, g = 0.62, b = 0.40 },  -- sage green
}
-- Default position / size of every window (x, y from the top-left of the
-- screen; w, h in pixels). h is the bar thickness incl. icon.
local DEFAULT_LAYOUT = {
    hunger  = { x = 16, y = 220, w = 150, h = 20 },
    thirst  = { x = 16, y = 248, w = 150, h = 20 },
    fatigue = { x = 16, y = 276, w = 150, h = 20 },
    held    = { x = 16, y = 304, w = 190, h = 20 },
}
local KEYS = { "hunger", "thirst", "fatigue", "held" }
local MIN_W, MIN_H, MAX_W, MAX_H = 40, 10, 800, 80

local wins = {}          -- key -> { window, tooltipText, ... }
local heldLabel
local heldIcons = { food = {}, drink = {}, potion = {} }   -- icon-view textures, created on demand
local HELD_ICON_FILES = { food = "Hunger", drink = "Thirst", potion = "Potion" }
local MAX_HELD_ICONS = 10   -- icon view needs a cap of 10 or less per category
local _initialized, _shown = false, false
local _inCombat = false   -- tracked from EVENT_PLAYER_COMBAT_STATE, used by the hide-in-combat option

-- ============================================================
-- Layout storage
-- ============================================================
local function Layout(sv, key)
    sv.settings.barLayout = sv.settings.barLayout or {}
    local d = DEFAULT_LAYOUT[key]
    local l = sv.settings.barLayout[key]
    if not l then
        l = { x = d.x, y = d.y, w = d.w, h = d.h }
        sv.settings.barLayout[key] = l
    end
    l.x, l.y = l.x or d.x, l.y or d.y
    l.w = math.max(MIN_W, math.min(MAX_W, l.w or d.w))
    l.h = math.max(MIN_H, math.min(MAX_H, l.h or d.h))
    return l
end

StatusBars.GetLayout = Layout
StatusBars.DEFAULT_LAYOUT = DEFAULT_LAYOUT

local function NeedColor(sv, key)
    local c = sv.settings.statusBarColors and sv.settings.statusBarColors[key]
    return c or NEED_COLORS[key]
end

local function ShowIcons(sv) return sv.settings.barsShowIcons ~= false end

-- ============================================================
-- Building blocks
-- ============================================================
-- icon + dark track with gold frame + (optional digestion/rest preview) + fill
local function BuildBarParts(parent, iconFile, withPreview)
    local icon = WINDOW_MANAGER:CreateControl(nil, parent, CT_TEXTURE)
    icon:SetTexture(iconFile)

    local backdrop = WINDOW_MANAGER:CreateControl(nil, parent, CT_BACKDROP)
    backdrop:SetCenterColor(TRACK_COLOR.r, TRACK_COLOR.g, TRACK_COLOR.b, TRACK_COLOR.a)
    backdrop:SetEdgeColor(FRAME_COLOR.r, FRAME_COLOR.g, FRAME_COLOR.b, FRAME_COLOR.a)
    backdrop:SetEdgeTexture("EsoUI/Art/Tooltips/UI-Tooltip-Border.dds", 32, 4, 4)
    backdrop:SetInsets(1, 1, -1, -1)

    -- Preview: a second bar created BEFORE the real one so it draws behind it.
    -- Its value is "where the bar will end up", so only the part beyond the
    -- real fill shows (digesting food, or fatigue recovering while resting).
    local preview
    if withPreview then
        preview = WINDOW_MANAGER:CreateControl(nil, backdrop, CT_STATUSBAR)
        preview:SetAnchor(CENTER, backdrop, CENTER, 0, 0)
        preview:SetMinMax(0, 100)
        preview:SetValue(0)
        preview:SetHidden(true)
    end

    local bar = WINDOW_MANAGER:CreateControl(nil, backdrop, CT_STATUSBAR)
    bar:SetAnchor(CENTER, backdrop, CENTER, 0, 0)
    bar:SetMinMax(0, 100)
    bar:SetValue(100)

    return { icon = icon, backdrop = backdrop, bar = bar, preview = preview }
end

-- Positions one bar row inside `parent`, y pixels from its top, w x h in size.
local function LayoutBarParts(parts, parent, y, w, h, showIcon)
    local barLeft = showIcon and (h + ICON_GAP) or 0
    local barW = math.max(10, w - barLeft)
    local barH = math.max(8, math.floor(h * 0.55 + 0.5))
    parts.icon:SetHidden(not showIcon)
    parts.icon:ClearAnchors()
    parts.icon:SetAnchor(TOPLEFT, parent, TOPLEFT, 0, y)
    parts.icon:SetDimensions(h, h)
    parts.backdrop:ClearAnchors()
    parts.backdrop:SetAnchor(TOPLEFT, parent, TOPLEFT, barLeft, y + math.floor((h - barH) / 2))
    parts.backdrop:SetDimensions(barW, barH)
    parts.bar:SetDimensions(barW - 2, barH - 2)
    if parts.preview then parts.preview:SetDimensions(barW - 2, barH - 2) end
end

local function SaveGeometry(key)
    local sv = RN.SavedVars
    if not sv then return end
    local w = wins[key].window
    local l = Layout(sv, key)
    l.x, l.y = w:GetLeft(), w:GetTop()
    return l
end

-- Creates the top-level window every element lives in: draggable, resizable,
-- tooltip on hover, geometry saved when you let go.
local function CreateWindow(key)
    local w = WINDOW_MANAGER:CreateTopLevelWindow(RN.NAME .. "_Bar_" .. key)
    w:SetMouseEnabled(true)
    w:SetClampedToScreen(true)
    w:SetDimensionConstraints(MIN_W, MIN_H, MAX_W, MAX_H)
    w:SetHidden(true)
    w:SetHandler("OnMoveStop", function() SaveGeometry(key) end)
    w:SetHandler("OnResizeStop", function()
        local sv = RN.SavedVars
        local l = SaveGeometry(key)
        if l then
            l.w = math.max(MIN_W, math.min(MAX_W, w:GetWidth()))
            l.h = math.max(MIN_H, math.min(MAX_H, w:GetHeight()))
            StatusBars.ApplyLayout(sv)
        end
    end)
    w:SetHandler("OnMouseEnter", function(self)
        SafeShowTooltip(self, self:GetHeight() + 4, wins[key] and wins[key].tooltipText)
    end)
    w:SetHandler("OnMouseExit", function() SafeClearTooltip() end)
    return w
end

-- ============================================================
-- Initialize
-- ============================================================
function StatusBars.Initialize()
    local sv = RN.SavedVars

    for _, key in ipairs(NEEDS) do
        local win = CreateWindow(key)
        local parts = BuildBarParts(win, RN.STATUS_ICON_PATHS[key], true)
        wins[key] = { window = win, parts = parts, tooltipText = "" }
    end

    -- Held-items bar: no background. Either one text label (icon + held/limit
    -- for food, drink, potion) or a row of real icons (see UpdateHeld).
    do
        local win = CreateWindow("held")
        heldLabel = WINDOW_MANAGER:CreateControl(nil, win, CT_LABEL)
        heldLabel:SetAnchor(LEFT, win, LEFT, 0, 0)
        wins.held = { window = win, tooltipText = "" }
    end

    _inCombat = IsUnitInCombat("player") and true or false
    EVENT_MANAGER:RegisterForEvent(RN.NAME .. "_BarsCombat", EVENT_PLAYER_COMBAT_STATE, function(_, inCombat)
        _inCombat = inCombat and true or false
        if sv.settings.barsHideInCombat then StatusBars.Refresh(sv) end
    end)

    StatusBars.ApplyLayout(sv)
    StatusBars.ApplyDisplaySettings(sv)
    _initialized = true
    EVENT_MANAGER:RegisterForUpdate(RN.NAME .. "_DigestionPreview", 100, StatusBars.UpdatePreview)
end

-- ============================================================
-- Geometry / look settings
-- ============================================================
-- Applies saved position + size to every window and re-lays-out its contents.
function StatusBars.ApplyLayout(sv)
    sv = sv or RN.SavedVars
    local showIcon = ShowIcons(sv)
    for _, key in ipairs(KEYS) do
        local b = wins[key]
        if b then
            local l = Layout(sv, key)
            b.window:ClearAnchors()
            b.window:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, l.x, l.y)
            b.window:SetDimensions(l.w, l.h)
            if b.parts then
                LayoutBarParts(b.parts, b.window, 0, l.w, l.h, showIcon)
            end
        end
    end
    -- held label font follows the bar height
    if heldLabel then
        local size = math.max(8, math.min(40, math.floor(Layout(sv, "held").h * 0.62)))
        StatusBars._heldFontSize = size
        heldLabel:SetFont(string.format("$(BOLD_FONT)|%d|soft-shadow-thick", size))
    end
    StatusBars.Refresh(sv)
end

-- Opacity, lock state, icon visibility.
function StatusBars.ApplyDisplaySettings(sv)
    local locked = sv.settings.barsLocked == true
    for _, key in ipairs(KEYS) do
        local b = wins[key]
        if b then
            b.window:SetAlpha(sv.settings.statusBarsOpacity or 1.0)
            b.window:SetMovable(not locked)
            if b.window.SetResizeHandleSize then
                pcall(b.window.SetResizeHandleSize, b.window, locked and 0 or 6)
            end
        end
    end
    if _initialized then StatusBars.ApplyLayout(sv) end
end

-- Puts every window back to its default position and size.
function StatusBars.ResetLayout(sv)
    sv.settings.barLayout = nil
    StatusBars.ApplyLayout(sv)
end

function StatusBars.SetShown(shown)
    _shown = shown and true or false
    if not _initialized then return end
    StatusBars.Refresh(RN.SavedVars)
end

-- ============================================================
-- Refresh
-- ============================================================
local function UpdateNeedBars(sv)
    for _, key in ipairs(NEEDS) do
        local b = wins[key]
        local value = sv.needs[key]
        b.parts.bar:SetValue(value)
        local c = NeedColor(sv, key)
        b.parts.bar:SetColor(c.r, c.g, c.b, 1)

        local text = string.format("%s: %d\n%s", key:sub(1, 1):upper() .. key:sub(2),
            math.floor(value), RN.Feedback.GetBandMessage(key, value))
        local pool = (key ~= "fatigue" and sv.digestion and sv.digestion[key]) or 0
        if pool >= 1 then
            text = text .. string.format("\nDigesting: +%d (to %d)", math.floor(pool + 0.5),
                math.floor(math.min(100, value + pool) + 0.5))
        end
        if key == "fatigue" and sv.settings.showRestIndicator ~= false and RN.Rest and RN.Rest.GetRestState then
            local rest = RN.Rest.GetRestState(sv)
            if rest.restoring and rest.full then
                text = text .. string.format("\nSleeping: fully rested in about %d seconds", math.ceil(rest.secondsLeft or 0))
            elseif rest.restoring then
                text = text .. string.format("\nResting: about +%d per minute", math.floor((rest.perSecond or 0) * 60 + 0.5))
            end
        end
        b.tooltipText = text
        b.window:SetHidden(not _shown)
    end
end

local function HideHeldIcons()
    for _, list in pairs(heldIcons) do
        for _, t in ipairs(list) do t:SetHidden(true) end
    end
end

-- Icon view: one icon per held slot. Full icon = an item you can still use,
-- greyed icon = a free slot up to the cap. Needs a cap of MAX_HELD_ICONS or
-- less for every shown category; returns false if it can't be drawn (the
-- caller then falls back to numbers).
local function DrawHeldIcons(sv, cats)
    local total = 0
    for _, c in ipairs(cats) do
        c.slots = (c.cap > 0) and c.cap or c.o.held
        if c.slots > MAX_HELD_ICONS then return false end
        total = total + c.slots
    end
    local b = wins.held
    local l = Layout(sv, "held")
    local gap = math.max(6, math.floor(l.h * 0.5))
    local size = math.max(8, math.min(l.h, math.floor((l.w - gap * (#cats - 1)) / math.max(1, total))))
    local x = 0
    for _, c in ipairs(cats) do
        local list = heldIcons[c.key]
        for i = 1, c.slots do
            local t = list[i]
            if not t then
                t = WINDOW_MANAGER:CreateControl(nil, b.window, CT_TEXTURE)
                t:SetTexture(ICON_PATH .. HELD_ICON_FILES[c.key] .. ".dds")
                list[i] = t
            end
            local full = i <= c.o.held
            t:ClearAnchors()
            t:SetAnchor(LEFT, b.window, LEFT, x, 0)
            t:SetDimensions(size, size)
            t:SetDesaturation(full and 0 or 1)
            t:SetAlpha(full and 1 or 0.3)
            t:SetHidden(false)
            x = x + size + 2
        end
        for i = c.slots + 1, #list do list[i]:SetHidden(true) end
        x = x + gap - 2
    end
    return true
end

local function UpdateHeld(sv)
    local b = wins.held
    if not (_shown and sv.settings.showCreditIndicator ~= false and RN.Food) then
        b.window:SetHidden(true)
        return
    end
    b.window:SetHidden(false)

    local sum = RN.Food.GetSummary(sv)
    local foodRule = RN.Food.IsRuleActive(sv)
    local size = StatusBars._heldFontSize or 13
    local icons = ShowIcons(sv)

    local cats = {}
    if foodRule then
        cats[#cats + 1] = { key = "food",  o = sum.food,  cap = sum.cap }
        cats[#cats + 1] = { key = "drink", o = sum.drink, cap = sum.cap }
    end
    cats[#cats + 1] = { key = "potion", o = sum.potion, cap = sum.potionCap }

    local drewIcons = false
    if sv.settings.heldBarIcons == true then
        drewIcons = DrawHeldIcons(sv, cats)
    end
    if drewIcons then
        heldLabel:SetHidden(true)
    else
        HideHeldIcons()
        heldLabel:SetHidden(false)

        local function Mark(iconName, letter)
            if icons then
                return string.format("|t%d:%d:%s%s.dds|t", size + 2, size + 2, ICON_PATH, iconName)
            end
            return letter
        end
        local function Part(mark, o, cap)
            return (cap > 0) and string.format("%s %d/%d", mark, o.held, cap) or string.format("%s %d", mark, o.count)
        end

        local parts, total = {}, 0
        if foodRule then
            parts[#parts + 1] = Part(Mark("Hunger", "F"), sum.food, sum.cap)
            parts[#parts + 1] = Part(Mark("Thirst", "D"), sum.drink, sum.cap)
            total = total + sum.food.count + sum.drink.count
        end
        parts[#parts + 1] = Part(Mark("Potion", "P"), sum.potion, sum.potionCap)
        total = total + sum.potion.count
        heldLabel:SetText(table.concat(parts, "   "))
        local c = (total == 0) and TEXT_EMPTY or TEXT_COLOR
        heldLabel:SetColor(c.r, c.g, c.b, 1)
    end

    local function Line(label, o, cap)
        local sources = {}
        for _, src in ipairs({ "cooked", "brewed", "bought", "found" }) do
            if (o[src] or 0) > 0 then sources[#sources + 1] = o[src] .. " " .. src end
        end
        if (o.parked or 0) > 0 then sources[#sources + 1] = o.parked .. " stored away" end
        return string.format("%s: %d held%s, %d valid in stock (%s)", label, o.held,
            cap > 0 and (" of " .. cap) or "", o.count,
            #sources > 0 and table.concat(sources, ", ") or "none")
    end
    local lines = { "Items held" }
    if foodRule then
        lines[#lines + 1] = Line("Food", sum.food, sum.cap)
        lines[#lines + 1] = Line("Drink", sum.drink, sum.cap)
    end
    lines[#lines + 1] = Line("Potions", sum.potion, sum.potionCap)
    lines[#lines + 1] = sum.cap > 0 and string.format("Held limit: %d each", sum.cap) or "Held limit: unlimited"
    lines[#lines + 1] = ""
    lines[#lines + 1] = "Food, drink and potions only count if you cooked/brewed them yourself (or bought/found them, if enabled)."
    lines[#lines + 1] = "Held drops by 1 for every meal you eat and refills only the next time you craft, buy or find something."
    b.tooltipText = table.concat(lines, "\n")
end

function StatusBars.Refresh(sv)
    if not _initialized then return end
    local active = _shown and sv.settings.statusBarsEnabled
        and not (sv.settings.barsHideInCombat and _inCombat)
    if not active then
        for _, key in ipairs(KEYS) do wins[key].window:SetHidden(true) end
        return
    end
    UpdateNeedBars(sv)
    StatusBars.UpdatePreview()
    UpdateHeld(sv)
end

-- ============================================================
-- Preview (digestion on hunger/thirst, recovery on fatigue)
-- ============================================================
local function Lighten(c)
    return c.r + (1 - c.r) * 0.55, c.g + (1 - c.g) * 0.55, c.b + (1 - c.b) * 0.55
end

-- Called from Refresh, right after eating, and from a 100 ms timer that drives
-- the gentle pulse and the "few seconds after eating" timeout. Mode (Settings):
-- "always" = the whole time food is being digested, "few" = only for
-- digestionPreviewSeconds after eating, "off".
function StatusBars.UpdatePreview()
    if not _initialized then return end
    local sv = RN.SavedVars
    if not sv or not sv.settings.statusBarsEnabled then return end

    local mode = sv.settings.digestionPreviewMode or "always"
    local seconds = sv.settings.digestionPreviewSeconds or 10
    local sinceMeal = (GetGameTimeMilliseconds() - ((RN.Food and RN.Food.lastMealMs) or -1e9)) / 1000
    local pulse = 0.55 + 0.35 * math.sin(GetGameTimeMilliseconds() / 350)

    for _, key in ipairs(NEEDS) do
        local preview = wins[key].parts.preview
        local target
        if key == "fatigue" then
            -- Resting: sleeping shows the full bar (the restore is on its way);
            -- seated / standing still shows where it will be in a minute.
            local rest = sv.settings.showRestIndicator ~= false and RN.Rest and RN.Rest.GetRestState and RN.Rest.GetRestState(sv)
            if rest and rest.restoring then
                target = rest.full and 100 or math.min(100, sv.needs.fatigue + (rest.perSecond or 0) * 60)
            end
        else
            local pool = sv.digestion and sv.digestion[key] or 0
            if pool >= 1 and mode ~= "off" and (mode == "always" or sinceMeal <= seconds) then
                target = math.min(100, sv.needs[key] + pool)
            end
        end

        if target and target - sv.needs[key] >= 1 then
            local r, g, b = Lighten(NeedColor(sv, key))
            preview:SetValue(target)
            preview:SetColor(r, g, b, pulse)
            preview:SetHidden(false)
        else
            preview:SetHidden(true)
        end
    end
end
