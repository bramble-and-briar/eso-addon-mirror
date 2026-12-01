local Welcome = {}
Welcome.__index = Welcome
ESOHousing.Welcome = Welcome

local Theme, Locale = ESOHousing.Theme, ESOHousing.Locale
local WIDTH, HEIGHT = 664, 414

local function Label(parent, x, y, width, height, font, r, g, b)
    local label = Theme.Control(parent, CT_LABEL, x, y, width, height)
    label:SetFont(font)
    label:SetColor(r, g, b, 1)
    label:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    label:SetDrawLayer(DL_TEXT)
    label:SetMouseEnabled(false)
    return label
end

function Welcome:New(onDismiss)
    local window = WINDOW_MANAGER:CreateTopLevelWindow("ESOHousingWelcomeWindow")
    window:SetDimensions(WIDTH, HEIGHT)
    window:SetAnchor(CENTER, GuiRoot, CENTER, 0, 15)
    window:SetDrawTier(DT_HIGH)
    window:SetHidden(true)
    window:SetMouseEnabled(false)

    local panel = Theme.Slice(window, 0, 0, WIDTH, HEIGHT, Theme.section.gallery, 16, 16, false, DL_BACKGROUND, 0)
    Theme.Draw(panel, 0, 0, WIDTH, HEIGHT, Theme.window, DL_BACKGROUND, 1)
    Theme.Draw(panel, 18, 5, WIDTH - 36, 73, Theme.header, DL_BACKGROUND, 2)
    Theme.Corners(panel, 0, 0, WIDTH, HEIGHT, 20, Theme.windowCorners, DL_BACKGROUND, 3)
    Theme.Draw(panel, 25, 23, 34, 34, Theme.crest, DL_CONTROLS, 1)
    Theme.Slice(panel, 24, 68, WIDTH - 48, 8, Theme.divider.window, 16, nil, false, DL_BACKGROUND, 3)

    local guide = setmetatable({ window = window, rows = {} }, self)
    guide.title = Label(panel, 72, 18, 452, 44, Theme.titleFont, 0.93, 0.94, 0.96)
    guide.close = Theme.CreateButton(panel, 591, 24, 45, 34, function() onDismiss(false, false) end,
        { family = "secondary", icon = Theme.icon.close })
    local rows = {
        { "guideGallery", "guideGalleryInfo", Theme.icon.gallery },
        { "guideBuilders", "guideBuildersInfo", Theme.icon.builders },
        { "guidePhotos", "guidePhotosInfo", Theme.icon.search },
        { "guideVisit", "guideVisitInfo", Theme.icon.next },
    }
    for index, row in ipairs(rows) do
        local y = 86 + (index - 1) * 54
        Theme.Draw(panel, 28, y + 8, 23, 23, row[3], DL_CONTROLS, 1):SetColor(0.88, 0.65, 0.31, 1)
        guide.rows[index] = {
            title = Label(panel, 66, y, 565, 24, "ZoFontGameBold", 0.93, 0.94, 0.96),
            description = Label(panel, 66, y + 23, 565, 23, "ZoFontGame", 0.75, 0.78, 0.84),
            titleKey = row[1], descriptionKey = row[2],
        }
    end
    Theme.Slice(panel, 24, 303, WIDTH - 48, 8, Theme.divider.gallery, 16, nil, false, DL_BACKGROUND, 3)
    guide.hint = Label(panel, 26, 314, WIDTH - 52, 24, "ZoFontGameSmall", 0.72, 0.75, 0.81)
    guide.proceed = Theme.CreateButton(panel, 26, 352, 222, 36, function() onDismiss(false, true) end,
        { family = "primary", caption = "" })
    guide.disable = Theme.CreateButton(panel, 260, 352, 230, 36, function() onDismiss(true, false) end,
        { family = "secondary", caption = "" })
    guide:FitToScreen()
    return guide
end

function Welcome:FitToScreen()
    local width, height = GuiRoot:GetDimensions()
    self.window:SetScale(math.min(1, math.max(1, width - 32) / WIDTH, math.max(1, height - 80) / HEIGHT))
end

function Welcome:SetVisible(visible, interactive)
    self.window:SetHidden(not visible)
    if not visible then return end
    self.title:SetText(Locale:Get("guideTitle"))
    for _, row in ipairs(self.rows) do
        row.title:SetText(Locale:Get(row.titleKey))
        row.description:SetText(Locale:Get(row.descriptionKey))
    end
    self.proceed.label:SetText(Locale:Get("guideOpen"))
    self.disable.label:SetText(Locale:Get("guideDisable"))
    self.hint:SetText(Locale:Get(interactive and "guideHint" or "guideCursorHint"))
    for _, button in ipairs({ self.proceed, self.disable, self.close }) do
        button:SetMouseEnabled(interactive)
    end
end
