-- Where's My Stuff? - the pixel pop-up you type into.
-- Sizes are in normal screen units at 100%; self.scale is the size you picked.

local WMS = WheresMyStuff

local PAD_SCENE = "wheresMyStuffGamepad"
local MOUSE_SCENE = "wheresMyStuffKeyboard"
local ICON = "EsoUI/Art/Miscellaneous/Gamepad/gp_icon_search_64.dds"

local MARGIN = 14
local TILE = 30           -- the little picture beside the title
local BAR = 7
local MAX_ROWS, MAX_SPOTS = 14, 6
local MENU_ROWS, MENU_ROW_HEIGHT = 9, 25
-- kinds of text; the Letters option decides how each one is drawn
local TITLE, NAME, TEXT, SMALL = "title", "name", "text", "small"
local STYLES = {}
for index, capitals in ipairs({ { small = true }, {}, { title = true, name = true, text = true, small = true } }) do
    STYLES[index] =
    {
        title = WMS.MakeStyle(capitals.title and 2.2 or 1.7, capitals.title),
        name = WMS.MakeStyle(capitals.name and 1.9 or 1.45, capitals.name),
        text = WMS.MakeStyle(capitals.text and 1.7 or 1.3, capitals.text),
        small = WMS.MakeStyle(capitals.small and 1.5 or 1.1, capitals.small),
    }
end

local DEFAULT_X, DEFAULT_Y = 0, 150

-- controller speeds, in screen units or steps per second
local SLIDE_SPEED = 1100
local NUDGE = 2
local STICK_SIZE_SPEED, HOLD_SIZE_SPEED, STICK_WIDTH_SPEED = 50, 30, 250

local TYPING_NAME = WMS.name .. "Typing"
local SEARCH_NAME = WMS.name .. "Search"
local PROGRESS_NAME = WMS.name .. "Progress"

local COLOR_NAMES = { [0] = "Grey", "White", "Green", "Blue", "Purple", "Gold", "Orange" }
local WHITE = { .96, .95, .91 }
local BLACK = { 0, 0, 0 }
local GREEN = { .38, .84, .22 }
local AMBER = { .89, .69, .30 }

local SEARCH, MENU, MOVE = "search", "menu", "move"

-- places R1 / L1 jump between: left-right and up-down, from 0 to 1
local SNAPS = { { .5, .12 }, { .5, .5 }, { .5, 1 }, { 0, 0 }, { 1, 0 }, { 0, .5 }, { 1, .5 }, { 0, 1 }, { 1, 1 } }

local function Round(value)
    return math.floor(value + .5)
end

local function Mix(color, target, amount)
    return { color[1] + (target - color[1]) * amount, color[2] + (target - color[2]) * amount, color[3] + (target - color[3]) * amount }
end

-- colored text for part of a line
local function Tint(text, color)
    return string.format("|c%02x%02x%02x%s|r", Round(color[1] * 255), Round(color[2] * 255), Round(color[3] * 255), text)
end

local Blurb = ZO_InitializingObject:Subclass()

function Blurb:Initialize(look)
    self.look = look
    if type(look.x) ~= "number" or look.x ~= look.x then look.x = DEFAULT_X end
    if type(look.y) ~= "number" or look.y ~= look.y then look.y = DEFAULT_Y end
    WMS.FillDefaults(look)

    self.mode = SEARCH
    self.results = {}
    self.selected, self.top, self.shown = 1, 1, 0
    self.menuIndex, self.menuTop = 1, 1
    self.text = ""
    self.height = 100

    self:CreateControls()
    self:CreateKeybinds()
    self:CreateScenes()
    self:Layout()
end

------------------------------------------------------------------------
-- Pieces
------------------------------------------------------------------------

function Blurb:NewTexture(parent, level)
    local texture = WINDOW_MANAGER:CreateControl(nil, parent, CT_TEXTURE)
    texture:SetDrawLevel(level)
    texture:SetMouseEnabled(false)
    return texture
end

function Blurb:NewLabel(parent, isRight)
    return WMS.Line:New(parent, isRight)
end

local function Place(control, x, y, width, height)
    control:ClearAnchors()
    control:SetAnchor(TOPLEFT, control:GetParent(), TOPLEFT, x, y)
    control:SetDimensions(width, height)
    control:SetHidden(false)
end

local function HideAll(controls)
    for _, control in ipairs(controls) do control:SetHidden(true) end
end

local function Paint(texture, color, alpha)
    texture:SetColor(color[1], color[2], color[3], alpha or 1)
end

-- Writes text and returns how wide and tall it came out. Names wrap, so they are never cut short.
function Blurb:Write(line, x, y, width, kind, color, text, lines)
    return line:Write(x, y, width, STYLES[self.look.letters][kind], self.scale, color, text, lines)
end

function Blurb:CreateControls()
    local window = WINDOW_MANAGER:CreateTopLevelWindow("WheresMyStuff_Blurb")
    window:SetHidden(true)
    window:SetMouseEnabled(true)
    window:SetMovable(true)
    window:SetClampedToScreen(true)
    window:SetHandler("OnMoveStop", function() self:SaveDraggedPosition() end)
    window:SetHandler("OnMouseWheel", function(_, delta) self:Move(delta > 0 and -1 or 1) end)
    self.window = window

    self.back = self:NewTexture(window, 0)
    self.edges = {}
    for index = 1, 4 do self.edges[index] = self:NewTexture(window, 1) end
    self.corners = {}
    for index = 1, 4 do
        self.corners[index] = self:NewTexture(window, 7)
        self.corners[index]:SetTexture("WheresMyStuff/font.dds")
    end
    self.tile = { self:NewTexture(window, 2), self:NewTexture(window, 3), self:NewTexture(window, 4) }
    self.tile[3]:SetTexture(ICON)
    self.rule = self:NewTexture(window, 1)

    self.title = self:NewLabel(window)
    self.count = self:NewLabel(window, true)
    self.underline = self:NewTexture(window, 1)
    self.message = self:NewLabel(window)
    self.typed = self:NewLabel(window)
    self.cursor = self:NewTexture(window, 6)
    self.footer = self:NewLabel(window)

    self.padEdit = self:CreateEdit("Pad", "ZO_DefaultEdit_Gamepad")
    if not IsConsoleUI() then self.mouseEdit = self:CreateEdit("Mouse", "ZO_DefaultEdit") end
    self.edit = self.padEdit

    self.rows = {}
    self.menuRows = {}
    for index = 1, MENU_ROWS do self.menuRows[index] = self:CreateMenuRow(index) end

    -- mouse only
    self.menuButton = self:NewLabel(window, true)
    self.menuButton.control:SetMouseEnabled(true)
    self.menuButton.control:SetHandler("OnMouseUp", function(_, _, upInside)
        if upInside then self:SetMode(self.mode == MENU and SEARCH or MENU) end
    end)
end

function Blurb:CreateEdit(name, template)
    local edit = CreateControlFromVirtual("WheresMyStuff_Edit" .. name, self.window, template)
    edit:SetMaxInputChars(40)
    edit:SetDrawLevel(5)
    -- the real typing box is see-through; what you type is drawn in pixel letters
    edit:SetColor(1, 1, 1, 0)
    edit:SetSelectionColor(0, 0, 0, 0)
    edit:SetHandler("OnFocusGained", function() self:SetTyping(true) end, WMS.name)
    edit:SetHandler("OnFocusLost", function() self:SetTyping(false) end, WMS.name)
    edit:SetHandler("OnTextChanged", function() if edit == self.edit then self:OnTyped() end end, WMS.name)
    return edit
end

function Blurb:CreateRow(index)
    local control = WINDOW_MANAGER:CreateControl(nil, self.window, CT_CONTROL)
    control:SetMouseEnabled(true)
    control:SetHandler("OnMouseUp", function(_, _, upInside)
        if upInside and self.mode == SEARCH then self:Select(self.top + index - 1) end
    end)
    local row =
    {
        control = control,
        glow = self:NewTexture(control, 1),
        line = self:NewTexture(control, 1),
        frame = self:NewTexture(control, 2),
        inside = self:NewTexture(control, 3),
        icon = self:NewTexture(control, 4),
        name = self:NewLabel(control),
        detail = self:NewLabel(control),
        spots = {},
    }
    for spot = 1, MAX_SPOTS do
        row.spots[spot] = { name = self:NewLabel(control), note = self:NewLabel(control, true), bar = {} }
        for piece = 1, 4 do row.spots[spot].bar[piece] = self:NewTexture(control, 1 + piece) end
    end
    return row
end

function Blurb:CreateMenuRow(index)
    local control = WINDOW_MANAGER:CreateControl(nil, self.window, CT_CONTROL)
    control:SetMouseEnabled(true)
    control:SetHandler("OnMouseUp", function(_, button, upInside)
        if not upInside then return end
        self.menuIndex = self.menuTop + index - 1
        self:ChangeOption(button == MOUSE_BUTTON_INDEX_RIGHT and -1 or 1)
    end)
    return { control = control, glow = self:NewTexture(control, 1), name = self:NewLabel(control), value = self:NewLabel(control, true) }
end

------------------------------------------------------------------------
-- Drawing
------------------------------------------------------------------------

function Blurb:UpdateColors()
    local look, palette = self.look, WMS.PALETTE
    local theme = WMS.THEMES[look.theme]
    local colors = { frame = BLACK, accent = theme.light, corner = theme.corner or theme.light, back = Mix(theme.bottom, 0, .25) }
    if look.frameColor > 1 then
        colors.frame = palette[look.frameColor - 1]
        colors.corner = colors.frame
    end
    if look.backColor > 1 then colors.back = Mix(palette[look.backColor - 1], 0, .8) end
    colors.title = palette[look.titleColor - 1] or theme.title or theme.light
    colors.text = palette[look.textColor - 1] or WHITE
    colors.dim = Mix(colors.text, .45, .45)
    self.colors = colors
end

local traitStones
local function GetTraitStone(traitType)
    if not traitStones then
        traitStones = {}
        for index = 1, GetNumSmithingTraitItems() do
            local itemTrait, _, icon = GetSmithingTraitItemInfo(index)
            if itemTrait and icon and icon ~= "" then traitStones[itemTrait] = traitStones[itemTrait] or icon end
        end
    end
    return traitStones[traitType]
end

local function WithIcon(icon, size, text)
    if not icon or icon == "" then return text end
    return string.format("|t%d:%d:%s|t %s", size, size, icon, text)
end

function Blurb:GetQualityColor(quality)
    if not quality then return self.colors.accent end
    local r, g, b = GetItemQualityColor(quality):UnpackRGB()
    return Mix({ r, g, b }, 1, .15)
end

-- a slim bar: colored edge, dark inside, filled part with a bright tip
function Blurb:DrawBar(bar, x, y, width, share, color)
    local thin, height = math.max(1, self.scale), BAR * self.scale
    Place(bar[1], x, y, width, height)
    Paint(bar[1], Mix(self.colors.accent, 0, .3))
    Place(bar[2], x + thin, y + thin, width - thin * 2, height - thin * 2)
    Paint(bar[2], { .06, .04, .04 })
    local filled = math.max(thin * 2, (width - thin * 4) * share)
    Place(bar[3], x + thin * 2, y + thin * 2, filled, height - thin * 4)
    Paint(bar[3], color)
    Place(bar[4], x + thin * 2 + filled - thin, y + thin * 2, thin, height - thin * 4)
    Paint(bar[4], WHITE)
end

-- Draws one item and returns its height.
function Blurb:DrawRow(row, item, y, isSelected)
    local look, colors, scale = self.look, self.colors, self.scale
    local width = look.width * scale
    local control = row.control
    row.item = item
    Place(control, 0, y, width, 10)

    local quality = self:GetQualityColor(item.quality)
    local iconSize = WMS.ICON_SIZES[look.itemIcon] * scale
    local left, right = MARGIN * scale, width - MARGIN * scale
    local gap = 7 * scale
    local lineY = gap
    if iconSize > 0 then
        local thin = math.max(1, scale * 1.5)
        Place(row.frame, left, gap, iconSize, iconSize)
        Paint(row.frame, quality)
        Place(row.inside, left + thin, gap + thin, iconSize - thin * 2, iconSize - thin * 2)
        Paint(row.inside, Mix(quality, 0, .78))
        Place(row.icon, left + thin, gap + thin, iconSize - thin * 2, iconSize - thin * 2)
        row.icon:SetTexture(item.icon or "")
        left = left + iconSize + 12 * scale
    else
        row.icon:SetHidden(true)
        row.frame:SetHidden(true)
        row.inside:SetHidden(true)
    end

    local _, height = self:Write(row.name, left, lineY, right - left, NAME, quality, WMS.GetRowName(item), 3)
    lineY = lineY + height

    -- "Bloodthirsty   Gold"
    local details = {}
    local small = Round(16 * scale)
    local detail = item.trait == "None" and "No trait" or item.trait or item.kind
    if look.showTrait and detail and detail ~= "" then
        details[1] = WithIcon(look.traitIcons and item.trait and GetTraitStone(item.traitType), small, detail)
    end
    if look.showColor and item.quality then
        details[#details + 1] = Tint(COLOR_NAMES[item.quality] or "White", quality)
    end
    if #details > 0 then
        _, height = self:Write(row.detail, left, lineY, right - left, SMALL, colors.text, table.concat(details, "   "), 2)
        lineY = lineY + height + 2 * scale
    else
        row.detail:SetHidden(true)
    end

    -- where it is: the full name on the left, a short note on the right
    local shown = math.min(look.spots, #item.places)
    for index, line in ipairs(row.spots) do
        local spot = index <= shown and item.places[index]
        if spot then
            local note = spot.note or ""
            if spot.count > 1 then note = note .. "  x" .. ZO_CommaDelimitNumber(spot.count) end
            if index == shown and #item.places > shown then note = string.format("%s  +%d more", note, #item.places - shown) end
            local noteWidth = self:Write(line.note, left, lineY + 2 * scale, right - left, SMALL, AMBER, note, 1)
            local name = WithIcon(look.spotIcons and WMS.GetPlaceIcon(spot.key), small, spot.name)
            _, height = self:Write(line.name, left, lineY, math.max(80 * scale, right - left - noteWidth - 10 * scale), TEXT, colors.text, name, 6)
            lineY = lineY + height
            if look.bars then
                self:DrawBar(line.bar, left, lineY, right - left, spot.share or spot.count / math.max(1, item.total or 1, spot.count), quality)
                lineY = lineY + (BAR + 4) * scale
            else
                HideAll(line.bar)
            end
        else
            line.name:SetHidden(true)
            line.note:SetHidden(true)
            HideAll(line.bar)
        end
    end

    height = math.max(lineY, gap + iconSize) + gap
    control:SetHeight(height)
    Place(row.line, MARGIN * scale, 0, width - MARGIN * scale * 2, 1)
    Paint(row.line, colors.accent, .3)
    Place(row.glow, 1, 1, width - 2, height - 1)
    self:PaintRow(row, isSelected)
    return height
end

function Blurb:PaintRow(row, isSelected)
    Paint(row.glow, self.colors.accent, isSelected and .16 or 0)
end

function Blurb:DrawMenu(y)
    local look, colors, scale = self.look, self.colors, self.scale
    local width, rowHeight = look.width * scale, MENU_ROW_HEIGHT * scale
    for index, row in ipairs(self.menuRows) do
        local optionIndex = self.menuTop + index - 1
        local option = WMS.OPTIONS[optionIndex]
        local isSelected = optionIndex == self.menuIndex
        Place(row.control, 0, y + (index - 1) * rowHeight, width, rowHeight)
        Place(row.glow, 1, 0, width - 2, rowHeight)
        Paint(row.glow, colors.accent, isSelected and .2 or 0)
        local value = look[option.id]
        local text = WMS.GetOptionText(option, value)
        local swatch = option.isColor and WMS.PALETTE[value - 1]
        if swatch then text = Tint(text, swatch) end
        if isSelected then text = "<  " .. text .. "  >" end
        local color = isSelected and WHITE or colors.dim
        self:Write(row.name, MARGIN * scale, 3 * scale, width * .6, TEXT, color, option.name, 1)
        self:Write(row.value, MARGIN * scale, 3 * scale, width - MARGIN * scale * 2, TEXT, isSelected and AMBER or color, text, 1)
    end
end

function Blurb:DrawFrame()
    local colors, look, scale = self.colors, self.look, self.scale
    local width, height = look.width * scale, self.height
    local thin = math.max(1, 2 * scale)
    Place(self.back, 0, 0, width, height)
    Paint(self.back, colors.back, look.opacity / 100)
    local spots = { { 0, 0, width, thin }, { 0, height - thin, width, thin }, { 0, thin, thin, height - thin * 2 }, { width - thin, thin, thin, height - thin * 2 } }
    for index, edge in ipairs(self.edges) do
        if look.border then
            Place(edge, unpack(spots[index]))
            Paint(edge, colors.frame, .9)
        else
            edge:SetHidden(true)
        end
    end
    -- one corner picture, turned around for the other three
    if look.corners == 1 then
        HideAll(self.corners)
        return
    end
    local size, out = 8 * scale * 1.6, 4 * scale
    if look.corners == 3 then out = 7 * scale end
    for index, corner in ipairs(self.corners) do
        local isRight, isBottom = index % 2 == 0, index > 2
        Place(corner, isRight and width - size + out or -out, isBottom and height - size + out or -out, size, size)
        WMS.SetPicture(corner, WMS.CORNERS[look.corners - 1], 8, 8, isRight, isBottom)
        Paint(corner, colors.corner)
    end
end

-- Lays out and draws everything for the current mode, look and results.
function Blurb:Layout()
    local look = self.look
    self.scale = look.size / 100
    self:UpdateColors()
    local scale, colors = self.scale, self.colors
    local width, margin = look.width * scale, MARGIN * scale
    local inner = width - margin * 2
    local y = 10 * scale
    local height, _

    -- title, with the number found on the right
    local isMouse = self.isOpen and not self.isPad
    local counts = ""
    if self.mode == MENU then
        counts = "Customize"
    elseif self.mode == MOVE then
        counts = string.format("%d%%", look.size)
    elseif self.ready and self:IsSearching() then
        counts = ZO_CommaDelimitNumber(#self.results) .. " found"
    end
    if look.showTitle then
        local tile, thin = TILE * scale, math.max(1, 2 * scale)
        Place(self.tile[1], margin, y, tile, tile)
        Paint(self.tile[1], Mix(colors.accent, 1, .2))
        Place(self.tile[2], margin + thin, y + thin, tile - thin * 2, tile - thin * 2)
        Paint(self.tile[2], Mix(colors.accent, 0, .62))
        Place(self.tile[3], margin + thin, y + thin, tile - thin * 2, tile - thin * 2)
        Paint(self.tile[3], Mix(colors.accent, 1, .7))
        local countWidth = self:Write(self.count, margin, y + 5 * scale, inner, NAME, self.mode == SEARCH and GREEN or AMBER, counts, 1)
        _, height = self:Write(self.title, margin + tile + 9 * scale, y + 3 * scale, inner - tile - 17 * scale - countWidth, TITLE, colors.title, WMS.title, 2)
        y = y + math.max(tile, height + 3 * scale) + 6 * scale
        Place(self.rule, margin, y, inner, math.max(1, scale))
        Paint(self.rule, Mix(colors.accent, .4, .6), .45)
        y = y + 6 * scale
    else
        self.title:SetHidden(true)
        self.count:SetHidden(true)
        self.rule:SetHidden(true)
        HideAll(self.tile)
    end

    -- search line
    self.typedX, self.typedY, self.typedWidth = margin, y + 3 * scale, inner - (isMouse and 95 * scale or 0) - 6 * scale
    for _, edit in pairs({ self.padEdit, self.mouseEdit }) do
        Place(edit, margin, y, self.typedWidth, 24 * scale)
        edit:SetHidden(edit ~= self.edit or self.mode ~= SEARCH)
    end
    self:DrawTyped()
    if isMouse then
        self:Write(self.menuButton, width - margin - 90 * scale, y + 6 * scale, 90 * scale, SMALL, AMBER, self.mode == MENU and "Done" or "Customize", 1)
    else
        self.menuButton:SetHidden(true)
    end
    if self.mode == SEARCH then
        y = y + 25 * scale
        Place(self.underline, margin, y, inner, math.max(1, scale))
        Paint(self.underline, colors.accent, .8)
        y = y + 6 * scale
    else
        self.underline:SetHidden(true)
        if isMouse then y = y + 28 * scale end
    end

    -- which items to draw; while customizing there is always one to look at
    local items, selected, limit = self.results, self.selected, look.results
    if self.mode == MENU or (self.mode == MOVE and #items == 0) then
        items = { items[selected] or WMS.GetSample() }
        selected, limit = 1, 1
    end
    local bottom = GuiRoot:GetHeight() - 100      -- leave space for the button prompts
    local isResults = items == self.results
    local top = isResults and zo_clamp(self.top, 1, math.max(1, #items - math.max(1, self.shown) + 1)) or 1
    top = math.min(top, selected)
    local startY = y
    local shown

    -- draw downwards until the box is full; if the selected item didn't fit, start lower down
    while true do
        shown, y = 0, startY
        while shown < math.min(limit, MAX_ROWS) and items[top + shown] do
            local row = self.rows[shown + 1]
            if not row then      -- made the first time it's needed
                row = self:CreateRow(shown + 1)
                self.rows[shown + 1] = row
            end
            local rowHeight = self:DrawRow(row, items[top + shown], y, top + shown == selected)
            if shown > 0 and y + rowHeight > bottom then break end
            shown = shown + 1
            y = y + rowHeight
        end
        if shown == 0 or top + shown > selected then break end
        top = top + 1
    end
    for index = shown + 1, #self.rows do self.rows[index].control:SetHidden(true) end
    if isResults then
        self.top, self.shown = top, shown
        -- a list too long for the screen keeps one height, so the box holds still while you scroll
        if #items > shown and shown < limit then y = math.max(y, bottom) end
    end

    if shown == 0 and self.mode ~= MENU then
        _, height = self:Write(self.message, margin, y, inner, TEXT, colors.dim, self:GetMessage(), 7)
        y = y + height + 6 * scale
    else
        self.message:SetHidden(true)
    end
    if self.mode == MENU then
        y = y + 4 * scale
        self:DrawMenu(y)
        y = y + MENU_ROWS * MENU_ROW_HEIGHT * scale
    else
        for _, row in ipairs(self.menuRows) do row.control:SetHidden(true) end
    end

    self.footerY = y + 3 * scale
    y = self.footerY + self:DrawFooter() + 8 * scale
    self.height = y
    self.window:SetDimensions(width, y)
    self:DrawFrame()
    self:ApplyPosition()
end

-- Layout, but a problem is shown in the box instead of breaking it
function Blurb:Refresh()
    WMS.Try("Drawing", self.Layout, self)
end

function Blurb:ShowError(text)
    if not self.window then return end
    local label = self.errorLabel
    if not label then
        label = WINDOW_MANAGER:CreateControl(nil, self.window, CT_LABEL)
        label:SetFont("ZoFontGamepad18")
        label:SetColor(1, .5, .45, 1)
        label:SetAnchor(TOPLEFT, self.window, BOTTOMLEFT, 0, 8)
        label:SetWidth(700)
        self.errorLabel = label
    end
    label:SetHidden(false)
    label:SetText("Where's My Stuff? hit a problem. Please send a photo of this: " .. text)
end

function Blurb:DrawFooter()
    local text
    if self.mode == MENU then
        text = string.format("%d of %d", self.menuIndex, #WMS.OPTIONS)
    elseif self.mode == MOVE then
        text = string.format("Size %d%%    Width %d", self.look.size, self.look.width)
    elseif #self.results > 0 then
        text = string.format("%d of %d", self.selected, #self.results)
        local item = self.results[self.selected]
        if self.look.showAge and item then
            for _, spot in ipairs(item.places) do
                local age = WMS.GetPlaceAge(spot.key)
                if age then
                    text = string.format("%s    Last checked %s", text, age)
                    break
                end
            end
        end
    end
    if not text then
        self.footer:SetHidden(true)
        return 0
    end
    local scale = self.scale
    local _, height = self:Write(self.footer, MARGIN * scale, self.footerY, (self.look.width - MARGIN * 2) * scale, SMALL, self.colors.dim, text, 2)
    return height
end

------------------------------------------------------------------------
-- Position
------------------------------------------------------------------------

function Blurb:ApplyPosition()
    local look = self.look
    local roomX = math.max(0, (GuiRoot:GetWidth() - look.width * self.scale) / 2)
    local roomY = math.max(0, GuiRoot:GetHeight() - self.height - 70)      -- stay clear of the button prompts
    -- a tall list may push the box up for now, without forgetting where you put it
    local y = zo_clamp(look.y, 0, roomY)
    self.window:ClearAnchors()
    self.window:SetAnchor(TOP, GuiRoot, TOP, zo_clamp(look.x, -roomX, roomX), y)
    self.roomX, self.roomY = roomX, roomY
end

-- the exact spot is kept while sliding; only whole numbers are saved
function Blurb:MoveTo(x, y)
    self.exactX, self.exactY = zo_clamp(x, -self.roomX, self.roomX), zo_clamp(y, 0, self.roomY)
    self.look.x, self.look.y = Round(self.exactX), Round(self.exactY)
    self:ApplyPosition()
end

function Blurb:Slide(x, y)
    local look = self.look
    local fromX = self.exactX and Round(self.exactX) == look.x and self.exactX or look.x
    local fromY = self.exactY and Round(self.exactY) == look.y and self.exactY or look.y
    self:MoveTo(fromX + x, fromY + y)
end

function Blurb:Snap(direction)
    self.snap = ((self.snap or 0) - 1 + direction) % #SNAPS + 1
    local spot = SNAPS[self.snap]
    self:MoveTo((spot[1] * 2 - 1) * self.roomX, spot[2] * self.roomY)
    PlaySound(SOUNDS.GAMEPAD_MENU_FORWARD)
end

function Blurb:SaveDraggedPosition()
    self:MoveTo(self.window:GetLeft() + self.window:GetWidth() / 2 - GuiRoot:GetWidth() / 2, self.window:GetTop())
end

-- grows and shrinks smoothly; only redraws when a whole step has passed
function Blurb:Stretch(id, amount)
    local option = id == "size" and WMS.OPTIONS[1] or WMS.OPTIONS[2]
    self.stretch = self.stretch or {}
    local exact = zo_clamp((self.stretch[id] or self.look[id]) + amount, option.min, option.max)
    self.stretch[id] = exact
    local value = math.floor(exact + .5)
    if value ~= self.look[id] then
        self.look[id] = value
        self:Refresh()
    end
end

function Blurb:ResetPlace()
    local look = self.look
    look.x, look.y, look.size, look.width = DEFAULT_X, DEFAULT_Y, 100, 480
    self.stretch, self.snap = nil, nil
    self:Refresh()
end

function Blurb:ResetLook()
    for _, option in ipairs(WMS.OPTIONS) do self.look[option.id] = option.default end
    self.stretch = nil
    self:Refresh()
end

------------------------------------------------------------------------
-- Typing and results
------------------------------------------------------------------------

function Blurb:DrawTyped()
    if self.mode ~= SEARCH then
        self.typed:SetHidden(true)
        self.cursor:SetHidden(true)
        return
    end
    local isEmpty = self.text == ""
    local text = isEmpty and (self.typing and "" or "Type an item, set or toon") or self.text:gsub("|", "")
    local width = self:Write(self.typed, self.typedX, self.typedY, self.typedWidth, NAME, isEmpty and self.colors.dim or self.colors.text, text, 1)
    if self.typing then
        Place(self.cursor, self.typedX + width + 2 * self.scale, self.typedY, math.max(1, 2 * self.scale), 17 * self.scale)
        Paint(self.cursor, self.colors.corner)
    else
        self.cursor:SetHidden(true)
    end
end

function Blurb:SetTyping(typing)
    self.typing = typing
    WMS.Try("Typing", self.DrawTyped, self)
end

function Blurb:OnTyped()
    local text = self.edit:GetText()
    if text == self.text then return end
    self.text = text
    WMS.Try("Typing", self.DrawTyped, self)
    EVENT_MANAGER:UnregisterForUpdate(TYPING_NAME)
    EVENT_MANAGER:RegisterForUpdate(TYPING_NAME, 150, function() WMS.Try("Searching", self.RunSearch, self) end)
end

function Blurb:SetText(text)
    self.text = text
    self.edit:SetText(text)
    self:RunSearch()
end

function Blurb:IsSearching()
    return self.text:find("%S") ~= nil
end

-- keepPlace: the list was refreshed underneath, so stay on the same item
function Blurb:RunSearch(keepPlace)
    EVENT_MANAGER:UnregisterForUpdate(TYPING_NAME)
    EVENT_MANAGER:UnregisterForUpdate(SEARCH_NAME)
    if not self.ready or not self:IsSearching() then
        self:ShowResults({}, false)
        return
    end
    local search = WMS.BeginSearch(self.text)
    local function Continue()
        local results
        if not WMS.Try("Searching", function() results = WMS.ContinueSearch(search) end) then results = {} end
        if results then
            EVENT_MANAGER:UnregisterForUpdate(SEARCH_NAME)
            self:ShowResults(results, keepPlace)
        end
        return results ~= nil
    end
    -- a very big account: keep looking a slice per frame, leaving the old results up until it's done
    if not Continue() then EVENT_MANAGER:RegisterForUpdate(SEARCH_NAME, 0, Continue) end
end

function Blurb:ShowResults(results, keepPlace)
    local old = keepPlace and self.results[self.selected]
    local oldTop = self.top
    self.results, self.selected, self.top = results, 1, 1
    if old then
        for index, row in ipairs(results) do
            if row.name == old.name and row.group == old.group then
                self.selected, self.top = index, oldTop
                break
            end
        end
    end
    self:Refresh()
end

function Blurb:GetMessage()
    if not self.ready then
        return string.format("Looking through all your stuff... %d%%", WMS.GetProgress())
    end
    local checked, total, missing = WMS.GetCharactersChecked()
    local toVisit = ""
    if #missing > 0 then
        toVisit = " Log in once to: " .. table.concat(missing, ", ", 1, math.min(3, #missing)) .. (#missing > 3 and string.format(" and %d more.", #missing - 3) or ".")
    end
    if not self:IsSearching() then
        if #missing == 0 then return string.format("Type anything: a set, armour, food, potion or furniture. I know all %d of your toons.", total) end
        return string.format("Type anything you're looking for. I know %d of your %d toons.", checked, total) .. toVisit
    end
    return "Couldn't find that." .. (toVisit ~= "" and toVisit or " I've checked all your toons.")
end

function Blurb:Select(index)
    if #self.results == 0 then return end
    index = zo_clamp(index, 1, #self.results)
    if index == self.selected then return end
    self.selected = index
    PlaySound(SOUNDS.GAMEPAD_MENU_DOWN)
    if index < self.top or index >= self.top + self.shown then
        self:Refresh()
    else
        for rowIndex = 1, self.shown do self:PaintRow(self.rows[rowIndex], self.top + rowIndex - 1 == index) end
        self:DrawFooter()
    end
end

------------------------------------------------------------------------
-- Customize menu
------------------------------------------------------------------------

function Blurb:SelectOption(index)
    index = zo_clamp(index, 1, #WMS.OPTIONS)
    if index == self.menuIndex then return end
    self.menuIndex = index
    self.menuTop = zo_clamp(self.menuTop, math.max(1, index - MENU_ROWS + 1), math.min(index, #WMS.OPTIONS - MENU_ROWS + 1))
    PlaySound(SOUNDS.GAMEPAD_MENU_DOWN)
    self:Refresh()
end

function Blurb:ChangeOption(direction)
    local option = WMS.OPTIONS[self.menuIndex]
    self.look[option.id] = WMS.StepOption(option, self.look[option.id], direction)
    self.stretch = nil
    self:Refresh()
end

-- up and down, whatever is on screen
function Blurb:Move(direction)
    if self.mode == MENU then
        self:SelectOption(self.menuIndex + direction)
    elseif self.mode == SEARCH then
        self:Select(self.selected + direction)
    end
end

------------------------------------------------------------------------
-- Controller
------------------------------------------------------------------------

function Blurb:CreateKeybinds()
    local function Bind(name, keybind, callback)
        return { name = name, keybind = keybind, callback = function() WMS.Try(name, callback) end }
    end
    local function Hold(name, keybind, direction)
        return { name = name, keybind = keybind, handlesKeyUp = true, callback = function(up)
            if up then
                self.hold = nil
            else
                self.hold = direction
                WMS.Try(name, self.Stretch, self, "size", direction)
            end
        end }
    end

    self.keybinds =
    {
        [SEARCH] =
        {
            alignment = KEYBIND_STRIP_ALIGN_LEFT,
            KEYBIND_STRIP:GetDefaultGamepadBackButtonDescriptor(),
            Bind("Type", "UI_SHORTCUT_PRIMARY", function() self.edit:TakeFocus() end),
            Bind("Clear", "UI_SHORTCUT_TERTIARY", function() self:SetText("") end),
            Bind("Customize", "UI_SHORTCUT_SECONDARY", function() self:SetMode(MENU) end),
            Bind("Move & Resize", "UI_SHORTCUT_LEFT_STICK", function() self:SetMode(MOVE) end),
            Bind("Page Up", "UI_SHORTCUT_LEFT_TRIGGER", function() self:Select(self.selected - math.max(1, self.shown)) end),
            Bind("Page Down", "UI_SHORTCUT_RIGHT_TRIGGER", function() self:Select(self.selected + math.max(1, self.shown)) end),
        },
        [MENU] =
        {
            alignment = KEYBIND_STRIP_ALIGN_LEFT,
            Bind("Done", "UI_SHORTCUT_NEGATIVE", function() self:SetMode(SEARCH) end),
            Bind("Change", "UI_SHORTCUT_PRIMARY", function() self:ChangeOption(1) end),
            Bind("Reset Look", "UI_SHORTCUT_TERTIARY", function() self:ResetLook() end),
            Bind("Move & Resize", "UI_SHORTCUT_LEFT_STICK", function() self:SetMode(MOVE) end),
        },
        [MOVE] =
        {
            alignment = KEYBIND_STRIP_ALIGN_LEFT,
            Bind("Done", "UI_SHORTCUT_NEGATIVE", function() self:SetMode(SEARCH) end),
            Bind("Reset Place", "UI_SHORTCUT_TERTIARY", function() self:ResetPlace() end),
            Bind("Customize", "UI_SHORTCUT_SECONDARY", function() self:SetMode(MENU) end),
            Hold("Smaller", "UI_SHORTCUT_LEFT_TRIGGER", -1),
            Hold("Bigger", "UI_SHORTCUT_RIGHT_TRIGGER", 1),
            Bind("Last Spot", "UI_SHORTCUT_LEFT_SHOULDER", function() self:Snap(-1) end),
            Bind("Next Spot", "UI_SHORTCUT_RIGHT_SHOULDER", function() self:Snap(1) end),
        },
    }

    -- D-pad, in every mode
    local function Pad(name, keybind, x, y)
        return { name = "Where's My Stuff " .. name, keybind = keybind, ethereal = true, handlesKeyUp = true, callback = function(up)
            if up then self:ReleasePad() else WMS.Try("D-pad", self.PressPad, self, x, y) end
        end }
    end
    for _, group in pairs(self.keybinds) do
        table.insert(group, Pad("up", "UI_SHORTCUT_INPUT_UP", 0, 1))
        table.insert(group, Pad("down", "UI_SHORTCUT_INPUT_DOWN", 0, -1))
        table.insert(group, Pad("left", "UI_SHORTCUT_INPUT_LEFT", -1, 0))
        table.insert(group, Pad("right", "UI_SHORTCUT_INPUT_RIGHT", 1, 0))
    end

    -- left stick, read with functions add-ons are allowed to use
    local function UpDown()
        local x, y = GetGamepadLeftStickX(true), GetGamepadLeftStickY(true)
        return math.abs(y) > math.abs(x) and y or 0
    end
    local function LeftRight()
        local x, y = GetGamepadLeftStickX(true), GetGamepadLeftStickY(true)
        return math.abs(x) > math.abs(y) and -x or 0
    end
    self.upDown = ZO_MovementController:New(MOVEMENT_CONTROLLER_DIRECTION_VERTICAL, nil, UpDown)
    self.leftRight = ZO_MovementController:New(MOVEMENT_CONTROLLER_DIRECTION_HORIZONTAL, nil, LeftRight)
end

function Blurb:SetMode(mode)
    if mode == self.mode then return end
    if self.isPad and self.isOpen then
        KEYBIND_STRIP:RemoveKeybindButtonGroup(self.keybinds[self.mode])
        KEYBIND_STRIP:AddKeybindButtonGroup(self.keybinds[mode])
    end
    self.mode = mode
    self.hold, self.stretch, self.snap = nil, nil, nil
    self:ReleasePad()
    if mode ~= SEARCH then self.edit:LoseFocus() end
    self:Refresh()
end

local function GetStep(controller)
    local result = controller:CheckMovement()
    if result == MOVEMENT_CONTROLLER_MOVE_NEXT then return 1 end
    if result == MOVEMENT_CONTROLLER_MOVE_PREVIOUS then return -1 end
end

-- The D-pad arrives as button presses (see CreateKeybinds). Add-ons may not ask the game whether a
-- key is down, so DIRECTIONAL_INPUT must never be asked for the D-pad here.
function Blurb:PressPad(x, y)
    self.padX, self.padY, self.padWait = x, y, .35
    self:StepPad()
end

function Blurb:ReleasePad()
    self.padX, self.padY = nil, nil
end

function Blurb:StepPad()
    if self.mode == MOVE then
        self:Slide(self.padX * NUDGE, -self.padY * NUDGE)
    elseif self.padY ~= 0 then
        self:Move(-self.padY)
    elseif self.mode == MENU then
        self:ChangeOption(self.padX)
    end
end

function Blurb:UpdateSticks(seconds)
    if self.padX then
        self.padWait = self.padWait - seconds
        if self.padWait <= 0 then
            self.padWait = self.mode == MOVE and .02 or .09
            self:StepPad()
        end
    end
    if self.mode == MOVE then
        self:UpdateMoving(seconds)
        return
    end
    local step = GetStep(self.upDown)
    if step then
        self:Move(step)
    elseif self.mode == MENU then
        step = GetStep(self.leftRight)
        if step then self:ChangeOption(step) end
    end
end

-- called by the game every frame while the box is open
function Blurb:UpdateDirectionalInput(deltaSeconds)
    DIRECTIONAL_INPUT:Consume(ZO_DI_LEFT_STICK, ZO_DI_RIGHT_STICK, ZO_DI_DPAD)
    if self.isBroken then return end
    -- after one problem stop reading the sticks, rather than repeat it every frame
    if not WMS.Try("Controller", self.UpdateSticks, self, zo_clamp(deltaSeconds or 0, 0, .1)) then self.isBroken = true end
end

-- left stick slides (gently when tilted a little), right stick or L2/R2 resize
function Blurb:UpdateMoving(seconds)
    local x, y = GetGamepadLeftStickX(true), GetGamepadLeftStickY(true)
    if x ~= 0 or y ~= 0 then
        self:Slide(x * math.abs(x) * SLIDE_SPEED * seconds, -y * math.abs(y) * SLIDE_SPEED * seconds)
    end
    x, y = GetGamepadRightStickX(true), GetGamepadRightStickY(true)
    if math.abs(y) > math.abs(x) then
        self:Stretch("size", y * STICK_SIZE_SPEED * seconds)
    elseif x ~= 0 then
        self:Stretch("width", x * STICK_WIDTH_SPEED * seconds)
    end
    if self.hold then self:Stretch("size", self.hold * HOLD_SIZE_SPEED * seconds) end
end

------------------------------------------------------------------------
-- Opening and closing
------------------------------------------------------------------------

function Blurb:OnShowing(isPad)
    self.isPad = isPad
    self.isOpen = true
    self.isBroken = false
    if self.errorLabel then self.errorLabel:SetHidden(true) end
    self.edit = isPad and self.padEdit or self.mouseEdit
    self.ready = WMS.HasList()      -- show the last list straight away and refresh it behind the scenes
    self.mode = self.pendingMode or SEARCH
    if isPad then
        KEYBIND_STRIP:AddKeybindButtonGroup(self.keybinds[self.mode])
        DIRECTIONAL_INPUT:Activate(self, self.window)
    end
    self:SetText(self.pendingText or "")
    WMS.Prepare(function()
        EVENT_MANAGER:UnregisterForUpdate(PROGRESS_NAME)
        self.ready = true
        if self.isOpen then self:RunSearch(true) end
    end)
    if not self.ready then
        EVENT_MANAGER:RegisterForUpdate(PROGRESS_NAME, 200, function() self:Refresh() end)
    end
end

function Blurb:OnShown()
    -- opened without a search: go straight to typing
    if not self.pendingText and self.mode == SEARCH then self.edit:TakeFocus() end
    self.pendingText, self.pendingMode = nil, nil
end

function Blurb:OnHiding()
    self.isOpen = false
    -- give the sticks and buttons back first, whatever else happens
    if self.isPad then
        KEYBIND_STRIP:RemoveKeybindButtonGroup(self.keybinds[self.mode])
        DIRECTIONAL_INPUT:Deactivate(self)
    end
    self.hold = nil
    self:ReleasePad()
    self.edit:LoseFocus()
    WMS.StopWaiting()
    EVENT_MANAGER:UnregisterForUpdate(PROGRESS_NAME)
    EVENT_MANAGER:UnregisterForUpdate(SEARCH_NAME)
    EVENT_MANAGER:UnregisterForUpdate(TYPING_NAME)
end

function Blurb:Open(text, mode)
    if text == "" then text = nil end
    local isPad = IsInGamepadPreferredMode()
    local sceneName = isPad and PAD_SCENE or MOUSE_SCENE
    if SCENE_MANAGER:IsShowing(sceneName) then
        if text then self:SetText(text) else SCENE_MANAGER:ShowBaseScene() end
        return
    end
    self.pendingText, self.pendingMode = text, mode
    if isPad then
        MAIN_MENU_GAMEPAD:ShowScene(sceneName)
    elseif self.hasMouseScene then
        MAIN_MENU_KEYBOARD:ShowScene(sceneName)
    end
end

function Blurb:CreateScenes()
    local fragment = ZO_FadeSceneFragment:New(self.window)

    local function Watch(scene, isPad)
        scene:AddFragment(fragment)
        scene:RegisterCallback("StateChange", function(_, newState)
            if newState == SCENE_SHOWING then
                WMS.Try("Opening", self.OnShowing, self, isPad)
            elseif newState == SCENE_SHOWN then
                WMS.Try("Opening", self.OnShown, self)
            elseif newState == SCENE_HIDING then
                WMS.Try("Closing", self.OnHiding, self)
            end
        end)
    end

    -- controller: Journal menu entry
    local padScene = ZO_Scene:New(PAD_SCENE, SCENE_MANAGER)
    padScene:AddFragmentGroup(FRAGMENT_GROUP.GAMEPAD_DRIVEN_UI_WINDOW)
    padScene:AddFragment(MINIMIZE_CHAT_FRAGMENT)
    padScene:AddFragment(GAMEPAD_MENU_SOUND_FRAGMENT)
    Watch(padScene, true)
    for _, menuEntry in ipairs(ZO_MENU_ENTRIES) do
        if menuEntry.id == ZO_MENU_MAIN_ENTRIES.JOURNAL and menuEntry.subMenu then
            local entry = ZO_GamepadEntryData:New(WMS.title, ICON)
            entry:SetIconTintOnSelection(true)
            entry:SetIconDisabledTintOnSelection(true)
            entry.data = { scene = PAD_SCENE, name = WMS.title, icon = ICON }
            entry.id = #menuEntry.subMenu + 1
            table.insert(menuEntry.subMenu, entry)
            break
        end
    end

    -- mouse and keyboard: Journal tab
    if IsConsoleUI() or not MAIN_MENU_KEYBOARD then return end
    self.hasMouseScene = true
    local group = "journalSceneGroup"
    local groupInfo = MAIN_MENU_KEYBOARD.sceneGroupInfo[group]
    local scene = ZO_Scene:New(MOUSE_SCENE, SCENE_MANAGER)
    scene:AddFragmentGroup(FRAGMENT_GROUP.MOUSE_DRIVEN_UI_WINDOW)
    Watch(scene, false)
    table.insert(groupInfo.menuBarIconData,
    {
        categoryName = SI_WHERESMYSTUFF_TITLE,
        descriptor = MOUSE_SCENE,
        normal = "EsoUI/Art/MainMenu/menuBar_inventory_up.dds",
        pressed = "EsoUI/Art/MainMenu/menuBar_inventory_down.dds",
        highlight = "EsoUI/Art/MainMenu/menuBar_inventory_over.dds",
    })
    SCENE_MANAGER:GetSceneGroup(group):AddScene(MOUSE_SCENE)
    MAIN_MENU_KEYBOARD:AddRawScene(MOUSE_SCENE, MENU_CATEGORY_JOURNAL, MAIN_MENU_KEYBOARD.categoryInfo[MENU_CATEGORY_JOURNAL], group)
    scene:AddFragment(groupInfo.sceneGroupBarFragment)
end

function WMS.InitializeBlurb(look)
    WMS.Blurb = Blurb:New(look)
end
