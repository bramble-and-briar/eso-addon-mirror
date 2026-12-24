--[[
    Ult Tracker
    Part of "The Bad Batch" PvP suite for The Elder Scrolls Online (PS5 / console), by RustedHulk.

    Shows every group member's ultimate charge in a small pill just right of
    their frame in the game's own group list:
      * dark pill with the %       = charging
      * gold pill with a check     = ult is full
      * faded                      = dead, or too far away to matter
      * rust "Get BB" pill         = no data: they don't run The Bad Batch
                                     (shown to the crown only, by default)

    How the numbers travel (game facts, ESOUIDocumentation.txt API 101051):
      * The game does not tell add-ons another player's ultimate. Each
        player's own copy of Bad Batch sends its charge to the group with
        BroadcastAddOnDataToGroup(authKey, data...) and we read everyone
        else's with EVENT_GROUP_ADD_ON_DATA_RECEIVED (senderTag, data1..8).
      * Only ONE add-on per game client can hold the broadcast key
        (RegisterForGroupAddOnDataBroadcastAuthKey). LibGroupBroadcast takes
        it while it loads. So we ask for it only after every add-on has
        loaded (first EVENT_PLAYER_ACTIVATED): if another add-on already has
        it we don't fight it, we just can't send (the menu says who has it).
        We can still READ other players' packets either way.
      * Sending has a cooldown (GetGroupAddOnDataBroadcastCooldownRemainingMS).

    Our packet (data1, a 32-bit number):
        0xBB  | protocol (1) | flags | percent
        bits 31-24 bits 23-16 15-8    7-0
      flags bit 0 = ult is full. data2 = ultimate ability id (bar in use).
    1.4.3 adds both bars (older copies only read data1, so they still work):
        data3 = 0xBC | bar in use (1 front, 2 back) | ult points (16 bits)
        data4 = front ult ability id, data5 = back ult ability id
        data6 = front cost (16 bits) | back cost (16 bits)

    Lines marked "GUESS:" are not confirmed in game yet.
]]

local ADDON_NAME = "BadBatch_UltTracker"

UltTracker = UltTracker or {}
local UT = UltTracker

UT.name        = ADDON_NAME
UT.displayName = "Ult Tracker"
UT.version     = "1.7.2"

local SV_VERSION = 1

local TEX_ICON   = "BadBatch/textures/bb_ult.dds"
local TEX_CHECK  = "BadBatch/textures/bb_check.dds"
local TEX_CIRCLE = "BadBatch/textures/bb_circle.dds"
local TEX_WHITE  = "BadBatch/textures/bb_white.dds"

local MAGIC     = 0xBB
local PROTOCOL  = 1
local FLAG_FULL = 1

local TICK_MS        = 250    -- display refresh + send check
local HEARTBEAT_S    = 8      -- resend even if nothing changed, so others know we're here
local STALE_S        = 40     -- no packet for this long = treat as not installed
local GRACE_S        = 25     -- don't flag "Get BB" until we've been grouped this long
local MIN_STEP       = 5      -- resend early when the % moved this much
local MAGIC2         = 0xBC   -- 1.4.3 second word: both bars

local MAX_GROUP = 12

UT.defaults = {
    enabled  = true,      -- show the pills
    share    = true,      -- send my own charge to the group
    flagMode = "off",     -- who sees "Get BB": "crown", "all" or "off" (0.8.3 first-time default: off)
    pvpOnly  = true,      -- show only in Cyrodiil, Imperial City and battlegrounds
    scale    = 100,       -- % size of the pills
    place    = "inside",  -- "auto", "inside" or "beside" the game's frame (0.6.5; 0.8.3 first-time default: inside)
    bigBars  = true,      -- 1.0.7: use the large-group bar look for groups of 2-4 too
    smallSize = 135,      -- 1.4.3: % size of those bars for 2-4 players, in one column
    iconStyle = "minimal", -- 1.5.1: "minimal" (stacked) or "large" (side by side, bar height each)
}

local function Hex(hex, a)
    return { tonumber(hex:sub(1, 2), 16) / 255, tonumber(hex:sub(3, 4), 16) / 255, tonumber(hex:sub(5, 6), 16) / 255, a or 1 }
end
local C_BG    = Hex("0B0706", 0.85)
local C_RUST  = Hex("700500")
local C_GOLD  = Hex("FFDF6E")
local C_DARK  = Hex("2A0A06")
local C_TEXT  = Hex("F4EFEA") -- 0.8.1 style guide: brand text white
local C_MUTED = Hex("B39C90")

local FONT     = "ZoFontGamepad18"
local FALLBACK = "ZoFontGameSmall"
local function Font(name) return _G[name] and name or FALLBACK end

local PILL_W, PILL_H, GAP = 64, 26, 6
local INSIDE_PAD   = 4     -- from the frame's right edge when drawn inside it
local INSIDE_SCALE = 0.85  -- a bit smaller inside, so it fits the 40-tall large-group frame

-- 0.6.5 (PS5 screenshot, RustedHulk): with more than 4 players the game's
-- gamepad frames sit in TWO columns (players alternate left / right,
-- unitframes.lua GetGroupFrameAnchor, NUM_COLUMNS = 2) with only 4 px between
-- them, so a pill beside a left-column frame covered the right column.
-- In a large group the pill now sits inside the right end of each frame.
local function LargeGroup()
    local size
    if UNIT_FRAMES and UNIT_FRAMES.GetCombinedGroupSize then
        local ok, n = pcall(UNIT_FRAMES.GetCombinedGroupSize, UNIT_FRAMES)
        if ok then size = n end
    end
    size = size or GetGroupSize()
    return size > (STANDARD_GROUP_SIZE_THRESHOLD or 4)
end
local FADE = 0.4

-- Same check as Crown Beam / K:D Counter: true only while the normal game
-- view is up (not a menu or the map).
local HUD_SCENES = { hud = true, hudui = true, siegeBar = true, siegeBarUI = true }
local function HudUp()
    if not SCENE_MANAGER or not SCENE_MANAGER.IsShowing then return true end
    for name in pairs(HUD_SCENES) do
        if SCENE_MANAGER:IsShowing(name) then return true end
    end
    return false
end

local function Now() return GetFrameTimeSeconds() end

---------------------------------------------------------------------------
-- My own ultimate
---------------------------------------------------------------------------

local ULT_SLOT = (ACTION_BAR_ULTIMATE_SLOT_INDEX or 7) + 1

-- Returns percent (0-100), full (bool), ability id. 0 / false if no ult slotted.
function UT:MyUlt()
    local mech = COMBAT_MECHANIC_FLAGS_ULTIMATE
    if not mech then return 0, false, 0 end
    local current = GetUnitPower("player", mech) or 0
    local bar = GetActiveHotbarCategory and GetActiveHotbarCategory() or nil
    local okCost, cost = pcall(GetSlotAbilityCost, ULT_SLOT, mech, bar)
    if not okCost then cost = 0 end
    local okId, abilityId = pcall(GetSlotBoundId, ULT_SLOT, bar)
    if not okId then abilityId = 0 end
    cost = tonumber(cost) or 0
    if cost <= 0 then return 0, false, abilityId or 0 end
    local pct = math.min(100, math.floor(current * 100 / cost))
    return pct, current >= cost, abilityId or 0
end

-- 1.4.3 both bars: { points, active = 1 front / 2 back,
--   [1] = { id, cost }, [2] = { id, cost } }
-- 1.6.5: one table, filled in again on each call (this runs several times a
-- second; see the note in Bars.lua about memory). Use it right away.
local myBars = { { id = 0, cost = 0 }, { id = 0, cost = 0 } }
function UT:MyBars()
    local mech = COMBAT_MECHANIC_FLAGS_ULTIMATE
    local out = myBars
    out.points = mech and (GetUnitPower("player", mech) or 0) or 0
    out.active = 1
    local bar = GetActiveHotbarCategory and GetActiveHotbarCategory() or nil
    if bar ~= nil and bar == HOTBAR_CATEGORY_BACKUP then out.active = 2 end
    for i = 1, 2 do
        local cat = HOTBAR_CATEGORY_PRIMARY
        if i == 2 then cat = HOTBAR_CATEGORY_BACKUP end
        local id, cost = 0, 0
        if cat ~= nil then
            local okId, v = pcall(GetSlotBoundId, ULT_SLOT, cat)
            if okId then id = tonumber(v) or 0 end
            if mech then
                local okC, c = pcall(GetSlotAbilityCost, ULT_SLOT, mech, cat)
                if okC then cost = tonumber(c) or 0 end
            end
        end
        out[i].id, out[i].cost = id, cost
    end
    return out
end

---------------------------------------------------------------------------
-- Sharing
---------------------------------------------------------------------------

UT.data = {}   -- [@displayName] = { pct, full, t }

function UT:ClaimKey()
    if self.keyTried then return end
    self.keyTried = true
    if not RegisterForGroupAddOnDataBroadcastAuthKey then
        self.keyStatus = "Not in this game version"
        return
    end
    local ok, key, owner = pcall(RegisterForGroupAddOnDataBroadcastAuthKey, "BadBatch")
    if ok and key then
        self.authKey = key
        self.keyStatus = "Ready"
    elseif ok then
        self.keyStatus = "Taken by " .. tostring(owner or "another add-on")
    else
        self.keyStatus = "Error: " .. tostring(key)
    end
end

function UT:Pack(pct, full)
    local flags = full and FLAG_FULL or 0
    return MAGIC * 0x1000000 + PROTOCOL * 0x10000 + flags * 0x100 + zo_clamp(pct, 0, 100)
end

function UT:Unpack(v)
    v = tonumber(v)
    if not v then return nil end
    if v < 0 then v = v + 0x100000000 end -- GUESS: the event may hand back a signed number
    local magic = math.floor(v / 0x1000000) % 0x100
    if magic ~= MAGIC then return nil end
    local proto = math.floor(v / 0x10000) % 0x100
    if proto ~= PROTOCOL then return nil end
    local flags = math.floor(v / 0x100) % 0x100
    local pct = v % 0x100
    return math.min(pct, 100), (flags % 2) == 1
end

local function U32(v)
    v = tonumber(v)
    if not v then return nil end
    if v < 0 then v = v + 0x100000000 end
    return v
end

-- 1.4.3 second word set (data3 .. data6), or nil from an older copy.
function UT:PackBars(b)
    local d3 = MAGIC2 * 0x1000000 + (b.active or 1) * 0x10000 + zo_clamp(b.points or 0, 0, 0xFFFF)
    local d6 = zo_clamp(b[1].cost or 0, 0, 0xFFFF) * 0x10000 + zo_clamp(b[2].cost or 0, 0, 0xFFFF)
    return d3, b[1].id or 0, b[2].id or 0, d6
end

-- into: this player's table from the last packet, filled in again (1.6.5).
function UT:UnpackBars(d3, d4, d5, d6, into)
    d3, d6 = U32(d3), U32(d6)
    if not d3 or math.floor(d3 / 0x1000000) % 0x100 ~= MAGIC2 then return nil end
    local active = math.floor(d3 / 0x10000) % 0x100
    local b = into or { {}, {} }
    b.points = d3 % 0x10000
    b.active = (active == 2) and 2 or 1
    b[1].id, b[1].cost = U32(d4) or 0, d6 and math.floor(d6 / 0x10000) or 0
    b[2].id, b[2].cost = U32(d5) or 0, d6 and d6 % 0x10000 or 0
    return b
end

function UT:MasterOn()
    return not (BadBatch and BadBatch.IsEnabled) or BadBatch:IsEnabled()
end

local function BarPct(bars, i)
    local c = bars[i].cost
    return c > 0 and math.min(100, math.floor(bars.points * 100 / c)) or 0
end

function UT:MaybeSend()
    if not self.authKey or not self.sv.share or not self:MasterOn() then return end
    if not IsUnitGrouped("player") then return end
    local pct, full, abilityId = self:MyUlt()
    local bars = self:MyBars()
    -- 1.4.3: also resend when the bar in use or a slotted ult changes, or
    -- when the back-bar ult crosses 5% or becomes ready.
    local newSetup = bars.active ~= self.lastActive or bars[1].id ~= self.lastId1 or bars[2].id ~= self.lastId2
    local other = BarPct(bars, bars.active == 1 and 2 or 1)
    local t = Now()
    local changed = self.lastPct == nil or full ~= self.lastFull or math.abs(pct - self.lastPct) >= MIN_STEP
        or newSetup or math.abs(other - (self.lastOther or 0)) >= MIN_STEP
        or ((other >= 100) ~= ((self.lastOther or 0) >= 100))
    if not changed and self.lastSent and t - self.lastSent < HEARTBEAT_S then return end
    if GetGroupAddOnDataBroadcastCooldownRemainingMS and GetGroupAddOnDataBroadcastCooldownRemainingMS() > 0 then return end
    local d3, d4, d5, d6 = self:PackBars(bars)
    local ok, result = pcall(BroadcastAddOnDataToGroup, self.authKey, self:Pack(pct, full), abilityId or 0, d3, d4, d5, d6)
    self.lastResult = ok and result or ("error " .. tostring(result))
    if ok and (result == nil or result == GROUP_ADD_ON_DATA_BROADCAST_RESULT_SUCCESS) then
        self.lastPct, self.lastFull, self.lastSent = pct, full, t
        self.lastActive, self.lastId1, self.lastId2 = bars.active, bars[1].id, bars[2].id
        self.lastOther = other
        self.sentCount = (self.sentCount or 0) + 1
    end
end

-- EVENT_GROUP_ADD_ON_DATA_RECEIVED (senderTag, data1 .. data8)
function UT:OnData(senderTag, d1, d2, d3, d4, d5, d6)
    self.packetsSeen = (self.packetsSeen or 0) + 1
    local pct, full = self:Unpack(d1)
    if not pct then return end
    local name = senderTag and GetUnitDisplayName(senderTag)
    if not name or name == "" or name == GetDisplayName() then return end
    local d = self.data[name]
    if not d then d = {}; self.data[name] = d end
    d.barsKept = self:UnpackBars(d3, d4, d5, d6, d.barsKept) or d.barsKept
    local bars = U32(d3) and math.floor(U32(d3) / 0x1000000) % 0x100 == MAGIC2 and d.barsKept or nil
    d.pct, d.full, d.t, d.id, d.bars = pct, full, Now(), U32(d2) or 0, bars
    if bars then self.twinPackets = (self.twinPackets or 0) + 1 end
    self.ourPackets = (self.ourPackets or 0) + 1
end

---------------------------------------------------------------------------
-- Display: one pill per group frame
---------------------------------------------------------------------------

local wm = WINDOW_MANAGER
local function Paint(c, col) c:SetColor(col[1], col[2], col[3], col[4]) end

local function MakePill(name, parent)
    local p = wm:CreateControl(name, parent, CT_CONTROL)
    p:SetDimensions(PILL_W, PILL_H)
    local function Piece(suffix)
        local t = wm:CreateControl(name .. suffix, p, CT_TEXTURE)
        t:SetDrawLevel(1)
        return t
    end
    local r = PILL_H / 2
    p.l, p.m, p.r = Piece("L"), Piece("M"), Piece("R")
    p.l:SetTexture(TEX_CIRCLE); p.l:SetTextureCoords(0, 0.5, 0, 1)
    p.r:SetTexture(TEX_CIRCLE); p.r:SetTextureCoords(0.5, 1, 0, 1)
    p.l:SetAnchor(TOPLEFT, p, TOPLEFT, 0, 0);   p.l:SetDimensions(r, PILL_H)
    p.r:SetAnchor(TOPRIGHT, p, TOPRIGHT, 0, 0); p.r:SetDimensions(r, PILL_H)
    p.m:SetAnchor(TOPLEFT, p, TOPLEFT, r, 0);   p.m:SetAnchor(BOTTOMRIGHT, p, BOTTOMRIGHT, -r, 0)

    p.text = wm:CreateControl(name .. "Text", p, CT_LABEL)
    p.text:SetFont(Font(FONT))
    p.text:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    p.text:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    p.text:SetAnchorFill(p)
    p.text:SetDrawLevel(2)

    p.check = wm:CreateControl(name .. "Check", p, CT_TEXTURE)
    p.check:SetTexture(TEX_CHECK)
    p.check:SetDimensions(18, 18)
    p.check:SetAnchor(CENTER, p, CENTER, 0, 0)
    p.check:SetDrawLevel(2)
    Paint(p.check, C_DARK)

    function p:Fill(col)
        Paint(self.l, col); Paint(self.m, col); Paint(self.r, col)
    end
    p:SetHidden(true)
    return p
end

-- 1.4.3 Twin icons (RustedHulk, mockup round 4 option 1): front and back
-- ult icons, flush on the right end of the frame and as tall as it, front
-- then back. Each fills from the bottom as it charges, gets a gold edge when
-- ready, and the bar not in use is dimmed while it charges (ready = full
-- colour). "?" = a teammate on an older Bad Batch (only the bar in use known).
local C_VEIL  = Hex("0B0706", 0.72)
local C_LINE  = Hex("0B0706")
local C_UNK   = Hex("2A1A14")
local C_FAINT = Hex("8A766C")

local function MakeCell(name, parent)
    local c = wm:CreateControl(name, parent, CT_CONTROL)
    local function T(suffix, level)
        local t = wm:CreateControl(name .. suffix, c, CT_TEXTURE)
        t:SetDrawLevel(level)
        return t
    end
    c.bg = T("Bg", 1); c.bg:SetTexture(TEX_WHITE); c.bg:SetAnchorFill(c)
    c.icon = T("Icon", 2); c.icon:SetAnchorFill(c)
    c.veil = T("Veil", 3); c.veil:SetTexture(TEX_WHITE); Paint(c.veil, C_VEIL)
    c.veil:SetAnchor(TOPLEFT, c, TOPLEFT, 0, 0); c.veil:SetAnchor(TOPRIGHT, c, TOPRIGHT, 0, 0)
    c.line = T("Line", 4); c.line:SetTexture(TEX_WHITE); Paint(c.line, C_LINE)
    c.line:SetAnchor(TOPLEFT, c, TOPLEFT, 0, 0); c.line:SetAnchor(BOTTOMLEFT, c, BOTTOMLEFT, 0, 0); c.line:SetWidth(1)
    c.gold = {}
    local sides = { { TOPLEFT, TOPRIGHT }, { BOTTOMLEFT, BOTTOMRIGHT }, { TOPLEFT, BOTTOMLEFT }, { TOPRIGHT, BOTTOMRIGHT } }
    for i, pts in ipairs(sides) do
        local g = T("Gold" .. i, 5); g:SetTexture(TEX_WHITE); Paint(g, C_GOLD)
        g:SetAnchor(pts[1], c, pts[1], 0, 0); g:SetAnchor(pts[2], c, pts[2], 0, 0)
        g.horizontal = i <= 2
        c.gold[i] = g
    end
    -- 1.4.9 (RustedHulk): ready = solid gold tile with a white check
    c.check = T("Check", 6); c.check:SetTexture(TEX_CHECK)
    c.check:SetAnchor(CENTER, c, CENTER, 0, 0); Paint(c.check, { 1, 1, 1, 1 })
    c.q = wm:CreateControl(name .. "Q", c, CT_LABEL)
    c.q:SetFont(Font("ZoFontGamepadBold22")); c.q:SetAnchorFill(c); c.q:SetDrawLevel(6)
    c.q:SetHorizontalAlignment(TEXT_ALIGN_CENTER); c.q:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    c.q:SetText("?"); Paint(c.q, C_FAINT)
    return c
end

-- 1.6.5: icon paths are kept, so the game doesn't make the text again.
local iconPaths = {}
local function AbilityIcon(id)
    local icon = iconPaths[id]
    if not icon and GetAbilityIcon then
        icon = GetAbilityIcon(id)
        if icon and icon ~= "" then iconPaths[id] = icon end
    end
    return icon
end

-- cell = { id, pct 0-100, ready, dim, unknown }
local function DrawCell(c, cell, size)
    c:SetDimensions(size, size)
    local edge = math.max(2, math.floor(size / 16 + 0.5))
    for _, g in ipairs(c.gold) do
        if g.horizontal then g:SetHeight(edge) else g:SetWidth(edge) end
    end
    local unknown = cell.unknown or (cell.id or 0) == 0
    local icon = (not unknown) and AbilityIcon(cell.id) or nil
    if not unknown and (not icon or icon == "") then unknown = true end
    local ready = cell.ready and not unknown
    Paint(c.bg, unknown and C_UNK or (ready and C_GOLD or C_LINE))
    c.q:SetHidden(not cell.unknown)
    c.icon:SetHidden(unknown or ready)
    for _, g in ipairs(c.gold) do g:SetHidden(true) end
    c.check:SetHidden(not ready)
    if ready then
        local k = math.floor(size * 0.72 + 0.5)
        c.check:SetDimensions(k, k)
    end
    if unknown or ready then c.veil:SetHidden(true); return end
    c.icon:SetTexture(icon)
    local dim = cell.dim and not cell.ready
    if c.icon.SetDesaturation then c.icon:SetDesaturation(dim and 0.65 or 0) end
    local v = dim and 0.75 or 1
    c.icon:SetColor(v, v, v, 1)
    local p = zo_clamp(cell.pct or 0, 0, 100) / 100
    local veil = cell.ready and 0 or math.floor(size * (1 - p) + 0.5)
    c.veil:SetHidden(veil <= 0)
    if veil > 0 then c.veil:SetHeight(veil) end
end

local STACK_GAP   = 1   -- between the two icons
local STACK_AFTER = 3   -- from the bar's right edge

local function MakeTwin(name, parent)
    local t = wm:CreateControl(name, parent, CT_CONTROL)
    t.cells = { MakeCell(name .. "F", t), MakeCell(name .. "B", t) }
    -- 1.4.7 (RustedHulk): stacked, front bar on top, back bar under it.
    t.cells[1]:SetAnchor(TOPLEFT, t, TOPLEFT, 0, 0)
    t.cells[2]:SetAnchor(BOTTOMLEFT, t, BOTTOMLEFT, 0, 0)
    t:SetHidden(true)
    return t
end

function UT:CreateDisplay()
    local tlw = wm:CreateTopLevelWindow(ADDON_NAME .. "_TLW")
    tlw:SetMouseEnabled(false)
    tlw:SetMovable(false)
    tlw:SetAnchorFill(GuiRoot)
    tlw:SetDrawTier(DT_HIGH) -- above the game's group frames (we hide it in menus ourselves)
    self.tlw = tlw
    self.pills = {}
    self.twins = {}
    for i = 1, MAX_GROUP do
        self.pills[i] = MakePill(ADDON_NAME .. "_Pill" .. i, tlw)
        self.twins[i] = MakeTwin(ADDON_NAME .. "_Twin" .. i, tlw)
    end
end

-- The game's frame control for a group member, or nil.
-- The coloured health bar inside a member's game frame, or nil.
local function HealthBarControl(tag)
    local uf = UNIT_FRAMES and UNIT_FRAMES.GetFrame and UNIT_FRAMES:GetFrame(tag)
    local bar = uf and uf.healthBar
    local c = bar and bar.barControls and bar.barControls[1]
    if c and not c:IsHidden() then return c end
    return nil
end

local function GameFrame(tag)
    local uf = UNIT_FRAMES and UNIT_FRAMES.GetFrame and UNIT_FRAMES:GetFrame(tag)
    if not uf or not uf.frame then return nil end
    if uf.IsHidden and uf:IsHidden() then return nil end
    if uf.frame:IsHidden() then return nil end
    return uf.frame
end

function UT:InPvPZone()
    local inAvA = IsPlayerInAvAWorld and IsPlayerInAvAWorld() or false
    local inBG  = IsActiveWorldBattleground and IsActiveWorldBattleground() or false
    return inAvA or inBG
end

function UT:Showing()
    if not self:MasterOn() or not self.sv.enabled then return false end
    if not IsUnitGrouped("player") then return false end
    if self.sv.pvpOnly and not self:InPvPZone() then return false end
    return HudUp()
end

function UT:FlagMissing()
    local mode = self.sv.flagMode
    if mode == "off" then return false end
    if mode == "all" then return true end
    return IsUnitGroupLeader("player")
end

local function CellsFromBars(b)
    local cells = b.cells
    if not cells then cells = { {}, {} }; b.cells = cells end
    for i = 1, 2 do
        local cost = b[i].cost or 0
        local pct = cost > 0 and math.min(100, math.floor((b.points or 0) * 100 / cost)) or 0
        local c = cells[i]
        c.id, c.pct, c.ready, c.dim = b[i].id or 0, pct, cost > 0 and (b.points or 0) >= cost, b.active ~= i
    end
    return cells
end

-- One player: "twin" with two cells, "missing", or nil (hide).
function UT:StateFor(tag, t)
    local name = GetUnitDisplayName(tag)
    local cells
    if AreUnitsEqual and AreUnitsEqual(tag, "player") or name == GetDisplayName() then
        cells = CellsFromBars(self:MyBars())
    else
        local d = self.data[name]
        if d and t - d.t <= STALE_S then
            if d.bars then
                cells = CellsFromBars(d.bars)
            else
                -- Older Bad Batch: only the bar in use is known.
                cells = d.oldCells
                if not cells then cells = { {}, { unknown = true } }; d.oldCells = cells end
                cells[1].id, cells[1].pct, cells[1].ready = d.id or 0, d.pct, d.full
            end
        end
    end
    if not cells then
        if not IsUnitOnline(tag) then return nil end
        if self.groupedSince and t - self.groupedSince < GRACE_S then return nil end
        return nil -- 1.4.7: no icons = no Bad Batch (Get BB pill removed, RustedHulk)
    end
    return "twin", cells
end

-- 1.4.5 (RustedHulk): the player's name stops before the ult icons instead
-- of running under them. Keeps the name's first anchor (the game's or Bars'),
-- and makes its right edge the icons' left edge.
function UT:FitName(tag, twin)
    local uf = UNIT_FRAMES and UNIT_FRAMES.GetFrame and UNIT_FRAMES:GetFrame(tag)
    local name = uf and (uf.nameLabel or (uf.frame and uf.frame:GetNamedChild("Name")))
    if not name then return end
    local ok1, point, rel, relPoint, ox, oy = name:GetAnchor(0)
    local ok2, _, rel2 = name:GetAnchor(1)
    if not ok1 or (ok2 and rel2 == twin) then return end
    name:ClearAnchors()
    name:SetAnchor(point, rel, relPoint, ox, oy)
    name:SetAnchor(RIGHT, twin, LEFT, -4, 0, ANCHOR_CONSTRAINS_X)
    self.fitted = self.fitted or {}
    self.fitted[name] = uf.frame
end

-- Gives names their right edge back when the icons go away.
function UT:UnfitNames(keep)
    if not self.fitted then return end
    for name, frame in pairs(self.fitted) do
        if not keep[name] then
            local ok1, point, rel, relPoint, ox, oy = name:GetAnchor(0)
            if ok1 then
                name:ClearAnchors()
                name:SetAnchor(point, rel, relPoint, ox, oy)
                name:SetAnchor(RIGHT, frame, RIGHT, -34, 0, ANCHOR_CONSTRAINS_X)
            end
            self.fitted[name] = nil
        end
    end
end

local NONE = {}
local used, keepNames = {}, {} -- refilled on each draw
function UT:Render()
    if not self.tlw then return end
    local show = self:Showing()
    self.tlw:SetHidden(not show)
    if not show then self:UnfitNames(NONE); return end
    local t = Now()
    local large = LargeGroup()
    for k in pairs(used) do used[k] = nil end
    for k in pairs(keepNames) do keepNames[k] = nil end
    for i = 1, GetGroupSize() do
        local tag = GetGroupUnitTagByIndex(i)
        local pill, twin = self.pills[i], self.twins[i]
        if pill then
            local frame = tag and GameFrame(tag)
            local state, cells
            if frame then state, cells = self:StateFor(tag, t) end
            local far = IsUnitInGroupSupportRange and not IsUnitInGroupSupportRange(tag)
            local alpha = ((tag and IsUnitDead(tag)) or far) and FADE or 1
            if state == "twin" then
                pill:SetHidden(true)
                -- 1.4.7 (RustedHulk, mockup round 6): two square icons stacked
                -- just after the bar, together exactly as tall as the bar.
                -- Heights are read on screen (GetHeight includes the scale).
                -- 1.5.7 (RustedHulk): match the coloured health bar, not the
                -- frame around it (the frame has a border, so the pair stood
                -- out above and below the bar).
                local hb = HealthBarControl(tag) or frame
                local top, bottom = hb:GetTop(), hb:GetBottom()
                local h = (type(top) == "number" and type(bottom) == "number") and (bottom - top) or 0
                if h <= 0 then hb = frame; h = tonumber(frame:GetHeight()) or 40 end
                h = math.floor(h + 0.5)
                local dx = 0
                if hb ~= frame then dx = math.max(0, (frame:GetRight() or 0) - (hb:GetRight() or 0)) end
                -- 1.5.1 Ult icons "Large": side by side, each as tall as the bar.
                local large2 = self.sv.iconStyle == "large"
                local size = large2 and h or math.max(8, math.floor((h - STACK_GAP) / 2))
                if twin.anchoredTo ~= hb or twin.size ~= size or twin.style ~= large2 or twin.h ~= h then
                    twin:ClearAnchors()
                    twin:SetAnchor(TOPLEFT, hb, TOPRIGHT, STACK_AFTER + dx, 0)
                    local c1, c2 = twin.cells[1], twin.cells[2]
                    c2:ClearAnchors()
                    if large2 then
                        twin:SetDimensions(size * 2 + STACK_GAP, h)
                        c2:SetAnchor(TOPLEFT, c1, TOPRIGHT, STACK_GAP, 0)
                    else
                        twin:SetDimensions(size, h)
                        c2:SetAnchor(BOTTOMLEFT, twin, BOTTOMLEFT, 0, 0)
                    end
                    twin.anchoredTo, twin.size, twin.style, twin.h = hb, size, large2, h
                end
                DrawCell(twin.cells[1], cells[1], size)
                DrawCell(twin.cells[2], cells[2], size)
                twin:SetAlpha(alpha)
                twin:SetHidden(false)
                used[i] = true
            elseif state == "missing" then
                twin:SetHidden(true)
                local s = large and INSIDE_SCALE or 1
                if pill.anchoredTo ~= frame or pill.anchoredInside ~= large then
                    pill:ClearAnchors()
                    if large then
                        pill:SetAnchor(RIGHT, frame, RIGHT, -INSIDE_PAD / s, 0)
                    else
                        pill:SetAnchor(LEFT, frame, RIGHT, GAP / s, 0)
                    end
                    pill.anchoredTo, pill.anchoredInside = frame, large
                end
                pill:SetScale(s)
                pill:SetAlpha(alpha)
                pill:Fill(C_RUST)
                pill.check:SetHidden(true)
                pill.text:SetHidden(false)
                pill.text:SetText("Get BB")
                Paint(pill.text, C_TEXT)
                pill:SetHidden(false)
                used[i] = true
            else
                pill:SetHidden(true); twin:SetHidden(true)
            end
        end
    end
    for i = 1, MAX_GROUP do
        if not used[i] then self.pills[i]:SetHidden(true); self.twins[i]:SetHidden(true) end
    end
    self:UnfitNames(keepNames)
end

function UT:Unanchor()
    for _, p in ipairs(self.pills or {}) do p.anchoredTo = nil end
    for _, p in ipairs(self.twins or {}) do p.anchoredTo = nil end
end

function UT:Tick()
    local grouped = IsUnitGrouped("player")
    if grouped and not self.groupedSince then self.groupedSince = Now() end
    if not grouped then self.groupedSince = nil end
    self:MaybeSend()
    local ok, err = pcall(self.LayoutSmall, self)
    if not ok then self.lastError = "Small group: " .. tostring(err) end
    ok, err = pcall(self.LayoutColumns, self)
    if not ok then self.lastError = "Columns: " .. tostring(err) end
    self:Render()
end

---------------------------------------------------------------------------
-- 1.0.7 Large-group bars for small groups (RustedHulk asked for it)
--
-- The game picks its group-frame look in unitframes.lua (ESOUI source, Nov
-- 2026): every choice is "UNIT_FRAMES:GetCombinedGroupSize() >
-- STANDARD_GROUP_SIZE_THRESHOLD (4)" -> slim raid bars in two columns, else
-- the tall small-group cards. We give the UNIT_FRAMES object its own
-- GetCombinedGroupSize that adds 3 while you're in a group, so 2-4 players
-- count as "large". It stays strictly increasing (2->5 ... 12->15) so the
-- game still notices people leaving and rebuilds the frames properly.
-- Only the unit frames code calls this method; GetGroupSize() is untouched.
-- GUESS: assigning a field on UNIT_FRAMES is allowed on PS5 (it's a plain
-- Lua table, not a protected function).
---------------------------------------------------------------------------

local BIG_BARS_OFFSET = 3

local function BigBarsWanted()
    local sv = UT.sv
    if not (sv and sv.bigBars) then return false end
    return not (BadBatch and BadBatch.IsEnabled) or BadBatch:IsEnabled()
end

local function BigBarsSize(self)
    local n = (self.groupSize or 0) + (self.companionGroupSize or 0)
    if (self.groupSize or 0) >= 2 then n = n + BIG_BARS_OFFSET end
    return n
end

-- Swap the method in or out, then make the game rebuild its group frames now.
function UT:ApplyBigBars()
    local uf = UNIT_FRAMES
    if not (uf and ZO_UnitFrames_Manager and ZO_UnitFrames_Manager.GetCombinedGroupSize) then
        self.bigBarsStatus = "game frames not found"
        return
    end
    local want = BigBarsWanted()
    local has = rawget(uf, "GetCombinedGroupSize") == BigBarsSize
    if want == has then
        self.bigBarsStatus = want and "on" or "off"
        return
    end
    local ok, err = pcall(function()
        local realSize = uf.groupSize
        uf.GetCombinedGroupSize = want and BigBarsSize or nil
        -- The game rebuilds everything when the group flips between small and
        -- large. Pretend the old size was the other kind, mark the group dirty
        -- and run the game's own update once.
        if IsUnitGrouped("player") and (realSize or 0) >= 2 then
            uf.groupSize = want and 0 or 99
            uf:SetGroupIndexDirty(1)
            if ZO_UnitFrames_OnUpdate then ZO_UnitFrames_OnUpdate() end
            if uf.groupSize ~= realSize then uf.groupSize = GetGroupSize() end
        end
        if uf.UpdateGroupAnchorFrames then uf:UpdateGroupAnchorFrames() end
    end)
    if ok then
        self.bigBarsStatus = want and "on" or "off"
    else
        self.bigBarsStatus = "error"
        self.lastError = "Big bars: " .. tostring(err)
        if rawget(uf, "GetCombinedGroupSize") == BigBarsSize and not want then uf.GetCombinedGroupSize = nil end
    end
    self:Unanchor()
end

---------------------------------------------------------------------------
-- 1.4.3 Small groups (2-4) look like the large-group bars, just bigger
-- (RustedHulk, after player feedback): the slim frames at "Small group size"
-- (default 135%) in ONE column, top left where the game puts column 1.
-- Leader first follows the Bars setting. 5+ players: the game's own
-- two-column layout at normal size.
-- GUESS: SetScale on the game's raid frame controls is allowed on PS5, and
-- anchoring TOPLEFT to TOPLEFT keeps a scaled frame's corner in place.
---------------------------------------------------------------------------

local SMALL_GAP = 2

-- 1.5.7 (PS5 photo, RustedHulk, group of 3 with big shields): the shield on
-- the group bars still drew wrong. Real causes, from the game's own code
-- (unitattributevisualizer/modules/powershield.lua + powershield.xml):
--   * Raid frames use ZO_PowerShieldBarRaidFrameOverlay, 45 tall on gamepad,
--     on a health bar only 38 tall, anchored by its LEFT / RIGHT points, so
--     it pokes out above and below the bar.
--   * ApplyValueToBar sizes it with GetWidth() and an anchor offset. On our
--     135% frames those two use different scales; 1.4.6-1.5.6 divided by a
--     scale that was counted twice, so the shield started about a quarter of
--     the way in (photo: 0.74 of the bar).
-- 1.5.9 (PS5 error in 1.5.7, RustedHulk): setting the pieces' status-bar
-- value fired the game's own value handlers, which errored (x65). So no
-- SetValue: we place each piece with anchors only.
-- Width rule worked out from the two PS5 photos: GetWidth() on a piece of a
-- frame we scaled already includes that scale once, and anchor offsets are
-- scaled once, so the bar's own width in offset units = GetWidth() / the
-- frame's scale (Small group size, 135% default). 1.4.6-1.5.6 divided by the
-- scale twice (the shield came out 0.74 of the bar). Top and bottom are
-- pinned to the bar, so the piece is exactly as tall as the bar.
-- Colours: see Bars (Bars:StyleShield).
local RAID_SHIELD_TEMPLATE = "ZO_PowerShieldBarRaidFrameOverlay"

local function FillOver(control, bar, pct, frameScale)
    local w = (bar:GetWidth() or 0) / frameScale
    local off = w * (1 - pct)
    control:ClearAnchors()
    control:SetAnchor(TOPLEFT, bar, TOPLEFT, 0, 0)
    control:SetAnchor(BOTTOMRIGHT, bar, BOTTOMRIGHT, -off, 0)
end

function UT:FixShield(module, attributeBar, barInfo, leftControl, rightControl, value)
    local layout = module and module.layoutData
    if not (layout and layout.barLeftOverlayTemplate == RAID_SHIELD_TEMPLATE) then return end
    if rightControl or not leftControl or leftControl:IsHidden() then return end
    local bar = attributeBar and attributeBar.barControls and attributeBar.barControls[1]
    local maxV = barInfo and barInfo.attributeMax or 0
    if not bar or maxV <= 0 then return end
    -- the scale we put on this member's frame (LayoutSmall), else 1
    local fs
    local tag = module.GetUnitTag and module:GetUnitTag()
    local uf = tag and UNIT_FRAMES and UNIT_FRAMES.GetFrame and UNIT_FRAMES:GetFrame(tag)
    if uf and uf.frame and uf.frame.GetScale then fs = tonumber(uf.frame:GetScale()) end
    if not fs or fs <= 0 then fs = self:SmallLayoutScale() or 1 end
    FillOver(leftControl, bar, zo_clamp(value / maxV, 0, 1), fs)
end

function UT:PatchShieldOverlay()
    local M = ZO_UnitVisualizer_PowerShieldModule
    if self.shieldPatched or not (M and M.ApplyValueToBar) then return end
    local original = M.ApplyValueToBar
    M.ApplyValueToBar = function(module, attributeBar, barInfo, leftControl, rightControl, value, ...)
        original(module, attributeBar, barInfo, leftControl, rightControl, value, ...)
        local ok, err = pcall(UT.FixShield, UT, module, attributeBar, barInfo, leftControl, rightControl, value)
        if not ok then UT.lastError = "Shield fix: " .. tostring(err) end
    end
    self.shieldPatched = true
end

local function SmallLayoutScaleNow(self)
    if not BigBarsWanted() then return nil end
    if rawget(UNIT_FRAMES or {}, "GetCombinedGroupSize") ~= BigBarsSize then return nil end
    local n = GetGroupSize and GetGroupSize() or 0
    if n < 2 or n > (STANDARD_GROUP_SIZE_THRESHOLD or 4) then return nil end
    return zo_clamp(tonumber(self.sv.smallSize) or 135, 100, 150) / 100
end

-- 1.6.3 (PS5 photo, RustedHulk: bars flashed back to normal size and two
-- columns for a moment): a single odd group-size reading switched the small
-- layout off for a tick. Now it only switches off after it has been off for
-- SMALL_OFF_DELAY seconds in a row; turning on and size changes are instant.
-- Turning the setting (or the master switch) off still acts at once.
local SMALL_OFF_DELAY = 2

function UT:SmallLayoutScale()
    local scale = SmallLayoutScaleNow(self)
    local t = Now()
    if scale then
        self.smallSeen, self.smallSeenScale = t, scale
        return scale
    end
    if self.smallSeen and BigBarsWanted() and t - self.smallSeen < SMALL_OFF_DELAY then
        return self.smallSeenScale
    end
    self.smallSeen = nil
    return nil
end

-- 1.6.3 (PS5 photos, RustedHulk: flicker, worst on a mount): when a group
-- member streams in or out of your area (EVENT_UNIT_CREATED / DESTROYED, all
-- the time while riding) the game marks the group dirty and, on its next
-- frame, ZO_UnitFrames_OnUpdate re-anchors the bars to its own two-column
-- grid (unitframes.lua CreateGroupsAfter -> CreateFrame -> SetAnchor). Our
-- 250 ms tick put them back, so the game's layout flashed up. We now run our
-- layout straight after the game's, in the same frame, so it never shows.
-- A full rebuild on EVENT_GROUP_UPDATE runs inside the event, so our own
-- EVENT_GROUP_UPDATE handler (registered after the game's) relayouts too.
-- GUESS: replacing the global ZO_UnitFrames_OnUpdate is allowed on PS5 (the
-- frame's XML OnUpdate looks it up by name each frame; not a private API).
function UT:Relayout()
    local ok, err = pcall(self.LayoutSmall, self)
    if not ok then self.lastError = "Small group: " .. tostring(err) end
    ok, err = pcall(self.LayoutColumns, self)
    if not ok then self.lastError = "Columns: " .. tostring(err) end
    if Bars and Bars.sv then
        if Bars.ApplyGroup then pcall(Bars.ApplyGroup, Bars) end
        if Bars.OrderGroup then pcall(Bars.OrderGroup, Bars) end
    end
    self:Unanchor()
    ok, err = pcall(self.Render, self)
    if not ok then self.lastError = "Relayout: " .. tostring(err) end
    self.relayouts = (self.relayouts or 0) + 1
end

function UT:HookFrameUpdates()
    if self.ufHooked or type(ZO_UnitFrames_OnUpdate) ~= "function" then return end
    local original = ZO_UnitFrames_OnUpdate
    ZO_UnitFrames_OnUpdate = function(...)
        local uf = UNIT_FRAMES
        local dirty = uf and uf.GetIsDirty and uf:GetIsDirty()
        original(...)
        if dirty then UT:Relayout() end
    end
    self.ufHooked = true
end

local groupTags = {} -- refilled on each call
local function GroupTags()
    local tags = groupTags
    for i = #tags, 1, -1 do tags[i] = nil end
    for i = 1, GetGroupSize() do
        local tag = GetGroupUnitTagByIndex(i)
        if tag then tags[#tags + 1] = tag end
    end
    local leaderFirst = Bars and Bars.sv and Bars.GroupOn and Bars:GroupOn() and Bars.sv.leaderFirst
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
    return tags
end

local function SetAnchorIfNew(frame, target, relPoint, y)
    local _, point, rel, rp, ox, oy = frame:GetAnchor(0)
    if point ~= TOPLEFT or rel ~= target or rp ~= relPoint or ox ~= 0 or oy ~= y or frame:GetAnchor(1) then
        frame:ClearAnchors()
        frame:SetAnchor(TOPLEFT, target, relPoint, 0, y)
        return true
    end
end

function UT:LayoutSmall()
    local uf = UNIT_FRAMES
    if not (uf and uf.raidFrames) then return end
    local scale = self:SmallLayoutScale()
    if scale then
        local prev
        local first = _G["ZO_LargeGroupAnchorFrame1"]
        for _, tag in ipairs(GroupTags()) do
            local fo = uf.raidFrames[tag]
            local frame = fo and fo.frame
            if frame then
                if math.abs((frame:GetScale() or 1) - scale) > 0.001 then frame:SetScale(scale); self:Unanchor() end
                if prev then
                    SetAnchorIfNew(frame, prev, BOTTOMLEFT, SMALL_GAP)
                elseif first then
                    SetAnchorIfNew(frame, first, TOPLEFT, 0)
                end
                prev = frame
            end
        end
        if self.smallOn ~= scale then
            self.smallStatus = string.format("on, %d%%, one column", math.floor(scale * 100 + 0.5))
        end
        self.smallOn = scale
    elseif self.smallOn then
        -- Back to normal size and the game's two-column grid.
        for _, fo in pairs(uf.raidFrames) do
            if fo.frame and fo.frame.SetScale then fo.frame:SetScale(1) end
        end
        local slot = 0
        for _, tag in ipairs(GroupTags()) do
            local fo = uf.raidFrames[tag]
            if fo and fo.frame then
                slot = slot + 1
                local target = _G["ZO_LargeGroupAnchorFrame" .. ((slot - 1) % 2 + 1)]
                if target then SetAnchorIfNew(fo.frame, target, TOPLEFT, math.floor((slot - 1) / 2) * 42) end
            end
        end
        self:Unanchor()
        self.smallOn = nil
        self.smallStatus = "off"
    else
        self.smallStatus = "off"
    end
end

-- 1.4.7: in a large group the icons sit after each bar, so the right column
-- of bars moves right by one icon width plus gaps; put back when no icons.
-- GUESS: re-anchoring ZO_LargeGroupAnchorFrame2 is allowed on PS5 and the
-- game doesn't move it back between our checks.
local function ColumnShift()
    -- minimal: one 19 icon + 3 gap; large: two 40 icons + 1 + 3 gap
    return (UT.sv and UT.sv.iconStyle == "large") and 84 or 22
end

function UT:LayoutColumns()
    local a1, a2 = _G["ZO_LargeGroupAnchorFrame1"], _G["ZO_LargeGroupAnchorFrame2"]
    if not (a1 and a2) then return end
    local want = self:Showing() and LargeGroup() and not self:SmallLayoutScale()
    if want then
        if not self.col2Home then
            local ok, point, rel, relPoint, ox, oy = a2:GetAnchor(0)
            if not ok then return end
            self.col2Home = { point, rel, relPoint, ox, oy }
            self.col2Left = (a2:GetLeft() or 0) - (a1:GetLeft() or 0)
        end
        local ok, point, rel, relPoint, ox, oy = a2:GetAnchor(0)
        local x = (self.col2Left or 211) + ColumnShift()
        if not (ok and point == TOPLEFT and rel == a1 and relPoint == TOPLEFT and ox == x and oy == 0) then
            a2:ClearAnchors()
            a2:SetAnchor(TOPLEFT, a1, TOPLEFT, x, 0)
            self:Unanchor()
        end
        if self.columnShown ~= ColumnShift() then
            self.columnShown = ColumnShift()
            self.columnStatus = "right column moved " .. self.columnShown
        end
    elseif self.col2Home then
        local h = self.col2Home
        a2:ClearAnchors()
        a2:SetAnchor(h[1], h[2], h[3], h[4], h[5])
        self.col2Home, self.col2Left = nil, nil
        self:Unanchor()
        self.columnStatus, self.columnShown = "normal", nil
    end
end

---------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------

function UT:RegisterEvents()
    local em = EVENT_MANAGER
    if BadBatch and BadBatch.OnEnabledChanged then BadBatch:OnEnabledChanged(function() self:ApplyBigBars(); self:Render() end) end

    em:RegisterForEvent(ADDON_NAME, EVENT_PLAYER_ACTIVATED, function()
        -- Every add-on has loaded by now, so a library that wants the
        -- broadcast key has already taken it. Ask only if it's free.
        self:ClaimKey()
        self.lastSent = nil
        self:ApplyBigBars()
        self:Render()
    end)

    if EVENT_GROUP_ADD_ON_DATA_RECEIVED then
        em:RegisterForEvent(ADDON_NAME .. "_Data", EVENT_GROUP_ADD_ON_DATA_RECEIVED,
            function(_, senderTag, d1, d2, d3, d4, d5, d6) self:OnData(senderTag, d1, d2, d3, d4, d5, d6) end)
        self.receiving = true
    end

    -- Someone joined or left: start the "Get BB" grace period again.
    local function Roster()
        self.groupedSince = IsUnitGrouped("player") and Now() or nil
        self:Unanchor()
        self.lastSent = nil -- tell the new member about us soon
    end
    if EVENT_GROUP_MEMBER_JOINED then em:RegisterForEvent(ADDON_NAME .. "_Join", EVENT_GROUP_MEMBER_JOINED, Roster) end
    if EVENT_GROUP_MEMBER_LEFT then em:RegisterForEvent(ADDON_NAME .. "_Left", EVENT_GROUP_MEMBER_LEFT, Roster) end
    if EVENT_GROUP_UPDATE then em:RegisterForEvent(ADDON_NAME .. "_Upd", EVENT_GROUP_UPDATE, function()
        self:Relayout() -- 1.6.3: the game just rebuilt the bars; fix them this frame
    end) end

    if SCENE_MANAGER and SCENE_MANAGER.RegisterCallback then
        SCENE_MANAGER:RegisterCallback("SceneStateChanged", function() self:Render() end)
    end
    em:RegisterForUpdate(ADDON_NAME .. "_Tick", TICK_MS, function()
        local ok, err = pcall(self.Tick, self)
        if not ok then self.lastError = tostring(err) end
    end)
end

---------------------------------------------------------------------------
-- Settings (Bad Batch menu)
---------------------------------------------------------------------------

function UT:SendersText()
    if not IsUnitGrouped("player") then return "not in a group" end
    local t, have, total, missing = Now(), 1, 0, {}
    for i = 1, GetGroupSize() do
        local tag = GetGroupUnitTagByIndex(i)
        local name = tag and GetUnitDisplayName(tag)
        if name and name ~= GetDisplayName() then
            total = total + 1
            local d = self.data[name]
            if d and t - d.t <= STALE_S then have = have + 1 else missing[#missing + 1] = name end
        end
    end
    local s = string.format("%d of %d", have, total + 1)
    if #missing > 0 then s = s .. " · missing: " .. table.concat(missing, ", ") end
    return s
end

-- Players sending ult data, for the menu tile: have, total, missing names.
function UT:SenderCounts()
    if not IsUnitGrouped("player") then return nil end
    local t, have, total, missing = Now(), 1, 1, {}
    for i = 1, GetGroupSize() do
        local tag = GetGroupUnitTagByIndex(i)
        local name = tag and GetUnitDisplayName(tag)
        if name and name ~= GetDisplayName() then
            total = total + 1
            local d = self.data[name]
            if d and t - d.t <= STALE_S then have = have + 1 else missing[#missing + 1] = name end
        end
    end
    return have, total, missing
end

function UT:RegisterBadBatchMenu()
    if not (BadBatch and BadBatch.RegisterTool) then return end
    local sv, def = self.sv, self.defaults
    local function Off() return not sv.enabled end

    BadBatch:RegisterTool({
        id = "ulttracker",
        icon = TEX_ICON,
        name = "Ult Tracker",
        order = 60,
        isOn = function() return sv.enabled end,
        description = "Shows both ultimates of each group member, front bar over back bar, just after their group bar. Icons fill as they charge and get a gold edge when ready.",
        pages = {
            {
                name = "Tracker",
                description = "Front and back bar ults after each player's group bar. No icons means they don't have The Bad Batch; ? means an older version.",
                options = {
                    { type = "toggle", label = "Enabled", default = def.enabled,
                      tooltip = "Shows two ult icons just after each group member's bar, front bar on top, back bar below. They fill as they charge, get a gold edge when ready, and the bar not in use is dimmed until ready. No icons means that player doesn't run The Bad Batch.",
                      get = function() return sv.enabled end,
                      set = function(v) sv.enabled = v; self:Render() end },
                    { type = "toggle", label = "Share my ult", default = def.share,
                      tooltip = "Sends your ult charge to your group so their Bad Batch can show it. Works even with the icons turned off.",
                      get = function() return sv.share end,
                      set = function(v) sv.share = v end },
                    { type = "choice", label = "Ult icons", default = def.iconStyle,
                      tooltip = "Minimal: the two icons stacked after the bar, together as tall as it. Large: the two icons side by side after the bar, each as tall as it.",
                      choices = {
                          { name = "Minimal", data = "minimal" },
                          { name = "Large", data = "large" },
                      },
                      get = function() return sv.iconStyle end,
                      set = function(v) sv.iconStyle = v; self:Tick() end,
                      disabled = Off },
                    { type = "toggle", label = "Large group bars", default = def.bigBars,
                      tooltip = "Uses the slim large-group bars for groups of 2 to 4 as well, bigger and in one column. Works even with the ult icons turned off.",
                      get = function() return sv.bigBars end,
                      set = function(v) sv.bigBars = v; self:ApplyBigBars(); self:Tick() end },
                    { type = "slider", label = "Small group size", default = def.smallSize, min = 100, max = 150, step = 5, unit = "%",
                      tooltip = "How big the bars are for a group of 2 to 4. They sit in one column. 5 or more players use the normal size.",
                      get = function() return sv.smallSize end,
                      set = function(v) sv.smallSize = v; self:Tick() end,
                      disabled = function() return not sv.bigBars end },
                    { type = "toggle", label = "Only in PvP zones", default = def.pvpOnly,
                      tooltip = "Shows the pills only in Cyrodiil, Imperial City and battlegrounds. Sharing works everywhere.",
                      get = function() return sv.pvpOnly end,
                      set = function(v) sv.pvpOnly = v; self:Render() end,
                      disabled = Off },
                    -- Info footer
                    { type = "info", label = "Sharing", diag = true, value = function()
                        return self.keyStatus or "Starting..." end },
                    { type = "info", label = "Sending", diag = true, value = function() return self:SendersText() end },
                    { type = "info", label = "My ult", diag = true, value = function()
                        local b = self:MyBars()
                        return string.format("%d points, front %d (cost %d), back %d (cost %d), using %s",
                            b.points, b[1].id, b[1].cost, b[2].id, b[2].cost, b.active == 2 and "back" or "front") end },
                    { type = "info", label = "Sent / received", diag = true, value = function()
                        return string.format("%d / %d (packets seen %d, last result %s)", self.sentCount or 0,
                            self.ourPackets or 0, self.packetsSeen or 0, tostring(self.lastResult or "-")) end },
                    { type = "info", label = "Large group bars", diag = true, value = function()
                        return self.bigBarsStatus or "not applied yet" end },
                    { type = "info", label = "Small group layout", diag = true, value = function()
                        return (self.smallStatus or "not applied yet") .. string.format(" (hook %s, %d quick fixes)",
                            self.ufHooked and "on" or "off", self.relayouts or 0) end },
                    { type = "info", label = "Large group columns", diag = true, value = function()
                        return self.columnStatus or "normal" end },
                    { type = "info", label = "Both bars from", diag = true, value = function()
                        return string.format("%d packets (older Bad Batch shows ?)", self.twinPackets or 0) end },
                    { type = "info", label = "Last error", diag = true, value = function() return self.lastError or "none" end },
                },
            },
        },
    })
end

---------------------------------------------------------------------------
-- Init
---------------------------------------------------------------------------

function UT:Initialize()
    self.sv = ZO_SavedVars:NewAccountWide("UltTracker_SV", SV_VERSION, nil, self.defaults)
    local sv = self.sv
    if sv.flagMode ~= "crown" and sv.flagMode ~= "all" and sv.flagMode ~= "off" then sv.flagMode = self.defaults.flagMode end
    if sv.place ~= "auto" and sv.place ~= "inside" and sv.place ~= "beside" then sv.place = "auto" end
    sv.scale = zo_clamp(tonumber(sv.scale) or self.defaults.scale, 60, 150)
    if sv.iconStyle ~= "minimal" and sv.iconStyle ~= "large" then sv.iconStyle = "minimal" end
    sv.smallSize = zo_clamp(tonumber(sv.smallSize) or self.defaults.smallSize, 100, 150)

    self:CreateDisplay()
    self:RegisterBadBatchMenu()
    self:RegisterEvents()
    self:ApplyBigBars()
    local ok, err = pcall(self.PatchShieldOverlay, self)
    if not ok then self.lastError = "Shield fix: " .. tostring(err) end
    ok, err = pcall(self.HookFrameUpdates, self)
    if not ok then self.lastError = "Frame hook: " .. tostring(err) end
end

local HOST_ADDON = "BadBatch"

EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_ADD_ON_LOADED, function(_, addonName)
    if addonName ~= HOST_ADDON then return end
    EVENT_MANAGER:UnregisterForEvent(ADDON_NAME, EVENT_ADD_ON_LOADED)
    UT:Initialize()
end)
