-- Skyrim Dialogue: moves ESO's own gamepad dialogue controls into a Skyrim layout.
-- ESO still handles input, choices, costs, quest rewards and fonts/colours.

local ADDON_NAME = "SkyrimDialogue"

-- Tweak these. Positions are fractions of the screen (0 = left/top, 1 = right/bottom).
local CONFIG = {
    lineX           = 0.73,  -- vertical divider
    choiceY         = 0.62,  -- preferred height of the highlighted choice
    areaAbove       = 0.18,  -- list space above the highlighted choice
    areaBelow       = 0.18,  -- list space below it
    lineHalf        = 0.09,  -- divider length above and below the marker
    keepYourCamera  = true,  -- true: no ESO cinematic camera, like Skyrim
    freeCamera      = true,  -- right stick turns the camera while talking
    hideAfterSpeech = true,  -- subtitle fades once the voice line ends
    fadeDelayMs     = 1000,
    splitParagraphs = true,  -- voiced lines: one paragraph at a time
    charsPerSecond  = 14,    -- first guess at speaking speed, adjusts as you listen
}

local LIST_WIDTH = 590       -- ESO's own choice width, narrowed if the screen needs it
local TEXT_ALPHA = 0.8       -- ambient subtitles are drawn slightly see-through
local HALF_ROW = 24
local MARKER = 18

local lines = {}

local function DrawLine(index, x1, y1, x2, y2)
    local line = lines[index]
    if not line then
        line = WINDOW_MANAGER:CreateControl(ADDON_NAME .. "Line" .. index, ZO_InteractWindow_Gamepad, CT_LINE)
        local r, g, b = ZO_NORMAL_TEXT:UnpackRGB() -- ambient speaker name colour
        line:SetColor(r, g, b, TEXT_ALPHA)
        line:SetThickness(2)
        lines[index] = line
    end
    line:ClearAnchors()
    line:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, x1, y1)
    line:SetAnchor(BOTTOMRIGHT, GuiRoot, TOPLEFT, x2, y2)
end

local function DrawDiamond(first, x, y, r)
    DrawLine(first,     x - r, y, x, y - r)
    DrawLine(first + 1, x, y - r, x + r, y)
    DrawLine(first + 2, x + r, y, x, y + r)
    DrawLine(first + 3, x, y + r, x - r, y)
end

local subtitle, backing
local subtitleHeight = 0

local function CreateSubtitle()
    local window = ZO_InteractWindow_Gamepad
    subtitle = WINDOW_MANAGER:CreateControl(ADDON_NAME .. "Subtitle", window, CT_LABEL)
    subtitle:SetFont("ZoFontGamepad42") -- same as ambient subtitles, never shrinks
    subtitle:SetColor(1, 1, 1, 1) -- ambient speech is white
    subtitle:SetAlpha(TEXT_ALPHA) -- also lightens the backing to match ambient
    subtitle:SetHorizontalAlignment(TEXT_ALIGN_CENTER)

    local function Piece(name, file)
        local t = WINDOW_MANAGER:CreateControl(ADDON_NAME .. name, subtitle, CT_TEXTURE)
        t:SetTexture("EsoUI/Art/Subtitles/" .. file)
        t:SetAlpha(0.6)
        t:SetDrawLayer(DL_BACKGROUND)
        return t
    end
    backing = Piece("Backing", "subtitle_background_centerBlur.dds")
    backing:SetAnchor(TOP, subtitle, TOP, 0, -20)
    backing:SetAnchor(BOTTOM, subtitle, BOTTOM, 0, 20)

    local left = Piece("BackingLeft", "subtitle_background_blurCap.dds")
    left:SetWidth(64)
    left:SetAnchor(TOPRIGHT, backing, TOPLEFT)
    left:SetAnchor(BOTTOMRIGHT, backing, BOTTOMLEFT)

    local right = Piece("BackingRight", "subtitle_background_blurCap.dds")
    right:SetWidth(64)
    right:SetTextureCoords(1, 0, 0, 1)
    right:SetAnchor(TOPLEFT, backing, TOPRIGHT)
    right:SetAnchor(BOTTOMLEFT, backing, BOTTOMRIGHT)
end

local function ShowText(text)
    subtitle:SetText(text)
    backing:SetWidth(subtitle:GetTextWidth())
    subtitle:SetHidden(text == "")
end

local function OptionWidth()
    local free = GuiRoot:GetWidth() * (1 - CONFIG.lineX) - 40 - 30
    return math.min(LIST_WIDTH, free)
end

local function Layout()
    local width, height = GuiRoot:GetDimensions()
    local window = ZO_InteractWindow_Gamepad
    local container = window:GetNamedChild("Container")

    -- NPC speech: same place and wrap width as ESO's ambient subtitles
    subtitle:SetWidth(ZO_SubtitlesText:GetWidth())
    subtitle:ClearAnchors()
    subtitle:SetAnchor(BOTTOM, ZO_SubtitlesText, BOTTOM)

    -- Long speeches push the choices up so the two never overlap
    local textTop = ZO_SubtitlesText:GetBottom() - subtitleHeight - 20
    local half = height * CONFIG.lineHalf
    local below = height * CONFIG.areaBelow
    local above = height * CONFIG.areaAbove
    local centreY = math.min(height * CONFIG.choiceY, textTop - half)
    centreY = math.max(centreY, above)
    below = math.max(half, math.min(below, textTop - centreY))
    local lineX = width * CONFIG.lineX

    -- Choices: right of the divider. The highlighted one stays level with the marker.
    local area = container:GetNamedChild("Interact")
    area:ClearAnchors()
    area:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, lineX + 40, centreY - above)
    area:SetDimensions(OptionWidth(), above + below)

    local list = area:GetNamedChild("List")
    list:ClearAnchors()
    list:SetAnchorFill(area)
    -- the list's centre must sit on the marker even though above/below may differ
    GAMEPAD_INTERACTION.itemList:SetFixedCenterOffset((above - below) / 2 - HALF_ROW)

    -- NPC name: left of the divider
    local title = window:GetNamedChild("Title")
    title:ClearAnchors()
    title:SetAnchor(RIGHT, GuiRoot, TOPLEFT, lineX - 45, centreY)
    title:SetColor(ZO_NORMAL_TEXT:UnpackRGB())
    title:SetAlpha(TEXT_ALPHA)

    -- Divider and diamond marker
    DrawDiamond(1, lineX, centreY, MARKER)
    DrawDiamond(5, lineX, centreY, MARKER / 2)
    DrawLine(9, lineX, centreY - half, lineX, centreY - MARKER)
    DrawLine(10, lineX, centreY + MARKER, lineX, centreY + half)
end

-- Subtitle timing. ESO only tells us whether a voice line is playing, not where
-- it is up to, so paragraphs advance by length. A finished line gives its real
-- duration, which is used for replays and to refine the guess for new lines.
local TICK = ADDON_NAME .. "Tick"
local line -- the current NPC line
local durations = {}
local speed = CONFIG.charsPerSecond

local function HasVoice()
    return IsInteractVOPlaying() or CanReplayLastInteractVO()
end

local function PartSeconds(index)
    local part = line.parts[index]
    local total = durations[line.full]
    if total then return total * #part / line.length end
    return math.max(2, #part / speed)
end

local function ShowPart(index, now)
    line.index = index
    line.partStart = now
    ShowText(line.parts[index])
end

local function StopTicking()
    EVENT_MANAGER:UnregisterForUpdate(TICK)
end

local function Tick()
    local now = GetFrameTimeSeconds()

    if IsInteractVOPlaying() then
        if not line.voiceStart then
            line.voiceStart = now
            ShowPart(1, now)
        end
        line.silentSince = nil
        if line.index < #line.parts and now - line.partStart >= PartSeconds(line.index) then
            ShowPart(line.index + 1, now)
        end
        return
    end

    if not line.voiceStart then
        -- no voice turned up: show everything and leave it there
        if now - line.created > 1.5 then
            ShowText(line.full)
            StopTicking()
        end
        return
    end

    -- ignore tiny gaps between one voice file and the next
    line.silentSince = line.silentSince or now
    if now - line.silentSince < 0.4 then return end

    local spoken = line.silentSince - line.voiceStart
    if not line.measured and spoken > 2 then
        line.measured = true
        durations[line.full] = spoken
        speed = math.min(20, math.max(10, (speed + line.length / spoken) / 2))
    end

    if line.index < #line.parts then
        -- the guess ran slow: finish off the remaining paragraphs
        if now - line.partStart >= 2 then ShowPart(line.index + 1, now) end
    elseif now - line.silentSince >= CONFIG.fadeDelayMs / 1000 then
        if CONFIG.hideAfterSpeech and CanReplayLastInteractVO() then subtitle:SetHidden(true) end
        StopTicking()
    end
end

local function StartTicking()
    EVENT_MANAGER:UnregisterForUpdate(TICK)
    EVENT_MANAGER:RegisterForUpdate(TICK, 100, Tick)
end

local function NewLine(bodyText)
    bodyText = bodyText or ""
    local parts, length = {}, 0
    for part in bodyText:gmatch("[^\r\n]+") do
        if part:find("%S") then
            parts[#parts + 1] = part
            length = length + #part
        end
    end
    if not CONFIG.splitParagraphs or #parts < 2 then
        parts, length = { bodyText }, math.max(1, #bodyText)
    end

    line = { full = bodyText, parts = parts, length = length, index = 1, created = GetFrameTimeSeconds() }
    line.partStart = line.created

    -- size the layout for the biggest thing this line will show
    local voiced = HasVoice()
    subtitleHeight = 0
    for _, text in ipairs(voiced and parts or { bodyText }) do
        ShowText(text)
        subtitleHeight = math.max(subtitleHeight, subtitle:GetTextHeight())
    end
    -- non-voiced lines appear all at once
    ShowText(voiced and parts[1] or bodyText)
    StartTicking()
end

-- A voice line started or stopped. Starting again means Replay was pressed.
local function OnVoiceChanged()
    if line and line.voiceStart and line.silentSince and IsInteractVOPlaying() then
        line.voiceStart, line.silentSince = nil, nil
        StartTicking()
    elseif line and IsInteractVOPlaying() then
        StartTicking()
    end
end

-- Camera. Three things stop the right stick turning it during dialogue:
-- ESO's close-up camera, menu mode, and menus swallowing the stick.
local talking = false

local function ApplyCamera()
    if not talking then return end
    if CONFIG.keepYourCamera then SetInteractionUsingInteractCamera(false) end
    if CONFIG.freeCamera then SetGameCameraUIMode(false) end
end

-- ESO can switch the camera back a moment after a new line, so apply again
local function HoldCamera()
    ApplyCamera()
    zo_callLater(ApplyCamera, 100)
    zo_callLater(ApplyCamera, 500)
end

local function SetStickFree(free)
    if free and CONFIG.freeCamera then
        SCENE_MANAGER.UpdateDirectionalInput = function()
            DIRECTIONAL_INPUT:Consume(ZO_DI_LEFT_STICK)
        end
    else
        SCENE_MANAGER.UpdateDirectionalInput = nil -- back to ESO's own
    end
end

-- ESO's list only claims the left stick for up/down, so left/right would walk
-- your character. This claims the whole stick after the list has read it.
local stickBlocker = {}
function stickBlocker:UpdateDirectionalInput()
    DIRECTIONAL_INPUT:Consume(ZO_DI_LEFT_STICK)
    SetGamepadLeftStickConsumedByUI(true)
end

local function OnSceneStateChange(_, newState)
    if newState == SCENE_SHOWING then
        if CONFIG.keepYourCamera then SetInteractionUsingInteractCamera(false) end
        Layout()
    elseif newState == SCENE_SHOWN then
        talking = true
        SetStickFree(true)
        if CONFIG.freeCamera then DIRECTIONAL_INPUT:Activate(stickBlocker, GuiRoot) end
        HoldCamera()
        Layout()
    elseif newState == SCENE_HIDING then
        talking = false
        SetStickFree(false)
        DIRECTIONAL_INPUT:Deactivate(stickBlocker)
        StopTicking()
        -- hand menu mode back so ESO can close the dialogue normally
        if CONFIG.freeCamera then SetGameCameraUIMode(true) end
    elseif newState == SCENE_HIDDEN then
        if CONFIG.keepYourCamera then SetInteractionUsingInteractCamera(true) end
    end
end

local function OnLoaded(_, name)
    if name ~= ADDON_NAME then return end
    EVENT_MANAGER:UnregisterForEvent(ADDON_NAME, EVENT_ADD_ON_LOADED)

    local window = ZO_InteractWindow_Gamepad
    local container = window:GetNamedChild("Container")
    local area = container:GetNamedChild("Interact")
    local list = area:GetNamedChild("List")

    -- Remove ESO's side panel, header divider and scroll arrows
    window:GetNamedChild("BG"):SetAlpha(0)
    container:GetNamedChild("Divider"):SetAlpha(0)
    list:GetNamedChild("ScrollUp"):SetAlpha(0)
    list:GetNamedChild("ScrollDown"):SetAlpha(0)

    -- ESO's own text box shrinks long speeches, so use ours instead
    container:GetNamedChild("Text"):SetAlpha(0)
    CreateSubtitle()
    subtitle:SetWidth(ZO_SubtitlesText:GetWidth())

    -- Let choices wrap instead of running off a narrow screen
    local option = GAMEPAD_INTERACTION.itemList.dataTypes["ZO_ChatterOption_Gamepad"]
    local setup = option.setupFunction
    option.setupFunction = function(control, ...)
        control:SetWidth(OptionWidth())
        return setup(control, ...)
    end

    -- Centre the list on our own region instead of the screen
    GAMEPAD_INTERACTION.itemList:SetAlignToScreenCenter(false)

    local scene = SCENE_MANAGER:GetScene("gamepadInteract")
    scene:RegisterCallback("StateChange", OnSceneStateChange)

    -- Bottom bar: no background on any screen, buttons untouched
    ZO_KeybindStripGamepadBackgroundTexture:SetHidden(true)

    -- Re-run when the NPC says something new
    SecurePostHook(GAMEPAD_INTERACTION, "ResetInteraction", function(_, bodyText)
        NewLine(bodyText)
        HoldCamera()
        Layout()
        zo_callLater(Layout, 10)
    end)
    -- ESO calls this whenever a voice line starts or stops
    SecurePostHook(GAMEPAD_INTERACTION, "RefreshReplay", OnVoiceChanged)
end

EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_ADD_ON_LOADED, OnLoaded)
