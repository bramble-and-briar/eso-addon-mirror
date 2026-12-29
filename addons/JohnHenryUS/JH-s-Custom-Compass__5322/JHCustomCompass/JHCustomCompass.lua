--[[
    JH's Custom Compass

    A compass-only customizer for the stock ESO compass.

    Replaces CompassMaintenance (drag-move, width, height, lock, overall
    scale, center-pin text scale) and adds: label vertical offset, hide
    label text, compass pin scale, bar opacity, and a cardinal-letter
    (N/E/S/W) toggle.

    How it survives the stock UI re-laying out the compass:
      * The stock CompassFrame:UpdateWidth() resets the compass width on
        every EVENT_PLAYER_ACTIVATED and EVENT_SCREEN_RESIZED. A
        SecurePostHook on that method re-applies the custom size the
        moment the stock code finishes.
      * Own handlers for EVENT_PLAYER_ACTIVATED / EVENT_SCREEN_RESIZED /
        EVENT_GAMEPAD_PREFERRED_MODE_CHANGED re-apply everything (stock
        handlers registered first, so ours run after theirs).
      * A throttled guard post-hooked onto Compass:OnUpdate verifies the
        frame size, position, label anchor/scale/visibility, compass
        alpha/scale, pin scales and cardinal state a few times a second
        and repairs anything the stock UI (boss-bar style re-application,
        template swaps) has stomped. All hooks are SecurePostHook, so
        nothing here taints the call stack.

    Pin compatibility: this addon never sets pin dimensions or anchors.
    It only SetScale()s the pin controls that are children of the compass
    container. CustomCompassPins sizes its pins with SetDimensions() in
    its own update loop, so the scale composes instead of fighting, and
    after a compass resize COMPASS_PINS:RefreshPins() is called so the
    library re-lays its pins out against the new width immediately
    (its anchor math reads the container width). Native compass pins are
    positioned by the container itself from its width, so they follow a
    resize on their own. HarvestMap's compass pins ride the same
    container and are untouched.
]]

local ADDON_NAME = "JHCustomCompass"
local SV_TABLE = "JHCustomCompass_SavedVariables"
local SV_VERSION = 1

local JHC = {
    lastGuardCheck = 0,
    lastCardinalCheck = 0,
    lastAppliedWidth = nil,
    lastAppliedHeight = nil,
    mouseDownUnlocked = false,
}

local defaults = {
    enabled = true,
    locked = true,
    width = 650,
    height = 39, -- ZO_COMPASS_FRAME_HEIGHT_KEYBOARD, the stock keyboard height
    compassScale = 1.0,
    labelScale = 1.0,
    labelOffsetY = 0,
    hideLabel = false,
    pinScale = 1.0,
    opacity = 1.0,
    showCardinals = true,
    anchorPoint = 1, -- TOP
    anchorRelativePoint = 1, -- TOP
    anchorOffsetX = 0,
    anchorOffsetY = 40, -- stock keyboard anchor offset
}

local sv

-- ---------------------------------------------------------------------------
-- Stock control accessors. All of these are globals created by the stock UI
-- (esoui/ingame/compass/compassframe.xml and compass.xml), and COMPASS /
-- COMPASS_FRAME are the stock singleton objects (compass.lua /
-- compassframe.lua). COMPASS.container is the native compass container
-- control; COMPASS.centerOverPinLabel is the center-over-pin label
-- (global name ZO_CompassCenterOverPinLabel).
-- ---------------------------------------------------------------------------

local function Frame()
    return ZO_CompassFrame
end

local function CompassControl()
    return ZO_Compass
end

local function Container()
    if COMPASS then
        return COMPASS.container
    end
    return nil
end

local function Label()
    if COMPASS and COMPASS.centerOverPinLabel then
        return COMPASS.centerOverPinLabel
    end
    return ZO_CompassCenterOverPinLabel
end

-- Stock label anchor offsetY from ZO_Compass_Keyboard_Template /
-- ZO_Compass_Gamepad_Template in compass.xml.
local function LabelBaseOffsetY()
    return IsInGamepadPreferredMode() and -12 or -5
end

-- Stock cardinal font from Compass:SetCardinalDirections callers
-- (Compass:ApplyKeyboardStyle / Compass:ApplyGamepadStyle in compass.lua).
local function CardinalFont()
    return IsInGamepadPreferredMode() and "ZoFontGamepadBold34" or "ZoFontHeader4"
end

local function StockFrameHeight()
    return IsInGamepadPreferredMode() and ZO_COMPASS_FRAME_HEIGHT_GAMEPAD or ZO_COMPASS_FRAME_HEIGHT_KEYBOARD
end

-- ---------------------------------------------------------------------------
-- Apply functions
-- ---------------------------------------------------------------------------

function JHC.ApplyPosition()
    local frame = Frame()
    if not frame then return end
    frame:ClearAnchors()
    frame:SetAnchor(sv.anchorPoint, GuiRoot, sv.anchorRelativePoint, sv.anchorOffsetX, sv.anchorOffsetY)
    frame:SetClampedToScreen(true)
end

function JHC.ApplySize()
    local frame = Frame()
    if not frame then return end
    frame:SetWidth(sv.width)
    frame:SetHeight(sv.height)
    -- The frame's end-cap textures have their own heights in the stock
    -- templates; match them to the frame height, keep their stock widths.
    local left = frame:GetNamedChild("Left")
    local right = frame:GetNamedChild("Right")
    if left then left:SetHeight(sv.height) end
    if right then right:SetHeight(sv.height) end

    local compass = CompassControl()
    if compass then
        compass:SetScale(sv.compassScale)
    end

    -- If the size actually changed, make CustomCompassPins re-lay its pins
    -- out against the new container width right away instead of waiting
    -- for its next update pass.
    if JHC.lastAppliedWidth ~= sv.width or JHC.lastAppliedHeight ~= sv.height then
        JHC.lastAppliedWidth = sv.width
        JHC.lastAppliedHeight = sv.height
        if COMPASS_PINS and COMPASS_PINS.RefreshPins then
            COMPASS_PINS:RefreshPins()
        end
    end
end

function JHC.ApplyLabel()
    local label = Label()
    local compass = CompassControl()
    if not label or not compass then return end
    label:ClearAnchors()
    label:SetAnchor(BOTTOM, compass, TOP, 0, LabelBaseOffsetY() + sv.labelOffsetY)
    label:SetScale(sv.labelScale)
    label:SetHidden(sv.hideLabel)
end

function JHC.ApplyOpacity()
    local compass = CompassControl()
    if compass then
        compass:SetAlpha(sv.opacity)
    end
end

function JHC.ApplyCardinals()
    local container = Container()
    if not container then return end
    if sv.showCardinals then
        -- Restore exactly what the stock Compass:SetCardinalDirections sets.
        if COMPASS and COMPASS.SetCardinalDirections then
            COMPASS:SetCardinalDirections(CardinalFont())
        end
    else
        -- The cardinal letters are drawn natively by the container via
        -- SetCardinalDirection(text, font, direction); there is no child
        -- label control to hide. Blanking the text through the game's own
        -- method is the way to remove them.
        local font = CardinalFont()
        container:SetCardinalDirection("", font, CARDINAL_DIRECTION_NORTH)
        container:SetCardinalDirection("", font, CARDINAL_DIRECTION_EAST)
        container:SetCardinalDirection("", font, CARDINAL_DIRECTION_SOUTH)
        container:SetCardinalDirection("", font, CARDINAL_DIRECTION_WEST)
    end
    JHC.lastCardinalCheck = GetFrameTimeMilliseconds()
end

function JHC.ApplyPinScale()
    local container = Container()
    if not container then return end
    local scale = sv.pinScale
    for i = 1, container:GetNumChildren() do
        local child = container:GetChild(i)
        if child and child:GetScale() ~= scale then
            child:SetScale(scale)
        end
    end
end

function JHC.ApplyLock()
    local frame = Frame()
    if not frame then return end
    frame:SetMovable(not sv.locked)
    frame:SetMouseEnabled(not sv.locked)
end

function JHC.ApplyAll()
    if not sv or not sv.enabled then return end
    JHC.ApplyPosition()
    JHC.ApplySize()
    JHC.ApplyLabel()
    JHC.ApplyOpacity()
    JHC.ApplyCardinals()
    JHC.ApplyPinScale()
    JHC.ApplyLock()
end

function JHC.SaveAnchor()
    local frame = Frame()
    if not frame then return end
    local validAnchor, point, _, relativePoint, offsetX, offsetY = frame:GetAnchor()
    if validAnchor then
        sv.anchorPoint = point
        sv.anchorRelativePoint = relativePoint
        sv.anchorOffsetX = offsetX
        sv.anchorOffsetY = offsetY
    end
end

function JHC.RestoreStock()
    local frame = Frame()
    if not frame then return end

    frame:ClearAnchors()
    frame:SetAnchor(TOP, GuiRoot, TOP, 0, IsInGamepadPreferredMode() and 58 or 40)
    frame:SetMovable(false)
    frame:SetMouseEnabled(false)
    frame:SetClampedToScreen(false)
    frame:SetHeight(StockFrameHeight())
    local left = frame:GetNamedChild("Left")
    local right = frame:GetNamedChild("Right")
    if left then left:SetHeight(StockFrameHeight()) end
    if right then right:SetHeight(StockFrameHeight()) end
    -- Let the stock code restore its own width (35% of screen, clamped).
    if COMPASS_FRAME and COMPASS_FRAME.UpdateWidth then
        COMPASS_FRAME:UpdateWidth()
    end

    local compass = CompassControl()
    if compass then
        compass:SetScale(1)
        compass:SetAlpha(1)
    end

    local label = Label()
    if label and compass then
        label:ClearAnchors()
        label:SetAnchor(BOTTOM, compass, TOP, 0, LabelBaseOffsetY())
        label:SetScale(1)
        label:SetHidden(false)
    end

    if COMPASS and COMPASS.SetCardinalDirections then
        COMPASS:SetCardinalDirections(CardinalFont())
    end

    local container = Container()
    if container then
        for i = 1, container:GetNumChildren() do
            local child = container:GetChild(i)
            if child then
                child:SetScale(1)
            end
        end
    end

    JHC.lastAppliedWidth = nil
    JHC.lastAppliedHeight = nil
end

function JHC.ToggleLock()
    if not sv then return end
    sv.locked = not sv.locked
    JHC.ApplyLock()
    if sv.locked then
        JHC.SaveAnchor()
    end
end

-- ---------------------------------------------------------------------------
-- Guard: throttled verify-and-repair, post-hooked onto Compass:OnUpdate
-- (which the stock code calls every frame from the container's OnUpdate
-- handler). Runs its checks a few times a second and only touches a
-- control when its current state disagrees with the saved settings.
-- ---------------------------------------------------------------------------

local function GuardCheck()
    if not sv or not sv.enabled then return end
    local now = GetFrameTimeMilliseconds()
    if now - JHC.lastGuardCheck < 200 then return end
    JHC.lastGuardCheck = now

    local frame = Frame()
    if not frame then return end

    if frame:GetWidth() ~= sv.width or frame:GetHeight() ~= sv.height then
        JHC.ApplySize()
    end

    local compass = CompassControl()
    if compass then
        if compass:GetScale() ~= sv.compassScale then
            compass:SetScale(sv.compassScale)
        end
        if compass:GetAlpha() ~= sv.opacity then
            compass:SetAlpha(sv.opacity)
        end
    end

    local label = Label()
    if label then
        local desiredY = LabelBaseOffsetY() + sv.labelOffsetY
        local _, _, _, _, _, anchorOffsetY = label:GetAnchor()
        if anchorOffsetY ~= desiredY or label:GetScale() ~= sv.labelScale or label:IsHidden() ~= sv.hideLabel then
            JHC.ApplyLabel()
        end
    end

    -- Position is enforced too, except while the mouse is down with the
    -- compass unlocked (a drag may be in progress; the mouse-up handler
    -- snapshots the result into the saved variables).
    if not JHC.mouseDownUnlocked then
        local _, point, _, relativePoint, offsetX, offsetY = frame:GetAnchor()
        if point ~= sv.anchorPoint or relativePoint ~= sv.anchorRelativePoint
            or offsetX ~= sv.anchorOffsetX or offsetY ~= sv.anchorOffsetY then
            JHC.ApplyPosition()
        end
    end

    JHC.ApplyPinScale()

    -- There is no getter for the cardinal letters, so while they are set
    -- to hidden, re-blank them on a slow cadence in case the stock style
    -- code (gamepad-mode change, template re-apply) restored them.
    if not sv.showCardinals and now - JHC.lastCardinalCheck >= 1000 then
        JHC.ApplyCardinals()
    end
end

-- ---------------------------------------------------------------------------
-- Settings panel (LibAddonMenu-2.0)
-- ---------------------------------------------------------------------------

function JHC.BuildMenu()
    local LAM = LibAddonMenu2
    if not LAM then return end

    local panelData = {
        type = "panel",
        name = "JH's Custom Compass",
        displayName = "JH's Custom Compass",
        author = "John Henry (@lowgenius NA)",
        version = "1.0.0",
        slashCommand = "/jhcsettings",
        registerForRefresh = true,
        registerForDefaults = true,
    }

    local function Disabled()
        return not sv.enabled
    end

    local optionsData = {
        {
            type = "description",
            text = "Move, resize and restyle the stock compass - and nothing else. Replaces CompassMaintenance.",
        },
        {
            type = "description",
            text = "I'm happy to accept random in-game gifts as tips - thank you! If you want to help support the development of this and other ESO mods, please see the mod's web page at ESOUI.",
        },
        {
            type = "checkbox",
            name = "Enable JH's Custom Compass",
            tooltip = "Master switch. Turning this off restores the stock compass size, position and label.",
            getFunc = function() return sv.enabled end,
            setFunc = function(value)
                sv.enabled = value
                if value then
                    JHC.ApplyAll()
                else
                    JHC.RestoreStock()
                end
            end,
        },
        {
            type = "checkbox",
            name = "Lock compass position",
            tooltip = "Locked: the compass ignores the mouse. Unlocked: drag the compass where you want it. Same as /jhc.",
            disabled = Disabled,
            getFunc = function() return sv.locked end,
            setFunc = function(value)
                sv.locked = value
                JHC.ApplyLock()
                if value then
                    JHC.SaveAnchor()
                end
            end,
        },
        {
            type = "slider",
            name = "Compass width",
            tooltip = "Width of the compass bar in pixels. The stock game width is 35% of your screen width, clamped between 400 and 800.",
            min = 200,
            max = 2000,
            step = 10,
            disabled = Disabled,
            getFunc = function() return sv.width end,
            setFunc = function(value)
                sv.width = value
                JHC.ApplySize()
            end,
        },
        {
            type = "slider",
            name = "Compass height",
            tooltip = "Height of the compass bar in pixels. Stock keyboard height is 39.",
            min = 16,
            max = 100,
            step = 1,
            disabled = Disabled,
            getFunc = function() return sv.height end,
            setFunc = function(value)
                sv.height = value
                JHC.ApplySize()
            end,
        },
        {
            type = "slider",
            name = "Compass scale",
            tooltip = "Overall scale of the compass control, on top of its width and height.",
            min = 0.5,
            max = 2,
            step = 0.05,
            decimals = 2,
            disabled = Disabled,
            getFunc = function() return sv.compassScale end,
            setFunc = function(value)
                sv.compassScale = value
                JHC.ApplySize()
            end,
        },
        {
            type = "header",
            name = "Center pin label",
        },
        {
            type = "slider",
            name = "Label vertical offset",
            tooltip = "Moves the label text that appears over the center of the compass up (negative) or down (positive), relative to its stock position.",
            min = -80,
            max = 80,
            step = 1,
            disabled = Disabled,
            getFunc = function() return sv.labelOffsetY end,
            setFunc = function(value)
                sv.labelOffsetY = value
                JHC.ApplyLabel()
            end,
        },
        {
            type = "slider",
            name = "Label scale",
            tooltip = "Scale of the center pin label text.",
            min = 0.5,
            max = 2,
            step = 0.05,
            decimals = 2,
            disabled = Disabled,
            getFunc = function() return sv.labelScale end,
            setFunc = function(value)
                sv.labelScale = value
                JHC.ApplyLabel()
            end,
        },
        {
            type = "checkbox",
            name = "Hide label text",
            tooltip = "Hides the center pin label text entirely.",
            disabled = Disabled,
            getFunc = function() return sv.hideLabel end,
            setFunc = function(value)
                sv.hideLabel = value
                JHC.ApplyLabel()
            end,
        },
        {
            type = "header",
            name = "Pins, opacity, cardinals",
        },
        {
            type = "slider",
            name = "Pin scale",
            tooltip = "Scale applied to every pin riding the compass (stock pins and CustomCompassPins pins alike). Pin sizes set by other addons are left alone; this scales on top of them.",
            min = 0.5,
            max = 2,
            step = 0.05,
            decimals = 2,
            disabled = Disabled,
            getFunc = function() return sv.pinScale end,
            setFunc = function(value)
                sv.pinScale = value
                JHC.ApplyPinScale()
            end,
        },
        {
            type = "slider",
            name = "Bar opacity",
            tooltip = "Opacity of the compass. The boss bar, which shares the compass frame, is not faded.",
            min = 0.2,
            max = 1,
            step = 0.05,
            decimals = 2,
            disabled = Disabled,
            getFunc = function() return sv.opacity end,
            setFunc = function(value)
                sv.opacity = value
                JHC.ApplyOpacity()
            end,
        },
        {
            type = "checkbox",
            name = "Show cardinal letters (N/E/S/W)",
            tooltip = "Uncheck to remove the N, E, S and W letters from the compass.",
            disabled = Disabled,
            getFunc = function() return sv.showCardinals end,
            setFunc = function(value)
                sv.showCardinals = value
                JHC.ApplyCardinals()
            end,
        },
        {
            type = "button",
            name = "Reset everything",
            tooltip = "Puts every JH's Custom Compass setting back to its default and restores the stock compass layout.",
            func = function()
                for key, value in pairs(defaults) do
                    sv[key] = value
                end
                JHC.lastAppliedWidth = nil
                JHC.lastAppliedHeight = nil
                JHC.RestoreStock()
                JHC.ApplyAll()
            end,
        },
    }

    LAM:RegisterAddonPanel(ADDON_NAME .. "Panel", panelData)
    LAM:RegisterOptionControls(ADDON_NAME .. "Panel", optionsData)
end

-- ---------------------------------------------------------------------------
-- Load / events
-- ---------------------------------------------------------------------------

local function OnAddonLoaded(_, addonName)
    if addonName ~= ADDON_NAME then return end
    EVENT_MANAGER:UnregisterForEvent(ADDON_NAME, EVENT_ADD_ON_LOADED)

    sv = ZO_SavedVars:NewAccountWide(SV_TABLE, SV_VERSION, nil, defaults)

    JHC.BuildMenu()
    JHC.ApplyAll()

    -- The stock compass code registered its handlers during UI load,
    -- before any addon, so these handlers run after the stock ones and
    -- re-assert the custom layout on top of whatever the stock code did.
    EVENT_MANAGER:RegisterForEvent(ADDON_NAME .. "Activated", EVENT_PLAYER_ACTIVATED, function()
        JHC.ApplyAll()
    end)
    EVENT_MANAGER:RegisterForEvent(ADDON_NAME .. "Resized", EVENT_SCREEN_RESIZED, function()
        JHC.ApplyAll()
    end)
    EVENT_MANAGER:RegisterForEvent(ADDON_NAME .. "ModeChanged", EVENT_GAMEPAD_PREFERRED_MODE_CHANGED, function()
        JHC.ApplyAll()
    end)

    -- Drag bookkeeping: while the mouse is down and the compass is
    -- unlocked, the guard leaves the frame position alone; on mouse up
    -- the resulting anchor is saved.
    EVENT_MANAGER:RegisterForEvent(ADDON_NAME .. "MouseDown", EVENT_GLOBAL_MOUSE_DOWN, function()
        JHC.mouseDownUnlocked = sv ~= nil and not sv.locked
    end)
    EVENT_MANAGER:RegisterForEvent(ADDON_NAME .. "MouseUp", EVENT_GLOBAL_MOUSE_UP, function()
        if JHC.mouseDownUnlocked and sv and sv.enabled then
            JHC.SaveAnchor()
        end
        JHC.mouseDownUnlocked = false
    end)

    -- The stock width stomp, fixed at the exact point it happens:
    -- CompassFrame:UpdateWidth() runs on player-activated and on screen
    -- resize and always resets the width to 35% of the screen.
    if COMPASS_FRAME and COMPASS_FRAME.UpdateWidth then
        SecurePostHook(COMPASS_FRAME, "UpdateWidth", function()
            if sv and sv.enabled then
                JHC.ApplySize()
            end
        end)
    end

    -- The guard rides the stock compass update.
    if COMPASS and COMPASS.OnUpdate then
        SecurePostHook(COMPASS, "OnUpdate", GuardCheck)
    end

    SLASH_COMMANDS["/jhc"] = function()
        JHC.ToggleLock()
    end
end

EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_ADD_ON_LOADED, OnAddonLoaded)
