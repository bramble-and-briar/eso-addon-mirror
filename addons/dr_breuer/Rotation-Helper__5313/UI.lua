RotationHelper = RotationHelper or {}
local RH = RotationHelper
local UI = {}
RH.UI = UI
local T = RH.T or function(text) return text end
local F = RH.F or string.format

-- One full-size action, with 75% history and forecast cards. Each card is
-- a column: the heading, the skill icon, under it the key to press (with
-- the bar-swap icon when a swap is needed), and a line of detail.
local PAD, GAP, ICON = 14, 8, 48
local MIN_WIDTH = 150
local PROGRESS_HEIGHT = 6
local CARD_FILL, CARD_EDGE = {0.025, 0.035, 0.045, 0.78}, {0.22, 0.32, 0.36, 0.9}
local SIDE_SCALE, SIDE_GAP, TRANSITION = 0.75, 18, 0.28
-- A toggle recorded on the left enters from this far towards the centre.
local ENTER_OFFSET = 40
-- The swap button's highlighted (mouse-over) art: brighter than its normal
-- state. A second, additive copy on top brightens it further (0.10.15).
local SWAP_TEXTURE = "EsoUI/Art/CharacterWindow/swap_button_over.dds"
local SWAP_COORDS = {0.0625, 0.875, 0.03125, 0.9375}
local COLOR = {
    skill = {0.45, 1, 0.7, 1},
    swap = {1, 95 / 255, 137 / 255, 1},
    swapIcon = {1, 62 / 255, 117 / 255, 1},
    heading = {0.65, 0.81, 0.83, 1},
    detail = {0.82, 0.87, 0.88, 1},
}
-- Colours the player can choose (/rh panel, settings). "default" keeps each
-- element's own colour.
UI.PALETTE = {
    {id = "default", name = "Varsayılan"},
    {id = "white", name = "Beyaz", rgb = {1, 1, 1}},
    {id = "green", name = "Yeşil", rgb = {0.45, 1, 0.7}},
    {id = "cyan", name = "Turkuaz", rgb = {0.35, 0.9, 1}},
    {id = "blue", name = "Mavi", rgb = {0.45, 0.6, 1}},
    {id = "purple", name = "Mor", rgb = {0.75, 0.5, 1}},
    {id = "pink", name = "Pembe", rgb = {1, 0.45, 0.75}},
    {id = "red", name = "Kırmızı", rgb = {1, 0.3, 0.3}},
    {id = "orange", name = "Turuncu", rgb = {1, 0.6, 0.2}},
    {id = "yellow", name = "Sarı", rgb = {1, 0.9, 0.3}},
}
UI.TEXT_SIZE_MIN, UI.TEXT_SIZE_MAX, UI.TEXT_SIZE_DEFAULT = 10, 24, 13
UI.KEY_SIZE_MIN, UI.KEY_SIZE_MAX, UI.KEY_SIZE_DEFAULT = 16, 48, 30
-- The elements' own colours (used while the player has not picked one).
UI.DEFAULT_COLORS = {hudTextColor = COLOR.detail, hudKeyColor = COLOR.skill, hudSwapColor = COLOR.swapIcon}

-- A chosen colour: {r, g, b} picked with the game's colour picker (0.10.2),
-- a palette name saved by 0.10.0-0.10.1, or nil / "default" for the
-- element's own colour.
function UI.Color(value, fallback)
    if type(value) == "table" and tonumber(value[1]) and tonumber(value[2]) and tonumber(value[3]) then
        return {value[1], value[2], value[3], 1}
    end
    for _, entry in ipairs(UI.PALETTE) do
        if entry.id == value and entry.rgb then return {entry.rgb[1], entry.rgb[2], entry.rgb[3], 1} end
    end
    return fallback
end

local function clamp(value, minimum, maximum, default)
    value = math.floor(tonumber(value) or default)
    return math.max(minimum, math.min(maximum, value))
end

-- The card's vertical layout for the chosen text size.
local geometry = {}
local function measure()
    local saved = RH.saved or {}
    local size = clamp(saved.hudTextSize, UI.TEXT_SIZE_MIN, UI.TEXT_SIZE_MAX, UI.TEXT_SIZE_DEFAULT)
    local key = clamp(saved.hudKeySize, UI.KEY_SIZE_MIN, UI.KEY_SIZE_MAX, UI.KEY_SIZE_DEFAULT)
    geometry.text = size
    geometry.message = size + 5
    -- The key's box, the bar-swap icon and its arrow grow with the key's
    -- number (30 points: a 46 high box, a 44 x 49 icon, a 26 point arrow).
    geometry.key = key
    geometry.cap = key + 16
    geometry.swapWidth = math.floor(geometry.cap * 44 / 46 + 0.5)
    geometry.swapHeight = geometry.cap + 3
    geometry.arrow = math.floor(key * 26 / 30 + 0.5)
    geometry.iconTop = 7 + size + 7
    geometry.keyCenter = geometry.iconTop + ICON + 6 + math.floor(geometry.swapHeight / 2 + 0.5)
    geometry.detailTop = geometry.keyCenter + math.floor(geometry.swapHeight / 2 + 0.5) + 5
    -- The footer is hidden: finish just below the key/swap row.
    geometry.height = geometry.keyCenter + math.floor(geometry.swapHeight / 2 + 0.5) + 10
    UI.height = geometry.height
end
local settle, cancelAnimation, updateFrame, syncFrameUpdates

local function font(size)
    return "$(BOLD_FONT)|" .. size .. "|soft-shadow-thick"
end

local function label(parent, name, size)
    local control = WINDOW_MANAGER:CreateControl(name, parent, CT_LABEL)
    control:SetFont(font(size))
    return control
end

local function textWidth(control)
    return control:GetTextWidth() or 0
end

local function seconds(value)
    local text = string.format("%.1f", value)
    if RH.Decimal then return RH.Decimal(text) end
    return (text:gsub("%.", ","))
end

local function now(snapshot)
    return type(GetFrameTimeSeconds) == "function" and GetFrameTimeSeconds()
        or snapshot and snapshot.now or 0
end

local function setText(item, field, value)
    item.text = item.text or {}
    if item.text[field] == value then return end
    item.text[field] = value
    item[field]:SetText(value)
    if field == "skillKey" then item.layoutDirty = true end
end

local function setHidden(item, field, value)
    item.hidden = item.hidden or {}
    if item.hidden[field] == value then return end
    item.hidden[field] = value
    item[field]:SetHidden(value)
end

local function setProgress(item, value, waiting)
    if item.progressValue ~= value then
        item.progressValue = value
        item.progress:SetValue(value)
    end
    if item.progressWaiting ~= waiting then
        item.progressWaiting = waiting
        item.progress:SetColor(waiting and 0.95 or 0.34, waiting and 0.7 or 0.85, waiting and 0.25 or 0.67, 1)
    end
end

-- Only interpolate the displayed bar between native snapshots. Rotation
-- selection and all ESO queries stay on the existing update/event path.
local function drawCenterProgress(item, at)
    if not item.progressEndsAt then return false end
    local remaining = math.max(0, item.progressEndsAt - at)
    local duration = math.max(0.001, item.progressEndsAt - item.progressStartedAt)
    setProgress(item, item.progressBlocked and 0 or 1 - math.min(1, remaining / duration),
        item.progressPending or item.progressBlocked or remaining > 0.05)
    return not item.progressBlocked and remaining > 0
end

local SKILL_FIELDS = {"key", "id", "baseId", "name", "icon", "bar", "slot"}
local function setModel(item, recommendation)
    local skill = recommendation and recommendation.skill
    if not skill then item.skill, item.model = nil, nil; return end
    local changed = not item.skill
    if not changed then
        for _, field in ipairs(SKILL_FIELDS) do
            if item.skill[field] ~= skill[field] then changed = true; break end
        end
    end
    -- State refreshes its live skill tables in place. Freeze just the flat
    -- fields drawn by the HUD so the outgoing history cannot change later.
    if changed then
        item.skill = {}
        for _, field in ipairs(SKILL_FIELDS) do item.skill[field] = skill[field] end
    end
    local model = item.model
    if changed or not model or model.readyAt ~= recommendation.readyAt
        or model.needsBarSwap ~= recommendation.needsBarSwap or model.reason ~= recommendation.reason
        or model.action ~= recommendation.action then
        item.model = {skill = item.skill, readyAt = recommendation.readyAt,
            needsBarSwap = recommendation.needsBarSwap, reason = recommendation.reason, action = recommendation.action}
    end
end

-- Preserve mouse/controller glyphs; draw keyboard names in our own cap.
function UI.PlainKey(text)
    return (tostring(text or ""):gsub("|u[^:|]*:[^:|]*:key:(.-)|u", "%1"))
end

-- 0.11.109: the three cards asked the game for their key names on every
-- update, although a binding changes about never. The names are kept until a
-- binding or input event (RotationHelper.lua) and for five seconds at most.
local keyNames, keyNamesAt, KEY_NAMES_KEPT = {[true] = {}, [false] = {}}, -math.huge, 5
function UI.ForgetKeys() keyNames, keyNamesAt = {[true] = {}, [false] = {}}, -math.huge end

local readKey
function UI.KeyForAction(action)
    local gamepad = ZO_Keybindings_ShouldUseGamepadAction ~= nil and ZO_Keybindings_ShouldUseGamepadAction() == true
    local at = now()
    if at < keyNamesAt or at - keyNamesAt > KEY_NAMES_KEPT then UI.ForgetKeys(); keyNamesAt = at end
    local name = keyNames[gamepad][action]
    if not name then name = readKey(action); keyNames[gamepad][action] = name end
    return name
end

readKey = function(action)
    local helper = ZO_Keybindings_GetHighestPriorityBindingStringFromAction
    if not helper then return "?" end
    local text
    if ZO_Keybindings_ShouldUseGamepadAction and ZO_Keybindings_ShouldUseGamepadAction() then
        text = helper(action:gsub("^ACTION_BUTTON_", "GAMEPAD_ACTION_BUTTON_"),
            KEYBIND_TEXT_OPTIONS_FULL_NAME, KEYBIND_TEXTURE_OPTIONS_EMBED_MARKUP)
    end
    text = text or helper(action, KEYBIND_TEXT_OPTIONS_FULL_NAME, KEYBIND_TEXTURE_OPTIONS_EMBED_MARKUP)
    return text and text ~= "" and text or T("Atanmamış")
end

function UI.Position()
    local window = UI.window
    window:ClearAnchors()
    window:SetAnchor(CENTER, GuiRoot, CENTER, RH.saved.x, RH.saved.y)
    window:SetScale(RH.saved.scale)
    window:SetMovable(not RH.saved.locked)
    window:SetMouseEnabled(not RH.saved.locked)
    if UI.UpdateGoliathTracker then UI.UpdateGoliathTracker() end
end

local function keyCap(parent, name)
    local cap = WINDOW_MANAGER:CreateControl(name, parent, CT_BACKDROP)
    cap:SetCenterColor(0.06, 0.08, 0.09, 0.92)
    cap:SetEdgeColor(COLOR.skill[1], COLOR.skill[2], COLOR.skill[3], 0.85)
    cap:SetEdgeTexture("", 1, 1, 1)
    cap:SetDimensions(46, 46)
    local text = label(cap, name .. "Text", 30)
    text:SetAnchor(CENTER, cap, CENTER, 0, 1)
    text:SetColor(unpack(COLOR.skill))
    return cap, text
end

-- 0.11.127: only the dark boxes behind the cards follow "Arka plan
-- saydamlığı"; icons, texts and keys keep their own strength. 0.11.128 (user
-- request): the GCD bar along the box's lower edge belongs to the box.
UI.BACKGROUND_DEFAULT = 20
local backdrops = {}
local function transparency()
    return clamp((RH.saved or {}).hudBackground, 0, 100, UI.BACKGROUND_DEFAULT)
end
local function paintBackdrop(frame)
    local strength = (100 - transparency()) / (100 - UI.BACKGROUND_DEFAULT)
    frame:SetCenterColor(CARD_FILL[1], CARD_FILL[2], CARD_FILL[3], math.min(1, CARD_FILL[4] * strength))
    frame:SetEdgeColor(CARD_EDGE[1], CARD_EDGE[2], CARD_EDGE[3], math.min(1, CARD_EDGE[4] * strength))
end

local function backdrop(parent, name)
    local frame = WINDOW_MANAGER:CreateControl(name, parent, CT_BACKDROP)
    backdrops[#backdrops + 1] = frame
    paintBackdrop(frame)
    frame:SetEdgeTexture("", 1, 1, 1)
    frame:SetMouseEnabled(false)
    return frame
end

local function card(name, legacy, background)
    local result = {}
    local frame = WINDOW_MANAGER:CreateControl(name, UI.window, CT_BACKDROP)
    result.control, result.background = frame, background
    frame:SetDimensions(MIN_WIDTH, geometry.height or 160)
    -- Animate the contents over separate fixed backdrops, not the backdrop
    -- itself. Side-to-centre scale changes must not resize the dark panels.
    frame:SetCenterColor(0, 0, 0, 0)
    frame:SetEdgeColor(0, 0, 0, 0)
    frame:SetEdgeTexture("", 1, 1, 1)
    frame:SetMouseEnabled(false)
    local function child(suffix)
        return legacy and ("RotationHelper" .. suffix) or (name .. suffix)
    end
    result.heading = label(frame, child("Heading"), 13)
    result.heading:SetAnchor(TOP, frame, TOP, 0, 7)
    result.icon = WINDOW_MANAGER:CreateControl(child("Icon"), frame, CT_TEXTURE)
    result.icon:SetDimensions(ICON, ICON)
    result.swapIcon = WINDOW_MANAGER:CreateControl(child("SwapIcon"), frame, CT_TEXTURE)
    result.swapIcon:SetDimensions(44, 49)
    result.swapIcon:SetTexture(SWAP_TEXTURE)
    result.swapIcon:SetTextureCoords(unpack(SWAP_COORDS))
    -- As the icon's child the glow follows its size, place, visibility and
    -- fade, and is drawn over it.
    result.swapGlow = WINDOW_MANAGER:CreateControl(child("SwapGlow"), result.swapIcon, CT_TEXTURE)
    result.swapGlow:SetAnchorFill()
    result.swapGlow:SetTexture(SWAP_TEXTURE)
    result.swapGlow:SetTextureCoords(unpack(SWAP_COORDS))
    if TEX_BLEND_MODE_ADD then result.swapGlow:SetBlendMode(TEX_BLEND_MODE_ADD) end
    result.arrow = label(frame, child("Arrow"), 26)
    result.arrow:SetText("»")
    result.skillCap, result.skillKey = keyCap(frame, child("SkillKey"))
    result.message = label(frame, child("Message"), 18)
    result.detail = label(frame, child("Detail"), 13)
    result.detail:SetHidden(true)
    result.progress = WINDOW_MANAGER:CreateControl(child("Progress"), background or frame, CT_STATUSBAR)
    result.progress:SetAnchor(BOTTOMLEFT, background or frame, BOTTOMLEFT, 1, -1)
    result.progress:SetDimensions(MIN_WIDTH - 2, PROGRESS_HEIGHT)
    result.progress:SetMinMax(0, 1)
    result.progress:SetColor(0.34, 0.85, 0.67, 1)
    result.width, result.scale = MIN_WIDTH, 1
    return result
end

-- Applies the chosen text size and colours to every card.
function UI.ApplyStyle()
    measure()
    UI.styleRevision = (UI.styleRevision or 0) + 1
    local saved = RH.saved or {}
    local headingColor = UI.Color(saved.hudTextColor, COLOR.heading)
    local detailColor = UI.Color(saved.hudTextColor, COLOR.detail)
    local keyColor = UI.Color(saved.hudKeyColor, COLOR.skill)
    local swapIconColor = UI.Color(saved.hudSwapColor, COLOR.swapIcon)
    local swapColor = UI.Color(saved.hudSwapColor, COLOR.swap)
    -- Measure all six bindings once per deliberate style change. A card's
    -- size does not depend on which skill, countdown or detail is shown.
    local keyWidth = geometry.cap
    UI.measureLabel:SetFont(font(geometry.key))
    for slot = 3, 8 do
        UI.measureLabel:SetText(UI.PlainKey(UI.KeyForAction("ACTION_BUTTON_" .. slot)))
        keyWidth = math.max(keyWidth, math.ceil(textWidth(UI.measureLabel)) + 22)
    end
    UI.measureLabel:SetFont(font(geometry.arrow))
    UI.measureLabel:SetText("»")
    geometry.arrowWidth = textWidth(UI.measureLabel)
    local swapRow = geometry.swapWidth + geometry.arrowWidth + 2 * GAP + 2 * PAD
    geometry.width = math.ceil(math.max(geometry.cap + swapRow,
        0.9 * math.max(240 * geometry.text / UI.TEXT_SIZE_DEFAULT, keyWidth + swapRow)))
    geometry.keyLimit = geometry.width - swapRow
    if UI.bashReminder then
        UI.bashReminder:SetFont(font(geometry.message + 10))
        UI.bashReminder:SetColor(unpack(swapIconColor))
        local width, height = math.ceil(textWidth(UI.bashReminder)) + 2 * PAD, geometry.message + 24
        UI.bashBackground:SetDimensions(width, height)
        UI.bashReminder:SetDimensions(width - 2 * PAD, height)
    end
    for _, item in ipairs({UI.outgoingCard, UI.previousCard, UI.nextCard, UI.centerCard}) do
        item.heading:SetFont(font(geometry.text))
        item.detail:SetFont(font(geometry.text))
        item.message:SetFont(font(geometry.message))
        item.heading:SetColor(unpack(headingColor))
        item.detail:SetColor(unpack(detailColor))
        item.message:SetColor(unpack(detailColor))
        item.skillKey:SetFont(font(geometry.key))
        item.skillKey:SetColor(unpack(keyColor))
        item.skillKey:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
        item.skillKey:SetVerticalAlignment(TEXT_ALIGN_CENTER)
        item.skillKey:SetMaxLineCount(1)
        item.skillKey:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
        item.swapIcon:SetDimensions(geometry.swapWidth, geometry.swapHeight)
        item.arrow:SetFont(font(geometry.arrow))
        item.skillCap:SetEdgeColor(keyColor[1], keyColor[2], keyColor[3], 0.85)
        item.swapIcon:SetColor(unpack(swapIconColor))
        item.swapGlow:SetColor(unpack(swapIconColor))
        item.arrow:SetColor(unpack(swapColor))
        item.detail:ClearAnchors()
        item.detail:SetAnchor(TOP, item.control, TOP, 0, geometry.detailTop)
        item.width = geometry.width
        item.control:SetDimensions(geometry.width, geometry.height)
        item.progress:SetDimensions(geometry.width - 2, PROGRESS_HEIGHT)
        item.progress:SetAlpha(math.min(1, (100 - transparency()) / (100 - UI.BACKGROUND_DEFAULT)))
        for _, field in ipairs({"heading", "detail", "message"}) do
            item[field]:SetDimensions(geometry.width - 2 * PAD, (field == "message" and geometry.message or geometry.text) + 6)
            item[field]:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
            item[field]:SetMaxLineCount(1)
            item[field]:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
        end
    end
    for _, frame in ipairs(backdrops) do paintBackdrop(frame) end
    -- The side boxes are fainter by design; at no transparency they are solid too.
    local sideAlpha = 0.68 + 0.32 * math.max(0, 1 - transparency() / UI.BACKGROUND_DEFAULT)
    local sideX = geometry.width / 2 + SIDE_GAP + geometry.width * SIDE_SCALE / 2
    for role, background in pairs(UI.backgrounds) do
        background:SetDimensions(geometry.width, geometry.height)
        background:SetScale(role == "center" and 1 or SIDE_SCALE)
        background:SetAlpha(role == "center" and 1 or sideAlpha)
        background:ClearAnchors()
        background:SetAnchor(CENTER, UI.window, CENTER, role == "previous" and -sideX or role == "next" and sideX or 0, 0)
    end
end

-- 0.11.66: Pummeling Goliath indicator (per-skill option "Ulti göstergesi").
-- Icon and the ultimate's charge in percent of its cost; while transformed,
-- the seconds left. Moves with the HUD's "Göstergeyi fareyle taşı" option.
local TRACKER_SIZE = 52
local TRACKER_PERCENT_FONT_SIZE, TRACKER_COUNTDOWN_FONT_SIZE = 24, 40
local function trackerSkill()
    for _, skill in ipairs(RH.State and RH.State.skills or {}) do
        if skill.goliath and skill.goliathTracker then return skill end
    end
end

function UI.CreateGoliathTracker()
    if UI.goliathTracker then return UI.goliathTracker end
    local window = WINDOW_MANAGER:CreateTopLevelWindow("RotationHelperGoliathTracker")
    window:SetDimensions(TRACKER_SIZE + 8, TRACKER_SIZE + 8)
    window:SetClampedToScreen(true)
    window:SetHidden(true)
    window:SetHandler("OnMoveStop", function()
        local x, y = window:GetCenter()
        local rootX, rootY = GuiRoot:GetCenter()
        RH.saved.goliathTrackerX, RH.saved.goliathTrackerY = x - rootX, y - rootY
    end)
    local background = backdrop(window, "RotationHelperGoliathTrackerBackground")
    background:SetAnchorFill(window)
    local icon = WINDOW_MANAGER:CreateControl("RotationHelperGoliathTrackerIcon", window, CT_TEXTURE)
    icon:SetDimensions(TRACKER_SIZE, TRACKER_SIZE)
    icon:SetAnchor(CENTER, window, CENTER, 0, 0)
    local value = label(window, "RotationHelperGoliathTrackerValue", TRACKER_PERCENT_FONT_SIZE)
    -- Leave room for the countdown to round up to "10.0" on one line.
    value:SetDimensions(100, TRACKER_SIZE)
    value:SetAnchor(CENTER, icon, CENTER, 0, 0)
    value:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    value:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    UI.goliathTracker = {window = window, icon = icon, value = value}
    return UI.goliathTracker
end

function UI.UpdateGoliathTracker()
    local tracker = UI.goliathTracker
    if not tracker or not RH.saved then return end
    local skill = trackerSkill()
    -- The 100 ms clock runs only while the option is on for a slotted Goliath.
    local wantTimer = skill ~= nil and RH.saved.enabled ~= false
    if wantTimer ~= (tracker.timer == true) and EVENT_MANAGER then
        if wantTimer and EVENT_MANAGER.RegisterForUpdate then
            EVENT_MANAGER:RegisterForUpdate("RotationHelperGoliathTracker", 100, UI.UpdateGoliathTracker)
        elseif EVENT_MANAGER.UnregisterForUpdate then
            EVENT_MANAGER:UnregisterForUpdate("RotationHelperGoliathTracker")
        end
        tracker.timer = wantTimer
    end
    local unlocked = RH.saved.locked == false
    local inCombat = IsUnitInCombat and IsUnitInCombat("player") == true
    local shown = skill ~= nil and RH.saved.enabled ~= false
        and (unlocked or not RH.saved.hideOutOfCombat or inCombat)
    local window = tracker.window
    local x, y = RH.saved.goliathTrackerX or 0, RH.saved.goliathTrackerY or 140
    -- Reapplying the saved anchor every tick cancels an ongoing drag.
    if tracker.x ~= x or tracker.y ~= y then
        window:ClearAnchors()
        window:SetAnchor(CENTER, GuiRoot, CENTER, x, y)
        tracker.x, tracker.y = x, y
    end
    if tracker.unlocked ~= unlocked then
        window:SetMovable(unlocked)
        window:SetMouseEnabled(unlocked)
        tracker.unlocked = unlocked
    end
    window:SetHidden(not shown)
    tracker.shown = shown
    if not shown then return end
    tracker.icon:SetTexture(skill.icon or "")
    local now = GetFrameTimeSeconds and GetFrameTimeSeconds() or 0
    local ending = RH.Weave and RH.Weave.GoliathEnd and RH.Weave.GoliathEnd() or 0
    local countingDown = ending > now
    local mode = countingDown and "time" or "percent"
    if tracker.mode ~= mode then
        tracker.value:SetFont(font(countingDown and TRACKER_COUNTDOWN_FONT_SIZE or TRACKER_PERCENT_FONT_SIZE))
        tracker.mode = mode
    end
    if countingDown then
        local left = ending - now
        tracker.value:SetText(left < 10 and string.format("%.1f", left) or string.format("%d", math.floor(left)))
        tracker.value:SetColor(unpack(UI.Color(RH.saved.hudKeyColor, COLOR.skill)))
    else
        local current = GetUnitPower and GetUnitPower("player", COMBAT_MECHANIC_FLAGS_ULTIMATE) or 0
        local cost = GetSlotAbilityCost and GetSlotAbilityCost(skill.slot, COMBAT_MECHANIC_FLAGS_ULTIMATE, skill.bar) or 0
        if not cost or cost <= 0 then cost = 250 end
        local percent = math.min(100, math.floor((tonumber(current) or 0) * 100 / cost))
        tracker.value:SetText(percent .. "%")
        if percent >= 100 then tracker.value:SetColor(0.4, 1, 0.4, 1) else tracker.value:SetColor(1, 1, 1, 1) end
    end
end

function UI.Create()
    measure()
    local window = WINDOW_MANAGER:CreateTopLevelWindow("RotationHelperHUD")
    UI.window = window
    window:SetDimensions(MIN_WIDTH, geometry.height)
    window:SetClampedToScreen(true)
    window:SetHidden(true)
    window:SetHandler("OnMoveStop", function()
        local x, y = window:GetCenter()
        local rootX, rootY = GuiRoot:GetCenter()
        RH.saved.x, RH.saved.y = x - rootX, y - rootY
    end)
    UI.measureLabel = label(window, "RotationHelperMeasureLabel", geometry.key)
    UI.measureLabel:SetHidden(true)
    UI.backgrounds = {
        previous = backdrop(window, "RotationHelperPreviousBackground"),
        center = backdrop(window, "RotationHelperCenterBackground"),
        next = backdrop(window, "RotationHelperNextBackground"),
    }
    -- Stationary backgrounds are drawn beneath all moving card contents.
    UI.outgoingCard = card("RotationHelperOutgoingCard")
    UI.previousCard = card("RotationHelperPreviousCard", false, UI.backgrounds.previous)
    UI.nextCard = card("RotationHelperNextCard", false, UI.backgrounds.next)
    UI.centerCard = card("RotationHelperBackground", true, UI.backgrounds.center)
    UI.cards = {previous = UI.previousCard, center = UI.centerCard, next = UI.nextCard}
    for key, value in pairs(UI.centerCard) do
        if key ~= "control" and key ~= "width" and key ~= "scale" then UI[key] = value end
    end
    UI.outgoingCard.control:SetHidden(true)
    UI.outgoingCard.progress:SetHidden(true)
    UI.previousCard.progress:SetHidden(true)
    UI.bashBackground = backdrop(window, "RotationHelperBashBackground")
    UI.bashBackground:SetAnchor(BOTTOM, window, TOP, 0, -8)
    UI.bashBackground:SetHidden(true)
    UI.bashReminder = label(UI.bashBackground, "RotationHelperBashReminder", geometry.message + 10)
    UI.bashReminder:SetAnchor(CENTER, UI.bashBackground, CENTER, 0, 0)
    UI.bashReminder:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    UI.bashReminder:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    UI.bashReminder:SetText("BASH!")
    UI.bashReminder:SetMouseEnabled(false)
    UI.bashReminder:SetHidden(true)
    UI.bashShown = false
    window:SetHandler("OnHide", function()
        UI.centerCard.progressEndsAt = nil
        if cancelAnimation then cancelAnimation() end
    end)
    UI.ApplyStyle()
    UI.Position()
end

-- The icon (when there is one) on top; under it a row of parts (the key,
-- after the swap icon when a swap is needed), or a message in their place.
local function layoutCard(item, items, icon)
    if not item.layoutDirty and item.layoutIcon == icon and item.layoutStyle == UI.styleRevision then return end
    local rowWidth = 0
    for index, part in ipairs(items) do rowWidth = rowWidth + part[2] + (index > 1 and GAP or 0) end
    local width = geometry.width
    if icon then
        item.icon:ClearAnchors()
        item.icon:SetAnchor(TOP, item.control, TOP, 0, geometry.iconTop)
    end
    local center = icon and geometry.keyCenter or (geometry.iconTop + geometry.keyCenter + geometry.cap / 2) / 2
    local x = math.floor((width - rowWidth) / 2 + 0.5)
    for _, part in ipairs(items) do
        part[1]:ClearAnchors()
        part[1]:SetAnchor(LEFT, item.control, TOPLEFT, x, center)
        x = x + part[2] + GAP
    end
    item.layoutDirty, item.layoutIcon, item.layoutStyle = false, icon, UI.styleRevision
end

local function setKey(item, key)
    setText(item, "skillKey", UI.PlainKey(key))
    if item.keyStyle ~= UI.styleRevision or item.keyText ~= item.text.skillKey then
        UI.measureLabel:SetFont(font(geometry.key))
        UI.measureLabel:SetText(item.text.skillKey)
        local naturalWidth = textWidth(UI.measureLabel)
        item.keyWidth = math.min(geometry.keyLimit, math.max(geometry.cap, math.ceil(naturalWidth) + 22))
        -- A live binding change can be longer than those measured at setup.
        -- Fit that caption inside the fixed panel instead of resizing it.
        local size = math.min(geometry.key, math.floor(geometry.key * (item.keyWidth - 12) / math.max(1, naturalWidth)))
        item.skillKey:SetFont(font(math.max(10, size)))
        item.skillKey:SetDimensions(item.keyWidth - 12, geometry.cap)
        item.skillCap:SetDimensions(item.keyWidth, geometry.cap)
        item.keyStyle, item.keyText = UI.styleRevision, item.text.skillKey
    end
    setHidden(item, "skillCap", false)
    return item.keyWidth
end

local function centerReadyAt(snapshot, recommendation)
    local timing = recommendation.skill
    local ending = math.max(snapshot.now, snapshot.readyAt or snapshot.now, timing.cooldownUntil or 0)
    if (timing.requiresCorpse or timing.wantsCorpse) and not timing.corpseAvailable and timing.corpseAt then
        ending = math.max(ending, timing.corpseAt)
    end
    -- Burst's safe expiry and toggle timing retain their own explicit
    -- deadline. Ordinary card forecasts must not extend the native GCD.
    if timing.kind == "burst" then ending = math.max(ending, recommendation.readyAt or 0)
    elseif recommendation.action then ending = recommendation.readyAt or snapshot.now end
    return ending
end

local function updateCenterProgress(item, snapshot, ending, blocked, pending)
    local started = snapshot.gcdStartedAt
    if not started and snapshot.gcdEndsAt and snapshot.gcdEndsAt <= snapshot.now
        and (snapshot.readyAt or 0) > snapshot.now then
        -- A channel may outlive its GCD. Otherwise an old history card
        -- must not supply the start of a new GCD with missing duration.
        started = snapshot.lastCast and snapshot.lastCast.at
    end
    if not started or started >= ending then started = ending - 1 end
    item.progressStartedAt, item.progressEndsAt = started, ending
    item.progressBlocked, item.progressPending = blocked, pending
    drawCenterProgress(item, snapshot.now)
end

-- "Ön bara geç": where the shown skill is.
local function swapText(bar)
    if HOTBAR_CATEGORY_WEREWOLF ~= nil and bar == HOTBAR_CATEGORY_WEREWOLF then return T("Kurtadam bara geç") end
    return bar == HOTBAR_CATEGORY_PRIMARY and T("Ön bara geç") or T("Arka bara geç")
end

local function render(item, snapshot, recommendation, role, reason)
    setModel(item, recommendation)
    local skill = item.skill
    setHidden(item, "icon", not skill)
    setHidden(item, "skillCap", not skill)
    setHidden(item, "message", skill ~= nil)
    if not skill then
        item.progressEndsAt = nil
        setHidden(item, "swapIcon", true)
        setHidden(item, "arrow", true)
        setText(item, "heading", role == "previous" and T("SON KULLANILAN") or role == "next" and T("ARDINDAN")
            or not RH.saved.locked and T("GÖSTERGEYİ SÜRÜKLEYEBİLİRSİN") or "ROTATION HELPER")
        setText(item, "message", role == "previous" and T("Henüz yok") or role == "next" and T("Bekleniyor")
            or reason or (snapshot.inCombat and T("Skill bekleniyor") or T("Prebuff hazır")))
        setText(item, "detail", role ~= "center" and "" or not RH.saved.locked and T("/rh lock ile sabitle")
            or RH.unknownCount == 1 and F("Tanınmadı: %s · /rh", tostring((RH.unknownNames or {})[1] or "?"))
            or RH.unknownCount > 1 and F("%s skill tanınmadı · /rh", RH.unknownCount) or "")
        setProgress(item, 0, false)
        layoutCard(item, {{item.message, geometry.width - 2 * PAD}})
        return
    end
    if item.texture ~= (skill.icon or "") then
        item.texture = skill.icon or ""
        item.icon:SetTexture(item.texture)
    end
    local progressEnding = role == "center" and centerReadyAt(snapshot, recommendation) or nil
    local delay = math.max(0, (progressEnding or recommendation.readyAt or snapshot.now) - snapshot.now)
    if role == "previous" then
        setText(item, "heading", T("SON KULLANILAN"))
        setText(item, "detail", snapshot.readyAt > snapshot.now + 0.05 and T("GCD sürüyor") or T("Son kullanım"))
    elseif role == "next" then
        setText(item, "heading", recommendation.action == "toggleOff" and T("ULTİYİ KAPAT")
            or recommendation.action == "toggleOn" and T("ULTİYİ AÇ") or T("ARDINDAN"))
        local detail = recommendation.needsBarSwap and swapText(skill.bar) or T("Önizleme")
        if recommendation.plannedUltimate then detail = detail .. T(" · Ulti puanı bekleniyor") end
        local requiredCrux = recommendation.skill.cruxPreviewNeedsGain
        if requiredCrux then
            local projectedAt = recommendation.cruxFullAt
            local estimate = projectedAt and F(" ~%s sn", seconds(math.max(0, projectedAt - snapshot.now)))
                or T(" gerek")
            detail = detail .. " · " .. requiredCrux .. " Crux" .. estimate
        end
        setText(item, "detail", detail)
    else
        local phase = recommendation.plannedPhase
        if phase == nil then phase = snapshot.phase end
        setText(item, "heading", (recommendation.action == "toggleOff" and T("ULTİYİ KAPAT")
            or recommendation.action == "toggleOn" and T("ULTİYİ AÇ")
            or snapshot.inCombat and (phase and F("EXECUTE %%%s", phase.percent) or T("SONRAKİ SKILL")) or "PREBUFF")
            .. (recommendation.waitingReason and T("  ·  BEKLE")
                or delay > 0.05 and F("  ·  %s sn sonra", seconds(delay)) or T("  ·  HAZIR")))
        local detail = recommendation.waitingReason or recommendation.reason
        setText(item, "detail", recommendation.needsBarSwap and (swapText(skill.bar) .. " · " .. (detail or "")) or detail)
    end
    local swap = role ~= "previous" and recommendation.needsBarSwap == true
    if item.swap ~= swap then item.swap, item.layoutDirty = swap, true end
    setHidden(item, "swapIcon", not swap)
    setHidden(item, "arrow", not swap)
    local parts = {}
    if swap then
        parts[#parts + 1] = {item.swapIcon, geometry.swapWidth}
        parts[#parts + 1] = {item.arrow, geometry.arrowWidth}
    end
    parts[#parts + 1] = {item.skillCap, setKey(item, UI.KeyForAction("ACTION_BUTTON_" .. skill.slot))}
    if role == "center" then
        -- A committed right-card forecast can retain an older readyAt.
        -- The native lockout, not that estimate, drives GCD progress.
        updateCenterProgress(item, snapshot, progressEnding, recommendation.waitingReason ~= nil)
    elseif role == "next" then
        setProgress(item, 0, false)
    end
    layoutCard(item, parts, true)
end

local function place(item, x, scale, alpha)
    if item.x ~= x then
        item.control:ClearAnchors()
        item.control:SetAnchor(CENTER, UI.window, CENTER, x, 0)
    end
    if item.placedScale ~= scale then item.control:SetScale(scale); item.placedScale = scale end
    if item.alpha ~= alpha then item.control:SetAlpha(alpha) end
    item.scale, item.x, item.alpha = scale, x, alpha
end

local function previousAlpha()
    local snapshot = UI.snapshot or {}
    return 0.22 + 0.4 * math.min(1, math.max(0, (snapshot.readyAt or 0) - now(snapshot)))
end

-- 0.11.127: each side card can be switched off on its own (settings).
local function sideShown(field) return not RH.saved or RH.saved[field] ~= false end

local function carouselLayout(active)
    local center, previous, nextCard = UI.centerCard, UI.previousCard, UI.nextCard
    local sideWidth = math.max(previous.width, nextCard.width) * SIDE_SCALE
    local width = center.width + 2 * (SIDE_GAP + sideWidth)
    width = math.ceil(width)
    if UI.width ~= width or UI.layoutHeight ~= geometry.height then
        UI.window:SetDimensions(width, geometry.height)
        UI.width, UI.layoutHeight = width, geometry.height
    end
    UI.leftX = -(center.width / 2 + SIDE_GAP + previous.width * SIDE_SCALE / 2)
    UI.rightX = center.width / 2 + SIDE_GAP + nextCard.width * SIDE_SCALE / 2
    local previousShown, nextShown = active and sideShown("showPreviousCard"), active and sideShown("showNextCard")
    UI.previousCard.control:SetHidden(not previousShown)
    UI.nextCard.control:SetHidden(not nextShown)
    UI.backgrounds.previous:SetHidden(not previousShown)
    UI.backgrounds.next:SetHidden(not nextShown)
    UI.carouselActive = active
end

settle = function()
    if not UI.centerCard then return end
    place(UI.centerCard, 0, 1, 1)
    place(UI.previousCard, UI.leftX or 0, SIDE_SCALE, UI.previousCard.skill and previousAlpha() or 0.25)
    place(UI.nextCard, UI.rightX or 0, SIDE_SCALE, UI.nextCard.skill and 0.68 or 0.25)
    UI.outgoingCard.control:SetHidden(true)
end

cancelAnimation = function()
    UI.animation = nil
    settle()
    if syncFrameUpdates then syncFrameUpdates() end
end

-- 0.11.45: the addon switched off. Settle any slide and hide the whole HUD
-- (Bash reminder included: it lives inside the same window).
function UI.Hide()
    if not UI.window then return end
    if UI.centerCard then UI.centerCard.progressEndsAt = nil end
    UI.togglePrevious = nil
    if UI.animation then cancelAnimation() end
    UI.window:SetHidden(true)
end

local function animateFrame()
    local animation = UI.animation
    if not animation then return end
    local t = math.max(0, math.min(1, (now(UI.snapshot) - animation.at) / TRANSITION))
    local eased = 1 - (1 - t) ^ 3
    local function mix(a, b) return a + (b - a) * eased end
    if animation.skipCenter then
        -- The used toggle enters the left slot; the uncast centre stays.
        -- Card contents have no own backdrop, so the entering card must not
        -- travel across the centre's icon and text (0.11.35).
        place(UI.centerCard, 0, 1, 1)
        place(UI.previousCard, mix(UI.leftX + ENTER_OFFSET, UI.leftX), SIDE_SCALE, mix(0, previousAlpha()))
    else
        if animation.fromInside then
            -- No right card to come from: it fades in at its own place.
            place(UI.centerCard, mix(ENTER_OFFSET, 0), mix(SIDE_SCALE, 1), mix(0.3, 1))
        else
            place(UI.centerCard, mix(animation.rightX, 0), mix(SIDE_SCALE, 1), mix(0.68, 1))
        end
        place(UI.previousCard, mix(0, UI.leftX), mix(1, SIDE_SCALE), mix(1, previousAlpha()))
    end
    if animation.keepNext then
        place(UI.nextCard, UI.rightX, SIDE_SCALE, UI.nextCard.skill and 0.68 or 0.25)
    else
        place(UI.nextCard, mix(UI.rightX + animation.distance, UI.rightX), SIDE_SCALE, mix(0, UI.nextCard.skill and 0.68 or 0.25))
    end
    if animation.outgoing then
        place(UI.outgoingCard, mix(animation.leftX, animation.leftX - animation.distance), SIDE_SCALE, mix(animation.oldAlpha, 0))
    end
    if t >= 1 then cancelAnimation() end
end

syncFrameUpdates = function()
    local item = UI.centerCard
    local progressActive = item and item.progressEndsAt and not item.progressBlocked
        and item.progressEndsAt > now(UI.snapshot)
    local active = not UI.window:IsHidden() and (UI.animation ~= nil or progressActive == true)
    if UI.frameUpdatesActive ~= active then
        UI.frameUpdatesActive = active
        UI.window:SetHandler("OnUpdate", active and updateFrame or nil)
    end
end

updateFrame = function()
    local running = drawCenterProgress(UI.centerCard, now(UI.snapshot))
    if UI.animation then animateFrame() end
    -- 0.11.109: only the last frame has something to switch off.
    if not running and not UI.animation then syncFrameUpdates() end
end

local function beginAnimation(oldPrevious, skipCenter, keepNext)
    -- A fast second cast settles the current motion rather than queueing it.
    cancelAnimation()
    if not sideShown("showPreviousCard") then oldPrevious = nil end
    if oldPrevious then
        render(UI.outgoingCard, UI.snapshot, oldPrevious, "previous")
        UI.outgoingCard.control:SetHidden(false)
    end
    UI.animation = {
        at = now(UI.snapshot), leftX = UI.leftX, rightX = UI.rightX,
        distance = UI.centerCard.width / 2 + SIDE_GAP + UI.nextCard.width * SIDE_SCALE / 2,
        outgoing = oldPrevious ~= nil, oldAlpha = 0.5, skipCenter = skipCenter == true,
        keepNext = keepNext == true, fromInside = not sideShown("showNextCard"),
    }
    syncFrameUpdates()
    animateFrame()
end

local function visible(snapshot)
    if not RH.saved.enabled then return false end
    if not RH.saved.locked then return true end
    if RH.saved.hideOutOfCombat and not snapshot.inCombat then return false end
    if IsUnitDead("player") or (IsMounted and IsMounted()) then return false end
    if snapshot.activeBar ~= HOTBAR_CATEGORY_PRIMARY and snapshot.activeBar ~= HOTBAR_CATEGORY_BACKUP
        and not (HOTBAR_CATEGORY_WEREWOLF ~= nil and snapshot.activeBar == HOTBAR_CATEGORY_WEREWOLF) then return false end
    return SCENE_MANAGER:IsShowing("hud") or SCENE_MANAGER:IsShowing("hudui")
end

function UI.UpdateBash(snapshot)
    if not UI.bashReminder then return end
    local shown = snapshot.warmaskBash == true
    if UI.bashShown ~= shown then
        UI.bashShown = shown
        UI.bashBackground:SetHidden(not shown)
        UI.bashReminder:SetHidden(not shown)
    end
end

-- A confirmed corpse consumer can still be waiting for the next usable corpse
-- decision. Hold the displayed cards without presenting the old key as ready.
function UI.UpdatePending(snapshot, centerAdvanced)
    local item = UI.centerCard
    if not item then return end
    if not visible(snapshot) then
        item.progressEndsAt = nil
        cancelAnimation()
        UI.window:SetHidden(true)
        return
    end
    if UI.window:IsHidden() or not item.skill then return end
    UI.snapshot = snapshot
    if not centerAdvanced then setText(item, "heading", T("CESET ONAYI  ·  BEKLE")) end
    local ending = math.max(snapshot.now, snapshot.gcdEndsAt or snapshot.readyAt or snapshot.now)
    if centerAdvanced then ending = math.max(ending, item.progressEndsAt or 0) end
    updateCenterProgress(item, snapshot, ending, false, not centerAdvanced)
    syncFrameUpdates()
end

function UI.Update(snapshot, recommendation, reason, preview)
    UI.UpdateBash(snapshot)
    local previousModel = UI.previousCard.model
    local oldCenter = UI.centerCard.model
    local oldRight = UI.nextCard.model
    local toggled = UI.overloadSeen ~= nil and snapshot.powerOverloadActive ~= UI.overloadSeen
    UI.overloadSeen = snapshot.powerOverloadActive
    local function completes(model)
        return model and ((model.action == "toggleOn" and snapshot.powerOverloadActive == true)
            or (model.action == "toggleOff" and snapshot.powerOverloadActive == false))
    end
    -- 0.11.34: a toggle used while its card still waits on the right also
    -- moves to the left; the uncast centre stays and only the tail is new.
    -- 0.11.35: a native open/close in combat without any matching card
    -- (used by hand) is recorded on the left the same way, so the left card
    -- never keeps showing the opposite, stale toggle.
    -- 0.11.36: a withdrawn close prediction (no native close followed the
    -- press) is not a manual opening: drop the predicted card, no slide.
    local rollback = toggled and snapshot.overloadRollbackAt ~= nil and snapshot.overloadRollbackAt ~= UI.rollbackSeen
    UI.rollbackSeen = snapshot.overloadRollbackAt
    if rollback then toggled = false; UI.togglePrevious = nil end
    local completedCard = toggled and (completes(oldCenter) and oldCenter or completes(oldRight) and oldRight) or nil
    if toggled and not completedCard and snapshot.inCombat then
        for _, skill in ipairs(snapshot.skills or {}) do
            if skill.overload and (not completedCard or skill.bar == snapshot.activeBar) then
                completedCard = {skill = skill, action = snapshot.powerOverloadActive and "toggleOn" or "toggleOff",
                    readyAt = snapshot.readyAt}
            end
        end
    end
    local completedToggle = completedCard ~= nil
    local fromRight = recommendation and recommendation.immediateFromRight
        and (not oldCenter or oldCenter.action ~= recommendation.action or oldCenter.skill.key ~= recommendation.skill.key)
    local lastCast = snapshot.lastCast
    local serial = lastCast and lastCast.serial or 0
    local increased = UI.serialSeen ~= nil and serial > UI.serialSeen
    -- serialSeen is a high-water mark: reviving an undone cast must not
    -- slide twice. Observe rollbacks separately so one undo logs only once.
    local rolledBack = UI.observedSerial ~= nil and serial < UI.observedSerial
    UI.observedSerial = serial
    UI.serialSeen = math.max(UI.serialSeen or 0, serial)
    if rolledBack and UI.animation then cancelAnimation() end
    if not visible(snapshot) or (not recommendation and RH.saved.locked and not RH.saved.showIdle and not snapshot.warmaskBash) then
        UI.centerCard.progressEndsAt = nil
        cancelAnimation()
        UI.togglePrevious = nil
        UI.window:SetHidden(true)
        if RH.UltraSpam then RH.UltraSpam.Refresh() end
        return
    end
    UI.snapshot = snapshot
    if increased or rolledBack then UI.togglePrevious = nil
    elseif completedToggle then UI.togglePrevious = completedCard end
    UI.window:SetHidden(false)
    UI.shownSkill = recommendation and recommendation.skill.name or nil
    render(UI.centerCard, snapshot, recommendation, "center", reason)
    render(UI.previousCard, snapshot, UI.togglePrevious or (lastCast and {skill = lastCast, readyAt = snapshot.readyAt}), "previous")
    render(UI.nextCard, snapshot, preview, "next")
    carouselLayout(recommendation ~= nil or lastCast ~= nil or preview ~= nil)
    -- 0.11.82: the swap guard follows a new centre card at once.
    if RH.UltraSpam then RH.UltraSpam.Refresh() end
    if (increased or rolledBack) and RH.State and RH.State.Trace then
        RH.State.Trace(increased and "slide" or "rollback", { serial = serial, key = lastCast and lastCast.key or nil })
    end
    -- Record the actual centre AND right card on changes. Necro uses the
    -- legacy controller, so Sorcerer's queue trace cannot describe its right
    -- card; keep this bounded observation shared by both controllers.
    local shown = recommendation and recommendation.skill.key or "-"
    local swapShown = recommendation and recommendation.needsBarSwap == true or nil
    local action = recommendation and recommendation.action
    local nextShown = preview and preview.skill and preview.skill.key or "-"
    local nextAction = preview and preview.action
    if (UI.tracedShow ~= shown or UI.tracedSwap ~= swapShown or UI.tracedAction ~= action
        or UI.tracedNext ~= nextShown or UI.tracedNextAction ~= nextAction) and RH.State and RH.State.Trace then
        UI.tracedShow, UI.tracedSwap, UI.tracedAction = shown, swapShown, action
        UI.tracedNext, UI.tracedNextAction = nextShown, nextAction
        local wait = recommendation and (recommendation.readyAt or snapshot.now) - snapshot.now or 0
        local phase = recommendation and recommendation.plannedPhase
        if phase == nil then phase = snapshot.phase end
        local nextPhase = preview and preview.plannedPhase
        RH.State.Trace("show", { key = shown, swap = swapShown, action = recommendation and recommendation.action,
            nextKey = nextShown, nextAction = nextAction, serial = serial,
            nextUltimateWaiting = preview and preview.plannedUltimate or nil,
            wait = wait > 0.05 and math.floor(wait * 100 + 0.5) / 100 or nil,
            phase = phase and phase.percent or nil, nextPhase = nextPhase and nextPhase.percent or nil })
    end
    if increased or completedToggle or fromRight then
        local function same(a, b)
            return a ~= nil and b ~= nil and a.skill ~= nil and b.skill ~= nil
                and a.skill.key == b.skill.key and a.action == b.action
        end
        local inPlace = completedToggle and completedCard ~= oldCenter and not increased and not fromRight
            and same(oldCenter, recommendation)
        beginAnimation(previousModel, inPlace, inPlace and same(oldRight, preview))
    elseif UI.animation then animateFrame()
    else settle() end
    syncFrameUpdates()
end
