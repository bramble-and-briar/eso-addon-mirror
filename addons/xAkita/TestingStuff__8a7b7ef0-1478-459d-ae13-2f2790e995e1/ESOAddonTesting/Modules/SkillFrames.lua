-- ESO Addon Testing Skill Frames

ESOAddonTesting = ESOAddonTesting or {}
ESOAddonTesting.SkillFrames = ESOAddonTesting.SkillFrames or {}

local SETUP_FUNCTIONS = {
    "ZO_GamepadSkillEntryTemplate_Setup",
    "ZO_GamepadCompanionSkillEntryTemplate_Setup",
    "ZO_GamepadArmorySkillEntryTemplate_Setup",
    "ZO_GamepadSkillEntryPreviewRow_Setup",
}
local WHITE = { 1, 1, 1, 1 }
local activeControls = setmetatable({}, { __mode = "k" })

local function ApplyFrameStyle(control)
    if not control then
        return
    end

    activeControls[control] = true
    local settings = ESOAddonTesting.Settings.saved.skillFrames
    local activeColor = settings.enabled and settings.activeColor or WHITE
    local passiveColor = settings.enabled and settings.passiveColor or WHITE

    if control.edgeFrame and control.edgeFrame.SetEdgeColor then
        control.edgeFrame:SetEdgeColor(unpack(activeColor))
    end
    if control.circleFrame and control.circleFrame.SetColor then
        control.circleFrame:SetColor(unpack(passiveColor))
    end
end

function ESOAddonTesting.SkillFrames.Apply()
    for control in pairs(activeControls) do
        ApplyFrameStyle(control)
    end
end

function ESOAddonTesting.SkillFrames.Initialize()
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
