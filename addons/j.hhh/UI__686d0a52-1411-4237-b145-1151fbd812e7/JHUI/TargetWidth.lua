MyUIMover.Register(function()
local BUI=MyUIMover
local GAMEPAD_TARGET_WIDTH = 330
local TARGET_WIDTH_CHECK_NAME = "MyUIMover_GamepadTargetWidth"
local savedTargetWidth = nil
local savedTargetInnerWidths = {}

local function NativeTargetChild(frame, suffix)
    if not frame then return nil end
    local child = frame.GetNamedChild and frame:GetNamedChild(suffix)
    if child then return child end
    local name = frame.GetName and frame:GetName()
    return name and _G[name .. suffix] or nil
end

local function SaveAndSetInnerWidth(control, width)
    if not control or not control.GetWidth or not control.SetWidth then return end
    if savedTargetInnerWidths[control] == nil then
        savedTargetInnerWidths[control] = control:GetWidth()
    end
    if math.abs(control:GetWidth() - width) > 0.1 then
        control:SetWidth(width)
    end
end

-- A center texture only spans the gap between the left and right end caps.
-- Setting it to the full 320 made the dark interior overshoot the outer frame.
local function ResizeTargetSegment(parent, width, leftSuffix, centerSuffix, rightSuffix)
    if not parent then return end
    local left = NativeTargetChild(parent, leftSuffix)
    local right = NativeTargetChild(parent, rightSuffix)
    local center = NativeTargetChild(parent, centerSuffix)
    if center then
        local leftWidth = (left and left.GetWidth and left:GetWidth()) or 0
        local rightWidth = (right and right.GetWidth and right:GetWidth()) or 0
        SaveAndSetInnerWidth(center, math.max(1, width - leftWidth - rightWidth))
    end
end

local function IsGamepadTargetLayout()
    return (IsConsoleUI and IsConsoleUI()) or
        (IsInGamepadPreferredMode and IsInGamepadPreferredMode())
end

local function EnforceGamepadTargetWidth()
    local frame = ZO_TargetUnitFramereticleover
    if not frame then return end
    if IsGamepadTargetLayout() then
        if frame:GetScale() ~= 1.10 then frame:SetScale(1.10) end
        if not savedTargetWidth then savedTargetWidth = frame:GetWidth() end
        if math.abs(frame:GetWidth() - GAMEPAD_TARGET_WIDTH) > 0.1 then
            frame:SetWidth(GAMEPAD_TARGET_WIDTH)
        end
        -- Native ESO target backgrounds are segmented. Their center width must
        -- exclude both fixed end caps; the dark background lives in BgContainer
        -- on templates that use it, rather than in a direct BgCenter child.
        local bg = NativeTargetChild(frame, "BgContainer")
        if bg then
            SaveAndSetInnerWidth(bg, GAMEPAD_TARGET_WIDTH)
            ResizeTargetSegment(bg, GAMEPAD_TARGET_WIDTH, "BgLeft", "BgCenter", "BgRight")
        else
            ResizeTargetSegment(frame, GAMEPAD_TARGET_WIDTH, "BgLeft", "BgCenter", "BgRight")
        end
        ResizeTargetSegment(frame, GAMEPAD_TARGET_WIDTH, "FrameLeft", "FrameCenter", "FrameRight")
    elseif savedTargetWidth then
        frame:SetScale(1)
        -- Only alter the gamepad layout; leave normal keyboard sizing intact.
        if math.abs(frame:GetWidth() - GAMEPAD_TARGET_WIDTH) < 0.1 then
            frame:SetWidth(savedTargetWidth)
        end
        savedTargetWidth = nil
        for control, originalWidth in pairs(savedTargetInnerWidths) do
            if control and control.GetWidth and control.SetWidth then
                control:SetWidth(originalWidth)
            end
        end
        savedTargetInnerWidths = {}
    end
end


BUI.ApplyTargetWidth=EnforceGamepadTargetWidth
EnforceGamepadTargetWidth()
end)
