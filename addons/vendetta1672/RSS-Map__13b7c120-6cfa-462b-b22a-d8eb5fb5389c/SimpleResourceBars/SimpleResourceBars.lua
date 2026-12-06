-- Simple Resource Bars
-- Stacked Health / Magicka / Stamina bars with "current / max" and percentage text.
-- Works with keyboard (PC/Mac) and gamepad (console) UI. Settings use LibHarvensAddonSettings if installed.

SimpleResourceBars = {}
local SRB = SimpleResourceBars
SRB.name = "SimpleResourceBars"

-- Power types (newer API names, with fallbacks for older ones)
local HEALTH  = COMBAT_MECHANIC_FLAGS_HEALTH  or POWERTYPE_HEALTH
local MAGICKA = COMBAT_MECHANIC_FLAGS_MAGICKA or POWERTYPE_MAGICKA
local STAMINA = COMBAT_MECHANIC_FLAGS_STAMINA or POWERTYPE_STAMINA

local ORDER = { HEALTH, MAGICKA, STAMINA }
local KEYS  = { [HEALTH] = "health", [MAGICKA] = "magicka", [STAMINA] = "stamina" }

local defaults = {
    width = 330,
    height = 26,
    spacing = 2,
    offsetX = 0,
    offsetY = 320,
    fontSize = 18,
    showValues = true,
    showPercent = true,
    showShield = true,
    hideDefaultBars = true,
    unlocked = false,
    showTickBar = true,
    showTarget = true,
    hideDefaultTarget = true,
    targetColorByReaction = false,
    targetShowClass = true,
    targetShowRank = true,
    targetWidth = 330,
    targetOffsetX = 0,
    targetOffsetY = -400,
    tickPositions = {},  -- ["@account"]["character"] = { left, top }
    colors = {
        health     = { 0.58, 0.10, 0.10, 1 },
        magicka    = { 0.13, 0.27, 0.62, 1 },
        stamina    = { 0.20, 0.52, 0.13, 1 },
        shield     = { 0.85, 0.85, 0.95, 0.55 },
        background = { 0.06, 0.06, 0.06, 0.85 },
        border     = { 0, 0, 0, 1 },
    },
}
SRB.defaults = defaults

---------------------------------------------------------------------------
-- Helpers
---------------------------------------------------------------------------
local function FormatNumber(n)
    n = zo_round(n or 0)
    if ZO_CommaDelimitNumber then
        return ZO_CommaDelimitNumber(n)
    end
    return tostring(n)
end

local function Font(size)
    return string.format("$(BOLD_FONT)|%d|soft-shadow-thick", size)
end

---------------------------------------------------------------------------
-- Building the UI
---------------------------------------------------------------------------
local function CreateLabel(name, parent, align)
    local label = WINDOW_MANAGER:CreateControl(name, parent, CT_LABEL)
    label:SetColor(1, 1, 1, 1)
    label:SetHorizontalAlignment(align)
    label:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    label:SetDrawLevel(5)
    return label
end

local function CreateBar(parent, key)
    local base = "SimpleResourceBars_" .. key
    local bar = { key = key, current = 0, max = 1, shieldValue = 0 }

    -- Border + background
    local bg = WINDOW_MANAGER:CreateControl(base .. "BG", parent, CT_BACKDROP)
    bg:SetEdgeTexture("", 1, 1, 1, 0)
    bar.bg = bg

    -- Main fill
    local fill = WINDOW_MANAGER:CreateControl(base .. "Fill", bg, CT_STATUSBAR)
    fill:SetAnchor(TOPLEFT, bg, TOPLEFT, 1, 1)
    fill:SetAnchor(BOTTOMRIGHT, bg, BOTTOMRIGHT, -1, -1)
    fill:SetMinMax(0, 1)
    fill:SetValue(1)
    fill:SetDrawLevel(1)
    bar.fill = fill

    -- Damage shield overlay (health only)
    if key == "health" then
        local shield = WINDOW_MANAGER:CreateControl(base .. "Shield", bg, CT_STATUSBAR)
        shield:SetAnchor(TOPLEFT, bg, TOPLEFT, 1, 1)
        shield:SetAnchor(BOTTOMRIGHT, bg, BOTTOMRIGHT, -1, -1)
        shield:SetMinMax(0, 1)
        shield:SetValue(0)
        shield:SetDrawLevel(2)
        bar.shield = shield
    end

    bar.valueLabel   = CreateLabel(base .. "Value", bg, TEXT_ALIGN_LEFT)
    bar.valueLabel:SetAnchor(LEFT, bg, LEFT, 8, 0)
    bar.percentLabel = CreateLabel(base .. "Percent", bg, TEXT_ALIGN_RIGHT)
    bar.percentLabel:SetAnchor(RIGHT, bg, RIGHT, -8, 0)

    return bar
end

function SRB:CreateUI()
    local window = WINDOW_MANAGER:CreateTopLevelWindow("SimpleResourceBars_Window")
    window:SetClampedToScreen(true)
    window:SetHandler("OnMoveStop", function(control)
        local x, y = control:GetCenter()
        local cx, cy = GuiRoot:GetCenter()
        self.sv.offsetX = zo_round(x - cx)
        self.sv.offsetY = zo_round(y - cy)
    end)
    self.window = window

    -- Outline shown only while unlocked so you can see what you're dragging
    local moveBox = WINDOW_MANAGER:CreateControl("SimpleResourceBars_MoveBox", window, CT_BACKDROP)
    moveBox:SetAnchorFill(window)
    moveBox:SetCenterColor(1, 1, 1, 0.08)
    moveBox:SetEdgeColor(1, 0.8, 0, 1)
    moveBox:SetEdgeTexture("", 1, 1, 2, 0)
    moveBox:SetDrawLevel(10)
    self.moveBox = moveBox

    self.bars = {}
    for _, powerType in ipairs(ORDER) do
        self.bars[powerType] = CreateBar(window, KEYS[powerType])
    end

    -- Only show on the HUD (hidden in menus, map, inventory, etc.)
    local fragment = ZO_HUDFadeSceneFragment:New(window)
    HUD_SCENE:AddFragment(fragment)
    HUD_UI_SCENE:AddFragment(fragment)
    self.fragment = fragment
end

---------------------------------------------------------------------------
-- Layout / appearance (re-run whenever a setting changes)
---------------------------------------------------------------------------
function SRB:ApplyLayout()
    local sv = self.sv
    local w, h, gap = sv.width, sv.height, sv.spacing

    local window = self.window
    window:SetDimensions(w, h * 3 + gap * 2)
    window:ClearAnchors()
    window:SetAnchor(CENTER, GuiRoot, CENTER, sv.offsetX, sv.offsetY)
    window:SetMouseEnabled(sv.unlocked)
    window:SetMovable(sv.unlocked)
    self.moveBox:SetHidden(not sv.unlocked)

    local bgc, bdc = sv.colors.background, sv.colors.border
    for i, powerType in ipairs(ORDER) do
        local bar = self.bars[powerType]
        local bg = bar.bg
        bg:ClearAnchors()
        bg:SetAnchor(TOPLEFT, window, TOPLEFT, 0, (i - 1) * (h + gap))
        bg:SetDimensions(w, h)
        bg:SetCenterColor(unpack(bgc))
        bg:SetEdgeColor(unpack(bdc))

        bar.fill:SetColor(unpack(sv.colors[bar.key]))
        if bar.shield then
            bar.shield:SetColor(unpack(sv.colors.shield))
            bar.shield:SetHidden(not sv.showShield)
        end

        local font = Font(sv.fontSize)
        bar.valueLabel:SetFont(font)
        bar.percentLabel:SetFont(font)
        bar.valueLabel:SetHidden(not sv.showValues)
        bar.percentLabel:SetHidden(not sv.showPercent)
    end

    self:ApplyDefaultBarVisibility()
    self:RefreshAll()
    if self.Tick and self.Tick.control then self.Tick.ApplyLayout() end
    if self.Target and self.Target.window then self.Target.ApplyLayout() end
end

---------------------------------------------------------------------------
-- Updating values
---------------------------------------------------------------------------
function SRB:UpdateLabels(powerType)
    local bar = self.bars[powerType]
    local text = FormatNumber(bar.current) .. " / " .. FormatNumber(bar.max)
    if bar.shield and self.sv.showShield and bar.shieldValue > 0 then
        text = text .. "  (+" .. FormatNumber(bar.shieldValue) .. ")"
    end
    bar.valueLabel:SetText(text)

    local pct = 0
    if bar.max > 0 then pct = zo_round(bar.current / bar.max * 100) end
    bar.percentLabel:SetText(pct .. "%")
end

function SRB:UpdatePower(powerType, current, max)
    local bar = self.bars and self.bars[powerType]
    if not bar then return end
    if current == nil or max == nil then
        current, max = GetUnitPower("player", powerType)
    end
    if not max or max <= 0 then max = 1 end

    bar.current, bar.max = current, max
    ZO_StatusBar_SmoothTransition(bar.fill, current, max)

    if bar.shield then
        bar.shield:SetMinMax(0, max)
        bar.shield:SetValue(zo_min(bar.shieldValue, max))
    end
    self:UpdateLabels(powerType)
end

function SRB:UpdateShield()
    local bar = self.bars and self.bars[HEALTH]
    if not bar then return end
    local value = GetUnitAttributeVisualizerEffectInfo("player", ATTRIBUTE_VISUAL_POWER_SHIELDING, STAT_MITIGATION, ATTRIBUTE_HEALTH, HEALTH)
    bar.shieldValue = value or 0
    bar.shield:SetMinMax(0, bar.max)
    bar.shield:SetValue(zo_min(bar.shieldValue, bar.max))
    self:UpdateLabels(HEALTH)
end

function SRB:RefreshAll()
    for _, powerType in ipairs(ORDER) do
        self:UpdatePower(powerType)
    end
    self:UpdateShield()
end

---------------------------------------------------------------------------
-- Hide / show the game's own attribute bars
---------------------------------------------------------------------------
function SRB:ApplyDefaultBarVisibility()
    local hide = self.sv.hideDefaultBars
    local frag = PLAYER_ATTRIBUTE_BARS_FRAGMENT
    if frag then
        self.removedFrom = self.removedFrom or {}
        for _, scene in ipairs({ HUD_SCENE, HUD_UI_SCENE }) do
            if hide then
                if not self.removedFrom[scene] then
                    scene:RemoveFragment(frag)
                    self.removedFrom[scene] = true
                end
            elseif self.removedFrom[scene] then
                scene:AddFragment(frag)
                self.removedFrom[scene] = nil
            end
        end
    end
    if ZO_PlayerAttribute then
        ZO_PlayerAttribute:SetHidden(hide)
    end
end

---------------------------------------------------------------------------
-- Settings menu (LibHarvensAddonSettings works on both PC and console)
---------------------------------------------------------------------------
function SRB:CreateSettings()
    local LHAS = LibHarvensAddonSettings
    if not LHAS then return end

    local realPanel = LHAS:AddAddon("Simple Resource Bars", { allowDefaults = true, allowRefresh = true })
    if not realPanel then
        SRB.ShowNotice("Simple Resource Bars: the settings library refused to create a menu.")
        return
    end
    -- Wrapper: if one setting type isn't supported on this platform, skip it instead of failing
    local panel = {}
    function panel:AddSetting(def)
        local ok, err = pcall(realPanel.AddSetting, realPanel, def)
        if not ok then
            SRB.ShowNotice("Simple Resource Bars: skipped setting '" .. tostring(def.label) .. "': " .. tostring(err), 20)
        end
    end
    local sv = self.sv
    local function refresh() SRB:ApplyLayout() end

    local function Section(label)
        panel:AddSetting({ type = LHAS.ST_SECTION, label = label })
    end
    local function Slider(label, key, min, max, step)
        panel:AddSetting({
            type = LHAS.ST_SLIDER, label = label, min = min, max = max, step = step,
            default = defaults[key],
            getFunction = function() return sv[key] end,
            setFunction = function(v) sv[key] = v; refresh() end,
        })
    end
    local function Checkbox(label, key, tooltip)
        panel:AddSetting({
            type = LHAS.ST_CHECKBOX, label = label, tooltip = tooltip,
            default = defaults[key],
            getFunction = function() return sv[key] end,
            setFunction = function(v) sv[key] = v; refresh() end,
        })
    end
    local function Color(label, key)
        panel:AddSetting({
            type = LHAS.ST_COLOR, label = label,
            default = defaults.colors[key],
            getFunction = function() return unpack(sv.colors[key]) end,
            setFunction = function(r, g, b, a) sv.colors[key] = { r, g, b, a or 1 }; refresh() end,
        })
    end

    Section("Position & Size")
    Slider("Horizontal position", "offsetX", -1200, 1200, 5)
    Slider("Vertical position", "offsetY", -700, 700, 5)
    Slider("Bar width", "width", 150, 700, 5)
    Slider("Bar height", "height", 12, 50, 1)
    Slider("Space between bars", "spacing", 0, 12, 1)
    Slider("Text size", "fontSize", 12, 32, 1)

    Section("Display")
    Checkbox("Show current / max", "showValues")
    Checkbox("Show percentage", "showPercent")
    Checkbox("Show damage shields", "showShield")
    Checkbox("Hide default attribute bars", "hideDefaultBars")
    Checkbox("Unlock (drag with mouse, PC only)", "unlocked")

    Section("Colors")
    Color("Health", "health")
    Color("Magicka", "magicka")
    Color("Stamina", "stamina")
    Color("Damage shield", "shield")
    Color("Background", "background")
    Color("Border", "border")

    if SRB.Target and SRB.Target.window then SRB.Target.AddSettings(panel, LHAS) end
    if SRB.Tick then SRB.Tick.AddSettings(panel, LHAS) end
end

---------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------
local function OnPowerUpdate(_, unitTag, _, powerType, value, max)
    if unitTag == "player" and SRB.bars[powerType] then
        SRB:UpdatePower(powerType, value, max)
    end
end

local function OnVisualChanged(_, unitTag, unitAttributeVisual)
    if unitTag == "player" and unitAttributeVisual == ATTRIBUTE_VISUAL_POWER_SHIELDING then
        SRB:UpdateShield()
    end
end

local function RegisterEvents()
    local em, name = EVENT_MANAGER, SRB.name

    em:RegisterForEvent(name, EVENT_POWER_UPDATE, OnPowerUpdate)
    em:AddFilterForEvent(name, EVENT_POWER_UPDATE, REGISTER_FILTER_UNIT_TAG, "player")

    for _, event in ipairs({
        EVENT_UNIT_ATTRIBUTE_VISUAL_ADDED,
        EVENT_UNIT_ATTRIBUTE_VISUAL_UPDATED,
        EVENT_UNIT_ATTRIBUTE_VISUAL_REMOVED,
    }) do
        em:RegisterForEvent(name, event, OnVisualChanged)
        em:AddFilterForEvent(name, event, REGISTER_FILTER_UNIT_TAG, "player")
    end

    em:RegisterForEvent(name, EVENT_PLAYER_ACTIVATED, function() SRB:RefreshAll() end)
end

---------------------------------------------------------------------------
-- On-screen messages (console doesn't show Lua errors, so we show our own)
---------------------------------------------------------------------------
local function ShowNotice(text, seconds)
    if not SRB.notice then
        local tlw = WINDOW_MANAGER:CreateTopLevelWindow("SimpleResourceBars_Notice")
        tlw:SetAnchor(TOP, GuiRoot, TOP, 0, 120)
        tlw:SetDimensions(1100, 300)
        tlw:SetDrawTier(DT_HIGH)
        local label = WINDOW_MANAGER:CreateControl("SimpleResourceBars_NoticeLabel", tlw, CT_LABEL)
        label:SetAnchor(TOP, tlw, TOP, 0, 0)
        label:SetWidth(1100)
        label:SetFont("$(BOLD_FONT)|22|soft-shadow-thick")
        label:SetColor(1, 0.85, 0.3, 1)
        label:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
        SRB.notice = { window = tlw, label = label, lines = {} }
    end
    local n = SRB.notice
    table.insert(n.lines, text)
    n.label:SetText(table.concat(n.lines, "\n"))
    n.window:SetHidden(false)
    if seconds then
        zo_callLater(function()
            n.lines = {}
            n.window:SetHidden(true)
        end, seconds * 1000)
    end
end
SRB.ShowNotice = ShowNotice

-- Run one startup step; if it fails, keep going and show the error on screen
local function Step(label, fn)
    local ok, err = pcall(fn)
    if not ok then
        SRB.errors = (SRB.errors or 0) + 1
        ShowNotice("Simple Resource Bars error in " .. label .. ": " .. tostring(err))
    end
    return ok
end

local function OnAddOnLoaded(_, addonName)
    if addonName ~= SRB.name then return end
    EVENT_MANAGER:UnregisterForEvent(SRB.name, EVENT_ADD_ON_LOADED)

    SRB.sv = ZO_SavedVars:NewAccountWide("SimpleResourceBars_SV", 1, nil, defaults)

    Step("CreateUI", function() SRB:CreateUI() end)
    Step("RegisterEvents", RegisterEvents)
    if SRB.Tick then Step("TickBar", SRB.Tick.Initialize) end
    if SRB.Target then Step("TargetFrame", SRB.Target.Initialize) end
    Step("Layout", function() SRB:ApplyLayout() end)

    if LibHarvensAddonSettings then
        SRB.settingsCreated = Step("Settings menu", function() SRB:CreateSettings() end)
    else
        -- The library may simply load after us; try again once you're in the world
        EVENT_MANAGER:RegisterForEvent(SRB.name .. "_Settings", EVENT_PLAYER_ACTIVATED, function()
            EVENT_MANAGER:UnregisterForEvent(SRB.name .. "_Settings", EVENT_PLAYER_ACTIVATED)
            if SRB.settingsCreated then return end
            if LibHarvensAddonSettings then
                SRB.settingsCreated = Step("Settings menu", function() SRB:CreateSettings() end)
            else
                ShowNotice("Simple Resource Bars: LibHarvensAddonSettings isn't loaded, so there's no settings menu. Check it's enabled in Manage My Add-Ons.", 15)
            end
        end)
    end

    -- PC convenience: /srb toggles move mode
    SLASH_COMMANDS["/srb"] = function()
        SRB.sv.unlocked = not SRB.sv.unlocked
        SRB:ApplyLayout()
        d("Simple Resource Bars: " .. (SRB.sv.unlocked and "unlocked - drag the bars to move them" or "locked"))
    end
end

EVENT_MANAGER:RegisterForEvent(SRB.name, EVENT_ADD_ON_LOADED, OnAddOnLoaded)
