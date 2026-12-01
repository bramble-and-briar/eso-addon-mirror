local Theme = {}
ESOHousing.Theme = Theme

local UI = WINDOW_MANAGER
local MEDIA = "ESOHousing/Media/Theme/"

function Theme.Position(control, parent, x, y)
    control:ClearAnchors()
    control:SetAnchor(TOPLEFT, parent, TOPLEFT, x, y)
end

function Theme.Place(control, parent, x, y, width, height)
    control:SetDimensions(width, height)
    Theme.Position(control, parent, x, y)
    return control
end

function Theme.Control(parent, kind, x, y, width, height)
    return Theme.Place(UI:CreateControl(nil, parent, kind), parent, x, y, width, height)
end

local function Cuts(start, extent, cap)
    if cap then
        return { start, start + cap, start + extent - cap, start + extent }
    end
    return { start, start + extent }
end

local function UV(start, extent, cap, size)
    local cuts = Cuts(start, extent, cap)
    for index, value in ipairs(cuts) do
        cuts[index] = value / size
    end
    return cuts
end

local function Sprite(file, atlasW, atlasH, x, y, width, height, capX, capY)
    return {
        path = MEDIA .. file .. ".dds",
        u = UV(x, width, capX, atlasW),
        v = UV(y, height, capY, atlasH),
    }
end

Theme.window = Sprite("window-background", 1024, 1024, 0, 0, 1024, 656)
Theme.header = Sprite("header-wash", 1024, 128, 0, 0, 1024, 77)
Theme.crest = Sprite("crest", 128, 128, 0, 0, 128, 128)
Theme.emptyHouse = Sprite("empty-house", 512, 512, 0, 0, 512, 288)
Theme.storyPaper = Sprite("story-parchment", 1024, 1024, 0, 0, 1024, 1024)
Theme.storyNight = Sprite("story-night", 1024, 1024, 0, 0, 1024, 1024)
Theme.emptyBuilder = Sprite("empty-builder", 128, 128, 0, 0, 128, 128)
Theme.andreyAvatar = Sprite("andrey-avatar", 256, 256, 0, 0, 256, 256)
Theme.houseMarker = Sprite("housing-map-marker", 256, 256, 0, 0, 256, 256)
Theme.houseWorldMarker = Sprite("housing-world-marker-sharp", 512, 512, 0, 0, 512, 512)
Theme.houseMarkerNear = Sprite("housing-world-marker-active-sharp", 512, 512, 0, 0, 512, 512)
Theme.metadata = Sprite("metadata-strip", 512, 64, 16, 12, 480, 40, 16)
Theme.search = {
    idle = Sprite("search-field", 256, 128, 8, 8, 240, 48, 12),
    focused = Sprite("search-field", 256, 128, 8, 72, 240, 48, 12),
}

Theme.divider = {}
for index, role in ipairs({ "window", "gallery", "portfolio" }) do
    Theme.divider[role] = Sprite("section-dividers", 512, 64, 16, 4 + (index - 1) * 20, 480, 12, 16)
end

Theme.section = {}
Theme.mount = {}
Theme.windowCorners = {}
Theme.previewCorners = {}
local mountNames = { "house", "result", "project", "portrait" }
for index, role in ipairs({ "gallery", "portfolio", "recessed", "list" }) do
    local column, row = (index - 1) % 2, math.floor((index - 1) / 2)
    Theme.section[role] = Sprite("sections", 512, 512, 8 + column * 256, 8 + row * 256, 240, 240, 16, 16)
    Theme.mount[mountNames[index]] = Sprite("image-mats", 256, 256, 8 + column * 128, 8 + row * 128, 112, 112, 12, 12)
    Theme.windowCorners[index] = Sprite("window-corners", 128, 128, column * 64, row * 64, 64, 64)
    Theme.previewCorners[index] = Sprite("preview-corners", 128, 128, column * 64, row * 64, 64, 64)
end

Theme.icon = {}
local iconNames = { "gallery", "builders", "search", "clear", "previous", "next", "website", "close" }
for index, role in ipairs(iconNames) do
    local column, row = (index - 1) % 4, math.floor((index - 1) / 4)
    Theme.icon[role] = Sprite("navigation", 256, 128, column * 64, row * 64, 64, 64)
end

Theme.button = {}
local buttonStates = { "normal", "hover", "pressed", "selected", "disabled" }
for column, family in ipairs({ "primary", "secondary", "tab", "filter" }) do
    local states = {}
    Theme.button[family] = states
    for row, state in ipairs(buttonStates) do
        states[state] = Sprite("controls", 512, 512, 4 + (column - 1) * 128, 8 + (row - 1) * 64, 120, 48, 12)
    end
end
for column, family in ipairs({ "result", "project" }) do
    local states = {}
    Theme.button[family] = states
    for row, state in ipairs({ "normal", "hover", "selected", "disabled" }) do
        states[state] = Sprite("list-rows", 512, 256, 8 + (column - 1) * 256, 8 + (row - 1) * 64, 240, 48, 16)
    end
end

local function Texture(parent, x, y, width, height, layer, level)
    local texture = Theme.Control(parent, CT_TEXTURE, x, y, width, height)
    texture:SetDrawLayer(layer)
    texture:SetDrawLevel(level)
    texture:SetMouseEnabled(false)
    return texture
end

function Theme.Draw(parent, x, y, width, height, sprite, layer, level)
    local texture = Texture(parent, x, y, width, height, layer or DL_BACKGROUND, level or 0)
    texture:SetTexture(sprite.path)
    texture:SetTextureCoords(sprite.u[1], sprite.u[2], sprite.v[1], sprite.v[2])
    return texture
end

function Theme.LoadPhoto(control, photo, onReady, compact)
    local request = {}
    control.photoRequest = request
    control:SetHandler("OnTextureLoaded", nil)
    control:SetHidden(not photo)
    if not photo then control.photoLoadedPath = nil; return end

    local first = not compact and photo.detailTexture or photo.texture
    local second = first == photo.detailTexture and photo.texture or photo.detailTexture
    if (control.photoLoadedPath == first or (second and control.photoLoadedPath == second))
        and (not control.IsTextureLoaded or control:IsTextureLoaded()) then
        if onReady then onReady(true) end
        return
    end
    control.photoLoadedPath = nil
    local function Load(path, fallback)
        control:SetTexture(path)
        local function Finish(loaded)
            if control.photoRequest ~= request or request.finished then return end
            request.finished = true
            control:SetHandler("OnTextureLoaded", nil)
            control.photoLoadedPath = loaded and path or nil
            control:SetHidden(not loaded)
            if onReady then onReady(loaded) end
        end
        if not control.IsTextureLoaded or control:IsTextureLoaded() then
            Finish(true)
            return
        end
        control:SetHandler("OnTextureLoaded", function()
            if control:IsTextureLoaded() then Finish(true) end
        end)
        zo_callLater(function()
            if control.photoRequest ~= request or request.finished then return end
            control:SetHandler("OnTextureLoaded", nil)
            if control:IsTextureLoaded() then
                Finish(true)
            elseif fallback then
                Load(fallback)
            else
                Finish(false)
            end
        end, 1500)
    end

    Load(first, first ~= second and second or nil)
end

function Theme.Block(parent, x, y, width, height, layer, level)
    local block = Theme.Control(parent, CT_BACKDROP, x, y, width, height)
    block:SetDrawLayer(layer)
    block:SetDrawLevel(level)
    block:SetEdgeColor(0, 0, 0, 0)
    block:SetMouseEnabled(false)
    return block
end

function Theme.FocusOutline(parent, width, height)
    local outline = Theme.Control(parent, CT_CONTROL, 0, 0, width, height)
    for _, edge in ipairs({ {2, 2, width - 4, 2}, {2, height - 4, width - 4, 2},
        {2, 4, 2, height - 8}, {width - 4, 4, 2, height - 8} }) do
        Theme.Block(outline, edge[1], edge[2], edge[3], edge[4], DL_CONTROLS, 8):SetCenterColor(.72, .86, 1, 1)
    end
    outline:SetHidden(true)
    return outline
end

function Theme.Bookmark(parent, x, y, size, onClick)
    local bookmark = Theme.Control(parent, CT_BUTTON, x, y, size, size)
    bookmark:SetMouseEnabled(true)
    local backing = Theme.Block(bookmark, 0, 0, size, size, DL_CONTROLS, 5)
    local ox, oy = math.floor((size - 16) / 2), math.floor((size - 20) / 2)
    local shape = {}
    for _, edge in ipairs({ {0, 0, 16, 2}, {0, 2, 2, 18}, {14, 2, 2, 18},
        {2, 16, 3, 2}, {11, 16, 3, 2}, {5, 14, 6, 2} }) do
        shape[#shape + 1] = Theme.Block(bookmark, ox + edge[1], oy + edge[2], edge[3], edge[4], DL_CONTROLS, 6)
    end
    local fill = Theme.Block(bookmark, ox + 2, oy + 2, 12, 12, DL_CONTROLS, 6)
    local function Paint(control, hovered)
        backing:SetCenterColor(.05, .06, .09, hovered and .98 or .86)
        local tint = control.saved and { .96, .71, .36, 1 } or { .88, .90, .94, 1 }
        for _, edge in ipairs(shape) do edge:SetCenterColor(unpack(tint)) end
        fill:SetCenterColor(unpack(tint))
        fill:SetHidden(not control.saved)
    end
    function bookmark:SetSaved(saved)
        self.saved = saved
        Paint(self, self.hovered)
    end
    bookmark:SetHandler("OnMouseEnter", function(control)
        control.hovered = true
        Paint(control, true)
        if InformationTooltip and InitializeTooltip then
            InitializeTooltip(InformationTooltip, control, BOTTOM, 0, 4, TOP)
            SetTooltipText(InformationTooltip, ESOHousing.Locale:Get(control.saved and "favoriteRemove" or "favoriteAdd"))
        end
    end)
    bookmark:SetHandler("OnMouseExit", function(control)
        control.hovered = false
        Paint(control, false)
        if InformationTooltip and ClearTooltip then ClearTooltip(InformationTooltip) end
    end)
    bookmark:SetHandler("OnClicked", function(control, mouseButton)
        if not mouseButton or mouseButton == MOUSE_BUTTON_INDEX_LEFT then
            if InformationTooltip and ClearTooltip then ClearTooltip(InformationTooltip) end
            onClick(control)
        end
    end)
    Paint(bookmark, false)
    return bookmark
end

-- Connected slices share exact texel boundaries. Only the center or edge lengths stretch.
function Theme.Slice(parent, x, y, width, height, sprite, capX, capY, frameOnly, layer, level)
    local group = Theme.Control(parent, CT_CONTROL, x, y, width, height)
    local xs = Cuts(0, width, capX)
    local ys = Cuts(0, height, capY)
    local pieces = {}
    for row = 1, #ys - 1 do
        for column = 1, #xs - 1 do
            if not (frameOnly and row == 2 and column == 2) then
                local texture = Texture(group, xs[column], ys[row], xs[column + 1] - xs[column],
                    ys[row + 1] - ys[row], layer or DL_BACKGROUND, level or 0)
                pieces[#pieces + 1] = { texture = texture, column = column, row = row }
            end
        end
    end

    function group:SetSprite(region)
        if self.themeSprite == region then
            return
        end
        local previous = self.themeSprite
        self.themeSprite = region
        for _, piece in ipairs(pieces) do
            if not previous or previous.path ~= region.path then
                piece.texture:SetTexture(region.path)
            end
            local column, row = piece.column, piece.row
            piece.texture:SetTextureCoords(region.u[column], region.u[column + 1], region.v[row], region.v[row + 1])
        end
    end

    function group:SetColor(...)
        for _, piece in ipairs(pieces) do piece.texture:SetColor(...) end
    end

    function group:SetDesaturation(value)
        for _, piece in ipairs(pieces) do
            if piece.texture.SetDesaturation then piece.texture:SetDesaturation(value) end
        end
    end

    group:SetSprite(sprite)
    return group
end

function Theme.Corners(parent, x, y, width, height, size, sprites, layer, level)
    local points = {
        { x, y }, { x + width - size, y },
        { x, y + height - size }, { x + width - size, y + height - size },
    }
    for index, point in ipairs(points) do
        Theme.Draw(parent, point[1], point[2], size, size, sprites[index], layer, level)
    end
end

function Theme.Mount(parent, x, y, width, height, border, sprite)
    return Theme.Slice(parent, x - border, y - border, width + border * 2, height + border * 2,
        sprite, border, border, true, DL_CONTROLS, 1)
end

Theme.titleFont = "$(BOLD_FONT)|28|soft-shadow-thin"
Theme.headingFont = "$(BOLD_FONT)|22|soft-shadow-thin"

function Theme.Portrait(parent, x, y, size)
    local portrait = Theme.Control(parent, CT_CONTROL, x, y, size, size)
    local photo = Theme.Draw(portrait, 0, 0, size, size, Theme.emptyBuilder, DL_CONTROLS, 2)
    local initial = Theme.Control(portrait, CT_LABEL, 0, 0, size, size)
    initial:SetDrawLayer(DL_TEXT)
    initial:SetFont(size >= 48 and Theme.titleFont or "ZoFontGameSmall")
    initial:SetColor(0.93, 0.80, 0.60, 1)
    initial:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    initial:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    initial:SetMouseEnabled(false)
    function portrait:SetPortrait(path, name)
        photo:SetTextureCoords(0, 1, 0, 1)
        local function Fallback()
            photo:SetTexture(Theme.emptyBuilder.path)
            photo:SetHidden(false)
            photo:SetColor(0.30, 0.34, 0.40, 1)
            local letter = name and name:gsub("^[@%s]+", ""):match("^.[\128-\191]*")
            initial:SetHidden(not letter)
            initial:SetText(letter and letter:upper() or "")
        end
        photo:SetColor(1, 1, 1, 1)
        initial:SetHidden(true)
        Theme.LoadPhoto(photo, path and { texture = path }, function(loaded)
            if not loaded then Fallback() end
        end)
        if not path then Fallback() end
    end
    return portrait
end

local BUTTON_FONTS = {
    primary = "ZoFontGameBold",
    tab = "ZoFontGameBold",
    filter = "ZoFontGameSmall",
    secondary = "ZoFontGame",
    result = "ZoFontGame",
    project = "ZoFontGame",
}
local BUTTON_COLOR = {
    ink = { 0.96, 0.94, 0.90, 1 },
    dark = { 0.07, 0.06, 0.05, 1 },
    gold = { 0.88, 0.65, 0.31, 1 },
    highlight = { 1.00, 0.83, 0.53, 1 },
    disabled = { 0.59, 0.61, 0.65, 1 },
}

local function Mix(a, b, amount)
    return { a[1] + (b[1] - a[1]) * amount, a[2] + (b[2] - a[2]) * amount,
        a[3] + (b[3] - a[3]) * amount, 1 }
end

local function Hex(value, fallback)
    if type(value) ~= "string" or not value:match("^#%x%x%x%x%x%x$") then value = fallback end
    return { tonumber(value:sub(2,3),16)/255, tonumber(value:sub(4,5),16)/255, tonumber(value:sub(6,7),16)/255, 1 }
end

local function Luminance(color)
    local function Linear(c) return c <= .04045 and c / 12.92 or ((c + .055) / 1.055) ^ 2.4 end
    return .2126 * Linear(color[1]) + .7152 * Linear(color[2]) + .0722 * Linear(color[3])
end

function Theme.Contrast(a, b)
    local x, y = Luminance(a), Luminance(b)
    return (math.max(x,y) + .05) / (math.min(x,y) + .05)
end

function Theme.Readable(color, background)
    local target = Luminance(background) > .35 and {0,0,0,1} or {1,1,1,1}
    for step = 0,20 do
        local result = Mix(color, target, step / 20)
        if Theme.Contrast(result, background) >= 4.8 then return result end
    end
    return target
end

local palettes = {}
function Theme.ForHouse(house)
    local key = (house and house.themeColor or "#E0A64E") .. (house and house.bgColor or "#0A0B10")
    if palettes[key] then return palettes[key] end
    local surface = Hex(house and house.bgColor, "#0A0B10")
    while Luminance(surface) > .10 do surface = Mix(surface, {0,0,0,1}, .1) end
    local raised = Mix(surface, {1,1,1,1}, .045)
    local accent = Theme.Readable(Hex(house and house.themeColor, "#E0A64E"), raised)
    local palette = { surface = surface, raised = raised, accent = accent,
        ink = Theme.Readable({.93,.94,.96,1}, raised),
        soft = Theme.Readable(Mix(accent, {.85,.86,.88,1}, .6), raised),
        highlight = Mix(accent, {1,1,1,1}, .2), selection = Mix(surface, accent, .15),
        well = Mix(surface, {0,0,0,1}, .25), rail = Mix(surface, accent, .4) }
    palette.primaryInk = Theme.Contrast(accent, {0,0,0,1}) > Theme.Contrast(accent, {1,1,1,1})
        and {0,0,0,1} or {1,1,1,1}
    palettes[key] = palette
    return palette
end

function Theme.CreateButton(parent, x, y, width, height, onClick, options)
    local family = options.family or "secondary"
    local states = Theme.button[family]
    local row = family == "result" or family == "project"
    local button = Theme.Control(parent, CT_BUTTON, x, y, width, height)
    button:SetMouseEnabled(true)
    button.available = true
    button.face = Theme.Slice(button, 0, 0, width, height, states.normal, row and 16 or 12, nil, false, DL_BACKGROUND, 4)
    button.paletteFill = Theme.Block(button, 0, 0, width, height, DL_BACKGROUND, 3)
    button.paletteFill:SetHidden(true)

    if options.caption ~= nil then
        local left = options.icon and 31 or 8
        local label = Theme.Control(button, CT_LABEL, left, 0, width - left - 8, height)
        label:SetDrawLayer(DL_TEXT)
        label:SetFont(options.compact and BUTTON_FONTS.filter or BUTTON_FONTS[family])
        label:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
        label:SetVerticalAlignment(TEXT_ALIGN_CENTER)
        label:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
        label:SetMaxLineCount(1)
        label:SetMouseEnabled(false)
        label:SetText(options.caption)
        button.label = label
    end
    if options.icon then
        local iconX = button.label and 10 or (width - 20) / 2
        button.icon = Theme.Draw(button, iconX, (height - 20) / 2, 20, 20, options.icon, DL_CONTROLS, 2)
    end

    local function Update(control)
        local state = "normal"
        if not control.available then
            state = "disabled"
        elseif control.pressed and states.pressed then
            state = "pressed"
        elseif control.selected then
            state = "selected"
        elseif control.hovered then
            state = "hover"
        end
        control.face:SetSprite(states[state])

        local palette = control.palette
        if palette then
            local fill = family == "primary" and palette.accent
                or (control.selected and palette.selection or palette.raised)
            if control.hovered and control.available then fill = Mix(fill, palette.accent, .12) end
            control.paletteFill:SetCenterColor(unpack(fill))
        end

        local tint = BUTTON_COLOR.ink
        if state == "disabled" then
            tint = BUTTON_COLOR.disabled
        elseif family == "primary" then
            tint = BUTTON_COLOR.dark
        elseif state == "hover" then
            tint = BUTTON_COLOR.highlight
        elseif control.selected then
            tint = BUTTON_COLOR.gold
        end
        if palette and control.available then
            tint = family == "primary" and palette.primaryInk
                or ((control.selected or control.hovered) and palette.highlight or palette.ink)
        end
        if control.label then
            control.label:SetColor(unpack(tint))
        end
        if control.icon then
            local iconTint = not control.available and BUTTON_COLOR.disabled
                or (palette and palette.accent) or (control.hovered and BUTTON_COLOR.highlight or BUTTON_COLOR.gold)
            control.icon:SetColor(unpack(iconTint))
        end
    end

    function button:SetPalette(palette)
        self.palette = palette
        self.paletteFill:SetHidden(not palette)
        self.face:SetAlpha(palette and .12 or 1)
        self.face:SetDesaturation(palette and 1 or 0)
        Update(self)
    end

    function button:SetSelected(selected)
        self.selected = selected
        Update(self)
    end

    function button:SetAvailable(available)
        self.available = available
        if not available then self.pressed = false end
        self:SetEnabled(available)
        Update(self)
    end

    button:SetHandler("OnMouseEnter", function(control)
        control.hovered = true
        Update(control)
    end)
    button:SetHandler("OnMouseExit", function(control)
        control.hovered, control.pressed = false, false
        Update(control)
    end)
    button:SetHandler("OnMouseDown", function(control, mouseButton)
        if control.available and mouseButton == MOUSE_BUTTON_INDEX_LEFT then
            control.pressed = true
            Update(control)
        end
    end)
    button:SetHandler("OnMouseUp", function(control)
        control.pressed = false
        Update(control)
    end)
    button:SetHandler("OnClicked", function(control, mouseButton)
        if control.available and (not mouseButton or mouseButton == MOUSE_BUTTON_INDEX_LEFT) then
            control.pressed = false
            Update(control)
            onClick(control)
        end
    end)
    Update(button)
    return button
end
