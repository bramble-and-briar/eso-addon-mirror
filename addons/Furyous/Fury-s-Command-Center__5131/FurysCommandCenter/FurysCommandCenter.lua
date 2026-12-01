-- Fury's Command Center: one place for all of Fury's addons.
--
--   The strip   a small bar of icons you can drag anywhere: one button per Fury addon and one
--               tile per thing worth knowing (pending applications, open writs...), each with a
--               count. An addon with a tile on the strip is reached through its tiles; an addon
--               with none gets a plain button. Left-click opens, right-click opens that addon's
--               settings, Shift+click gives a menu. Sorted by addon name. Hides in combat.
--   The view    a window with a card per Fury addon (its tiles, Open and Settings) and the other
--               Fury addons you could add, plus the strip's settings (/fury).
--
-- Each Fury addon puts itself and its own tiles here with the calls below, so this addon never
-- names any of them:
--
--   FurysCommandCenter:RegisterAddon({ name, glyph, open, settings, about, order })
--   FurysCommandCenter:RegisterTile({ id, addon, name, glyph, essential, count, open, tip, order })
--   FurysCommandCenter:Changed(id)      -- count one tile again now (nil: every tile)
--
-- See README.md, "For addon authors", for every field.

FurysCommandCenter = {}
local CC = FurysCommandCenter

CC.name = "FurysCommandCenter"
CC.title = "Fury's Command Center"
CC.version = "1.0.7"

------------------------------------------------------------------------------
-- What is registered
------------------------------------------------------------------------------
local addons = {}      -- name -> { name, glyph, open, settings, about, order }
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

function CC.AddonList()
    local list = {}
    for _, entry in pairs(addons) do list[#list + 1] = entry end
    return SortByName(list)
end

-- The tiles of one addon (or of every addon when `addonName` is nil), in order.
function CC.TileList(addonName)
    local list = {}
    for _, tile in pairs(tiles) do
        if addonName == nil or tile.addon == addonName then list[#list + 1] = tile end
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

-- Called by each Fury addon once while it loads.
--   name      the addon's full name, "Fury's Something" (also its key here)
--   glyph     its icon, a "..._up.dds" texture ("..._over.dds" is used on hover when it exists)
--   open      function that opens its main window
--   settings  function that opens its settings (optional)
--   about     one line on what it does, shown on its card (optional)
--   order     no longer used: addons are sorted by name (kept so older calls still work)
function CC:RegisterAddon(entry)
    local old = addons[entry.name]
    addons[entry.name] = entry
    if old and old.fromMenu then entry.fromMenu = nil end
    if CC.Rebuild then CC.Rebuild() end
end

-- The same call, in the same shape, as Fury's Addons Menu's Register, so the shared Theme.lua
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
--   order      where it sits among the addon's tiles, lower first (optional)
function CC:RegisterTile(tile)
    tiles[tile.id] = tile
    if CC.Rebuild then CC.Rebuild() end
end

-- An addon calls this when a tile's number changed, so it shows at once instead of at the next
-- count (every few seconds). nil counts every tile.
function CC:Changed(id)
    if CC.Recount then CC.Recount(id) end
end

-- A tile's number and level right now.
function CC.CountOf(tile)
    if not tile.count then return 0, nil end
    local n, level = tile.count()
    return n or 0, level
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
    if tile.line then return tile.line() end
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
    return tip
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
}
CC.DEFAULTS = DEFAULTS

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
-- Fury addons that still register only with Fury's Addons Menu (until they are updated) get a
-- card and a button here too, from that library's list.
------------------------------------------------------------------------------
local function TakeOverMenuList()
    local menu = FurysAddonMenu
    if type(menu) ~= "table" or type(menu.entries) ~= "table" then return end
    for name, entry in pairs(menu.entries) do
        if not addons[name] then
            addons[name] = { name = name, glyph = entry.glyph, open = entry.open, settings = entry.settings, fromMenu = true }
        end
    end
end

------------------------------------------------------------------------------
-- The other Fury addons in a window's title bar, the same call and options as Fury's Addons
-- Menu's TitleIcons, so the shared Theme.lua can use either: a row of small icons between the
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
    CC.Theme.Tip(icon, entry.name .. "\nLeft-click: open. Right-click: settings.")
    return icon
end

function CC:TitleIcons(win, opts)
    local built = false
    local function Build()
        if built then return end
        built = true
        local others = {}
        for _, entry in ipairs(CC.AddonList()) do
            if entry.name ~= opts.skip then others[#others + 1] = entry end
        end
        local start = opts.start or win:GetNamedChild("StartHere")
        local left = start or opts.label
        local room = opts.rightOf:GetLeft() - (opts.reserve or 0) - left:GetRight() - 24
        local count = zo_min(#others, zo_floor(room / (TITLE_ICON + TITLE_GAP)))
        if count < 1 then return end

        local previous = opts.label
        for i = 1, count do
            local icon = TitleIcon(win:GetName() .. "FuryIcon" .. i, win, others[i])
            icon:SetDimensions(TITLE_ICON, TITLE_ICON)
            icon:SetAnchor(LEFT, previous, RIGHT, i == 1 and 10 or TITLE_GAP, 0)
            icon:SetDrawLayer(DL_CONTROLS)
            icon:SetDrawLevel(1)
            previous = icon
        end

        -- the version moves right of the icons, still on the title's baseline; Start here follows
        opts.version:ClearAnchors()
        opts.version:SetAnchor(BOTTOMLEFT, previous, BOTTOMRIGHT, 8, -3)
        if start then
            local offset = 8 + opts.version:GetTextWidth() + 14
            start:ClearAnchors()
            start:SetAnchor(LEFT, opts.label, RIGHT, 10 + count * (TITLE_ICON + TITLE_GAP) - TITLE_GAP + offset, 0)
        end
    end
    ZO_PreHookHandler(win, "OnEffectivelyShown", Build)
    if not win:IsHidden() then Build() end
end

------------------------------------------------------------------------------
-- Start-up
------------------------------------------------------------------------------
local function Chat(text) CC.Theme.Chat(text) end
CC.Chat = Chat

local HELP = "/fury opens the Command Center, /fury strip shows or hides the strip. Both have a key in Controls > Keybindings > Fury's Addons."

local function Slash(text)
    local word = zo_strlower(zo_strtrim(text or ""))
    if word == "strip" then
        CC.ToggleStrip()
    elseif word == "settings" or word == "options" then
        CC.OpenView("settings")
    elseif word == "demo" then
        CC.Demo()
    elseif word == "help" then
        Chat(HELP)
    else
        CC.ToggleView()
    end
end

ZO_CreateStringId("SI_BINDING_NAME_FURYSCOMMANDCENTER_VIEW", "Open or close Fury's Command Center")
ZO_CreateStringId("SI_BINDING_NAME_FURYSCOMMANDCENTER_STRIP", "Show or hide the Command Center strip")

local function OnActivated()
    EVENT_MANAGER:UnregisterForEvent(CC.name, EVENT_PLAYER_ACTIVATED)
    TakeOverMenuList()
    -- /fury is the Command Center's from now on, even with Fury's Addons Menu still installed.
    SLASH_COMMANDS["/fury"] = Slash
    CC.StartStrip()
    CC.Theme.Welcome(CC.saved, "welcomed", "Welcome to Fury's Command Center. The strip shows your Fury addons and what needs you; left-click an icon to open, right-click for that addon's settings, Shift+click for more. " .. HELP)
end

local function OnLoaded(_, name)
    if name ~= CC.name then return end
    EVENT_MANAGER:UnregisterForEvent(CC.name, EVENT_ADD_ON_LOADED)
    local saved = CC.Theme.SavedVars("FurysCommandCenter_SV")
    for key, value in pairs(DEFAULTS) do
        if saved[key] == nil then saved[key] = value end
    end
    saved.tiles = saved.tiles or {}
    saved.hiddenAddons = saved.hiddenAddons or {}
    CC.saved = saved
    EVENT_MANAGER:RegisterForEvent(CC.name, EVENT_PLAYER_ACTIVATED, OnActivated)
end

SLASH_COMMANDS["/fury"] = Slash
SLASH_COMMANDS["/furycc"] = Slash
EVENT_MANAGER:RegisterForEvent(CC.name, EVENT_ADD_ON_LOADED, OnLoaded)
