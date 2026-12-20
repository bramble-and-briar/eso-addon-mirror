-- Live Crit
-- Shows the share of your damage that came from crits in the current fight, updating live.
-- Damage is counted the same way LibCombat / Combat Metrics count it, so the number at the
-- end of a parse should line up with "Damage > Critical %" in CMX.

LiveCrit = LiveCrit or {}
local LC = LiveCrit

LC.name = "LiveCrit"
LC.displayName = "Live Crit"
LC.version = "1.3.0"

ZO_CreateStringId("SI_BINDING_NAME_LIVECRIT_TOGGLE", "Show / hide window")
ZO_CreateStringId("SI_BINDING_NAME_LIVECRIT_RESET", "Reset fight")

local EM = EVENT_MANAGER
local WM = WINDOW_MANAGER
local floor = math.floor
local format = string.format
local tremove = table.remove

local FIGHT_END_GRACE_MS = 3000 -- out of combat this long = fight over (combat state flickers in trials)
local SHIELD_MATCH_MS = 100     -- LibCombat merges a shield absorb into a hit that lands within 100 ms
local SHIELD_STALE_MS = 1000
local REFRESH_MS = 200          -- the window redraws at most 5 times a second, and only after new damage
local DEFAULT_LEFT, DEFAULT_TOP = 309, 46 -- default spot: top-left area of the screen

local defaults = {
    enabled = true,
    locked = false,
    scale = 100,
    bgAlpha = 47,
    includePets = true,
    autoReset = true,
    combatOnly = false,
}

---------------------------------------------------------------------------
-- What counts as damage (same result set LibCombat registers for damage out)
---------------------------------------------------------------------------

local RESULT_DOT, RESULT_CRIT = {}, {}
local RESULTS = {}

local function AddResult(result, isDot, isCrit)
    if result == nil then return end
    RESULTS[#RESULTS + 1] = result
    RESULT_DOT[result] = isDot
    RESULT_CRIT[result] = isCrit
end

AddResult(ACTION_RESULT_DAMAGE, false, false)
AddResult(ACTION_RESULT_CRITICAL_DAMAGE, false, true)
AddResult(ACTION_RESULT_BLOCKED_DAMAGE, false, false)
AddResult(ACTION_RESULT_DOT_TICK, true, false)
AddResult(ACTION_RESULT_DOT_TICK_CRITICAL, true, true)

---------------------------------------------------------------------------
-- Fight state
---------------------------------------------------------------------------

local function NewFight()
    return {
        damage = 0,
        critDamage = 0,
        closed = false, -- true once the player has been out of combat for the grace period
    }
end

LC.fight = NewFight()
LC.inCombat = false
LC.dirty = true

-- Damage absorbed by a shield arrives as its own event just before the hit; LibCombat
-- adds it to that hit's damage. We do the same.
local shieldBuffer = {}

local function OnShield(_, _, _, _, _, _, _, _, _, _, hitValue, _, _, _, sourceUnitId, targetUnitId)
    local now = GetGameTimeMilliseconds()
    for i = #shieldBuffer, 1, -1 do
        if now - shieldBuffer[i][1] > SHIELD_STALE_MS then tremove(shieldBuffer, i) end
    end
    shieldBuffer[#shieldBuffer + 1] = { now, sourceUnitId, targetUnitId, hitValue or 0 }
end

local function TakeShield(now, sourceUnitId, targetUnitId)
    for i = #shieldBuffer, 1, -1 do
        local e = shieldBuffer[i]
        if e[2] == sourceUnitId and e[3] == targetUnitId and now - e[1] < SHIELD_MATCH_MS then
            tremove(shieldBuffer, i)
            return e[4]
        end
    end
    return 0
end

local CLOSE_TIMER = LC.name .. "_FightEnd"

local function CloseFight()
    local f = LC.fight
    if f.closed then return end
    f.closed = true
    LC.dirty = true
    LC:UpdateVisibility()
end

local function ScheduleClose()
    EM:UnregisterForUpdate(CLOSE_TIMER)
    EM:RegisterForUpdate(CLOSE_TIMER, FIGHT_END_GRACE_MS, function()
        EM:UnregisterForUpdate(CLOSE_TIMER)
        if not IsUnitInCombat("player") then
            CloseFight()
        end
    end)
end

---------------------------------------------------------------------------
-- Combat events
---------------------------------------------------------------------------

local function OnDamage(_, result, isError, _, _, _, _, _, _, targetType, hitValue, _, _, _, sourceUnitId, targetUnitId, _, overflow)
    local isDot = RESULT_DOT[result]
    if isDot == nil or isError then return end
    if not ((sourceUnitId or 0) > 0 and (targetUnitId or 0) > 0) then return end
    -- damage to yourself or your own pets is not outgoing damage
    if targetType == COMBAT_UNIT_TYPE_PLAYER or targetType == COMBAT_UNIT_TYPE_PLAYER_PET then return end
    -- DoTs still ticking after the fight ended do not count (same as LibCombat)
    if isDot and not LC.inCombat then return end

    local now = GetGameTimeMilliseconds()
    local shield = TakeShield(now, sourceUnitId, targetUnitId)
    hitValue = hitValue or 0
    if hitValue + (overflow or 0) + shield <= 0 then return end

    local f = LC.fight
    if f.closed then
        if LC.sv.autoReset then
            f = NewFight()
            LC.fight = f
        else
            f.closed = false
        end
        LC:UpdateVisibility()
    end

    local amount = hitValue + shield
    f.damage = f.damage + amount
    if RESULT_CRIT[result] then
        f.critDamage = f.critDamage + amount
    end
    LC.dirty = true

    -- the opening hit can land before the game flags you as in combat;
    -- if you never enter combat (e.g. one-shot a critter) the fight still ends
    if not LC.inCombat then ScheduleClose() end
end

local function OnCombatState(_, inCombat)
    LC.inCombat = inCombat
    if inCombat then
        EM:UnregisterForUpdate(CLOSE_TIMER)
    else
        ScheduleClose()
    end
    LC:UpdateVisibility()
end

-- One registration per (source type, result) so the game filters events before Lua sees them.
local function SetSourceRegistered(unitType, register)
    for _, result in ipairs(RESULTS) do
        local ns = format("%s_Dmg_%d_%d", LC.name, unitType, result)
        if register then
            EM:RegisterForEvent(ns, EVENT_COMBAT_EVENT, OnDamage)
            EM:AddFilterForEvent(ns, EVENT_COMBAT_EVENT,
                REGISTER_FILTER_SOURCE_COMBAT_UNIT_TYPE, unitType,
                REGISTER_FILTER_COMBAT_RESULT, result,
                REGISTER_FILTER_IS_ERROR, false)
        else
            EM:UnregisterForEvent(ns, EVENT_COMBAT_EVENT)
        end
    end

    local ns = format("%s_Shield_%d", LC.name, unitType)
    if register then
        EM:RegisterForEvent(ns, EVENT_COMBAT_EVENT, OnShield)
        EM:AddFilterForEvent(ns, EVENT_COMBAT_EVENT,
            REGISTER_FILTER_SOURCE_COMBAT_UNIT_TYPE, unitType,
            REGISTER_FILTER_COMBAT_RESULT, ACTION_RESULT_DAMAGE_SHIELDED,
            REGISTER_FILTER_IS_ERROR, false)
    else
        EM:UnregisterForEvent(ns, EVENT_COMBAT_EVENT)
    end
end

---------------------------------------------------------------------------
-- Window
---------------------------------------------------------------------------

local COLOR_TEXT = { 1, 1, 1 }
local COLOR_LIVE = { 1.00, 0.64, 0.32 } -- fight running
local COLOR_LAST = { 0.62, 0.62, 0.62 } -- last fight's result

-- Sizes at 100% scale.
local BASE_WIDTH = 160
local BASE_HEIGHT = 34
local BASE_PAD_X = 10
local BASE_CLOSE = 16
local LABEL_SIZE = 20
local VALUE_SIZE = 22

local CLOSE_UP = "EsoUI/Art/Buttons/closebutton_up.dds"
local CLOSE_DOWN = "EsoUI/Art/Buttons/closebutton_down.dds"
local CLOSE_OVER = "EsoUI/Art/Buttons/closebutton_mouseover.dds"

local function Print(msg)
    d("|cFFD65C[Live Crit]|r " .. msg)
end

function LC:CreateWindow()
    local win = WM:CreateTopLevelWindow("LiveCritWindow")
    win:SetClampedToScreen(true)
    win:SetHandler("OnMoveStop", function(control)
        self.sv.left = control:GetLeft()
        self.sv.top = control:GetTop()
    end)
    self.window = win

    local bg = WM:CreateControl("LiveCritWindowBG", win, CT_BACKDROP)
    bg:SetAnchorFill(win)
    bg:SetEdgeColor(0, 0, 0, 0)
    self.bg = bg

    local label = WM:CreateControl("LiveCritWindowLabel", win, CT_LABEL)
    label:SetHorizontalAlignment(TEXT_ALIGN_LEFT)
    label:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    label:SetColor(COLOR_TEXT[1], COLOR_TEXT[2], COLOR_TEXT[3], 1)
    label:SetMaxLineCount(1)
    label:SetText("Crit")
    self.label = label

    local value = WM:CreateControl("LiveCritWindowValue", win, CT_LABEL)
    value:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
    value:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    value:SetMaxLineCount(1)
    self.value = value

    -- X button: turns the addon off and hides it. /livecrit show brings it back.
    local close = WM:CreateControl("LiveCritWindowClose", win, CT_BUTTON)
    close:SetNormalTexture(CLOSE_UP)
    close:SetPressedTexture(CLOSE_DOWN)
    close:SetMouseOverTexture(CLOSE_OVER)
    close:SetMouseEnabled(true)
    close:SetHandler("OnClicked", function()
        LC.SetEnabled(false)
        Print("hidden and turned off. Type /livecrit show to bring it back.")
    end)
    self.closeButton = close

    self.fragment = ZO_HUDFadeSceneFragment:New(win)
    HUD_SCENE:AddFragment(self.fragment)
    HUD_UI_SCENE:AddFragment(self.fragment)
end

function LC:Layout()
    local s = self.sv.scale / 100
    local function px(v) return floor(v * s + 0.5) end

    local width, height = px(BASE_WIDTH), px(BASE_HEIGHT)
    local padX = px(BASE_PAD_X)
    local closeSize = px(BASE_CLOSE)

    self.window:SetDimensions(width, height)

    self.closeButton:SetDimensions(closeSize, closeSize)
    self.closeButton:ClearAnchors()
    self.closeButton:SetAnchor(RIGHT, self.window, RIGHT, -px(6), 0)

    self.label:SetFont(format("$(MEDIUM_FONT)|%d|soft-shadow-thin", px(LABEL_SIZE)))
    self.label:ClearAnchors()
    self.label:SetAnchor(LEFT, self.window, LEFT, padX, 0)
    self.label:SetDimensions(width - 2 * padX, height)

    self.value:SetFont(format("$(BOLD_FONT)|%d|soft-shadow-thick", px(VALUE_SIZE)))
    self.value:ClearAnchors()
    self.value:SetAnchor(RIGHT, self.closeButton, LEFT, -px(8), 0)
    self.value:SetDimensions(width - 2 * padX, height)
end

function LC:ApplyPosition()
    local win = self.window
    win:ClearAnchors()
    if self.sv.left and self.sv.top then
        win:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, self.sv.left, self.sv.top)
    else
        win:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, DEFAULT_LEFT, DEFAULT_TOP)
    end
end

function LC:ApplyLock()
    local unlocked = not self.sv.locked
    self.window:SetMouseEnabled(unlocked)
    self.window:SetMovable(unlocked)
end

function LC:ApplyBackground()
    self.bg:SetCenterColor(0, 0, 0, self.sv.bgAlpha / 100)
end

-- Tracking runs only while the addon is enabled: turned off, it listens to no combat events.
function LC:ApplyEnabled()
    local want = self.sv.enabled and true or false
    if want ~= self.playerRegistered then
        SetSourceRegistered(COMBAT_UNIT_TYPE_PLAYER, want)
        if want then
            EM:RegisterForEvent(LC.name, EVENT_PLAYER_COMBAT_STATE, OnCombatState)
            EM:RegisterForUpdate(LC.name .. "_Refresh", REFRESH_MS, function() LC:Refresh() end)
            LC.inCombat = IsUnitInCombat("player")
            -- a fight left open when the addon was turned off would otherwise never end
            if not LC.inCombat then CloseFight() end
        else
            EM:UnregisterForEvent(LC.name, EVENT_PLAYER_COMBAT_STATE)
            EM:UnregisterForUpdate(LC.name .. "_Refresh")
            EM:UnregisterForUpdate(CLOSE_TIMER)
        end
        self.playerRegistered = want
    end

    local wantPets = (want and self.sv.includePets) and true or false
    if wantPets ~= self.petsRegistered then
        SetSourceRegistered(COMBAT_UNIT_TYPE_PLAYER_PET, wantPets)
        self.petsRegistered = wantPets
    end
end

function LC:UpdateVisibility()
    if not self.fragment then return end
    local sv = self.sv
    local f = self.fight
    local fightRunning = self.inCombat or (f.damage > 0 and not f.closed)
    self.fragment:SetHiddenForReason("disabled", not sv.enabled)
    -- while unlocked the window always shows, so it can be moved
    self.fragment:SetHiddenForReason("outOfCombat", sv.combatOnly and sv.locked and not fightRunning)
end

function LC:ApplySettings()
    self:Layout()
    self:ApplyPosition()
    self:ApplyLock()
    self:ApplyBackground()
    self:ApplyEnabled()
    self:UpdateVisibility()
    self.dirty = true
    self:Refresh()
end

-- Only redraws when something changed (new damage, fight start or end).
function LC:Refresh()
    if not self.dirty then return end
    self.dirty = false

    local f = self.fight
    local live = f.damage > 0 and not f.closed
    local c = live and COLOR_LIVE or COLOR_LAST
    self.value:SetColor(c[1], c[2], c[3], 1)
    if f.damage > 0 then
        self.value:SetText(format("%.1f%%", 100 * f.critDamage / f.damage))
    else
        self.value:SetText("--")
    end
end

---------------------------------------------------------------------------
-- Public actions (keybinds, slash commands, settings)
---------------------------------------------------------------------------

function LC.SetEnabled(enabled)
    LC.sv.enabled = enabled
    if enabled then
        LC:ApplySettings()
    else
        LC:ApplyEnabled()
        LC:UpdateVisibility()
    end
end

function LC.ToggleWindow()
    LC.SetEnabled(not LC.sv.enabled)
end

function LC.ResetFight()
    LC.fight = NewFight()
    shieldBuffer = {}
    LC.dirty = true
    LC:UpdateVisibility()
    LC:Refresh()
end

local function PrintHelp()
    Print("commands (/livecrit or /crit):")
    d("  show | hide - turn the addon on or off")
    d("  reset - start a new fight now")
    d("  lock | unlock - move the window")
end

local function OnSlash(arg)
    local cmd = (arg or ""):lower():match("^%s*(%S*)")

    if cmd == "show" then
        LC.SetEnabled(true)
    elseif cmd == "hide" then
        LC.SetEnabled(false)
    elseif cmd == "reset" then
        LC.ResetFight()
        Print("fight reset.")
    elseif cmd == "lock" then
        LC.sv.locked = true
        LC:ApplyLock()
        LC:UpdateVisibility()
    elseif cmd == "unlock" then
        LC.sv.locked = false
        LC:ApplyLock()
        LC:UpdateVisibility()
        Print("window unlocked: drag it, then /livecrit lock.")
    else
        PrintHelp()
    end
end

---------------------------------------------------------------------------
-- Settings panel (only if LibAddonMenu-2.0 is installed)
---------------------------------------------------------------------------

function LC:CreateSettingsPanel()
    local LAM = LibAddonMenu2
    if not LAM then return end

    local sv = self.sv
    local function apply() LC:ApplySettings() end
    local function checkbox(key, name, tooltip)
        return {
            type = "checkbox",
            name = name,
            tooltip = tooltip,
            getFunc = function() return sv[key] end,
            setFunc = function(v) sv[key] = v; apply() end,
            default = defaults[key],
        }
    end
    local function slider(key, name, min, max, step)
        return {
            type = "slider",
            name = name,
            min = min,
            max = max,
            step = step,
            getFunc = function() return sv[key] end,
            setFunc = function(v) sv[key] = v; apply() end,
            default = defaults[key],
        }
    end

    LAM:RegisterAddonPanel("LiveCritOptions", {
        type = "panel",
        name = self.displayName,
        displayName = self.displayName,
        author = "@dragonskaterxx",
        version = self.version,
        slashCommand = "/livecritsettings",
        registerForRefresh = true,
        registerForDefaults = true,
    })

    LAM:RegisterOptionControls("LiveCritOptions", {
        {
            type = "description",
            text = "Shows how much of your damage in the current fight came from crits, "
                .. "the same number as 'Damage > Critical %' in Combat Metrics.",
        },
        {
            type = "checkbox",
            name = "Enabled",
            tooltip = "Off hides the window and stops tracking. The X on the window does the same.",
            getFunc = function() return sv.enabled end,
            setFunc = function(v) LC.SetEnabled(v) end,
            default = defaults.enabled,
        },
        checkbox("locked", "Lock position", "Unlock to drag the window."),
        checkbox("combatOnly", "Only show during fights", "Hides the window a few seconds after you leave combat."),
        slider("scale", "Size (%)", 60, 200, 5),
        slider("bgAlpha", "Background opacity (%)", 0, 100, 1),
        {
            type = "button",
            name = "Reset position",
            func = function() sv.left, sv.top = nil, nil; apply() end,
        },
        checkbox("autoReset", "New fight after leaving combat",
            "On: each fight starts from zero once you have been out of combat for 3 seconds. "
            .. "Off: numbers keep adding up until you reset them."),
        checkbox("includePets", "Count pet damage", "Combat Metrics counts pet damage too, so leave this on to match it."),
        {
            type = "button",
            name = "Reset current fight",
            func = function() LC.ResetFight() end,
        },
    })
end

---------------------------------------------------------------------------
-- Startup
---------------------------------------------------------------------------

local function OnAddOnLoaded(_, addonName)
    if addonName ~= LC.name then return end
    EM:UnregisterForEvent(LC.name, EVENT_ADD_ON_LOADED)

    LC.sv = ZO_SavedVars:NewAccountWide("LiveCritSV", 1, nil, defaults)
    -- drop settings from earlier test versions
    for _, key in ipairs({ "showSplit", "showRecent", "recentSeconds", "bgMigrated", "bgDefaultVersion" }) do
        LC.sv[key] = nil
    end
    LC.inCombat = IsUnitInCombat("player")
    LC.playerRegistered = false
    LC.petsRegistered = false

    LC:CreateWindow()
    LC:ApplySettings()

    SLASH_COMMANDS["/livecrit"] = OnSlash
    if not SLASH_COMMANDS["/crit"] then
        SLASH_COMMANDS["/crit"] = OnSlash
    end

    LC:CreateSettingsPanel()
end

EM:RegisterForEvent(LC.name, EVENT_ADD_ON_LOADED, OnAddOnLoaded)
