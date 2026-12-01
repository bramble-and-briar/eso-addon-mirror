local Reader = {}
Reader.__index = Reader
ESOHousing.StoryReader = Reader

local Theme, Locale = ESOHousing.Theme, ESOHousing.Locale
local Control, Place = Theme.Control, Theme.Place
local WIDTH, HEIGHT = 1034, 522
local THEMES = {
    paper = { surface = { .90, .85, .74, 1 }, ink = { .16, .13, .10, 1 }, accent = { .35, .24, .13, 1 },
        well = { .31, .22, .12, .07 }, rail = { .32, .22, .12, .22 } },
    night = { surface = { .12, .14, .12, 1 }, ink = { .93, .91, .84, 1 }, accent = { .83, .74, .53, 1 },
        well = { .85, .78, .64, .05 }, rail = { .85, .78, .64, .20 } },
    forge = { surface = { .105, .073, .054, 1 }, ink = { .91, .87, .80, 1 }, accent = { .96, .69, .42, 1 },
        well = { .91, .68, .49, .06 }, rail = { .91, .68, .49, .20 } },
}

local function Label(parent, x, y, width, height, font)
    local label = Control(parent, CT_LABEL, x, y, width, height)
    label:SetFont(font)
    label:SetDrawLayer(DL_TEXT)
    label:SetMouseEnabled(false)
    label:SetVerticalAlignment(TEXT_ALIGN_TOP)
    label:SetMaxLineCount(1000)
    return label
end

local function Button(parent, x, y, width, action, icon)
    return Theme.CreateButton(parent, x, y, width, 35, action, {
        family = "secondary", caption = "", icon = icon and Theme.icon[icon],
    })
end

local function Localized(item, key)
    local translation = item[key .. "Ru"]
    if Locale.language == "ru" and translation and translation ~= "" then return Locale:Content(translation) end
    return Locale:Content(item[key])
end

local function Wrapped(label, parent, text, x, y, width, lineHeight)
    Place(label, parent, x, y, width, 0)
    label:SetWrapMode(TEXT_WRAP_MODE_TRUNCATE)
    label:SetText(text)
    local height = math.max(lineHeight, math.ceil(label:GetTextHeight())) + 4
    label:SetHeight(height)
    label:SetHidden(false)
    return height
end

function Reader:New(window, content)
    local root = Control(window, CT_CONTROL, 0, 0, 1120, 718)
    root:SetHidden(true)
    root:SetMouseEnabled(true)
    local reader = setmetatable({
        root = root, content = content, chapterButtons = {}, positions = {}, paragraphs = {}, figures = {},
        offset = 0, maximum = 0,
    }, self)
    reader.backdrop = Theme.Block(root, 0, 0, 1120, 718, DL_BACKGROUND, 0)
    reader.material = Theme.Draw(root, 0, 0, 1120, 718, Theme.storyPaper, DL_BACKGROUND, 1)
    reader.topRule = Theme.Block(root, 43, 81, WIDTH, 1, DL_BACKGROUND, 2)
    reader.footerRule = Theme.Block(root, 43, 648, WIDTH, 1, DL_BACKGROUND, 2)
    reader.houseTitle = Label(root, 44, 14, 668, 62, "$(BOLD_FONT)|26")
    reader.houseTitle:SetMaxLineCount(2)
    reader.houseTitle:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    reader.tocButton = Button(root, 739, 26, 150, function() reader:ToggleContents() end)
    reader.close = Button(root, 900, 26, 176, function() reader:Close() end, "previous")

    reader.scroll = Control(root, CT_SCROLL, 43, 103, WIDTH - 24, HEIGHT)
    reader.scroll:SetMouseEnabled(true)
    reader.canvas = Control(reader.scroll, CT_CONTROL, 0, 0, WIDTH - 24, HEIGHT)
    reader.title = Label(reader.canvas, 0, 0, 0, 0, "$(BOLD_FONT)|32")
    reader.rail = Theme.Block(root, 1067, 104, 3, HEIGHT - 2, DL_BACKGROUND, 2)
    local slider = Control(root, CT_SLIDER, 1061, 103, 15, HEIGHT)
    reader.slider = slider
    slider:SetOrientation(ORIENTATION_VERTICAL)
    slider:SetValueStep(1)
    slider:SetMouseEnabled(true)
    slider:SetAllowDraggingFromThumb(true)
    slider:SetThumbTexture("EsoUI/Art/Miscellaneous/scrollbox_elevator.dds",
        "EsoUI/Art/Miscellaneous/scrollbox_elevator_disabled.dds", nil, 9, 42)
    slider:SetHandler("OnValueChanged", function(_, value)
        if not reader.settingSlider then reader:ScrollTo(value) end
    end)
    local function Wheel(_, delta)
        if reader.toc:IsHidden() then reader:ScrollTo(reader.offset - 72 * delta) end
    end
    reader.scroll:SetHandler("OnMouseWheel", Wheel)
    reader.root:SetHandler("OnMouseWheel", Wheel)
    reader.slider:SetHandler("OnMouseWheel", Wheel)

    reader.toc = Control(root, CT_CONTROL, 45, 108, 1030, 511)
    reader.toc:SetHidden(true)
    reader.toc:SetMouseEnabled(true)
    local function ContentsWheel(_, delta) reader:FocusChapter(reader.tocIndex + (delta > 0 and -20 or 20)) end
    reader.toc:SetHandler("OnMouseWheel", ContentsWheel)
    for slot = 1, 20 do
        local index = slot
        local x, y = ((index - 1) % 2) * 521, math.floor((index - 1) / 2) * 50
        local button = Button(reader.toc, x, y, 504, function(control) reader:ShowChapter(control.chapterIndex) end)
        button.label:SetMaxLineCount(2)
        button.label:SetFont("$(MEDIUM_FONT)|18")
        button:SetHandler("OnMouseWheel", ContentsWheel)
        reader.chapterButtons[index] = button
    end
    reader.previous = Button(root, 43, 666, 180, function() reader:Step(-1) end, "previous")
    reader.next = Button(root, 895, 666, 180, function() reader:Step(1) end, "next")
    reader.counter = Label(root, 236, 666, 648, 35, "ZoFontGame")
    reader.counter:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    reader.counter:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    reader.hint = Label(root, 43, 628, WIDTH, 18, "$(MEDIUM_FONT)|14")
    reader.hint:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
    return reader
end

function Reader:SetCompact(compact)
    if self.compact == compact then return end
    self.compact = compact
    if self.house then self:SetScrollRange(self:LayoutChapter(), self.offset) end
end

function Reader:ScrollTo(offset)
    self.offset = math.floor(math.max(0, math.min(offset, self.maximum)) + .5)
    self.scroll:SetVerticalScroll(self.offset)
    self.settingSlider = true
    self.slider:SetValue(self.offset)
    self.settingSlider = false
    if self.house and self.toc:IsHidden() then self:LoadVisibleArt() end
end

function Reader:SetScrollRange(height, offset)
    self.maximum = math.max(0, math.ceil(height - HEIGHT))
    self.canvas:SetHeight(math.max(HEIGHT, height))
    self.settingSlider = true
    self.slider:SetMinMax(0, math.max(1, self.maximum))
    self.settingSlider = false
    self.slider:SetHidden(self.maximum == 0)
    self.rail:SetHidden(self.maximum == 0)
    self:ScrollTo(offset)
end

function Reader:Figure(index)
    local figure = self.figures[index]
    if figure then return figure end
    local frame = Theme.Block(self.canvas, 0, 0, 0, 0, DL_BACKGROUND, 1)
    local image = Control(self.canvas, CT_TEXTURE, 0, 0, 0, 0)
    image:SetDrawLayer(DL_CONTROLS)
    image:SetAddressMode(TEX_MODE_CLAMP)
    image:SetMouseEnabled(false)
    local status = Label(self.canvas, 0, 0, 0, 0, "$(MEDIUM_FONT)|16")
    status:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    status:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    figure = { frame = frame, image = image, status = status }
    self.figures[index] = figure
    return figure
end

function Reader:PlaceFigure(figure, x, y, width)
    local photo, palette = figure.photo, self.palette
    local ratio = photo.aspect and math.max(.2, math.min(6, photo.aspect)) or 16 / 9
    local imageWidth = math.min(width, 350 * ratio)
    local imageHeight = imageWidth / ratio
    local insetX = (1 - math.min(1, ratio / (16 / 9))) / 2
    local insetY = (1 - math.min(1, (16 / 9) / ratio)) / 2
    figure.y = y
    figure.imageHeight = imageHeight
    local failed = figure.state == "missing"
    local height = failed and 43 or imageHeight
    local figureWidth = failed and width or imageWidth
    local imageX = x + (width - imageWidth) / 2
    local figureX = x + (width - figureWidth) / 2
    Place(figure.frame, self.canvas, figureX, y, figureWidth, height)
    figure.frame:SetCenterColor(unpack(palette.well))
    figure.frame:SetHidden(false)
    Place(figure.image, self.canvas, imageX, y, imageWidth, imageHeight)
    figure.image:SetTextureCoords(insetX, 1 - insetX, insetY * photo.bottom, (1 - insetY) * photo.bottom)
    Place(figure.status, self.canvas, figureX + 6, y, figureWidth - 12, height)
    figure.status:SetColor(unpack(palette.accent))
    figure.status:SetText(Locale:Get(failed and "photoUnavailable" or "photoLoading"))
    figure.status:SetHidden(figure.state == "ready")
    return height
end

function Reader:LoadVisibleArt()
    if self.layoutPending then return end
    for _, figure in ipairs(self.figures) do
        if figure.photo and not figure.state and figure.y < self.offset + HEIGHT + 32
            and figure.y + figure.imageHeight >= self.offset then
            figure.state = "loading"
            local art = figure.photo
            Theme.LoadPhoto(figure.image, art, function(loaded)
                if self.house and figure.photo == art then
                    figure.state = loaded and "ready" or "missing"
                    if loaded then
                        figure.status:SetHidden(true)
                    else
                        self:Relayout()
                    end
                end
            end)
        end
    end
end

function Reader:Relayout()
    if self.layoutPending then return end
    self.layoutPending = true
    local chapter = self.chapter
    zo_callLater(function()
        if self.chapter ~= chapter then return end
        self.layoutPending = false
        local anchor
        for _, item in ipairs(self.items) do
            if item.y <= self.offset and (not anchor or anchor.y < item.y) then anchor = item end
        end
        local distance = anchor and self.offset - anchor.y or self.offset
        local height = self:LayoutChapter()
        if self.toc:IsHidden() then
            self:SetScrollRange(height, anchor and anchor.y + distance or distance)
        else
            self.maximum = math.max(0, math.ceil(height - HEIGHT))
            self.offset = math.min(self.maximum, anchor and anchor.y + distance or distance)
        end
    end, 0)
end

function Reader:LayoutChapter()
    local canvas = self.canvas
    local contentWidth = WIDTH - 24
    local inset, gutter = 32, 30
    local columnWidth = math.floor((contentWidth - inset * 2 - gutter) / 2)
    local textWidth = self.compact and 690 or columnWidth
    local textOnRight = self.index % 2 == 0
    local textX = textOnRight and contentWidth - inset - textWidth or inset
    local artX = textOnRight and inset or contentWidth - inset - textWidth
    self.textSide = textOnRight and "right" or "left"
    local y = 9
    y = y + Wrapped(self.title, canvas, Localized(self.chapter, "title"), textX, y, textWidth, 40) + 23
    local function Paragraph(block, x, top, width)
        block.y = top
        block.label:SetColor(unpack(self.palette.ink))
        return Wrapped(block.label, canvas, block.text, x, top, width, 29) + 20
    end
    -- Keep each passage with its illustrations in one row. Columns cannot
    -- intersect, and the next row starts below both text and art.
    local nextFigure = 1
    local function Figures(top, after)
        local bottom = top
        while self.figures[nextFigure] and self.figures[nextFigure].photo do
            local figure = self.figures[nextFigure]
            if figure.after > after then break end
            bottom = bottom + self:PlaceFigure(figure, artX, bottom, textWidth) + 22
            nextFigure = nextFigure + 1
        end
        return bottom > top and bottom - top - 22 or 0
    end
    local leadingHeight = Figures(y, 0)
    if leadingHeight > 0 then y = y + leadingHeight + 22 end
    for index, block in ipairs(self.textBlocks) do
        local textHeight = Paragraph(block, textX, y, textWidth)
        if self.compact then
            y = y + textHeight
            local artHeight = Figures(y, index)
            if artHeight > 0 then y = y + artHeight + 22 end
        else
            y = y + math.max(textHeight, Figures(y, index)) + 22
        end
    end
    return y + 4
end

function Reader:Open(house)
    if not house or #house.chapters == 0 then return end
    if self.house then self:Close() end
    self.house = house
    self.content:SetHidden(true)
    self.root:SetHidden(false)
    local saved = self.positions[house.id]
    self:ShowChapter(saved and saved.index or 1)
end

function Reader:SavePosition()
    if self.house and self.index then
        local saved = self.positions[self.house.id] or {}
        saved.index = self.index
        saved[self.index] = self.offset
        self.positions[self.house.id] = saved
    end
end

function Reader:Close()
    if not self.house then return end
    self:SavePosition()
    self.house, self.chapter = nil, nil
    self.layoutPending = false
    self.root:SetHidden(true)
    self.content:SetHidden(false)
    for _, figure in ipairs(self.figures) do Theme.LoadPhoto(figure.image, nil) end
end

function Reader:ShowContents(open)
    self.toc:SetHidden(not open)
    self.scroll:SetHidden(open)
    self.slider:SetHidden(open or self.maximum == 0)
    self.rail:SetHidden(open or self.maximum == 0)
    self.hint:SetHidden(open)
    self.tocButton.label:SetText(Locale:Get(open and "readChapter" or "chapters"))
    if open then
        self:RenderContents()
    else
        self.counter:SetText(string.format(Locale:Get("chapterNumber"), self.index, #self.house.chapters))
        self.previous:SetAvailable(self.index > 1)
        self.next:SetAvailable(self.index < #self.house.chapters)
        self:SetScrollRange(self:LayoutChapter(), self.offset)
    end
end

function Reader:ToggleContents()
    local open = self.toc:IsHidden()
    self:ShowContents(open)
    if open then self:FocusChapter(self.index) end
end

function Reader:FocusChapter(index)
    self.tocIndex = math.max(1, math.min(#self.house.chapters, index))
    self:RenderContents()
end

function Reader:RenderContents()
    local first = math.floor(((self.tocIndex or self.index) - 1) / 20) * 20 + 1
    for slot, button in ipairs(self.chapterButtons) do
        local number = first + slot - 1
        local chapter = self.house.chapters[number]
        button.chapterIndex = number
        button:SetHidden(not chapter)
        if chapter then button.label:SetText(Localized(chapter, "title")) end
        button:SetSelected(number == self.index)
        button.focus:SetHidden(number ~= self.tocIndex)
    end
    if not self.toc:IsHidden() then
        self.previous:SetAvailable(first > 1)
        self.next:SetAvailable(first + 20 <= #self.house.chapters)
        self.counter:SetText(string.format(Locale:Get("contentsPage"), first, math.min(first + 19, #self.house.chapters), #self.house.chapters))
    end
end

function Reader:OnKeyDown(key)
    if not self.toc:IsHidden() then
        if key == KEY_ESCAPE then self:ShowContents(false)
        elseif key == KEY_ENTER then self:ShowChapter(self.tocIndex)
        elseif key == KEY_PAGEUP or key == KEY_PAGEDOWN then
            self:FocusChapter(self.tocIndex + (key == KEY_PAGEUP and -20 or 20))
        elseif key == KEY_UPARROW or key == KEY_DOWNARROW then
            self:FocusChapter(self.tocIndex + (key == KEY_UPARROW and -2 or 2))
        elseif key == KEY_LEFTARROW or key == KEY_RIGHTARROW then
            self:FocusChapter(self.tocIndex + (key == KEY_LEFTARROW and -1 or 1))
        else return end
    elseif key == KEY_ESCAPE then self:Close()
    elseif key == KEY_LEFTARROW or key == KEY_RIGHTARROW then self:Step(key == KEY_LEFTARROW and -1 or 1)
    elseif key == KEY_PAGEUP or key == KEY_PAGEDOWN then self:ScrollTo(self.offset + (key == KEY_PAGEUP and -456 or 456))
    elseif key == KEY_UPARROW or key == KEY_DOWNARROW then self:ScrollTo(self.offset + (key == KEY_UPARROW and -56 or 56))
    else return end
    return true
end

function Reader:Step(amount)
    if self.house and not self.toc:IsHidden() then self:FocusChapter(self.tocIndex + amount * 20); return end
    if self.house and self.house.chapters[self.index + amount] then
        self:ShowChapter(self.index + amount)
    end
end

function Reader:ShowChapter(index)
    local chapters = self.house.chapters
    index = math.max(1, math.min(index, #chapters))
    if self.chapter and self.index == index then
        self:ShowContents(false)
        return
    end
    if self.chapter then self:SavePosition() end
    local chapter = chapters[index]
    self.index, self.chapter, self.items, self.textBlocks = index, chapter, {}, {}
    self.layoutPending = false
    local saved = self.positions[self.house.id]
    self.offset = saved and saved[index] or 0

    local theme = chapter.theme or self.house.storyTheme
    local palette = THEMES[theme] or THEMES.night
    local housePalette = Theme.ForHouse(self.house)
    if theme == "paper" then
        palette = { surface = palette.surface, ink = palette.ink, well = palette.well,
            accent = Theme.Readable(housePalette.accent, palette.surface), rail = palette.rail }
    else
        palette = housePalette
    end
    for _, button in ipairs({self.tocButton, self.close, self.previous, self.next}) do button:SetPalette(housePalette) end
    for _, button in ipairs(self.chapterButtons) do button:SetPalette(housePalette) end
    self.palette = palette
    self.backdrop:SetCenterColor(unpack(palette.surface))
    self.topRule:SetCenterColor(unpack(palette.rail))
    self.footerRule:SetCenterColor(unpack(palette.rail))
    self.rail:SetCenterColor(unpack(palette.rail))
    self.material:SetTexture((theme == "paper" and Theme.storyPaper or Theme.storyNight).path)
    if self.material.SetDesaturation then self.material:SetDesaturation(theme == "paper" and 0 or 1) end
    self.material:SetColor(1, 1, 1, theme == "paper" and .52 or .14)
    self.houseTitle:SetText(Localized(self.house, "title"))
    self.houseTitle:SetColor(unpack(palette.ink))
    self.title:SetColor(unpack(palette.accent))
    self.counter:SetColor(unpack(palette.ink))
    self.hint:SetColor(unpack(palette.accent))
    self.hint:SetText(Locale:Get("readerKeys"))
    self.counter:SetText(string.format(Locale:Get("chapterNumber"), index, #chapters))
    self.close.label:SetText(Locale:Get("backToHouse"))
    self.previous.label:SetText(Locale:Get("previous"))
    self.next.label:SetText(Locale:Get("next"))
    self.previous:SetAvailable(index > 1)
    self.next:SetAvailable(index < #chapters)

    local text = Localized(chapter, "text"):gsub("\r", "")
    for paragraph in (text .. "\n\n"):gmatch("(.-)\n%s*\n") do
        if paragraph:find("%S") then
            local number = #self.textBlocks + 1
            local label = self.paragraphs[number] or Label(self.canvas, 0, 0, 0, 0, "$(MEDIUM_FONT)|21")
            self.paragraphs[number] = label
            local block = { label = label, text = paragraph }
            self.textBlocks[number] = block
            self.items[#self.items + 1] = block
        end
    end
    for slot = #self.textBlocks + 1, #self.paragraphs do self.paragraphs[slot]:SetHidden(true) end
    local indices = chapter.photoIndices or { chapter.photoIndex }
    local count, paragraphs = 0, #self.textBlocks
    for slot, photoIndex in ipairs(indices) do
        local photo = self.house.storyPhotos[photoIndex]
        if photo then
            count = count + 1
            local figure = self:Figure(count)
            Theme.LoadPhoto(figure.image, nil)
            figure.photo, figure.state = photo, nil
            local after = tonumber(chapter.photoAfter and chapter.photoAfter[slot])
                or math.ceil(slot * paragraphs / #indices)
            if slot == 1 and not chapter.photoAfter then after = math.min(1, paragraphs) end
            after = math.max(0, math.min(paragraphs, math.floor(after)))
            figure.after = after
            self.items[#self.items + 1] = figure
        end
    end
    for slot = count + 1, #self.figures do
        local figure = self.figures[slot]
        figure.photo, figure.state = nil, nil
        Theme.LoadPhoto(figure.image, nil)
        figure.frame:SetHidden(true)
        figure.status:SetHidden(true)
    end
    for _, button in ipairs(self.chapterButtons) do
        if not button.focus then button.focus = Theme.FocusOutline(button, 504, 35) end
    end
    self.tocIndex = index
    self:RenderContents()
    self:ShowContents(false)
end
