local Browser = {}
Browser.__index = Browser
ESOHousing.Browser = Browser

local UI = WINDOW_MANAGER
local Theme = ESOHousing.Theme
local Locale = ESOHousing.Locale
local Control, Place, Position = Theme.Control, Theme.Place, Theme.Position
local function T(key) return Locale:Get(key) end
local function HouseTitle(house)
    return Locale.language == "ru" and house.titleRu or house.title
end

local function BuilderName(builder)
    return Locale.language == "ru" and builder.nameRu or builder.name
end

local WIDTH, HEIGHT = 1120, 718
local PAGE_SIZE = 7
local DETAIL_THUMBS = 6
local DESCRIPTION_HEIGHT = 189
local HOUSE_FACTS = { "property", "server", "style", "size" }
local SERVERS = { "", "PC-EU", "PC-NA" }
local SERVER_BUTTON_WIDTHS = { 112, 65, 65 }
local COLOR = {
    window = { 10/255, 11/255, 16/255, 0.99 },
    line = { 0.20, 0.21, 0.25, 1 },
    text = { 237/255, 238/255, 242/255, 1 },
    soft = { 170/255, 176/255, 189/255, 1 },
    accent = { 224/255, 166/255, 78/255, 1 },
}

local function Surface(parent, x, y, width, height, fill, edge)
    local control = Control(parent, CT_BACKDROP, x, y, width, height)
    control:SetDrawLayer(DL_BACKGROUND)
    control:SetCenterColor(unpack(fill))
    control:SetEdgeColor(0, 0, 0, 0)
    if edge then
        control:SetEdgeTexture("", 1, 1, 0, 0)
        control:SetEdgeColor(unpack(edge))
    end
    return control
end

local function Label(parent, x, y, width, height, font, color, alignment)
    local label = Control(parent, CT_LABEL, x, y, width, height)
    label:SetDrawLayer(DL_TEXT)
    label:SetFont(font)
    label:SetColor(unpack(color))
    label:SetHorizontalAlignment(alignment or TEXT_ALIGN_LEFT)
    label:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    label:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
    label:SetMaxLineCount(1)
    label:SetMouseEnabled(false)
    return label
end

local function TextBlock(parent, x, y, width, height)
    local label = Label(parent, x, y, width, height, "ZoFontGame", COLOR.soft)
    label:SetWrapMode(TEXT_WRAP_MODE_TRUNCATE)
    label:SetMaxLineCount(1000)
    label:SetVerticalAlignment(TEXT_ALIGN_TOP)
    return label
end

local function Button(parent, x, y, width, height, title, onClick, appearance, icon)
    return Theme.CreateButton(parent, x, y, width, height, onClick, {
        caption = title,
        family = appearance,
        icon = icon and Theme.icon[icon],
    })
end

local function SetTexture(control, path, bottom)
    if type(path) == "string" and path:lower():match("%.dds$") and not path:find(":", 1, true) then
        control:SetTexture(path)
        control:SetTextureCoords(0, 1, 0, bottom or 1)
        control:SetHidden(false)
        return true
    end
    control:SetHidden(true)
    return false
end

local function Photo(parent, x, y, width, height)
    local texture = Control(parent, CT_TEXTURE, x, y, width, height)
    texture:SetDrawLayer(DL_CONTROLS)
    texture:SetDrawLevel(0)
    texture:SetMouseEnabled(false)
    texture:SetAddressMode(TEX_MODE_CLAMP)
    return texture
end

local function NewView()
    return { query = "", serverIndex = 1, alphabetical = false, page = 1 }
end

function Browser:FitToScreen()
    local width, height = GuiRoot:GetDimensions()
    self.window:SetScale(math.min(1, math.max(1, width - 32) / WIDTH, math.max(1, height - 126) / HEIGHT))
    self.reader:SetCompact(self.window:GetScale() < .9)
    self.gallery:SetCompact(self.window:GetScale() < .9)
end

function Browser:New(catalog, settings)
    settings = settings or {}
    local browser = setmetatable({
        catalog = catalog,
        settings = settings,
        view = "gallery",
        views = { house = NewView(), builders = NewView() },
        portfolioTabs = {},
        houseTab = "photos",
    }, self)
    if type(settings.favorites) ~= "table" then settings.favorites = {} end
    if type(settings.recent) ~= "table" then settings.recent = {} end
    if type(settings.builderQuery) == "string" then
        browser.views.builders.query = settings.builderQuery
    end
    browser:BuildWindow()
    browser:FitToScreen()
    browser:Activate("gallery")
    return browser
end

function Browser:LoseFocus()
    self.search:LoseFocus()
    self.gallery:LoseFocus()
    self.viewer:Close()
    self.reader:Close()
end

function Browser:OnKeyDown(key, search)
    local focus = UI:GetFocusControl()
    if focus and focus ~= self.window then return end
    if self.reader.house then return self.reader:OnKeyDown(key) end
    if self.viewer.house then
        if key == KEY_LEFTARROW or key == KEY_RIGHTARROW then
            self.viewer:Step(key == KEY_LEFTARROW and -1 or 1)
            return true
        elseif key == KEY_ESCAPE then
            self.viewer:Close()
            return true
        end
        return
    end
    if search then
        if self.view == "gallery" then
            self.gallery:FocusSearch()
        else
            self.search:TakeFocus()
        end
        return true
    end
    if key == KEY_F then
        if self.view == "gallery" and self.gallery.openField then return end
        local house = self.view == "gallery" and self.gallery:FocusedHouse()
            or ((self.view == "house" or self.view == "portfolio") and not self.houseDetail:IsHidden() and self.houseDetail.house)
        if house then self:ToggleFavorite(house) end
        return true
    end
    if self.view == "gallery" then
        local handled = self.gallery:OnKeyDown(key)
        if not handled and key == KEY_ESCAPE then ESOHousing:Close(); return true end
        return handled
    end
    if key == KEY_ESCAPE then
        if self.view == "house" or self.view == "portfolio" then
            self:Activate(self.view == "house" and "gallery" or self.portfolioOrigin)
        else
            ESOHousing:Close()
        end
    elseif key == KEY_PAGEUP or key == KEY_PAGEDOWN then
        local detail = self.houseDetail
        if self.view ~= "builders" and not detail:IsHidden() and detail.tab == "about" then
            detail.descriptionBar:SetValue(math.max(0, math.min(detail.descriptionMaximum,
                detail.descriptionBar:GetValue() + (key == KEY_PAGEUP and -160 or 160))))
        else
            self:TurnPage(key == KEY_PAGEUP and -1 or 1)
        end
    elseif key == KEY_TAB and self.view ~= "builders" then
        self:SelectHouseTab(self.houseDetail.tab == "photos" and "about" or "photos")
    elseif key == KEY_R and self.view ~= "builders" and not self.houseDetail:IsHidden() then
        self.reader:Open(self.houseDetail.house)
    elseif (key == KEY_LEFTARROW or key == KEY_RIGHTARROW) and self.view ~= "builders" then
        self:SelectHouseTab("photos")
        self:RenderHousePhotos(self.houseDetail.photoIndex + (key == KEY_LEFTARROW and -1 or 1))
    elseif key == KEY_UPARROW or key == KEY_DOWNARROW then
        local index = self.selectedIndex + (key == KEY_UPARROW and -1 or 1)
        local entry = self.entries[index]
        if entry then
            self.views[self.view].selected = entry.id
            self:Refresh()
        end
    elseif key == KEY_ENTER then
        if self.view == "builders" and self.builderDetail.currentBuilder and self.entries[self.selectedIndex] then
            self:OpenPortfolio(self.builderDetail.currentBuilder)
        elseif self.view ~= "builders" and self.houseDetail.house and self.entries[self.selectedIndex] then
            self.viewer:Open(self.houseDetail.house, self.houseDetail.photoIndex, function(index) self:RenderHousePhotos(index) end)
        end
    else
        return
    end
    return true
end

function Browser:Activate(view)
    self:LoseFocus()
    self.view = view
    if view ~= "gallery" then
        self.syncingSearch = true
        self.search:SetDefaultText(T(view == "builders" and "searchBuilders" or "searchBuilds"))
        self.search:SetText(self.views[view].query)
        self.syncingSearch = false
    end
    self:Refresh()
end

function Browser:SetCatalog(catalog)
    self.viewer:Close()
    self.reader:Close()
    self.catalog = catalog
    if self.view == "portfolio" and not catalog.builderById[self.portfolioId] then
        local origin = self.portfolioOrigin
        local houseMissing = origin == "house" and not catalog.houseById[self.views.house.selected]
        self:Activate(houseMissing and "gallery" or origin)
        return
    end
    if self.view == "house" and not catalog.houseById[self.views.house.selected] then
        self:Activate("gallery")
        return
    end
    self:Refresh()
end

function Browser:RememberHouse(id)
    local recent = self.settings.recent
    for index, saved in ipairs(recent) do
        if saved == id then
            table.remove(recent, index)
            break
        end
    end
    table.insert(recent, 1, id)
    recent[31] = nil
end

function Browser:OpenGalleryHouse(houseId)
    if not self.catalog.houseById[houseId] then
        return
    end
    local state = NewView()
    state.selected = houseId
    self.views.house = state
    self:Activate("house")
end

function Browser:OpenPortfolio(builder, houseId)
    if not self.portfolioTabs[builder.id] then
        self.portfolioTabs[builder.id] = self.view == "house" and self.houseTab or "photos"
    end
    self.portfolioId = builder.id
    self.portfolioOrigin = self.view
    self.views.portfolio = NewView()
    self.views.portfolio.selected = houseId
    self:Activate("portfolio")
end

function Browser:ResetPage()
    local state = self.views[self.view]
    state.page = 1
    state.selected = nil
    self:Refresh()
end

function Browser:TurnPage(direction)
    if (direction < 0 and not self.previous.available) or (direction > 0 and not self.next.available) then return end
    local state = self.views[self.view]
    state.page = state.page + direction
    state.selected = nil
    self:Refresh()
end

function Browser:ResetFilters()
    local state = self.views[self.view]
    state.query = ""
    state.serverIndex = 1
    state.alphabetical = false
    state.page = 1
    state.selected = nil
    self:Activate(self.view)
end

function Browser:BuildWindow()
    local window = UI:CreateTopLevelWindow("ESOHousingBrowserWindow")
    window:SetDimensions(WIDTH, HEIGHT)
    window:SetAnchor(CENTER, GuiRoot, CENTER, 0, 22)
    window:SetMouseEnabled(true)
    window:SetDrawTier(DT_HIGH)
    window:SetHidden(true)
    self.window = window
    window = Control(window, CT_CONTROL, 0, 0, WIDTH, HEIGHT)
    Surface(window, 0, 0, WIDTH, HEIGHT, COLOR.window, COLOR.line)
    Theme.Draw(window, 0, 0, WIDTH, HEIGHT, Theme.window, DL_BACKGROUND, 1)
    Theme.Draw(window, 26, 0, 1068, 80, Theme.header, DL_BACKGROUND, 2)
    Theme.Corners(window, 0, 0, WIDTH, HEIGHT, 20, Theme.windowCorners, DL_BACKGROUND, 2)
    Theme.Draw(window, 26, 26, 32, 32, Theme.crest, DL_CONTROLS, 1)

    local wordmark = Label(window, 68, 19, 266, 47, Theme.titleFont, COLOR.text)
    wordmark:SetText("ESO Housing")
    self.galleryTab = Button(window, 380, 23, 128, 36, "", function()
        self:Activate("gallery")
    end, "tab", "gallery")
    self.buildersTab = Button(window, 516, 23, 220, 36, "", function()
        self:Activate("builders")
    end, "tab", "builders")
    self.languageToggle = Button(window, 877, 23, 96, 36, "", function()
        Locale:Switch()
        self:Activate(self.view)
    end)
    self.close = Button(window, 983, 23, 111, 36, "", function()
        ESOHousing:Close()
    end, "secondary", "close")
    Theme.Slice(window, 26, 75, 1068, 12, Theme.divider.window, 16, nil, false, DL_BACKGROUND, 2)

    self.gallery = ESOHousing.Gallery:New(window, function(houseId)
        self:OpenGalleryHouse(houseId)
    end, self.settings, function(house) self:ToggleFavorite(house) end)
    local inspector = Control(window, CT_CONTROL, 0, 0, WIDTH, HEIGHT)
    self.inspector = inspector
    self:BuildList(inspector)
    local detail = Control(inspector, CT_CONTROL, 448, 100, 646, 566)
    self.detailSurface = Theme.Slice(detail, 0, 0, 646, 566, Theme.section.gallery, 16, 16, false, DL_BACKGROUND, 2)
    self:BuildHouseDetail(detail)
    self:BuildBuilderDetail(detail)
    self:BuildEmptyState(detail)

    Theme.Slice(window, 26, 676, 1068, 12, Theme.divider.window, 16, nil, false, DL_BACKGROUND, 2)
    self.notice = Label(window, 26, 684, 342, 27, "ZoFontGameSmall", COLOR.soft)
    self.release = Button(window, 374, 683, 156, 28, "", function()
        self.showRelease = not self.showRelease
        self:RenderCatalogStatus()
    end)
    self.keyboardHint = Label(window, 544, 684, 550, 27, "ZoFontGameSmall", COLOR.soft, TEXT_ALIGN_RIGHT)
    self.viewer = ESOHousing.PhotoViewer:New(self.window, window)
    self.reader = ESOHousing.StoryReader:New(self.window, window)
end

function Browser:BuildList(window)
    local list = Control(window, CT_CONTROL, 26, 100, 400, 566)
    Theme.Slice(list, 0, 135, 400, 360, Theme.section.list, 16, 16, false, DL_BACKGROUND, 2)
    self.listTitle = Label(list, 0, 0, 400, 38, Theme.headingFont, COLOR.text)
    self.portfolioAvatar = Theme.Portrait(list, 150, 6, 26)
    self.back = Button(list, 0, 1, 144, 33, "Back", function()
        self:Activate(self.view == "house" and "gallery" or self.portfolioOrigin)
    end)

    local searchFrame = Theme.Slice(list, 0, 50, 400, 37, Theme.search.idle, 12, nil, false, DL_BACKGROUND, 3)
    local searchIcon = Theme.Draw(searchFrame, 9, 8, 20, 20, Theme.icon.search, DL_CONTROLS, 1)
    searchIcon:SetColor(unpack(COLOR.soft))
    self.search = Place(UI:CreateControlFromVirtual(nil, searchFrame, "ZO_DefaultEdit"), searchFrame, 34, 3, 250, 31)
    self.search:SetDrawLayer(DL_TEXT)
    self.search:SetFont("ZoFontGame")
    self.search:SetColor(unpack(COLOR.text))
    self.search:SetMaxInputChars(96)
    self.search:SetHandler("OnFocusGained", function()
        searchFrame:SetSprite(Theme.search.focused)
    end)
    self.search:SetHandler("OnFocusLost", function()
        searchFrame:SetSprite(Theme.search.idle)
    end)
    self.search:SetHandler("OnEscape", function(control) control:LoseFocus() end)
    self.search:SetHandler("OnEnter", function(control) control:LoseFocus() end)
    self.search:SetHandler("OnTextChanged", function(control)
        if not self.syncingSearch then
            self.views[self.view].query = control:GetText()
            if self.view == "builders" then
                self.settings.builderQuery = control:GetText()
            end
            self:ResetPage()
        end
    end)
    self.clear = Button(list, 288, 53, 108, 31, "", function()
        self.search:SetText("")
    end, "secondary", "clear")

    self.serverButtons = {}
    local x = 0
    for index, server in ipairs(SERVERS) do
        local width = SERVER_BUTTON_WIDTHS[index]
        self.serverButtons[index] = Button(list, x, 96, width, 32, server, function()
            self.views[self.view].serverIndex = index
            self:ResetPage()
        end, "filter")
        x = x + width + 5
    end
    self.sort = Button(list, 267, 96, 133, 32, "Gallery order", function()
        local state = self.views[self.view]
        state.alphabetical = not state.alphabetical
        self:ResetPage()
    end, "filter")
    self.directoryOrder = Label(list, 0, 96, 400, 32, "ZoFontGameSmall", COLOR.soft)

    self.rows = {}
    local function OnListWheel(_, delta)
        if delta > 0 and self.previous.available then
            self:TurnPage(-1)
        elseif delta < 0 and self.next.available then
            self:TurnPage(1)
        end
    end
    for index = 1, PAGE_SIZE do
        local row = Button(list, 0, 141 + (index - 1) * 51, 400, 47, "", function(control)
            self.views[self.view].selected = control.entry.id
            self:Refresh()
        end, "result")
        row.thumbnail = Photo(row, 6, 4, 69, 39)
        row.thumbnailMount = Theme.Mount(row, 6, 4, 69, 39, 2, Theme.mount.result)
        row.title = Label(row, 12, 3, 282, 23, "ZoFontGameBold", COLOR.text)
        row.caption = Label(row, 12, 24, 282, 20, "ZoFontGameSmall", COLOR.soft)
        row.right = Label(row, 294, 6, 93, 35, "ZoFontGameSmall", COLOR.accent, TEXT_ALIGN_RIGHT)
        row.focus = Theme.FocusOutline(row, 400, 47)
        row:SetHandler("OnMouseWheel", OnListWheel)
        self.rows[index] = row
    end

    self.previous = Button(list, 0, 517, 108, 35, "", function() self:TurnPage(-1) end, "secondary", "previous")
    self.next = Button(list, 306, 517, 94, 35, "", function() self:TurnPage(1) end, "secondary", "next")
    self.pageLabel = Label(list, 112, 517, 190, 35, "ZoFontGameSmall", COLOR.soft, TEXT_ALIGN_CENTER)
    list:SetMouseEnabled(true)
    list:SetHandler("OnMouseWheel", OnListWheel)
end

function Browser:BuildHouseDetail(parent)
    local detail = Control(parent, CT_CONTROL, 0, 0, 646, 566)
    detail.wash = Theme.Block(detail, 2, 2, 642, 562, DL_BACKGROUND, 3)
    detail.themeRule = Theme.Block(detail, 24, 3, 598, 1, DL_CONTROLS, 2)
    detail.tab = "photos"
    self.houseDetail = detail
    detail.title = Label(detail, 24, 8, 548, 62, "$(BOLD_FONT)|26", COLOR.text)
    detail.title:SetMaxLineCount(2)
    detail.favorite = Theme.Bookmark(detail, 584, 18, 38, function()
        self:ToggleFavorite(detail.house)
    end)
    detail.avatar = Theme.Portrait(detail, 24, 75, 24)
    detail.builder = Label(detail, 56, 75, 360, 24, "ZoFontGame", COLOR.accent)
    detail.server = Label(detail, 430, 75, 192, 24, "ZoFontGameSmall", COLOR.soft, TEXT_ALIGN_RIGHT)
    detail.photosTab = Button(detail, 24, 108, 116, 33, "", function() self:SelectHouseTab("photos") end, "tab")
    detail.aboutTab = Button(detail, 148, 108, 128, 33, "", function() self:SelectHouseTab("about") end, "tab")
    detail.story = Button(detail, 284, 108, 160, 33, "", function() self.reader:Open(detail.house) end, "tab")

    local media = Control(detail, CT_CONTROL, 0, 145, 646, 345)
    detail.media = media
    detail.mediaWell = Theme.Slice(media, 12, 0, 622, 316, Theme.section.recessed, 16, 16, false, DL_BACKGROUND, 3)
    local cover = Control(media, CT_BUTTON, 94, 2, 458, 258)
    cover:SetHandler("OnMouseUp", function(_, mouseButton, upInside)
        if upInside and mouseButton == MOUSE_BUTTON_INDEX_LEFT then
            self.viewer:Open(detail.house, detail.photoIndex, function(index) self:RenderHousePhotos(index) end)
        end
    end)
    detail.cover = cover
    detail.image = Photo(cover, 0, 0, 458, 258)
    detail.fallback = Control(cover, CT_CONTROL, 0, 0, 458, 258)
    Theme.Draw(detail.fallback, 0, 0, 458, 258, Theme.emptyHouse, DL_CONTROLS, 0)
    detail.placeholder = Label(detail.fallback, 12, 0, 434, 258, "ZoFontGame", COLOR.soft, TEXT_ALIGN_CENTER)
    detail.placeholder:SetMaxLineCount(3)
    Theme.Mount(cover, 0, 0, 458, 258, 4, Theme.mount.house)
    detail.openPhotos = Button(cover, 286, 214, 160, 32, "", function()
        self.viewer:Open(detail.house, detail.photoIndex, function(index) self:RenderHousePhotos(index) end)
    end, "secondary")
    detail.strip = Control(media, CT_CONTROL, 24, 268, 598, 47)
    detail.thumbs = {}
    detail.photoPrevious = Theme.CreateButton(detail.strip, 0, 7, 36, 33, function()
        self:RenderHousePhotos(detail.photoIndex - 1)
    end, { family = "secondary", icon = Theme.icon.previous })
    detail.photoNext = Theme.CreateButton(detail.strip, 562, 7, 36, 33, function()
        self:RenderHousePhotos(detail.photoIndex + 1)
    end, { family = "secondary", icon = Theme.icon.next })
    for slot = 1, DETAIL_THUMBS do
        local button = Theme.CreateButton(detail.strip, 43 + (slot - 1) * 86, 0, 82, 47, function(control)
            self:RenderHousePhotos(control.index)
        end, { family = "result" })
        button.photo = Photo(button, 4, 3, 74, 41)
        button.marker = Surface(button, 4, 41, 74, 3, COLOR.accent)
        button.marker:SetDrawLayer(DL_CONTROLS)
        button.marker:SetDrawLevel(2)
        detail.thumbs[slot] = button
    end
    detail.metadata = Theme.Slice(media, 24, 321, 598, 24, Theme.metadata, 16, nil, false, DL_BACKGROUND, 3)
    detail.meta = Label(media, 34, 322, 576, 22, "ZoFontGameSmall", COLOR.soft)
    detail.photoCount = Label(detail, 450, 112, 172, 25, "ZoFontGameSmall", COLOR.accent, TEXT_ALIGN_RIGHT)
    local about = Control(detail, CT_CONTROL, 24, 145, 598, 345)
    detail.about = about
    detail.factsWell = Theme.Slice(about, 0, 0, 598, 105, Theme.section.recessed, 16, 16, false, DL_BACKGROUND, 3)
    detail.facts = {}
    for index, key in ipairs(HOUSE_FACTS) do
        local x, y = 14 + (index - 1) % 2 * 296, 5 + math.floor((index - 1) / 2) * 49
        detail.facts[key] = {
            title = Label(about, x, y, 268, 19, "ZoFontGameSmall", COLOR.soft),
            value = Label(about, x, y + 19, 268, 25, "ZoFontGameBold", COLOR.text),
        }
    end
    detail.descriptionHeading = Label(about, 0, 117, 580, 30, Theme.headingFont, COLOR.text)
    detail.description = Control(about, CT_SCROLL, 0, 152, 580, DESCRIPTION_HEIGHT)
    detail.description:SetMouseEnabled(true)
    detail.summary = TextBlock(detail.description, 0, 0, 564, DESCRIPTION_HEIGHT)
    detail.descriptionBar = Control(about, CT_SLIDER, 586, 152, 12, DESCRIPTION_HEIGHT)
    detail.descriptionBar:SetOrientation(ORIENTATION_VERTICAL)
    detail.descriptionBar:SetMouseEnabled(true)
    detail.descriptionBar:SetAllowDraggingFromThumb(true)
    detail.descriptionBar:SetValueStep(1)
    detail.descriptionBar:SetThumbTexture("EsoUI/Art/Miscellaneous/scrollbox_elevator.dds",
        "EsoUI/Art/Miscellaneous/scrollbox_elevator_disabled.dds", nil, 9, 19)
    detail.descriptionBar:SetHandler("OnValueChanged", function(_, value)
        detail.description:SetVerticalScroll(value)
    end)
    detail.description:SetHandler("OnMouseWheel", function(_, delta)
        local bar = detail.descriptionBar
        bar:SetValue(math.min(detail.descriptionMaximum, math.max(0, bar:GetValue() - 21 * delta)))
    end)
    detail.visitStatus = Label(detail, 24, 493, 598, 22, "ZoFontGameSmall", COLOR.soft)
    Theme.Slice(detail, 24, 515, 596, 5, Theme.divider.gallery, 16, nil, false, DL_BACKGROUND, 3)
    detail.actions = Control(detail, CT_CONTROL, 24, 523, 598, 36)
    detail.visit = Button(detail.actions, 0, 0, 166, 36, "", function()
        self:VisitHouse(detail.house)
    end, "primary")
    detail.website = Button(detail.actions, 176, 0, 181, 36, "", function()
        if detail.webPath then
            RequestOpenUnsafeURL("https://esohousing.com" .. detail.webPath)
        end
    end, "secondary", "website")
    detail.portfolio = Button(detail.actions, 368, 0, 214, 36, "", function()
        local house = detail.house
        self:OpenPortfolio(house.builder, house.id)
    end, "secondary")
end

function Browser:SelectHouseTab(tab)
    local detail = self.houseDetail
    if not detail.house or detail:IsHidden() then return end
    local about = tab == "about"
    detail.tab = tab
    if self.view == "portfolio" then self.portfolioTabs[self.portfolioId] = tab else self.houseTab = tab end
    detail.about:SetHidden(not about)
    detail.media:SetHidden(about)
    detail.aboutTab:SetSelected(about)
    detail.photosTab:SetSelected(not about)
    if about then
        detail.summary:SetHeight(0)
        local textHeight = math.max(DESCRIPTION_HEIGHT, detail.summary:GetTextHeight())
        detail.summary:SetHeight(textHeight)
        detail.descriptionMaximum = textHeight - DESCRIPTION_HEIGHT
        detail.descriptionBar:SetMinMax(0, math.max(1, detail.descriptionMaximum))
        detail.descriptionBar:SetHidden(detail.descriptionMaximum == 0)
        detail.descriptionBar:SetValue(0)
        detail.description:SetVerticalScroll(0)
    end
end

local function VisitStatus(house)
    if not house or type(house.visitOwner) ~= "string" or #house.visitOwner > 65
        or not house.visitOwner:match("^@[%w_.%-]+$") or type(house.visitHouseId) ~= "number"
        or house.visitHouseId < 1 or house.visitHouseId > 999999 or house.visitHouseId % 1 ~= 0
        or (house.server ~= "PC-EU" and house.server ~= "PC-NA") then
        return T("visitMissing")
    end
    local world = (GetWorldName() or ""):lower()
    local server = world:match("^eu") and "PC-EU" or (world:match("^na") and "PC-NA")
    if server ~= house.server then return string.format(T("visitWorld"), house.server) end
end

function Browser:VisitHouse(house)
    if VisitStatus(house) then return end
    if house.visitOwner:lower() == GetDisplayName():lower() then
        RequestJumpToHouse(house.visitHouseId, false)
    else
        JumpToSpecificHouse(house.visitOwner, house.visitHouseId)
    end
end

function Browser:BuildBuilderDetail(parent)
    local detail = Control(parent, CT_CONTROL, 0, 0, 646, 566)
    self.builderDetail = detail
    detail.title = Label(detail, 25, 19, 508, 62, Theme.titleFont, COLOR.text)
    detail.handle = Label(detail, 26, 80, 508, 29, "ZoFontGame", COLOR.accent)
    detail.portrait = Theme.Portrait(detail, 550, 22, 70)
    Theme.Mount(detail, 550, 22, 70, 70, 3, Theme.mount.portrait)
    Theme.Slice(detail, 26, 117, 594, 12, Theme.divider.portfolio, 16, nil, false, DL_BACKGROUND, 3)
    detail.servers = Label(detail, 26, 132, 594, 24, "ZoFontGameSmall", COLOR.accent)
    detail.bio = TextBlock(detail, 26, 164, 594, 82)
    detail.builds = Control(detail, CT_CONTROL, 26, 163, 594, 312)
    detail.buildCount = Label(detail.builds, 0, 0, 594, 36, Theme.headingFont, COLOR.text)
    detail.projects = {}
    for index = 1, 3 do
        local project = Button(detail.builds, 0, 48 + (index - 1) * 49, 594, 43, "", function(control)
            self:OpenPortfolio(detail.currentBuilder, control.house.id)
        end, "project")
        project.label:SetHorizontalAlignment(TEXT_ALIGN_LEFT)
        Place(project.label, project, 12, 0, 570, 43)
        project.thumbnail = Photo(project, 5, 4, 62, 35)
        project.thumbnailMount = Theme.Mount(project, 5, 4, 62, 35, 2, Theme.mount.project)
        detail.projects[index] = project
    end
    detail.viewPortfolio = Button(detail.builds, 0, 209, 207, 38, "", function()
        self:OpenPortfolio(detail.currentBuilder)
    end, "primary")
end

function Browser:RenderFavorite()
    if self.houseDetail.house then
        self.houseDetail.favorite:SetSaved(self.settings.favorites[self.houseDetail.house.id] == true)
    end
end

function Browser:ToggleFavorite(house)
    if not house then return end
    self.settings.favorites[house.id] = not self.settings.favorites[house.id] or nil
    self:RenderFavorite()
    if self.view == "gallery" then self.gallery:RenderGrid() end
end

function Browser:BuildEmptyState(parent)
    local empty = Control(parent, CT_CONTROL, 0, 0, 646, 566)
    self.empty = empty
    empty.title = Label(empty, 24, 179, 598, 45, Theme.titleFont, COLOR.text, TEXT_ALIGN_CENTER)
    empty.hint = Label(empty, 24, 234, 598, 28, "ZoFontGame", COLOR.soft, TEXT_ALIGN_CENTER)
    empty.reset = Button(empty, 223, 279, 200, 36, "", function() self:ResetFilters() end)
end

function Browser:RenderHousePhotos(index)
    local detail = self.houseDetail
    if not detail.house or detail:IsHidden() then return end
    local photos = detail.house.photos
    detail.photoIndex = math.max(1, math.min(#photos, index))
    local page = math.floor((detail.photoIndex - 1) / DETAIL_THUMBS)
    local photo = photos[detail.photoIndex]
    detail.strip:SetHidden(#photos == 0)
    detail.photoPrevious:SetAvailable(detail.photoIndex > 1)
    detail.photoNext:SetAvailable(detail.photoIndex < #photos)
    detail.photoCount:SetText(photo and string.format(T("photoNumber"), detail.photoIndex, #photos) or "")
    detail.openPhotos.label:SetText(T("enlargePhoto"))
    detail.openPhotos:SetHidden(not photo)
    detail.placeholder:SetText(T(photo and "photoLoading" or "noPhoto"))
    detail.fallback:SetHidden(false)
    detail.cover:SetMouseEnabled(photo ~= nil)
    if photo then detail.image:SetTextureCoords(0, 1, 0, photo.bottom) end
    Theme.LoadPhoto(detail.image, photo, function(loaded)
        detail.placeholder:SetText(T("photoUnavailable"))
        detail.fallback:SetHidden(loaded)
        detail.cover:SetMouseEnabled(loaded)
        detail.openPhotos:SetHidden(not loaded)
    end)
    for slot, button in ipairs(detail.thumbs) do
        local index = page * DETAIL_THUMBS + slot
        local photo = photos[index]
        button.index = index
        button:SetHidden(not photo)
        if photo then
            button:SetSelected(index == detail.photoIndex)
            button.marker:SetHidden(index ~= detail.photoIndex)
            SetTexture(button.photo, photo.texture, photo.bottom)
        end
    end
end

function Browser:RenderHouse(house)
    local detail = self.houseDetail
    local photoIndex = detail.house == house and detail.photoIndex or 1
    detail.house = house
    local palette = Theme.ForHouse(house)
    detail.wash:SetCenterColor(unpack(palette.surface))
    detail.themeRule:SetCenterColor(unpack(palette.accent))
    detail.builder:SetColor(unpack(palette.accent))
    detail.photoCount:SetColor(unpack(palette.accent))
    detail.meta:SetColor(unpack(palette.soft))
    detail.summary:SetColor(unpack(palette.soft))
    detail.title:SetColor(unpack(palette.ink))
    for _, section in ipairs({detail.mediaWell, detail.factsWell, detail.metadata}) do
        section:SetDesaturation(1)
        section:SetColor(unpack(palette.soft))
        section:SetAlpha(.24)
    end
    for _, button in ipairs({detail.photosTab, detail.aboutTab, detail.story, detail.visit,
        detail.website, detail.portfolio, detail.photoPrevious, detail.photoNext, detail.openPhotos}) do
        button:SetPalette(palette)
    end
    for _, button in ipairs(detail.thumbs) do
        button:SetPalette(palette)
        button.marker:SetCenterColor(unpack(palette.accent))
    end
    if self.lastHouseId ~= house.id then
        self.lastHouseId = house.id
        self:RememberHouse(house.id)
    end
    self:RenderFavorite()
    detail.title:SetText(HouseTitle(house))
    detail.builder:SetText(house.builder and BuilderName(house.builder) or "")
    local hasStory = #house.chapters > 0
    detail.story:SetHidden(not hasStory)
    detail.story.label:SetText(T("readStory"))
    detail.server:SetText(house.server or "")
    detail.avatar:SetHidden(not house.builder)
    detail.avatar:SetPortrait(house.builder and house.builder.portraitTexture, house.builder and house.builder.name)
    detail.photosTab.label:SetText(T("photoTab"))
    detail.aboutTab.label:SetText(T("aboutHouse"))
    detail.descriptionHeading:SetText(T("description"))
    local meta = {}
    for _, key in ipairs(HOUSE_FACTS) do
        local value = key == "property" and self.catalog:PropertyName(house) or house[key]
        local localized = value and value ~= "" and Locale:Term(value) or nil
        detail.facts[key].title:SetText(T(key))
        detail.facts[key].value:SetText(localized or "—")
        detail.facts[key].title:SetColor(unpack(palette.soft))
        detail.facts[key].value:SetColor(unpack(palette.ink))
        if localized then meta[#meta + 1] = localized end
    end
    detail.meta:SetText(table.concat(meta, "  ·  "))
    local description = Locale.language == "ru" and house.summaryRu or house.summary
    if not description or description == "" then description = house.summary end
    description = Locale:Content(description)
    detail.summary:SetText(description ~= "" and description or T("noDescription"))
    self:RenderHousePhotos(photoIndex)
    self:SelectHouseTab((self.view == "portfolio" and (self.portfolioTabs[self.portfolioId] or "photos")) or self.houseTab)

    local visitStatus = VisitStatus(house)
    detail.visit.label:SetText(T("visit"))
    detail.visit:SetAvailable(not visitStatus)
    detail.visitStatus:SetText(visitStatus or "")

    detail.webPath = nil
    if house.portfolioPage == "bastion" or house.portfolioPage == "abagarlas" or house.portfolioPage == "creature" then
        detail.webPath = "/" .. house.portfolioPage
    elseif type(house.webSlug) == "string" and house.webSlug:match("^[a-z0-9_%-]+$") then
        detail.webPath = "/house/" .. house.webSlug
    elseif type(house.submissionId) == "number" and house.submissionId > 0 and house.submissionId % 1 == 0 then
        detail.webPath = "/community?action=view&id=" .. house.submissionId
    end
    local hasPortfolio = house.builder and self.view ~= "portfolio"
    detail.website.label:SetText(T("website"))
    detail.portfolio.label:SetText(T("portfolio"))
    detail.website:SetHidden(not detail.webPath)
    detail.portfolio:SetHidden(not hasPortfolio)
    Position(detail.portfolio, detail.actions, detail.webPath and 368 or 176, 0)
end

function Browser:RenderBuilder(builder)
    local detail = self.builderDetail
    detail.currentBuilder = builder
    detail.title:SetText(BuilderName(builder))
    detail.handle:SetText(builder.handle or "")
    detail.portrait:SetPortrait(builder.portraitTexture, builder.name)

    local bio = Locale.language == "ru" and builder.bioRu or builder.bio
    local hasBio = bio and bio ~= ""
    detail.bio:SetText(Locale:Content(bio))
    detail.bio:SetHidden(not hasBio)
    local counts = {}
    for server, count in pairs(builder.serverCounts) do
        counts[#counts + 1] = server .. "  " .. count
    end
    table.sort(counts)
    detail.servers:SetText(table.concat(counts, "   ·   "))
    Position(detail.builds, detail, 26, hasBio and 249 or 163)
    detail.buildCount:SetText(Locale:BuildCount(#builder.houses))
    for index, project in ipairs(detail.projects) do
        local house = builder.houses[index]
        project.house = house
        project:SetHidden(not house)
        if house then
            project.label:SetText(HouseTitle(house))
            local hasImage = SetTexture(project.thumbnail, house.previewTexture, house.previewBottom)
            project.thumbnailMount:SetHidden(not hasImage)
            local x = hasImage and 79 or 12
            Place(project.label, project, x, 0, 582 - x, 43)
        end
    end
    Position(detail.viewPortfolio, detail.builds, 0, 58 + math.min(#builder.houses, #detail.projects) * 49)
    detail.viewPortfolio.label:SetText(T("openPortfolio"))
    detail.viewPortfolio:SetHidden(#builder.houses == 0)
end

function Browser:RenderList(entries, first, selected, builderList)
    for index, row in ipairs(self.rows) do
        local entry = entries[first + index - 1]
        row.entry = entry
        row:SetHidden(not entry)
        if entry then
            row.title:SetText(builderList and BuilderName(entry) or HouseTitle(entry))
            local caption
            local preview = builderList and entry.houses[1] or (not builderList and entry)
            local hasImage = SetTexture(row.thumbnail, preview and preview.previewTexture, preview and preview.previewBottom)
            row.thumbnailMount:SetHidden(not hasImage)
            if builderList then
                caption = entry.handle or ""
                row.right:SetText(Locale:BuildCount(#entry.houses))
            else
                caption = entry.builder and entry.builder.name or ""
                if entry.style and entry.style ~= "" then
                    local style = Locale:Term(entry.style)
                    caption = caption ~= "" and caption .. "  /  " .. style or style
                end
                row.right:SetText(entry.server or "")
            end
            row.caption:SetText(caption)
            local x = hasImage and 87 or 12
            Place(row.title, row, x, caption == "" and 12 or 3, 284 - x, 23)
            Place(row.caption, row, x, 24, 284 - x, 20)
            row:SetSelected(entry == selected)
            row.focus:SetHidden(entry ~= selected)
        end
    end
end

function Browser:RenderCatalogStatus()
    local notice = self.catalog.notice == "Sample catalog" and T("sample") or self.catalog.notice
    if self.catalog.date then
        notice = self.catalog.revision and string.format(T("catalogStatus"), self.catalog.date, self.catalog.revision)
            or string.format(T("updatedDate"), self.catalog.date)
    end
    self.notice:SetText(notice or "")
    self.release:SetSelected(self.showRelease)
    self.release.label:SetText(T("releaseChanges"))
    self.keyboardHint:SetText(T(self.showRelease and "releaseNote" or "browseKeys"))
end

function Browser:Refresh()
    local galleryVisible = self.view == "gallery"
    local houseVisible = self.view == "house"
    local gallerySection = galleryVisible or houseVisible
    self.galleryTab:SetSelected(gallerySection)
    self.buildersTab:SetSelected(not gallerySection)
    self.galleryTab.label:SetText(T("gallery"))
    self.buildersTab.label:SetText(T("builders"))
    self.languageToggle.label:SetText(T("language"))
    self.close.label:SetText(T("close"))
    self:RenderCatalogStatus()

    self.gallery:SetHidden(not galleryVisible)
    self.inspector:SetHidden(galleryVisible)
    if galleryVisible then
        self.gallery:Refresh(self.catalog)
        return
    end

    local state = self.views[self.view]
    local builderList = self.view == "builders"
    local portfolio = self.view == "portfolio"
    local server = state.serverIndex > 1 and SERVERS[state.serverIndex] or nil
    local builder = portfolio and self.catalog.builderById[self.portfolioId] or nil
    local entries
    if builderList then
        entries = self.catalog:FindBuilders(state.query)
    else
        entries = self.catalog:FindHouses(state.query, server, state.alphabetical, builder)
    end

    local lastPage = math.max(1, math.ceil(#entries / PAGE_SIZE))
    state.page = math.max(1, math.min(lastPage, state.page))
    local selected
    if state.selected then
        for index, entry in ipairs(entries) do
            if entry.id == state.selected then
                selected = entry
                state.page = math.ceil(index / PAGE_SIZE)
                break
            end
        end
    end
    local first = (state.page - 1) * PAGE_SIZE + 1
    selected = selected or entries[first]
    state.selected = selected and selected.id or nil
    self.entries = entries
    self.selectedIndex = first
    for index = first, math.min(first + PAGE_SIZE - 1, #entries) do
        if entries[index] == selected then
            self.selectedIndex = index
            break
        end
    end

    self.detailSurface:SetSprite(houseVisible and Theme.section.gallery or Theme.section.portfolio)
    local hasBack = houseVisible or portfolio
    self.back:SetHidden(not hasBack)
    if hasBack then
        local caption = houseVisible and "backGallery" or (self.portfolioOrigin == "house" and "backToBuild" or "backBuilders")
        self.back.label:SetText(T(caption))
    end
    local titleX = portfolio and 183 or (hasBack and 157 or 0)
    Position(self.listTitle, self.listTitle:GetParent(), titleX, 0)
    self.listTitle:SetWidth(400 - titleX)
    self.portfolioAvatar:SetHidden(not portfolio)
    if portfolio then self.portfolioAvatar:SetPortrait(builder.portraitTexture, builder.name) end
    self.listTitle:SetText(portfolio and builder.name or T(builderList and "directory" or "buildDetails"))
    self.clear:SetHidden(state.query == "")
    self.clear.label:SetText(T("clear"))
    self.directoryOrder:SetHidden(not builderList)
    self.directoryOrder:SetText(T("nameOrder"))
    self.sort:SetHidden(builderList)
    self.sort.label:SetText(T(state.alphabetical and "titleOrder" or "galleryOrder"))
    self.serverButtons[1].label:SetText(T("allServers"))
    for index, button in ipairs(self.serverButtons) do
        button:SetHidden(builderList)
        button:SetSelected(index == state.serverIndex)
    end

    self:RenderList(entries, first, selected, builderList)
    self.previous:SetAvailable(state.page > 1)
    self.next:SetAvailable(state.page < lastPage)
    self.previous.label:SetText(T("previous"))
    self.next.label:SetText(T("next"))
    self.pageLabel:SetText(#entries > 0 and string.format(T("page"), first, math.min(first + PAGE_SIZE - 1, #entries), #entries) or T("zero"))

    self.houseDetail:SetHidden(not selected or builderList)
    self.builderDetail:SetHidden(not selected or not builderList)
    self.empty:SetHidden(selected ~= nil)
    if not selected then
        local filtered = state.query ~= "" or server ~= nil
        self.empty.title:SetText(T(builderList and "noBuilders" or "noBuilds"))
        self.empty.hint:SetText(filtered and T("filterHint") or "")
        self.empty.reset:SetHidden(not filtered)
        self.empty.reset.label:SetText(T("reset"))
    elseif builderList then
        self:RenderBuilder(selected)
    else
        self:RenderHouse(selected)
    end
end

