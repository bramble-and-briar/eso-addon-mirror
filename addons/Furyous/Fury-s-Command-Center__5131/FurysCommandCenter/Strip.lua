-- The strip: a small bar you can drag anywhere, as a row or a column.
--   [grip] [Command Center] | [each Fury addon, by name: its tiles, or a plain button if none show]
-- A tile is also its addon's launcher: left-click opens the addon at what the tile counts,
-- right-click opens the addon's settings, Shift+click gives a menu. Plain buttons work the same.
-- Tiles show a number; a tile with nothing to show goes dim (or away, if the player asked).
-- Hidden in combat.
-- 1.0.11: nothing is counted while the strip is out of sight (in combat, in menus), and it is
-- counted the moment it comes back. A button's click and hover code is set once, when the button
-- is made, and its number is only redrawn when it changes.

local CC = FurysCommandCenter
local T = CC.Theme

local SMALL = { icon = 30, pad = 3, grip = 10, font = T.Font("$(ANTIQUE_FONT)|14|thick-outline") }
local BIG = { icon = 42, pad = 5, grip = 12, font = T.Font("$(ANTIQUE_FONT)|18|thick-outline") }
local DIVIDER = 7
local COUNT_EVERY = 3000   -- ms between counts while the strip shows
local FALLBACK_GLYPH = "EsoUI/Art/MainMenu/menuBar_collections_up.dds"
local LEVEL_COLOR = { bad = T.BAD, warn = T.WARN, good = T.GOOD }
local VIOLET = "|c" .. T.VIOLET:ToHex()   -- the addon's name at the top of a hover text

local strip, grip, divider, fragment
local GroupCount, GroupLines, Ring   -- the grouped strip's helpers, made further down (PaintHome uses them)
local buttons = {}     -- key -> button control, made once and reused
local shownList = {}   -- the buttons on the strip right now, in order
local counting = false

local function OverTexture(glyph)
    local over, found = string.gsub(glyph, "_up%.dds$", "_over.dds")
    if found > 0 then return over end
    return glyph
end

-- 1.0.12: the Fury Night tip box (LibFury). Under a row of icons, beside a column.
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

------------------------------------------------------------------------------
-- Right-click menus
------------------------------------------------------------------------------
-- 2026.12.12.01 (Albert: the cursor stayed up after a pick): after a pick on a strip menu the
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
    Item(CC.saved.locked and (GetString(SI_FURYSCOMMANDCENTER_UNLOCK_THE_STRIP)) or GetString(SI_FURYSCOMMANDCENTER_LOCK_THE_STRIP_IN_PLACE), function()
        CC.saved.locked = not CC.saved.locked
        CC.ApplyStrip()
    end)
    Item(CC.saved.grouped and (GetString(SI_FURYSCOMMANDCENTER_ONE_ICON_PER_TILE)) or GetString(SI_FURYSCOMMANDCENTER_ONE_ICON_PER_ADDON), function()
        CC.saved.grouped = not CC.saved.grouped
        CC.Rebuild()
    end)
    Item(CC.saved.across and (GetString(SI_FURYSCOMMANDCENTER_MAKE_IT_A_COLUMN)) or GetString(SI_FURYSCOMMANDCENTER_MAKE_IT_A_ROW), function()
        CC.saved.across = not CC.saved.across
        CC.Rebuild()
    end)
    Item(GetString(SI_FURYSCOMMANDCENTER_HIDE_THE_STRIP_FURY_STRIP_BRINGS), function() CC.SetStripShown(false) end)
    -- 2026.12.21.02 (C1): the tiles hidden until they change come back from here
    local hidden = CC.HiddenCount()
    if hidden > 0 then Item(zo_strformat(GetString(SI_FURYSCOMMANDCENTER_SHOW_HIDDEN_TILES), hidden), CC.ShowHiddenTiles) end
end

local function AddonMenu(control, entry)
    ClearMenu()
    Item(zo_strformat(GetString(SI_FURYSCOMMANDCENTER_OPEN_ADDON), entry.name), entry.open)
    -- 1.0.28: the addon's own choices (entry.menu, e.g. a switch for the whole addon)
    if entry.menu then
        for _, item in ipairs(entry.menu()) do Item(item[1], item[2]) end
    end
    if entry.settings then Item(zo_strformat(GetString(SI_FURYSCOMMANDCENTER_ADDON_SETTINGS), entry.name), entry.settings) end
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
    if entry and entry.settings then Item(zo_strformat(GetString(SI_FURYSCOMMANDCENTER_ADDON_SETTINGS), entry.name), entry.settings) end
    -- 2026.12.21.02 (C1)
    if (CC.CountOf(tile)) > 0 then Item(GetString(SI_FURYSCOMMANDCENTER_HIDE_UNTIL_IT_CHANGES), function() CC.HideUntilChanged(tile) end) end
    Item(GetString(SI_FURYSCOMMANDCENTER_TAKE_THIS_TILE_OFF_THE_STRIP), function() CC.SetTileOn(tile, false) end)
    StripItems()
    ShowMenu(control)
end

local function HomeMenu(control)
    ClearMenu()
    StripItems()
    ShowMenu(control)
end

------------------------------------------------------------------------------
-- Buttons
------------------------------------------------------------------------------
-- Returns the button and whether it was just made (its click and hover code is set then, once).
local function Button(key, glyph)
    local button = buttons[key]
    if button then return button, false end
    local index = 0
    for _ in pairs(buttons) do index = index + 1 end
    button = WINDOW_MANAGER:CreateControl("FurysCommandCenterStripButton" .. (index + 1), strip, CT_BUTTON)
    button:EnableMouseButton(MOUSE_BUTTON_INDEX_RIGHT, true)
    button:SetNormalTexture(glyph)
    button:SetMouseOverTexture(OverTexture(glyph))
    local count = WINDOW_MANAGER:CreateControl("$(parent)Count", button, CT_LABEL)
    count:SetAnchor(BOTTOMRIGHT, button, BOTTOMRIGHT, 3, 3)
    count:SetDrawLayer(DL_OVERLAY)
    count:SetDrawLevel(2)
    count:SetFont(T.Font(LibFury.FONT_13))
    count:SetHidden(true)
    -- 1.0.12: the number sits on a small dark badge, so it reads on any icon and any background.
    local badge = T.Rect("$(parent)Badge", count, T.VOID, DL_OVERLAY, 1)
    badge:SetAnchor(TOPLEFT, count, TOPLEFT, -4, -1)
    badge:SetAnchor(BOTTOMRIGHT, count, BOTTOMRIGHT, 4, 1)
    badge:SetAlpha(0.88)
    button.furyCount = count
    buttons[key] = button
    return button, true
end

-- 1.0.8: with the inbox on, the Command Center's own icon shows how many messages are unread,
-- and a left-click opens the Inbox tab while there are any.
-- 1.0.27: on the grouped strip the Command Center has this one icon only. It also counts the
-- Command Center's own lines that need you (bag, repair, weapon charge, mail), with the ring and
-- "!" when one is urgent, as the other addons' icons do.
local function BuiltinEntry()
    if not CC.saved.grouped then return nil end
    return CC.addons[CC.title]
end

local function PaintHome(button)
    local n, worst = CC.UnreadCount(), nil
    local builtin = BuiltinEntry()
    if builtin then
        local needs
        needs, worst = GroupCount(builtin)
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
        local lines = { VIOLET .. GetString(SI_FURYSCOMMANDCENTER_FURY_S_COMMAND_CENTER), GetString(SI_FURYSCOMMANDCENTER_LEFT_CLICK_OPENS_IT_RIGHT_CLICK), GetString(SI_FURYSCOMMANDCENTER_DRAG_THE_VIOLET_LINE_TO_MOVE) }
        -- 1.0.27: the Command Center's own lines that need you (grouped strip), in words
        local builtin = BuiltinEntry()
        if builtin then
            for _, line in ipairs(GroupLines(builtin)) do
                if line.level ~= "good" then
                    lines[#lines + 1] = CC.LEVEL[line.level].word .. ": " .. CC.TileLine(line.tile)
                end
            end
        end
        local n = CC.UnreadCount()
        if n > 0 then
            lines[#lines + 1] = string.format(n == 1 and GetString(SI_FURYSCOMMANDCENTER_N_UNREAD_MESSAGE_IN_THE_INBOX) or GetString(SI_FURYSCOMMANDCENTER_N_UNREAD_MESSAGES_IN_THE_INBOX), n)
            local shown = 0
            for _, item in ipairs(CC.InboxList()) do
                if item.unread then
                    shown = shown + 1
                    if shown > 5 then lines[#lines + 1] = "..."; break end
                    lines[#lines + 1] = item.text
                end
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
    -- 1.0.28: an addon with its own menu choices gets the menu on right-click (settings are in it)
    -- 1.0.29: shorter words
    if entry and entry.menu then return GetString(SI_FURYSCOMMANDCENTER_LEFT_CLICK_OPENS_RIGHT_CLICK_FOR_2) end
    if entry and entry.settings then return GetString(SI_FURYSCOMMANDCENTER_LEFT_CLICK_OPENS_RIGHT_CLICK_FOR_3) end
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

------------------------------------------------------------------------------
-- 1.0.30: the Stealth mode button (LibFury), right after the Command Center's own icon, once you
-- tick "Stealth button on the strip". Left-click turns Stealth on or off. While it is on: a violet
-- ring and the word "on", so it never relies on color alone.
------------------------------------------------------------------------------
local STEALTH_GLYPH = "EsoUI/Art/Contacts/tabIcon_ignored_up.dds"

local function PaintStealth(button)
    local on = LibFury:IsStealth()
    local count = button.furyCount
    if on then
        count:SetText(GetString(SI_FURYSCOMMANDCENTER_ON))
        T.Paint(count, T.VIOLET)
    end
    count:SetHidden(not on)
    button.furyStealthRing:SetHidden(not on)
end

local function StealthTip(self)
    local on = LibFury:IsStealth()
    ShowTip(self, VIOLET .. (on and (GetString(SI_FURYSCOMMANDCENTER_STEALTH_MODE_IS_ON)) or GetString(SI_FURYSCOMMANDCENTER_STEALTH_MODE)) .. "|r\n" ..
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

------------------------------------------------------------------------------
-- 1.0.21: the grouped strip (Settings > Addons > Fury's Command Center > The strip > "One icon
-- per addon"; off until turned on). One icon per Fury addon with the number of its lines that
-- need you (the same lines as the Bridge's "Needs you", whether or not their tile is on the
-- strip). An addon with something urgent gets a ring and a "!", so it never depends on color.
-- Hovering an icon lists that addon's lines, each with its button.
------------------------------------------------------------------------------
local BUILTIN_GLYPH = "EsoUI/Art/MainMenu/menuBar_character_up.dds"   -- the Command Center's own tiles: you

-- How many of an addon's lines need you, and the most urgent level among them.
GroupCount = function(entry)
    local count, worst = 0, nil
    local list = CC.CardTiles(entry)
    for i = 1, #list do
        local n, level = CC.CountOf(list[i])
        if n > 0 then
            level = CC.LEVEL[level] and level or "warn"
            if level ~= "good" then
                count = count + 1
                if not worst or CC.LEVEL[level].rank > CC.LEVEL[worst].rank then worst = level end
            end
        end
    end
    return count, worst
end

-- An addon's lines for the hover list: what needs you, most urgent first, then what is good to know.
GroupLines = function(entry)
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

-- 2026.12.11.04 (Albert): a soft light that slowly fades in and out around an icon whose tile
-- asks for it (tile.glow, e.g. Guild Toolset anniversaries while someone on the list is online).
-- One small game animation, made the first time it's needed, and stopped whenever the tile
-- stops asking, the icon leaves the strip, or the strip goes out of sight.
local GLOW_MS = 1300
local function Glow(button, on)
    local glow = button.furyGlow
    if not glow then
        if not on then return end
        glow = WINDOW_MANAGER:CreateControl("$(parent)Glow", button, CT_BACKDROP)
        glow:SetAnchor(TOPLEFT, button, TOPLEFT, -3, -3)
        glow:SetAnchor(BOTTOMRIGHT, button, BOTTOMRIGHT, 3, 3)
        glow:SetEdgeTexture("", 1, 1, 2, 0)
        glow:SetCenterColor(0, 0, 0, 0)
        glow:SetEdgeColor(T.VIOLET:UnpackRGBA())   -- 2026.12.19.05: the theme's accent
        local timeline = ANIMATION_MANAGER:CreateTimeline()
        local fade = timeline:InsertAnimation(ANIMATION_ALPHA, glow, 0)
        fade:SetAlphaValues(0.1, 0.9)
        fade:SetDuration(GLOW_MS)
        fade:SetEasingFunction(ZO_EaseInOutQuadratic)
        timeline:SetPlaybackType(ANIMATION_PLAYBACK_PING_PONG, LOOP_INDEFINITELY)
        button.furyGlow, button.furyGlowAnim = glow, timeline
    end
    on = on == true
    if button.furyGlowOn == on then return end
    button.furyGlowOn = on
    glow:SetHidden(not on)
    if on then button.furyGlowAnim:PlayFromStart() else button.furyGlowAnim:Stop() end
end

-- Whether a tile wants its icon to glow now (only a tile with something on it).
local function TileGlows(tile)
    return tile.glow ~= nil and CC.CountOf(tile) > 0 and tile.glow() == true
end

local function StopGlows()
    for _, button in pairs(buttons) do Glow(button, false) end
end

local function PaintGroup(button)
    local glows = false
    for _, tile in ipairs(CC.CardTiles(button.furyEntry)) do
        if TileGlows(tile) then glows = true break end
    end
    Glow(button, glows)
    local n, worst = GroupCount(button.furyEntry)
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

-- The hover list --------------------------------------------------------------
local FLY_W, FLY_ROW, FLY_MOST = 440, 30, 8
local fly, flyOwner
local flyRows = {}

-- Is the cursor over this control (or within `pad` of it)?
local function Over(control, pad)
    local x, y = GetUIMousePosition()
    return x >= control:GetLeft() - pad and x <= control:GetRight() + pad
        and y >= control:GetTop() - pad and y <= control:GetBottom() + pad
end

local function HideFlyout()
    if not fly or fly:IsHidden() then return end
    EVENT_MANAGER:UnregisterForUpdate("FurysCommandCenterFly")
    fly:SetHidden(true)
    flyOwner = nil
end

local function FlyClicked(self)
    local tile = self:GetParent().furyTile
    HideFlyout()
    CC.RunTile(tile)
end

local function FlyButtonEntered(self)
    local tile = self:GetParent().furyTile
    local tip = tile.action and tile.action.tip or CC.TileTip(tile)
    T.ShowTipAt(self, (tip and tip ~= "") and tip or zo_strformat(GetString(SI_FURYSCOMMANDCENTER_OPENS_NAME), tile.name), LEFT, self, RIGHT, 8, 0)
end

local function FlyRow(i)
    local row = flyRows[i]
    if row then return row end
    row = WINDOW_MANAGER:CreateControl("FurysCommandCenterFlyRow" .. i, fly, CT_CONTROL)
    row:SetDimensions(FLY_W - 24, FLY_ROW)
    row:SetAnchor(TOPLEFT, fly, TOPLEFT, 12, 40 + (i - 1) * FLY_ROW)
    local icon = WINDOW_MANAGER:CreateControl("$(parent)Icon", row, CT_TEXTURE)
    icon:SetDimensions(20, 20)
    icon:SetAnchor(LEFT, row, LEFT, 0, 0)
    local word = WINDOW_MANAGER:CreateControl("$(parent)Word", row, CT_LABEL)
    word:SetFont(T.FONT_SMALL)
    word:SetAnchor(LEFT, icon, RIGHT, 4, 0)
    local button = T.SkinButton(WINDOW_MANAGER:CreateControlFromVirtual("$(parent)Do", row, "ZO_DefaultButton"))
    button:SetDimensions(72, 26)
    button:SetAnchor(RIGHT, row, RIGHT, 0, 0)
    button:SetHandler("OnClicked", FlyClicked)
    button:SetHandler("OnMouseEnter", FlyButtonEntered)
    button:SetHandler("OnMouseExit", T.HideTip)
    local text = WINDOW_MANAGER:CreateControl("$(parent)Text", row, CT_LABEL)
    text:SetFont(T.FONT_BODY)
    T.Paint(text, T.TEXT)
    text:SetAnchor(LEFT, row, LEFT, 86, 0)
    text:SetAnchor(RIGHT, row, RIGHT, -80, 0)
    text:SetMaxLineCount(1)
    text:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
    row.furyIcon, row.furyWord, row.furyDo, row.furyTextLabel = icon, word, button, text
    flyRows[i] = row
    return row
end

local function BuildFlyout()
    fly = WINDOW_MANAGER:CreateTopLevelWindow("FurysCommandCenterFly")
    fly:SetHidden(true)
    fly:SetMouseEnabled(true)
    fly:SetClampedToScreen(true)
    fly:SetDrawTier(DT_HIGH)
    fly:SetWidth(FLY_W)
    local bg = WINDOW_MANAGER:CreateControl("$(parent)Bg", fly, CT_BACKDROP)
    bg:SetAnchorFill(fly)
    bg:SetEdgeTexture("", 1, 1, 1, 0)
    bg:SetCenterColor(T.PANEL.r, T.PANEL.g, T.PANEL.b, 0.96)
    bg:SetEdgeColor(T.EDGE:UnpackRGBA())
    local name = WINDOW_MANAGER:CreateControl("$(parent)Name", fly, CT_LABEL)
    name:SetFont(T.FONT_HEADER)
    T.Paint(name, T.BLUE)
    name:SetAnchor(TOPLEFT, fly, TOPLEFT, 12, 10)
    local state = WINDOW_MANAGER:CreateControl("$(parent)State", fly, CT_LABEL)
    state:SetFont(T.FONT_SMALL)
    state:SetAnchor(TOPRIGHT, fly, TOPRIGHT, -12, 13)
    local foot = WINDOW_MANAGER:CreateControl("$(parent)Foot", fly, CT_LABEL)
    foot:SetFont(T.FONT_SMALL)
    T.Paint(foot, T.MUTED)
    foot:SetAnchor(BOTTOMLEFT, fly, BOTTOMLEFT, 12, -8)
    foot:SetWidth(FLY_W - 24)
    fly.furyName, fly.furyState, fly.furyFoot = name, state, foot
end

local function FillFlyout(entry)
    local lines = GroupLines(entry)
    local needs, worst = GroupCount(entry)
    fly.furyName:SetText(entry.name)
    if needs > 0 then
        fly.furyState:SetText(needs == 1 and (GetString(SI_FURYSCOMMANDCENTER_N1_NEEDS_YOU)) or zo_strformat(GetString(SI_FURYSCOMMANDCENTER_N_NEED_YOU), tostring(needs)))
        T.Paint(fly.furyState, LEVEL_COLOR[worst] or T.WARN)
    else
        fly.furyState:SetText(#CC.CardTiles(entry) > 0 and (GetString(SI_FURYSCOMMANDCENTER_ALL_CLEAR)) or "")
        T.Paint(fly.furyState, T.GOOD)
    end
    local shown = zo_min(#lines, FLY_MOST)
    for i = 1, zo_max(shown, #flyRows) do
        local row = FlyRow(i)
        local line = lines[i]
        if i > shown then
            row:SetHidden(true)
        else
            local level = CC.LEVEL[line.level]
            row.furyTile = line.tile
            row.furyIcon:SetTexture(level.icon)
            T.Paint(row.furyIcon, level.color)
            row.furyWord:SetText(level.word)
            T.Paint(row.furyWord, level.color)
            row.furyTextLabel:SetText(CC.TileLine(line.tile))
            row.furyDo:SetText(CC.ActionName(line.tile))
            row:SetHidden(false)
        end
    end
    local hint = ClickHint(entry)
    if #lines > shown then hint = zo_strformat(GetString(SI_FURYSCOMMANDCENTER_AND_N_MORE_IN_THE_COMMAND_CENTER_WINDOW), tostring(#lines - shown), hint) end
    fly.furyFoot:SetText(hint)
    fly:SetHeight(40 + shown * FLY_ROW + 10 + fly.furyFoot:GetTextHeight() + 8)
end

local function ShowFlyout(button)
    if not fly then BuildFlyout() end
    T.HideTip()
    flyOwner = button
    FillFlyout(button.furyEntry)
    fly:ClearAnchors()
    if CC.saved.across then
        fly:SetAnchor(TOPLEFT, button, BOTTOMLEFT, -4, 6)
    else
        fly:SetAnchor(TOPLEFT, button, TOPRIGHT, 6, -4)
    end
    fly:SetHidden(false)
    -- it stays while the cursor is on the icon or on the list (the small gap between them counts)
    EVENT_MANAGER:RegisterForUpdate("FurysCommandCenterFly", 150, function()
        if not flyOwner or strip:IsHidden() or flyOwner:IsHidden() or not (Over(flyOwner, 8) or Over(fly, 8)) then HideFlyout() end
    end)
end

local function GroupButton(entry)
    local button, new = Button("group:" .. entry.name, entry.builtin and BUILTIN_GLYPH or entry.glyph or FALLBACK_GLYPH)
    button.furyEntry = entry
    button.furyGroup = true
    if not new then return button end
    button:SetHandler("OnClicked", function(self, mouse)
        local entry = self.furyEntry
        HideFlyout()
        if IsShiftKeyDown() or (mouse == MOUSE_BUTTON_INDEX_RIGHT and (entry.menu or not entry.settings)) then
            AddonMenu(self, entry)
        elseif mouse == MOUSE_BUTTON_INDEX_RIGHT then
            entry.settings()
        else
            entry.open()
        end
    end)
    button:SetHandler("OnMouseEnter", ShowFlyout)
    return button
end

-- 1.0.21: the most urgent line of all, in words, at the end of a grouped row (a setting).
local words

local function TopWords()
    local first = CC.BridgeNeeds()[1]
    if first and first.level ~= "good" then return first.text, LEVEL_COLOR[first.level] or T.WARN end
    return GetString(SI_FURYSCOMMANDCENTER_ALL_CLEAR), T.MUTED
end

local function PaintWords()
    if not words or words:IsHidden() then return end
    local text, color = TopWords()
    if words.furyText ~= text or words.furyColor ~= color then
        words.furyText, words.furyColor = text, color
        words:SetText(text)
        T.Paint(words, color)
    end
end

------------------------------------------------------------------------------
-- Counting: every few seconds while the strip shows, and at once on CC:Changed.
------------------------------------------------------------------------------
local Layout

local function PaintTile(button)
    Glow(button, TileGlows(button.furyTile))
    local n, level = CC.CountOf(button.furyTile)
    local color = LEVEL_COLOR[level or "warn"] or T.WARN
    -- drawn again only when the number or its color changed
    if button.furyShown ~= n or button.furyColor ~= color then
        button.furyShown, button.furyColor = n, color
        local count = button.furyCount
        if n > 0 then
            count:SetText(n > 999 and "999+" or tostring(n))
            T.Paint(count, color)
            count:SetHidden(false)
            button:SetAlpha(1)
        else
            count:SetHidden(true)
            button:SetAlpha(0.4)
        end
    end
    return n > 0
end

-- 2026.12.22.02 (Albert Q243 A2, the freeze at login): the strip's first counts are worked out one
-- icon per step after it is built, not all in the frame the world shows. While that runs, the
-- regular counting waits.
-- 2026.12.22.03: every layout counts in steps, not only the first. Each addon that registers a
-- tile when the world shows lays the strip out again, and those layouts counted every icon at
-- once (1.3 s in the frame the world shows). A newer layout ends the older run (run number).
local stepping = false
local stepTask
local stepRun = 0

local function PaintInSteps()
    local list, i = shownList, 0
    stepRun = stepRun + 1
    local run = stepRun
    stepping = true
    stepTask = stepTask or LibAsync:Create("FurysCommandCenterFirstCounts")
    stepTask:Call(function()
        if run ~= stepRun then return false end
        i = i + 1
        local button = list[i]
        if list ~= shownList or not button then
            stepping = false
            PaintWords()
            return false
        end
        if button.furyTile then PaintTile(button) elseif button.furyGroup then PaintGroup(button)
        elseif button.furyStealth then PaintStealth(button) end
        return true
    end)
end

-- Counts the tiles on the strip. Returns true when a tile went from something to nothing (or
-- back) while quiet tiles are hidden, so the strip has to be laid out again.
local function CountAll(onlyId)
    if not strip or stepping then return end
    if buttons.home then PaintHome(buttons.home) end
    local relayout = false
    for _, button in ipairs(shownList) do
        local tile = button.furyTile
        if tile and (onlyId == nil or tile.id == onlyId) then
            local busy = PaintTile(button)
            if CC.saved.quiet and not busy then relayout = true end
        elseif button.furyGroup then
            PaintGroup(button)
        end
    end
    PaintWords()
    if CC.saved.quiet and not CC.saved.grouped and not relayout then   -- one icon per addon has no tile buttons to bring back
        -- a hidden quiet tile may have something now
        for _, tile in ipairs(CC.TileList()) do
            if CC.TileOn(tile) and (onlyId == nil or tile.id == onlyId) then
                local button = buttons[TileKey(tile.id)]
                if not (button and not button:IsHidden()) and CC.CountOf(tile) > 0 then relayout = true end
            end
        end
    end
    if relayout then Layout() end
end

-- The unread number on the Command Center's icon again (the Inbox tab was just read).
function CC.RepaintHome()
    if strip and buttons.home then PaintHome(buttons.home) end
end

function CC.Recount(id)
    CountAll(id)
    if CC.RefreshView then CC.RefreshView() end
end

local StopCounting

-- 1.0.23: the timer itself only runs while the strip or the window is on screen. Before, it
-- kept ticking every 3 seconds while both were hidden and only skipped the counting.
-- 2026.12.23.03 (full review X2-2, Albert: "Do it"): the regular count went through every tile
-- of every addon in one frame, every 3 seconds and each time the strip came back on screen (the
-- end of a fight, closing the map or a menu). It goes round in small steps now: a pass starts
-- every 3 seconds and counts PASS_STEP tiles each quarter second, so no frame carries them all
-- and a number is still only a few seconds old. A count somebody asks for (CC.Recount, a click,
-- a setting) is still done at once.
local PASS_TICK, PASS_STEP = 250, 3
local pass            -- the pass under way: { list, i, hidden, relayout }
local passAt = -100000  -- when the last pass started (frame time, ms)

local function StartPass()
    passAt = GetFrameTimeMilliseconds()
    pass = { list = shownList, i = 0, relayout = false }
    if buttons.home then PaintHome(buttons.home) end
    if CC.ViewOpen() then CC.RefreshCards() end
end

local function PassStep()
    if not strip or stepping then return end
    if not pass then return end
    if pass.list ~= shownList then StartPass() end   -- the strip was laid out again meanwhile
    local quiet = CC.saved.quiet
    local done = 0
    -- first the buttons on the strip
    while done < PASS_STEP and pass.i < #pass.list do
        pass.i = pass.i + 1
        local button = pass.list[pass.i]
        if button.furyTile then
            local busy = PaintTile(button)
            if quiet and not busy then pass.relayout = true end
            done = done + 1
        elseif button.furyGroup then
            PaintGroup(button)
            done = done + 1
        end
    end
    if pass.i < #pass.list then return end
    -- then, with quiet tiles hidden: a hidden tile may have something now
    if quiet and not CC.saved.grouped and not pass.relayout then
        pass.hidden = pass.hidden or { tiles = CC.TileList(), i = 0 }
        local h = pass.hidden
        while done < PASS_STEP and h.i < #h.tiles do
            h.i = h.i + 1
            local tile = h.tiles[h.i]
            if CC.TileOn(tile) then
                local button = buttons[TileKey(tile.id)]
                if not (button and not button:IsHidden()) then
                    if CC.CountOf(tile) > 0 then pass.relayout = true end
                    done = done + 1
                end
            end
        end
        if h.i < #h.tiles and not pass.relayout then return end
    end
    local relayout = pass.relayout
    pass = nil
    PaintWords()
    if relayout then Layout() end
end

local function StartCounting()
    if counting then return end
    counting = true
    EVENT_MANAGER:RegisterForUpdate("FurysCommandCenterCount", PASS_TICK, function()
        if strip:IsHidden() and not CC.ViewOpen() then
            StopCounting()   -- nobody can see a number: the timer goes away until one shows again
            return
        end
        if not pass and GetFrameTimeMilliseconds() - passAt >= COUNT_EVERY then StartPass() end
        PassStep()
    end)
end

StopCounting = function()
    if not counting then return end
    counting = false
    pass = nil
    EVENT_MANAGER:UnregisterForUpdate("FurysCommandCenterCount")
end

-- Starts or stops the timer to match what is on screen. `stripShowing` is given by the strip's
-- own show and hide (its control may not have changed yet at that moment).
function CC.SyncCounting(stripShowing)
    if not strip then return end
    if stripShowing == nil then stripShowing = not strip:IsHidden() end
    if stripShowing or CC.ViewOpen() then StartCounting() else StopCounting() end
end

------------------------------------------------------------------------------
-- Layout
------------------------------------------------------------------------------
Layout = function()
    if not strip then return end
    local size = CC.saved.big and BIG or SMALL
    local across = CC.saved.across
    for _, button in pairs(buttons) do button:SetHidden(true) end
    StopGlows()   -- the icons still on the strip start theirs again when counted below
    shownList = {}

    shownList[1] = HomeButton()
    local firstTile = 2
    if CC.saved.stealthButton then   -- 1.0.30
        shownList[2] = StealthButton()
        firstTile = 3
    end
    local grouped = CC.saved.grouped
    -- 1.0.21, grouped: one icon per addon that has tiles (or may have a plain button)
    for _, entry in ipairs(grouped and CC.AddonList() or {}) do
        local has = #CC.CardTiles(entry) > 0
        -- 1.0.27: not the Command Center's own card: its lines count on the home icon instead,
        -- so the Command Center has one icon on the strip, the first one
        if not entry.builtin and (has or CC.LauncherOn(entry)) then shownList[#shownList + 1] = GroupButton(entry) end
    end
    -- each addon by name: its tiles on the strip, which are its way in, or else its plain button
    for _, entry in ipairs(grouped and {} or CC.AddonList()) do
        local any = false
        for _, tile in ipairs(CC.TileList(entry.name)) do
            if CC.TileOn(tile) and (not CC.saved.quiet or CC.CountOf(tile) > 0) then
                shownList[#shownList + 1] = TileButton(tile)
                any = true
            end
        end
        -- (the Command Center's own card has the home icon already, so no plain button)
        if not any and CC.LauncherOn(entry) and not entry.builtin then shownList[#shownList + 1] = AddonButton(entry) end
    end
    local hasTiles = #shownList >= firstTile

    -- place them along the strip
    local at = size.pad + size.grip + size.pad
    for i, button in ipairs(shownList) do
        if i == firstTile and firstTile > 1 then
            divider:ClearAnchors()
            if across then
                divider:SetDimensions(1, size.icon - 6)
                divider:SetAnchor(LEFT, strip, LEFT, at + (DIVIDER - 1) / 2, 0)
            else
                divider:SetDimensions(size.icon - 6, 1)
                divider:SetAnchor(TOP, strip, TOP, 0, at + (DIVIDER - 1) / 2)
            end
            at = at + DIVIDER
        end
        button:SetDimensions(size.icon, size.icon)
        button:ClearAnchors()
        if across then
            button:SetAnchor(LEFT, strip, LEFT, at, 0)
        else
            button:SetAnchor(TOP, strip, TOP, 0, at)
        end
        button.furyCount:SetFont(size.font)
        button.furyCount:SetHidden(true)
        button:SetAlpha(1)
        button.furyShown, button.furyColor, button.furyWorst = nil, nil, nil   -- so the count below is drawn
        button:SetHidden(false)
        at = at + size.icon + size.pad
    end
    divider:SetHidden(not (hasTiles and firstTile > 1))

    -- 1.0.21: the top item in words, after the last icon of a grouped row
    local showWords = grouped and across and CC.saved.stripWords == true
    if showWords and not words then
        words = WINDOW_MANAGER:CreateControl("$(parent)Words", strip, CT_LABEL)
        words:SetFont(T.FONT_SMALL)
        words:SetMaxLineCount(1)
        words:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
        words:SetWidth(240)
    end
    if words then
        words:SetHidden(not showWords)
        if showWords then
            words:ClearAnchors()
            words:SetAnchor(LEFT, strip, LEFT, at + 6, 0)
            at = at + 6 + 240 + size.pad
        end
    end

    local long, short = at, size.icon + 2 * size.pad
    grip:ClearAnchors()
    if across then
        strip:SetDimensions(long, short)
        grip:SetAnchor(TOPLEFT, strip, TOPLEFT, size.pad + (size.grip - 3) / 2, size.pad + 2)
        grip:SetAnchor(BOTTOMRIGHT, strip, BOTTOMLEFT, size.pad + (size.grip + 3) / 2, -size.pad - 2)
    else
        strip:SetDimensions(short, long)
        grip:SetAnchor(TOPLEFT, strip, TOPLEFT, size.pad + 2, size.pad + (size.grip - 3) / 2)
        grip:SetAnchor(BOTTOMRIGHT, strip, TOPRIGHT, -size.pad - 2, size.pad + (size.grip + 3) / 2)
    end

    -- counts, without laying out again (in steps, see PaintInSteps)
    PaintInSteps()
    HideFlyout()
    PaintHome(shownList[1])
end

-- 2026.12.12.02: true while Move my windows (shared by all Fury addons, LibFury) is up: a locked
-- strip can be dragged then too, and locks again after.
local movingAll = false

-- Puts the saved settings on the strip.
function CC.ApplyStrip()
    if not strip then return end
    local saved = CC.saved
    strip:SetMovable(movingAll or not saved.locked)
    fragment:SetHiddenForReason("off", not saved.shown)
    fragment:SetHiddenForReason("combat", saved.combat and IsUnitInCombat("player"))
    if saved.always then
        HUD_SCENE:AddFragment(fragment)
    else
        HUD_SCENE:RemoveFragment(fragment)
    end
    CC.SyncCounting()
end

-- Lays the strip out again after something was registered or a setting changed.
function CC.Rebuild()
    if not strip then return end
    Layout()
    CC.ApplyStrip()
    if CC.RefreshView then CC.RefreshView() end
end

function CC.SetStripShown(on)
    CC.saved.shown = on
    CC.ApplyStrip()
    if CC.RefreshView then CC.RefreshView() end
    if on then
        CC.Chat(GetString(SI_FURYSCOMMANDCENTER_STRIP_ON_FURY_STRIP_HIDES_IT))
    else
        CC.Chat(GetString(SI_FURYSCOMMANDCENTER_STRIP_OFF_FURY_STRIP_OR_THE))
    end
end

function CC.ToggleStrip()
    CC.StartStrip()
    CC.SetStripShown(not CC.saved.shown)
end

function CC.ResetStripPlace()
    CC.saved.x, CC.saved.y = nil, nil
    if not strip then return end
    strip:ClearAnchors()
    strip:SetAnchor(TOP, GuiRoot, TOP, 0, 100)
end

local function Build()
    strip = WINDOW_MANAGER:CreateTopLevelWindow("FurysCommandCenterStrip")
    strip:SetHidden(true)
    strip:SetMouseEnabled(true)
    strip:SetClampedToScreen(true)
    local saved = CC.saved
    if saved.x and saved.y then
        strip:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, saved.x, saved.y)
    else
        strip:SetAnchor(TOP, GuiRoot, TOP, 0, 100)
    end
    strip:SetHandler("OnMoveStop", function(self)
        CC.saved.x, CC.saved.y = self:GetLeft(), self:GetTop()
    end)

    local bg = WINDOW_MANAGER:CreateControl("$(parent)Bg", strip, CT_BACKDROP)
    bg:SetAnchorFill(strip)
    bg:SetEdgeTexture("", 1, 1, 1, 0)
    bg:SetCenterColor(T.PANEL.r, T.PANEL.g, T.PANEL.b, 0.85)
    bg:SetEdgeColor(T.EDGE:UnpackRGBA())

    -- The grip: a violet line that takes no clicks, so a drag there moves the strip.
    grip = T.Rect("$(parent)Grip", strip, T.VIOLET, DL_CONTROLS, 1)
    divider = T.Rect("$(parent)Divider", strip, T.EDGE, DL_CONTROLS, 1)

    fragment = ZO_HUDFadeSceneFragment:New(strip)
    -- 1.0.11: the numbers are brought up to date the moment the strip comes back into view
    fragment:RegisterCallback("StateChange", function(_, newState)
        if newState == SCENE_FRAGMENT_SHOWING then
            -- 2026.12.23.03: in steps, not all in this frame (see StartPass)
            if CC.saved.shown and not stepping then StartPass() end
            CC.SyncCounting(true)
        elseif newState == SCENE_FRAGMENT_HIDDEN then
            CC.SyncCounting(false)   -- 1.0.23: no timer while the strip is out of sight
            StopGlows()   -- 2026.12.11.04: no glow while the strip is out of sight
        end
    end)
    HUD_UI_SCENE:AddFragment(fragment)
    EVENT_MANAGER:RegisterForEvent("FurysCommandCenterStrip", EVENT_PLAYER_COMBAT_STATE, CC.ApplyStrip)
    Layout()
    CC.ApplyStrip()
end

-- Builds the strip once, when the first character is in the world and every Fury addon has
-- registered.
function CC.StartStrip()
    if not strip then Build() end
    CC.Theme.AddMover(function(on)
        movingAll = on
        CC.ApplyStrip()
    end)
end

------------------------------------------------------------------------------
-- /fury demo: test tiles with made-up numbers, to try the strip before the Fury addons add their
-- own. They are gone after a reload.
------------------------------------------------------------------------------
function CC.Demo()
    local name = GetString(SI_FURYSCOMMANDCENTER_TEST_TILES)
    if CC.addons[name] then
        CC.Chat(GetString(SI_FURYSCOMMANDCENTER_THE_TEST_TILES_ARE_ALREADY_ON))
        return
    end
    local numbers = { 3, 1, 0, 12 }
    CC:RegisterAddon({ name = name, glyph = "EsoUI/Art/MainMenu/menuBar_help_up.dds", order = 999,
        about = GetString(SI_FURYSCOMMANDCENTER_MADE_UP_TILES_TO_TRY_THE),
        open = function() CC.OpenView("addons") end })
    local list = {
        { GetString(SI_FURYSCOMMANDCENTER_SOMETHING_URGENT), "bad", "EsoUI/Art/MainMenu/menuBar_guilds_up.dds" },
        { GetString(SI_FURYSCOMMANDCENTER_SOMETHING_TO_LOOK_AT), "warn", "EsoUI/Art/MainMenu/menuBar_journal_up.dds" },
        { GetString(SI_FURYSCOMMANDCENTER_NOTHING_TO_DO_DIM), "warn", "EsoUI/Art/MainMenu/menuBar_inventory_up.dds" },
        { GetString(SI_FURYSCOMMANDCENTER_GOOD_NEWS), "good", "EsoUI/Art/MainMenu/menuBar_mail_up.dds" },
    }
    for i, item in ipairs(list) do
        local id = "Test.tile" .. i
        CC:RegisterTile({ id = id, addon = name, name = item[1], glyph = item[3], essential = true, order = i,
            tip = GetString(SI_FURYSCOMMANDCENTER_A_TEST_TILE_LEFT_CLICK_ADDS),
            count = function() return numbers[i], item[2] end,
            open = function() numbers[i] = numbers[i] + 1; CC:Changed(id) end })
    end
    CC.Chat(GetString(SI_FURYSCOMMANDCENTER_FOUR_TEST_TILES_ARE_ON_THE))
end
