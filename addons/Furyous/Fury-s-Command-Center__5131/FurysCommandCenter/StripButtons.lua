-- The strip's buttons: home, one per addon or tile, and Stealth mode, with their menus and tips. See Strip.lua.

local CC = FurysCommandCenter
local T = CC.Theme
local I = CC.stripInner
local FALLBACK_GLYPH, LEVEL_COLOR, buttons = I.FALLBACK_GLYPH, I.LEVEL_COLOR, I.buttons

local Ring

local VIOLET = "|c" .. T.VIOLET:ToHex()   -- the addon's name at the top of a hover text

local function OverTexture(glyph)
    local over, found = string.gsub(glyph, "_up%.dds$", "_over.dds")
    if found > 0 then return over end
    return glyph
end

-- The Fury Night tip box (LibFury). Under a row of icons, beside a column.
local function ShowTip(control, text)
    if CC.saved.across then
        T.ShowTipAt(control, text, TOP, control, BOTTOM, 0, 6)
    else
        T.ShowTipAt(control, text, LEFT, control, RIGHT, 6, 0)
    end
end

local function HideTip()
    T.HideTip()
end

-- Right-click menus
-- After a pick on a strip menu the
-- cursor goes away and you play on, unless the pick opened a window or a menu screen.
local function Item(label, fn)
    AddMenuItem(label, function(...)
        if fn then fn(...) end
        T.BackToGame()
    end)
end

local function StripItems()
    Item("Fury's Command Center", function() CC.OpenView("addons") end)
    Item(GetString(SI_FURYSCOMMANDCENTER_STRIP_AND_TILE_SETTINGS), function() CC.OpenSettings() end)
    Item(CC.saved.locked and (GetString(SI_FURYSCOMMANDCENTER_UNLOCK_THE_STRIP))
        or GetString(SI_FURYSCOMMANDCENTER_LOCK_THE_STRIP_IN_PLACE),
        function()
        CC.saved.locked = not CC.saved.locked
        CC.ApplyStrip()
    end)
    Item(CC.saved.grouped and (GetString(SI_FURYSCOMMANDCENTER_ONE_ICON_PER_TILE)) or GetString(SI_FURYSCOMMANDCENTER_ONE_ICON_PER_ADDON),
        function()
        CC.saved.grouped = not CC.saved.grouped
        CC.Rebuild()
    end)
    Item(CC.saved.across and (GetString(SI_FURYSCOMMANDCENTER_MAKE_IT_A_COLUMN)) or GetString(SI_FURYSCOMMANDCENTER_MAKE_IT_A_ROW),
        function()
        CC.saved.across = not CC.saved.across
        CC.Rebuild()
    end)
    Item(GetString(SI_FURYSCOMMANDCENTER_HIDE_THE_STRIP_FURY_STRIP_BRINGS), function() CC.SetStripShown(false) end)
    -- The tiles hidden until they change come back from here
    local hidden = CC.HiddenCount()
    if hidden > 0 then
        Item(zo_strformat(GetString(SI_FURYSCOMMANDCENTER_SHOW_HIDDEN_TILES), hidden), CC.ShowHiddenTiles)
    end
end

local function AddonMenu(control, entry)
    ClearMenu()
    Item(zo_strformat(GetString(SI_FURYSCOMMANDCENTER_OPEN_ADDON), entry.name), entry.open)
    -- The addon's own choices (entry.menu, e.g. a switch for the whole addon)
    if entry.menu then
        for _, item in ipairs(entry.menu()) do Item(item[1], item[2]) end
    end
    if entry.settings then
        Item(zo_strformat(GetString(SI_FURYSCOMMANDCENTER_ADDON_SETTINGS), entry.name), entry.settings)
    end
    Item(GetString(SI_FURYSCOMMANDCENTER_TAKE_THIS_BUTTON_OFF_THE_STRIP), function() CC.SetLauncherOn(entry, false) end)
    StripItems()
    ShowMenu(control)
end

local function TileMenu(control, tile)
    local entry = CC.addons[tile.addon]
    ClearMenu()
    Item(zo_strformat(GetString(SI_FURYSCOMMANDCENTER_OPEN_TILE), tile.name), function() CC.OpenTile(tile) end)
    -- the tile's own extra choices, e.g. one per guild
    if tile.menu then
        for _, item in ipairs(tile.menu()) do Item(item[1], item[2]) end
    end
    if entry and entry.menu and entry.menu ~= tile.menu then
        for _, item in ipairs(entry.menu()) do Item(item[1], item[2]) end
    end
    if entry and entry.settings then
        Item(zo_strformat(GetString(SI_FURYSCOMMANDCENTER_ADDON_SETTINGS), entry.name), entry.settings)
    end
    if (CC.CountOf(tile)) > 0 then Item(GetString(SI_FURYSCOMMANDCENTER_HIDE_UNTIL_IT_CHANGES), function() CC.HideUntilChanged(
        tile) end) end
    Item(GetString(SI_FURYSCOMMANDCENTER_TAKE_THIS_TILE_OFF_THE_STRIP), function() CC.SetTileOn(tile, false) end)
    StripItems()
    ShowMenu(control)
end

local function HomeMenu(control)
    ClearMenu()
    StripItems()
    ShowMenu(control)
end

-- Buttons
-- Returns the button and whether it was just made (its click and hover code is set then, once).
local function Button(key, glyph)
    local button = buttons[key]
    if button then return button, false end
    local index = 0
    for _ in pairs(buttons) do index = index + 1 end
    button = WINDOW_MANAGER:CreateControl("FurysCommandCenterStripButton" .. (index + 1), I.strip, CT_BUTTON)
    button:EnableMouseButton(MOUSE_BUTTON_INDEX_RIGHT, true)
    button:SetNormalTexture(glyph)
    button:SetMouseOverTexture(OverTexture(glyph))
    local count = WINDOW_MANAGER:CreateControl("$(parent)Count", button, CT_LABEL)
    count:SetAnchor(BOTTOMRIGHT, button, BOTTOMRIGHT, 3, 3)
    count:SetDrawLayer(DL_OVERLAY)
    count:SetDrawLevel(2)
    count:SetFont(T.Font(LibFury.FONT_13))
    count:SetHidden(true)
    -- The number sits on a small dark badge, so it reads on any icon and any background.
    local badge = T.Rect("$(parent)Badge", count, T.VOID, DL_OVERLAY, 1)
    badge:SetAnchor(TOPLEFT, count, TOPLEFT, -4, -1)
    badge:SetAnchor(BOTTOMRIGHT, count, BOTTOMRIGHT, 4, 1)
    badge:SetAlpha(0.88)
    button.furyCount = count
    buttons[key] = button
    return button, true
end

-- With the inbox on, the Command Center's own icon shows how many messages are unread, and a
-- left-click opens the Inbox tab while there are any. On the grouped strip the Command Center has this
-- one icon only.
local function BuiltinEntry()
    if not CC.saved.grouped then return nil end
    return CC.addons[CC.title]
end

local function PaintHome(button)
    local n, worst = CC.UnreadCount(), nil
    local builtin = BuiltinEntry()
    if builtin then
        local needs
        needs, worst = I.GroupCount(builtin)
        n = n + needs
    end
    if button.furyShown == n and button.furyWorst == worst then return end
    button.furyShown, button.furyWorst = n, worst
    local count = button.furyCount
    if n > 0 then
        count:SetText(n > 99 and "99+" or tostring(n))
        T.Paint(count, worst and LEVEL_COLOR[worst] or T.VIOLET)
        count:SetHidden(false)
    else
        count:SetHidden(true)
    end
    Ring(button, worst == "bad")
end

local function HomeButton()
    local button, new = Button("home", T.GLYPH)
    if not new then return button end
    button.furyHome = true
    button:SetHandler("OnClicked", function(self, mouse)
        if mouse == MOUSE_BUTTON_INDEX_RIGHT then
            HomeMenu(self)
        elseif CC.UnreadCount() > 0 then
            CC.OpenView("inbox")
        else
            CC.ToggleView()
        end
    end)
    button:SetHandler("OnMouseEnter", function(self)
        local lines = { VIOLET .. GetString(SI_FURYSCOMMANDCENTER_FURY_S_COMMAND_CENTER),
            GetString(SI_FURYSCOMMANDCENTER_LEFT_CLICK_OPENS_IT_RIGHT_CLICK),
                GetString(SI_FURYSCOMMANDCENTER_DRAG_THE_VIOLET_LINE_TO_MOVE) }
        -- The Command Center's own lines that need you (grouped strip), in words
        local builtin = BuiltinEntry()
        for _, line in ipairs(builtin and I.GroupLines(builtin) or {}) do
            if line.level ~= "good" then
                lines[#lines + 1] = CC.LEVEL[line.level].word .. ": " .. CC.TileLine(line.tile)
            end
        end
        local n = CC.UnreadCount()
        if n > 0 then
            lines[#lines + 1] = string.format(n == 1 and GetString(SI_FURYSCOMMANDCENTER_N_UNREAD_MESSAGE_IN_THE_INBOX)
                or GetString(SI_FURYSCOMMANDCENTER_N_UNREAD_MESSAGES_IN_THE_INBOX), n)
        end
        local shown = 0
        for _, item in ipairs(n > 0 and CC.InboxList() or {}) do
            if item.unread then
                shown = shown + 1
                if shown > 5 then lines[#lines + 1] = "..."; break end
                lines[#lines + 1] = item.text
            end
        end
        ShowTip(self, table.concat(lines, "\n"))
    end)
    button:SetHandler("OnMouseExit", HideTip)
    return button
end

-- What a click does on an addon's icon (a tile or a plain button): Shift+click (either button)
-- gives the menu, right-click opens the addon's settings (the menu when it has none), left-click
-- opens.
local function ClickHint(entry)
    -- An addon with its own menu choices gets the menu on right-click (settings are in it) Shorter
    -- words
    if entry and entry.menu then
        return GetString(SI_FURYSCOMMANDCENTER_LEFT_CLICK_OPENS_RIGHT_CLICK_FOR_2)
    end
    if entry and entry.settings then
        return GetString(SI_FURYSCOMMANDCENTER_LEFT_CLICK_OPENS_RIGHT_CLICK_FOR_3)
    end
    return GetString(SI_FURYSCOMMANDCENTER_LEFT_CLICK_OPENS_RIGHT_CLICK_FOR_2)
end

local function AddonButton(entry)
    local button, new = Button("addon:" .. entry.name, entry.glyph or FALLBACK_GLYPH)
    button.furyEntry = entry   -- the click and hover code reads it from the button
    if not new then return button end
    button:SetHandler("OnClicked", function(self, mouse)
        local entry = self.furyEntry
        if IsShiftKeyDown() or (mouse == MOUSE_BUTTON_INDEX_RIGHT and (entry.menu or not entry.settings)) then
            AddonMenu(self, entry)
        elseif mouse == MOUSE_BUTTON_INDEX_RIGHT then
            entry.settings()
        else
            entry.open()
        end
    end)
    button:SetHandler("OnMouseEnter", function(self)
        local entry = self.furyEntry
        ShowTip(self, VIOLET .. entry.name .. "|r\n" .. ClickHint(entry))
    end)
    button:SetHandler("OnMouseExit", HideTip)
    return button
end

-- The Stealth mode button (LibFury), right after the Command Center's own icon, once you tick "Stealth
-- button on the strip". Left-click turns Stealth on or off. While it is on: a violet ring and the word
-- "on", so it never relies on color alone.
local STEALTH_GLYPH = "EsoUI/Art/Contacts/tabIcon_ignored_up.dds"

local function StealthTip(self)
    local on = LibFury:IsStealth()
    ShowTip(self, VIOLET .. (on and (GetString(SI_FURYSCOMMANDCENTER_STEALTH_MODE_IS_ON)) or GetString(SI_FURYSCOMMANDCENTER_STEALTH_MODE))
        .. "|r\n" ..
        (on and (GetString(SI_FURYSCOMMANDCENTER_HIDDEN_ACCOUNTS_GOLD_AMOUNTS_AND_YOUR))
             or GetString(SI_FURYSCOMMANDCENTER_LEFT_CLICK_TO_HIDE_HIDDEN_ACCOUNTS)) ..
        GetString(SI_FURYSCOMMANDCENTER_RIGHT_CLICK_FOR_THE_STRIP_S))
end

local function StealthButton()
    local button, new = Button("stealth", STEALTH_GLYPH)
    if not new then return button end
    button.furyStealth = true
    local ring = WINDOW_MANAGER:CreateControl("$(parent)StealthRing", button, CT_BACKDROP)
    ring:SetAnchor(TOPLEFT, button, TOPLEFT, -2, -2)
    ring:SetAnchor(BOTTOMRIGHT, button, BOTTOMRIGHT, 2, 2)
    ring:SetEdgeTexture("", 1, 1, 2, 0)
    ring:SetCenterColor(0, 0, 0, 0)
    ring:SetEdgeColor(T.VIOLET:UnpackRGBA())
    ring:SetHidden(true)
    button.furyStealthRing = ring
    button:SetHandler("OnClicked", function(self, mouse)
        if mouse == MOUSE_BUTTON_INDEX_RIGHT then
            HomeMenu(self)
        else
            LibFury:ToggleStealth()
            StealthTip(self)
        end
    end)
    button:SetHandler("OnMouseEnter", StealthTip)
    button:SetHandler("OnMouseExit", HideTip)
    return button
end

local tileKeys = {}   -- tile id -> its key in `buttons`, made once

local function TileKey(id)
    local key = tileKeys[id]
    if not key then
        key = "tile:" .. id
        tileKeys[id] = key
    end
    return key
end

local function TileButton(tile)
    local entry = CC.addons[tile.addon]
    local glyph = tile.glyph or (entry and entry.glyph) or FALLBACK_GLYPH
    local button, new = Button(TileKey(tile.id), glyph)
    button.furyTile = tile   -- the click and hover code reads it from the button
    if not new then return button end
    button:SetHandler("OnClicked", function(self, mouse)
        local tile = self.furyTile
        local owner = CC.addons[tile.addon]
        if IsShiftKeyDown() or (mouse == MOUSE_BUTTON_INDEX_RIGHT and (owner and owner.menu or not (owner and owner.settings))) then
            TileMenu(self, tile)
        elseif mouse == MOUSE_BUTTON_INDEX_RIGHT then
            owner.settings()
        else
            CC.OpenTile(tile)
        end
    end)
    button:SetHandler("OnMouseEnter", function(self)
        -- the addon's name and the clicks on top, so a long tip can't bury them
        local tile = self.furyTile
        local entry = CC.addons[tile.addon]
        local n = CC.CountOf(tile)
        local lines = {}
        if entry then lines[#lines + 1] = VIOLET .. entry.name .. "|r" end
        lines[#lines + 1] = T.VERSION_COLOR .. ClickHint(entry) .. "|r"
        lines[#lines + 1] = tile.name .. ": " .. n
        local tip = CC.TileTip(tile)
        if tip and tip ~= "" then lines[#lines + 1] = tip end
        ShowTip(self, table.concat(lines, "\n"))
    end)
    button:SetHandler("OnMouseExit", HideTip)
    return button
end

-- How many of an addon's lines need you, and the most urgent level among them.
function I.GroupCount(entry)
    local count, worst = 0, nil
    local list = CC.CardTiles(entry)
    for i = 1, #list do
        local n, level = CC.CountOf(list[i])
        level = CC.LEVEL[level] and level or "warn"
        if n > 0 and level ~= "good" then
            count = count + 1
            if not worst or CC.LEVEL[level].rank > CC.LEVEL[worst].rank then worst = level end
        end
    end
    return count, worst
end

-- An addon's lines for the hover list: what needs you, most urgent first, then what is good to know.
function I.GroupLines(entry)
    local lines = {}
    for i, tile in ipairs(CC.CardTiles(entry)) do
        local n, level = CC.CountOf(tile)
        if n > 0 then
            lines[#lines + 1] = { tile = tile, level = CC.LEVEL[level] and level or "warn", position = i }
        end
    end
    table.sort(lines, function(a, b)
        local ra, rb = CC.LEVEL[a.level].rank, CC.LEVEL[b.level].rank
        if ra ~= rb then return ra > rb end
        return a.position < b.position
    end)
    return lines
end

-- The ring and the "!" on an icon with something urgent (made the first time one is needed).
Ring = function(button, on)
    local ring = button.furyRing
    if not ring then
        if not on then return end
        ring = WINDOW_MANAGER:CreateControl("$(parent)Ring", button, CT_BACKDROP)
        ring:SetAnchor(TOPLEFT, button, TOPLEFT, -2, -2)
        ring:SetAnchor(BOTTOMRIGHT, button, BOTTOMRIGHT, 2, 2)
        ring:SetEdgeTexture("", 1, 1, 2, 0)
        ring:SetCenterColor(0, 0, 0, 0)
        ring:SetEdgeColor(T.BAD:UnpackRGBA())
        local bang = WINDOW_MANAGER:CreateControl("$(parent)Bang", button, CT_LABEL)
        bang:SetFont(T.Font(LibFury.FONT_15_THICK))
        bang:SetText("!")
        bang:SetAnchor(CENTER, button, TOPRIGHT, 0, 0)
        bang:SetDrawLayer(DL_OVERLAY)
        bang:SetDrawLevel(2)
        T.Paint(bang, T.BAD)
        local badge = T.Rect("$(parent)Badge", bang, T.VOID, DL_OVERLAY, 1)
        badge:SetAnchor(TOPLEFT, bang, TOPLEFT, -4, 0)
        badge:SetAnchor(BOTTOMRIGHT, bang, BOTTOMRIGHT, 4, 0)
        badge:SetAlpha(0.88)
        button.furyRing, button.furyBang = ring, bang
    end
    ring:SetHidden(not on)
    button.furyBang:SetHidden(not on)
end

-- A soft light that slowly fades in and out around an icon whose tile asks for it (tile.glow, e.g.
-- Guild Toolset anniversaries while someone on the list is online).
local function Glow(button, on) T.Glow(button, on, T.VIOLET) end   -- the theme's accent

-- Whether a tile wants its icon to glow now (only a tile with something on it).
local function TileGlows(tile)
    return tile.glow ~= nil and CC.CountOf(tile) > 0 and tile.glow() == true
end

local function PaintGroup(button)
    local glows = false
    for _, tile in ipairs(CC.CardTiles(button.furyEntry)) do
        if TileGlows(tile) then glows = true break end
    end
    Glow(button, glows)
    local n, worst = I.GroupCount(button.furyEntry)
    if button.furyShown == n and button.furyWorst == worst then return end
    button.furyShown, button.furyWorst = n, worst
    local count = button.furyCount
    if n > 0 then
        count:SetText(n > 99 and "99+" or tostring(n))
        T.Paint(count, LEVEL_COLOR[worst] or T.WARN)
        count:SetHidden(false)
        button:SetAlpha(1)
    else
        count:SetHidden(true)
        button:SetAlpha(0.55)
    end
    Ring(button, worst == "bad")
end

I.AddonMenu, I.Button, I.PaintHome, I.HomeButton, I.ClickHint = AddonMenu, Button, PaintHome, HomeButton, ClickHint
I.AddonButton, I.StealthButton, I.TileKey, I.TileButton, I.Glow = AddonButton, StealthButton, TileKey, TileButton, Glow
I.TileGlows, I.PaintGroup = TileGlows, PaintGroup
