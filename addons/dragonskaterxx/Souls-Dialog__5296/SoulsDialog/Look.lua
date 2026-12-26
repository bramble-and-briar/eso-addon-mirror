-- Everything you see: the subtitles, the panel with choices, the framed menu of merchants, and the strip
-- with the key when you look at something you can use.
-- The game's own choice and reward controls are placed on top of this artwork, not copied.
-- Sizes are for a screen 1080 high and are multiplied by "unit", which includes the size setting.

local SD = SoulsDialog
local ADDON_NAME = "SoulsDialog"
local Look = {}
SD.Look = Look

local ART = "SoulsDialog/textures/"
local PINS = "EsoUI/Art/Icons/ServiceMapPins/servicepin_"
local GARAMOND = "SoulsDialog/fonts/EBGaramond-Medium.slug"
local GAME_FONT = "$(ANTIQUE_FONT)"
local LATIN = { en = true, de = true, fr = true, es = true }

local FADE_MS, DARKEN_MS = 150, 600
local REWARD_COLUMNS, REWARD_GAP, CURRENCY_HEIGHT = 2, 8, 30
local REWARDS_WIDTH = REWARD_COLUMNS * ZO_REWARD_SIZE_X + REWARD_GAP

-- The framed menu
local TITLE_HEIGHT, MENU_TOP = 65, 82           -- the dark sheet starts below the name
local FRAME_X, FRAME_Y, FRAME_FOOT = 25, 16, 61
local CORNER, EDGE, SIDE = 64, 256, 1024        -- lengths the textures were drawn for

local PROMPT_NAME_HEIGHT = 55   -- the name above the interact prompt, with its gap

local window = ZO_InteractWindow
local options                   -- the game's ten choice labels
local unit, screenWidth, screenHeight = 1, 1920, 1080
local fade, subtitle, band, box, panel, menu, glow
local underlines, textWidths = {}, {}
local confirmHint, leaveHint
local subtitleAt, boxAt, animatedAt = 0, 0, 0
local subtitleAlpha, boxAlpha = 1, 1
local isPanel = false
local darkness, wantDark = 0, false     -- the black at the bottom, from 0 to 1

local prompt, promptHint        -- the strip shown before a talk, see "The interact prompt"
local promptOn, promptShown, promptMoving = false, false, false
local promptAt, promptAlpha = 0, 1
local shownAction, shownName, shownInfo, shownWithoutKey, shownEnabled, shownR, shownG, shownB

------------------------------------------------------------------------
-- Building blocks
------------------------------------------------------------------------

local function Texture(name, parent, file, level)
    local texture = WINDOW_MANAGER:CreateControl(ADDON_NAME .. name, parent, CT_TEXTURE)
    if file then texture:SetTexture(ART .. file .. ".dds") end
    texture:SetDrawLayer(DL_BACKGROUND)
    texture:SetDrawLevel(level)
    return texture
end

local function Label(name, parent, r, g, b)
    local label = WINDOW_MANAGER:CreateControl(ADDON_NAME .. name, parent, CT_LABEL)
    label:SetColor(r, g, b, 1)
    return label
end

local function Place(control, x, y, width, height, relativeTo)
    relativeTo = relativeTo or box
    control:ClearAnchors()
    control:SetAnchor(TOPLEFT, relativeTo, TOPLEFT, x, y)
    control:SetDimensions(width, height)
end

-- A round key cap that gets longer for long key names, followed by what the key does.
local function CreateHint(name, parent, action, r, g, b)
    local hint = { action = action, parent = parent }
    hint.left, hint.middle, hint.right = Texture(name .. "Left", parent, "key", 3), Texture(name .. "Middle", parent, "key", 3), Texture(name .. "Right", parent, "key", 3)
    hint.left:SetTextureCoords(0, 0.5, 0, 1)
    hint.middle:SetTextureCoords(0.48, 0.52, 0, 1)
    hint.right:SetTextureCoords(0.5, 1, 0, 1)
    hint.key = Label(name .. "Key", parent, r, g, b)
    hint.text = Label(name .. "Text", parent, 0.80, 0.78, 0.71)
    return hint
end

-- Returns the width with the text. Without a key there is no cap, and the text starts at the left end.
local function MeasureHint(hint, text, keyHidden)
    local key = not keyHidden and ZO_Keybindings_GetHighestPriorityBindingStringFromAction(hint.action) or nil
    hint.left:SetHidden(key == nil)
    hint.middle:SetHidden(key == nil)
    hint.right:SetHidden(key == nil)
    hint.key:SetHidden(key == nil)
    hint.text:SetText(key and ":" .. text or text)
    hint.cap, hint.textAt = 0, 0
    if key then
        hint.key:SetText(key)
        hint.cap = zo_max(26 * unit, hint.key:GetTextDimensions() + 16 * unit)
        hint.textAt = hint.cap + 5 * unit
    end
    return hint.textAt + hint.text:GetTextDimensions()
end

local function PlaceHint(hint, x, centerY)
    if hint.cap > 0 then
        local height = 26 * unit
        local top = centerY - height / 2
        Place(hint.left, x, top, height / 2, height, hint.parent)
        Place(hint.middle, x + height / 2, top, hint.cap - height, height, hint.parent)
        Place(hint.right, x + hint.cap - height / 2, top, height / 2, height, hint.parent)
        hint.key:ClearAnchors()
        hint.key:SetAnchor(CENTER, hint.parent, TOPLEFT, x + hint.cap / 2, centerY)
    end
    hint.text:ClearAnchors()
    hint.text:SetAnchor(LEFT, hint.parent, TOPLEFT, x + hint.textAt, centerY)
end

local function MeasureFooter(hint, text)
    local width = MeasureHint(hint, text)
    hint.text:SetHidden(hint.cap == 0)      -- says nothing without its key
    return hint.cap > 0 and width or 0
end

-- x is the left end, or nil to center the keys in the given width.
local function PlaceHints(x, centerY, width)
    local first, second, gap = MeasureFooter(confirmHint, "OK"), MeasureFooter(leaveHint, "Close"), 14 * unit
    x = x or (width - first - gap - second) / 2
    PlaceHint(confirmHint, x, centerY)
    PlaceHint(leaveHint, first > 0 and x + first + gap or x, centerY)

    local replay = ZO_InteractWindowReplayAudio
    replay:ClearAnchors()
    replay:SetAnchor(RIGHT, box, TOPRIGHT, -34 * unit, centerY)
end

------------------------------------------------------------------------
-- Subtitles
------------------------------------------------------------------------

local function AnchorSubtitle(raised)
    subtitle:ClearAnchors()
    if raised then
        subtitle:SetAnchor(BOTTOM, box, TOP, 0, -20 * unit)
    else
        subtitle:SetAnchor(BOTTOM, GuiRoot, BOTTOM, 0, -screenHeight * SD.settings.height / 100)
    end
end

function Look.ShowLine(text)
    subtitle:SetText(text)
    if text:sub(1, 1) == "<" then
        subtitle:SetColor(0.72, 0.70, 0.64, 1)      -- <stage directions>
    else
        subtitle:SetColor(0.93, 0.93, 0.92, 1)
    end
    subtitle:SetHidden(false)
    band:SetHidden(text == "" or not SD.settings.band)
    subtitle:SetAlpha(0)
    subtitleAlpha = 0
    subtitleAt = GetFrameTimeMilliseconds()
    wantDark = true
end

function Look.HideLine()
    subtitle:SetHidden(true)
    band:SetHidden(true)
    wantDark = isPanel      -- at a merchant's menu nothing is left at the bottom
end

-- The black that rises from the bottom of the screen when a talk begins.
function Look.Darken()
    darkness = 0
    wantDark = true
    animatedAt = GetFrameTimeMilliseconds()
    fade:SetAlpha(0)
end

------------------------------------------------------------------------
-- Choices
------------------------------------------------------------------------

-- The game's color rules, in Dark Souls tones: used choices are dim, and pointing at one choice turns
-- the ones it rules out red. Choices you cannot pick keep the color the game gave them.
function Look.ColorOptions(count, selected)
    local current = options[selected]
    local warn = current and current.optionType ~= CHATTER_GOODBYE
    for i = 1, count do
        local option = options[i]
        if warn and option.isImportant and option ~= current then
            option:SetColor(ZO_ERROR_COLOR:UnpackRGBA())
        elseif option.enabled and option == current then
            option:SetColor(1, 0.96, 0.87, 1)
        elseif option.enabled and option.chosenBefore then
            option:SetColor(0.52, 0.51, 0.47, 1)
        elseif option.enabled then
            option:SetColor(0.80, 0.79, 0.75, 1)
        end
    end
end

function Look.Select(count, selected)
    local option = options[selected]
    glow:ClearAnchors()
    glow:SetAnchor(BOTTOM, option, BOTTOM, 0, 0)
    glow:SetDimensions(zo_max(260 * unit, (textWidths[selected] or 0) * 1.2), option:GetTextHeight() + 2 * unit)
    Look.ColorOptions(count, selected)
end

-- Returns the width of the widest choice and the height of all of them.
local function MeasureOptions(count, maxWidth)
    local widest, height = 0, 0
    for i = 1, count do
        options[i]:SetWidth(maxWidth)
        textWidths[i] = zo_ceil((options[i]:GetTextDimensions()))
        widest = zo_max(widest, textWidths[i])
        height = height + options[i]:GetTextHeight()
    end
    return widest, height
end

-- Returns where the last line ended up.
local function PlaceOptions(count, top, gap, lineWidth)
    for i = 1, count do
        local option = options[i]
        option:SetWidth(lineWidth)
        option:ClearAnchors()
        option:SetAnchor(TOP, box, TOP, 0, top)
        top = top + option:GetTextHeight()
        underlines[i]:ClearAnchors()
        underlines[i]:SetAnchor(TOP, box, TOP, 0, top)
        underlines[i]:SetDimensions(lineWidth, zo_max(1, 2 * unit))
        underlines[i]:SetHidden(false)
        top = top + gap
    end
    for i = count + 1, #underlines do underlines[i]:SetHidden(true) end
    return top - gap
end

-- Moves the choices closer together when they would not fit otherwise.
local function FitGap(gap, count, height, available)
    if height > available and count > 1 then
        gap = zo_max(2 * unit, gap - (height - available) / (count - 1))
    end
    return gap
end

-- Dark Souls' question: a strip across the bottom of the screen.
local function LayoutPanel(count)
    local widest, textHeight = MeasureOptions(count, 860 * unit)
    local lineWidth = zo_max(390 * unit, widest + 50 * unit)
    local width = zo_max(893 * unit, lineWidth + 150 * unit)
    local gap = (count <= 3 and 26 or count <= 6 and 16 or 8) * unit
    local padding, foot = 25 * unit, 56 * unit
    local bottom = screenHeight * SD.settings.height / 100
    local lineHeight = SD.settings.hideSubtitles and 0 or subtitle:GetTextHeight() + 20 * unit
    local available = screenHeight - bottom - lineHeight - 20 * unit
    gap = FitGap(gap, count, padding + textHeight + (count - 1) * gap + foot, available)

    local last = PlaceOptions(count, padding, gap, lineWidth)
    local height = last + foot
    if height > available then bottom = zo_max(10 * unit, bottom - height + available) end
    box:SetDimensions(width, height)
    box:ClearAnchors()
    box:SetAnchor(BOTTOM, GuiRoot, BOTTOM, 0, -bottom)

    Place(panel.back, 0, 0, width, height)
    Place(panel.top, 0, -7 * unit, width, 14 * unit)
    Place(panel.bottom, 0, height - 7 * unit, width, 14 * unit)
    Place(panel.line, width * 0.04, last + 17 * unit, width * 0.92, zo_max(1, 2 * unit))
    PlaceHints(nil, last + 36 * unit, width)
end

-- Two columns instead of the game's three, with the gold underneath. Returns the height used.
local function LayoutRewards()
    local rewardHeader = ZO_InteractWindowCollapseContainerRewardAreaHeader
    local given = {}
    for _, control in pairs(INTERACTION.givenRewardPool:GetActiveObjects()) do
        given[#given + 1] = control
    end
    table.sort(given, function(a, b) return (a.index or 0) < (b.index or 0) end)
    for i, control in ipairs(given) do
        local column = (i - 1) % REWARD_COLUMNS
        local row = zo_floor((i - 1) / REWARD_COLUMNS)
        control:ClearAnchors()
        control:SetAnchor(TOPLEFT, rewardHeader, BOTTOMLEFT, column * (ZO_REWARD_SIZE_X + REWARD_GAP), REWARD_GAP + row * (ZO_REWARD_SIZE_Y + REWARD_GAP))
    end
    local height = rewardHeader:GetTextHeight() + REWARD_GAP + zo_ceil(#given / REWARD_COLUMNS) * (ZO_REWARD_SIZE_Y + REWARD_GAP)

    -- Currencies hang under each other already, so only the first one has to move.
    local currencies, isCurrency = INTERACTION.currencyRewardPool:GetActiveObjects(), {}
    for _, control in pairs(currencies) do isCurrency[control] = true end
    local first, amount = nil, 0
    for control in pairs(isCurrency) do
        local _, _, relativeTo = control:GetAnchor(0)
        if not isCurrency[relativeTo] then first = control end
        amount = amount + 1
    end
    if first then
        first:ClearAnchors()
        first:SetAnchor(TOPLEFT, rewardHeader, BOTTOMLEFT, 4, height - rewardHeader:GetTextHeight())
        height = height + amount * CURRENCY_HEIGHT
    end

    ZO_InteractWindowCollapseContainerRewardArea:SetHeight(height)
    return height
end

local function PlaceFrame(x, y, width, height)
    local corner, right, bottom = CORNER * unit, x + width, y + height
    Place(menu.corners[1], x, y, corner, corner)
    Place(menu.corners[2], right - corner, y, corner, corner)
    Place(menu.corners[3], x, bottom - corner, corner, corner)
    Place(menu.corners[4], right - corner, bottom - corner, corner, corner)

    -- The top and bottom lines fade out before they meet. Cut to length, never stretched, or the dots would smear.
    local length = zo_clamp(zo_floor((width / unit / 2 - 160) / 4) * 4, 40, EDGE)
    local from, thick = 1 - length / EDGE, 16 * unit
    menu.edges[1]:SetTextureCoords(from, 1, 0, 1)
    menu.edges[2]:SetTextureCoords(1, from, 0, 1)
    menu.edges[3]:SetTextureCoords(from, 1, 1, 0)
    menu.edges[4]:SetTextureCoords(1, from, 1, 0)
    length = length * unit
    Place(menu.edges[1], x + corner, y, length, thick)
    Place(menu.edges[2], right - corner - length, y, length, thick)
    Place(menu.edges[3], x + corner, bottom - thick, length, thick)
    Place(menu.edges[4], right - corner - length, bottom - thick, length, thick)

    length = height - 2 * corner
    local share = zo_min(1, length / unit / SIDE)
    menu.sides[1]:SetTextureCoords(0, 1, 0, share)
    menu.sides[2]:SetTextureCoords(1, 0, 0, share)
    Place(menu.sides[1], x, y + corner, thick, length)
    Place(menu.sides[2], right - thick, y + corner, thick, length)
end

-- Dark Souls' menu: the name with an icon, and below it a framed sheet. Also used for quest rewards.
local function LayoutMenu(count, hasRewards, icon)
    local widest, textHeight = MeasureOptions(count, 620 * unit)
    local lineWidth = zo_max(400 * unit, widest + 40 * unit)
    local frameWidth = zo_max(557 * unit, lineWidth + 140 * unit)
    if hasRewards then frameWidth = zo_max(frameWidth, REWARDS_WIDTH + 90 * unit) end
    local width = frameWidth + 2 * FRAME_X * unit

    local frameTop = (MENU_TOP + FRAME_Y) * unit
    local top = frameTop + 26 * unit
    if hasRewards then
        local rewards = ZO_InteractWindowCollapseContainer
        rewards:ClearAnchors()
        rewards:SetAnchor(TOPLEFT, box, TOPLEFT, (width - REWARDS_WIDTH) / 2, top)
        rewards:SetAnchor(TOPRIGHT, box, TOPRIGHT, -(width - REWARDS_WIDTH) / 2, top)
        top = top + LayoutRewards() + 14 * unit
    end

    local gap, below = (count <= 6 and 16 or 8) * unit, 40 * unit
    local available = screenHeight * (1 - SD.settings.height / 100) - subtitle:GetTextHeight() - 40 * unit
    gap = FitGap(gap, count, top + textHeight + (count - 1) * gap + below + FRAME_FOOT * unit, available)
    local last = PlaceOptions(count, top, gap, lineWidth)
    local frameBottom = zo_max(last + below, frameTop + 326 * unit)
    local height = frameBottom + FRAME_FOOT * unit

    box:SetDimensions(width, height)
    box:ClearAnchors()
    local pixel = screenHeight / 1080           -- the corner it starts from does not move with the size
    box:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, 175 * pixel, zo_clamp(available + 20 * unit - height, 10 * pixel, 125 * pixel))

    Place(menu.back, 0, MENU_TOP * unit, width, height - MENU_TOP * unit)
    PlaceFrame(FRAME_X * unit, frameTop, frameWidth, frameBottom - frameTop)

    Place(menu.title, 0, 0, width, TITLE_HEIGHT * unit)
    Place(menu.plate, 0, 3 * unit, 59 * unit, 59 * unit)
    Place(menu.icon, 4 * unit, 7 * unit, 51 * unit, 51 * unit)
    menu.icon:SetTexture(icon)
    menu.name:SetText(zo_strformat("<<1>>", GetUnitName("interact")))
    menu.name:SetWidth(width - 90 * unit)
    menu.name:ClearAnchors()
    menu.name:SetAnchor(LEFT, box, TOPLEFT, 69 * unit, 32 * unit)
    PlaceHints(75 * unit, frameBottom + 34 * unit, width)
end

-- icon: a merchant's sign or similar, for the framed menu. Without one the choices go into the bottom panel.
function Look.Layout(count, selected, hasRewards, icon)
    isPanel = icon == nil
    panel.group:SetHidden(not isPanel)
    menu.group:SetHidden(isPanel)
    if isPanel then LayoutPanel(count) else LayoutMenu(count, hasRewards, icon) end
    AnchorSubtitle(isPanel)
    Look.Select(count, selected)
end

local function SetBoxAlpha(alpha)
    boxAlpha = alpha
    box:SetAlpha(alpha)
    ZO_InteractWindowPlayerArea:SetAlpha(alpha)
    ZO_InteractWindowCollapseContainer:SetAlpha(alpha)
end

function Look.SetBoxHidden(hidden)
    box:SetHidden(hidden)
    ZO_InteractWindowCollapseContainer:SetHidden(hidden)
    ZO_InteractWindowPlayerArea:SetHidden(hidden)
    if hidden then AnchorSubtitle(false) else SetBoxAlpha(0) end
    boxAt = GetFrameTimeMilliseconds()
end

-- Runs every frame while the dialog is on screen.
function Look.Animate(now)
    if subtitleAlpha < 1 then
        subtitleAlpha = zo_min(1, (now - subtitleAt) / FADE_MS)
        subtitle:SetAlpha(subtitleAlpha)
    end
    if darkness ~= (wantDark and 1 or 0) then
        local step = (now - animatedAt) / DARKEN_MS
        darkness = zo_clamp(darkness + (wantDark and step or -step), 0, 1)
        fade:SetAlpha(SD.settings.fade / 100 * darkness)
    end
    animatedAt = now
    if box:IsControlHidden() then return end
    if boxAlpha < 1 then SetBoxAlpha(zo_min(1, (now - boxAt) / FADE_MS)) end
    glow:SetAlpha(0.86 + 0.14 * math.sin(now / 420))      -- the embers breathe
end

------------------------------------------------------------------------
-- The interact prompt
------------------------------------------------------------------------

-- The game's own prompt keeps running, only invisible: the loot window hangs on it, and other addons read
-- and change its texts. The strip shows whatever it says.
local gamePrompt, gameButton, gameName, gameInfo = RETICLE.interact, RETICLE.interactKeybindButton, RETICLE.interactContext, RETICLE.additionalInfo

local function LayoutPrompt()
    local hasInfo = shownInfo ~= ""
    prompt.info:SetText(shownInfo)
    prompt.info:SetHidden(not hasInfo)
    prompt.name:SetText(shownName)
    prompt.name:SetHidden(shownName == "" or not SD.settings.promptName)

    -- "Empty" comes with a bullet instead of a key.
    local content = MeasureHint(promptHint, (shownAction:gsub("^\226\128\162 *", "")), shownWithoutKey)
    if hasInfo then content = content + 22 * unit + prompt.info:GetTextDimensions() end
    local width, height = zo_min(screenWidth, zo_max(893 * unit, content + 230 * unit)), 51 * unit
    prompt.strip:SetDimensions(width, height)
    Place(prompt.back, 0, 0, width, height, prompt.strip)
    Place(prompt.top, 0, -7 * unit, width, 14 * unit, prompt.strip)
    Place(prompt.bottom, 0, height - 7 * unit, width, 14 * unit, prompt.strip)
    PlaceHint(promptHint, (width - content) / 2, height / 2)

    -- Always on the screen, name included. While it is being moved it hangs on the mover.
    local side, top = (screenWidth - width) / 2, screenHeight - height - PROMPT_NAME_HEIGHT * unit
    local x = zo_clamp(screenWidth * SD.settings.promptX / 100, -side, side)
    local y = zo_min(screenHeight * SD.settings.promptHeight / 100, top)
    prompt.strip:ClearAnchors()
    if promptMoving then
        prompt.mover:SetDimensions(width, height + PROMPT_NAME_HEIGHT * unit)
        prompt.mover:ClearAnchors()
        prompt.mover:SetAnchor(BOTTOM, GuiRoot, BOTTOM, x, -y)
        prompt.strip:SetAnchor(BOTTOM, prompt.mover, BOTTOM, 0, 0)
    else
        prompt.strip:SetAnchor(BOTTOM, GuiRoot, BOTTOM, x, -y)
    end
end

-- Red for stealing and gray for not possible, as the game has it. Its usual color becomes ours.
local function ColorPrompt(enabled, r, g, b)
    if not enabled then
        r, g, b = 0.50, 0.49, 0.45
    elseif gameButton.nameLabel.normalColor == ZO_NORMAL_TEXT then
        r, g, b = 0.90, 0.89, 0.85
    end
    promptHint.text:SetColor(r, g, b, 1)
    promptHint.key:SetAlpha(enabled and 1 or 0.45)
end

-- Runs every frame, right after the game has filled in its own prompt.
function Look.UpdatePrompt()
    if not promptOn or promptMoving then return end
    if gamePrompt:IsControlHidden() then
        promptShown = false
        return
    end

    local now = GetFrameTimeMilliseconds()
    local actionText, nameText = gameButton.nameLabel:GetText(), gameName:GetText()
    local infoText = gameInfo:IsControlHidden() and "" or gameInfo:GetText()
    local withoutKey = gameButton.keyLabel:IsControlHidden()
    if not promptShown or actionText ~= shownAction or nameText ~= shownName or infoText ~= shownInfo or withoutKey ~= shownWithoutKey then
        shownAction, shownName, shownInfo, shownWithoutKey = actionText, nameText, infoText, withoutKey
        LayoutPrompt()
    end
    if not promptShown then
        promptShown, promptAt, promptAlpha = true, now, 0
    end

    local enabled, r, g, b = gameButton:IsEnabled(), gameButton.nameLabel:GetColor()
    if enabled ~= shownEnabled or r ~= shownR or g ~= shownG or b ~= shownB then
        shownEnabled, shownR, shownG, shownB = enabled, r, g, b
        ColorPrompt(enabled, r, g, b)
    end
    if infoText ~= "" then prompt.info:SetColor(gameInfo:GetColor()) end

    if promptAlpha < 1 then
        promptAlpha = zo_min(1, (now - promptAt) / FADE_MS)
        prompt.strip:SetAlpha(promptAlpha)
    end
end

-- Gamepad mode keeps the game's own prompt.
local function SwitchPrompt()
    promptOn = SD.settings.prompt and not IsInGamepadPreferredMode()
    promptShown = false
    prompt.strip:SetHidden(not (promptOn or promptMoving))
    local alpha = promptOn and 0 or 1
    gameButton:SetAlpha(alpha)
    gameName:SetAlpha(alpha)
    gameInfo:SetAlpha(alpha)
end

local function CreateMover(OnDropped)
    local mover = WINDOW_MANAGER:CreateTopLevelWindow(ADDON_NAME .. "Mover")
    mover:SetDrawTier(DT_HIGH)
    mover:SetMouseEnabled(true)
    mover:SetMovable(true)
    mover:SetClampedToScreen(true)
    mover:SetHandler("OnMoveStop", function()
        local x = mover:GetCenter()
        SD.settings.promptX = zo_round((x / screenWidth - 0.5) * 100)
        SD.settings.promptHeight = zo_round((1 - mover:GetBottom() / screenHeight) * 100)
        LayoutPrompt()
        OnDropped()
    end)
    return mover
end

-- Shows a sample of the strip to drag around, and puts it away when called again or without OnDropped.
function Look.MovePrompt(OnDropped)
    local moving = OnDropped ~= nil and not promptMoving
    if moving == promptMoving then return end
    promptMoving = moving
    prompt.mover = prompt.mover or CreateMover(OnDropped)
    prompt.mover:SetHidden(not moving)
    prompt.strip:SetParent(moving and prompt.mover or gamePrompt)
    SwitchPrompt()
    shownR = nil                -- color it again afterwards
    if moving then
        shownAction, shownName, shownInfo, shownWithoutKey = "Drag me", "Name", "", false
        prompt.strip:SetAlpha(1)
        ColorPrompt(true, 0.90, 0.89, 0.85)
        LayoutPrompt()
    end
end

local function CreatePrompt()
    -- Inside the game's prompt, so it comes and goes with it.
    local strip = WINDOW_MANAGER:CreateControl(ADDON_NAME .. "Prompt", gamePrompt, CT_CONTROL)
    prompt = { strip = strip }
    prompt.back = Texture("PromptBack", strip, "panel", 1)
    prompt.back:SetTextureCoords(0, 1, 0.36, 0.59)       -- a slice, so the worn patches keep their shape
    prompt.top = Texture("PromptTop", strip, "rule", 2)
    prompt.bottom = Texture("PromptBottom", strip, "rule", 2)
    promptHint = CreateHint("Prompt", strip, "GAME_CAMERA_INTERACT", 0.50, 0.78, 0.32)
    prompt.info = Label("PromptInfo", strip, 0.80, 0.78, 0.71)
    prompt.name = Label("PromptName", strip, 0.93, 0.93, 0.92)
    prompt.name:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    EVENT_MANAGER:RegisterForEvent(ADDON_NAME .. "Prompt", EVENT_GAMEPAD_PREFERRED_MODE_CHANGED, SwitchPrompt)
end

local function ApplyPrompt(Font)
    promptHint.text:SetFont(Font(28, "soft-shadow-thin"))
    prompt.info:SetFont(Font(24, "soft-shadow-thin"))
    prompt.info:ClearAnchors()
    prompt.info:SetAnchor(LEFT, promptHint.text, RIGHT, 22 * unit, 0)
    prompt.name:SetFont(Font(28, "soft-shadow-thick"))
    prompt.name:ClearAnchors()
    prompt.name:SetAnchor(BOTTOM, prompt.strip, TOP, 0, -14 * unit)
    SwitchPrompt()          -- also lays it out again
    if promptMoving then LayoutPrompt() end
end

------------------------------------------------------------------------
-- Setup
------------------------------------------------------------------------

function Look.GetIcon(name)
    return PINS .. name .. ".dds"
end

function Look.Apply()
    local settings = SD.settings
    screenWidth, screenHeight = GuiRoot:GetDimensions()
    unit = screenHeight / 1080 * settings.scale / 100

    local font = settings.font == "garamond" and LATIN[GetCVar("language.2")] and GARAMOND or GAME_FONT
    local function Font(size, shadow)
        return string.format("%s|%d|%s", font, zo_max(8, zo_floor(size * unit + 0.5)), shadow)
    end
    -- A font the game cannot load has no width. Then its own font has to do.
    menu.name:SetFont(Font(34, "soft-shadow-thin"))
    menu.name:SetText("Souls")
    if menu.name:GetTextDimensions() == 0 then
        font = GAME_FONT
        menu.name:SetFont(Font(34, "soft-shadow-thin"))
    end

    subtitle:SetFont(Font(settings.subtitleSize, "soft-shadow-thick"))
    subtitle:SetWidth(screenWidth * 0.6)
    AnchorSubtitle(false)
    for i = 1, #options do
        options[i]:SetFont(Font(settings.choiceSize, "soft-shadow-thick"))
        options[i]:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    end
    for _, hint in ipairs({ confirmHint, leaveHint, promptHint }) do
        hint.key:SetFont(string.format("$(BOLD_FONT)|%d|soft-shadow-thin", zo_max(8, zo_floor(16 * unit + 0.5))))
        hint.text:SetFont(Font(26, "soft-shadow-thin"))
    end
    ApplyPrompt(Font)
end

function Look.Create()
    options = INTERACTION.optionControls

    fade = Texture("Fade", window, "fade", 0)
    fade:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, 0, 0)
    fade:SetAnchor(BOTTOMRIGHT, GuiRoot, BOTTOMRIGHT, 0, 0)

    subtitle = Label("Subtitle", window, 0.93, 0.93, 0.92)
    subtitle:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    band = Texture("Band", window, "panel", 1)
    band:SetAnchor(TOPLEFT, subtitle, TOPLEFT, 0, -12)
    band:SetAnchor(BOTTOMRIGHT, subtitle, BOTTOMRIGHT, 0, 12)

    box = WINDOW_MANAGER:CreateControl(ADDON_NAME .. "Box", window, CT_CONTROL)

    panel = { group = WINDOW_MANAGER:CreateControl(ADDON_NAME .. "Panel", box, CT_CONTROL) }
    panel.back = Texture("PanelBack", panel.group, "panel", 1)
    panel.top = Texture("PanelTop", panel.group, "rule", 2)
    panel.bottom = Texture("PanelBottom", panel.group, "rule", 2)
    panel.line = Texture("PanelLine", panel.group, "line", 2)
    panel.line:SetColor(0.74, 0.56, 0.28, 0.9)

    menu = { group = WINDOW_MANAGER:CreateControl(ADDON_NAME .. "Menu", box, CT_CONTROL), corners = {}, edges = {}, sides = {} }
    menu.back = Texture("MenuBack", menu.group, "menu", 1)
    menu.title = Texture("MenuTitle", menu.group, "title", 1)
    menu.plate = Texture("MenuPlate", menu.group, "plate", 2)
    menu.icon = Texture("MenuIcon", menu.group, nil, 3)
    menu.name = Label("MenuName", menu.group, 0.76, 0.71, 0.58)
    menu.name:SetMaxLineCount(1)
    menu.name:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
    for i = 1, 4 do
        local right, bottom = i % 2 == 0, i > 2
        menu.corners[i] = Texture("MenuCorner" .. i, menu.group, "corner", 2)
        menu.corners[i]:SetTextureCoords(right and 1 or 0, right and 0 or 1, bottom and 1 or 0, bottom and 0 or 1)
        menu.edges[i] = Texture("MenuEdge" .. i, menu.group, "edge", 2)
    end
    for i = 1, 2 do menu.sides[i] = Texture("MenuSide" .. i, menu.group, "side", 2) end

    glow = Texture("Glow", box, "glow", 3)
    for i = 1, #options do
        underlines[i] = Texture("Underline" .. i, box, "line", 4)
        underlines[i]:SetColor(0.86, 0.84, 0.78, 0.9)
    end
    confirmHint = CreateHint("Confirm", box, "UI_SHORTCUT_PRIMARY", 0.50, 0.78, 0.32)
    leaveHint = CreateHint("Leave", box, "UI_SHORTCUT_NEGATIVE", 0.86, 0.22, 0.18)

    CreatePrompt()

    -- The game's own artwork goes. The texts stay filled in for addons that read them.
    ZO_InteractWindowTargetArea:SetHidden(true)
    ZO_InteractWindowTopBG:SetHidden(true)
    ZO_InteractWindowBottomBG:SetHidden(true)
    ZO_InteractWindowVerticalSeparator:SetHidden(true)
    ZO_InteractWindowPlayerAreaHighlight:SetAlpha(0)
    ZO_InteractWindowReplayAudio:SetParent(box)
    ZO_InteractWindowReplayAudio:SetAlpha(0.6)
end
