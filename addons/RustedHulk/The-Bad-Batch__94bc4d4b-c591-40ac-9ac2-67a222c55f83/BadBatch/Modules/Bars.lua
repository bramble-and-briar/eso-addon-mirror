--[[
    Bars
    Part of "The Bad Batch" PvP suite for The Elder Scrolls Online (PS5 / console), by RustedHulk.

    Gives your health, magicka and stamina bars, and the large group bars
    (top left), a flat "Solid" look: plain rectangles, dark backing, the
    number in the middle of the bar. The skill bar is left as the game draws it.

    How it works (read from ESO's own source, esoui/esoui live, Dec 2026):
      * Player bars: ingame/playerattributebars. The game's top-level control
        ZO_PlayerAttribute holds three containers, ZO_PlayerAttributeMagicka,
        ...Health and ...Stamina. Each has BgContainer, Bar (Health: BarLeft +
        BarRight, filling out from the middle), FrameLeft/Right/Center, Warner
        and ResourceNumbers. We hide those pieces and draw our own bar as a
        CHILD of the same container, so it sits where the game's bar is (the
        HUD editor still moves it) and fades exactly when the game's bar fades.
        Fill direction follows the game: magicka fills from the right,
        stamina from the left, health from the middle.
        Values come from GetUnitPower("player", ...); shields from
        GetUnitAttributeVisualizerEffectInfo (ATTRIBUTE_VISUAL_POWER_SHIELDING).
        Werewolf, mount stamina and siege bars keep the game's look.
      * Group bars: ingame/unitframes. Large group frames (UNIT_FRAMES.raidFrames,
        207 x 40, 2 columns; Ult Tracker's "Large group bars" uses them for
        groups of 2-4 too) are restyled in place: flat red health colour via
        ZO_StatusBar_SetGradientColor (the game sets the gradient only when a
        frame is made), darker backing, bigger name centred top to bottom.
        The game still fades far-away players, shows shields, deaths and the
        leader icon itself.

    Lines marked "GUESS:" are not confirmed in game yet.
    GUESS: PS5 lets an add-on hide pieces of ZO_PlayerAttribute and create
    child controls under its containers.
    GUESS: setting the gradient on the game's raid frame health bar is allowed
    on PS5 (it is a plain StatusBar method, like Ult Tracker's anchoring).
]]

local ADDON_NAME = "BadBatch_Bars"

Bars = Bars or {}
local BR = Bars

BR.name        = ADDON_NAME
BR.displayName = "Bars"
BR.version     = "1.7.2"

local SV_VERSION = 1
local TEX_ICON   = "BadBatch/textures/bb_bars.dds"
local TICK_MS    = 100

BR.defaults = {
    enabled = true,       -- first-time default on (RustedHulk picked this look, 2026-12-18)
    player  = true,       -- restyle health / magicka / stamina
    group   = true,       -- restyle the large group bars
    leaderFirst = true,   -- 1.1.7: group leader always in the first group bar slot
    height  = "normal",   -- "slim", "normal", "tall"
    numbers = true,       -- number inside the player bars
    offset  = 0,          -- 1.1.3: move the player bars up (+) or down (-), UI units
    colours = "brand",    -- "brand" (soft Bad Batch colours) or "game" (brighter)
}

-- Height of our player bar as a share of its width. 1.1.0 used a multiple of
-- the game's bar control height, but that control is much taller than the bar
-- art, so PS5 drew blocks ~4x too tall over the buffs. Width is reliable.
-- Game's bar art is about 0.052 of its width; Option 6 mockup was ~0.097.
local HEIGHTS = {
    slim   = 0.075,
    normal = 0.095,
    tall   = 0.115,
}
local HEIGHT_CHOICES = {
    { name = "Slim",   data = "slim" },
    { name = "Normal", data = "normal" },
    { name = "Tall",   data = "tall" },
}
local COLOUR_CHOICES = {
    { name = "Bad Batch", data = "brand" },
    { name = "Game",      data = "game" },
}

local function Hex(hex, a)
    local r = tonumber(hex:sub(1, 2), 16) / 255
    local g = tonumber(hex:sub(3, 4), 16) / 255
    local b = tonumber(hex:sub(5, 6), 16) / 255
    return { r, g, b, a or 1 }
end

local COLOURS = {
    brand = {
        [COMBAT_MECHANIC_FLAGS_HEALTH]  = Hex("E0675C"),
        [COMBAT_MECHANIC_FLAGS_MAGICKA] = Hex("6FA8DC"),
        [COMBAT_MECHANIC_FLAGS_STAMINA] = Hex("7BC47F"),
    },
    game = {
        [COMBAT_MECHANIC_FLAGS_HEALTH]  = Hex("D93A44"),
        [COMBAT_MECHANIC_FLAGS_MAGICKA] = Hex("2E8FE0"),
        [COMBAT_MECHANIC_FLAGS_STAMINA] = Hex("1FAE8A"),
    },
}
-- PS5 draws add-on colours ~1.47x brighter than the hex (1.1.0-1.1.2 photos:
-- #6FA8DC showed as #A1E2FF, K:D pill #700500 as #AA1606). Bar colours are
-- divided by this so they look like the mockup.
local BRIGHTEN = 1.47
local function Comp(col)
    return { col[1] / BRIGHTEN, col[2] / BRIGHTEN, col[3] / BRIGHTEN, col[4] }
end
for _, set in pairs(COLOURS) do
    for k, col in pairs(set) do set[k] = Comp(col) end
end
local BACKING  = Hex("0B0706", 0.85)
local EDGE     = { 0, 0, 0, 0.9 }
local SHIELD   = { 1, 1, 1, 0.45 }
local WHITE    = { 1, 1, 1, 1 }

local FALLBACK_FONT = "ZoFontGamepad27"
local function Font(name) return _G[name] and name or FALLBACK_FONT end

local function Paint(c, col) c:SetColor(col[1], col[2], col[3], col[4]) end

local function MasterOn()
    return not (BadBatch and BadBatch.IsEnabled) or BadBatch:IsEnabled()
end

function BR:Active()
    return self.sv.enabled and MasterOn()
end

local function Refresh()
    if BadBatch and BadBatch.Refresh then BadBatch:Refresh() end
end

-- 1.6.5 (PS5: add-on memory climbed 1.3 MB a minute, RustedHulk): anything
-- made on every tick piles up faster than the game clears it. Code that runs
-- on a tick or in a hook below reuses its tables and texts.

-- "17.6K" above 10,000, "9,800" below, like the mockup.
local shortK = {} -- "17.6K" texts, by hundreds (a few hundred at most)
local function Short(n)
    n = tonumber(n) or 0
    if n >= 10000 and n < 999950 then
        local key = math.floor(n / 100 + 0.5)
        local text = shortK[key]
        if not text then text = string.format("%.1fK", key / 10); shortK[key] = text end
        return text
    end
    if n >= 1000000 then return string.format("%.1fM", n / 1000000) end
    if n >= 10000 then return string.format("%.1fK", n / 1000) end
    if ZO_CommaDelimitNumber then return ZO_CommaDelimitNumber(math.floor(n + 0.5)) end
    return tostring(math.floor(n + 0.5))
end

---------------------------------------------------------------------------
-- Player bars
---------------------------------------------------------------------------

-- Game pieces we hide in each container; anchorLeft / anchorRight are the
-- game's own bar controls (our bar takes their left, right and bottom edges).
local PLAYER_BARS = {
    {
        key = "Magicka", mechanic = COMBAT_MECHANIC_FLAGS_MAGICKA, align = "right",
        bars = { "Bar" },
        hide = { "BgContainer", "Bar", "FrameLeft", "FrameRight", "FrameCenter", "Warner", "ResourceNumbers" },
    },
    {
        key = "Health", mechanic = COMBAT_MECHANIC_FLAGS_HEALTH, align = "centre", shield = true,
        bars = { "BarLeft", "BarRight" },
        hide = { "BgContainer", "BarLeft", "BarRight", "FrameLeft", "FrameRight", "FrameCenter", "Warner", "ResourceNumbers" },
    },
    {
        key = "Stamina", mechanic = COMBAT_MECHANIC_FLAGS_STAMINA, align = "left",
        bars = { "Bar" },
        hide = { "BgContainer", "Bar", "FrameLeft", "FrameRight", "FrameCenter", "Warner", "ResourceNumbers" },
    },
}

-- 1.1.1: plain CT_TEXTURE with no file showed washed-out, too-bright colours on
-- PS5 (1.1.0 photo: #6FA8DC drew as ~#A1E2FF). Textures with a file (bb_circle,
-- K:D pill) draw true colours, so every rectangle now uses a solid white file.
local TEX_WHITE = "BadBatch/textures/bb_white.dds"

local function Rect(name, parent, layer, level)
    local t = WINDOW_MANAGER:CreateControl(name, parent, CT_TEXTURE)
    t:SetTexture(TEX_WHITE)
    t:SetDrawLayer(layer or DL_CONTROLS)
    if level then t:SetDrawLevel(level) end
    t:SetMouseEnabled(false)
    return t
end

function BR:Window()
    if not self.tlw then
        local tlw = WINDOW_MANAGER:CreateTopLevelWindow(ADDON_NAME .. "_TLW")
        tlw:SetMouseEnabled(false)
        tlw:SetMovable(false)
        tlw:SetAnchorFill(GuiRoot)
        self.tlw = tlw
    end
    return self.tlw
end

-- Is the game's bar container showing, and how faded is it (0..1)?
-- We hide the container ourselves, so "showing" comes from the game's
-- top-level window ZO_PlayerAttribute (hidden in menus, by the HUD fragment).
local function GameShown(container)
    local tlw = ZO_PlayerAttribute
    local hidden = false
    if tlw then
        if tlw.IsControlHidden then hidden = tlw:IsControlHidden() else hidden = tlw:IsHidden() end
    end
    local a = container:GetAlpha() or 1
    if ZO_PlayerAttribute and ZO_PlayerAttribute.GetAlpha then a = a * (ZO_PlayerAttribute:GetAlpha() or 1) end
    return not hidden, a
end

function BR:BuildPlayerBar(def)
    local container = _G["ZO_PlayerAttribute" .. def.key]
    if not container then return nil end
    local leftRef  = container:GetNamedChild(def.bars[1])
    local rightRef = container:GetNamedChild(def.bars[#def.bars])
    if not (leftRef and rightRef) then return nil end

    local n = ADDON_NAME .. "_" .. def.key
    -- 1.1.3: our own top-level window (1.1.0-1.1.2 drew inside the game's
    -- container). We copy the game bar's hidden state and fade each tick.
    local root = WINDOW_MANAGER:CreateControl(n, self:Window(), CT_CONTROL)
    root:SetMouseEnabled(false)

    local edge    = Rect(n .. "Edge", root, DL_CONTROLS, 10)
    local back    = Rect(n .. "Back", root, DL_CONTROLS, 11)
    local fill    = Rect(n .. "Fill", root, DL_CONTROLS, 12)
    local shield  = Rect(n .. "Shield", root, DL_CONTROLS, 13)
    local label   = WINDOW_MANAGER:CreateControl(n .. "Num", root, CT_LABEL)
    label:SetDrawLayer(DL_CONTROLS)
    label:SetDrawLevel(14)
    label:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    label:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    label:SetAnchorFill(root)
    Paint(label, WHITE)
    if label.SetShadowOffset then pcall(label.SetShadowOffset, label, 2, 2) end

    edge:SetAnchor(TOPLEFT, root, TOPLEFT, -1, -1)
    edge:SetAnchor(BOTTOMRIGHT, root, BOTTOMRIGHT, 1, 1)
    Paint(edge, EDGE)
    back:SetAnchorFill(root)
    Paint(back, BACKING)
    Paint(shield, SHIELD)

    return {
        def = def, container = container, leftRef = leftRef, rightRef = rightRef,
        root = root, fill = fill, shield = shield, label = label,
        originals = {},
    }
end

-- Size and place one bar from the game's own bar edges.
function BR:LayoutPlayerBar(b)
    local w = b.root:GetWidth() or 0
    if w < 50 then
        -- not laid out yet: measure the game's bar edges instead
        local l, r = b.leftRef:GetLeft(), b.rightRef:GetRight()
        w = (l and r and r > l) and (r - l) or 300
    end
    local h = math.floor(w * (HEIGHTS[self.sv.height] or 0.095) + 0.5)
    h = math.max(12, math.min(h, 48))
    if h ~= b.h or b.offset ~= self.sv.offset then
        b.offset = self.sv.offset
        b.h = h
        b.root:ClearAnchors()
        -- 1.1.3: centred on the game's bar (1.1.2 sat on its bottom edge and
        -- touched the skill bar), then moved by the "Move up or down" setting
        local dy = -(tonumber(self.sv.offset) or 0)
        b.root:SetAnchor(LEFT, b.leftRef, LEFT, 0, dy)
        b.root:SetAnchor(RIGHT, b.rightRef, RIGHT, 0, dy)
        b.root:SetHeight(h)
        local font
        if h >= 34 then font = "ZoFontGamepadBold27"
        elseif h >= 28 then font = "ZoFontGamepadBold25"
        elseif h >= 22 then font = "ZoFontGamepadBold22"
        else font = "ZoFontGamepadBold20" end
        b.label:SetFont(Font(font))
    end
end

-- Hides one game piece, or puts it back the way it was.
local function HidePiece(b, c, hidden)
    if hidden then
        if b.originals[c] == nil then b.originals[c] = c:IsHidden() end
        if not c:IsHidden() then c:SetHidden(true) end
    elseif b.originals[c] ~= nil then
        c:SetHidden(b.originals[c])
        b.originals[c] = nil
    end
end

function BR:HideGamePieces(b, hidden)
    -- 1.1.3: every child of the game's container (1.1.2 hid a fixed list and a
    -- red health overlay still showed above our bar on PS5)
    -- 1.1.3: the container itself too, so anything the game draws inside it
    -- (shield, regen arrows and other overlays) goes with it.
    HidePiece(b, b.container, hidden)
    local found = false
    local n = b.container.GetNumChildren and b.container:GetNumChildren() or 0
    for i = 1, n do
        local c = b.container:GetChild(i)
        if c then found = true; HidePiece(b, c, hidden) end
    end
    if not found then
        for _, childName in ipairs(b.def.hide) do
            local c = b.container:GetNamedChild(childName)
            if c then HidePiece(b, c, hidden) end
        end
    end
end

function BR:ShieldValue()
    if not (GetUnitAttributeVisualizerEffectInfo and ATTRIBUTE_VISUAL_POWER_SHIELDING) then return 0 end
    local ok, value = pcall(GetUnitAttributeVisualizerEffectInfo, "player",
        ATTRIBUTE_VISUAL_POWER_SHIELDING, STAT_MITIGATION, ATTRIBUTE_HEALTH, COMBAT_MECHANIC_FLAGS_HEALTH)
    if ok and tonumber(value) then return tonumber(value) end
    return 0
end

-- Places a texture as a part of the bar's width, from the bar's fill side.
local function PlaceFrom(tex, root, align, w)
    tex:ClearAnchors()
    if w <= 0 then tex:SetHidden(true); return end
    tex:SetHidden(false)
    if align == "right" then
        tex:SetAnchor(TOPRIGHT, root, TOPRIGHT, 0, 0)
        tex:SetAnchor(BOTTOMRIGHT, root, BOTTOMRIGHT, 0, 0)
    elseif align == "centre" then
        tex:SetAnchor(TOP, root, TOP, 0, 0)
        tex:SetAnchor(BOTTOM, root, BOTTOM, 0, 0)
    else
        tex:SetAnchor(TOPLEFT, root, TOPLEFT, 0, 0)
        tex:SetAnchor(BOTTOMLEFT, root, BOTTOMLEFT, 0, 0)
    end
    tex:SetWidth(w)
end

function BR:UpdatePlayerBar(b)
    local shown, alpha = GameShown(b.container)
    b.root:SetHidden(not shown)
    b.root:SetAlpha(alpha)
    if not shown then return end
    self:LayoutPlayerBar(b)
    local cur, max = GetUnitPower("player", b.def.mechanic)
    cur, max = tonumber(cur) or 0, tonumber(max) or 0
    local frac = max > 0 and math.min(math.max(cur / max, 0), 1) or 0
    local w = b.root:GetWidth() or 0

    local col = (COLOURS[self.sv.colours] or COLOURS.brand)[b.def.mechanic]
    Paint(b.fill, col)
    local fw = math.floor(w * frac + 0.5)
    if b.fw ~= fw or b.align ~= b.def.align then
        PlaceFrom(b.fill, b.root, b.def.align, fw)
        b.fw, b.align = fw, b.def.align
    end

    local sw = 0
    if b.def.shield and max > 0 then
        local s = self:ShieldValue()
        if s > 0 then sw = math.floor(w * math.min(s / max, frac) + 0.5) end
    end
    if b.sw ~= sw then
        PlaceFrom(b.shield, b.root, b.def.align, sw)
        b.sw = sw
    end

    b.lastFrac, b.lastW, b.lastH = frac, w, b.h
    if self.sv.numbers then
        b.label:SetHidden(false)
        if b.cur ~= cur then
            b.cur = cur
            b.label:SetText(Short(cur))
        end
    else
        b.label:SetHidden(true)
    end
end

-- For bug reports: width x height and fill of each bar, e.g. "M 300x28 72%".
function BR:SizeText()
    if not self.playerBars or #self.playerBars == 0 then return "none" end
    local parts = {}
    for _, b in ipairs(self.playerBars) do
        parts[#parts + 1] = string.format("%s %dx%d %d%%", b.def.key:sub(1, 1),
            math.floor((b.lastW or 0) + 0.5), b.lastH or 0, math.floor((b.lastFrac or 0) * 100 + 0.5))
    end
    return table.concat(parts, " · ")
end

function BR:PlayerOn()
    return self:Active() and self.sv.player
end

function BR:ApplyPlayerBar(b, on)
    self:HideGamePieces(b, on)
    b.root:SetHidden(not on)
    if on then self:UpdatePlayerBar(b) end
end

function BR:ApplyPlayer()
    local on = self:PlayerOn()
    if on and not self.playerBars then
        local list, ok = {}, true
        local good, err = pcall(function()
            for _, def in ipairs(PLAYER_BARS) do
                local b = self:BuildPlayerBar(def)
                if b then list[#list + 1] = b else ok = false end
            end
        end)
        if not good then self.lastError = tostring(err) end
        self.playerBars = list
        self.playerStatus = (#list == 3 and ok and good) and "3 of 3 bars" or (#list .. " of 3 bars")
    end
    if not self.playerBars then
        self.playerStatus = "Off"
        return
    end
    for _, b in ipairs(self.playerBars) do
        local good, err = pcall(self.ApplyPlayerBar, self, b, on)
        if not good then self.lastError = tostring(err) end
    end
    if not on then
        self.playerStatus = "Off"
    elseif self.playerStatus == "Off" or not self.playerStatus then
        self.playerStatus = #self.playerBars .. " of 3 bars"
    end
end

---------------------------------------------------------------------------
-- Group bars (the game's large group frames, restyled in place)
---------------------------------------------------------------------------

local NAME_X, NAME_X_LEADER = 8, 22   -- game: 6 / 20 (indented for the leader icon)

function BR:GroupOn()
    return self:Active() and self.sv.group
end

local function GradientFor(col)
    if not ZO_ColorDef then return nil end
    local c = ZO_ColorDef:New(col[1], col[2], col[3], 1)
    return { c, c }
end

-- The game keeps the name's right end left of the vote icon (unitframes.lua
-- LayoutUnitFrameName, anchorNameToRight); we keep that second anchor.
local function RightEdge(name, frame)
    local icon = frame:GetNamedChild("ElectionIcon")
    if icon then
        name:SetAnchor(RIGHT, icon, LEFT, 0, 0, ANCHOR_CONSTRAINS_X)
    else
        name:SetAnchor(RIGHT, frame, RIGHT, -34, 0, ANCHOR_CONSTRAINS_X)
    end
end

function BR:StyleRaidFrame(uf, on)
    local frame = uf.frame
    if not frame then return end
    local st = uf.bbBars or {}
    uf.bbBars = st

    -- health colour
    local bar = uf.healthBar
    if bar and bar.barControls and ZO_StatusBar_SetGradientColor then
        if on then
            local col = (COLOURS[self.sv.colours] or COLOURS.brand)[COMBAT_MECHANIC_FLAGS_HEALTH]
            if st.colours ~= self.sv.colours or st.dirty then
                local g = GradientFor(col)
                if g then
                    for i = 1, #bar.barControls do ZO_StatusBar_SetGradientColor(bar.barControls[i], g) end
                end
                st.colours = self.sv.colours
                st.dirty = nil
            end
        elseif st.colours then
            if bar.SetColor then bar:SetColor(COMBAT_MECHANIC_FLAGS_HEALTH) end
            st.colours = nil
        end
    end

    -- backing
    local bg = frame:GetNamedChild("Background")
    if bg then
        if on then Paint(bg, BACKING); st.bg = true
        elseif st.bg then bg:SetColor(0, 0, 0, 0.8); st.bg = nil end
    end

    -- name: bigger, centred top to bottom
    local name = uf.nameLabel or frame:GetNamedChild("Name")
    if name then
        if on then
            local leader = uf.unitTag and IsUnitGroupLeader and IsUnitGroupLeader(uf.unitTag)
            local x = leader and NAME_X_LEADER or NAME_X
            local _, point, rel, relPoint, ox, oy = name:GetAnchor(0)
            if point ~= LEFT or rel ~= frame or ox ~= x or oy ~= 0 then
                name:ClearAnchors()
                name:SetAnchor(LEFT, frame, LEFT, x, 0)
                RightEdge(name, frame)
            end
            if not st.font then
                name:SetFont(Font("ZoFontGamepadBold22"))
                name:SetVerticalAlignment(TEXT_ALIGN_CENTER)
                st.font = true
            end
        elseif st.font then
            local leader = uf.unitTag and IsUnitGroupLeader and IsUnitGroupLeader(uf.unitTag)
            name:ClearAnchors()
            name:SetAnchor(TOPLEFT, frame, TOPLEFT, leader and 20 or 6, 3)
            RightEdge(name, frame)
            name:SetFont(Font("ZoFontGamepad20"))
            st.font = nil
        end
    end
end

-- 1.1.7: the group leader always in slot 1 (RustedHulk: crown in position one).
-- The game places large-group frame i at column (i-1) % 2, row floor((i-1)/2)
-- of ZO_LargeGroupAnchorFrame1/2, 42 apart on gamepad (unitframes.lua
-- GetGroupFrameAnchor). We move the frames to that grid in our own order.
local RAID_ROW_Y = 42   -- ZO_GAMEPAD_RAID_FRAME_HEIGHT 40 + RAID_FRAME_PAD_Y 2

local raidTags = {}
function BR:PlaceRaidFrames(leaderFirst)
    local uf = UNIT_FRAMES
    if not (uf and uf.raidFrames and GetGroupSize and GetGroupUnitTagByIndex) then return 0 end
    local size = GetGroupSize() or 0
    if size < 2 then return 0 end
    -- 1.4.3: groups of 2-4 are laid out by Ult Tracker (bigger, one column).
    if UltTracker and UltTracker.SmallLayoutScale and UltTracker.sv and UltTracker:SmallLayoutScale() then return 0 end
    local tags = raidTags
    for i = #tags, 1, -1 do tags[i] = nil end
    for i = 1, size do
        local tag = GetGroupUnitTagByIndex(i)
        if tag then tags[#tags + 1] = tag end
    end
    if leaderFirst and GetGroupLeaderUnitTag then
        local leader = GetGroupLeaderUnitTag()
        for i, tag in ipairs(tags) do
            if tag == leader and i > 1 then
                table.remove(tags, i)
                table.insert(tags, 1, tag)
                break
            end
        end
    end
    local moved = 0
    for slot, tag in ipairs(tags) do
        local frameObj = uf.raidFrames[tag]
        local frame = frameObj and frameObj.frame
        local column = (slot - 1) % 2
        local target = _G["ZO_LargeGroupAnchorFrame" .. (column + 1)]
        if frame and target then
            local y = math.floor((slot - 1) / 2) * RAID_ROW_Y
            local _, point, rel, relPoint, ox, oy = frame:GetAnchor(0)
            if point ~= TOPLEFT or rel ~= target or relPoint ~= TOPLEFT or ox ~= 0 or oy ~= y or frame:GetAnchor(1) then
                frame:ClearAnchors()
                frame:SetAnchor(TOPLEFT, target, TOPLEFT, 0, y)
                moved = moved + 1
            end
        end
    end
    return moved
end

function BR:OrderGroup()
    local on = self:GroupOn() and self.sv.leaderFirst
    if on then
        local good, err = pcall(self.PlaceRaidFrames, self, true)
        if not good then self.lastError = tostring(err) end
        self.ordered = true
    elseif self.ordered then
        -- put the game's own order back once
        local good, err = pcall(self.PlaceRaidFrames, self, false)
        if not good then self.lastError = tostring(err) end
        self.ordered = nil
    end
end

-- 1.5.7 (PS5 photo, RustedHulk): shields on the group bars. When a member
-- gets a shield, the game (powershield.lua ShowOverlay) lays its own bars on
-- top of ours: a "fake health" bar in the GAME's red gradient (the second red
-- tone in the photo) and a blue-tinted shield bar (.5,.5,1 at 30-50%), which
-- shows pink over red. We repaint those two pieces of every group-member
-- overlay: fake health = our health colour, shield = the same white overlay
-- as your own health bar. Off: the game's colours come back.
-- Ult Tracker fixes where the pieces sit (UltTracker:PatchShieldOverlay).
local RAID_SHIELD_TEMPLATE = "ZO_PowerShieldBarRaidFrameOverlay"
local GAME_SHIELD_GRADIENT -- built on first use (ZO_ColorDef needed)
local OUR_SHIELD_GRADIENT  -- same
local healthGradients = {} -- by colour setting

function BR:StyleShield(overlay)
    if not (overlay and ZO_StatusBar_SetGradientColor and ZO_ColorDef) then return end
    if not GAME_SHIELD_GRADIENT then
        GAME_SHIELD_GRADIENT = { ZO_ColorDef:New(.5, .5, 1, .3), ZO_ColorDef:New(.25, .25, .5, .5) }
    end
    if self:GroupOn() then
        if not OUR_SHIELD_GRADIENT then
            local sh = ZO_ColorDef:New(SHIELD[1], SHIELD[2], SHIELD[3], SHIELD[4])
            OUR_SHIELD_GRADIENT = { sh, sh }
        end
        local key = COLOURS[self.sv.colours] and self.sv.colours or "brand"
        if not healthGradients[key] then
            healthGradients[key] = GradientFor(COLOURS[key][COMBAT_MECHANIC_FLAGS_HEALTH])
        end
        ZO_StatusBar_SetGradientColor(overlay, OUR_SHIELD_GRADIENT)
        if overlay.fakeHealthBar then ZO_StatusBar_SetGradientColor(overlay.fakeHealthBar, healthGradients[key]) end
        overlay.bbStyled = self.sv.colours
    elseif overlay.bbStyled then
        ZO_StatusBar_SetGradientColor(overlay, GAME_SHIELD_GRADIENT)
        local g = ZO_POWER_BAR_GRADIENT_COLORS and ZO_POWER_BAR_GRADIENT_COLORS[COMBAT_MECHANIC_FLAGS_HEALTH]
        if overlay.fakeHealthBar and g then ZO_StatusBar_SetGradientColor(overlay.fakeHealthBar, g) end
        overlay.bbStyled = nil
    end
end

function BR:OnShieldShown(module, info)
    local layout = module and module.layoutData
    if not (layout and layout.barLeftOverlayTemplate == RAID_SHIELD_TEMPLATE) then return end
    local tag = module.GetUnitTag and module:GetUnitTag()
    if tag and IsGroupCompanionUnitTag and IsGroupCompanionUnitTag(tag) then return end
    local overlay = info and info.overlayControls and info.overlayControls[1]
    if not overlay then return end
    self.shieldOverlays[overlay] = true
    self:StyleShield(overlay)
end

function BR:PatchShield()
    local M = ZO_UnitVisualizer_PowerShieldModule
    if self.shieldHooked or not (M and M.ShowOverlay) then return end
    self.shieldOverlays = setmetatable({}, { __mode = "k" })
    local original = M.ShowOverlay
    M.ShowOverlay = function(module, attributeBar, info, ...)
        original(module, attributeBar, info, ...)
        local ok, err = pcall(BR.OnShieldShown, BR, module, info)
        if not ok then BR.lastError = "Shield colour: " .. tostring(err) end
    end
    self.shieldHooked = true
end

function BR:ApplyShields()
    if not self.shieldOverlays then return end
    for overlay in pairs(self.shieldOverlays) do
        if self:GroupOn() ~= (overlay.bbStyled ~= nil) or (overlay.bbStyled and overlay.bbStyled ~= self.sv.colours) then
            local ok, err = pcall(self.StyleShield, self, overlay)
            if not ok then self.lastError = "Shield colour: " .. tostring(err) end
        end
    end
end

function BR:ApplyGroup()
    local uf = UNIT_FRAMES
    if not (uf and uf.raidFrames) then
        self.groupStatus, self.groupStatusOn = "game frames not found", nil
        return
    end
    local on = self:GroupOn()
    local count = 0
    for _, frameObj in pairs(uf.raidFrames) do
        local good, err = pcall(self.StyleRaidFrame, self, frameObj, on)
        if good then count = count + 1 else self.lastError = tostring(err) end
    end
    if self.groupStatusOn ~= on or self.groupStatusCount ~= count then
        self.groupStatusOn, self.groupStatusCount = on, count
        self.groupStatus = on and (count .. " frames styled") or "Off"
    end
    self:ApplyShields()
end

---------------------------------------------------------------------------
-- Driver
---------------------------------------------------------------------------

function BR:Update()
    self:ApplyPlayer()
    self:ApplyGroup()
    self:OrderGroup()
end

function BR:Settings()
    -- a setting changed: re-measure and repaint everything
    if self.playerBars then
        for _, b in ipairs(self.playerBars) do b.h, b.fw, b.sw, b.align, b.cur = nil, nil, nil, nil, nil end
    end
    if UNIT_FRAMES and UNIT_FRAMES.raidFrames then
        for _, frameObj in pairs(UNIT_FRAMES.raidFrames) do
            if frameObj.bbBars then frameObj.bbBars.dirty = true end
        end
    end
    self:Update()
    Refresh()
end

function BR:RegisterEvents()
    local em = EVENT_MANAGER
    em:RegisterForUpdate(ADDON_NAME .. "_Tick", TICK_MS, function() self:Update() end)
    em:RegisterForEvent(ADDON_NAME, EVENT_PLAYER_ACTIVATED, function() self:Settings() end)
    if BadBatch and BadBatch.OnEnabledChanged then
        BadBatch:OnEnabledChanged(function() self:Settings() end)
    end
end

---------------------------------------------------------------------------
-- Bad Batch menu
---------------------------------------------------------------------------

function BR:RegisterBadBatchMenu()
    if not (BadBatch and BadBatch.RegisterTool) then return end
    local sv, def = self.sv, self.defaults
    local function Off() return not sv.enabled end

    BadBatch:RegisterTool({
        id = "bars",
        icon = TEX_ICON,
        picture = "BadBatch/textures/bb_pic_bars.dds",
        name = "Bars",
        order = 12,
        isOn = function() return sv.enabled end,
        description = "Clean, flat health, magicka and stamina bars with the number inside, and group bars to match.",
        pages = {
            {
                name = "Bars",
                description = "Your skill bar stays as the game draws it.",
                options = {
                    { type = "toggle", label = "Enabled", default = def.enabled,
                      tooltip = "On: your bars and the group bars use the flat Bad Batch look. Off: the game's own bars come back.",
                      get = function() return sv.enabled end,
                      set = function(v) sv.enabled = v; self:Settings() end },
                    { type = "toggle", label = "Health, magicka and stamina", default = def.player,
                      tooltip = "Shows your three bars as flat rectangles in the same places as the game's bars.",
                      get = function() return sv.player end,
                      set = function(v) sv.player = v; self:Settings() end,
                      disabled = Off },
                    { type = "toggle", label = "Group bars", default = def.group,
                      tooltip = "Gives the group bars top left the same flat look. Works for groups of 2 to 4 too when Ult Tracker's Large group bars is on.",
                      get = function() return sv.group end,
                      set = function(v) sv.group = v; self:Settings() end,
                      disabled = Off },
                    { type = "toggle", label = "Leader first", default = def.leaderFirst,
                      tooltip = "The group leader (crown) is always in the first group bar, top left.",
                      get = function() return sv.leaderFirst end,
                      set = function(v) sv.leaderFirst = v; self:Settings() end,
                      disabled = function() return Off() or not sv.group end },
                    { type = "choice", label = "Bar height", default = def.height,
                      tooltip = "How tall your health, magicka and stamina bars are. Normal is a little under twice the game's bar.",
                      choices = HEIGHT_CHOICES,
                      get = function() return sv.height end,
                      set = function(v) sv.height = v; self:Settings() end,
                      disabled = Off },
                    { type = "slider", label = "Move up or down", min = -30, max = 30, step = 2, default = def.offset,
                      tooltip = "Moves your health, magicka and stamina bars up or down, to set the space between your buffs and your skills. 0 is centred on the game's bar.",
                      get = function() return sv.offset end,
                      set = function(v) sv.offset = v; self:Settings() end,
                      disabled = Off },
                    { type = "toggle", label = "Numbers", default = def.numbers,
                      tooltip = "Shows the amount in the middle of each of your bars.",
                      get = function() return sv.numbers end,
                      set = function(v) sv.numbers = v; self:Settings() end,
                      disabled = Off },
                    { type = "choice", label = "Colours", default = def.colours,
                      tooltip = "Bad Batch uses softer red, blue and green. Game uses the game's brighter colours.",
                      choices = COLOUR_CHOICES,
                      get = function() return sv.colours end,
                      set = function(v) sv.colours = v; self:Settings() end,
                      disabled = Off },
                    -- Info footer (for bug reports)
                    { type = "info", label = "Player bars", diag = true, value = function() return self.playerStatus or "not started" end },
                    { type = "info", label = "Bar size", diag = true, value = function() return self:SizeText() end },
                    { type = "info", label = "Group bars", diag = true, value = function() return self.groupStatus or "not started" end },
                    { type = "info", label = "Last error", diag = true, value = function() return self.lastError or "none" end },
                },
            },
        },
    })
end

---------------------------------------------------------------------------
-- Init
---------------------------------------------------------------------------

local function Valid(list, v)
    for _, c in ipairs(list) do if c.data == v then return true end end
    return false
end

function BR:Initialize()
    self.sv = ZO_SavedVars:NewAccountWide("Bars_SV", SV_VERSION, nil, self.defaults)
    local sv = self.sv
    if not Valid(HEIGHT_CHOICES, sv.height) then sv.height = self.defaults.height end
    if not Valid(COLOUR_CHOICES, sv.colours) then sv.colours = self.defaults.colours end

    self:RegisterBadBatchMenu()
    self:RegisterEvents()
    local ok, err = pcall(self.PatchShield, self)
    if not ok then self.lastError = "Shield colour: " .. tostring(err) end
    self:Update()
end

-- Bundled in the Bad Batch add-on: wait for "BadBatch" to load.
local HOST_ADDON = "BadBatch"

EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_ADD_ON_LOADED, function(_, addonName)
    if addonName ~= HOST_ADDON then return end
    EVENT_MANAGER:UnregisterForEvent(ADDON_NAME, EVENT_ADD_ON_LOADED)
    BR:Initialize()
end)
