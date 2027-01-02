-- The strip: a small bar you can drag anywhere, as a row or a column.
--   [grip] [Command Center] | [each Fury addon, by name: its tiles, or a plain button if none show]
-- A tile is also its addon's launcher: left-click opens the addon at what the tile counts,
-- right-click opens the addon's settings, Shift+click gives a menu. Plain buttons work the same.
-- Tiles show a number; a tile with nothing to show goes dim (or away, if the player asked).

local CC = FurysCommandCenter
CC.stripInner = {}   -- what the Strip files share
local I = CC.stripInner
local T = CC.Theme

local SMALL = { icon = 30, pad = 3, grip = 10, font = T.Font("$(ANTIQUE_FONT)|14|thick-outline") }
local BIG = { icon = 42, pad = 5, grip = 12, font = T.Font("$(ANTIQUE_FONT)|18|thick-outline") }
local DIVIDER = 7
local COUNT_EVERY = 3000   -- ms between counts while the strip shows
local FALLBACK_GLYPH = "EsoUI/Art/MainMenu/menuBar_collections_up.dds"
local LEVEL_COLOR = { bad = T.BAD, warn = T.WARN, good = T.GOOD }

local grip, divider, fragment
-- I.GroupCount, I.GroupLines: the grouped strip's helpers, made further down (PaintHome uses them)
local buttons = {}     -- key -> button control, made once and reused
local shownList = {}   -- the buttons on the strip right now, in order
local counting = false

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

local function StopGlows()
    for _, button in pairs(buttons) do I.Glow(button, false) end
end

-- The most urgent line of all, in words, at the end of a grouped row (a setting).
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

-- Counting: every few seconds while the strip shows, and at once on CC:Changed.
local Layout

local function PaintTile(button)
    I.Glow(button, I.TileGlows(button.furyTile))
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

-- The strip's first counts are worked out one icon per step after it is built, not all in the frame
-- the world shows. While that runs, the regular counting waits.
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
        if button.furyTile then
            PaintTile(button)
        elseif button.furyGroup then
            I.PaintGroup(button)
        elseif button.furyStealth then
            PaintStealth(button)
        end
        return true
    end)
end

-- Counts the tiles on the strip. Returns true when a tile went from something to nothing (or
-- back) while quiet tiles are hidden, so the strip has to be laid out again.
-- A tile with no visible button on the strip (quiet tiles hide while they have nothing).
local function OffStrip(tile)
    local button = buttons[I.TileKey(tile.id)]
    return not (button and not button:IsHidden())
end

local function CountAll(onlyId)
    if not I.strip or stepping then return end
    if buttons.home then I.PaintHome(buttons.home) end
    local relayout = false
    for _, button in ipairs(shownList) do
        local tile = button.furyTile
        if tile and (onlyId == nil or tile.id == onlyId) then
            local busy = PaintTile(button)
            if CC.saved.quiet and not busy then relayout = true end
        elseif button.furyGroup then
            I.PaintGroup(button)
        end
    end
    PaintWords()
    if CC.saved.quiet and not CC.saved.grouped and not relayout then   -- one icon per addon has no tile buttons to bring back
        -- a hidden quiet tile may have something now
        for _, tile in ipairs(CC.TileList()) do
            local mine = CC.TileOn(tile) and (onlyId == nil or tile.id == onlyId)
            if mine and OffStrip(tile) and CC.CountOf(tile) > 0 then relayout = true end
        end
    end
    if relayout then Layout() end
end

-- The unread number on the Command Center's icon again (the Inbox tab was just read).
function CC.RepaintHome()
    if I.strip and buttons.home then I.PaintHome(buttons.home) end
end

function CC.Recount(id)
    CountAll(id)
    CC.RefreshView()
end

local StopCounting

-- The timer itself only runs while the strip or the window is on screen. Before, it kept ticking every
-- 3 seconds while both were hidden and only skipped the counting.
local PASS_TICK, PASS_STEP = 250, 3
local pass            -- the pass under way: { list, i, hidden, relayout }
local passAt = -100000  -- when the last pass started (frame time, ms)

local function StartPass()
    passAt = GetFrameTimeMilliseconds()
    pass = { list = shownList, i = 0, relayout = false }
    if buttons.home then I.PaintHome(buttons.home) end
    if CC.ViewOpen() then CC.RefreshCards() end
end

local function PassStep()
    if not I.strip or stepping then return end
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
            I.PaintGroup(button)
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
            if CC.TileOn(tile) and OffStrip(tile) then
                local has = CC.CountOf(tile) > 0
                pass.relayout = pass.relayout or has
                done = done + 1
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
        if I.strip:IsHidden() and not CC.ViewOpen() then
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
    if not I.strip then return end
    if stripShowing == nil then stripShowing = not I.strip:IsHidden() end
    if stripShowing or CC.ViewOpen() then StartCounting() else StopCounting() end
end

-- Which buttons the strip shows now, in order: home, the stealth button, then one per addon or per tile.
local function ListButtons()
    shownList[1] = I.HomeButton()
    local firstTile = 2
    if CC.saved.stealthButton then   -- 1.0.30
        shownList[2] = I.StealthButton()
        firstTile = 3
    end
    local grouped = CC.saved.grouped
    -- 1.0.21, grouped: one icon per addon that has tiles (or may have a plain button)
    for _, entry in ipairs(grouped and CC.AddonList() or {}) do
        local has = #CC.CardTiles(entry) > 0
        -- Not the Command Center's own card: its lines count on the home icon instead, so the Command
        -- Center has one icon on the strip, the first one
        if not entry.builtin and (has or CC.LauncherOn(entry)) then
            shownList[#shownList + 1] = I.GroupButton(entry)
        end
    end
    -- each addon by name: its tiles on the strip, which are its way in, or else its plain button
    for _, entry in ipairs(grouped and {} or CC.AddonList()) do
        local any = false
        for _, tile in ipairs(CC.TileList(entry.name)) do
            if CC.TileOn(tile) and (not CC.saved.quiet or CC.CountOf(tile) > 0) then
                shownList[#shownList + 1] = I.TileButton(tile)
                any = true
            end
        end
        -- (the Command Center's own card has the home icon already, so no plain button)
        if not any and CC.LauncherOn(entry) and not entry.builtin then
            shownList[#shownList + 1] = I.AddonButton(entry)
        end
    end
    return firstTile, grouped
end

-- Layout
Layout = function()
    if not I.strip then return end
    local size = CC.saved.big and BIG or SMALL
    local across = CC.saved.across
    for _, button in pairs(buttons) do button:SetHidden(true) end
    StopGlows()   -- the icons still on the strip start theirs again when counted below
    shownList = {}

    local firstTile, grouped = ListButtons()
    local hasTiles = #shownList >= firstTile

    -- place them along the strip
    local at = size.pad + size.grip + size.pad
    for i, button in ipairs(shownList) do
        if i == firstTile and firstTile > 1 then
            divider:ClearAnchors()
            if across then
                divider:SetDimensions(1, size.icon - 6)
                divider:SetAnchor(LEFT, I.strip, LEFT, at + (DIVIDER - 1) / 2, 0)
            else
                divider:SetDimensions(size.icon - 6, 1)
                divider:SetAnchor(TOP, I.strip, TOP, 0, at + (DIVIDER - 1) / 2)
            end
            at = at + DIVIDER
        end
        button:SetDimensions(size.icon, size.icon)
        button:ClearAnchors()
        if across then
            button:SetAnchor(LEFT, I.strip, LEFT, at, 0)
        else
            button:SetAnchor(TOP, I.strip, TOP, 0, at)
        end
        button.furyCount:SetFont(size.font)
        button.furyCount:SetHidden(true)
        button:SetAlpha(1)
        button.furyShown, button.furyColor, button.furyWorst = nil, nil, nil   -- so the count below is drawn
        button:SetHidden(false)
        at = at + size.icon + size.pad
    end
    divider:SetHidden(not (hasTiles and firstTile > 1))

    -- The top item in words, after the last icon of a grouped row
    local showWords = grouped and across and CC.saved.stripWords == true
    if showWords and not words then
        words = WINDOW_MANAGER:CreateControl("$(parent)Words", I.strip, CT_LABEL)
        words:SetFont(T.FONT_SMALL)
        words:SetMaxLineCount(1)
        words:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
        words:SetWidth(240)
    end
    if words then
        words:SetHidden(not showWords)
        if showWords then
            words:ClearAnchors()
            words:SetAnchor(LEFT, I.strip, LEFT, at + 6, 0)
            at = at + 6 + 240 + size.pad
        end
    end

    local long, short = at, size.icon + 2 * size.pad
    grip:ClearAnchors()
    if across then
        I.strip:SetDimensions(long, short)
        grip:SetAnchor(TOPLEFT, I.strip, TOPLEFT, size.pad + (size.grip - 3) / 2, size.pad + 2)
        grip:SetAnchor(BOTTOMRIGHT, I.strip, BOTTOMLEFT, size.pad + (size.grip + 3) / 2, -size.pad - 2)
    else
        I.strip:SetDimensions(short, long)
        grip:SetAnchor(TOPLEFT, I.strip, TOPLEFT, size.pad + 2, size.pad + (size.grip - 3) / 2)
        grip:SetAnchor(BOTTOMRIGHT, I.strip, TOPRIGHT, -size.pad - 2, size.pad + (size.grip + 3) / 2)
    end

    -- counts, without laying out again (in steps, see PaintInSteps)
    PaintInSteps()
    I.HideFlyout()
    I.PaintHome(shownList[1])
end

-- True while Move my windows (shared by all Fury addons, LibFury) is up: a locked strip can be dragged
-- then too, and locks again after.
local movingAll = false

-- Puts the saved settings on the strip.
function CC.ApplyStrip()
    if not I.strip then return end
    local saved = CC.saved
    I.strip:SetMovable(movingAll or not saved.locked)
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
    if not I.strip then return end
    Layout()
    CC.ApplyStrip()
    CC.RefreshView()
end

function CC.SetStripShown(on)
    CC.saved.shown = on
    CC.ApplyStrip()
    CC.RefreshView()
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
    if not I.strip then return end
    I.strip:ClearAnchors()
    I.strip:SetAnchor(TOP, GuiRoot, TOP, 0, 100)
end

local function Build()
    I.strip = WINDOW_MANAGER:CreateTopLevelWindow("FurysCommandCenterStrip")
    I.strip:SetHidden(true)
    I.strip:SetMouseEnabled(true)
    I.strip:SetClampedToScreen(true)
    local saved = CC.saved
    if saved.x and saved.y then
        I.strip:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, saved.x, saved.y)
    else
        I.strip:SetAnchor(TOP, GuiRoot, TOP, 0, 100)
    end
    I.strip:SetHandler("OnMoveStop", function(self)
        CC.saved.x, CC.saved.y = self:GetLeft(), self:GetTop()
    end)

    local bg = WINDOW_MANAGER:CreateControl("$(parent)Bg", I.strip, CT_BACKDROP)
    bg:SetAnchorFill(I.strip)
    bg:SetEdgeTexture("", 1, 1, 1, 0)
    bg:SetCenterColor(T.PANEL.r, T.PANEL.g, T.PANEL.b, 0.85)
    bg:SetEdgeColor(T.EDGE:UnpackRGBA())

    -- The grip: a violet line that takes no clicks, so a drag there moves the strip.
    grip = T.Rect("$(parent)Grip", I.strip, T.VIOLET, DL_CONTROLS, 1)
    divider = T.Rect("$(parent)Divider", I.strip, T.EDGE, DL_CONTROLS, 1)

    fragment = ZO_HUDFadeSceneFragment:New(I.strip)
    -- The numbers are brought up to date the moment the strip comes back into view
    fragment:RegisterCallback("StateChange", function(_, newState)
        if newState == SCENE_FRAGMENT_SHOWING then
            -- In steps, not all in this frame (see StartPass)
            if CC.saved.shown and not stepping then StartPass() end
            CC.SyncCounting(true)
        elseif newState == SCENE_FRAGMENT_HIDDEN then
            CC.SyncCounting(false)   -- no timer while the strip is out of sight
            StopGlows()   -- no glow while the strip is out of sight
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
    if not I.strip then Build() end
    CC.Theme.AddMover(function(on)
        movingAll = on
        CC.ApplyStrip()
    end)
end

-- /fury demo: test tiles with made-up numbers, to try the strip before the Fury addons add their
-- own. They are gone after a reload.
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

I.FALLBACK_GLYPH, I.LEVEL_COLOR, I.buttons = FALLBACK_GLYPH, LEVEL_COLOR, buttons
