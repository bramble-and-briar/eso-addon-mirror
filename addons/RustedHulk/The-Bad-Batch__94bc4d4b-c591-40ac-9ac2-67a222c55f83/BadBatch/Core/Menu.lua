--[[
    The Bad Batch: core menu
    A PvP suite for The Elder Scrolls Online (console / gamepad), by RustedHulk.

    What this file does:
      * Adds a "The Bad Batch" entry (skull icon, gold name) to the gamepad
        main menu, under Campaigns.
      * That entry opens a full-screen settings scene in the "Cards" look:
            TOOL CARDS | OPTIONS (page tabs, value pills) | DETAILS CARD
      * Tools (Alerts, Crown Beam) describe their settings once with
        BadBatch:RegisterTool(...) and this file draws and drives them.

    Colours come from rustedhulk.com (rust, gold, dark brown).

    How the main menu entry works (read from ESO's own source,
    ingame/mainmenu/gamepad/zo_mainmenu_gamepad.lua): the gamepad main menu is
    built from the global table ZO_MENU_ENTRIES every time the menu opens
    (RefreshMainList). Each item is a ZO_GamepadEntryData whose .data has
    name, icon and scene; picking it calls SCENE_MANAGER:Push(scene).
    We insert one more item after Campaigns.

    Lines marked "GUESS:" are not confirmed in game yet.

    ------------------------------------------------------------------------
    RegisterTool format
    ------------------------------------------------------------------------
    BadBatch:RegisterTool({
        id          = "ultcall",            -- unique
        name        = "Ult Call",           -- shown on the tool card
        icon        = "BadBatch/textures/bb_alerts.dds", -- optional, white on clear
        subtitle    = "Ready",              -- optional, second line on the card (default "3 pages")
        description = "One line for the Details panel.",
        picture     = "BadBatch/textures/bb_pic_x.dds", -- optional, square store picture shown above the About text
        order       = 10,                   -- not used: tools are listed alphabetically
        -- kind (0.8.1 tool colour) is no longer used (0.9.1)
        pages = {
            {
                name        = "Announce",
                description = "Details text for the page.",
                options = {
                    { type = "toggle", label = "...", tooltip = "...", default = true,
                      get = function() return sv.x end, set = function(v) sv.x = v end,
                      disabled = function() return false end },              -- disabled is optional
                    { type = "slider", label = "...", min = 0, max = 100, step = 5, default = 50, get = ..., set = ... },
                    { type = "choice", label = "...", choices = { { name = "Shown", data = "stored" }, ... },
                      default = "stored", get = ..., set = ... },
                    { type = "edit",   label = "...", maxChars = 40, default = "", get = ..., set = ... },
                    { type = "button", label = "...", buttonText = "RUN", onClick = function() end },
                    { type = "info",   label = "...", value = function() return "text" end },
                    -- slider extra (0.5.9): valueText = function(v) return "2.5x" end changes how the value reads
                    -- slider extra (0.8.1): unit = "%" is added after the number ("120%")
                    -- 1.7.7, any type: section = "WORN NOW" draws a gold heading above the row,
                    --   sub = "small second line" (text or function)
                    -- 1.8.6, any type: hidden = true leaves the row out (set it on the option table)
                },
                -- 1.7.7: map = "id" shows the "Where it sits" picture beside the page
                -- (see BB:RegisterMapBox)
                -- 0.8.1 status tiles (tiles = {...}) were removed from every page in 0.8.5
                -- (RustedHulk: cluttered; pages show just the settings). Support is kept here.
            },
        },
    })
]]

BadBatch = BadBatch or {}
local BB = BadBatch

-- Change the shown name here only (working name, not final yet).
BB.name        = "BadBatch"          -- folder / manifest name, do not change
BB.displayName = "The Bad Batch"
BB.tagline     = "Cyrodiil PvP Tools"
BB.author      = "RustedHulk"
BB.version     = "1.8.7"
BB.icon        = "BadBatch/textures/badbatch_icon_64.dds"
BB.tools       = BB.tools or {}

local SCENE_NAME = "badBatchMenuGamepad"
local MENU_ENTRY_ID = 9901 -- any number the game does not use for its own entries

---------------------------------------------------------------------------
-- Style (rustedhulk.com)
---------------------------------------------------------------------------

local function Hex(hex, alpha)
    local r = tonumber(hex:sub(1, 2), 16) / 255
    local g = tonumber(hex:sub(3, 4), 16) / 255
    local b = tonumber(hex:sub(5, 6), 16) / 255
    return { r, g, b, alpha or 1 }
end

local COLOR = {
    screen   = Hex("0B0706", 0.94),
    panel    = Hex("1A110E"),
    row      = Hex("2A1A14"),
    edge     = Hex("47190C"),
    rust     = Hex("700500"),
    gold     = Hex("FFDF6E"),
    text     = Hex("F4EFEA"),
    muted    = Hex("B39C90"),
    disabled = Hex("7A6358"),
    track    = Hex("3A231B"),
    chosen   = Hex("47190C"),
    -- Cards look (0.4.0)
    card     = Hex("1A110E"),
    midPanel = Hex("160E0B"),
    rowBg    = Hex("21150F"),
    rowFocus = Hex("2A1A14"),
    pillOff  = Hex("FFFFFF", 0.08),
    pillText = Hex("2A0A06"),
    shadow   = Hex("000000", 0.45),
    cardOff  = Hex("1A110E", 0.55),   -- tool that is switched off
    pillFocus = Hex("FFFFFF", 0.16),
    -- Brand style guide (0.8.1, from the Build page): see STYLE-GUIDE.md
    tile     = Hex("2A1A14"),
    soft     = Hex("E6DCD4"),
    faint    = Hex("8A766C"),
    dark     = Hex("0B0706"),
    red      = Hex("E0675C"),
    orange   = Hex("E8833A"),
    green    = Hex("7BC47F"),
    blue     = Hex("6FA8DC"),
}
-- 0.8.1 style guide: middle panel and rows use the card and tile colours.
COLOR.midPanel = COLOR.card
COLOR.rowBg    = COLOR.tile

-- 0.9.1 (RustedHulk): no more tool colours by kind; every tool uses gold
-- headings and white icons. RegisterTool's kind field is ignored.

-- Shared with the tools, so every module uses the same brand colours.
BB.style = {
    Hex = Hex,
    color = COLOR,
    -- Colour choices for alerts and markers. Keys stay the same as before
    -- (old saves keep working); "yellow" and "cyan" were dropped in 0.8.1.
    accents = {
        { name = "Red",    data = "red",    hex = "E0675C" },
        { name = "Orange", data = "orange", hex = "E8833A" },
        { name = "Gold",   data = "gold",   hex = "FFDF6E" },
        { name = "Green",  data = "green",  hex = "7BC47F" },
        { name = "Blue",   data = "blue",   hex = "6FA8DC" },
        { name = "Purple", data = "purple", hex = "B48CE8" },
        { name = "White",  data = "white",  hex = "F4EFEA" },
    },
    oldAccent = { yellow = "gold", cyan = "blue" },
}
function BB.style.AccentRGB(key)
    key = BB.style.oldAccent[key] or key
    for _, c in ipairs(BB.style.accents) do
        if c.data == key then return Hex(c.hex) end
    end
    return nil
end

local FONT_TITLE  = "ZoFontGamepad42"
local FONT_BIG    = "ZoFontGamepad34"
local FONT_ROW    = "ZoFontGamepad27"
local FONT_SMALL  = "ZoFontGamepad20"

local ROW_HEIGHT = 58
local ROW_GAP    = 8
local MAX_ROWS   = 14   -- controls made per list; how many show depends on screen height

local function Paint(control, color)
    control:SetColor(color[1], color[2], color[3], color[4])
end

---------------------------------------------------------------------------
-- Registration
---------------------------------------------------------------------------

function BB:RegisterTool(def)
    assert(type(def) == "table" and def.id and def.name, "BadBatch:RegisterTool needs id and name")
    for i, tool in ipairs(self.tools) do
        if tool.id == def.id then
            self.tools[i] = def
            self:Refresh()
            return def
        end
    end
    table.insert(self.tools, def)
    -- Alphabetical by shown name.
    table.sort(self.tools, function(a, b)
        if (a.pinned or false) ~= (b.pinned or false) then return a.pinned == true end -- pinned (Bad Batch on/off) first
        local ga, gb = self.GroupOf(a), self.GroupOf(b) -- 1.7.7: by group, then by name
        if ga ~= gb then return ga < gb end
        return zo_strlower(a.name) < zo_strlower(b.name)
    end)
    self:Refresh()
    return def
end

---------------------------------------------------------------------------
-- Option helpers
---------------------------------------------------------------------------

local function IsDisabled(opt)
    return opt.disabled ~= nil and opt.disabled() == true
end

local function ChoiceIndex(opt)
    local value = opt.get and opt.get()
    for i, choice in ipairs(opt.choices or {}) do
        if choice.data == value then return i end
    end
    return 1
end

local function ValueText(opt)
    local t = opt.type
    if t == "toggle" then
        return opt.get() and "On" or "Off"
    elseif t == "slider" then
        local v = opt.get() or 0
        if opt.valueText then return opt.valueText(v) end
        -- 0.8.1: units go on the value ("120%"), not the label
        if opt.step and opt.step < 1 then return string.format("%.1f", v) .. (opt.unit or "") end
        return tostring(zo_round(v)) .. (opt.unit or "")
    elseif t == "choice" then
        local choice = (opt.choices or {})[ChoiceIndex(opt)]
        return choice and choice.name or ""
    elseif t == "edit" then
        local v = opt.get() or ""
        return v ~= "" and v or "—"
    elseif t == "button" then
        return opt.buttonText or "RUN"
    elseif t == "info" then
        if type(opt.value) == "function" then return opt.value() or "" end
        return opt.value or ""
    end
    return ""
end

-- delta is +1 / -1 (right / left). Returns true if something changed.
local function Step(opt, delta)
    if IsDisabled(opt) then return false end
    local t = opt.type
    if t == "toggle" then
        opt.set(not opt.get())
        return true
    elseif t == "slider" then
        local step = opt.step or 1
        local v = (opt.get() or opt.min or 0) + delta * step
        v = zo_clamp(v, opt.min or 0, opt.max or 100)
        -- avoid float drift on 0.5 steps
        v = zo_round(v / step) * step
        if v ~= opt.get() then opt.set(v) return true end
    elseif t == "choice" then
        local list = opt.choices or {}
        if #list == 0 then return false end
        local i = ChoiceIndex(opt) + delta
        if i > #list then i = 1 elseif i < 1 then i = #list end
        opt.set(list[i].data)
        return true
    end
    return false
end

local function ResetToDefault(opt)
    if opt.default ~= nil and opt.set and opt.type ~= "button" and opt.type ~= "info" then
        opt.set(opt.default)
    end
end

---------------------------------------------------------------------------
-- Building the screen: the "Cards" look (plain controls, no XML)
---------------------------------------------------------------------------
-- Rounded shapes come from one white disc texture (bb_circle.dds): its four
-- quarters make the corners and three plain rectangles fill the rest. The
-- pieces never overlap, so see-through colours stay even.
--
--   header:  skull  THE BAD BATCH  [PVP TOOLS]                v0.4.0 · BY RUSTEDHULK
--   left:    tool cards under group headings (selected card is rust with a gold ring)
--   middle:  rounded panel, tool name, page tabs between L1 and R1, option rows
--   right:   details card with a rust icon tile

local wm = WINDOW_MANAGER
local CIRCLE = "BadBatch/textures/bb_circle.dds"

-- Draw levels, higher draws on top.
local L_BG, L_SHADOW, L_CARD, L_ACCENT, L_RING, L_ROW, L_PILL, L_BAR, L_ICON, L_TEXT = 0, 1, 2, 3, 4, 5, 6, 7, 8, 10

-- Layout (UI units; the gamepad UI is 1920 wide)
local SIDE, TOP, BOTTOM, GAP = 60, 150, -110, 28
local LEFT_W, RIGHT_W = 380, 460
-- 1.7.7 Menu A (RustedHulk): one short card per tool, sorted under group headings.
local CARD_H, CARD_GAP, CARD_R = 50, 6, 14
local GROUP_H = 40      -- a group heading, between two cards
local MAX_TOOLS, MAX_GROUPS = 14, 4
local TOOL_GROUPS = { "FIGHT", "GROUP & WAR", "SETUP", "OTHER" }
local TOOL_GROUP = {
    pvpalerts = 1, bars = 1, geartimers = 1, quickstats = 1,
    crownbeam = 2, ulttracker = 2, kdcounter = 2,
    autoaccept = 3, build = 3, sensitivity = 3,
}
local function GroupOf(tool)
    if tool.pinned then return 0 end
    return TOOL_GROUP[tool.id] or #TOOL_GROUPS
end
local PANEL_R = 22
-- 1.7.7 page tabs (RustedHulk's pick): L1 and R1 at the ends, names on a thin
-- line, gold underline on the current page.
local TAB_H, MAX_TABS = 48, 8
local PAD_W, PAD_H, PAD_SIDE, PAD_GAP = 56, 38, 26, 20
local SECT_H, MAX_SECTIONS = 42, 8     -- gold heading above a row
local ROW_SUB_H = 64                   -- a row with a small second line
local MAP_W, MAP_H = 396, 223          -- "Where it sits"
-- 0.8.1 style guide: tool name heading, status tiles, accent line
local TITLE_Y, TITLE_H = 20, 50
local TILE_H, TILE_GAP, MAX_TILES, TILE_R = 128, 14, 3, 14
local SECTION_H = 30
local ACCENT_H = 4
local HINT_H, FOOTER_H = 30, 46
local SWITCH_W, SWITCH_H, KNOB, KNOB_INSET = 66, 36, 26, 5
local ROW_R = 12
local PILL_H = 40
local TRACK_W = 160

-- Square store pictures (1024 x 1024, DXT1) shown in the About panel when a tool card
-- is highlighted. A tool can also pass its own with RegisterTool{ picture = }.
local STORE_PICTURES = {
    badbatch    = "BadBatch/textures/bb_pic_badbatch.dds",
    pvpalerts   = "BadBatch/textures/bb_pic_pvpalerts.dds",
    crownbeam   = "BadBatch/textures/bb_pic_crownbeam.dds",
    kdcounter   = "BadBatch/textures/bb_pic_kdcounter.dds",
    sensitivity = "BadBatch/textures/bb_pic_sensitivity.dds",
    ulttracker  = "BadBatch/textures/bb_pic_ulttracker.dds",
    autoaccept  = "BadBatch/textures/bb_pic_autoaccept.dds",
    build       = "BadBatch/textures/bb_pic_build.dds", -- 1.3.5
    geartimers  = "BadBatch/textures/bb_pic_geartimers.dds", -- 1.8.1
    quickstats  = "BadBatch/textures/bb_pic_quickstats.dds", -- 1.8.1
}
BB.GroupOf = GroupOf
local PIC_TOP, PIC_GAP = 32, 22

local function Tex(name, parent, color, level)
    local t = wm:CreateControl(name, parent, CT_TEXTURE)
    Paint(t, color)
    t:SetDrawLevel(level or L_CARD)
    return t
end

local function Label(name, parent, font, color, align)
    local l = wm:CreateControl(name, parent, CT_LABEL)
    l:SetFont(font)
    Paint(l, color)
    l:SetHorizontalAlignment(align or TEXT_ALIGN_LEFT)
    l:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    l:SetDrawLevel(L_TEXT)
    return l
end

local function Icon(name, parent, size, color)
    local t = wm:CreateControl(name, parent, CT_TEXTURE)
    t:SetDimensions(size, size)
    t:SetDrawLevel(L_ICON)
    Paint(t, color)
    return t
end

-- One-line text: never wraps letter by letter, cuts off with "..." instead.
local function OneLine(l)
    l:SetMaxLineCount(1)
    l:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
end

local CORNERS = {
    { "TL", TOPLEFT,     0,   0.5, 0,   0.5 },
    { "TR", TOPRIGHT,    0.5, 1,   0,   0.5 },
    { "BL", BOTTOMLEFT,  0,   0.5, 0.5, 1   },
    { "BR", BOTTOMRIGHT, 0.5, 1,   0.5, 1   },
}

-- A rounded box. Give it anchors or a size like any control
-- (at least 2 x radius each way). Recolour it with PaintBox.
-- Every round corner, plus a plain square stand-in for each. The square ones
-- show only if bb_circle.dds fails to load (0.4.0 on PS5 drew no corners at
-- all, leaving cross-shaped boxes).
BB.roundCorners, BB.squareCorners = BB.roundCorners or {}, BB.squareCorners or {}

local function RBox(name, parent, radius, color, level)
    local box = wm:CreateControl(name, parent, CT_CONTROL)
    box.parts = {}
    for _, c in ipairs(CORNERS) do
        local t = Tex(name .. c[1], box, color, level)
        t:SetTexture(CIRCLE)
        t:SetTextureCoords(c[3], c[4], c[5], c[6])
        t:SetDimensions(radius, radius)
        t:SetAnchor(c[2], box, c[2], 0, 0)
        box.parts[#box.parts + 1] = t
        BB.roundCorners[#BB.roundCorners + 1] = t
        local sq = Tex(name .. c[1] .. "Sq", box, color, level)
        sq:SetDimensions(radius, radius)
        sq:SetAnchor(c[2], box, c[2], 0, 0)
        sq:SetHidden(true)
        box.parts[#box.parts + 1] = sq
        BB.squareCorners[#BB.squareCorners + 1] = sq
    end
    local mid = Tex(name .. "C", box, color, level)
    mid:SetAnchor(TOPLEFT, box, TOPLEFT, radius, 0)
    mid:SetAnchor(BOTTOMRIGHT, box, BOTTOMRIGHT, -radius, 0)
    local left = Tex(name .. "L", box, color, level)
    left:SetAnchor(TOPLEFT, box, TOPLEFT, 0, radius)
    left:SetAnchor(BOTTOMRIGHT, box, BOTTOMLEFT, radius, -radius)
    local right = Tex(name .. "R", box, color, level)
    right:SetAnchor(TOPLEFT, box, TOPRIGHT, -radius, radius)
    right:SetAnchor(BOTTOMRIGHT, box, BOTTOMRIGHT, 0, -radius)
    box.parts[#box.parts + 1] = mid
    box.parts[#box.parts + 1] = left
    box.parts[#box.parts + 1] = right
    return box
end

local function PaintBox(box, color)
    for _, t in ipairs(box.parts) do Paint(t, color) end
end
BB.style.RBox, BB.style.PaintBox, BB.style.Paint = RBox, PaintBox, Paint -- for tools' on-screen pieces

-- true / false once the game has had time to load our textures, nil before.
local function TextureLoaded(control)
    if not control.IsTextureLoaded then return true end -- can't tell: assume fine
    return control:IsTextureLoaded()
end

-- Sets an icon, falling back to the skull if the file did not load.
function BB:SetIcon(control, path)
    control:SetTexture(path or self.icon)
    if self.texturesSettled and path and path ~= self.icon and not TextureLoaded(control) then
        control:SetTexture(self.icon)
        self.missingTextures = self.missingTextures or {}
        self.missingTextures[path] = true
    end
end

-- Round corners if bb_circle.dds loaded, else square ones.
function BB:CheckCorners()
    if not self.texturesSettled then return end
    local probe = self.roundCorners[1]
    local round = probe == nil or TextureLoaded(probe)
    if round == self.cornersRound then return end
    self.cornersRound = round
    for _, t in ipairs(self.roundCorners) do t:SetHidden(not round) end
    for _, t in ipairs(self.squareCorners) do t:SetHidden(round) end
end

-- What loaded, for the On / Off page (helps tell a missing file from a bug).
function BB:TextureStatus()
    if not self.texturesSettled then return "Checking..." end
    local missing = {}
    if self.cornersRound == false then missing[#missing + 1] = "corners" end
    for path in pairs(self.missingTextures or {}) do
        missing[#missing + 1] = path:match("([^/]+)%.dds$") or path
    end
    if #missing == 0 then return "All loaded" end
    return "Missing: " .. table.concat(missing, ", ")
end

-- A card: soft shadow below, rounded fill on top.
local function Card(name, parent, radius, color, shadowDrop)
    local c = wm:CreateControl(name, parent, CT_CONTROL)
    c.shadow = RBox(name .. "Shadow", c, radius, COLOR.shadow, L_SHADOW)
    c.shadow:SetAnchor(TOPLEFT, c, TOPLEFT, 0, shadowDrop or 6)
    c.shadow:SetAnchor(BOTTOMRIGHT, c, BOTTOMRIGHT, 0, shadowDrop or 6)
    c.bg = RBox(name .. "Bg", c, radius, color, L_CARD)
    c.bg:SetAnchorFill(c)
    -- gold line along the straight part of the top edge (selected / focused)
    c.accent = Tex(name .. "Accent", c, COLOR.gold, L_ACCENT)
    c.accent:SetHeight(ACCENT_H)
    c.accent:SetAnchor(TOPLEFT, c, TOPLEFT, radius, 0)
    c.accent:SetAnchor(TOPRIGHT, c, TOPRIGHT, -radius, 0)
    c.accent:SetHidden(true)
    return c
end

-- Width of a text in a font. GUESS: GetTextWidth on a label that is shown
-- but fully see-through measures right away; else falls back to an estimate.
function BB:TextWidth(text, font)
    local m = self.measure
    m:SetFont(font)
    m:SetText(text or "")
    local w = m:GetTextWidth() or 0
    if w <= 0 then w = #(text or "") * ((font == FONT_SMALL) and 11 or 14) end
    return w
end

function BB:MiddleWidth()
    local w = self.mid and self.mid:GetWidth() or 0
    if w <= 0 then w = (GuiRoot:GetWidth() or 1920) - 2 * SIDE - LEFT_W - RIGHT_W - 2 * GAP end
    return w
end

local function MakeToolCard(name, parent)
    local c = wm:CreateControl(name, parent, CT_CONTROL)
    c:SetDimensions(LEFT_W, CARD_H)
    -- selected card: gold ring = gold box with the card 2px inside it
    c.ring = RBox(name .. "Ring", c, CARD_R + 2, COLOR.gold, L_CARD)
    c.ring:SetAnchor(TOPLEFT, c, TOPLEFT, -2, -2)
    c.ring:SetAnchor(BOTTOMRIGHT, c, BOTTOMRIGHT, 2, 2)
    c.bg = RBox(name .. "Bg", c, CARD_R, COLOR.card, L_ACCENT)
    c.bg:SetAnchorFill(c)
    c.icon = Icon(name .. "Icon", c, 28, COLOR.muted)
    c.icon:SetAnchor(LEFT, c, LEFT, 20, 0)
    c.sub = Label(name .. "Sub", c, FONT_SMALL, COLOR.muted, TEXT_ALIGN_RIGHT)
    c.sub:SetAnchor(RIGHT, c, RIGHT, -20, 0)
    c.sub:SetDimensions(50, 30)
    OneLine(c.sub)
    c.name = Label(name .. "Name", c, FONT_ROW, COLOR.text)
    c.name:SetAnchor(LEFT, c, LEFT, 64, 0)
    c.name:SetDimensions(LEFT_W - 64 - 78, 36)
    OneLine(c.name)
    return c
end

local function MakeTab(name, parent)
    local t = wm:CreateControl(name, parent, CT_CONTROL)
    t:SetHeight(TAB_H)
    t.label = Label(name .. "Label", t, FONT_ROW, COLOR.muted, TEXT_ALIGN_CENTER)
    t.label:SetAnchor(TOPLEFT, t, TOPLEFT, 0, 0)
    t.label:SetAnchor(BOTTOMRIGHT, t, BOTTOMRIGHT, 0, -8)
    OneLine(t.label)
    t.line = Tex(name .. "Line", t, COLOR.gold, L_PILL)
    t.line:SetHeight(4)
    t.line:SetAnchor(BOTTOMLEFT, t, BOTTOMLEFT, 0, 0)
    t.line:SetAnchor(BOTTOMRIGHT, t, BOTTOMRIGHT, 0, 0)
    return t
end

-- The L1 / R1 sign at each end of the tabs: the game's own button picture for
-- this controller, or a drawn "L1" box if the game gives none.
-- GUESS: GetGamepadIconPathForKeyCode returns the PS5 shoulder button art.
local function MakePad(name, parent, key, text)
    local p = wm:CreateControl(name, parent, CT_CONTROL)
    p:SetDimensions(PAD_W, PAD_H)
    local path
    if GetGamepadIconPathForKeyCode and key then
        local ok, a = pcall(GetGamepadIconPathForKeyCode, key, false)
        if ok and type(a) == "string" and a ~= "" then path = a end
    end
    if path then
        p.icon = Icon(name .. "Icon", p, 52, COLOR.text)
        p.icon:SetTexture(path)
        p.icon:SetAnchor(CENTER, p, CENTER, 0, 0)
    else
        p.edge = RBox(name .. "Edge", p, 10, COLOR.text, L_PILL)
        p.edge:SetAnchorFill(p)
        p.fill = RBox(name .. "Fill", p, 8, COLOR.midPanel, L_BAR)
        p.fill:SetAnchor(TOPLEFT, p, TOPLEFT, 2, 2)
        p.fill:SetAnchor(BOTTOMRIGHT, p, BOTTOMRIGHT, -2, -2)
        p.text = Label(name .. "Text", p, FONT_SMALL, COLOR.text, TEXT_ALIGN_CENTER)
        p.text:SetAnchorFill(p)
        p.text:SetText(text)
    end
    return p
end

-- 0.8.1 status tile (style guide: small caps label, big number, faint sub-line;
-- or a status pill; or a few lines of small text).
local function MakeTile(name, parent)
    local t = wm:CreateControl(name, parent, CT_CONTROL)
    t:SetHeight(TILE_H)
    t.bg = RBox(name .. "Bg", t, TILE_R, COLOR.dark, L_ROW)
    t.bg:SetAnchorFill(t)
    t.label = Label(name .. "Label", t, FONT_SMALL, COLOR.gold)
    t.label:SetAnchor(TOPLEFT, t, TOPLEFT, 18, 10)
    t.label:SetAnchor(TOPRIGHT, t, TOPRIGHT, -18, 10)
    t.label:SetHeight(26)
    OneLine(t.label)
    t.value = Label(name .. "Value", t, FONT_TITLE, COLOR.text)
    t.value:SetAnchor(TOPLEFT, t, TOPLEFT, 18, 38)
    t.value:SetAnchor(TOPRIGHT, t, TOPRIGHT, -18, 38)
    t.value:SetHeight(50)
    OneLine(t.value)
    t.sub = Label(name .. "Sub", t, FONT_SMALL, COLOR.faint)
    t.sub:SetAnchor(BOTTOMLEFT, t, BOTTOMLEFT, 18, -8)
    t.sub:SetAnchor(BOTTOMRIGHT, t, BOTTOMRIGHT, -18, -8)
    t.sub:SetHeight(26)
    OneLine(t.sub)
    t.pill = RBox(name .. "Pill", t, 18, COLOR.gold, L_PILL)
    t.pill:SetHeight(36)
    t.pill:SetAnchor(TOPLEFT, t, TOPLEFT, 18, 46)
    t.pillText = Label(name .. "PillText", t, FONT_SMALL, COLOR.dark, TEXT_ALIGN_CENTER)
    t.pillText:SetAnchorFill(t.pill)
    t.text = Label(name .. "Text", t, FONT_SMALL, COLOR.soft)
    t.text:SetAnchor(TOPLEFT, t, TOPLEFT, 18, 38)
    t.text:SetAnchor(BOTTOMRIGHT, t, BOTTOMRIGHT, -18, -8)
    t.text:SetVerticalAlignment(TEXT_ALIGN_TOP)
    return t
end

-- Each control type has its own look (0.4.2 review):
--   toggle  switch (knob right and gold = On)
--   choice  < Value >
--   slider  bar + number
--   edit    text field (pill)
--   button  solid button (rust, gold when focused)
--   info    plain grey text
local function MakeOptionRow(name, parent)
    local r = wm:CreateControl(name, parent, CT_CONTROL)
    r:SetHeight(ROW_HEIGHT)
    -- focused row: gold ring = gold box with the row box 2px inside it
    r.ring = RBox(name .. "Ring", r, ROW_R, COLOR.gold, L_RING)
    r.ring:SetAnchorFill(r)
    r.bg = RBox(name .. "Bg", r, ROW_R - 2, COLOR.rowBg, L_ROW)
    r.bg:SetAnchor(TOPLEFT, r, TOPLEFT, 2, 2)
    r.bg:SetAnchor(BOTTOMRIGHT, r, BOTTOMRIGHT, -2, -2)
    r.label = Label(name .. "Label", r, FONT_ROW, COLOR.text)
    OneLine(r.label)
    r.sub = Label(name .. "Sub", r, FONT_SMALL, COLOR.muted) -- 1.7.7
    r.sub:SetHeight(24)
    OneLine(r.sub)

    -- pill: edit field / button
    r.pill = RBox(name .. "Pill", r, PILL_H / 2, COLOR.pillOff, L_PILL)
    r.pill:SetHeight(PILL_H)
    r.pill:SetAnchor(RIGHT, r, RIGHT, -14, 0)
    r.value = Label(name .. "Value", r, FONT_ROW, COLOR.text, TEXT_ALIGN_CENTER)
    r.value:SetAnchor(TOPLEFT, r.pill, TOPLEFT, 12, 0)
    r.value:SetAnchor(BOTTOMRIGHT, r.pill, BOTTOMRIGHT, -12, 0)
    OneLine(r.value)

    -- slider bar
    r.track = Tex(name .. "Track", r, COLOR.track, L_PILL)
    r.track:SetDimensions(TRACK_W, 6)
    r.track:SetAnchor(RIGHT, r.pill, LEFT, -16, 0)
    r.bar = Tex(name .. "Bar", r, COLOR.gold, L_BAR)
    r.bar:SetHeight(6)
    r.bar:SetAnchor(LEFT, r.track, LEFT, 0, 0)

    -- toggle switch
    r.switch = wm:CreateControl(name .. "Switch", r, CT_CONTROL)
    r.switch:SetDimensions(SWITCH_W, SWITCH_H)
    r.switch:SetAnchor(RIGHT, r, RIGHT, -18, 0)
    r.switchTrack = RBox(name .. "SwTrack", r.switch, SWITCH_H / 2, COLOR.pillOff, L_PILL)
    r.switchTrack:SetAnchorFill(r.switch)
    r.knob = RBox(name .. "SwKnob", r.switch, KNOB / 2, COLOR.muted, L_BAR)
    r.knob:SetDimensions(KNOB, KNOB)
    r.switchText = Label(name .. "SwText", r, FONT_SMALL, COLOR.muted, TEXT_ALIGN_RIGHT)
    r.switchText:SetAnchor(RIGHT, r.switch, LEFT, -12, 0)
    return r
end

-- 1.7.7 "Where it sits": a small picture of the screen beside a Display page.
-- A tool adds its panel with BB:RegisterMapBox(id, name, fn); fn returns
-- left, top, width, height in screen units, or nil to leave it out.
BB.mapBoxes = BB.mapBoxes or {}

function BB:RegisterMapBox(id, name, fn)
    for _, b in ipairs(self.mapBoxes) do
        if b.id == id then b.name, b.fn = name, fn return end
    end
    table.insert(self.mapBoxes, { id = id, name = name, fn = fn })
end

function BB:CreateMap(right, above)
    local m = wm:CreateControl("BadBatchMenuMap", right, CT_CONTROL)
    m:SetDimensions(MAP_W, MAP_H + 34)
    m:SetAnchor(TOPLEFT, above, BOTTOMLEFT, 0, 22)
    m.head = Label("BadBatchMenuMapHead", m, FONT_SMALL, COLOR.muted)
    m.head:SetAnchor(TOPLEFT, m, TOPLEFT, 0, 0)
    m.head:SetDimensions(MAP_W, 28)
    m.head:SetText("WHERE IT SITS")
    m.edge = Tex("BadBatchMenuMapEdge", m, COLOR.edge, L_ACCENT)
    m.edge:SetDimensions(MAP_W, MAP_H)
    m.edge:SetAnchor(TOPLEFT, m, TOPLEFT, 0, 34)
    m.back = Tex("BadBatchMenuMapBack", m, COLOR.dark, L_RING)
    m.back:SetAnchor(TOPLEFT, m.edge, TOPLEFT, 2, 2)
    m.back:SetAnchor(BOTTOMRIGHT, m.edge, BOTTOMRIGHT, -2, -2)
    m.boxes = {}
    for i = 1, 4 do
        local b = wm:CreateControl("BadBatchMenuMapBox" .. i, m, CT_CONTROL)
        b.ring = Tex("BadBatchMenuMapRing" .. i, b, COLOR.gold, L_ROW)
        b.ring:SetAnchorFill(b)
        b.fill = Tex("BadBatchMenuMapFill" .. i, b, COLOR.tile, L_PILL)
        b.fill:SetAnchor(TOPLEFT, b, TOPLEFT, 2, 2)
        b.fill:SetAnchor(BOTTOMRIGHT, b, BOTTOMRIGHT, -2, -2)
        b.label = Label("BadBatchMenuMapLabel" .. i, b, FONT_SMALL, COLOR.text, TEXT_ALIGN_CENTER)
        b.label:SetAnchorFill(b)
        OneLine(b.label)
        m.boxes[i] = b
    end
    m:SetHidden(true)
    self.map = m
end

function BB:DrawMap(current)
    local m = self.map
    m:SetHidden(current == nil)
    if not current then return end
    local gw, gh = GuiRoot:GetWidth() or 1920, GuiRoot:GetHeight() or 1080
    local n = 0
    for _, def in ipairs(self.mapBoxes) do
        local ok, l, t, w, h = pcall(def.fn)
        if ok and l and n < #m.boxes then
            n = n + 1
            local b, on = m.boxes[n], def.id == current
            local bw = zo_clamp(w / gw * MAP_W, 24, MAP_W)
            local bh = zo_clamp(h / gh * MAP_H, 22, MAP_H)
            b:SetHidden(false)
            b:SetDimensions(bw, bh)
            b:ClearAnchors()
            b:SetAnchor(TOPLEFT, m.edge, TOPLEFT, zo_clamp(l / gw * MAP_W, 0, MAP_W - bw), zo_clamp(t / gh * MAP_H, 0, MAP_H - bh))
            Paint(b.ring, on and COLOR.gold or COLOR.edge)
            Paint(b.fill, on and COLOR.rust or COLOR.tile)
            Paint(b.label, on and COLOR.text or COLOR.soft)
            b.label:SetText(def.name)
        end
    end
    for i = n + 1, #m.boxes do m.boxes[i]:SetHidden(true) end
end

function BB:CreateScreen()
    if self.tlw then return end

    local tlw = wm:CreateTopLevelWindow("BadBatchMenu")
    tlw:SetAnchorFill(GuiRoot)
    tlw:SetHidden(true)
    self.tlw = tlw

    -- Stops short of the bottom so it never covers the game's keybind strip.
    local bg = Tex("BadBatchMenuBg", tlw, COLOR.screen, L_BG)
    bg:SetAnchor(TOPLEFT, tlw, TOPLEFT, 0, 0)
    bg:SetAnchor(BOTTOMRIGHT, tlw, BOTTOMRIGHT, 0, -90)

    -- For measuring text (shown, but fully see-through).
    local measure = Label("BadBatchMenuMeasure", tlw, FONT_ROW, COLOR.text)
    measure:SetAnchor(TOPLEFT, tlw, TOPLEFT, 0, 0)
    measure:SetAlpha(0)
    self.measure = measure

    -- Header: skull, name, "PVP TOOLS" in plain gold, version and author on the right.
    local icon = Icon("BadBatchMenuIcon", tlw, 64, COLOR.text)
    icon:SetTexture(self.icon)
    icon:SetAnchor(TOPLEFT, tlw, TOPLEFT, SIDE, 44)

    local title = Label("BadBatchMenuTitle", tlw, FONT_TITLE, COLOR.text)
    title:SetAnchor(LEFT, icon, RIGHT, 18, 0)
    title:SetText(zo_strupper(self.displayName))

    local tag = Label("BadBatchMenuTag", tlw, FONT_ROW, COLOR.gold)
    tag:SetAnchor(LEFT, title, RIGHT, 20, 3)
    tag:SetText("PVP TOOLS")

    local byline = Label("BadBatchMenuBy", tlw, FONT_SMALL, COLOR.muted, TEXT_ALIGN_RIGHT)
    byline:SetAnchor(RIGHT, tlw, TOPRIGHT, -SIDE, 76)
    byline:SetText("V" .. self.version .. "  ·  BY " .. zo_strupper(self.author))

    -- Left: tool cards
    self.groupHeads = {}
    for i = 1, MAX_GROUPS do
        local h = Label("BadBatchMenuGroup" .. i, tlw, FONT_SMALL, COLOR.muted)
        h:SetDimensions(LEFT_W - 20, 30)
        h:SetHidden(true)
        self.groupHeads[i] = h
    end
    self.cards = {}
    for i = 1, MAX_TOOLS do
        local c = MakeToolCard("BadBatchMenuTool" .. i, tlw)
        c:SetHidden(true)
        self.cards[i] = c
    end

    -- Right: details card. Explains the highlighted tool or setting.
    local right = Card("BadBatchMenuDetails", tlw, PANEL_R, COLOR.card, 8)
    right:SetAnchor(TOPRIGHT, tlw, TOPRIGHT, -SIDE, TOP)
    right:SetAnchor(BOTTOMRIGHT, tlw, BOTTOMRIGHT, -SIDE, BOTTOM)
    right:SetWidth(RIGHT_W)
    local textW = RIGHT_W - 64
    local dKicker = Label("BadBatchMenuDKicker", right, FONT_SMALL, COLOR.gold)
    dKicker:SetAnchor(TOPLEFT, right, TOPLEFT, 32, 32)
    dKicker:SetWidth(textW)
    OneLine(dKicker)
    local dTitle = Label("BadBatchMenuDTitle", right, FONT_BIG, COLOR.text)
    dTitle:SetAnchor(TOPLEFT, dKicker, BOTTOMLEFT, 0, 6)
    dTitle:SetWidth(textW)
    dTitle:SetVerticalAlignment(TEXT_ALIGN_TOP)
    local dText = Label("BadBatchMenuDText", right, FONT_ROW, COLOR.muted)
    dText:SetAnchor(TOPLEFT, dTitle, BOTTOMLEFT, 0, 16)
    dText:SetWidth(textW)
    dText:SetVerticalAlignment(TEXT_ALIGN_TOP)
    local dDefault = Label("BadBatchMenuDDefault", right, FONT_SMALL, COLOR.gold)
    dDefault:SetAnchor(TOPLEFT, dText, BOTTOMLEFT, 0, 18)
    dDefault:SetWidth(textW)
    dDefault:SetVerticalAlignment(TEXT_ALIGN_TOP)
    local dNote = Label("BadBatchMenuDNote", right, FONT_SMALL, COLOR.disabled)
    dNote:SetAnchor(TOPLEFT, dDefault, BOTTOMLEFT, 0, 8)
    dNote:SetWidth(textW)
    dNote:SetVerticalAlignment(TEXT_ALIGN_TOP)
    -- Store picture of the highlighted tool (About view only), centred at the top
    local dPic = wm:CreateControl("BadBatchMenuDPicture", right, CT_TEXTURE)
    dPic:SetDimensions(textW, textW)
    dPic:SetAnchor(TOPLEFT, right, TOPLEFT, 32, PIC_TOP)
    dPic:SetDrawLevel(L_ICON)
    dPic:SetHidden(true)
    self.dPic = dPic
    -- One invisible probe per picture, so a missing file is known. 1.6.3: the
    -- pictures load when the menu first opens (BB:LoadPictures), not at login.
    self.picProbes = {}
    for id, path in pairs(STORE_PICTURES) do
        local probe = wm:CreateControl("BadBatchMenuPicProbe_" .. id, right, CT_TEXTURE)
        probe:SetDimensions(4, 4)
        probe:SetAnchor(TOPLEFT, right, TOPLEFT, 0, 0)
        probe:SetAlpha(0.01) -- near-invisible; fully transparent controls may skip loading
        self.picProbes[path] = probe
    end
    self.right = right
    self:CreateMap(right, dNote)
    self.dKicker, self.dTitle, self.dText, self.dDefault, self.dNote = dKicker, dTitle, dText, dDefault, dNote

    -- Middle: page tabs (or a one-line hint), option rows, grey info footer
    local mid = Card("BadBatchMenuOptions", tlw, PANEL_R, COLOR.midPanel, 8)
    mid:SetAnchor(TOPLEFT, tlw, TOPLEFT, SIDE + LEFT_W + GAP, TOP)
    mid:SetAnchor(BOTTOMRIGHT, tlw, BOTTOMRIGHT, -(SIDE + RIGHT_W + GAP), BOTTOM)
    mid.title = Label("BadBatchMenuMidTitle", mid, FONT_BIG, COLOR.gold)
    mid.title:SetAnchor(TOPLEFT, mid, TOPLEFT, 32, TITLE_Y)
    mid.title:SetAnchor(TOPRIGHT, mid, TOPRIGHT, -32, TITLE_Y)
    mid.title:SetHeight(TITLE_H - 6)
    OneLine(mid.title)
    mid.tiles = {}
    for i = 1, MAX_TILES do
        local t = MakeTile("BadBatchMenuTile" .. i, mid)
        t:SetHidden(true)
        mid.tiles[i] = t
    end
    mid.section = Label("BadBatchMenuSection", mid, FONT_SMALL, COLOR.muted)
    mid.section:SetHeight(SECTION_H)
    mid.section:SetText("SETTINGS")
    self.tabs = {}
    for i = 1, MAX_TABS do
        local t = MakeTab("BadBatchMenuTab" .. i, mid)
        t:SetHidden(true)
        self.tabs[i] = t
    end
    mid.tabRule = Tex("BadBatchMenuTabRule", mid, COLOR.edge, L_ROW)
    mid.tabRule:SetHeight(2)
    mid.tabRule:SetAnchor(TOPLEFT, mid, TOPLEFT, PAD_SIDE + PAD_W + PAD_GAP, TITLE_Y + TITLE_H + 8 + TAB_H - 3)
    mid.tabRule:SetAnchor(TOPRIGHT, mid, TOPRIGHT, -(PAD_SIDE + PAD_W + PAD_GAP), TITLE_Y + TITLE_H + 8 + TAB_H - 3)
    mid.padL = MakePad("BadBatchMenuPadL", mid, KEY_GAMEPAD_LEFT_SHOULDER, "L1")
    mid.padL:SetAnchor(TOPLEFT, mid, TOPLEFT, PAD_SIDE, TITLE_Y + TITLE_H + 12)
    mid.padR = MakePad("BadBatchMenuPadR", mid, KEY_GAMEPAD_RIGHT_SHOULDER, "R1")
    mid.padR:SetAnchor(TOPRIGHT, mid, TOPRIGHT, -PAD_SIDE, TITLE_Y + TITLE_H + 12)
    mid.sections = {}
    for i = 1, MAX_SECTIONS do
        local h = Label("BadBatchMenuSect" .. i, mid, FONT_SMALL, COLOR.gold)
        h:SetHeight(SECT_H - 4)
        h:SetHidden(true)
        mid.sections[i] = h
    end
    mid.hint = Label("BadBatchMenuHint", mid, FONT_SMALL, COLOR.muted)
    mid.hint:SetHeight(HINT_H)
    OneLine(mid.hint)
    mid.rows = {}
    for i = 1, MAX_ROWS do
        local r = MakeOptionRow("BadBatchMenuOptRow" .. i, mid)
        r:SetHidden(true)
        mid.rows[i] = r
    end
    mid.footerRule = Tex("BadBatchMenuFooterRule", mid, COLOR.edge, L_ACCENT)
    mid.footerRule:SetHeight(1)
    mid.footerRule:SetAnchor(BOTTOMLEFT, mid, BOTTOMLEFT, 32, -FOOTER_H)
    mid.footerRule:SetAnchor(BOTTOMRIGHT, mid, BOTTOMRIGHT, -32, -FOOTER_H)
    mid.footer = Label("BadBatchMenuFooter", mid, FONT_SMALL, COLOR.faint)
    mid.footer:SetAnchor(TOPLEFT, mid.footerRule, BOTTOMLEFT, 0, 4)
    mid.footer:SetAnchor(BOTTOMRIGHT, mid, BOTTOMRIGHT, -32, -8)
    mid.footer:SetVerticalAlignment(TEXT_ALIGN_TOP)
    self.mid = mid

    -- Hidden edit box for text options. GUESS: on console, giving an edit box
    -- focus opens the system keyboard, as the chat box does.
    local edit = wm:CreateControlFromVirtual("BadBatchMenuEdit", tlw, "ZO_DefaultEditForBackdrop")
    edit:SetDimensions(10, 10)
    edit:SetAnchor(TOPLEFT, tlw, TOPLEFT, -100, -100)
    edit:SetHandler("OnEnter", function(e) e:LoseFocus() end)
    edit:SetHandler("OnFocusLost", function(e) self:FinishEdit(e:GetText()) end)
    self.edit = edit
end

---------------------------------------------------------------------------
-- State and drawing
---------------------------------------------------------------------------
-- focus: "tools" (left cards) or "options" (rows of the current page tab).
-- L1 / R1 switch page tabs. Options marked diag = true are not rows: they
-- show as grey text in the page's Info footer.

function BB:ResetState()
    self.state = { focus = "tools", tool = 1, page = 1, option = 1, scroll = 0 }
end

-- 1.7.7: rows can be taller (a second line) or have a heading above them.
local function RowHeight(opt) return opt.sub and ROW_SUB_H or ROW_HEIGHT end
local function SectionHeight(opt) return opt.section and SECT_H or 0 end

-- Space for rows, from rowsTop to the footer.
function BB:RowSpace()
    local h = self.mid and self.mid:GetHeight() or 0
    if h <= 0 then h = (GuiRoot:GetHeight() or 1080) - TOP + BOTTOM end
    return h - (self.rowsTop or 130) - (self.hasFooter and FOOTER_H or 0) - 12
end

-- How many rows fit when the list starts at row "first" (at least 1).
function BB:RowsThatFit(items, first)
    local space, used, n = self:RowSpace(), 0, 0
    for i = first, #items do
        used = used + SectionHeight(items[i]) + RowHeight(items[i])
        if used > space or n >= MAX_ROWS then break end
        used = used + ROW_GAP
        n = n + 1
    end
    return math.max(n, 1)
end

-- 1.6.3: loads the store pictures, the first time the menu opens. They get 3
-- seconds before one that isn't there counts as missing.
function BB:LoadPictures()
    if not self.picsLoading then
        self.picsLoading = true
        for path, probe in pairs(self.picProbes) do probe:SetTexture(path) end
    end
    if self.picsSettled then return end
    zo_callLater(function()
        if self.picsSettled or not (self.scene and self.scene:IsShowing()) then return end
        self.picsSettled = true
        self:Refresh()
    end, 3000)
end

-- The PS5's own count of add-on memory (all add-ons together, limit 100 MB;
-- it warns at about 70). Read every 10 s to remember the highest.
function BB:ReadMemory()
    if not GetTotalUserAddOnMemoryPoolUsageMB then return nil end
    local ok, mb = pcall(GetTotalUserAddOnMemoryPoolUsageMB)
    mb = ok and tonumber(mb) or nil
    if mb and mb > (self.memoryPeak or 0) then self.memoryPeak = mb end
    return mb
end

function BB:MemoryText()
    local mb = self:ReadMemory()
    if not mb then return "not available" end
    return string.format("%.1f MB, high %.1f, start %.1f, %d min", mb, self.memoryPeak or mb, self.memoryStart or mb,
        zo_floor((GetFrameTimeMilliseconds() - (self.loadedAt or 0)) / 60000))
end

-- 1.6.5 Background cleanup (RustedHulk's PS5: 10.7 MB after a reload, 73.1 MB
-- after 47 minutes). The game clears throwaway data too slowly for the add-on
-- limit. Once memory passes CLEAN_FROM we clear it ourselves, a small piece
-- each frame, so there is no hitch and it also works in nonstop combat. Never
-- a full collect in one go: that would freeze the game for a moment.
-- One cleanup = two full passes, because the first may start half-way.
local CLEAN_FROM   = 30   -- MB
local CLEAN_AGAIN  = 10   -- MB above where the last cleanup ended
local CLEAN_MAX_MS = 15 * 60000

-- Piece size per frame (about KB): bigger only when memory is getting high.
local function CleanStep(mb)
    if mb >= 75 then return 200 elseif mb >= 55 then return 100 end
    return 40
end

function BB:StopCleanup(finished)
    EVENT_MANAGER:UnregisterForUpdate("BadBatch_Cleanup")
    self.cleaning = false
    local mb = self:ReadMemory() or 0
    self.cleanups = (self.cleanups or 0) + 1
    self.cleanFrom, self.cleanTo, self.cleanUnfinished = self.cleanStartMb, mb, not finished
    self.cleanNext = math.max(CLEAN_FROM, mb + CLEAN_AGAIN)
end

function BB:CleanupFrame()
    local now = GetFrameTimeMilliseconds()
    if now >= self.cleanReadAt then
        self.cleanReadAt = now + 1000
        self.cleanSize = CleanStep(self:ReadMemory() or 0)
    end
    local ok, passDone = pcall(collectgarbage, "step", self.cleanSize)
    if not ok then
        self.cleanError = tostring(passDone)
        self:StopCleanup(false)
        return
    end
    if passDone then
        self.cleanPasses = self.cleanPasses + 1
        if self.cleanPasses >= 2 then self:StopCleanup(true) return end
    end
    if now - self.cleanStartedAt > CLEAN_MAX_MS then self:StopCleanup(false) end
end

-- Every 10 seconds: note the memory and start a cleanup if it's time.
function BB:MemoryTick()
    local mb = self:ReadMemory()
    if not mb then return end
    self.memoryStart = self.memoryStart or mb
    if self.cleaning or self.cleanError or type(collectgarbage) ~= "function" then return end
    if mb < (self.cleanNext or CLEAN_FROM) then return end
    self.cleaning = true
    self.cleanPasses, self.cleanStartMb = 0, mb
    self.cleanStartedAt, self.cleanReadAt = GetFrameTimeMilliseconds(), 0
    EVENT_MANAGER:RegisterForUpdate("BadBatch_Cleanup", 0, function() self:CleanupFrame() end)
end

function BB:CleanupText()
    if self.cleanError then return "error: " .. self.cleanError end
    if not self.cleanups then return self.cleaning and "first one running" or "none yet" end
    return string.format("%d, last %.1f to %.1f MB%s%s", self.cleanups, self.cleanFrom or 0, self.cleanTo or 0,
        self.cleanUnfinished and " (unfinished)" or "", self.cleaning and ", running" or "")
end

-- The store picture for a tool, or nil if it has none or its file did not load.
function BB:PictureFor(tool)
    local path = tool and (tool.picture or STORE_PICTURES[tool.id])
    if not path then return nil end
    local probe = self.picProbes and self.picProbes[path]
    if self.picsSettled and probe and not TextureLoaded(probe) then
        self.missingTextures = self.missingTextures or {}
        self.missingTextures[path] = true
        return nil
    end
    return path
end

-- Shows or hides the About picture and moves the text under it.
function BB:LayoutDetailsPicture(path)
    local right = self.right
    self.dKicker:ClearAnchors()
    if path then
        local h = right:GetHeight()
        if not h or h <= 0 then h = (GuiRoot:GetHeight() or 1080) - TOP + BOTTOM end
        local textW = RIGHT_W - 64 -- same 32 side padding as the About text
        local size = zo_clamp(h - 420, 200, textW) -- leave room for the text
        self.dPic:SetTexture(path)
        self.dPic:SetDimensions(size, size)
        -- centred, with the same side padding as the text (a plain TOP anchor sat flush left on PS5)
        self.dPic:ClearAnchors()
        self.dPic:SetAnchor(TOPLEFT, right, TOPLEFT, 32 + zo_floor((textW - size) / 2), PIC_TOP)
        self.dPic:SetHidden(false)
        self.dKicker:SetAnchor(TOPLEFT, right, TOPLEFT, 32, PIC_TOP + size + PIC_GAP)
    else
        self.dPic:SetHidden(true)
        self.dKicker:SetAnchor(TOPLEFT, right, TOPLEFT, 32, 32)
    end
end

function BB:CurrentTool()
    return self.tools[self.state.tool]
end

function BB:CurrentPage()
    local tool = self:CurrentTool()
    return tool and tool.pages and tool.pages[self.state.page]
end

-- The page's rows: every option except the diag (Info footer) ones.
function BB:CurrentOptions()
    local page = self:CurrentPage()
    local list = {}
    for _, opt in ipairs(page and page.options or {}) do
        if not opt.diag and not opt.hidden then list[#list + 1] = opt end
    end
    return list
end

function BB:FooterText()
    local page = self:CurrentPage()
    local parts = {}
    for _, opt in ipairs(page and page.options or {}) do
        if opt.diag then parts[#parts + 1] = (opt.label or "") .. " " .. ValueText(opt) end
    end
    if #parts == 0 then return "" end
    -- 0.8.1 style guide: tech numbers live in one faint line
    return "For bug reports:  " .. table.concat(parts, "  ·  ")
end

function BB:ToolIsOn(tool)
    if tool.pinned then return self:IsEnabled() end
    if not self:IsEnabled() then return false end
    if tool.isOn then return tool.isOn() == true end
    return true
end

function BB:ToolSubtitle(tool)
    return self:ToolIsOn(tool) and "On" or "Off"
end

-- Heading and accent-line colour for a tool's pages (0.9.1: gold for all).
function BB:ToolColor(tool)
    if not tool or tool.pinned then return COLOR.text end
    return COLOR.gold
end

local PILL_COLORS = {
    good = { COLOR.gold, COLOR.dark },
    info = { COLOR.tile, COLOR.muted },
    bad  = { COLOR.rust, COLOR.text },
}

local function Call(v)
    if type(v) == "function" then
        local ok, a, b = pcall(v)
        if ok then return a, b end
        return "?", "info"
    end
    return v
end

-- Status tiles at the top of a page. Returns the y where the rows start.
function BB:DrawTiles(page, y, accent)
    local tiles = page and page.tiles or {}
    local n = math.min(#tiles, MAX_TILES)
    local w = self:MiddleWidth() - 48
    local tileW = n > 0 and (w - (n - 1) * TILE_GAP) / n or 0
    for i, t in ipairs(self.mid.tiles) do
        local def = tiles[i]
        if def and i <= n then
            t:SetHidden(false)
            t:ClearAnchors()
            t:SetAnchor(TOPLEFT, self.mid, TOPLEFT, 24 + (i - 1) * (tileW + TILE_GAP), y)
            t:SetWidth(tileW)
            t.label:SetText(zo_strupper(def.label or ""))
            Paint(t.label, accent)
            local value = Call(def.value)
            local pillText, pillKind = Call(def.pill)
            local text = Call(def.text)
            t.value:SetHidden(value == nil)
            t.value:SetText(value or "")
            t.pill:SetHidden(pillText == nil)
            t.pillText:SetHidden(pillText == nil)
            if pillText then
                local pc = PILL_COLORS[pillKind or "good"] or PILL_COLORS.good
                t.pillText:SetText(zo_strupper(pillText))
                t.pill:SetWidth(zo_clamp(self:TextWidth(zo_strupper(pillText), FONT_SMALL) + 36, 80, tileW - 36))
                PaintBox(t.pill, pc[1])
                Paint(t.pillText, pc[2])
            end
            t.text:SetHidden(text == nil)
            t.text:SetText(text or "")
            local sub = Call(def.sub)
            t.sub:SetHidden(sub == nil or text ~= nil)
            t.sub:SetText(sub or "")
        else
            t:SetHidden(true)
        end
    end
    local hasRows = #self:CurrentOptions() > 0
    if n == 0 then
        self.mid.section:SetHidden(true)
        return y
    end
    y = y + TILE_H + 12
    self.mid.section:SetHidden(not hasRows)
    if hasRows then
        self.mid.section:ClearAnchors()
        self.mid.section:SetAnchor(TOPLEFT, self.mid, TOPLEFT, 32, y)
        y = y + SECTION_H + 4
    end
    return y
end

-- 1.7.7 Menu A: All Tools first, then the tools under FIGHT, GROUP & WAR, SETUP.
function BB:DrawToolCards()
    local s = self.state
    local groups, last = 0, 0
    for _, tool in ipairs(self.tools) do
        local g = GroupOf(tool)
        if g ~= last then groups, last = groups + 1, g end
    end
    -- Shorter cards if they would run past the panels.
    local h = self.mid:GetHeight() or 0
    if h <= 0 then h = (GuiRoot:GetHeight() or 1080) - TOP + BOTTOM end
    local n = math.max(#self.tools, 1)
    local cardH = zo_clamp(math.floor((h - groups * GROUP_H) / n) - CARD_GAP, 36, CARD_H)
    local y, heads = TOP, 0
    last = 0
    for i, c in ipairs(self.cards) do
        local tool = self.tools[i]
        if tool then
            local g = GroupOf(tool)
            if g ~= last then
                last = g
                heads = heads + 1
                local head = self.groupHeads[heads]
                if head then
                    head:SetHidden(false)
                    head:ClearAnchors()
                    head:SetAnchor(TOPLEFT, self.tlw, TOPLEFT, SIDE + 20, y + 8)
                    head:SetText(TOOL_GROUPS[g] or "")
                end
                y = y + GROUP_H
            end
            local selected = i == s.tool
            local on = self:ToolIsOn(tool)
            c:SetHidden(false)
            c:SetHeight(cardH)
            c:ClearAnchors()
            c:SetAnchor(TOPLEFT, self.tlw, TOPLEFT, SIDE, y)
            y = y + cardH + CARD_GAP
            self:SetIcon(c.icon, tool.icon)
            c.name:SetText(tool.name)
            c.sub:SetText(self:ToolSubtitle(tool))
            c.ring:SetHidden(not selected)
            if selected then
                PaintBox(c.bg, s.focus == "options" and COLOR.chosen or COLOR.rust)
            else
                PaintBox(c.bg, on and COLOR.card or COLOR.cardOff)
            end
            -- 0.9.1: all icons white (RustedHulk), On in gold; Off is dimmed
            Paint(c.icon, on and COLOR.text or COLOR.disabled)
            Paint(c.name, (on or selected) and COLOR.text or COLOR.muted)
            Paint(c.sub, on and COLOR.gold or (selected and COLOR.muted or COLOR.disabled))
        else
            c:SetHidden(true)
        end
    end
    for i = heads + 1, #self.groupHeads do self.groupHeads[i]:SetHidden(true) end
end

-- 1.7.7 page tabs: the names share the line between L1 and R1. Long names use
-- the small font; if they still don't fit, the line slides to the current one.
function BB:DrawTabs(pages, current)
    local many = #pages > 1
    self.mid.tabRule:SetHidden(not many)
    self.mid.padL:SetHidden(not many)
    self.mid.padR:SetHidden(not many)
    local n = math.min(#pages, #self.tabs)
    local left = PAD_SIDE + PAD_W + PAD_GAP
    local avail = self:MiddleWidth() - 2 * left
    local ws, sum, widest, font = {}, 0, 0, FONT_ROW
    local function Measure()
        sum, widest = 0, 0
        for i = 1, n do
            ws[i] = self:TextWidth(pages[i].name or "", font) + 20
            sum = sum + ws[i]
            widest = math.max(widest, ws[i])
        end
    end
    Measure()
    if sum > avail then font = FONT_SMALL; Measure() end
    if n > 0 and widest <= avail / n then
        for i = 1, n do ws[i] = avail / n end           -- equal shares
    elseif sum < avail then
        for i = 1, n do ws[i] = ws[i] + (avail - sum) / n end
    end
    local x, offset = 0, 0
    for i = 1, current do x = x + (ws[i] or 0) end
    if x > avail + 1 then offset = x - avail end
    x = -offset
    for i, tab in ipairs(self.tabs) do
        if many and i <= n and x >= -1 and x + ws[i] <= avail + 1 then
            local selected = i == current
            tab:SetHidden(false)
            tab:ClearAnchors()
            tab:SetAnchor(TOPLEFT, self.mid, TOPLEFT, left + x, TITLE_Y + TITLE_H + 8)
            tab:SetWidth(ws[i])
            tab.label:SetFont(font)
            tab.label:SetText(pages[i].name or "")
            Paint(tab.label, selected and COLOR.text or COLOR.muted)
            tab.line:SetHidden(not selected)
        else
            tab:SetHidden(true)
        end
        x = x + (ws[i] or 0)
    end
end

function BB:DrawOption(r, opt, focused)
    local t = opt.type
    local disabled = IsDisabled(opt)
    r.ring:SetHidden(not focused)
    local bg = COLOR.rowBg
    if focused then bg = disabled and COLOR.chosen or COLOR.rust end
    PaintBox(r.bg, bg)
    r.label:SetText(opt.label or "")
    Paint(r.label, disabled and COLOR.disabled or COLOR.text)

    local isToggle, isSlider = t == "toggle", t == "slider"
    r.switch:SetHidden(not isToggle)
    r.switchText:SetHidden(not isToggle)
    r.track:SetHidden(not isSlider)
    r.bar:SetHidden(not isSlider)

    local reserve
    if isToggle then
        local on = opt.get() == true
        r.pill:SetHidden(true)
        r.value:SetHidden(true)
        PaintBox(r.switchTrack, (on and not disabled) and COLOR.gold or COLOR.pillOff)
        PaintBox(r.knob, on and COLOR.pillText or (disabled and COLOR.disabled or COLOR.muted))
        r.knob:ClearAnchors()
        if on then
            r.knob:SetAnchor(RIGHT, r.switch, RIGHT, -KNOB_INSET, 0)
        else
            r.knob:SetAnchor(LEFT, r.switch, LEFT, KNOB_INSET, 0)
        end
        r.switchText:SetText(on and "On" or "Off")
        Paint(r.switchText, disabled and COLOR.disabled or (on and COLOR.text or COLOR.muted))
        reserve = SWITCH_W + 90
    else
        r.value:SetHidden(false)
        local text = ValueText(opt)
        if t == "choice" then text = "<   " .. text .. "   >" end
        r.value:SetText(text)
        local pillW = zo_clamp(self:TextWidth(text, FONT_ROW) + 44, 76, 340)
        r.pill:SetWidth(pillW)
        local textColor = disabled and COLOR.disabled or COLOR.text
        if t == "edit" then
            r.pill:SetHidden(false)
            PaintBox(r.pill, focused and COLOR.pillFocus or COLOR.pillOff)
        elseif t == "button" then
            r.pill:SetHidden(false)
            local lit = focused and not disabled
            PaintBox(r.pill, lit and COLOR.gold or COLOR.rust)
            if lit then textColor = COLOR.pillText end
        else
            -- choice, slider, info: no box, just text
            r.pill:SetHidden(true)
            if t == "choice" and focused and not disabled then textColor = COLOR.gold end
            if t == "info" then textColor = COLOR.muted end
        end
        Paint(r.value, textColor)
        reserve = pillW + 34
        if isSlider then
            local range = (opt.max or 100) - (opt.min or 0)
            local pct = range > 0 and (((opt.get() or 0) - (opt.min or 0)) / range) or 0
            r.bar:SetWidth(math.max(1, TRACK_W * zo_clamp(pct, 0, 1)))
            Paint(r.bar, disabled and COLOR.disabled or COLOR.gold)
            reserve = reserve + TRACK_W + 20
        end
    end

    r.label:ClearAnchors()
    r.sub:SetHidden(opt.sub == nil)
    if opt.sub then
        r.label:SetAnchor(TOPLEFT, r, TOPLEFT, 24, 4)
        r.label:SetAnchor(BOTTOMRIGHT, r, BOTTOMRIGHT, -reserve, -26)
        r.sub:ClearAnchors()
        r.sub:SetAnchor(BOTTOMLEFT, r, BOTTOMLEFT, 24, -5)
        r.sub:SetAnchor(BOTTOMRIGHT, r, BOTTOMRIGHT, -reserve, -5)
        r.sub:SetText(type(opt.sub) == "function" and opt.sub() or opt.sub)
        Paint(r.sub, disabled and COLOR.disabled or (focused and COLOR.soft or COLOR.muted))
    else
        r.label:SetAnchor(TOPLEFT, r, TOPLEFT, 24, 0)
        r.label:SetAnchor(BOTTOMRIGHT, r, BOTTOMRIGHT, -reserve, 0)
    end
end

-- The default, as the player would see it, or nil.
local function DefaultText(opt)
    if opt.default == nil or opt.type == "button" or opt.type == "info" then return nil end
    local t = opt.type
    if t == "toggle" then return opt.default and "On" or "Off" end
    if t == "slider" then
        if opt.valueText then return opt.valueText(opt.default) end
        if opt.step and opt.step < 1 then return string.format("%.1f", opt.default) .. (opt.unit or "") end
        return tostring(zo_round(opt.default)) .. (opt.unit or "")
    end
    if t == "choice" then
        for _, choice in ipairs(opt.choices or {}) do
            if choice.data == opt.default then return choice.name end
        end
        return nil
    end
    if t == "edit" then return opt.default ~= "" and opt.default or "empty" end
    return nil
end

function BB:Refresh()
    if not self.tlw or self.tlw:IsHidden() then return end
    local s = self.state
    local inOptions = s.focus == "options"

    self:CheckCorners()
    self:DrawToolCards()

    -- Middle panel
    local tool = self:CurrentTool()
    local pages = tool and tool.pages or {}
    s.page = zo_clamp(s.page, 1, math.max(1, #pages))
    local page = pages[s.page]
    local items = self:CurrentOptions()
    s.option = zo_clamp(s.option, 1, math.max(1, #items))

    self:DrawTabs(pages, s.page)
    -- 0.8.1: tool name heading in the tool's colour, accent line on top
    local accent = self:ToolColor(tool)
    self.mid.title:SetText(zo_strupper(tool and tool.name or self.displayName))
    Paint(self.mid.title, accent)
    -- 0.9.3 (RustedHulk): no coloured line on top of the panels
    self.mid.accent:SetHidden(true)
    self.right.accent:SetHidden(true)
    Paint(self.dKicker, accent)

    local y = TITLE_Y + TITLE_H
    if #pages > 1 then y = y + 8 + TAB_H + 16 end
    local hint = page and page.description or ""
    self.mid.hint:ClearAnchors()
    self.mid.hint:SetAnchor(TOPLEFT, self.mid, TOPLEFT, 32, y)
    self.mid.hint:SetAnchor(TOPRIGHT, self.mid, TOPRIGHT, -32, y)
    self.mid.hint:SetText(hint)
    self.mid.hint:SetHidden(hint == "")
    if hint ~= "" then y = y + HINT_H + 10 end
    y = self:DrawTiles(page, y, accent)
    self.rowsTop = y

    local footer = self:FooterText()
    self.hasFooter = footer ~= ""
    self.mid.footer:SetText(footer)
    self.mid.footer:SetHidden(not self.hasFooter)
    self.mid.footerRule:SetHidden(not self.hasFooter)

    if s.option - s.scroll < 1 then s.scroll = s.option - 1 end
    s.scroll = zo_clamp(s.scroll, 0, math.max(0, #items - 1))
    -- scroll down until the highlighted row fits, up if there is room to spare
    while s.option > s.scroll + self:RowsThatFit(items, s.scroll + 1) do s.scroll = s.scroll + 1 end
    while s.scroll > 0 and s.scroll - 1 + self:RowsThatFit(items, s.scroll) >= #items do s.scroll = s.scroll - 1 end
    local visible = #items > 0 and self:RowsThatFit(items, s.scroll + 1) or 0

    local ry, heads = y, 0
    for i, r in ipairs(self.mid.rows) do
        local itemIndex = i + s.scroll
        local opt = items[itemIndex]
        if opt and i <= visible then
            if opt.section then
                heads = heads + 1
                local head = self.mid.sections[heads]
                if head then
                    head:SetHidden(false)
                    head:ClearAnchors()
                    head:SetAnchor(TOPLEFT, self.mid, TOPLEFT, 26, ry)
                    head:SetText(opt.section)
                end
                ry = ry + SECT_H
            end
            r:SetHeight(RowHeight(opt))
            r:ClearAnchors()
            r:SetAnchor(TOPLEFT, self.mid, TOPLEFT, 24, ry)
            r:SetAnchor(TOPRIGHT, self.mid, TOPRIGHT, -24, ry)
            r:SetHidden(false)
            self:DrawOption(r, opt, inOptions and itemIndex == s.option)
            ry = ry + RowHeight(opt) + ROW_GAP
        else
            r:SetHidden(true)
        end
    end
    for i = heads + 1, #self.mid.sections do self.mid.sections[i]:SetHidden(true) end

    -- Details: the highlighted tool, or the highlighted setting and its default.
    local kicker, title, text, default, note
    local accountNote = "Account-wide: the same on every character."
    if not inOptions then
        kicker = "ABOUT"
        title = tool and tool.name or self.displayName
        text = tool and tool.description or "No tools registered yet."
        default = (#items > 0) and "Press X to change its settings." or ""
        note = accountNote
    else
        local opt = items[s.option]
        kicker = zo_strupper(page and page.name or "")
        title = opt and opt.label or ""
        text = (opt and opt.tooltip) or (page and page.description) or ""
        if opt and opt.type == "info" then text = text .. "\n\n" .. ValueText(opt) end -- full value, in case it's cut off
        if opt and IsDisabled(opt) then text = text .. "\n\n(Turned off by another setting on this page.)" end
        local d = opt and DefaultText(opt)
        default = d and ("Default: " .. d) or ""
        note = d and (accountNote .. "\nSquare resets this setting. Triangle resets the page.") or accountNote
    end
    local pic = (not inOptions) and self:PictureFor(tool) or nil
    if pic then note = "" end -- room for the picture
    self:LayoutDetailsPicture(pic)
    self.dKicker:SetText(kicker)
    self.dTitle:SetText(title)
    self.dText:SetText(text)
    self.dDefault:SetText(default)
    self.dNote:SetText(note)
    self:DrawMap(inOptions and page and page.map or nil)

    if self.keybinds then KEYBIND_STRIP:UpdateKeybindButtonGroup(self.keybinds) end
end

---------------------------------------------------------------------------
-- Input
---------------------------------------------------------------------------

function BB:Move(delta)
    local s = self.state
    if s.focus == "tools" then
        local n = #self.tools
        if n == 0 then return end
        local i = zo_clamp(s.tool + delta, 1, n)
        if i ~= s.tool then s.tool, s.page, s.option, s.scroll = i, 1, 1, 0 PlaySound(SOUNDS.GAMEPAD_MENU_UP) end
    else
        local n = #self:CurrentOptions()
        local i = zo_clamp(s.option + delta, 1, math.max(1, n))
        if i ~= s.option then s.option = i PlaySound(SOUNDS.GAMEPAD_MENU_UP) end
    end
    self:Refresh()
end

-- L1 / R1: previous / next page tab (wraps around).
function BB:SwitchPage(delta)
    local tool = self:CurrentTool()
    local n = tool and #(tool.pages or {}) or 0
    if n < 2 then return end
    local s = self.state
    local i = s.page + delta
    if i > n then i = 1 elseif i < 1 then i = n end
    s.page, s.option, s.scroll = i, 1, 0
    PlaySound(SOUNDS.GAMEPAD_MENU_UP)
    self:Refresh()
end

function BB:FocusedOption()
    if self.state.focus ~= "options" then return nil end
    return self:CurrentOptions()[self.state.option]
end

function BB:Primary()
    local s = self.state
    if s.focus == "tools" then
        if #self:CurrentOptions() == 0 then return end
        s.focus, s.option, s.scroll = "options", 1, 0
    else
        local opt = self:FocusedOption()
        if not opt then return end
        if IsDisabled(opt) then PlaySound(SOUNDS.NEGATIVE_CLICK) return end
        if opt.type == "toggle" or opt.type == "choice" then
            Step(opt, 1)
        elseif opt.type == "button" then
            if opt.onClick then opt.onClick() end
        elseif opt.type == "edit" then
            self:StartEdit(opt)
            return
        end
    end
    PlaySound(SOUNDS.GAMEPAD_MENU_FORWARD)
    self:Refresh()
end

function BB:Back()
    local s = self.state
    if s.focus == "options" then
        s.focus = "tools"
    else
        SCENE_MANAGER:HideCurrentScene()
        return
    end
    PlaySound(SOUNDS.GAMEPAD_MENU_BACK)
    self:Refresh()
end

-- Square: put the highlighted setting back to its default.
function BB:CanResetOption()
    local opt = self:FocusedOption()
    return opt ~= nil and not IsDisabled(opt) and DefaultText(opt) ~= nil
end

function BB:ResetOption()
    if not self:CanResetOption() then return end
    ResetToDefault(self:FocusedOption())
    PlaySound(SOUNDS.DEFAULT_CLICK)
    self:Refresh()
end

-- Triangle: put every setting on this page back to its default.
function BB:ResetPage()
    local page = self:CurrentPage()
    if not page or self.state.focus ~= "options" then return end
    for _, opt in ipairs(page.options or {}) do ResetToDefault(opt) end
    PlaySound(SOUNDS.DEFAULT_CLICK)
    self:Refresh()
end

function BB:StartEdit(opt)
    self.editing = opt
    self.edit:SetMaxInputChars(opt.maxChars or 40)
    self.edit:SetText(opt.get() or "")
    self.edit:TakeFocus()
end

function BB:FinishEdit(text)
    local opt = self.editing
    self.editing = nil
    if opt and opt.set then opt.set(zo_strtrim(text or "")) end
    self:Refresh()
end

-- Stick and D-pad input.
-- On console, reading the D-pad (IsKeyDown) is private: it errors if any
-- add-on function is on the call stack. So the polling must run entirely in
-- the game's own code. We borrow the game's list handlers
-- (ZO_ParametricScrollList / ZO_HorizontalScrollList_Gamepad .UpdateDirectionalInput):
-- DIRECTIONAL_INPUT calls them, they poll through a ZO_MovementController,
-- and only then hand the result to our customDirectionalInputHandler.
-- Fixes 0.2.0's "private function 'IsKeyDown'" UI error.

function BB:OnVertical(result)
    if self.editing then return true end
    if result == MOVEMENT_CONTROLLER_MOVE_NEXT then self:Move(1)
    elseif result == MOVEMENT_CONTROLLER_MOVE_PREVIOUS then self:Move(-1) end
    return true -- consumed; the borrowed handler then does nothing else
end

-- ZO_MovementController (horizontal): MOVE_NEXT = right, MOVE_PREVIOUS = left.
function BB:OnHorizontal(result)
    if self.editing or result == MOVEMENT_CONTROLLER_NO_CHANGE then return true end
    local delta = (result == MOVEMENT_CONTROLLER_MOVE_NEXT) and 1 or -1
    local s = self.state
    if s.focus == "options" then
        local opt = self:FocusedOption()
        if opt and opt.type ~= "toggle" and Step(opt, delta) then
            PlaySound(SOUNDS.DEFAULT_CLICK)
            self:Refresh()
        elseif opt and opt.type == "toggle" then
            -- left = Off, right = On (like the switch)
            local want = delta > 0
            if not IsDisabled(opt) and opt.get() ~= want then opt.set(want) PlaySound(SOUNDS.DEFAULT_CLICK) self:Refresh() end
        end
    elseif delta > 0 then
        self:Primary()
    end
    return true
end

function BB:CreateInputDrivers()
    local vertical = {
        movementController = ZO_MovementController:New(MOVEMENT_CONTROLLER_DIRECTION_VERTICAL),
        customDirectionalInputHandler = function(result) return self:OnVertical(result) end,
        UpdateDirectionalInput = ZO_ParametricScrollList.UpdateDirectionalInput,
    }
    local horizontal = {
        movementController = ZO_MovementController:New(MOVEMENT_CONTROLLER_DIRECTION_HORIZONTAL),
        customDirectionalInputHandler = function(result) return self:OnHorizontal(result) end,
        UpdateDirectionalInput = ZO_HorizontalScrollList_Gamepad.UpdateDirectionalInput,
    }
    self.inputDrivers = { vertical, horizontal }
end

function BB:CreateKeybinds()
    local function HasPages()
        local tool = self:CurrentTool()
        return tool ~= nil and #(tool.pages or {}) > 1
    end
    self.keybinds = {
        alignment = KEYBIND_STRIP_ALIGN_LEFT,
        {
            name = "Select",
            keybind = "UI_SHORTCUT_PRIMARY",
            callback = function() self:Primary() end,
            visible = function()
                if self.state.focus ~= "options" then return #self:CurrentOptions() > 0 end
                local opt = self:FocusedOption()
                return opt ~= nil and opt.type ~= "slider" and opt.type ~= "info"
            end,
        },
        {
            name = "Back",
            keybind = "UI_SHORTCUT_NEGATIVE",
            callback = function() self:Back() end,
        },
        {
            name = "Reset to Default",
            keybind = "UI_SHORTCUT_SECONDARY",
            callback = function() self:ResetOption() end,
            visible = function() return self:CanResetOption() end,
        },
        {
            name = "Reset Page",
            keybind = "UI_SHORTCUT_TERTIARY",
            callback = function() self:ResetPage() end,
            visible = function() return self.state.focus == "options" end,
        },
        {
            name = "Prev Tab",
            ethereal = true, -- 1.7.7: works, but not shown in the strip (L1 / R1 sit at the tabs)
            keybind = "UI_SHORTCUT_LEFT_SHOULDER",
            callback = function() self:SwitchPage(-1) end,
            visible = HasPages,
        },
        {
            name = "Next Tab",
            ethereal = true, -- 1.7.7: works, but not shown in the strip (L1 / R1 sit at the tabs)
            keybind = "UI_SHORTCUT_RIGHT_SHOULDER",
            callback = function() self:SwitchPage(1) end,
            visible = HasPages,
        },
    }
end

---------------------------------------------------------------------------
-- Shared by the on-screen panels (Gear Timers, Quick Stats) since 1.7.7
---------------------------------------------------------------------------
-- A panel = a top level window that is never scaled, with one child "root"
-- that holds everything and carries the Size setting. So the position never
-- depends on the size.

local HUD = {}
BB.hud = HUD

local HUD_SCENES = { hud = true, hudui = true, siegeBar = true, siegeBarUI = true }
function HUD.Up()
    if not SCENE_MANAGER or not SCENE_MANAGER.IsShowing then return true end
    for name in pairs(HUD_SCENES) do
        if SCENE_MANAGER:IsShowing(name) then return true end
    end
    return false
end

function HUD.InPvP()
    return (IsPlayerInAvAWorld and IsPlayerInAvAWorld()) or (IsActiveWorldBattleground and IsActiveWorldBattleground()) or false
end

-- PS5 draws add-on colours ~1.47x brighter than the hex: divide coloured fills down.
function HUD.Dim(c) return { c[1] / 1.47, c[2] / 1.47, c[3] / 1.47, c[4] or 1 } end

function HUD.Panel(name)
    local tlw = wm:CreateTopLevelWindow(name)
    tlw:SetMouseEnabled(false)
    tlw:SetMovable(false)
    tlw:SetDrawTier(DT_HIGH)
    tlw:SetHidden(true)
    tlw.root = wm:CreateControl(name .. "Root", tlw, CT_CONTROL)
    tlw.root:SetAnchor(TOPLEFT, tlw, TOPLEFT, 0, 0)
    return tlw
end

-- Where a panel of w x h (before Size) lands: left, top, width, height.
-- up = Vertical position is the bottom edge (rows are added upward).
-- Always kept fully on the screen.
function HUD.Rect(sv, w, h, up)
    local scale = (sv.scale or 100) / 100
    w, h = w * scale, h * scale
    local gw, gh = GuiRoot:GetWidth(), GuiRoot:GetHeight()
    local x, y = gw * (sv.posX or 0) / 100, gh * (sv.posY or 0) / 100
    if sv.align == "right" then x = x - w elseif sv.align == "center" then x = x - w / 2 end
    if up then y = y - h end
    return zo_clamp(x, 0, math.max(0, gw - w)), zo_clamp(y, 0, math.max(0, gh - h)), w, h
end

function HUD.Place(tlw, sv, w, h, up)
    local l, t, sw, sh = HUD.Rect(sv, w, h, up)
    tlw:SetDimensions(sw, sh)
    tlw.root:SetDimensions(w, h)
    tlw.root:SetScale((sv.scale or 100) / 100)
    tlw:ClearAnchors()
    tlw:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, l, t)
end

-- The Display page rows every panel shares. extra = rows placed after Vertical position.
-- minWidth = the lowest Width in % (100 when left out).
function HUD.DisplayOptions(sv, def, apply, off, what, extra, preview, minWidth)
    local list = {
        { type = "choice", label = "Alignment", default = def.align,
          tooltip = "Which edge of the panel sits at the horizontal position: left edge, center or right edge.",
          choices = { { name = "Left edge", data = "left" }, { name = "Center", data = "center" }, { name = "Right edge", data = "right" } },
          get = function() return sv.align end, set = function(v) sv.align = v; apply() end, disabled = off },
        { type = "slider", label = "Horizontal position", default = def.posX, min = 0, max = 100, step = 1, unit = "%",
          tooltip = "Left to right across the screen. 0 is the left edge, 50 the middle, 100 the right edge.",
          get = function() return sv.posX end, set = function(v) sv.posX = v; apply() end, disabled = off },
        { type = "slider", label = "Vertical position", default = def.posY, min = 0, max = 100, step = 1, unit = "%",
          tooltip = "Top to bottom. 0 is the top edge, 100 the bottom. This only moves your " .. what .. ".",
          get = function() return sv.posY end, set = function(v) sv.posY = v; apply() end, disabled = off },
    }
    for _, o in ipairs(extra or {}) do list[#list + 1] = o end
    list[#list + 1] = { type = "slider", label = "Width", default = def.width, min = minWidth or 100, max = 200, step = 5, unit = "%",
          tooltip = "Makes the panel narrower or wider. Size changes the text too, Width doesn't.",
          get = function() return sv.width end, set = function(v) sv.width = v; apply() end, disabled = off }
    list[#list + 1] = { type = "slider", label = "Size", default = def.scale, min = 60, max = 150, step = 5, unit = "%",
          tooltip = "Makes everything in the panel bigger or smaller.",
          get = function() return sv.scale end, set = function(v) sv.scale = v; apply() end, disabled = off }
    list[#list + 1] = { type = "toggle", label = "Only in PvP zones", default = def.pvpOnly,
          tooltip = "On: shows only in Cyrodiil, Imperial City and battlegrounds. Off: shows everywhere.",
          get = function() return sv.pvpOnly end, set = function(v) sv.pvpOnly = v; apply() end, disabled = off }
    list[#list + 1] = { type = "button", label = "Preview", buttonText = "SHOW",
          tooltip = "Press it, then close this menu. Your " .. what .. " show for 20 seconds with sample numbers, in any zone.",
          onClick = preview, disabled = off }
    return list
end

---------------------------------------------------------------------------
-- Scene and main menu entry
---------------------------------------------------------------------------

function BB:CreateScene()
    self:CreateScreen()
    self:CreateKeybinds()
    self:ResetState()
    self:CreateInputDrivers()

    local scene = ZO_Scene:New(SCENE_NAME, SCENE_MANAGER)
    -- Same fragment group the game uses for its own gamepad screens:
    -- hides the HUD and shows the gamepad keybind strip.
    if FRAGMENT_GROUP and FRAGMENT_GROUP.GAMEPAD_DRIVEN_UI_WINDOW then
        scene:AddFragmentGroup(FRAGMENT_GROUP.GAMEPAD_DRIVEN_UI_WINDOW)
    end
    if MINIMIZE_CHAT_FRAGMENT then scene:AddFragment(MINIMIZE_CHAT_FRAGMENT) end
    scene:AddFragment(ZO_SimpleSceneFragment:New(self.tlw))

    scene:RegisterCallback("StateChange", function(_, newState)
        if newState == SCENE_SHOWING then
            KEYBIND_STRIP:AddKeybindButtonGroup(self.keybinds)
            for _, driver in ipairs(self.inputDrivers) do DIRECTIONAL_INPUT:Activate(driver, self.tlw) end
            self:LoadPictures()
            -- draw once the fragment has shown the window
            zo_callLater(function() self:Refresh() end, 0)
            -- then again once textures have had time to load, so missing
            -- ones can fall back (skull icon, square corners)
            zo_callLater(function() self.texturesSettled = true self:Refresh() end, 600)
        elseif newState == SCENE_HIDDEN then
            KEYBIND_STRIP:RemoveKeybindButtonGroup(self.keybinds)
            for _, driver in ipairs(self.inputDrivers) do DIRECTIONAL_INPUT:Deactivate(driver) end
            if self.editing then self.edit:LoseFocus() end
        end
    end)
    self.scene = scene
end

function BB:AddMainMenuEntry()
    if type(ZO_MENU_ENTRIES) ~= "table" or not ZO_GamepadEntryData then return false end
    for _, entry in ipairs(ZO_MENU_ENTRIES) do
        if entry.id == MENU_ENTRY_ID then return true end
    end

    -- Name in our gold (RustedHulk picked gold over rust: rust is too dark on the game's menu).
    local menuName = "|cFFDF6E" .. self.displayName .. "|r"
    local entry = ZO_GamepadEntryData:New(menuName, self.icon)
    entry:SetIconTintOnSelection(true)
    entry:SetIconDisabledTintOnSelection(true)
    entry.id = MENU_ENTRY_ID
    entry.data = {
        name = menuName,
        icon = self.icon,
        scene = SCENE_NAME,
        postPadding = 40, -- a gap below us, like PvP UA. GUESS: value to tune in game
    }

    -- After Campaigns if we can find it, else before Journal, else at the end.
    local insertAt = #ZO_MENU_ENTRIES + 1
    local mainEntries = ZO_MENU_MAIN_ENTRIES or {}
    for i, e in ipairs(ZO_MENU_ENTRIES) do
        if e.id == mainEntries.CAMPAIGN then insertAt = i + 1 break end
        if e.id == mainEntries.JOURNAL then insertAt = i break end
    end
    table.insert(ZO_MENU_ENTRIES, insertAt, entry)
    return true
end

-- Opens the menu from code (also used by the slash command).
function BB:Open()
    if self.scene then SCENE_MANAGER:Push(SCENE_NAME) end
end

---------------------------------------------------------------------------
-- Init
---------------------------------------------------------------------------

---------------------------------------------------------------------------
-- Master on/off switch
---------------------------------------------------------------------------
-- Off stops every tool without uninstalling (add-ons can't uninstall
-- themselves; on console that's only in the game's Options > Add-ons).
-- The main menu entry stays so the player can turn it back on.

BB.enabledListeners = BB.enabledListeners or {}

function BB:IsEnabled()
    return not self.sv or self.sv.enabled ~= false
end

-- Tools call this to hear when the switch changes: fn(isEnabled)
function BB:OnEnabledChanged(fn)
    table.insert(self.enabledListeners, fn)
end

function BB:SetEnabled(on)
    if not self.sv then return end
    self.sv.enabled = on and true or false
    for _, fn in ipairs(self.enabledListeners) do fn(self.sv.enabled) end
end

function BB:RegisterMasterSwitch()
    self:RegisterTool({
        id = "badbatch",
        name = "All Tools",
        icon = self.icon,
        pinned = true,
        description = "Turn all tools on or off at once.",
        pages = {
            {
                name = "On / Off",
                description = "Off stops every tool without uninstalling. To uninstall, use the game's Options > Add-ons.",
                options = {
                    { type = "toggle", label = "Enabled", default = true,
                      tooltip = "Off stops all alerts and the crown marker. This menu stays so you can turn it back on.",
                      get = function() return self:IsEnabled() end,
                      set = function(value) self:SetEnabled(value) end },
                    -- Info footer (grey text under the rows, not settings)
                    { type = "info", label = "Version", diag = true, value = function() return self.version end },
                    { type = "info", label = "Memory", diag = true, value = function() return self:MemoryText() end },
                    { type = "info", label = "Cleanups", diag = true, value = function() return self:CleanupText() end },
                    { type = "info", label = "Tools loaded", diag = true, value = function() return tostring(#self.tools - 1) .. " of 10" end },
                    { type = "info", label = "Menu pictures", diag = true, value = function() return self:TextureStatus() end },
                },
            },
        },
    })
end

function BB:Initialize()
    self.sv = ZO_SavedVars:NewAccountWide("BadBatch_SV", 1, nil, { enabled = true })
    self:RegisterMasterSwitch()
    self:CreateScene()
    self:AddMainMenuEntry()
    self.loadedAt = GetFrameTimeMilliseconds()
    EVENT_MANAGER:RegisterForUpdate("BadBatch_Memory", 10000, function() self:MemoryTick() end)
    SLASH_COMMANDS["/badbatch"] = function() self:Open() end
end

EVENT_MANAGER:RegisterForEvent("BadBatch_Core", EVENT_ADD_ON_LOADED, function(_, addonName)
    if addonName ~= BB.name then return end
    EVENT_MANAGER:UnregisterForEvent("BadBatch_Core", EVENT_ADD_ON_LOADED)
    BB:Initialize()
end)
