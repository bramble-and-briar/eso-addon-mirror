-- The view (/fury): the Command Center's window, in two tabs.
--   Addons    a card per installed Fury addon: what it does, its tiles with their numbers,
--             Open and Settings. Then a card for each Fury addon you don't have yet, with a
--             button to its ESOUI page (this is where "More from Fury" lives now).
--   Settings  the strip's options, and every button and tile with a box: on the strip or not.

local CC = FurysCommandCenter
local T = CC.Theme

local WIDTH, HEIGHT = 820, 660
local MARGIN, GAP = 20, 14
local CARD_W = (WIDTH - 2 * MARGIN - GAP - 16) / 2   -- 16: the scroll bar
local TILE_ROW = 26
local TOP = 98   -- where the tab bodies start
local FALLBACK_GLYPH = "EsoUI/Art/MainMenu/menuBar_collections_up.dds"
local LEVEL_COLOR = { bad = T.BAD, warn = T.WARN, good = T.GOOD }

local win, tabAddons, tabSettings, bodyAddons, bodySettings
local current = "addons"
local cards = {}       -- key -> card control
local checks = {}      -- key -> check box on the Settings tab
local labels = {}      -- key -> section label on the Settings tab

local function Label(name, parent, font, color, text, width)
    local label = WINDOW_MANAGER:GetControlByName(name) or WINDOW_MANAGER:CreateControl(name, parent, CT_LABEL)
    label:SetFont(font)
    T.Paint(label, color)
    if width then label:SetWidth(width) end
    label:SetText(text)
    return label
end

local function SmallButton(name, parent, text, tip, onClick)
    local button = WINDOW_MANAGER:CreateControlFromVirtual(name, parent, "ZO_DefaultButton")
    button:SetDimensions(110, 28)
    button:SetText(text)
    button:SetHandler("OnClicked", onClick)
    T.Tip(button, tip)
    return button
end

------------------------------------------------------------------------------
-- Cards
------------------------------------------------------------------------------
-- The frame of a card: a darker panel with an indigo edge, the addon's icon and name.
local function CardFrame(key, glyph)
    local index = 0
    for _ in pairs(cards) do index = index + 1 end
    local name = "FurysCommandCenterCard" .. (index + 1)
    local child = bodyAddons:GetNamedChild("ScrollChild")
    local card = WINDOW_MANAGER:CreateControl(name, child, CT_CONTROL)
    card:SetWidth(CARD_W)
    local bg = WINDOW_MANAGER:CreateControl("$(parent)Bg", card, CT_BACKDROP)
    bg:SetAnchorFill(card)
    bg:SetEdgeTexture("", 1, 1, 1, 0)
    bg:SetCenterColor(T.STRIPE:UnpackRGBA())
    bg:SetEdgeColor(T.EDGE:UnpackRGBA())
    local icon = WINDOW_MANAGER:CreateControl("$(parent)Icon", card, CT_TEXTURE)
    icon:SetDimensions(36, 36)
    icon:SetAnchor(TOPLEFT, card, TOPLEFT, 10, 8)
    icon:SetTexture(glyph or FALLBACK_GLYPH)
    card.furyIcon = icon
    card.furyTiles = {}
    cards[key] = card
    return card
end

-- A small text link at the bottom of a card ("Open", "Settings"): violet, white on hover.
local function Link(name, parent, text, width, tip, onClick)
    local link = WINDOW_MANAGER:CreateControl(name, parent, CT_BUTTON)
    link:SetFont("$(BOLD_FONT)|14|soft-shadow-thin")
    link:SetNormalFontColor(T.VIOLET:UnpackRGBA())
    link:SetMouseOverFontColor(T.TEXT:UnpackRGBA())
    link:SetPressedFontColor(T.TEXT:UnpackRGBA())
    link:SetText(text)
    link:SetDimensions(width, 22)
    link:SetHandler("OnClicked", onClick)
    T.Tip(link, tip)
    return link
end

-- How many of an addon's lines need you (number > 0), and the most urgent level among them.
local function Needs(entry)
    local busy, worst = 0, nil
    local rank = { good = 1, warn = 2, bad = 3 }
    for _, tile in ipairs(CC.TileList(entry.name)) do
        local n, level = CC.CountOf(tile)
        level = level or "warn"
        if n > 0 and level ~= "good" then
            busy = busy + 1
            if not worst or rank[level] > rank[worst] then worst = level end
        end
    end
    return busy, worst
end

-- A card for an installed addon, status first: one line per thing it watches, each with its
-- number in color (click a line to open it), then small Open and Settings links.
local function AddonCard(entry)
    local key = "addon:" .. entry.name
    local card = cards[key]
    if not card then
        card = CardFrame(key, entry.glyph)
        local name = card:GetName()
        card.furyName = Label(name .. "Name", card, T.FONT_SECTION, T.TEXT, entry.name)
        card.furyName:SetAnchor(LEFT, card.furyIcon, RIGHT, 8, 0)
        card.furyState = Label(name .. "State", card, T.FONT_HEADER, T.GOOD, "")
        card.furyState:SetAnchor(TOPRIGHT, card, TOPRIGHT, -12, 18)
        card.furyNone = Label(name .. "None", card, T.FONT_BODY, T.MUTED,
            "Nothing to report from this addon yet: it will show its alerts here once it is updated.", CARD_W - 24)
        card.furyOpen = Link(name .. "Open", card, "Open", 48, "Opens " .. entry.name .. ".", function()
            entry.open()
        end)
        card.furySettings = Link(name .. "Settings", card, "Settings", 72, "Opens the settings of " .. entry.name .. ".", function()
            if entry.settings then entry.settings() end
        end)
        card.furySettings:SetAnchor(LEFT, card.furyOpen, RIGHT, 16, 0)
    end
    card.furyIcon:SetTexture(entry.glyph or FALLBACK_GLYPH)
    T.Paint(card.furyIcon, T.VIOLET)
    card.furySettings:SetHidden(entry.settings == nil)

    local list = CC.TileList(entry.name)
    local busy, worst = Needs(entry)
    if #list == 0 then
        card.furyState:SetText("")
    elseif busy == 0 then
        card.furyState:SetText("All clear")
        T.Paint(card.furyState, T.GOOD)
    else
        card.furyState:SetText(busy == 1 and "1 needs you" or (busy .. " need you"))
        T.Paint(card.furyState, LEVEL_COLOR[worst] or T.WARN)
    end

    -- one status line per tile: icon, its words, its number; a click opens it
    local y = 52
    card.furyNone:SetHidden(#list > 0)
    if #list == 0 then
        card.furyNone:ClearAnchors()
        card.furyNone:SetAnchor(TOPLEFT, card, TOPLEFT, 12, y)
        y = y + card.furyNone:GetTextHeight() + 4
    end
    for _, row in pairs(card.furyTiles) do row:SetHidden(true) end
    for i, tile in ipairs(list) do
        local row = card.furyTiles[i]
        if not row then
            local rowName = card:GetName() .. "Tile" .. i
            row = WINDOW_MANAGER:CreateControl(rowName, card, CT_BUTTON)
            row:SetDimensions(CARD_W - 24, TILE_ROW)
            local icon = WINDOW_MANAGER:CreateControl("$(parent)Icon", row, CT_TEXTURE)
            icon:SetDimensions(22, 22)
            icon:SetAnchor(LEFT, row, LEFT, 0, 0)
            local count = WINDOW_MANAGER:CreateControl("$(parent)Count", row, CT_LABEL)
            count:SetFont("$(BOLD_FONT)|18|soft-shadow-thin")
            count:SetAnchor(RIGHT, row, RIGHT, -4, 0)
            local text = WINDOW_MANAGER:CreateControl("$(parent)Text", row, CT_LABEL)
            text:SetFont(T.FONT_BODY)
            text:SetAnchor(LEFT, icon, RIGHT, 8, 0)
            text:SetAnchor(RIGHT, count, LEFT, -8, 0)
            text:SetMaxLineCount(1)
            row.furyIcon, row.furyText, row.furyCount = icon, text, count
            row:SetHandler("OnMouseExit", T.HideTip)
            card.furyTiles[i] = row
        end
        row.furyTile = tile
        row:SetHandler("OnClicked", function()
            SCENE_MANAGER:HideTopLevel(win)   -- out of the way of the screen the line opens
            CC.OpenTile(tile)
        end)
        row:SetHandler("OnMouseEnter", function(self)
            local tip = CC.TileTip(tile)
            T.ShowTip(self, tile.name .. (tip and tip ~= "" and ("\n" .. tip) or "") .. "\nClick to open.")
        end)
        local n, level = CC.CountOf(tile)
        local color = n > 0 and (LEVEL_COLOR[level or "warn"] or T.WARN) or T.MUTED
        row.furyIcon:SetTexture(tile.glyph or entry.glyph or FALLBACK_GLYPH)
        row.furyIcon:SetAlpha(n > 0 and 1 or 0.45)
        row.furyText:SetText(CC.TileLine(tile))
        T.Paint(row.furyText, n > 0 and T.TEXT or T.SUB)
        row.furyCount:SetText(n > 0 and tostring(n) or "")
        T.Paint(row.furyCount, color)
        row:ClearAnchors()
        row:SetAnchor(TOPLEFT, card, TOPLEFT, 12, y)
        row:SetHidden(false)
        y = y + TILE_ROW
    end
    card.furyOpen:ClearAnchors()
    card.furyOpen:SetAnchor(TOPLEFT, card, TOPLEFT, 12, y + 6)
    card:SetHeight(y + 6 + 20 + 10)
    card.furyBusy = busy
    card.furyHasTiles = #list > 0
    return card
end

-- A card for a Fury addon that is not installed: what it does and a button to its ESOUI page.
local function MoreCard(more)
    local key = "more:" .. more.global
    local card = cards[key]
    if not card then
        card = CardFrame(key, "/esoui/art/buttons/plus_up.dds")
        local name = card:GetName()
        card.furyName = Label(name .. "Name", card, T.FONT_SECTION, T.SUB, more.name)
        card.furyName:SetAnchor(LEFT, card.furyIcon, RIGHT, 8, 0)
        card.furyAbout = Label(name .. "About", card, T.FONT_BODY, T.MUTED, "", CARD_W - 24)
        card.furyAbout:SetAnchor(TOPLEFT, card, TOPLEFT, 12, 50)
        card.furyGet = SmallButton(name .. "Get", card, "Get it", "Opens the ESOUI page of " .. more.name .. " in your web browser (the game asks first). In Minion, search for " .. more.name .. ".", function()
            RequestOpenUnsafeURL(more.url)
        end)
    end
    T.Paint(card.furyIcon, T.MUTED)
    local about = more.about:gsub("^%l", string.upper)
    card.furyAbout:SetText(about)
    local y = 50 + card.furyAbout:GetTextHeight() + 8
    card.furyGet:ClearAnchors()
    card.furyGet:SetAnchor(TOPLEFT, card, TOPLEFT, 12, y)
    card:SetHeight(y + 28 + 12)
    return card
end

local function LayoutAddons()
    local child = bodyAddons:GetNamedChild("ScrollChild")
    for _, card in pairs(cards) do card:SetHidden(true) end
    local list = {}
    for _, entry in ipairs(CC.AddonList()) do list[#list + 1] = AddonCard(entry) end
    -- the addons that report something first, in their own order
    local withTiles, without = {}, {}
    for _, card in ipairs(list) do
        if card.furyHasTiles then withTiles[#withTiles + 1] = card else without[#without + 1] = card end
    end
    list = withTiles
    for _, card in ipairs(without) do list[#list + 1] = card end

    -- the Fury addons not installed yet (only the public ones; More from Fury)
    local more = {}
    for _, entry in ipairs(T.More()) do
        if _G[entry.global] == nil then more[#more + 1] = MoreCard(entry) end
    end

    local y = 0
    local function Place(group)
        for i = 1, #group, 2 do
            local left, right = group[i], group[i + 1]
            left:ClearAnchors()
            left:SetAnchor(TOPLEFT, child, TOPLEFT, 0, y)
            left:SetHidden(false)
            local h = left:GetHeight()
            if right then
                right:ClearAnchors()
                right:SetAnchor(TOPLEFT, child, TOPLEFT, CARD_W + GAP, y)
                right:SetHidden(false)
                h = zo_max(h, right:GetHeight())
            end
            y = y + h + GAP
        end
    end
    Place(list)
    if #list == 0 then
        local none = Label("FurysCommandCenterNone", child, T.FONT_BODY, T.SUB,
            "No Fury addon has put itself here yet. They will once they are updated.", 2 * CARD_W)
        none:ClearAnchors()
        none:SetAnchor(TOPLEFT, child, TOPLEFT, 0, y)
        y = y + 40
    elseif WINDOW_MANAGER:GetControlByName("FurysCommandCenterNone") then
        WINDOW_MANAGER:GetControlByName("FurysCommandCenterNone"):SetHidden(true)
    end
    local moreTitle = Label("FurysCommandCenterMoreTitle", child, T.FONT_SECTION, T.BLUE, T.MORE_TITLE)
    moreTitle:SetHidden(#more == 0)
    if #more > 0 then
        moreTitle:ClearAnchors()
        moreTitle:SetAnchor(TOPLEFT, child, TOPLEFT, 0, y + 4)
        y = y + 40
        Place(more)
    end
    local help = Label("FurysCommandCenterHelp", child, T.FONT_BODY, T.MUTED,
        "/fury opens this window, /fury strip shows or hides the strip, /fury demo puts test tiles on it. Keys for both: Controls > Keybindings > Fury's Addons.", 2 * CARD_W + GAP)
    help:ClearAnchors()
    help:SetAnchor(TOPLEFT, child, TOPLEFT, 0, y + 4)
end

------------------------------------------------------------------------------
-- Settings tab
------------------------------------------------------------------------------
local OPTIONS = {
    { "shown", "Show the strip", "The small bar with your Fury addons and their tiles. /fury strip and its key do the same as this box." },
    { "across", "A row of icons (off: a column)", "With this on, the icons sit side by side. Off: they are stacked." },
    { "big", "Bigger icons", "With this on, the strip's icons are bigger." },
    { "locked", "Lock the strip in place", "With this on, the strip can't be dragged. Off: drag its violet line to move it." },
    { "combat", "Hide the strip in combat", "With this on, the strip is hidden while you are in combat and comes back afterwards." },
    { "always", "Show the strip without the cursor too", "With this on, the strip stays on screen while you play. Off: it shows only while your cursor is out, which is when you can click it." },
    { "launchers", "A button for each Fury addon", "With this on, the strip starts with one button per Fury addon (left-click opens it, right-click gives its settings). Turn single ones off below." },
    { "quiet", "Hide tiles with nothing to show", "With this on, a tile whose number is 0 leaves the strip until it has something. Off: it stays, dimmed." },
}

local function Check(key, parent, text, tip, getter, setter)
    local check = checks[key]
    if not check then
        local index = 0
        for _ in pairs(checks) do index = index + 1 end
        check = WINDOW_MANAGER:CreateControlFromVirtual("FurysCommandCenterCheck" .. (index + 1), parent, "ZO_CheckButton")
        ZO_CheckButton_SetLabelText(check, text)
        T.Tip(check, tip)
        checks[key] = check
    end
    ZO_CheckButton_SetToggleFunction(check, function(_, checked) setter(checked) end)
    ZO_CheckButton_SetCheckState(check, getter())
    return check
end

local function Section(key, parent, text)
    local label = labels[key]
    if not label then
        local index = 0
        for _ in pairs(labels) do index = index + 1 end
        label = Label("FurysCommandCenterSection" .. (index + 1), parent, T.FONT_SECTION, T.BLUE, text)
        labels[key] = label
    end
    label:SetText(text)
    return label
end

local function LayoutSettings()
    local child = bodySettings:GetNamedChild("ScrollChild")
    for _, check in pairs(checks) do check:SetHidden(true) end
    for _, label in pairs(labels) do label:SetHidden(true) end
    local y = 0
    local function Put(control, x, step)
        control:ClearAnchors()
        control:SetAnchor(TOPLEFT, child, TOPLEFT, x, y)
        control:SetHidden(false)
        y = y + step
    end

    Put(Section("strip", child, "The strip"), 0, 36)
    for _, option in ipairs(OPTIONS) do
        local field = option[1]
        Put(Check("opt:" .. field, child, option[2], option[3],
            function() return CC.saved[field] == true end,
            function(on)
                if field == "shown" then CC.SetStripShown(on) else CC.saved[field] = on; CC.Rebuild() end
            end), 4, 28)
    end
    local reset = WINDOW_MANAGER:GetControlByName("FurysCommandCenterReset")
    if not reset then
        reset = SmallButton("FurysCommandCenterReset", child, "Reset place", "Puts the strip back at the top of the screen, in the middle.", CC.ResetStripPlace)
        reset:SetWidth(140)
    end
    y = y + 6
    Put(reset, 4, 44)

    for _, entry in ipairs(CC.AddonList()) do
        Put(Section("addon:" .. entry.name, child, entry.name), 0, 34)
        Put(Check("launch:" .. entry.name, child, "Its button on the strip",
            "Shows a button for " .. entry.name .. " on the strip (when \"A button for each Fury addon\" is on).",
            function() return CC.saved.hiddenAddons[entry.name] ~= true end,
            function(on) CC.SetLauncherOn(entry, on) end), 4, 28)
        for _, tile in ipairs(CC.TileList(entry.name)) do
            local tip = CC.TileTip(tile)
            Put(Check("tile:" .. tile.id, child, "Tile: " .. tile.name,
                ((tip and tip ~= "") and (tip .. "\n") or "") .. (tile.essential and "On from the start." or "Starts turned off."),
                function() return CC.TileOn(tile) end,
                function(on) CC.SetTileOn(tile, on) end), 4, 28)
        end
        y = y + 8
    end
end

------------------------------------------------------------------------------
-- The window
------------------------------------------------------------------------------
local function ShowTab(which)
    current = which
    T.TabActive(tabAddons, which == "addons")
    T.TabActive(tabSettings, which == "settings")
    bodyAddons:SetHidden(which ~= "addons")
    bodySettings:SetHidden(which ~= "settings")
    if which == "addons" then LayoutAddons() else LayoutSettings() end
end

local function Body(name)
    local body = WINDOW_MANAGER:CreateControlFromVirtual(name, win, "ZO_ScrollContainer")
    body:SetAnchor(TOPLEFT, win, TOPLEFT, MARGIN, TOP)
    body:SetAnchor(BOTTOMRIGHT, win, BOTTOMRIGHT, -MARGIN + 4, -16)
    return body
end

local function Build()
    win = WINDOW_MANAGER:CreateTopLevelWindow("FurysCommandCenterView")
    win:SetHidden(true)
    win:SetDimensions(WIDTH, HEIGHT)
    win:SetMouseEnabled(true)
    win:SetMovable(true)
    win:SetClampedToScreen(true)
    win:SetDrawTier(DT_HIGH)
    win:SetAnchor(CENTER, GuiRoot, CENTER, 0, 0)

    local bg = WINDOW_MANAGER:CreateControl("$(parent)Bg", win, CT_BACKDROP)
    bg:SetAnchorFill(win)
    bg:SetEdgeTexture("", 1, 1, 2, 0)
    local title = WINDOW_MANAGER:CreateControl("$(parent)Title", win, CT_LABEL)
    title:SetAnchor(TOPLEFT, win, TOPLEFT, 52, 10)
    T.Window(win)
    T.SetTitle(win, CC.title, CC.version)

    local close = WINDOW_MANAGER:CreateControlFromVirtual("$(parent)Close", win, "ZO_CloseButton")
    close:SetAnchor(TOPRIGHT, win, TOPRIGHT, -12, 14)
    close:SetHandler("OnClicked", function() SCENE_MANAGER:HideTopLevel(win) end)
    T.CloseTip(close)
    T.Gear(win, close, function() ShowTab("settings") end, "The strip's settings, and which buttons and tiles are on it.")

    tabAddons = T.Tab("$(parent)TabAddons", win)
    tabAddons:SetDimensions(110, 32)
    tabAddons:SetAnchor(TOPLEFT, win, TOPLEFT, MARGIN, 54)
    tabAddons:SetText("Addons")
    tabAddons:SetHandler("OnClicked", function() ShowTab("addons") end)
    T.Tip(tabAddons, "Your Fury addons: what each one has for you, Open and Settings. Then the Fury addons you don't have yet.")
    tabSettings = T.Tab("$(parent)TabSettings", win)
    tabSettings:SetDimensions(110, 32)
    tabSettings:SetAnchor(LEFT, tabAddons, RIGHT, 6, 0)
    tabSettings:SetText("Settings")
    tabSettings:SetHandler("OnClicked", function() ShowTab("settings") end)
    T.Tip(tabSettings, "The strip's settings, and which buttons and tiles are on it.")
    local line = T.Rect("$(parent)TabLine", win, T.EDGE, DL_BACKGROUND, 2)
    line:SetAnchor(TOPLEFT, win, TOPLEFT, MARGIN, 87)
    line:SetAnchor(TOPRIGHT, win, TOPRIGHT, -MARGIN, 87)
    line:SetHeight(1)

    bodyAddons = Body("$(parent)Addons")
    bodySettings = Body("$(parent)Settings")

    SCENE_MANAGER:RegisterTopLevel(win, false)
end

-- Opens the view on a tab ("addons" or "settings"; default: the one last shown).
function CC.OpenView(which)
    if not win then Build() end
    ShowTab(which or current)
    if win:IsHidden() then SCENE_MANAGER:ShowTopLevel(win) end
end

function CC.ToggleView()
    if win and not win:IsHidden() then
        SCENE_MANAGER:HideTopLevel(win)
    else
        CC.OpenView()
    end
end

-- Lays the open tab out again (new registration, a setting, a number changed).
function CC.RefreshView()
    if win and not win:IsHidden() then ShowTab(current) end
end

-- The Addons tab's numbers again (every few seconds while the strip counts).
function CC.RefreshCards()
    if win and not win:IsHidden() and current == "addons" then LayoutAddons() end
end
