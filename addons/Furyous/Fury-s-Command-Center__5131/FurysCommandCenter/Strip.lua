-- The strip: a small bar you can drag anywhere, as a row or a column.
--   [grip] [Command Center] | [each Fury addon, by name: its tiles, or a plain button if none show]
-- A tile is also its addon's launcher: left-click opens the addon at what the tile counts,
-- right-click opens the addon's settings, Shift+click gives a menu. Plain buttons work the same.
-- Tiles show a number; a tile with nothing to show goes dim (or away, if the player asked).
-- Hidden in combat.

local CC = FurysCommandCenter
local T = CC.Theme

local SMALL = { icon = 30, pad = 3, grip = 10, font = "$(BOLD_FONT)|14|thick-outline" }
local BIG = { icon = 42, pad = 5, grip = 12, font = "$(BOLD_FONT)|18|thick-outline" }
local DIVIDER = 7
local COUNT_EVERY = 3000   -- ms between counts while the strip shows
local FALLBACK_GLYPH = "EsoUI/Art/MainMenu/menuBar_collections_up.dds"
local LEVEL_COLOR = { bad = T.BAD, warn = T.WARN, good = T.GOOD }
local VIOLET = "|c" .. T.VIOLET:ToHex()   -- the addon's name at the top of a hover text

local strip, grip, divider, fragment
local buttons = {}     -- key -> button control, made once and reused
local shownList = {}   -- the buttons on the strip right now, in order
local counting = false

local function OverTexture(glyph)
    local over, found = string.gsub(glyph, "_up%.dds$", "_over.dds")
    if found > 0 then return over end
    return glyph
end

local function ShowTip(control, text)
    if CC.saved.across then
        InitializeTooltip(InformationTooltip, control, BOTTOM, 0, -6, TOP)
    else
        InitializeTooltip(InformationTooltip, control, LEFT, 6, 0, RIGHT)
    end
    SetTooltipText(InformationTooltip, text)
end

local function HideTip()
    ClearTooltip(InformationTooltip)
end

------------------------------------------------------------------------------
-- Right-click menus
------------------------------------------------------------------------------
local function StripItems()
    AddMenuItem("Fury's Command Center", function() CC.OpenView("addons") end)
    AddMenuItem("Strip and tile settings", function() CC.OpenView("settings") end)
    AddMenuItem(CC.saved.locked and "Unlock the strip" or "Lock the strip in place", function()
        CC.saved.locked = not CC.saved.locked
        CC.ApplyStrip()
    end)
    AddMenuItem(CC.saved.across and "Make it a column" or "Make it a row", function()
        CC.saved.across = not CC.saved.across
        CC.Rebuild()
    end)
    AddMenuItem("Hide the strip (/fury strip brings it back)", function() CC.SetStripShown(false) end)
end

local function AddonMenu(control, entry)
    ClearMenu()
    AddMenuItem("Open " .. entry.name, entry.open)
    if entry.settings then AddMenuItem(entry.name .. " settings", entry.settings) end
    AddMenuItem("Take this button off the strip", function() CC.SetLauncherOn(entry, false) end)
    StripItems()
    ShowMenu(control)
end

local function TileMenu(control, tile)
    local entry = CC.addons[tile.addon]
    ClearMenu()
    AddMenuItem("Open: " .. tile.name, function() CC.OpenTile(tile) end)
    -- the tile's own extra choices, e.g. one per guild
    if tile.menu then
        for _, item in ipairs(tile.menu()) do AddMenuItem(item[1], item[2]) end
    end
    if entry and entry.settings then AddMenuItem(entry.name .. " settings", entry.settings) end
    AddMenuItem("Take this tile off the strip", function() CC.SetTileOn(tile, false) end)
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
local function Button(key, glyph)
    local button = buttons[key]
    if button then return button end
    local index = 0
    for _ in pairs(buttons) do index = index + 1 end
    button = WINDOW_MANAGER:CreateControl("FurysCommandCenterStripButton" .. (index + 1), strip, CT_BUTTON)
    button:EnableMouseButton(MOUSE_BUTTON_INDEX_RIGHT, true)
    button:SetNormalTexture(glyph)
    button:SetMouseOverTexture(OverTexture(glyph))
    local count = WINDOW_MANAGER:CreateControl("$(parent)Count", button, CT_LABEL)
    count:SetAnchor(BOTTOMRIGHT, button, BOTTOMRIGHT, 3, 3)
    count:SetDrawLayer(DL_OVERLAY)
    count:SetHidden(true)
    button.furyCount = count
    buttons[key] = button
    return button
end

local function HomeButton()
    local button = Button("home", T.GLYPH)
    button:SetHandler("OnClicked", function(self, mouse)
        if mouse == MOUSE_BUTTON_INDEX_RIGHT then HomeMenu(self) else CC.ToggleView() end
    end)
    button:SetHandler("OnMouseEnter", function(self)
        ShowTip(self, VIOLET .. "Fury's Command Center|r\nLeft-click: open it. Right-click: the strip's options.\nDrag the violet line to move the strip.")
    end)
    button:SetHandler("OnMouseExit", HideTip)
    return button
end

-- What a click does on an addon's icon (a tile or a plain button): Shift+click (either button)
-- gives the menu, right-click opens the addon's settings (the menu when it has none), left-click
-- opens.
local function ClickHint(entry)
    if entry and entry.settings then return "Left-click: open. Right-click: settings. Shift+click: more." end
    return "Left-click: open. Right-click or Shift+click: more."
end

local function AddonButton(entry)
    local button = Button("addon:" .. entry.name, entry.glyph or FALLBACK_GLYPH)
    button:SetHandler("OnClicked", function(self, mouse)
        if IsShiftKeyDown() or (mouse == MOUSE_BUTTON_INDEX_RIGHT and not entry.settings) then
            AddonMenu(self, entry)
        elseif mouse == MOUSE_BUTTON_INDEX_RIGHT then
            entry.settings()
        else
            entry.open()
        end
    end)
    button:SetHandler("OnMouseEnter", function(self)
        ShowTip(self, VIOLET .. entry.name .. "|r\n" .. ClickHint(entry))
    end)
    button:SetHandler("OnMouseExit", HideTip)
    return button
end

local function TileButton(tile)
    local entry = CC.addons[tile.addon]
    local glyph = tile.glyph or (entry and entry.glyph) or FALLBACK_GLYPH
    local button = Button("tile:" .. tile.id, glyph)
    button.furyTile = tile
    button:SetHandler("OnClicked", function(self, mouse)
        local owner = CC.addons[tile.addon]
        if IsShiftKeyDown() or (mouse == MOUSE_BUTTON_INDEX_RIGHT and not (owner and owner.settings)) then
            TileMenu(self, tile)
        elseif mouse == MOUSE_BUTTON_INDEX_RIGHT then
            owner.settings()
        else
            CC.OpenTile(tile)
        end
    end)
    button:SetHandler("OnMouseEnter", function(self)
        -- the addon's name and the clicks on top, so a long tip can't bury them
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
-- Counting: every few seconds while the strip shows, and at once on CC:Changed.
------------------------------------------------------------------------------
local Layout

local function PaintTile(button)
    local n, level = CC.CountOf(button.furyTile)
    local count = button.furyCount
    if n > 0 then
        count:SetText(n > 999 and "999+" or tostring(n))
        T.Paint(count, LEVEL_COLOR[level or "warn"] or T.WARN)
        count:SetHidden(false)
        button:SetAlpha(1)
    else
        count:SetHidden(true)
        button:SetAlpha(0.4)
    end
    return n > 0
end

-- Counts the tiles on the strip. Returns true when a tile went from something to nothing (or
-- back) while quiet tiles are hidden, so the strip has to be laid out again.
local function CountAll(onlyId)
    if not strip then return end
    local relayout = false
    for _, button in ipairs(shownList) do
        local tile = button.furyTile
        if tile and (onlyId == nil or tile.id == onlyId) then
            local busy = PaintTile(button)
            if CC.saved.quiet and not busy then relayout = true end
        end
    end
    if CC.saved.quiet and not relayout then
        -- a hidden quiet tile may have something now
        for _, tile in ipairs(CC.TileList()) do
            if CC.TileOn(tile) and (onlyId == nil or tile.id == onlyId) then
                local button = buttons["tile:" .. tile.id]
                if not (button and not button:IsHidden()) and CC.CountOf(tile) > 0 then relayout = true end
            end
        end
    end
    if relayout then Layout() end
end

function CC.Recount(id)
    CountAll(id)
    if CC.RefreshView then CC.RefreshView() end
end

local function StartCounting()
    if counting then return end
    counting = true
    EVENT_MANAGER:RegisterForUpdate("FurysCommandCenterCount", COUNT_EVERY, function()
        CountAll()
        if CC.RefreshCards then CC.RefreshCards() end
    end)
end

local function StopCounting()
    if not counting then return end
    counting = false
    EVENT_MANAGER:UnregisterForUpdate("FurysCommandCenterCount")
end

------------------------------------------------------------------------------
-- Layout
------------------------------------------------------------------------------
Layout = function()
    if not strip then return end
    local size = CC.saved.big and BIG or SMALL
    local across = CC.saved.across
    for _, button in pairs(buttons) do button:SetHidden(true) end
    shownList = {}

    shownList[1] = HomeButton()
    local firstTile = 2
    -- each addon by name: its tiles on the strip, which are its way in, or else its plain button
    for _, entry in ipairs(CC.AddonList()) do
        local any = false
        for _, tile in ipairs(CC.TileList(entry.name)) do
            if CC.TileOn(tile) and (not CC.saved.quiet or CC.CountOf(tile) > 0) then
                shownList[#shownList + 1] = TileButton(tile)
                any = true
            end
        end
        if not any and CC.LauncherOn(entry) then shownList[#shownList + 1] = AddonButton(entry) end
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
        button:SetHidden(false)
        at = at + size.icon + size.pad
    end
    divider:SetHidden(not (hasTiles and firstTile > 1))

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

    -- counts, without laying out again
    for _, button in ipairs(shownList) do
        if button.furyTile then PaintTile(button) end
    end
end

-- Puts the saved settings on the strip.
function CC.ApplyStrip()
    if not strip then return end
    local saved = CC.saved
    strip:SetMovable(not saved.locked)
    fragment:SetHiddenForReason("off", not saved.shown)
    fragment:SetHiddenForReason("combat", saved.combat and IsUnitInCombat("player"))
    if saved.always then
        HUD_SCENE:AddFragment(fragment)
    else
        HUD_SCENE:RemoveFragment(fragment)
    end
    if saved.shown then StartCounting() else StopCounting() end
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
        CC.Chat("Strip on. /fury strip hides it again.")
    else
        CC.Chat("Strip off. /fury strip, or the Command Center's settings, bring it back.")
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
    HUD_UI_SCENE:AddFragment(fragment)
    EVENT_MANAGER:RegisterForEvent("FurysCommandCenterStrip", EVENT_PLAYER_COMBAT_STATE, CC.ApplyStrip)
    Layout()
    CC.ApplyStrip()
end

-- Builds the strip once, when the first character is in the world and every Fury addon has
-- registered.
function CC.StartStrip()
    if not strip then Build() end
end

------------------------------------------------------------------------------
-- /fury demo: test tiles with made-up numbers, to try the strip before the Fury addons add their
-- own. They are gone after a reload.
------------------------------------------------------------------------------
function CC.Demo()
    local name = "Test tiles"
    if CC.addons[name] then
        CC.Chat("The test tiles are already on the strip. They are gone after a reload.")
        return
    end
    local numbers = { 3, 1, 0, 12 }
    CC:RegisterAddon({ name = name, glyph = "EsoUI/Art/MainMenu/menuBar_help_up.dds", order = 999,
        about = "Made-up tiles to try the strip with. Click one to add 1 to its number. Gone after a reload.",
        open = function() CC.OpenView("addons") end })
    local list = {
        { "Something urgent", "bad", "EsoUI/Art/MainMenu/menuBar_guilds_up.dds" },
        { "Something to look at", "warn", "EsoUI/Art/MainMenu/menuBar_journal_up.dds" },
        { "Nothing to do (dim)", "warn", "EsoUI/Art/MainMenu/menuBar_inventory_up.dds" },
        { "Good news", "good", "EsoUI/Art/MainMenu/menuBar_mail_up.dds" },
    }
    for i, item in ipairs(list) do
        local id = "Test.tile" .. i
        CC:RegisterTile({ id = id, addon = name, name = item[1], glyph = item[3], essential = true, order = i,
            tip = "A test tile. Left-click adds 1.",
            count = function() return numbers[i], item[2] end,
            open = function() numbers[i] = numbers[i] + 1; CC:Changed(id) end })
    end
    CC.Chat("Four test tiles are on the strip. They are gone after a reload.")
end
