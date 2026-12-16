TacticalDisplay = TacticalDisplay or {}
TacticalDisplay.Notice = TacticalDisplay.Notice or {}
local _Notice = TacticalDisplay.Notice

local _OnOpponentUpdated = TacticalDisplay.Data.OnOpponentUpdated
local _IsTableEmpty = TacticalDisplay.Utilities.IsTableEmpty
local _LogDebug = TacticalDisplay.Utilities.LogDebug

local _debugLog
local _ongoingOpponents = {}
local _animationEndMs

local _isNoticeEnabled = false
local _window
local _backdrop
local _timeline
local _fragment

-------------------------------------------------------------------------------
-- Update model
-------------------------------------------------------------------------------

local function ScanOngoingOpponents()
    local nowMs = GetGameTimeMilliseconds()
    local earliestBuff
    for key, opponent in pairs(_ongoingOpponents) do
        for buffName, buff in pairs(opponent.buffs) do
            if buff.activeEndMs < nowMs then
                opponent.buffs[buffName] = nil
            elseif earliestBuff == nil or (buff.activeStartMs < earliestBuff.activeStartMs) then
                earliestBuff = buff
            end
        end
        if _IsTableEmpty(opponent.buffs) then
            _ongoingOpponents[key] = nil
        end
    end
    return earliestBuff
end

-------------------------------------------------------------------------------
-- Update UI
-------------------------------------------------------------------------------

local _isRendering = false

local function RenderNoticeUI()
    if _isRendering then
        return
    end
    _isRendering = true
    local earliestBuff = ScanOngoingOpponents()
    if earliestBuff then
        if _debugLog then
            _LogDebug(string.format("playing %s til %d", earliestBuff.def.name, earliestBuff.activeEndMs))
        end
        _timeline:Stop()
        _animationEndMs = earliestBuff.activeEndMs
        _window:SetHidden(false)
        _backdrop:SetAlpha(0.5)
        _backdrop:SetEdgeColor(unpack(earliestBuff.def.color))
        _backdrop:SetHidden(false)
        _timeline:PlayFromStart()
    else
        if _debugLog then
            _LogDebug("no more ongoing buffs; hiding notice")
        end
        _animationEndMs = 0
        _timeline:Stop()
        _backdrop:SetHidden(true)
        _window:SetHidden(true)
    end
    _isRendering = false
end

local function TimelineOnStop(_, completed)
    if _isRendering then
        return
    end
    if completed then
        if GetGameTimeMilliseconds() < _animationEndMs then
            _timeline:PlayFromStart()
        else
            if _debugLog then
                _LogDebug("buff ended; scan others")
            end
            RenderNoticeUI()
        end
    end
end

-------------------------------------------------------------------------------
-- Create UI
-------------------------------------------------------------------------------

local function CreateUI()
    _window = WINDOW_MANAGER:CreateTopLevelWindow("TacticalDisplayNotice")
    _window:SetAnchorFill(GuiRoot)
    _window:SetDrawTier(DT_HIGH)
    _window:SetMouseEnabled(false)
    _window:SetHidden(true)

    _backdrop = WINDOW_MANAGER:CreateControl(nil, _window, CT_BACKDROP)
    _backdrop:SetAnchorFill(_window)
    _backdrop:SetCenterTexture("EsoUI/Art/HUD/UITelvarOverlayCenter.dds")
    _backdrop:SetCenterColor(0.0, 0.0, 0.0, 0.0)
    _backdrop:SetEdgeTexture("TacticalDisplay/textures/UITelvarOverlayEdge-max.dds", 2048, 256)
    _backdrop:SetEdgeColor(1.0, 1.0, 1.0, 1.0)
    _backdrop:SetInsets(256, 256, -256, -256)
    _backdrop:SetBlendMode(TEX_BLEND_MODE_ADD)
    _backdrop:SetMouseEnabled(false)
    _backdrop:SetHidden(true)

    _timeline = ANIMATION_MANAGER:CreateTimeline()
    _timeline:SetHandler("OnStop", TimelineOnStop)

    local fadeIn = _timeline:InsertAnimation(ANIMATION_ALPHA, _backdrop, 0)
    fadeIn:SetAlphaValues(0.5, 1.0)
    fadeIn:SetDuration(200)
    fadeIn:SetEasingFunction(ZO_EaseInQuadratic)

    local fadeOut = _timeline:InsertAnimation(ANIMATION_ALPHA, _backdrop, 200)
    fadeOut:SetAlphaValues(1.0, 0.5)
    fadeOut:SetDuration(300)
    fadeOut:SetEasingFunction(ZO_EaseOutQuadratic)

    _fragment = ZO_FadeSceneFragment:New(_window, true, 150)
    _fragment:SetConditional(function()
        return _isNoticeEnabled
    end)
    SCENE_MANAGER:GetScene("hud"):AddFragment(_fragment)
    SCENE_MANAGER:GetScene("hudui"):AddFragment(_fragment)
end

-------------------------------------------------------------------------------
-- Listen to source
-------------------------------------------------------------------------------

local UPDATE_RENDER_NAME = "TacticalDisplay_Notice_Render"
local UPDATE_RENDER_DELAY_MS = 100

local _renderTaskScheduled = false

local function DoRenderTask()
    EVENT_MANAGER:UnregisterForUpdate(UPDATE_RENDER_NAME)
    _renderTaskScheduled = false
    RenderNoticeUI()
end

local function ScheduleRenderTask()
    if _renderTaskScheduled then
        return
    end
    _renderTaskScheduled = true

    EVENT_MANAGER:RegisterForUpdate(UPDATE_RENDER_NAME, UPDATE_RENDER_DELAY_MS, DoRenderTask)
end

local function OnOpponentUpdated(opponent, activate)
    local changed = false

    if activate then
        if opponent.lastDealtAttack.updatedBuff then
            _ongoingOpponents[opponent.name] = opponent
            changed = true
        end
    else
        local removed = _ongoingOpponents[opponent.name]
        _ongoingOpponents[opponent.name] = nil
        if removed then
            changed = true
        end
    end

    if changed then
        ScheduleRenderTask()
    end
end

-------------------------------------------------------------------------------
-- Public functions
-------------------------------------------------------------------------------

function _Notice.Initialize(savedVars, debug)
    _debugLog = debug
    CreateUI()
end

local OPPONENT_UPDATE_NAME = "TacticalDisplay_Notice_Update"

function _Notice.Enable()
    if _isNoticeEnabled then
        return
    end

    _OnOpponentUpdated[OPPONENT_UPDATE_NAME] = OnOpponentUpdated

    _isNoticeEnabled = true
    _fragment:Refresh()

    ScheduleRenderTask()
end

function _Notice.Disable()
    if not _isNoticeEnabled then
        return
    end

    _OnOpponentUpdated[OPPONENT_UPDATE_NAME] = nil

    _isNoticeEnabled = false
    _fragment:Refresh()
end

function _Notice.UpdateParameters(debug)
    _debugLog = debug
end
