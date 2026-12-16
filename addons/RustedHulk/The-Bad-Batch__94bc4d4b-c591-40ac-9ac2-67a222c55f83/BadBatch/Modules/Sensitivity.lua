--[[
    Sensitivity
    Part of "The Bad Batch" PvP suite for The Elder Scrolls Online (PS5 / console), by RustedHulk.

    Lets the game's own Look Sensitivity sliders (Options > Camera) go past
    their normal maximum, up to 10x.
    1.0x = the game's own maximum Look Sensitivity.

    How it works (Dec 2026):
      * The game stores look speed as two gamepad settings,
        GAMEPAD_SETTING_CAMERA_SENSITIVITY_X and _Y. Its Options > Camera
        sliders go from 0.65 to 1.05 (default 0.85). Those limits live only
        in the game's Lua options table (ZO_SharedOptions_SettingsData), which
        the options screen reads by reference each time it opens.
      * While the tool is on we raise maxValue there, so the game's own slider
        goes higher. The player moves that slider and the game's own code
        saves the value.
      * Add-ons cannot set the speed themselves on console. SetSetting is a
        private function, and PS5 also refuses it when an add-on starts the
        call through game code: 0.6.0 tried a tail call from zo_callLater into
        ZO_Options_SliderOnValueChanged and got "Attempt to access a private
        function 'SetSetting' from insecure code ... The callstack became
        untrusted". So this tool has no speed sliders of its own.
        GUESS: that the engine keeps values above 1.05 (Status shows it).
]]

local ADDON_NAME = "BadBatch_Sensitivity"

Sensitivity = Sensitivity or {}
local SE = Sensitivity

SE.name        = ADDON_NAME
SE.displayName = "Sensitivity"
SE.version     = "0.7.6"

local SV_VERSION = 1

local TEX_ICON = "BadBatch/textures/bb_sens.dds"

local GAME_MIN     = 0.65  -- the game's own slider limits (optionspanel_camera_shared.lua)
local GAME_MAX     = 1.05
local STEP_MULT    = 0.1   -- one press on the game's slider = 0.1x
local TOLERANCE    = 0.011 -- the game keeps 2 decimals

SE.defaults = {
    enabled = false,
    top     = 10,     -- highest speed the game's slider can reach, in multiples of GAME_MAX
}

local TOP_CHOICES = {
    { name = "2x",  data = 2 },
    { name = "3x",  data = 3 },
    { name = "5x",  data = 5 },
    { name = "10x", data = 10 },
}

local function Mult(gameValue) return (tonumber(gameValue) or GAME_MAX) / GAME_MAX end
local function MultText(m) return string.format("%.1fx", tonumber(m) or 0) end

local function ReadGame()
    local x = tonumber(GetSetting(SETTING_TYPE_GAMEPAD, GAMEPAD_SETTING_CAMERA_SENSITIVITY_X))
    local y = tonumber(GetSetting(SETTING_TYPE_GAMEPAD, GAMEPAD_SETTING_CAMERA_SENSITIVITY_Y))
    return x, y
end

local function MasterOn()
    return not (BadBatch and BadBatch.IsEnabled) or BadBatch:IsEnabled()
end

function SE:Active()
    return self.sv.enabled and MasterOn()
end

local function Refresh()
    if BadBatch and BadBatch.Refresh then BadBatch:Refresh() end
end

-- Names as the game shows them, so the directions match the player's language.
local function GameText(id, fallback)
    local s = id and GetString(id)
    if s == nil or s == "" then return fallback end
    return s
end

local function CameraPanelName()
    local s = SETTING_PANEL_CAMERA and GetString("SI_SETTINGSYSTEMPANEL", SETTING_PANEL_CAMERA)
    if s == nil or s == "" then return "Camera" end
    return s
end

local function WhereText()
    return "Options > " .. CameraPanelName()
end

---------------------------------------------------------------------------
-- Raise / restore the top of the game's own sliders
---------------------------------------------------------------------------

local function GameSliderData(settingId)
    local panels = ZO_SharedOptions_SettingsData
    local panel = panels and SETTING_PANEL_CAMERA and panels[SETTING_PANEL_CAMERA]
    local system = panel and panel[SETTING_TYPE_GAMEPAD]
    return system and system[settingId]
end

SE.original = {}

function SE:SetGameSliderRaised(raised)
    local found = 0
    for _, id in ipairs({ GAMEPAD_SETTING_CAMERA_SENSITIVITY_X, GAMEPAD_SETTING_CAMERA_SENSITIVITY_Y }) do
        local data = GameSliderData(id)
        if data then
            found = found + 1
            local orig = self.original[id]
            if not orig then
                orig = {
                    maxValue = data.maxValue,
                    gamepadValueStepPercent = data.gamepadValueStepPercent,
                    showValueFunc = data.showValueFunc,
                }
                self.original[id] = orig
            end
            if raised then
                local top = GAME_MAX * (tonumber(self.sv.top) or 10)
                local min = data.minValue or GAME_MIN
                data.maxValue = top
                -- one press = 0.1x
                data.gamepadValueStepPercent = (GAME_MAX * STEP_MULT) / (top - min) * 100
                -- the game shows 0..100; show 0.6x .. 10.0x instead
                data.showValueFunc = function(value) return MultText(Mult(value)) end
            else
                data.maxValue = orig.maxValue
                data.gamepadValueStepPercent = orig.gamepadValueStepPercent
                data.showValueFunc = orig.showValueFunc
            end
        end
    end
    self.found = found
    self.raised = raised and found > 0
end

function SE:Update()
    self:SetGameSliderRaised(self:Active())
    Refresh()
end

---------------------------------------------------------------------------
-- Status texts
---------------------------------------------------------------------------

local function SpeedText()
    local gx, gy = ReadGame()
    if not (gx and gy) then return "unknown" end
    if math.abs(gx - gy) <= TOLERANCE then return MultText(Mult(gx)) .. " both" end
    return "H " .. MultText(Mult(gx)) .. " · V " .. MultText(Mult(gy))
end

function SE:StatusText()
    local sv = self.sv
    local gx, gy = ReadGame()
    local above = (gx and gx > GAME_MAX + TOLERANCE) or (gy and gy > GAME_MAX + TOLERANCE)
    if self.found == 0 then return "Camera options not found" end
    if not sv.enabled then
        return above and "Off, speed still above 1.0x" or "Off"
    end
    if not MasterOn() then return "Off: All Tools is off" end
    if above then return "Working: above 1.0x" end
    return "Ready: set speed in " .. WhereText()
end

---------------------------------------------------------------------------
-- Bad Batch menu
---------------------------------------------------------------------------

function SE:RegisterBadBatchMenu()
    if not (BadBatch and BadBatch.RegisterTool) then return end
    local sv, def = self.sv, self.defaults
    local function Off() return not sv.enabled end
    local hName = GameText(SI_GAMEPAD_OPTIONS_CAMERA_SENSITIVITY_X, "Horizontal Look Sensitivity")
    local vName = GameText(SI_GAMEPAD_OPTIONS_CAMERA_SENSITIVITY_Y, "Vertical Look Sensitivity")
    local how = "Go to " .. WhereText() .. " and move " .. hName .. " and " .. vName
        .. " past the old end. 1.0x is the game's old maximum. Each press is 0.1x."

    BadBatch:RegisterTool({
        id = "sensitivity",
        icon = TEX_ICON,
        name = "Sensitivity",
        order = 50,
        isOn = function() return sv.enabled end,
        description = "Lets the game's own camera speed sliders go faster than normal, up to 10x.",
        pages = {
            {
                name = "Sensitivity",
                description = "Turn it on, then set your speed in " .. WhereText() .. ". The game's sliders now go past 1.0x.",
                options = {
                    { type = "toggle", label = "Enabled", default = def.enabled,
                      tooltip = "On: the game's " .. hName .. " and " .. vName .. " sliders in " .. WhereText()
                          .. " go up to your top speed. Off: they stop at 1.0x again. A speed you already set stays until you change it there.",
                      get = function() return sv.enabled end,
                      set = function(v) sv.enabled = v; self:Update() end },
                    { type = "choice", label = "Top speed", default = def.top,
                      tooltip = "How far the game's sliders go. A lower top needs fewer presses to get there. 1.0x is the game's normal maximum.",
                      choices = TOP_CHOICES,
                      get = function() return sv.top end,
                      set = function(v) sv.top = v; self:Update() end,
                      disabled = Off },
                    { type = "info", label = "How to set your speed", value = WhereText, tooltip = how },
                    { type = "info", label = "Your speed now", value = SpeedText,
                      tooltip = "Your current camera speed from the game. 1.0x is the game's normal maximum." },
                    { type = "info", label = "Status", value = function() return self:StatusText() end,
                      tooltip = "Ready means the game's sliders are raised. Working means your speed is above 1.0x and the game kept it. If it falls back to 1.0x after a load screen, tell us: the game may not keep faster speeds." },
                    -- Info footer
                    { type = "info", label = "Game slider top", diag = true,
                      value = function() return self.raised and MultText(tonumber(sv.top) or 10) or "1.0x" end },
                },
            },
        },
    })
end

---------------------------------------------------------------------------
-- Init
---------------------------------------------------------------------------

function SE:Initialize()
    self.sv = ZO_SavedVars:NewAccountWide("Sensitivity_SV", SV_VERSION, nil, self.defaults)
    local sv = self.sv
    local okTop = false
    for _, c in ipairs(TOP_CHOICES) do if c.data == sv.top then okTop = true end end
    if not okTop then sv.top = self.defaults.top end
    -- 0.6.0 leftovers
    sv.link, sv.h, sv.v, sv.before, sv.method = nil, nil, nil, nil, nil

    self:SetGameSliderRaised(self:Active())
    self:RegisterBadBatchMenu()

    if BadBatch and BadBatch.OnEnabledChanged then
        BadBatch:OnEnabledChanged(function() self:Update() end)
    end
end

-- Bundled in the Bad Batch add-on: wait for "BadBatch" to load.
local HOST_ADDON = "BadBatch"

EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_ADD_ON_LOADED, function(_, addonName)
    if addonName ~= HOST_ADDON then return end
    EVENT_MANAGER:UnregisterForEvent(ADDON_NAME, EVENT_ADD_ON_LOADED)
    SE:Initialize()
end)
