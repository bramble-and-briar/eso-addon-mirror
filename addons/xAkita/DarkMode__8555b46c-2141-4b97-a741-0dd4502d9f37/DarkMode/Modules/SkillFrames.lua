--[[
    DarkMode Skill Frames
    Applies the shared charcoal tint to Gamepad active and passive skill frames.
]]

DarkMode = DarkMode or {}
DarkMode.SkillFrames = DarkMode.SkillFrames or {}

local SETUP_FUNCTIONS =
{
    "ZO_GamepadSkillEntryTemplate_Setup",
    "ZO_GamepadCompanionSkillEntryTemplate_Setup",
    "ZO_GamepadArmorySkillEntryTemplate_Setup",
    "ZO_GamepadSkillEntryPreviewRow_Setup",
}

local function ApplyFrameStyle(control)
    if not control then
        return
    end

    local color = DarkMode.Theme.MENU_PANEL_TINT
    local edgeFrame = control.edgeFrame
    local circleFrame = control.circleFrame

    if edgeFrame and edgeFrame.SetEdgeColor then
        edgeFrame:SetEdgeColor(unpack(color))
    end

    if circleFrame and circleFrame.SetColor then
        circleFrame:SetColor(unpack(color))
    end
end

function DarkMode.SkillFrames.Initialize()
    if not SecurePostHook then
        return
    end

    for _, functionName in ipairs(SETUP_FUNCTIONS) do
        if _G[functionName] then
            SecurePostHook(functionName, function(control)
                ApplyFrameStyle(control)
            end)
        end
    end
end
