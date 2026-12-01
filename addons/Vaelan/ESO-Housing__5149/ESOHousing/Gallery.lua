local Gallery = {}
Gallery.__index = Gallery
ESOHousing.Gallery = Gallery

local UI = WINDOW_MANAGER
local Theme = ESOHousing.Theme
local Locale = ESOHousing.Locale
local Control, Place, Position = Theme.Control, Theme.Place, Theme.Position

local WIDTH, HEIGHT = 1068, 566
local VIEWPORT_WIDTH = 1052
local MARGIN, CONTENT_WIDTH = 18, 1016
local FEATURED_HEIGHT = 440
local FEATURED_WIDTH, FEATURED_IMAGE_HEIGHT, FEATURED_CARD_HEIGHT = 480, 256, 340
local FEATURED_DOTS_Y = 402
local CARD_WIDTH, CARD_HEIGHT, CARD_GAP = 328, 410, 16
local CARD_PHOTO_HEIGHT = 258
local GRID_CARD_TOP = 126
local MODES = { all = true, featured = true, trending = true, favorites = true, recent = true }
local FILTER_FIELDS = { "server", "size", "style", "sort" }
local PAGE_SIZE, FEATURED_LIMIT = 6, 8
local MENU_WIDTH, MENU_ROW, MENU_MAX_ROWS = 250, 30, 8

local COLOR = {
    sheet = { 0.043, 0.052, 0.072, 1 },
    inset = { 0.051, 0.059, 0.082, 1 },
    edge = { 0.22, 0.23, 0.28, 1 },
    warmEdge = { 0.77, 0.59, 0.35, 1 },
    ink = { 0.929, 0.933, 0.949, 1 },
    soft = { 0.68, 0.70, 0.75, 1 },
    gold = { 0.878, 0.651, 0.306, 1 },
    rail = { 0.20, 0.21, 0.25, 0.8 },
    caption = { 0.038, 0.045, 0.062, 0.96 },
}

local function Text(key)
    return Locale:Get(key)
end

local function EffectivelyHidden(control)
    while control do
        if control:IsHidden() then return true end
        control = control:GetParent()
    end
    return false
end

local function HouseTitle(house)
    return Locale.language == "ru" and house.titleRu or house.title
end

local function Box(parent, x, y, width, height, color, layer, level)
    local box = Control(parent, CT_BACKDROP, x, y, width, height)
    box:SetCenterColor(unpack(color))
    box:SetEdgeColor(0, 0, 0, 0)
    box:SetDrawLayer(layer or DL_BACKGROUND)
    box:SetDrawLevel(level or 0)
    box:SetMouseEnabled(false)
    return box
end

local function Label(parent, x, y, width, height, font, color, alignment)
    local label = Control(parent, CT_LABEL, x, y, width, height)
    label:SetFont(font)
    label:SetColor(unpack(color))
    label:SetHorizontalAlignment(alignment or TEXT_ALIGN_LEFT)
    label:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    label:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
    label:SetMaxLineCount(1)
    label:SetDrawLayer(DL_TEXT)
    label:SetMouseEnabled(false)
    return label
end

local function HandleLeftClick(control, onClick)
    control:SetMouseEnabled(true)
    control:SetHandler("OnMouseUp", function(button, mouseButton, upInside)
        if upInside and mouseButton == MOUSE_BUTTON_INDEX_LEFT then
            onClick(button)
        end
    end)
end

local function Button(parent, x, y, width, height, family, onClick, icon)
    return Theme.CreateButton(parent, x, y, width, height, onClick, {
        caption = not icon and "" or nil,
        family = family,
        icon = icon,
        compact = family == "tab",
    })
end

local function Photo(parent, x, y, width, height, level)
    local photo = Control(parent, CT_TEXTURE, x, y, width, height)
    photo:SetDrawLayer(DL_CONTROLS)
    photo:SetDrawLevel(level or 0)
    photo:SetMouseEnabled(false)
    photo:SetAddressMode(TEX_MODE_CLAMP)
    return photo
end

local function PreviewPath(house)
    local path = house and (house.previewDetailTexture or house.previewTexture)
    if type(path) == "string" and path:lower():match("%.dds$") and not path:find(":", 1, true) then
        return path
    end
end

local function SetPhoto(photo, house, aspect, shade, onReady)
    local path = PreviewPath(house)
    local bottom = path and (tonumber(house.previewBottom) or 1) or Theme.emptyHouse.v[2]
    bottom = math.max(0.01, math.min(bottom, 1))
    local visibleX = math.min(1, aspect / (16 / 9))
    local visibleY = math.min(1, (16 / 9) / aspect)
    local ox, oy = (1 - visibleX) / 2, (1 - visibleY) * bottom / 2
    photo:SetTextureCoords(ox, 1 - ox, oy, bottom - oy)
    photo:SetColor(shade or 1, shade or 1, shade or 1, 1)
    Theme.LoadPhoto(photo, path and { texture = house.previewTexture, detailTexture = house.previewDetailTexture }, function(loaded)
        if not loaded then
            photo:SetTexture(Theme.emptyHouse.path)
            photo:SetHidden(false)
            photo:SetTextureCoords(ox, 1 - ox, oy, Theme.emptyHouse.v[2] - oy)
        end
        if onReady then onReady(loaded) end
    end)
    if not path then
        photo:SetTexture(Theme.emptyHouse.path)
        photo:SetHidden(false)
    end
    return path ~= nil
end

local function JoinMetadata(list)
    local terms = {}
    for _, value in ipairs(list) do
        if value ~= "" then
            terms[#terms + 1] = value
        end
    end
    return table.concat(terms, "  ·  ")
end

local function LocalTerm(value)
    return value and Locale:Term(value) or ""
end

local function DefaultFilters()
    return { mode = "all", server = "", size = "", style = "", sort = "default", signature = false, stories = false, propertyId = 0 }
end

function Gallery:New(parent, onOpenHouse, settings, onFavorite)
    settings = settings or {}
    local saved = type(settings.gallery) == "table" and settings.gallery or {}
    local filters = DefaultFilters()
    for name, default in pairs(filters) do
        if type(saved[name]) == type(default) then filters[name] = saved[name] end
    end
    if not MODES[filters.mode] then filters.mode = "all" end
    local gallery = setmetatable({
        onOpenHouse = onOpenHouse, onFavorite = onFavorite,
        settings = settings, filters = filters,
        cards = {}, featured = {}, results = {}, query = type(saved.query) == "string" and saved.query or "",
        scrollOffset = 0, canvasHeight = HEIGHT, featuredIndex = 1, page = 1,
    }, self)

    gallery.root = Control(parent, CT_CONTROL, 26, 100, WIDTH, HEIGHT)
    gallery.scroll = Control(gallery.root, CT_SCROLL, 0, 0, VIEWPORT_WIDTH, HEIGHT)
    gallery.scroll:SetMouseEnabled(true)
    gallery.wheel = function(_, delta)
        gallery:ScrollTo(gallery.scrollOffset - 78 * delta)
    end
    gallery.scroll:SetHandler("OnMouseWheel", gallery.wheel)
    gallery.canvas = Control(gallery.scroll, CT_CONTROL, 0, 0, VIEWPORT_WIDTH, HEIGHT)
    gallery:BuildFeatured()
    gallery:BuildGrid()
    gallery:BuildScrollbar()
    gallery:BuildFilterMenu()
    gallery.propertyHeader = Control(gallery.canvas, CT_CONTROL, MARGIN, 0, CONTENT_WIDTH, 92)
    gallery.propertyTitle = Label(gallery.propertyHeader, 0, 0, 794, 38, Theme.titleFont, COLOR.ink)
    gallery.propertyAuthors = Label(gallery.propertyHeader, 0, 40, CONTENT_WIDTH, 44, "ZoFontGame", COLOR.soft)
    gallery.propertyAuthors:SetMaxLineCount(2)
    gallery.propertyExit = Button(gallery.propertyHeader, 824, 4, 192, 34, "secondary", function()
        gallery.filters.propertyId = 0
        gallery:SaveFilters()
        gallery:Refresh(gallery.catalog)
        gallery:ScrollTo(gallery.browseY)
    end)
    gallery.propertyHeader:SetHidden(true)
    table.insert(gallery.keyboardControls, 1, gallery.propertyExit)
    return gallery
end

function Gallery:OpenProperty(propertyId)
    self.filters, self.query, self.page = DefaultFilters(), "", 1
    self.filtersExpanded = false
    self.filters.propertyId = propertyId
    self.focusedResult, self.selectedId = nil, nil
    self.search:SetText("")
    self:SaveFilters()
    self:Refresh(self.catalog)
    self:ScrollTo(0)
end

function Gallery:SaveFilters()
    local data = { query = self.query }
    for name, value in pairs(self.filters) do data[name] = value end
    self.settings.gallery = data
end

function Gallery:ResetFilters()
    local propertyId = self.filters.propertyId
    self.filters = DefaultFilters()
    self.filters.propertyId = propertyId or 0
    self.filtersExpanded = false
    self.page, self.focusedResult, self.query = 1, nil, ""
    self.selectedId = nil
    self:CloseFilter()
    self.search:SetText("")
    self:SaveFilters()
    self:Refresh(self.catalog)
end

function Gallery:SelectCollection(value)
    self.filters.mode, self.filters.stories, self.filters.signature = "all", false, false
    if value == "stories" then self.filters.stories = true
    elseif value == "signature" then self.filters.signature = true
    elseif MODES[value] then self.filters.mode = value end
    self:ApplyFilter("mode", self.filters.mode)
end

function Gallery:FilterValue(field)
    if field ~= "collection" then return self.filters[field] end
    if self.filters.mode ~= "all" then return self.filters.mode end
    if self.filters.signature then return "signature" end
    return self.filters.stories and "stories" or "all"
end

function Gallery:SetFiltersExpanded(expanded)
    self:CloseFilter()
    self:ClearControlFocus()
    self.filtersExpanded = expanded == true
    self:RenderGrid()
    self:ScrollTo(self.browseY)
end

function Gallery:FocusSearch()
    self:CloseFilter()
    self:ClearControlFocus()
    self:ScrollTo(self.browseY)
    self.search:TakeFocus()
end

function Gallery:SetCompact(compact)
    if self.compact == compact then return end
    self.compact = compact
    self.columns, self.cardScale = compact and 2 or 3, compact and 1.25 or 1
    if self.catalog then self:RenderGrid() end
end

function Gallery:FocusedHouse()
    return self.results[self.focusedResult or (self.page - 1) * PAGE_SIZE + 1]
end

function Gallery:ClearControlFocus()
    self.focusedControl = nil
    for _, control in ipairs(self.keyboardControls or {}) do
        if control.keyboardFocus then control.keyboardFocus:SetHidden(true) end
    end
end

function Gallery:FocusNextControl()
    local start = self.focusedControl or 0
    self:ClearControlFocus()
    for step = 1, #self.keyboardControls do
        local index = (start + step - 1) % #self.keyboardControls + 1
        local control = self.keyboardControls[index]
        if not control:IsHidden() and control.available then
            self.focusedControl = index
            control.keyboardFocus = control.keyboardFocus or Theme.FocusOutline(control, control:GetDimensions())
            control.keyboardFocus:SetHidden(false)
            self:ScrollTo(self.browseY)
            for _, card in ipairs(self.cards) do card.keyboardFocus:SetHidden(true) end
            return
        end
    end
end

function Gallery:OnKeyDown(key)
    local focused = self.focusedControl and self.keyboardControls[self.focusedControl]
    if focused and focused.carouselControl and (key == KEY_LEFTARROW or key == KEY_RIGHTARROW) then
        self:StepFeatured(key == KEY_LEFTARROW and -1 or 1)
        return true
    end
    if self.openField and key == KEY_ESCAPE then
        self:CloseFilter()
        return true
    elseif self.openField and key == KEY_TAB then
        self:CloseFilter()
        self:FocusNextControl()
        return true
    elseif self.openField then
        local entries = self.filterOptions[self.openField]
        if key == KEY_UPARROW or key == KEY_DOWNARROW then
            self.optionIndex = math.max(1, math.min(#entries, self.optionIndex + (key == KEY_UPARROW and -1 or 1)))
            self.optionStart = math.max(1, math.min(self.optionStart, self.optionIndex))
            self.optionStart = math.max(self.optionStart, self.optionIndex - MENU_MAX_ROWS + 1)
            self:RenderFilterMenu()
        elseif key == KEY_ENTER then
            self:ApplyFilter(self.openField, entries[self.optionIndex].value)
        else return end
        return true
    end
    local columns = self.columns or 3
    local delta = ({ [KEY_LEFTARROW] = -1, [KEY_RIGHTARROW] = 1, [KEY_UPARROW] = -columns, [KEY_DOWNARROW] = columns })[key]
    if key == KEY_TAB then
        self:FocusNextControl()
        return true
    elseif key == KEY_ENTER and self.focusedControl then
        local control = self.keyboardControls[self.focusedControl]
        local activate = control:GetHandler("OnClicked")
        if activate and control.available then activate(control, MOUSE_BUTTON_INDEX_LEFT) end
        return true
    elseif key == KEY_PAGEUP or key == KEY_PAGEDOWN then
        self:ClearControlFocus()
        self:ChangePage(key == KEY_PAGEUP and -1 or 1)
        return true
    elseif key == KEY_ENTER then
        self:OpenHouse(self.results[self.focusedResult or (self.page - 1) * PAGE_SIZE + 1])
        return true
    elseif not delta or #self.results == 0 then
        return
    end
    self:ClearControlFocus()
    local index = self.focusedResult and self.focusedResult + delta or (self.page - 1) * PAGE_SIZE + 1
    self.focusedResult = math.max(1, math.min(#self.results, index))
    self.page = math.ceil(self.focusedResult / PAGE_SIZE)
    self:RenderGrid()
    local row = math.floor(((self.focusedResult - 1) % PAGE_SIZE) / columns)
    self:ScrollTo(self.browseY + (self.cardTop or GRID_CARD_TOP) - 12 + row * (CARD_HEIGHT * (self.cardScale or 1) + CARD_GAP))
    return true
end

function Gallery:AddWheel(control)
    control:SetHandler("OnMouseWheel", self.wheel)
end

function Gallery:BuildScrollbar()
    Box(self.root, 1058, 5, 4, HEIGHT - 10, COLOR.rail)
    local slider = Control(self.root, CT_SLIDER, 1053, 5, 14, HEIGHT - 10)
    slider:SetOrientation(ORIENTATION_VERTICAL)
    slider:SetMinMax(0, 1)
    slider:SetValueStep(1)
    slider:SetValue(0)
    slider:SetMouseEnabled(true)
    slider:SetAllowDraggingFromThumb(true)
    slider:SetThumbTexture("EsoUI/Art/Miscellaneous/scrollbox_elevator.dds",
        "EsoUI/Art/Miscellaneous/scrollbox_elevator_disabled.dds", nil, 10, 50)
    self.slider = slider
    self:AddWheel(slider)
    slider:SetHandler("OnValueChanged", function(_, value)
        if not self.settingScroll then
            self:ScrollTo(value, true)
        end
    end)
end

function Gallery:ScrollTo(offset, fromSlider)
    local maximum = math.max(0, self.canvasHeight - HEIGHT)
    self.scrollOffset = math.floor(math.max(0, math.min(offset, maximum)) + 0.5)
    self.scroll:SetVerticalScroll(self.scrollOffset)
    if not fromSlider then
        self.settingScroll = true
        self.slider:SetValue(self.scrollOffset)
        self.settingScroll = false
    end
end

function Gallery:SetCanvasHeight(height)
    self.canvasHeight = math.max(height, HEIGHT)
    self.canvas:SetHeight(self.canvasHeight)
    self.settingScroll = true
    self.slider:SetMinMax(0, math.max(1, self.canvasHeight - HEIGHT))
    self.settingScroll = false
    self.slider:SetHidden(self.canvasHeight <= HEIGHT)
    self:ScrollTo(self.scrollOffset)
end

function Gallery:SetHidden(hidden)
    if hidden then
        self:LoseFocus()
    end
    self.root:SetHidden(hidden)
end

function Gallery:LoseFocus()
    self.search:LoseFocus()
    self:CloseFilter()
    self:ClearControlFocus()
end

function Gallery:OpenHouse(house)
    if house then
        self.selectedId = house.id
        self.returnToSelection = true
        self:LoseFocus()
        self.onOpenHouse(house.id, self.results)
    end
end

function Gallery:BuildFeatured()
    local section=Control(self.canvas,CT_CONTROL,0,0,VIEWPORT_WIDTH,FEATURED_HEIGHT)
    self.featuredSection=section
    self.featuredTitle=Label(section,MARGIN,3,690,38,Theme.titleFont,COLOR.ink)
    self.featuredCards={}
    for index=1,FEATURED_LIMIT do
        local card=Control(section,CT_BUTTON,(VIEWPORT_WIDTH-FEATURED_WIDTH)/2,48,FEATURED_WIDTH,FEATURED_CARD_HEIGHT)
        card.back=Box(card,0,0,FEATURED_WIDTH,FEATURED_CARD_HEIGHT,COLOR.edge,DL_CONTROLS,1)
        card.surface=Box(card,1,1,FEATURED_WIDTH-2,FEATURED_CARD_HEIGHT-2,COLOR.sheet,DL_CONTROLS,2)
        card.photo=Photo(card,1,1,FEATURED_WIDTH-2,FEATURED_IMAGE_HEIGHT,3)
        card.photoFallback=Label(card,12,108,FEATURED_WIDTH-24,30,"ZoFontGameSmall",COLOR.soft,TEXT_ALIGN_CENTER)
        card.title=Label(card,16,261,FEATURED_WIDTH-32,50,"$(BOLD_FONT)|20|soft-shadow-thin",COLOR.ink)
        card.title:SetMaxLineCount(2)
        card.meta=Label(card,16,314,344,20,"ZoFontGameSmall",COLOR.soft)
        HandleLeftClick(card,function()
            if not card.house then return end
            if index==self.featuredIndex then self:OpenHouse(card.house) else self:ShowFeatured(index,true) end
        end)
        self:AddWheel(card)
        card:SetHidden(true)
        self.featuredCards[index]=card
    end
    self.featuredOpen=Button(section,656,358,96,26,"primary",function()
        self:OpenHouse(self.featured[self.featuredIndex])
    end)
    self.featuredOpen:SetDrawLayer(DL_CONTROLS)
    self.featuredOpen:SetDrawLevel(200)
    self.featuredOpen.paletteFill:SetDrawLayer(DL_CONTROLS)
    self.featuredOpen.paletteFill:SetDrawLevel(201)
    self.featuredOpen.face:SetDrawLayer(DL_CONTROLS)
    self.featuredOpen.face:SetDrawLevel(202)
    self.featuredOpen.label:SetDrawLayer(DL_CONTROLS)
    self.featuredOpen.label:SetDrawLevel(203)
    self.featuredPrev=Button(section,954,7,36,34,"secondary",function()self:StepFeatured(-1)end,Theme.icon.previous)
    self.featuredNext=Button(section,998,7,36,34,"secondary",function()self:StepFeatured(1)end,Theme.icon.next)
    self.featuredPause=Button(section,908,398,126,32,"secondary",function()
        self.settings.carouselPaused=not self.settings.carouselPaused
        self.carouselClock=0
        if self.settings.carouselPaused then self:LayoutFeatured(1);self.carouselAnimation=nil end
        self:UpdateCarouselPause()
    end)
    self.featuredLikes=Label(section,MARGIN,398,280,32,"ZoFontGameSmall",COLOR.soft)
    for _,control in ipairs({self.featuredPrev,self.featuredNext,self.featuredOpen,self.featuredPause}) do
        control.carouselControl=true
        self:AddWheel(control)
    end
    self.featuredDots={}
    for index=1,FEATURED_LIMIT do
        local dot=Control(section,CT_BUTTON,0,FEATURED_DOTS_Y,20,24)
        dot.marker=Box(dot,7,9,6,6,COLOR.soft,DL_CONTROLS,1)
        HandleLeftClick(dot,function()self:ShowFeatured(index,true)end)
        self:AddWheel(dot)
        self.featuredDots[index]=dot
    end
    section:SetMouseEnabled(true)
    self:AddWheel(section)
    section:SetHandler("OnMouseEnter",function()self.carouselHovered=true end)
    section:SetHandler("OnMouseExit",function()self.carouselHovered=false end)
    self.root:SetHandler("OnUpdate",function()
        local now=GetFrameTimeMilliseconds()/1000
        local delta=self.carouselLastTick and math.max(0,math.min(.1,now-self.carouselLastTick)) or 0
        self.carouselLastTick=now
        self:TickFeatured(delta)
    end)
end

function Gallery:FeaturedOffset(index)
    local count=#self.featured
    local offset=index-self.featuredIndex
    if offset>count/2 then offset=offset-count elseif offset < -count/2 then offset=offset+count end
    return offset
end

function Gallery:FeaturedPose(index)
    local offset=self:FeaturedOffset(index)
    local slot=math.max(-2,math.min(2,offset))
    local center=offset==0
    return {x=slot*380,y=center and 0 or 30,width=center and FEATURED_WIDTH or 240,
        height=center and FEATURED_CARD_HEIGHT or 280,photoHeight=center and FEATURED_IMAGE_HEIGHT or 180,
        alpha=center and 1 or (math.abs(offset)==1 and 1 or 0)}
end

function Gallery:LayoutFeatured(progress)
    local animation=self.carouselAnimation
    local eased=1-(1-progress)^3
    for index,card in ipairs(self.featuredCards) do
        local target=self:FeaturedPose(index)
        local from=animation and animation.from[index] or target
        local pose={}
        for key,value in pairs(target) do pose[key]=from[key]+(value-from[key])*eased end
        -- Native 3D UI transforms can clip complete card subtrees. Keep all
        -- cards in ordinary 2D UI space and the selected card fully opaque.
        if index==self.featuredIndex then pose.alpha=1 end
        card.pose=pose
        card:SetHidden(not self.featured[index] or pose.alpha<.003)
        card:SetMouseEnabled(pose.alpha>.1)
        local left=(VIEWPORT_WIDTH-pose.width)/2+pose.x
        Place(card,self.featuredSection,left,48+pose.y,pose.width,pose.height)
        Place(card.back,card,0,0,pose.width,pose.height)
        Place(card.surface,card,1,1,pose.width-2,pose.height-2)
        Place(card.photo,card,1,1,pose.width-2,pose.photoHeight)
        if card.house then
            local bottom=PreviewPath(card.house) and (tonumber(card.house.previewBottom) or 1) or Theme.emptyHouse.v[2]
            bottom=math.max(.01,math.min(bottom,1))
            local aspect=(pose.width-2)/pose.photoHeight
            local visibleX,visibleY=math.min(1,aspect/(16/9)),math.min(1,(16/9)/aspect)
            local ox,oy=(1-visibleX)/2,(1-visibleY)*bottom/2
            card.photo:SetTextureCoords(ox,1-ox,oy,bottom-oy)
        end
        Place(card.photoFallback,card,12,pose.photoHeight/2-15,pose.width-24,30)
        Place(card.title,card,16,pose.photoHeight+6,pose.width-32,50)
        Place(card.meta,card,16,pose.height-26,pose.width-32,20)
        card:SetAlpha(pose.alpha)
        local shade=index==self.featuredIndex and 1 or .84
        card.photo:SetColor(shade,shade,shade,1)
        local level=index==self.featuredIndex and 100 or 10
        card:SetDrawLayer(DL_CONTROLS);card:SetDrawLevel(level)
        for partIndex,part in ipairs({card.back,card.surface,card.photo,card.photoFallback,card.title,card.meta}) do
            part:SetDrawLayer(DL_CONTROLS)
            part:SetDrawLevel(level+partIndex)
        end
        if index==self.featuredIndex then
            Position(self.featuredOpen,self.featuredSection,left+pose.width-110,48+pose.y+pose.height-30)
            card.meta:SetWidth(pose.width-142)
        end
    end
end

function Gallery:UpdateCarouselPause()
    self.featuredPause.label:SetText(Text(self.settings.carouselPaused and "carouselResume" or "carouselPause"))
    self.featuredPause:SetSelected(self.settings.carouselPaused==true)
    self.featuredPause:SetAvailable(#self.featured>1)
end

function Gallery:ShowFeatured(index,animate)
    local count=#self.featured
    if count==0 or not self.featured[index] then return end
    local from={}
    for i,card in ipairs(self.featuredCards) do from[i]=card.pose or self:FeaturedPose(i) end
    local previous=self.featuredIndex
    self.featuredIndex=index
    self.featuredId=self.featured[index].id
    self.carouselClock=0
    if from[index].alpha<.003 then
        local target=self:FeaturedPose(index)
        from[index]={x=from[index].x<0 and -90 or 90,y=0,width=target.width,
            height=target.height,photoHeight=target.photoHeight,alpha=1}
    end
    self.carouselAnimation=animate and previous~=index and not self.settings.carouselPaused and {from=from,time=0} or nil
    for i,card in ipairs(self.featuredCards) do
        local house=self.featured[i]
        card.house=house
        if house then
            local palette=Theme.ForHouse(house)
            card.back:SetCenterColor(unpack(i==index and palette.accent or palette.raised))
            card.surface:SetCenterColor(unpack(palette.surface))
            card.title:SetColor(unpack(palette.ink))
            card.meta:SetColor(unpack(palette.accent))
            card.title:SetText(HouseTitle(house))
            local builder=house.builder and (Locale.language=="ru" and house.builder.nameRu or house.builder.name) or ""
            card.meta:SetText(JoinMetadata({builder,house.server or ""}))
            local visible=math.abs(self:FeaturedOffset(i))<=1 or (from[i] and from[i].alpha>0)
            local photoKey=house.id.."|"..(PreviewPath(house) or "").."|"..tostring(house.previewBottom)
            if visible and card.loadedPhotoKey~=photoKey then
                card.loadedPhotoKey=photoKey
                card.photoFallback:SetText(Text("photoLoading"));card.photoFallback:SetHidden(false)
                local hasPhoto=SetPhoto(card.photo,house,(FEATURED_WIDTH-2)/FEATURED_IMAGE_HEIGHT,nil,function(loaded)
                    card.photoFallback:SetText(Text("photoUnavailable"));card.photoFallback:SetHidden(loaded)
                end)
                if not hasPhoto then card.photoFallback:SetText(Text("noPhoto")) end
            end
        end
    end
    local selected=self.featuredCards[index]
    self.featuredHero,self.featuredCaption,self.featuredMeta=selected,selected.title,selected.meta
    self.featuredOpen:SetPalette(Theme.ForHouse(self.featured[index]))
    self.featuredOpen.label:SetText(Text("carouselOpen"))
    self.featuredTitle:SetText(Text("featuredHeading"))
    self.featuredLikes:SetText(string.format("%d / %d",index,count))
    self.featuredPrev:SetAvailable(count>1);self.featuredNext:SetAvailable(count>1)
    self:UpdateCarouselPause()
    for i,dot in ipairs(self.featuredDots) do
        dot:SetHidden(i>count)
        Position(dot,self.featuredSection,(VIEWPORT_WIDTH-count*20)/2+(i-1)*20,FEATURED_DOTS_Y)
        Place(dot.marker,dot,i==index and 3 or 7,9,i==index and 14 or 6,6)
        dot.marker:SetCenterColor(unpack(i==index and COLOR.gold or COLOR.rail))
    end
    self:LayoutFeatured(self.carouselAnimation and 0 or 1)
end

function Gallery:StepFeatured(direction)
    if #self.featured>1 then self:ShowFeatured(((self.featuredIndex+direction-1)%#self.featured)+1,true) end
end

function Gallery:TickFeatured(elapsed)
    if not self.catalog or #self.featured==0 then return end
    local y=self.featuredY or 0
    if EffectivelyHidden(self.featuredSection) or y>self.scrollOffset+HEIGHT or y+FEATURED_HEIGHT<self.scrollOffset then
        self.carouselClock=0
        if self.carouselAnimation then self:LayoutFeatured(1);self.carouselAnimation=nil end
        return
    end
    if self.carouselAnimation then
        self.carouselAnimation.time=self.carouselAnimation.time+elapsed
        local progress=math.min(1,self.carouselAnimation.time/.35)
        self:LayoutFeatured(progress)
        if progress==1 then self.carouselAnimation=nil end
    end
    local hovered=self.carouselHovered
    if MouseIsOver then hovered=MouseIsOver(self.featuredSection) end
    local focused=WINDOW_MANAGER:GetFocusControl()==self.search
    if #self.featured<2 or self.settings.carouselPaused or hovered or focused or self.focusedControl or self.openField then
        self.carouselClock=0
        return
    end
    self.carouselClock=(self.carouselClock or 0)+elapsed
    if self.carouselClock>=6 then self:StepFeatured(1) end
end

function Gallery:BuildGrid()
    local grid = Control(self.canvas, CT_CONTROL, 0, FEATURED_HEIGHT, VIEWPORT_WIDTH, HEIGHT)
    self.grid = grid
    Theme.Slice(grid, MARGIN, 0, CONTENT_WIDTH, 12, Theme.divider.gallery, 16, nil, false, DL_BACKGROUND, 3)

    self.modeButtons = {}
    local x = MARGIN
    for _, option in ipairs({ { "all", 154 }, { "stories", 190 }, { "favorites", 162 } }) do
        local collection, width = option[1], option[2]
        local control = Button(grid, x, 16, width, 38, "tab", function() self:SelectCollection(collection) end)
        if collection == "stories" then self.storyTab = control else self.modeButtons[collection] = control end
        self:AddWheel(control)
        x = x + width + 8
    end

    local searchFrame = Theme.Slice(grid, MARGIN, 68, 516, 38, Theme.search.idle, 12, nil, false, DL_BACKGROUND, 3)
    Theme.Draw(searchFrame, 10, 9, 20, 20, Theme.icon.search, DL_CONTROLS, 1):SetColor(unpack(COLOR.soft))
    self.search = Place(UI:CreateControlFromVirtual(nil, searchFrame, "ZO_DefaultEdit"), searchFrame, 38, 5, 433, 28)
    self.search:SetDrawLayer(DL_TEXT)
    self.search:SetFont("ZoFontGame")
    self.search:SetColor(unpack(COLOR.ink))
    self.search:SetMaxInputChars(96)
    self.search:SetText(self.query)
    self.search:SetHandler("OnTextChanged", function(control)
        self.query = control:GetText()
        self.page = 1
        self.focusedResult = nil
        self.selectedId = nil
        self:SaveFilters()
        if self.catalog then self:Refresh(self.catalog) end
    end)
    self.search:SetHandler("OnFocusGained", function() searchFrame:SetSprite(Theme.search.focused) end)
    self.search:SetHandler("OnFocusLost", function() searchFrame:SetSprite(Theme.search.idle) end)
    self.search:SetHandler("OnEscape", function(control) control:LoseFocus() end)
    self.search:SetHandler("OnEnter", function(control) control:LoseFocus() end)
    self:AddWheel(self.search)
    self.clearSearch = Button(searchFrame, 480, 5, 28, 28, "secondary", function() self.search:SetText("") end, Theme.icon.clear)
    self:AddWheel(self.clearSearch)

    self.filterButtons = {}
    self.filtersToggle = Button(grid, 546, 68, 166, 38, "filter", function()
        self:SetFiltersExpanded(not self.filtersExpanded)
    end)
    self:AddWheel(self.filtersToggle)
    self.filterPanel = Box(grid, MARGIN, 118, CONTENT_WIDTH, 134, COLOR.inset, DL_BACKGROUND, 2)
    self.filterLabels = {}
    for _, spec in ipairs({
        { "collection", 552, 16, 234 }, { "sort", 724, 68, 310 },
        { "server", 36, 154, 300 }, { "size", 352, 154, 300 }, { "style", 668, 154, 348 },
    }) do
        local field, anchorX, anchorY, width = unpack(spec)
        local control = Button(grid, anchorX, anchorY, width, 38, "filter", function() self:OpenFilter(field) end)
        control.filterX, control.filterY = anchorX, anchorY + 40
        control.label:SetDimensions(width - 36, 38)
        Position(control.label, control, 9, 0)
        control.label:SetHorizontalAlignment(TEXT_ALIGN_LEFT)
        local caret = Photo(control, width - 21, 13, 12, 12, 1)
        caret:SetTexture("EsoUI/Art/Miscellaneous/list_sortdown.dds")
        caret:SetColor(unpack(COLOR.soft))
        self.filterButtons[field] = control
        self:AddWheel(control)
        if field == "server" or field == "size" or field == "style" then
            self.filterLabels[field] = Label(grid, anchorX, 125, width, 24, "ZoFontGameSmall", COLOR.soft)
        end
    end

    self.resultCount = Label(grid, 802, 16, 232, 38, "ZoFontGameSmall", COLOR.soft, TEXT_ALIGN_RIGHT)
    self.activeFilters = Label(grid, MARGIN, 116, 844, 30, "ZoFontGameSmall", COLOR.gold)
    self.storyButton = Button(grid, 36, 204, 242, 32, "filter", function()
        self:ApplyFilter("stories", not self.filters.stories)
    end)
    self:AddWheel(self.storyButton)
    self.clearFilters = Theme.CreateButton(grid, 880, 116, 154, 30, function() self:ResetFilters() end, {
        caption = "", family = "secondary", icon = Theme.icon.clear,
    })
    self:AddWheel(self.clearFilters)
    self.signatureButton = Button(grid, 290, 204, 286, 32, "filter", function()
        self:ApplyFilter("signature", not self.filters.signature)
    end)
    self:AddWheel(self.signatureButton)

    local cardTop = GRID_CARD_TOP
    for index = 1, PAGE_SIZE do
        local col, row = (index - 1) % 3, math.floor((index - 1) / 3)
        local card = Control(grid, CT_BUTTON, MARGIN + col * (CARD_WIDTH + CARD_GAP), cardTop + row * (CARD_HEIGHT + CARD_GAP), CARD_WIDTH, CARD_HEIGHT)
        local back = Box(card, 0, 0, CARD_WIDTH, CARD_HEIGHT, COLOR.sheet, DL_CONTROLS, 0)
        card.back = back
        card.photo = Photo(card, 1, 1, CARD_WIDTH - 2, CARD_PHOTO_HEIGHT, 1)
        card.photoFallback = Label(card, 12, 124, CARD_WIDTH - 24, 29, "ZoFontGameSmall", COLOR.soft, TEXT_ALIGN_CENTER)
        card.sizeBadge = Box(card, 13, 14, 129, 25, { 0.042, 0.052, 0.072, 0.92 }, DL_CONTROLS, 3)
        card.sizeText = Label(card.sizeBadge, 8, 0, 113, 25, "ZoFontGameSmall", COLOR.ink)
        card.captionBacking = Box(card, 1, CARD_PHOTO_HEIGHT + 1, CARD_WIDTH - 2,
            CARD_HEIGHT - CARD_PHOTO_HEIGHT - 2, COLOR.caption, DL_CONTROLS, 2)
        card.title = Label(card, 14, 267, CARD_WIDTH - 28, 54, Theme.headingFont, COLOR.ink)
        card.title:SetMaxLineCount(2)
        card.meta = Label(card, 14, 326, CARD_WIDTH - 28, 20, "ZoFontGameSmall", COLOR.gold)
        card.signature = Label(card, 14, 350, CARD_WIDTH - 28, 20, "ZoFontGameSmall", COLOR.soft)
        Box(card, 14, CARD_HEIGHT - 39, CARD_WIDTH - 28, 1, COLOR.edge, DL_CONTROLS, 3)
        card.avatar = Theme.Portrait(card, 14, CARD_HEIGHT - 33, 22)
        card.author = Label(card, 44, CARD_HEIGHT - 37, CARD_WIDTH - 86, 28, "ZoFontGameBold", COLOR.ink)
        Theme.Draw(card, CARD_WIDTH - 34, CARD_HEIGHT - 32, 20, 20, Theme.icon.next, DL_CONTROLS, 2)
        local border = Theme.Slice(card, 0, 0, CARD_WIDTH, CARD_HEIGHT, Theme.mount.result, 2, 2, true, DL_CONTROLS, 3)
        card.focusBorder = border
        border:SetHidden(true)
        card.keyboardFocus = Theme.FocusOutline(card, CARD_WIDTH, CARD_HEIGHT)
        card.bookmark = Theme.Bookmark(card, CARD_WIDTH - 51, 10, 38, function()
            if card.house and self.onFavorite then self.onFavorite(card.house) end
        end)
        self:AddWheel(card.bookmark)
        HandleLeftClick(card, function(control) self:OpenHouse(control.house) end)
        self:AddWheel(card)
        card:SetHandler("OnMouseEnter", function()
            border:SetHidden(false)
            back:SetCenterColor(unpack(COLOR.warmEdge))
        end)
        card:SetHandler("OnMouseExit", function()
            border:SetHidden(not card.keyboardSelected)
            back:SetCenterColor(unpack(COLOR.sheet))
        end)
        self.cards[index] = card
    end

    self.empty = Control(grid, CT_CONTROL, MARGIN, cardTop, CONTENT_WIDTH, 244)
    self.emptyTitle = Label(self.empty, 0, 42, CONTENT_WIDTH, 41, Theme.titleFont, COLOR.ink, TEXT_ALIGN_CENTER)
    self.emptyHint = Label(self.empty, 0, 95, CONTENT_WIDTH, 27, "ZoFontGame", COLOR.soft, TEXT_ALIGN_CENTER)
    self.reset = Button(self.empty, (CONTENT_WIDTH - 192) / 2, 140, 192, 34, "secondary", function()
        self:ResetFilters()
    end)
    self:AddWheel(self.reset)

    self.pageFooter = Control(grid, CT_CONTROL, MARGIN, 0, CONTENT_WIDTH, 44)
    self.previousPage = Button(self.pageFooter, 0, 4, 126, 32, "secondary", function() self:ChangePage(-1) end)
    self.nextPage = Button(self.pageFooter, CONTENT_WIDTH - 126, 4, 126, 32, "secondary", function() self:ChangePage(1) end)
    self.pageText = Label(self.pageFooter, 141, 4, CONTENT_WIDTH - 282, 32, "ZoFontGameSmall", COLOR.soft, TEXT_ALIGN_CENTER)
    self:AddWheel(self.previousPage)
    self:AddWheel(self.nextPage)
    self.keyboardControls = {
        self.modeButtons.all, self.storyTab, self.modeButtons.favorites, self.filterButtons.collection,
        self.filtersToggle, self.filterButtons.sort, self.filterButtons.server, self.filterButtons.size,
        self.filterButtons.style, self.storyButton, self.signatureButton, self.clearFilters,
        self.featuredPrev, self.featuredNext, self.featuredOpen, self.featuredPause,
    }
end

local function DistinctOptions(houses, field, defaultCaption)
    local options, seen = {}, {}
    for _, house in ipairs(houses) do
        local value = house[field]
        if value and value ~= "" and not seen[value] then
            options[#options + 1] = { value = value, caption = field == "server" and value or LocalTerm(value) }
            seen[value] = true
        end
    end
    table.sort(options, function(a, b)
        return zo_strlower(a.caption) < zo_strlower(b.caption)
    end)
    table.insert(options, 1, { value = "", caption = Text(defaultCaption) })
    return options
end

function Gallery:BuildOptions()
    local houses = self.catalog.houses
    local options = {
        server = DistinctOptions(houses, "server", "allServers"),
        size = DistinctOptions(houses, "size", "anySize"),
        style = DistinctOptions(houses, "style", "anyStyle"),
        sort = {
            { value = "default", caption = Text("galleryOrder") },
            { value = "title", caption = Text("titleOrder") },
        },
    }
    local hasLikes, hasViews, hasComments, hasTrending, hasSignature, hasStories, hasFeatured = false, false, false, false, false, false, false
    for _, house in ipairs(houses) do
        hasLikes = hasLikes or type(house.likeCount) == "number"
        hasViews = hasViews or type(house.viewCount) == "number"
        hasComments = hasComments or type(house.commentCount) == "number"
        hasTrending = hasTrending or (tonumber(house.trendingScore) or 0) > 0
        hasSignature = hasSignature or house.signatureTour
        hasStories = hasStories or #house.chapters > 0
        hasFeatured = hasFeatured or house.featured
    end
    if hasLikes then
        options.sort[#options.sort + 1] = { value = "likeCount", caption = Text("sortMostLiked") }
    end
    if hasViews then
        options.sort[#options.sort + 1] = { value = "viewCount", caption = Text("mostViewed") }
    end
    if hasComments then
        options.sort[#options.sort + 1] = { value = "commentCount", caption = Text("mostDiscussed") }
    end
    options.collection = {{ value = "all", caption = Text("allBuilds") }}
    if hasFeatured then options.collection[#options.collection + 1] = {value = "featured", caption = Text("featuredBuilds")} end
    if hasTrending then options.collection[#options.collection + 1] = {value = "trending", caption = Text("trendingBuilds")} end
    if hasSignature then options.collection[#options.collection + 1] = {value = "signature", caption = Text("signatureTours")} end
    options.collection[#options.collection + 1] = {value = "recent", caption = Text("recent")}
    self.hasStories, self.hasSignature = hasStories, hasSignature
    self.filterOptions = options
    if not hasTrending and self.filters.mode == "trending" then
        self.filters.mode = "all"
    end
    if not hasSignature then
        self.filters.signature = false
    end
    if not hasStories then
        self.filters.stories = false
    end
    self.storyTab:SetAvailable(hasStories)
    for field, entries in pairs(options) do
        if field ~= "collection" then
            local found = false
            for _, entry in ipairs(entries) do found = found or entry.value == self.filters[field] end
            if not found then self.filters[field] = entries[1].value end
        end
    end
end

function Gallery:RenderGrid()
    if not self.catalog then
        return
    end
    local filters, defaults = self.filters, DefaultFilters()
    local matched = self.catalog:FindHouses(self.query, filters.server ~= "" and filters.server or nil, filters.sort == "title")
    local results, order = {}, {}
    local favorites, recent = self.settings.favorites or {}, {}
    for index, id in ipairs(self.settings.recent or {}) do
        if type(id) == "string" then recent[id] = index end
    end
    local ranking = filters.mode == "trending" and "trendingScore"
        or (filters.sort ~= "default" and filters.sort ~= "title" and filters.sort)
    for _, house in ipairs(matched) do
        if (filters.propertyId == 0 or house.propertyId == filters.propertyId)
            and (filters.size == "" or house.size == filters.size)
            and (filters.style == "" or house.style == filters.style)
            and (not filters.signature or house.signatureTour)
            and (not filters.stories or #house.chapters > 0)
            and (filters.mode ~= "featured" or house.featured)
            and (filters.mode ~= "favorites" or favorites[house.id])
            and (filters.mode ~= "recent" or recent[house.id])
            and (filters.mode ~= "trending" or (tonumber(house.trendingScore) or 0) > 0) then
            results[#results + 1] = house
            order[house] = #results
        end
    end
    if ranking then
        table.sort(results, function(a, b)
            local x, y = tonumber(a[ranking]) or 0, tonumber(b[ranking]) or 0
            if x == y then
                return order[a] < order[b]
            end
            return x > y
        end)
    elseif filters.mode == "recent" and filters.sort == "default" then
        table.sort(results, function(a, b) return recent[a.id] < recent[b.id] end)
    end
    self.results = results
    if self.focusedResult and not results[self.focusedResult] then
        self.focusedResult = nil
    end

    self.modeButtons.all.label:SetText(Text("allBuilds"))
    self.storyTab.label:SetText(Text("storyCollection"))
    self.modeButtons.favorites.label:SetText(Text("favorites"))
    for mode, control in pairs(self.modeButtons) do
        control:SetSelected(filters.mode == mode and (mode ~= "all" or (not filters.stories and not filters.signature)))
    end
    self.storyTab:SetSelected(filters.mode == "all" and filters.stories and not filters.signature)
    for field, control in pairs(self.filterButtons) do
        local value = self:FilterValue(field)
        if field == "collection" then control.label:SetText(Text("moreCollections")) end
        for _, option in ipairs(self.filterOptions[field]) do
            if option.value == value then
                if field ~= "collection" or (value ~= "all" and value ~= "favorites") then
                    control.label:SetText(field == "sort" and string.format(Text("sortCaption"), option.caption) or option.caption)
                end
                break
            end
        end
        control:SetSelected(field == "collection" and (value == "featured" or value == "trending" or value == "signature" or value == "recent")
            or (field ~= "collection" and field ~= "sort" and filters[field] ~= ""))
    end
    self.clearSearch:SetHidden(self.query == "")
    self.clearFilters.label:SetText(Text("resetShort"))
    local changed = self.query ~= "" or filters.mode ~= "all" or filters.server ~= ""
        or filters.size ~= "" or filters.style ~= "" or filters.sort ~= "default" or filters.signature or filters.stories
    self.clearFilters:SetAvailable(changed)
    self.clearFilters:SetHidden(not changed)
    self.storyButton.label:SetText(Text("storyFilter"))
    self.storyButton:SetSelected(filters.stories)
    self.signatureButton.label:SetText(Text("signatureTours"))
    self.signatureButton:SetSelected(filters.signature)
    local active, filterCount = {}, 0
    for _, field in ipairs(FILTER_FIELDS) do
        if field ~= "sort" and filters[field] ~= defaults[field] then
            active[#active + 1] = self.filterButtons[field].label:GetText()
            filterCount = filterCount + 1
        end
    end
    if filters.signature then filterCount = filterCount + 1 end
    if filters.stories then filterCount = filterCount + 1 end
    if filters.signature and filters.mode ~= "all" then active[#active + 1] = Text("signatureTours") end
    if filters.stories and (filters.mode ~= "all" or filters.signature) then active[#active + 1] = Text("storyFilter") end
    self.activeFilters:SetText(#active > 0 and table.concat(active, "   ·   ") or "")
    self.filtersToggle.label:SetText(filterCount > 0 and string.format(Text("filtersCount"), filterCount) or Text("filters"))
    self.filtersToggle:SetSelected(self.filtersExpanded == true)
    self.filterPanel:SetHidden(not self.filtersExpanded)
    for field, label in pairs(self.filterLabels) do
        label:SetText(Text(field))
        label:SetHidden(not self.filtersExpanded)
        self.filterButtons[field]:SetHidden(not self.filtersExpanded)
    end
    self.storyButton:SetHidden(not self.filtersExpanded or not self.hasStories)
    self.signatureButton:SetHidden(not self.filtersExpanded or not self.hasSignature)
    local summaryY = self.filtersExpanded and 258 or 116
    Position(self.activeFilters, self.grid, MARGIN, summaryY)
    Position(self.clearFilters, self.grid, 880, summaryY)
    local contentTop = (self.filtersExpanded or changed) and summaryY + 42 or GRID_CARD_TOP
    self.cardTop = contentTop + (#self.featured > 0 and FEATURED_HEIGHT or 0)
    self.featuredY = self.browseY + contentTop
    Position(self.featuredSection, self.canvas, 0, self.featuredY)

    local count, pages = #results, math.max(1, math.ceil(#results / PAGE_SIZE))
    local group = self.catalog.propertyById[filters.propertyId]
    self.resultCount:SetText(string.format(Text("foundOf"), count, group and #group.houses or #self.catalog.houses))
    if self.returnToSelection then
        self.returnToSelection = false
        self.focusedResult = nil
        for index, house in ipairs(results) do
            if house.id == self.selectedId then
                self.focusedResult = index
                self.page = math.ceil(index / PAGE_SIZE)
                break
            end
        end
    end
    self.page = math.min(math.max(1, self.page), pages)
    local first = (self.page - 1) * PAGE_SIZE + 1
    local columns, scale = self.columns or 3, self.cardScale or 1
    local cardWidth, cardHeight = CARD_WIDTH * scale, CARD_HEIGHT * scale
    local gridLeft = math.floor((VIEWPORT_WIDTH - columns * cardWidth - (columns - 1) * CARD_GAP) / 2)
    for index, card in ipairs(self.cards) do
        card:SetScale(scale)
        Position(card, self.grid, gridLeft + ((index - 1) % columns) * (cardWidth + CARD_GAP),
            self.cardTop + math.floor((index - 1) / columns) * (cardHeight + CARD_GAP))
        local house = results[first + index - 1]
        card.house = house
        card.keyboardSelected = self.focusedResult == first + index - 1 or (house and self.selectedId == house.id)
        card.focusBorder:SetHidden(not card.keyboardSelected)
        card.keyboardFocus:SetHidden(not card.keyboardSelected or self.focusedControl ~= nil)
        card:SetHidden(not house)
        if house then
            local palette = Theme.ForHouse(house)
            card.back:SetCenterColor(unpack(palette.surface))
            card.captionBacking:SetCenterColor(unpack(palette.surface))
            card.meta:SetColor(unpack(palette.accent))
            card.signature:SetColor(unpack(palette.soft))
            card.bookmark:SetSaved((self.settings.favorites or {})[house.id] == true)
            card.photoFallback:SetText(Text("photoLoading"))
            card.photoFallback:SetHidden(false)
            local hasPhoto = SetPhoto(card.photo, house, (CARD_WIDTH - 2) / CARD_PHOTO_HEIGHT, nil, function(loaded)
                card.photoFallback:SetText(Text("photoUnavailable"))
                card.photoFallback:SetHidden(loaded)
            end)
            if not hasPhoto then card.photoFallback:SetText(Text("noPhoto")) end
            local size = LocalTerm(house.size)
            card.sizeBadge:SetHidden(size == "")
            card.sizeText:SetText(size)
            card.title:SetText(HouseTitle(house))
            card.meta:SetText(JoinMetadata({ house.server or "", LocalTerm(house.style) }))
            card.signature:SetText(house.signatureTour and Text("signatureTours") or "")
            card.author:SetText(house.builder and
                (Locale.language == "ru" and house.builder.nameRu or house.builder.name) or "")
            card.avatar:SetPortrait(house.builder and house.builder.portraitTexture, house.builder and house.builder.name)
        end
    end

    Position(self.empty, self.grid, MARGIN, self.cardTop)
    self.empty:SetHidden(count > 0)
    self.emptyTitle:SetText(Text("noBuilds"))
    self.emptyHint:SetText(Text(filters.mode == "favorites" and "favoritesEmpty"
        or (filters.mode == "recent" and "recentEmpty" or "filterHint")))
    self.reset.label:SetText(Text("reset"))
    self.pageFooter:SetHidden(pages < 2)
    self.previousPage.label:SetText(Text("previous"))
    self.previousPage:SetAvailable(self.page > 1)
    self.nextPage.label:SetText(Text("next"))
    self.nextPage:SetAvailable(self.page < pages)
    self.pageText:SetText(count > 0 and string.format(Text("page"), first, math.min(first + PAGE_SIZE - 1, count), count) or "")
    local rows = math.ceil(math.min(PAGE_SIZE, math.max(0, count - first + 1)) / columns)
    local footerY = rows > 0 and (self.cardTop + rows * (cardHeight + CARD_GAP)) or self.cardTop + 244
    Position(self.pageFooter, self.grid, MARGIN, footerY)
    local gridHeight = footerY + (pages > 1 and 50 or 6)
    self.grid:SetHeight(gridHeight)
    self:SetCanvasHeight(self.browseY + gridHeight)
end

function Gallery:ApplyFilter(field, value)
    if field == "collection" then self:SelectCollection(value); return end
    self:CloseFilter()
    self.filters[field] = value
    self.page = 1
    self.focusedResult = nil
    self.selectedId = nil
    self:SaveFilters()
    self:Refresh(self.catalog)
    self:ScrollTo(self.browseY)
end

function Gallery:ChangePage(delta)
    if (delta < 0 and not self.previousPage.available) or (delta > 0 and not self.nextPage.available) then return end
    self.page = self.page + delta
    self.focusedResult = nil
    self:RenderGrid()
    self:ScrollTo(self.browseY)
end

function Gallery:Refresh(catalog)
    self.catalog = catalog
    self:CloseFilter()
    local group = catalog.propertyById[self.filters.propertyId]
    if self.filters.propertyId ~= 0 and not group then self.filters.propertyId = 0 end
    self.propertyHeader:SetHidden(not group)
    self.propertyExit:SetHidden(not group)
    if group then
        self.propertyTitle:SetText(catalog:PropertyName(group))
        local authors = {}
        for _, builder in ipairs(group.builders) do
            authors[#authors + 1] = Locale.language == "ru" and builder.nameRu or builder.name
        end
        table.sort(authors)
        self.propertyAuthors:SetText(string.format(Text("propertyAuthors"), table.concat(authors, " · ")))
        self.propertyExit.label:SetText(Text("allProperties"))
    end

    local featured = {}
    for _, house in ipairs(catalog.houses) do
        if not group and self.filters.mode == "all" and not self.filters.stories and not self.filters.signature
            and self.query == "" and self.filters.server == "" and self.filters.size == "" and self.filters.style == ""
            and self.filters.sort == "default" and type(house.featuredOrder) == "number" and house.featuredOrder > 0 then
            featured[#featured + 1] = house
        end
    end
    table.sort(featured, function(a, b)
        if a.featuredOrder == b.featuredOrder then
            return a.id < b.id
        end
        return a.featuredOrder < b.featuredOrder
    end)
    for index = #featured, FEATURED_LIMIT + 1, -1 do
        featured[index] = nil
    end
    local oldBrowseY = self.browseY
    self.featured = featured
    self.browseY = group and 92 or 0
    self.featuredSection:SetHidden(#featured == 0)
    for _,control in ipairs({self.featuredPrev,self.featuredNext,self.featuredOpen,self.featuredPause}) do control:SetHidden(#featured==0) end
    Position(self.grid, self.canvas, 0, self.browseY)
    if oldBrowseY and oldBrowseY ~= self.browseY and self.scrollOffset >= oldBrowseY then
        self.scrollOffset = self.scrollOffset - oldBrowseY + self.browseY
    end
    if #featured > 0 then
        local selectedIndex = 1
        for index, house in ipairs(featured) do
            if house.id == self.featuredId then
                selectedIndex = index
                break
            end
        end
        self:ShowFeatured(selectedIndex)
    end

    self.search:SetDefaultText(Text("searchBuilds"))
    self:BuildOptions()
    self:RenderGrid()
end

function Gallery:BuildFilterMenu()
    local dismiss = Control(self.root, CT_CONTROL, 0, 0, WIDTH, HEIGHT)
    dismiss:SetDrawLayer(DL_OVERLAY)
    dismiss:SetDrawLevel(12)
    dismiss:SetMouseEnabled(true)
    dismiss:SetHandler("OnMouseUp", function() self:CloseFilter() end)
    dismiss:SetHandler("OnMouseWheel", function(control, delta)
        self:CloseFilter()
        self.wheel(control, delta)
    end)
    self.dismissFilter = dismiss
    local menu = Control(self.root, CT_CONTROL, 0, 0, MENU_WIDTH, MENU_ROW * MENU_MAX_ROWS + 8)
    menu:SetDrawLayer(DL_OVERLAY)
    menu:SetDrawLevel(13)
    menu:SetMouseEnabled(true)
    self.filterMenu = menu
    local background = Box(menu, 0, 0, MENU_WIDTH, MENU_ROW * MENU_MAX_ROWS + 8, COLOR.sheet, DL_OVERLAY, 14)
    background:SetEdgeTexture("", 1, 1, 0, 0)
    background:SetEdgeColor(unpack(COLOR.warmEdge))
    self.filterMenuBackground = background
    self.filterMenuEntries = {}
    local function Wheel(_, delta)
        local total = #self.filterOptions[self.openField]
        self.optionStart = math.max(1, math.min(math.max(1, total - MENU_MAX_ROWS + 1), self.optionStart - delta))
        self:RenderFilterMenu()
    end
    menu:SetHandler("OnMouseWheel", Wheel)
    for index = 1, MENU_MAX_ROWS do
        local row = Control(menu, CT_BUTTON, 4, 4 + (index - 1) * MENU_ROW, MENU_WIDTH - 8, MENU_ROW)
        row:SetDrawLayer(DL_OVERLAY)
        row:SetDrawLevel(15)
        row.tint = Box(row, 0, 0, MENU_WIDTH - 8, MENU_ROW, COLOR.inset, DL_OVERLAY, 15)
        row.label = Label(row, 8, 0, MENU_WIDTH - 24, MENU_ROW, "ZoFontGameSmall", COLOR.ink)
        row.label:SetDrawLayer(DL_OVERLAY)
        row.label:SetDrawLevel(16)
        row.focus = Theme.FocusOutline(row, MENU_WIDTH - 8, MENU_ROW)
        HandleLeftClick(row, function(control)
            if self.openField and control.option then
                self:ApplyFilter(self.openField, control.option.value)
            end
        end)
        row:SetHandler("OnMouseWheel", Wheel)
        row:SetHandler("OnMouseEnter", function(control) control.tint:SetCenterColor(0.15, 0.17, 0.22, 1) end)
        row:SetHandler("OnMouseExit", function(control) control.tint:SetCenterColor(unpack(COLOR.inset)) end)
        self.filterMenuEntries[index] = row
    end
    self:CloseFilter()
end

function Gallery:RenderFilterMenu()
    local entries = self.filterOptions[self.openField]
    local size = math.min(#entries, MENU_MAX_ROWS)
    local height = size * MENU_ROW + 8
    self.filterMenu:SetHeight(height)
    self.filterMenuBackground:SetHeight(height)
    for index, row in ipairs(self.filterMenuEntries) do
        local option = entries[self.optionStart + index - 1]
        row.option = option
        row:SetHidden(not option)
        row.tint:SetCenterColor(unpack(COLOR.inset))
        if option then
            row.label:SetText(option.caption)
            row.label:SetColor(unpack(option.value == self:FilterValue(self.openField) and COLOR.gold or COLOR.ink))
            row.focus:SetHidden(self.optionStart + index - 1 ~= self.optionIndex)
        end
    end
    local button = self.filterButtons[self.openField]
    local fieldX = button.filterX
    local y = math.max(0, math.min(self.browseY + button.filterY - self.scrollOffset, HEIGHT - height))
    Position(self.filterMenu, self.root, math.min(fieldX, VIEWPORT_WIDTH - MENU_WIDTH), y)
end

function Gallery:OpenFilter(field)
    if self.openField == field then
        self:CloseFilter()
        return
    end
    self.search:LoseFocus()
    self.openField = field
    self.optionStart, self.optionIndex = 1, 1
    local entries = self.filterOptions[field]
    for index, option in ipairs(entries) do
        if option.value == self:FilterValue(field) then
            self.optionStart = math.max(1, math.min(index, #entries - MENU_MAX_ROWS + 1))
            self.optionIndex = index
            break
        end
    end
    if self.browseY - self.scrollOffset > HEIGHT / 2 then
        self:ScrollTo(self.browseY)
    end
    self:RenderFilterMenu()
    self.dismissFilter:SetHidden(false)
    self.filterMenu:SetHidden(false)
end

function Gallery:CloseFilter()
    self.openField = nil
    self.dismissFilter:SetHidden(true)
    self.filterMenu:SetHidden(true)
end
