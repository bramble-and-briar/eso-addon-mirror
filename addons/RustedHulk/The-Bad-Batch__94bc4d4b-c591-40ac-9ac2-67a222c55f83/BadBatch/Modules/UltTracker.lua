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
      flags bit 0 = ult is full. data2 = ultimate ability id (unused yet).

    Lines marked "GUESS:" are not confirmed in game yet.
]]

local ADDON_NAME = "BadBatch_UltTracker"

UltTracker = UltTracker or {}
local UT = UltTracker

UT.name        = ADDON_NAME
UT.displayName = "Ult Tracker"
UT.version     = "1.4.2"

local SV_VERSION = 1

local TEX_ICON   = "BadBatch/textures/bb_ult.dds"
local TEX_CHECK  = "BadBatch/textures/bb_check.dds"
local TEX_CIRCLE = "BadBatch/textures/bb_circle.dds"

local MAGIC     = 0xBB
local PROTOCOL  = 1
local FLAG_FULL = 1

local TICK_MS        = 250    -- display refresh + send check
local HEARTBEAT_S    = 8      -- resend even if nothing changed, so others know we're here
local STALE_S        = 40     -- no packet for this long = treat as not installed
local GRACE_S        = 25     -- don't flag "Get BB" until we've been grouped this long
local MIN_STEP       = 5      -- resend early when the % moved this much

local MAX_GROUP = 12

UT.defaults = {
    enabled  = true,      -- show the pills
    share    = true,      -- send my own charge to the group
    flagMode = "off",     -- who sees "Get BB": "crown", "all" or "off" (0.8.3 first-time default: off)
    pvpOnly  = true,      -- show only in Cyrodiil, Imperial City and battlegrounds
    scale    = 100,       -- % size of the pills
    place    = "inside",  -- "auto", "inside" or "beside" the game's frame (0.6.5; 0.8.3 first-time default: inside)
    bigBars  = true,      -- 1.0.7: use the large-group bar look for groups of 2-4 too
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

function UT:MasterOn()
    return not (BadBatch and BadBatch.IsEnabled) or BadBatch:IsEnabled()
end

function UT:MaybeSend()
    if not self.authKey or not self.sv.share or not self:MasterOn() then return end
    if not IsUnitGrouped("player") then return end
    local pct, full, abilityId = self:MyUlt()
    local t = Now()
    local changed = self.lastPct == nil or full ~= self.lastFull or math.abs(pct - self.lastPct) >= MIN_STEP
    if not changed and self.lastSent and t - self.lastSent < HEARTBEAT_S then return end
    if GetGroupAddOnDataBroadcastCooldownRemainingMS and GetGroupAddOnDataBroadcastCooldownRemainingMS() > 0 then return end
    local ok, result = pcall(BroadcastAddOnDataToGroup, self.authKey, self:Pack(pct, full), abilityId or 0)
    self.lastResult = ok and result or ("error " .. tostring(result))
    if ok and (result == nil or result == GROUP_ADD_ON_DATA_BROADCAST_RESULT_SUCCESS) then
        self.lastPct, self.lastFull, self.lastSent = pct, full, t
        self.sentCount = (self.sentCount or 0) + 1
    end
end

-- EVENT_GROUP_ADD_ON_DATA_RECEIVED (senderTag, data1 .. data8)
function UT:OnData(senderTag, d1)
    self.packetsSeen = (self.packetsSeen or 0) + 1
    local pct, full = self:Unpack(d1)
    if not pct then return end
    local name = senderTag and GetUnitDisplayName(senderTag)
    if not name or name == "" or name == GetDisplayName() then return end
    self.data[name] = { pct = pct, full = full, t = Now() }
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

function UT:CreateDisplay()
    local tlw = wm:CreateTopLevelWindow(ADDON_NAME .. "_TLW")
    tlw:SetMouseEnabled(false)
    tlw:SetMovable(false)
    tlw:SetAnchorFill(GuiRoot)
    tlw:SetDrawTier(DT_HIGH) -- above the game's group frames (we hide it in menus ourselves)
    self.tlw = tlw
    self.pills = {}
    for i = 1, MAX_GROUP do
        self.pills[i] = MakePill(ADDON_NAME .. "_Pill" .. i, tlw)
    end
end

-- The game's frame control for a group member, or nil.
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

-- What one player's pill should say: "full", "pct", "dead", "missing" or nil (hide).
function UT:StateFor(tag, t)
    local name = GetUnitDisplayName(tag)
    local pct, full
    if AreUnitsEqual and AreUnitsEqual(tag, "player") or name == GetDisplayName() then
        pct, full = self:MyUlt()
    else
        local d = self.data[name]
        if d and t - d.t <= STALE_S then
            pct, full = d.pct, d.full
        end
    end
    if pct == nil then
        if not IsUnitOnline(tag) then return nil end
        if self.groupedSince and t - self.groupedSince < GRACE_S then return nil end
        return self:FlagMissing() and "missing" or nil
    end
    if IsUnitDead(tag) then return "dead", pct end
    return full and "full" or "pct", pct
end

function UT:Render()
    if not self.tlw then return end
    local show = self:Showing()
    self.tlw:SetHidden(not show)
    if not show then return end
    local t = Now()
    local scale = (self.sv.scale or 100) / 100
    local place = self.sv.place
    if place ~= "inside" and place ~= "beside" then place = LargeGroup() and "inside" or "beside" end
    local inside = place == "inside"
    local used = {}
    for i = 1, GetGroupSize() do
        local tag = GetGroupUnitTagByIndex(i)
        local pill = self.pills[i]
        if pill then
            local frame = tag and GameFrame(tag)
            local state, pct
            if frame then state, pct = self:StateFor(tag, t) end
            if not state then
                pill:SetHidden(true)
            else
                used[i] = true
                local s = inside and scale * INSIDE_SCALE or scale
                if pill.anchoredTo ~= frame or pill.anchoredInside ~= inside or pill.anchoredScale ~= s then
                    pill:ClearAnchors()
                    -- GUESS: anchor offsets scale with the control, so divide them back out.
                    if inside then
                        pill:SetAnchor(RIGHT, frame, RIGHT, -INSIDE_PAD / s, 0)
                    else
                        pill:SetAnchor(LEFT, frame, RIGHT, GAP / s, 0)
                    end
                    pill.anchoredTo, pill.anchoredInside, pill.anchoredScale = frame, inside, s
                end
                pill:SetScale(s)
                local far = IsUnitInGroupSupportRange and not IsUnitInGroupSupportRange(tag)
                pill:SetAlpha((state == "dead" or far) and FADE or 1)
                if state == "full" then
                    pill:Fill(C_GOLD)
                    pill.text:SetHidden(true)
                    pill.check:SetHidden(false)
                elseif state == "missing" then
                    pill:Fill(C_RUST)
                    pill.check:SetHidden(true)
                    pill.text:SetHidden(false)
                    pill.text:SetText("Get BB")
                    Paint(pill.text, C_TEXT)
                else
                    pill:Fill(C_BG)
                    pill.check:SetHidden(true)
                    pill.text:SetHidden(false)
                    if state == "dead" then
                        pill.text:SetText("DEAD")
                        Paint(pill.text, C_MUTED)
                    else
                        pill.text:SetText(string.format("%d%%", pct or 0))
                        Paint(pill.text, C_TEXT)
                    end
                end
                pill:SetHidden(false)
            end
        end
    end
    for i = 1, MAX_GROUP do
        if not used[i] then self.pills[i]:SetHidden(true) end
    end
end

function UT:Tick()
    local grouped = IsUnitGrouped("player")
    if grouped and not self.groupedSince then self.groupedSince = Now() end
    if not grouped then self.groupedSince = nil end
    self:MaybeSend()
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
    for _, p in ipairs(self.pills or {}) do p.anchoredTo = nil end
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
            function(_, senderTag, d1) self:OnData(senderTag, d1) end)
        self.receiving = true
    end

    -- Someone joined or left: start the "Get BB" grace period again.
    local function Roster()
        self.groupedSince = IsUnitGrouped("player") and Now() or nil
        for _, p in ipairs(self.pills) do p.anchoredTo = nil end
        self.lastSent = nil -- tell the new member about us soon
    end
    if EVENT_GROUP_MEMBER_JOINED then em:RegisterForEvent(ADDON_NAME .. "_Join", EVENT_GROUP_MEMBER_JOINED, Roster) end
    if EVENT_GROUP_MEMBER_LEFT then em:RegisterForEvent(ADDON_NAME .. "_Left", EVENT_GROUP_MEMBER_LEFT, Roster) end
    if EVENT_GROUP_UPDATE then em:RegisterForEvent(ADDON_NAME .. "_Upd", EVENT_GROUP_UPDATE, function()
        for _, p in ipairs(self.pills) do p.anchoredTo = nil end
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
        description = "Shows each group member's ultimate beside their group frame. Gold with a check means it's full.",
        pages = {
            {
                name = "Tracker",
                description = "Ult charge beside each player in the group list. Teammates need The Bad Batch too.",
                options = {
                    { type = "toggle", label = "Enabled", default = def.enabled,
                      tooltip = "Shows a pill beside each group member's frame: their ult %, or a gold check when it's full.",
                      get = function() return sv.enabled end,
                      set = function(v) sv.enabled = v; self:Render() end },
                    { type = "toggle", label = "Share my ult", default = def.share,
                      tooltip = "Sends your ult charge to your group so their Bad Batch can show it. Works even with the pills turned off.",
                      get = function() return sv.share end,
                      set = function(v) sv.share = v end },
                    { type = "choice", label = "Flag missing add-on", default = def.flagMode,
                      tooltip = "Who sees a rust Get BB pill on players who don't have The Bad Batch (no ult data from them).",
                      choices = {
                          { name = "Crown only", data = "crown" },
                          { name = "Everyone", data = "all" },
                          { name = "Off", data = "off" },
                      },
                      get = function() return sv.flagMode end,
                      set = function(v) sv.flagMode = v; self:Render() end,
                      disabled = Off },
                    { type = "choice", label = "Placement", default = def.place,
                      tooltip = "Where the pill sits. Auto puts it inside the right end of each frame in a large group (two columns of frames), and beside the frame in a group of 4 or fewer.",
                      choices = {
                          { name = "Auto", data = "auto" },
                          { name = "Inside frame", data = "inside" },
                          { name = "Beside frame", data = "beside" },
                      },
                      get = function() return sv.place end,
                      set = function(v) sv.place = v; self:Render() end,
                      disabled = Off },
                    { type = "slider", label = "Size", default = def.scale, min = 60, max = 150, step = 10, unit = "%",
                      tooltip = "How big the pills are.",
                      get = function() return sv.scale end,
                      set = function(v) sv.scale = v; self:Render() end,
                      disabled = Off },
                    { type = "toggle", label = "Large group bars", default = def.bigBars,
                      tooltip = "Uses the game's slim large-group bars (two columns, top left) for groups of 2 to 4 as well. Works even with the pills turned off.",
                      get = function() return sv.bigBars end,
                      set = function(v) sv.bigBars = v; self:ApplyBigBars(); self:Render() end },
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
                        local pct, full = self:MyUlt()
                        return full and "full" or (tostring(pct) .. "%") end },
                    { type = "info", label = "Sent / received", diag = true, value = function()
                        return string.format("%d / %d (packets seen %d, last result %s)", self.sentCount or 0,
                            self.ourPackets or 0, self.packetsSeen or 0, tostring(self.lastResult or "-")) end },
                    { type = "info", label = "Large group bars", diag = true, value = function()
                        return self.bigBarsStatus or "not applied yet" end },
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

    self:CreateDisplay()
    self:RegisterBadBatchMenu()
    self:RegisterEvents()
    self:ApplyBigBars()
end

local HOST_ADDON = "BadBatch"

EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_ADD_ON_LOADED, function(_, addonName)
    if addonName ~= HOST_ADDON then return end
    EVENT_MANAGER:UnregisterForEvent(ADDON_NAME, EVENT_ADD_ON_LOADED)
    UT:Initialize()
end)
