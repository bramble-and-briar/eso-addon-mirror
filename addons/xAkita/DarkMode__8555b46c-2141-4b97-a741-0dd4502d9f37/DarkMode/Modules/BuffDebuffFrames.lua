--[[
    DarkMode Buff and Debuff Frames
    Applies a dark tint to buff and debuff icon borders.
]]

DarkMode = DarkMode or {}
DarkMode.BuffDebuffFrames = DarkMode.BuffDebuffFrames or {}

local FRAME_COLOR = { 0.12, 0.12, 0.12, 1 }
local hookedStyleObject

local function ApplyFrameStyle(buffDebuffControl)
    if not buffDebuffControl then
        return
    end

    local frame = buffDebuffControl:GetNamedChild("Frame")
    if frame and frame.SetColor then
        frame:SetColor(unpack(FRAME_COLOR))
    end
end

function DarkMode.BuffDebuffFrames.Initialize()
    local styleObject = ZO_BuffDebuffStyleObject

    if not styleObject or not SecurePostHook or hookedStyleObject == styleObject then
        return
    end

    SecurePostHook(styleObject, "SetupIcon", function(_, buffDebuffControl)
        ApplyFrameStyle(buffDebuffControl)
    end)

    hookedStyleObject = styleObject
end
