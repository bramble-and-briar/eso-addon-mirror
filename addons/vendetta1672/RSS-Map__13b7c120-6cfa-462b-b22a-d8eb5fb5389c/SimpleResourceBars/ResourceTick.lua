-- Resource tick indicator, based on "Resource Tick Indicator" by bluebuiy.
-- Guesses when the 2-second passive regen tick happens (the API doesn't expose it) by
-- watching for a stamina / magicka / mount-stamina gain equal to your regen stat, then
-- fills a bar until the next expected tick. Detection logic and timing are unchanged from
-- the original; see its README for the latency reasoning.

local SRB = SimpleResourceBars
local Tick = {}
SRB.Tick = Tick

local PERIOD = 2000       -- passive restore tick period (ms)
local FULL_WIDTH = 288    -- inner bar width from the original XML
local BAR_HEIGHT = 19

local STAMINA       = COMBAT_MECHANIC_FLAGS_STAMINA       or POWERTYPE_STAMINA
local MAGICKA       = COMBAT_MECHANIC_FLAGS_MAGICKA       or POWERTYPE_MAGICKA
local MOUNT_STAMINA = COMBAT_MECHANIC_FLAGS_MOUNT_STAMINA or POWERTYPE_MOUNT_STAMINA

local state = {
    lastKnownTick = 0,   -- time of last detected passive tick
    latencyAtLast = 0,
    inCombat = false,
    current = {},        -- last seen value per power type
    animStart = nil,     -- current fill animation
    animDur = nil,
}

local function RegenStat(powerType, inCombat)
    if powerType == STAMINA then
        return inCombat and STAT_STAMINA_REGEN_COMBAT or STAT_STAMINA_REGEN_IDLE
    elseif powerType == MAGICKA then
        return inCombat and STAT_MAGICKA_REGEN_COMBAT or STAT_MAGICKA_REGEN_IDLE
    elseif powerType == MOUNT_STAMINA then
        return inCombat and STAT_MOUNT_STAMINA_REGEN_COMBAT or STAT_MOUNT_STAMINA_REGEN_MOVING
    end
end

---------------------------------------------------------------------------
-- Bar animation (same behavior as the original timeline: fill from 1px to full
-- over the duration, hold 200ms, then if no new tick was seen, restart aligned
-- to the last known tick)
---------------------------------------------------------------------------
local function Play(duration)
    state.animStart = GetGameTimeMilliseconds()
    state.animDur = zo_max(duration, 1)
end

local function OnUpdate()
    local fill = Tick.fill
    if not state.animDur then
        fill:SetDimensions(FULL_WIDTH, BAR_HEIGHT)
        return
    end
    local now = GetGameTimeMilliseconds()
    local elapsed = now - state.animStart
    if elapsed >= state.animDur + 200 then
        Play(PERIOD - ((now - state.lastKnownTick) % PERIOD))
        elapsed = 0
    end
    local progress = zo_min(elapsed / state.animDur, 1)
    fill:SetDimensions(1 + (FULL_WIDTH - 1) * progress, BAR_HEIGHT)
end

---------------------------------------------------------------------------
-- Tick detection (unchanged math from the original)
---------------------------------------------------------------------------
local function OnPowerUpdate(_, unitTag, _, powerType, powerValue)
    if unitTag ~= "player" then return end
    local stat = RegenStat(powerType, state.inCombat)
    if not stat then return end

    local previous = state.current[powerType] or powerValue
    local powerChange = powerValue - previous
    state.current[powerType] = powerValue
    local powerRegen = GetPlayerStat(stat) or 0

    local now = GetGameTimeMilliseconds()
    local latency = GetLatency()
    local offset = 0
    local envelope = 100
    if state.lastKnownTick ~= 0 then
        offset = PERIOD - (now - state.lastKnownTick)
        envelope = state.latencyAtLast / 2 - latency / 2 + 10
    end

    if powerRegen > 0 and zo_abs(powerChange - powerRegen) < 10 and offset < envelope then
        state.lastKnownTick = now
        state.latencyAtLast = latency
        -- the server doesn't latency-correct, so release early by half the round trip
        Play(PERIOD - latency / 2)
    end
end

local function OnCombatState(_, inCombat)
    state.inCombat = inCombat
end

---------------------------------------------------------------------------
-- Position (saved per account + character, same as the original addon)
---------------------------------------------------------------------------
local function Keys()
    return GetDisplayName(), GetUnitName("player")
end

function Tick.GetPosition()
    local account, char = Keys()
    local saved = SRB.sv.tickPositions[account]
    saved = saved and saved[char]
    if saved then return saved.left, saved.top end
    local imported = SimpleResourceBars_ImportedTickPositions
    imported = imported and imported[account] and imported[account][char]
    if imported then return imported.left, imported.top end
    return nil
end

function Tick.SetPosition(left, top)
    local account, char = Keys()
    local all = SRB.sv.tickPositions
    all[account] = all[account] or {}
    all[account][char] = { left = left, top = top }
    Tick.ApplyLayout()
end

function Tick.OnMoved(control)
    Tick.SetPosition(control:GetLeft(), control:GetTop())
end

function Tick.ApplyLayout()
    local bar = Tick.control
    if not bar then return end
    local left, top = Tick.GetPosition()
    bar:ClearAnchors()
    if left then
        bar:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, left, top)
    else
        bar:SetAnchor(TOPLEFT, GuiRoot, CENTER, 0, 0) -- original default
    end
    local movable = SRB.sv.unlocked
    bar:SetMouseEnabled(movable)
    bar:SetMovable(movable)
    Tick.SetEnabled(SRB.sv.showTickBar)
end

-- Show/hide the tick bar by adding/removing it from the HUD scenes
function Tick.SetEnabled(enabled)
    local fragment = Tick.fragment
    for _, scene in ipairs({ HUD_SCENE, HUD_UI_SCENE }) do
        if enabled then
            scene:AddFragment(fragment)     -- does nothing if already added
        else
            scene:RemoveFragment(fragment)
        end
    end
    if enabled then
        Tick.control:SetHidden(not (HUD_SCENE:IsShowing() or HUD_UI_SCENE:IsShowing()))
    else
        Tick.control:SetHidden(true)
    end
end

---------------------------------------------------------------------------
-- Setup
---------------------------------------------------------------------------
function Tick.Initialize()
    local bar = SimpleResourceBars_TickBar
    Tick.control = bar
    Tick.fill = SimpleResourceBars_TickBarStatusBar

    state.inCombat = IsUnitInCombat("player")
    for _, powerType in ipairs({ STAMINA, MAGICKA, MOUNT_STAMINA }) do
        state.current[powerType] = GetUnitPower("player", powerType)
    end

    local fragment = ZO_SimpleSceneFragment:New(bar)
    HUD_SCENE:AddFragment(fragment)
    HUD_UI_SCENE:AddFragment(fragment)
    Tick.fragment = fragment

    bar:SetHandler("OnUpdate", OnUpdate)

    local ns = SRB.name .. "_Tick"
    EVENT_MANAGER:RegisterForEvent(ns, EVENT_POWER_UPDATE, OnPowerUpdate)
    EVENT_MANAGER:AddFilterForEvent(ns, EVENT_POWER_UPDATE, REGISTER_FILTER_UNIT_TAG, "player")
    EVENT_MANAGER:RegisterForEvent(ns, EVENT_PLAYER_COMBAT_STATE, OnCombatState)

    Tick.ApplyLayout()
end

function Tick.AddSettings(panel, LHAS)
    panel:AddSetting({ type = LHAS.ST_SECTION, label = "Resource Tick Bar" })
    panel:AddSetting({
        type = LHAS.ST_CHECKBOX, label = "Show resource tick bar",
        default = true,
        getFunction = function() return SRB.sv.showTickBar end,
        setFunction = function(v) SRB.sv.showTickBar = v; Tick.ApplyLayout() end,
    })
    local function PosSlider(label, isLeft, max)
        panel:AddSetting({
            type = LHAS.ST_SLIDER, label = label, min = 0, max = max, step = 1,
            tooltip = "Saved for this character only.",
            getFunction = function()
                local bar = Tick.control
                return zo_round(isLeft and bar:GetLeft() or bar:GetTop())
            end,
            setFunction = function(v)
                local bar = Tick.control
                local left, top = bar:GetLeft(), bar:GetTop()
                if isLeft then left = v else top = v end
                Tick.SetPosition(left, top)
            end,
        })
    end
    PosSlider("Tick bar horizontal position", true, 3840)
    PosSlider("Tick bar vertical position", false, 2160)
end
