local Viewer = {}
Viewer.__index = Viewer
ESOHousing.PhotoViewer = Viewer

local Theme = ESOHousing.Theme
local Locale = ESOHousing.Locale
local Control = Theme.Control
local WIDTH, HEIGHT, THUMBS = 1120, 718, 7

local function Label(parent, x, y, width, height, font, color)
    local label = Control(parent, CT_LABEL, x, y, width, height)
    label:SetDrawLayer(DL_TEXT)
    label:SetFont(font)
    label:SetColor(unpack(color))
    label:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    label:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
    label:SetMaxLineCount(1)
    return label
end

local function Button(parent, x, y, width, callback, icon, caption)
    return Theme.CreateButton(parent, x, y, width, 32, callback, {
        family = "secondary", icon = Theme.icon[icon], caption = caption,
    })
end

local function Texture(parent, x, y, width, height)
    local image = Control(parent, CT_TEXTURE, x, y, width, height)
    image:SetDrawLayer(DL_CONTROLS)
    image:SetDrawLevel(1)
    image:SetMouseEnabled(false)
    image:SetAddressMode(TEX_MODE_CLAMP)
    return image
end

local function SetPhoto(image, photo)
    image:SetTexture(photo.texture)
    image:SetTextureCoords(0, 1, 0, photo.bottom)
end

function Viewer:New(window, browserContent)
    local viewer = setmetatable({ tiles = {}, browserContent = browserContent }, self)
    local root = Control(window, CT_CONTROL, 0, 0, WIDTH, HEIGHT)
    viewer.root = root
    root:SetMouseEnabled(true)
    root:SetHidden(true)
    local backdrop = Control(root, CT_BACKDROP, 0, 0, WIDTH, HEIGHT)
    viewer.backdrop = backdrop
    backdrop:SetDrawLayer(DL_BACKGROUND)
    backdrop:SetCenterColor(0.032, 0.037, 0.054, 1)
    backdrop:SetEdgeColor(0, 0, 0, 0)
    viewer.material = Theme.Draw(root, 0, 0, WIDTH, HEIGHT, Theme.window, DL_BACKGROUND, 1)
    Theme.Corners(root, 0, 0, WIDTH, HEIGHT, 20, Theme.windowCorners, DL_BACKGROUND, 2)

    local white, soft = { 0.93, 0.94, 0.96, 1 }, { 0.70, 0.73, 0.79, 1 }
    viewer.title = Label(root, 28, 6, 916, 48, "$(BOLD_FONT)|22", white)
    viewer.title:SetMaxLineCount(2)
    viewer.close = Button(root, 976, 16, 116, function() viewer:Close() end, "close", "")
    viewer.image = Texture(root, 112, 56, 896, 504)
    viewer.unavailable = Label(root, 112, 207, 896, 190, "ZoFontGame", soft)
    viewer.unavailable:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    Theme.Mount(root, 112, 56, 896, 504, 4, Theme.mount.house)
    viewer.previous = Button(root, 33, 292, 56, function() viewer:Step(-1) end, "previous")
    viewer.next = Button(root, 1031, 292, 56, function() viewer:Step(1) end, "next")
    viewer.counter = Label(root, 20, 568, 174, 25, "ZoFontGameSmall", white)
    viewer.caption = Label(root, 196, 565, 904, 48, "ZoFontGameSmall", white)
    viewer.caption:SetMaxLineCount(2)
    viewer.credit = Label(root, 20, 680, 620, 24, "ZoFontGameSmall", soft)
    viewer.hint = Label(root, 650, 680, 450, 24, "ZoFontGameSmall", soft)
    viewer.hint:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
    for slot = 1, THUMBS do
        local tile = Theme.CreateButton(root, 0, 616, 100, 60, function()
            viewer:Show(viewer.first + slot - 1)
        end, { family = "result" })
        tile.image = Texture(tile, 5, 5, 90, 50)
        viewer.tiles[slot] = tile
    end
    return viewer
end

function Viewer:Open(house, index, onClose)
    if #house.photos == 0 then return end
    self.house = house
    local palette = Theme.ForHouse(house)
    self.backdrop:SetCenterColor(unpack(palette.surface))
    self.material:SetAlpha(.25)
    self.title:SetColor(unpack(palette.ink))
    self.counter:SetColor(unpack(palette.accent))
    for _, button in ipairs({self.close, self.previous, self.next}) do button:SetPalette(palette) end
    for _, tile in ipairs(self.tiles) do tile:SetPalette(palette) end
    self.onClose = onClose
    self.close.label:SetText(Locale:Get("close"))
    self.title:SetText(Locale.language == "ru" and house.titleRu or house.title)
    self.credit:SetText(house.photoCredit and string.format(Locale:Get("photoCredit"), house.photoCredit) or "")
    self.hint:SetText(Locale:Get("photoKeys"))
    self.browserContent:SetHidden(true)
    self.root:SetHidden(false)
    self:Show(index or 1)
end

function Viewer:Close()
    if not self.house then return end
    local onClose, index = self.onClose, self.index
    self.onClose = nil
    self.house = nil
    Theme.LoadPhoto(self.image, nil)
    self.root:SetHidden(true)
    self.browserContent:SetHidden(false)
    if onClose then onClose(index) end
end

function Viewer:Step(delta)
    if self.house then
        self:Show(self.index + delta)
    end
end

function Viewer:Show(index)
    local photos = self.house.photos
    self.index = math.min(#photos, math.max(1, index))
    local photo = photos[self.index]
    self.image:SetTextureCoords(0, 1, 0, photo.bottom)
    self.unavailable:SetText(Locale:Get("photoLoading"))
    self.unavailable:SetHidden(false)
    Theme.LoadPhoto(self.image, photo, function(loaded)
        self.unavailable:SetText(Locale:Get("photoUnavailable"))
        self.unavailable:SetHidden(loaded)
    end)
    self.counter:SetText(string.format(Locale:Get("photoNumber"), self.index, #photos))
    self.caption:SetText(Locale:Content((Locale.language == "ru" and photo.captionRu or photo.caption) or ""))
    self.previous:SetAvailable(self.index > 1)
    self.next:SetAvailable(self.index < #photos)
    self.first = math.min(math.max(1, self.index - math.floor(THUMBS / 2)), math.max(1, #photos - THUMBS + 1))
    local shown = math.min(#photos, THUMBS)
    local x = math.floor((WIDTH - shown * 112 + 12) / 2)
    for slot, tile in ipairs(self.tiles) do
        local number = self.first + slot - 1
        tile:SetHidden(not photos[number])
        if photos[number] then
            Theme.Position(tile, self.root, x + (slot - 1) * 112, 616)
            tile:SetSelected(number == self.index)
            SetPhoto(tile.image, photos[number])
        end
    end
end
