-- Fury's Command Center: one place for all of Fury's addons.
--
--   The strip   a small bar of icons you can drag anywhere: one button per Fury addon and one
--               tile per thing worth knowing (pending applications, open writs...), each with a
--               count. An addon with a tile on the strip is reached through its tiles; an addon
--               with none gets a plain button. Left-click opens, right-click opens that addon's
--               settings, Shift+click gives a menu. Sorted by addon name. Hides in combat.
--   The view    a window with a card per Fury addon (its tiles, Open and Settings) and the other
--               Fury addons you could add, and the inbox (/fury). Settings: Settings > Addons.
--
-- Each Fury addon puts itself and its own tiles here with the calls below, so this addon never
-- names any of them:
--
--   FurysCommandCenter:RegisterAddon({ name, glyph, open, settings, about, order })
--   FurysCommandCenter:RegisterTile({ id, addon, name, glyph, essential, count, open, tip, order })
--   FurysCommandCenter:Changed(id)      -- count one tile again now (nil: every tile)
--   FurysCommandCenter:Post({ addon, text, level, open })   -- a message for the inbox (Inbox.lua)
--   FurysCommandCenter:AddonLast(name)   -- sit below the other addons on the Addons tab
--   FurysCommandCenter:RegisterTimeline({ id, addon, list })  -- things on a clock, for the Bridge (Bridge.lua)
--
-- See README.md, "For addon authors", for every field.

FurysCommandCenter = {}
local CC = FurysCommandCenter

CC.name = "FurysCommandCenter"
CC.title = "Fury's Command Center"
CC.version = "2026.12.23.03"

------------------------------------------------------------------------------
-- What is registered
------------------------------------------------------------------------------
local addons = {}      -- name -> { name, glyph, open, settings, about, order }
-- 1.0.30: hidden accounts read "Hidden" in Stealth mode (LibFury)
local function T_Scrub(text) return LibFury:Scrub(text) end
local tiles = {}       -- id -> { id, addon, name, glyph, essential, count, open, tip, order }
CC.addons, CC.tiles = addons, tiles

local function SortByOrder(list)
    table.sort(list, function(a, b)
        local oa, ob = a.order or 100, b.order or 100
        if oa ~= ob then return oa < ob end
        return a.name < b.name
    end)
    return list
end

-- The registered addons, by name (A to Z, ignoring case).
local function SortByName(list)
    table.sort(list, function(a, b)
        local na, nb = zo_strlower(a.name), zo_strlower(b.name)
        if na ~= nb then return na < nb end
        return a.name < b.name
    end)
    return list
end

-- 1.0.11: the sorted lists are made once and kept until something registers. Before, every
-- count (every 3 seconds) built and sorted them again, several times over. The lists handed out
-- are shared: read them, never change them.
local addonList = nil     -- the addons, sorted
local tileLists = {}      -- addon name (or ALL) -> its tiles, sorted
local ALL = {}
local counted             -- (below) each tile's number, kept for the frame it was counted in

local function ListsChanged()
    addonList = nil
    tileLists = {}
end

-- 1.0.30: Stealth mode (LibFury) leaves the addons that asked to hide off every list here: the
-- strip, the cards, the Bridge, the settings boxes made after it was turned on.
function CC.Hidden(name)
    return LibFury:IsStealth() and LibFury:IsPrivate(name)
end

function CC.AddonList()
    if addonList then return addonList end
    local list = {}
    for _, entry in pairs(addons) do
        if not CC.Hidden(entry.name) then list[#list + 1] = entry end
    end
    addonList = SortByName(list)
    return addonList
end

-- The tiles of one addon (or of every addon when `addonName` is nil), in order.
local function BuildTileList(addonName)
    local list = {}
    for _, tile in pairs(tiles) do
        if (addonName == nil or tile.addon == addonName) and not CC.Hidden(tile.addon) then list[#list + 1] = tile end
    end
    if addonName ~= nil then return SortByOrder(list) end
    -- every tile: grouped by addon, the addons by name
    local rank = {}
    for i, entry in ipairs(CC.AddonList()) do rank[entry.name] = i end
    table.sort(list, function(a, b)
        local ra, rb = rank[a.addon] or 999, rank[b.addon] or 999
        if ra ~= rb then return ra < rb end
        local oa, ob = a.order or 100, b.order or 100
        if oa ~= ob then return oa < ob end
        return a.name < b.name
    end)
    return list
end

function CC.TileList(addonName)
    local key = addonName or ALL
    local list = tileLists[key]
    if not list then
        list = BuildTileList(addonName)
        tileLists[key] = list
    end
    return list
end

-- Called by each Fury addon once while it loads.
--   name      the addon's full name, "Fury's Something" (also its key here)
--   glyph     its icon, a "..._up.dds" texture ("..._over.dds" is used on hover when it exists)
--   open      function that opens its main window
--   settings  function that opens its settings (optional)
--   about     one line on what it does, shown on its card (optional)
--   order     no longer used: addons are sorted by name (kept so older calls still work)
-- (`builtin` marks the Command Center's own card: it gets no plain button on the strip, and its
-- card lists only the tiles you turned on.)
-- 1.0.28: an entry may carry `menu`, a function returning { { "words", function }, ... }: its own
-- choices in its strip icon's right-click menu (right-click then shows that menu, settings in it).
function CC:RegisterAddon(entry)
    local old = addons[entry.name]
    addons[entry.name] = entry
    if old and old.fromMenu then entry.fromMenu = nil end
    ListsChanged()
    if CC.Rebuild then CC.Rebuild() end
end

-- 1.0.22: an addon can ask to sit below the others on the Addons tab (a helper or companion
-- tool, say). Those keep their A to Z order among themselves. Call it any time, with the
-- `name` the addon registered with.
local lastNames = {}
function CC:AddonLast(name)
    lastNames[name] = true
    if CC.RefreshView then CC.RefreshView() end
end

-- The addons in the Addons tab's order: A to Z, then the ones that asked to be last, A to Z.
function CC.AddonTabList()
    local first, last = {}, {}
    for _, entry in ipairs(CC.AddonList()) do
        if lastNames[entry.name] then last[#last + 1] = entry else first[#first + 1] = entry end
    end
    for i = 1, #last do first[#first + 1] = last[i] end
    return first
end

-- The same call, in the same shape, as Fury's Addons Menu's Register, so the shared LibFury
-- can hand its { name, glyph, open, settings } to whichever of the two is installed.
function CC:Register(entry)
    CC:RegisterAddon(entry)
end

-- Called by a Fury addon for each tile it offers, while it loads (or later).
--   id         a unique key, by custom "<AddonFolder>.<what>", e.g. "FurysSomething.pending"
--   addon      the `name` the addon registered with
--   name       short words for the hover text and the settings, e.g. "Pending applications"
--   glyph      the tile's icon (default: the addon's)
--   essential  true: on the strip on a new install. Otherwise the tile starts turned off.
--   count      function returning (number, level): the number on the tile (0 or nil: nothing to
--              do, the tile goes dim) and how urgent it is, "bad", "warn" (default) or "good"
--   open       function run on left-click (default: the addon's open). Open the view that
--              matches the tile, since the tile is also the addon's way in from the strip.
--   line       function returning the words for this tile's status line on the addon's card,
--              e.g. "2 pending applications (nUber 2)" (optional, default "<name>")
--   menu       function returning extra choices for the tile's Shift+click menu, { { "words", function }, ... }
--              (optional), e.g. one per guild
--   tip        text or function returning text, shown under the name on hover (optional)
--   glow       function returning true while the tile's strip icon should glow softly (optional,
--              2026.12.11.04), e.g. someone on a waiting list is online. Use it for things you
--              can act on right now; the number and its words still say what it is.
--   order      where it sits among the addon's tiles, lower first (optional)
function CC:RegisterTile(tile)
    tiles[tile.id] = tile
    ListsChanged()
    if CC.Rebuild then CC.Rebuild() end
end

-- An addon calls this when a tile's number changed, so it shows at once instead of at the next
-- count (every few seconds). nil counts every tile.
function CC:Changed(id)
    -- forget the number kept for this frame, so the new one shows at once
    if id == nil then
        for tile in pairs(counted) do counted[tile] = nil end
    elseif tiles[id] then
        counted[tiles[id]] = nil
    end
    if CC.Recount then CC.Recount(id) end
end

-- The tiles on an addon's card: all of them, except on the Command Center's own card, which
-- lists only the built-in tiles you turned on (so it never fills up with things you didn't pick).
function CC.CardTiles(entry)
    local list = CC.TileList(entry.name)
    if not entry.builtin then return list end
    local on = {}
    for _, tile in ipairs(list) do
        if CC.TileOn(tile) then on[#on + 1] = tile end
    end
    return on
end

-- A tile's number and level right now.
-- 1.0.11: a tile is asked once per frame. One count of the strip and the window used to ask the
-- same tile up to four times (the strip, the window's "needs you" line, its row, the layout).
counted = {}   -- tile -> { frame, number, level }. 2026.12.18.01: a plain table (no weak keys, the code rule); tiles are cleared above when they change.

function CC.CountOf(tile)
    if not tile.count then return 0, nil end
    local now = GetFrameTimeMilliseconds()
    local kept = counted[tile]
    if kept and kept[1] == now then return kept[2], kept[3] end
    local n, level = tile.count()
    n = n or 0
    -- 2026.12.21.02 (Albert, C1): "Hide until it changes" keeps the number you hid; the tile shows
    -- again as soon as its number is different (or drops to nothing and comes back).
    local held = CC.saved and CC.saved.snooze and CC.saved.snooze[tile.id]
    if held then
        if n == held then n = 0 else CC.saved.snooze[tile.id] = nil end
    end
    if kept then
        kept[1], kept[2], kept[3] = now, n, level
    else
        counted[tile] = { now, n, level }
    end
    return n, level
end

-- 2026.12.21.02 (C1): hides a tile until its number changes.
function CC.HideUntilChanged(tile)
    if not (CC.saved and tile.count) then return end
    local n = tile.count() or 0
    if n <= 0 then return end
    CC.saved.snooze = CC.saved.snooze or {}
    CC.saved.snooze[tile.id] = n
    counted[tile] = nil
    if CC.Recount then CC.Recount() end
end

-- How many tiles are hidden until they change.
function CC.HiddenCount()
    local n = 0
    for _ in pairs((CC.saved and CC.saved.snooze) or {}) do n = n + 1 end
    return n
end

function CC.ShowHiddenTiles()
    CC.saved.snooze = nil
    counted = {}
    if CC.Recount then CC.Recount() end
end

function CC.OpenTile(tile)
    if tile.open then
        tile.open()
    else
        local entry = addons[tile.addon]
        if entry and entry.open then entry.open() end
    end
end

-- The words of a tile's status line on its addon's card.
function CC.TileLine(tile)
    if tile.line then return T_Scrub(tile.line()) end
    return tile.name
end

-- What an addon does, in one line: its own `about`, else its line in "More from Fury".
function CC.AboutOf(entry)
    if entry.about then return entry.about end
    for _, more in ipairs(CC.Theme.More()) do
        if more.name == entry.name then return (more.about:gsub("^%l", string.upper)) end
    end
    return nil
end

-- The tile's hover text: its name, then its own tip.
function CC.TileTip(tile)
    local tip = tile.tip
    if type(tip) == "function" then tip = tip() end
    return T_Scrub(tip)
end

------------------------------------------------------------------------------
-- Saved settings: one set for the whole PC. The strip and the essential tiles are on when the
-- Command Center is first installed (installing it is the choice to have it); every other tile
-- starts turned off.
------------------------------------------------------------------------------
local DEFAULTS = {
    shown = true,       -- the strip is on
    across = true,      -- a row (false: a column)
    big = false,        -- bigger icons
    locked = false,     -- can't be dragged
    combat = true,      -- hidden in combat
    always = true,      -- shown without the cursor too (false: only while the cursor is out)
    launchers = true,   -- a button per Fury addon on the strip
    quiet = false,      -- hide tiles that have nothing to show (false: they go dim)
    inboxOn = false,    -- 1.0.8: keep messages from Fury's addons in the Inbox tab (off until turned on)
    grouped = false,    -- 1.0.21: one icon per addon with a hover list (off: one icon per tile)
    stripWords = false, -- 1.0.21: the most urgent line in words at the end of a grouped row
    clock24 = false,    -- 1.0.12: times in every Fury addon on a 24-hour clock (off: 12-hour, 3:05 PM)
    stealthButton = false, -- 1.0.30: the Stealth mode button on the strip (off until turned on)
}
CC.DEFAULTS = DEFAULTS

-- 1.0.12: the one clock setting for every Fury addon. Each addon's shared file (LibFury) asks
-- here how to write a time; without the Command Center they use a 12-hour clock.
function CC.Clock24()
    return CC.saved ~= nil and CC.saved.clock24 == true
end

-- Is this tile on the strip? A tile the player never changed follows `essential`.
function CC.TileOn(tile)
    local choice = CC.saved.tiles[tile.id]
    if choice == nil then return tile.essential == true end
    return choice
end

function CC.SetTileOn(tile, on)
    CC.saved.tiles[tile.id] = on
    if CC.Rebuild then CC.Rebuild() end
end

-- May this addon have a plain button on the strip? (All of them may, unless the player turned one
-- off.) The strip shows it only while none of the addon's tiles is on the strip.
function CC.LauncherOn(entry)
    return CC.saved.launchers and CC.saved.hiddenAddons[entry.name] ~= true
end

function CC.SetLauncherOn(entry, on)
    CC.saved.hiddenAddons[entry.name] = (not on) or nil
    if CC.Rebuild then CC.Rebuild() end
end

------------------------------------------------------------------------------
-- The other Fury addons in a window's title bar, the same call and options as Fury's Addons
-- Menu's TitleIcons, so the shared LibFury can use either: a row of small icons between the
-- window's name and its version, built the first time the window shows.
--   [glyph] Title  [icons]  v1.2.3  [Start here]  . . .  [search]  [gear]  [X]
-- opts: skip (the calling addon's name), label (title label), version (version label),
--       rightOf (leftmost control on the right of the title bar), reserve (extra room to keep
--       free left of rightOf), start (the Start here button; default the child "StartHere").
------------------------------------------------------------------------------
local TITLE_ICON, TITLE_GAP = 30, 2

local function TitleIcon(name, parent, entry)
    local glyph = entry.glyph or "EsoUI/Art/MainMenu/menuBar_collections_up.dds"
    local icon = WINDOW_MANAGER:CreateControl(name, parent, CT_BUTTON)
    icon:SetNormalTexture(glyph)
    icon:SetMouseOverTexture((string.gsub(glyph, "_up%.dds$", "_over.dds")))
    icon:EnableMouseButton(MOUSE_BUTTON_INDEX_RIGHT, true)
    icon:SetHandler("OnClicked", function(_, button)
        if button == MOUSE_BUTTON_INDEX_RIGHT then
            if entry.settings then entry.settings() end
        else
            entry.open()
        end
    end)
    CC.Theme.Tip(icon, entry.name .. GetString(SI_FURYSCOMMANDCENTER_LEFT_CLICK_OPENS_RIGHT_CLICK_FOR))
    return icon
end

-- 1.0.30: the icons are laid out again when Stealth mode turns on or off, so an addon that hides
-- in Stealth leaves no gap.
local titleRows = {}

local function LayoutTitle(row)
    local opts = row.opts
    local previous, shown = opts.label, 0
    for _, item in ipairs(row.icons) do
        local hide = CC.Hidden(item.entry.name)
        item.icon:SetHidden(hide)
        if not hide then
            shown = shown + 1
            item.icon:ClearAnchors()
            item.icon:SetAnchor(LEFT, previous, RIGHT, shown == 1 and 10 or TITLE_GAP, 0)
            previous = item.icon
        end
    end
    if row.more then
        local any = false
        for _, entry in ipairs(row.rest) do
            if not CC.Hidden(entry.name) then any = true end
        end
        row.more:SetHidden(not any)
        if any then
            shown = shown + 1
            row.more:ClearAnchors()
            row.more:SetAnchor(LEFT, previous, RIGHT, shown == 1 and 10 or TITLE_GAP, 0)
            previous = row.more
        end
    end
    -- the version moves right of the icons, still on the title's baseline; Start here follows
    opts.version:ClearAnchors()
    if shown > 0 then
        opts.version:SetAnchor(BOTTOMLEFT, previous, BOTTOMRIGHT, 8, -3)
    else
        opts.version:SetAnchor(BOTTOMLEFT, opts.label, BOTTOMRIGHT, 8, -5)
    end
    if row.start then
        local offset = 8 + opts.version:GetTextWidth() + 14
        local icons = shown > 0 and (10 + shown * (TITLE_ICON + TITLE_GAP) - TITLE_GAP) or 0
        row.start:ClearAnchors()
        row.start:SetAnchor(LEFT, opts.label, RIGHT, icons + offset, 0)
    end
end

function CC.LayoutTitleIcons()
    for _, row in ipairs(titleRows) do LayoutTitle(row) end
end

function CC:TitleIcons(win, opts)
    local built = false
    local function Build()
        if built then return end
        built = true
        local others = {}
        for _, entry in pairs(addons) do
            if entry.name ~= opts.skip then others[#others + 1] = entry end
        end
        SortByName(others)
        local start = opts.start or win:GetNamedChild("StartHere")
        local left = start or opts.label
        local room = opts.rightOf:GetLeft() - (opts.reserve or 0) - left:GetRight() - 24
        local count = zo_min(#others, zo_floor(room / (TITLE_ICON + TITLE_GAP)))
        if count < 1 then return end
        -- 2026.12.21.07 (Albert, Q118): when they don't all fit, the last spot is an arrow that lists the rest
        local rest = {}
        if count < #others then
            for i = count, #others do rest[#rest + 1] = others[i] end
            count = count - 1
        end

        local row = { opts = opts, start = start, icons = {} }
        for i = 1, count do
            local icon = TitleIcon(win:GetName() .. "FuryIcon" .. i, win, others[i])
            icon:SetDimensions(TITLE_ICON, TITLE_ICON)
            icon:SetDrawLayer(DL_CONTROLS)
            icon:SetDrawLevel(1)
            row.icons[i] = { icon = icon, entry = others[i] }
        end
        if #rest > 0 then
            local more = WINDOW_MANAGER:CreateControl(win:GetName() .. "FuryIconMore", win, CT_BUTTON)
            more:SetDimensions(TITLE_ICON, TITLE_ICON)
            more:SetDrawLayer(DL_CONTROLS)
            more:SetDrawLevel(1)
            local arrow = WINDOW_MANAGER:CreateControl(nil, more, CT_TEXTURE)
            arrow:SetTexture("EsoUI/Art/Miscellaneous/list_sortDown.dds")
            arrow:SetDimensions(16, 16)
            arrow:SetAnchor(CENTER, more, CENTER, 0, 1)
            more:SetHandler("OnClicked", function()
                ClearMenu()
                for _, entry in ipairs(rest) do
                    if not CC.Hidden(entry.name) then AddMenuItem(entry.name, function() entry.open() end) end
                end
                ShowMenu(more)
            end)
            CC.Theme.Tip(more, GetString(SI_LIBFURY_JUMP_MORE))
            row.more, row.rest = more, rest
        end
        titleRows[#titleRows + 1] = row
        LayoutTitle(row)
    end
    ZO_PreHookHandler(win, "OnEffectivelyShown", Build)
    if not win:IsHidden() then Build() end
end

------------------------------------------------------------------------------
-- Start-up
------------------------------------------------------------------------------
local function Chat(text) CC.Theme.Chat(text) end
CC.Chat = Chat

local HELP = GetString(SI_FURYSCOMMANDCENTER_FURY_OPENS_THE_COMMAND_CENTER_ON)

local function Slash(text)
    local word = zo_strlower(zo_strtrim(text or ""))
    if word == "strip" then
        CC.ToggleStrip()
    elseif word == "settings" or word == "options" then
        CC.OpenSettings()
    elseif word == "inbox" then
        CC.OpenView("inbox")
    elseif word == "bridge" or word == "addons" then
        CC.OpenView(word)
    elseif word == "stealth" then
        LibFury:ToggleStealth()
    elseif word == "start" then
        CC.ShowWalkthrough()
    elseif word == "demo" then
        CC.Demo()
    elseif word == "help" then
        Chat(HELP)
        Chat(GetString(SI_FURYSCOMMANDCENTER_FURY_ADDON_WORD))
        CC.Theme.SlashHelp("/fury", "move", "help")
    elseif CC.Theme.SlashWord(word) then
        -- 2026.12.21.06 (one-product review, B2): the same words after every Fury command (LibFury): move, config
    elseif word ~= "" then
        -- 2026.12.23.02: part of an addon's name opens that addon, as /fury does without the
        -- Command Center (LibFury). An unknown word says so; it used to open or close this window.
        for _, entry in ipairs(LibFury:Installed()) do
            if zo_plainstrfind(zo_strlower(entry.chat), word) then entry.open() return end
        end
        Chat(string.format(GetString(SI_LIBFURY_FURY_NO_MATCH), word))
    else
        CC.ToggleView()
    end
end

-- (the key names in Controls are in lang/en.lua)

local function OnActivated()
    EVENT_MANAGER:UnregisterForEvent(CC.name, EVENT_PLAYER_ACTIVATED)
    CC.RegisterBuiltin()
    CC.PruneInbox()
    CC.InitSettings()
    -- 1.0.30: Stealth mode turned on or off (LibFury): everything here is laid out again.
    LibFury:OnStealth(function()
        ListsChanged()
        CC.LayoutTitleIcons()
        CC.Rebuild()
        if CC.RefreshView then CC.RefreshView() end
    end)
    CC.StartStrip()
    -- 1.0.31: on a new install the Start here walkthrough opens with the window the first time.
    if CC.saved.welcomed ~= true then CC.saved.walkthroughPending = true end
    CC.Theme.Welcome(CC.saved, "welcomed", GetString(SI_FURYSCOMMANDCENTER_WELCOME_TO_FURY_S_COMMAND_CENTER) .. HELP)
end

-- 2026.12.21.02: tiles that used to be on at install (essential) and no longer are.
local KEPT_ON = { "FurysCharacterTracker.dailies" }

local function OnLoaded(_, name)
    if name ~= CC.name then return end
    EVENT_MANAGER:UnregisterForEvent(CC.name, EVENT_ADD_ON_LOADED)
    -- 2026.12.15 (ESOUI checker): slash commands are set here, at add-on loaded, not at file level.
    -- 2026.12.08.01: /furycc is the addon's own command; /fury is only taken when no other addon has it.
    SLASH_COMMANDS["/furycc"] = Slash
    if SLASH_COMMANDS["/fury"] == nil then SLASH_COMMANDS["/fury"] = Slash end
    -- 2026.12.13 (Albert, Z1/G3): f names for every slash command. The f name is only set when no other addon has it; the old name keeps working.
    if SLASH_COMMANDS["/fcc"] == nil then SLASH_COMMANDS["/fcc"] = Slash end
    local saved = CC.Theme.SavedVars("FurysCommandCenter_SV")
    local existing = saved.shown ~= nil   -- the Command Center ran on this PC before
    for key, value in pairs(DEFAULTS) do
        if saved[key] == nil then saved[key] = value end
    end
    saved.tiles = saved.tiles or {}
    saved.hiddenAddons = saved.hiddenAddons or {}
    -- 2026.12.21.09: an addon that was renamed keeps its hidden button (Inventory Ledger -> Inventory Toolset)
    LibFury:MoveRenamed(saved.hiddenAddons)
    saved.inbox = saved.inbox or { list = {}, nextId = 0 }
    -- 2026.12.21.02 (Albert, C3): tiles that are no longer on at install stay on where they already were
    if existing and not saved.keptOn2112 then
        for _, id in ipairs(KEPT_ON) do
            if saved.tiles[id] == nil then saved.tiles[id] = true end
        end
    end
    saved.keptOn2112 = true
    CC.saved = saved
    EVENT_MANAGER:RegisterForEvent(CC.name, EVENT_PLAYER_ACTIVATED, OnActivated)
end

EVENT_MANAGER:RegisterForEvent(CC.name, EVENT_ADD_ON_LOADED, OnLoaded)

-- 2026.12.08.01: the Command Center hands itself to LibFury as the addon that lists the others
-- (CC:Register, CC:TitleIcons, CC.Clock24). LibFury no longer looks for it by name.
LibFury:SetHost(CC)
