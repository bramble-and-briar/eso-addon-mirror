--[[
    Tech - PerfMeter.lua
    ------------------------------------------------------------------
    FPS and ping in the bottom-left corner of the screen, for example
    "FPS 60   Ping 48 ms". The numbers turn yellow, then red, when the
    framerate drops or the ping climbs.

      * Public game API only: GetFramerate() and GetLatency(), the same
        values the game's own performance meter uses.
      * Its own slow timer (twice a second), only while the readout is
        switched on. The text is rebuilt only when a shown number really
        changes, so it creates almost no garbage for the memory pool.
      * The frame is anchored to the bottom-left corner of the screen
        (offsets from that corner), so it stays in the corner on every
        screen size. It moves like every other Tech frame: Reposition
        with controller, the X / Y sliders, or mouse drag on PC.
]]

local Tech = Tech
Tech.Perf = Tech.Perf or {}
local Perf = Tech.Perf

local WM = WINDOW_MANAGER
local EM = EVENT_MANAGER

local UPDATE_NAME = Tech.name .. "PerfUpdate"
local UPDATE_MS   = 500
local FONT        = "$(GAMEPAD_BOLD_FONT)|%d|soft-shadow-thick"

-- Colour steps: good / so-so / bad.
local GOOD, MID, BAD = "57E389", "F6D32D", "F66151"
local FPS_GOOD, FPS_MID   = 50, 30    -- frames per second, at or above
local PING_GOOD, PING_MID = 100, 200  -- milliseconds, at or below

local win = {}
local running = false
local lastFps, lastPing, lastMode -- what the label shows now

local function IsEnabled()
    local sv = Tech.sv
    return sv ~= nil and sv.enabled and sv.perf.enabled
end

local function FpsColor(fps)
    if fps >= FPS_GOOD then
        return GOOD
    elseif fps >= FPS_MID then
        return MID
    end
    return BAD
end

local function PingColor(ping)
    if ping <= PING_GOOD then
        return GOOD
    elseif ping <= PING_MID then
        return MID
    end
    return BAD
end

-- mode: which parts are shown (1 FPS only, 2 ping only, 3 both).
local function BuildText(fps, ping, mode)
    if mode == 1 then
        return string.format("FPS |c%s%d|r", FpsColor(fps), fps)
    elseif mode == 2 then
        return string.format("Ping |c%s%d|r ms", PingColor(ping), ping)
    end
    return string.format("FPS |c%s%d|r   Ping |c%s%d|r ms", FpsColor(fps), fps, PingColor(ping), ping)
end

local function ShownMode()
    local cfg = Tech.sv.perf
    return (cfg.showFps and 1 or 0) + (cfg.showPing and 2 or 0)
end

-- Sets the label; does nothing when the shown numbers did not change.
local function Show(fps, ping)
    local mode = ShownMode()
    if mode == 0 then
        win.label:SetHidden(true)
        lastMode = 0
        return
    end
    if fps ~= lastFps or ping ~= lastPing or mode ~= lastMode then
        lastFps, lastPing, lastMode = fps, ping, mode
        win.label:SetText(BuildText(fps, ping, mode))
    end
    win.label:SetHidden(false)
end

local function OnUpdate()
    if win.tlw:IsHidden() then
        return -- HUD hidden (menus): nothing to draw
    end
    Show(zo_round(GetFramerate() or 0), GetLatency() or 0)
end

local function StopTimer()
    if running then
        running = false
        EM:UnregisterForUpdate(UPDATE_NAME)
    end
end

local function StartTimer()
    if not running then
        running = true
        EM:RegisterForUpdate(UPDATE_NAME, UPDATE_MS, Tech.Guard("Tech FPS / ping", OnUpdate))
    end
end

-- Called whenever the settings, the layout mode or the master switch change.
function Perf.Refresh()
    if not win.tlw then
        return
    end
    lastFps, lastPing, lastMode = nil, nil, nil
    if IsEnabled() then
        StartTimer()
        Show(zo_round(GetFramerate() or 0), GetLatency() or 0)
    else
        StopTimer()
        if Tech.IsLayoutMode() and Tech.sv.perf.enabled then
            Show(60, 48) -- sample while positioning
        else
            win.label:SetHidden(true)
        end
    end
end

function Perf.ApplyLayout()
    if not win.tlw then
        return
    end
    local cfg = Tech.sv.perf
    local s = cfg.scale or 1
    local fontSize = math.max(8, zo_round(cfg.fontSize * s))
    win.label:SetFont(string.format(FONT, fontSize))
    -- Room for "FPS 144   Ping 999 ms" at this size.
    win.tlw:SetDimensions(zo_round(fontSize * 12), zo_round(fontSize * 1.5))
    Tech.UI.AnchorFrame("perf")
    Perf.Refresh()
end

function Perf.Initialize()
    local frame = Tech.UI.CreateFrame("perf", "FPS / ping", "TechPerfWindow", BOTTOMLEFT)
    win.frame = frame
    win.tlw = frame.tlw
    local label = WM:CreateControl("$(parent)Label", win.tlw, CT_LABEL)
    label:SetAnchor(LEFT, win.tlw, LEFT, 4, 0)
    label:SetHorizontalAlignment(TEXT_ALIGN_LEFT)
    label:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    label:SetColor(0.9, 0.92, 0.95, 1)
    label:SetHidden(true)
    win.label = label
end
