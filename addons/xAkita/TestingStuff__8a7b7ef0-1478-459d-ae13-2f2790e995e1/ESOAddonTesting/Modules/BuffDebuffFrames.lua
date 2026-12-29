--[[
    ESO Addon Testing Buff and Debuff Frames
    Buff and debuff borders have independent enable, color and alpha settings.
]]

ESOAddonTesting = ESOAddonTesting or {}
ESOAddonTesting.BuffDebuffFrames = ESOAddonTesting.BuffDebuffFrames or {}

local hookedStyleObject
local activeControls = setmetatable({}, { __mode = "k" })
local WHITE = { 1, 1, 1, 1 }

local function GetFrameSettings(control)
    local settings = ESOAddonTesting.Settings.saved.buffDebuffFrames
    local isDebuff = control.data
        and control.data.effectType == BUFF_EFFECT_TYPE_DEBUFF

    if isDebuff then
        return settings.debuffsEnabled, settings.debuffFrameColor
    end

    return settings.buffsEnabled, settings.buffFrameColor
end

local function ApplyFrameStyle(control)
    if not control then
        return
    end

    local enabled, color = GetFrameSettings(control)
    local frame = control:GetNamedChild("Frame")

    if frame and frame.SetColor then
        frame:SetColor(unpack(enabled and color or WHITE))
    end

    activeControls[control] = true
end

function ESOAddonTesting.BuffDebuffFrames.Apply()
    for control in pairs(activeControls) do
        ApplyFrameStyle(control)
    end
end

function ESOAddonTesting.BuffDebuffFrames.Initialize()
    local styleObject = ZO_BuffDebuffStyleObject
    if not styleObject or not SecurePostHook or hookedStyleObject == styleObject then
        return
    end

    SecurePostHook(styleObject, "SetupIcon", function(_, control)
        ApplyFrameStyle(control)
    end)

    hookedStyleObject = styleObject
end
