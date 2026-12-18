--[[
    K:D Counter
    Part of "The Bad Batch" PvP suite for The Elder Scrolls Online (PS5 / console), by RustedHulk.

    Counts your group's kills and deaths in PvP and shows them in a small
    "chip" on screen: crossed swords, kills, deaths and the K:D ratio, with
    an optional FPS and ping line under it.
    Reset from the Bad Batch menu (press twice to confirm).

    What the game lets add-ons see (Dec 2026, not yet confirmed in game):
      * Deaths: EVENT_UNIT_DEATH_STATE_CHANGED fires for you and for every
        group member, so group deaths are counted reliably.
      * Kills: EVENT_COMBAT_EVENT only gives full detail when YOU are the
        source or target, so a groupmate's killing blow on someone else is
        not visible there. Kills come from the Cyrodiil kill feed event
        (EVENT_PVP_KILL_FEED_DEATH), which names the killer and the victim by
        @account name. We count a kill when the killer is in your group.
        GUESS: how complete the kill feed is (range, settings) is unknown
        until tested; the Info footer shows how many feed events were seen.
      * A "kill" is a killing blow by someone in the group, not an assist.

    Lines marked "GUESS:" are not confirmed in game yet.
]]

local ADDON_NAME = "BadBatch_KDCounter"

KDCounter = KDCounter or {}
local KD = KDCounter

KD.name        = ADDON_NAME
KD.displayName = "K:D Counter"
KD.version     = "1.2.0"

local SV_VERSION = 1

local TEX_ICON   = "BadBatch/textures/bb_kd.dds"
local TEX_CIRCLE = "BadBatch/textures/bb_circle.dds"

local DEDUPE_SECONDS = 4   -- one death can arrive from two events (death state + kill feed)
local POP_SECONDS    = 2
local CONFIRM_MS     = 3000

KD.defaults = {
    enabled   = true,
    countMode = "group",   -- "group" or "me"
    autoReset = "never",   -- "never", "leave" (leaving Cyrodiil / Imperial City) or "login"
    pops      = true,      -- "+1 KILL" / "+1 DEATH" under the chip
    pvpOnly   = true,      -- count and show only in Cyrodiil, Imperial City and battlegrounds
    align     = "center",  -- how the two pills line up: "left", "center" or "right" (0.4.5, RustedHulk)
    posX      = 50,        -- % of screen width: where the aligned edge (or centre) sits
    posY      = 9,         -- % of screen height: top of the counter (9 = just under the compass)
    scale     = 100,       -- %
    showPerf  = true,      -- FPS and ping line under the chip

    -- The counts live in saved variables so a reload or crash doesn't wipe them.
    kills     = 0,
    deaths    = 0,
    myKills   = 0,
    myDeaths  = 0,
    since     = 0,         -- GetTimeStamp() of the last reset (0 = never)
}

-- Alignment of the two pills (chip and FPS / ping line). The point is the
-- spot on the counter that sits at Horizontal / Vertical position.
local ALIGN = {
    left   = { name = "Left",   top = TOPLEFT,  bottom = BOTTOMLEFT },
    center = { name = "Center", top = TOP,      bottom = BOTTOM },
    right  = { name = "Right",  top = TOPRIGHT, bottom = BOTTOMRIGHT },
}
local ALIGN_ORDER = { "left", "center", "right" }

-- rustedhulk.com colours, same as the menu.
local function Hex(hex, a)
    return { tonumber(hex:sub(1, 2), 16) / 255, tonumber(hex:sub(3, 4), 16) / 255, tonumber(hex:sub(5, 6), 16) / 255, a or 1 }
end
local C_BG    = Hex("0B0706", 0.80)
local C_RUST  = Hex("700500")
local C_GOLD  = Hex("FFDF6E")
local C_GREEN = Hex("7BC47F") -- 0.8.1 style guide: brand green / red, no neon
local C_RED   = Hex("E0675C")

local FONT_NUM   = "ZoFontGamepad34"
local FONT_POP   = "ZoFontGamepad27"
local FONT_PERF  = "ZoFontGamepad22"
local FALLBACK   = "ZoFontWinH2"
local function Font(name) return _G[name] and name or FALLBACK end


-- 0.5.7: true only while the normal game view is up (not a menu or the map).
-- Same check as Crown Beam's CB:HudUp, which hides correctly on PS5.
local HUD_SCENES = { hud = true, hudui = true, siegeBar = true, siegeBarUI = true }
local function HudUp()
    if not SCENE_MANAGER or not SCENE_MANAGER.IsShowing then return true end
    for name in pairs(HUD_SCENES) do
        if SCENE_MANAGER:IsShowing(name) then return true end
    end
    return false
end

local CHIP_H = 48
local PERF_H = 34

-- Ping dot colours (ms): green under 100, gold up to 200, red above.
local function PingColor(ms)
    if ms < 100 then return C_GREEN elseif ms <= 200 then return C_GOLD end
    return C_RED
end

---------------------------------------------------------------------------
-- Counting
---------------------------------------------------------------------------

local function Now() return GetFrameTimeSeconds() end

function KD:InPvPZone()
    local inAvA = IsPlayerInAvAWorld and IsPlayerInAvAWorld() or false
    local inBG  = IsActiveWorldBattleground and IsActiveWorldBattleground() or false
    return inAvA or inBG
end

function KD:Counting()
    if BadBatch and BadBatch.IsEnabled and not BadBatch:IsEnabled() then return false end
    if not self.sv.enabled then return false end
    return (not self.sv.pvpOnly) or self:InPvPZone()
end

-- True if this @account name is you, or (in group mode) one of your group.
function KD:IsOurs(displayName)
    if not displayName or displayName == "" then return false end
    if displayName == GetDisplayName() then return true end
    if self.sv.countMode ~= "group" or not IsUnitGrouped("player") then return false end
    for i = 1, GetGroupSize() do
        local tag = GetGroupUnitTagByIndex(i)
        if tag and GetUnitDisplayName(tag) == displayName then return true end
    end
    return false
end

-- One event per death, even if both events report it.
function KD:Seen(kind, name)
    self.recent = self.recent or {}
    local key = kind .. ":" .. (name or "?")
    local t = Now()
    if self.recent[key] and t - self.recent[key] < DEDUPE_SECONDS then return true end
    self.recent[key] = t
    return false
end

function KD:AddKill(killerName)
    if self:Seen("kill", killerName .. ">" .. (self.lastVictim or "")) then return end
    local sv = self.sv
    sv.kills = sv.kills + 1
    if killerName == GetDisplayName() then sv.myKills = sv.myKills + 1 end
    if sv.since == 0 then sv.since = GetTimeStamp() end
    self:Pop("+1 KILL", C_GREEN)
    self:Render()
end

function KD:AddDeath(victimName)
    if self:Seen("death", victimName) then return end
    local sv = self.sv
    sv.deaths = sv.deaths + 1
    if victimName == GetDisplayName() then sv.myDeaths = sv.myDeaths + 1 end
    if sv.since == 0 then sv.since = GetTimeStamp() end
    self:Pop("+1 DEATH", C_RED)
    self:Render()
end

-- EVENT_UNIT_DEATH_STATE_CHANGED (unitTag, isDead)
function KD:OnDeathState(unitTag, isDead)
    if not isDead or not self:Counting() then return end
    if not unitTag or (unitTag ~= "player" and not unitTag:find("^group")) then return end
    if not IsUnitPlayer(unitTag) then return end
    local name = GetUnitDisplayName(unitTag)
    if self:IsOurs(name) then self:AddDeath(name) end
end

-- EVENT_PVP_KILL_FEED_DEATH. GUESS: the argument order is not relied on;
-- the first @name is taken as the killer and the second as the victim.
function KD:OnKillFeed(...)
    self.feedSeen = (self.feedSeen or 0) + 1
    if not self:Counting() then return end
    local names = {}
    for i = 1, select("#", ...) do
        local v = select(i, ...)
        if type(v) == "string" and v:sub(1, 1) == "@" then names[#names + 1] = v end
    end
    local killer, victim = names[1], names[2]
    if not killer or not victim then return end
    self.lastVictim = victim
    if self:IsOurs(victim) then self:AddDeath(victim) end
    if self:IsOurs(killer) and not self:IsOurs(victim) then self:AddKill(killer) end
end

-- EVENT_COMBAT_EVENT, killing blows by you. Diagnostic only: it can't tell
-- a player from an NPC guard, so it is shown in the Info footer, not counted.
function KD:OnKillingBlow(_, result, _, _, _, _, _, sourceType)
    if sourceType == COMBAT_UNIT_TYPE_PLAYER then
        self.combatKBs = (self.combatKBs or 0) + 1
    end
end

function KD:Reset()
    local sv = self.sv
    sv.kills, sv.deaths, sv.myKills, sv.myDeaths = 0, 0, 0, 0
    sv.since = GetTimeStamp()
    self.recent = {}
    self:Render()
end

function KD:Ratio()
    local k, d = self.sv.kills, self.sv.deaths
    return string.format("%.2f", k / math.max(d, 1))
end

---------------------------------------------------------------------------
-- Display: the chip
---------------------------------------------------------------------------
-- [ (swords) 14 K  5 D (2.80) ]
-- Pill ends are the two halves of bb_circle.dds (the menu's corner disc).

local wm = WINDOW_MANAGER

local function Paint(c, col) c:SetColor(col[1], col[2], col[3], col[4]) end

local function Pill(name, parent, color, level)
    local p = wm:CreateControl(name, parent, CT_CONTROL)
    local function Piece(suffix)
        local t = wm:CreateControl(name .. suffix, p, CT_TEXTURE)
        Paint(t, color)
        t:SetDrawLevel(level)
        return t
    end
    p.left, p.mid, p.right = Piece("L"), Piece("M"), Piece("R")
    p.left:SetTexture(TEX_CIRCLE)
    p.left:SetTextureCoords(0, 0.5, 0, 1)
    p.right:SetTexture(TEX_CIRCLE)
    p.right:SetTextureCoords(0.5, 1, 0, 1)
    function p:Layout(w, h)
        local r = h / 2
        self:SetDimensions(w, h)
        self.left:ClearAnchors();  self.left:SetAnchor(TOPLEFT, self, TOPLEFT, 0, 0);   self.left:SetDimensions(r, h)
        self.right:ClearAnchors(); self.right:SetAnchor(TOPRIGHT, self, TOPRIGHT, 0, 0); self.right:SetDimensions(r, h)
        self.mid:ClearAnchors()
        self.mid:SetAnchor(TOPLEFT, self, TOPLEFT, r, 0)
        self.mid:SetAnchor(BOTTOMRIGHT, self, BOTTOMRIGHT, -r, 0)
    end
    return p
end

-- 0.6.7: widths come from a hidden "ruler" label that is never given a size.
-- Before, each label was measured after we had sized it for the last text, so
-- when a number grew (9 deaths -> 14) the game reported the old, narrower
-- width and "14 D" was cut down to "1" until a /reloadui.
local function TextWidth(tlw, font, markup, plain)
    local ruler = tlw.ruler
    local w
    if ruler and ruler.GetTextWidth then
        ruler:SetFont(Font(font))
        ruler:SetText(markup)
        w = ruler:GetTextWidth()
    end
    local guess = #plain * 16 -- GUESS: rough width if the game can't tell us
    if not w or w <= 0 then return guess end
    return math.max(w, guess * 0.6)
end

local function MakeChip(name)
    local tlw = wm:CreateTopLevelWindow(name)
    tlw:SetMouseEnabled(false)
    tlw:SetMovable(false)
    tlw:SetDrawTier(DT_HIGH)
    -- Everything sits on one child so we can hide it without fighting the
    -- HUD fragment, which animates the window's own alpha and hidden state.
    local root = wm:CreateControl(name .. "Root", tlw, CT_CONTROL)
    root:SetAnchorFill(tlw)
    tlw.root = root

    tlw.bg = Pill(name .. "Bg", root, C_BG, 1)
    tlw.bg:SetAnchor(TOPLEFT, tlw, TOPLEFT, 0, 0)

    tlw.icon = wm:CreateControl(name .. "Icon", root, CT_TEXTURE)
    tlw.icon:SetTexture(TEX_ICON)
    tlw.icon:SetDimensions(28, 28)
    Paint(tlw.icon, C_GOLD)
    tlw.icon:SetDrawLevel(3)

    tlw.text = wm:CreateControl(name .. "Text", root, CT_LABEL)
    tlw.text:SetFont(Font(FONT_NUM))
    tlw.text:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    tlw.text:SetDrawLevel(3)

    tlw.badge = Pill(name .. "Badge", root, C_RUST, 2)
    tlw.ratio = wm:CreateControl(name .. "Ratio", root, CT_LABEL)
    tlw.ratio:SetFont(Font(FONT_NUM))
    tlw.ratio:SetColor(1, 1, 1, 1)
    tlw.ratio:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    tlw.ratio:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    tlw.ratio:SetDrawLevel(3)

    -- FPS and ping line: a slimmer pill under the chip.
    tlw.perf = Pill(name .. "Perf", root, C_BG, 1)
    tlw.fps = wm:CreateControl(name .. "Fps", root, CT_LABEL)
    tlw.fps:SetFont(Font(FONT_PERF))
    tlw.fps:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    tlw.fps:SetDrawLevel(3)
    tlw.dot = wm:CreateControl(name .. "Dot", root, CT_TEXTURE)
    tlw.dot:SetTexture(TEX_CIRCLE)
    tlw.dot:SetDimensions(10, 10)
    tlw.dot:SetDrawLevel(3)
    tlw.ping = wm:CreateControl(name .. "Ping", root, CT_LABEL)
    tlw.ping:SetFont(Font(FONT_PERF))
    tlw.ping:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    tlw.ping:SetDrawLevel(3)

    tlw.pop = wm:CreateControl(name .. "Pop", root, CT_LABEL)
    tlw.pop:SetFont(Font(FONT_POP))
    tlw.pop:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    tlw.pop:SetDrawLevel(3)
    tlw.pop:SetHidden(true)

    -- Hidden label used only to measure text (see TextWidth).
    tlw.ruler = wm:CreateControl(name .. "Ruler", tlw, CT_LABEL)
    tlw.ruler:SetAnchor(TOPLEFT, tlw, TOPLEFT, 0, 0)
    tlw.ruler:SetHidden(true)
    return tlw
end

function KD:CreateDisplay()
    -- In game (HUD) ...
    -- 0.5.7: no HUD scene fragment any more; KD:UpdateHud() shows and hides
    -- it from the scene on top (a fragment left it showing over the main menu).
    self.tlw = MakeChip(ADDON_NAME .. "_TLW")
    self.tlw:SetHidden(not HudUp())
    -- ... and a twin over the Bad Batch menu, so position and size changes
    -- show while you make them (same trick as Alerts' previews).
    self.menuTlw = MakeChip(ADDON_NAME .. "_MenuTLW")
    if BadBatch and BadBatch.scene then
        BadBatch.scene:AddFragment(ZO_SimpleSceneFragment:New(self.menuTlw))
    else
        self.menuTlw:SetHidden(true)
    end
    self:ApplyLayout()
end

function KD:ApplyLayout()
    local sv = self.sv
    local a = ALIGN[sv.align] or ALIGN.center
    local scale = (sv.scale or 100) / 100
    local sw, sh = GuiRoot:GetWidth(), GuiRoot:GetHeight()
    local x = sw * (sv.posX or 50) / 100
    local y = sh * (sv.posY or 9) / 100
    for _, tlw in ipairs({ self.tlw, self.menuTlw }) do
        tlw:SetScale(scale)
        tlw:ClearAnchors()
        -- GUESS: anchor offsets are multiplied by the control's own scale,
        -- so divide them back out to land on the same screen spot at any size.
        tlw:SetAnchor(a.top, GuiRoot, TOPLEFT, x / scale, y / scale)
    end
    self:Render()
end

-- Lays out the FPS / ping pill under (or, above the skill bar, over) the chip.
-- Returns the control the pop-up should sit under.
local function DrawPerf(tlw, show, fps, ping, align, chipW)
    for _, c in ipairs({ tlw.perf, tlw.fps, tlw.dot, tlw.ping }) do c:SetHidden(not show) end
    if not show then return tlw end

    tlw.fps:SetText(string.format("%d |cB39C90FPS|r", fps))
    tlw.ping:SetText(string.format("%d |cB39C90MS|r", ping))
    Paint(tlw.dot, PingColor(ping))

    local pad, gap = 14, 10
    local fpsW  = TextWidth(tlw, FONT_PERF, string.format("%d |cB39C90FPS|r", fps), string.format("%d FPS", fps))
    local pingW = TextWidth(tlw, FONT_PERF, string.format("%d |cB39C90MS|r", ping), string.format("%d MS", ping))
    local w = pad + fpsW + gap + 10 + gap + pingW + pad
    tlw.perf:Layout(w, PERF_H)

    -- Line it up under the chip: left edges, centres or right edges.
    local a = ALIGN[align] or ALIGN.center
    tlw.perf:ClearAnchors()
    tlw.perf:SetAnchor(a.top, tlw, a.bottom, 0, 6)

    local cy = PERF_H / 2
    tlw.fps:ClearAnchors();  tlw.fps:SetAnchor(LEFT, tlw.perf, TOPLEFT, pad, cy); tlw.fps:SetDimensions(fpsW + 4, PERF_H)
    tlw.dot:ClearAnchors();  tlw.dot:SetAnchor(LEFT, tlw.perf, TOPLEFT, pad + fpsW + gap, cy)
    tlw.ping:ClearAnchors(); tlw.ping:SetAnchor(LEFT, tlw.perf, TOPLEFT, pad + fpsW + gap + 10 + gap, cy); tlw.ping:SetDimensions(pingW + 4, PERF_H)

    return tlw.perf
end

local function DrawChip(tlw, kills, deaths, ratio)
    local text = string.format("|cFFDF6E%d|r |cB39C90K|r   %d |cB39C90D|r", kills, deaths)
    tlw.text:SetText(text)
    tlw.ratio:SetText(ratio)

    local pad, gap = 16, 10
    local textW = TextWidth(tlw, FONT_NUM, text, string.format("%d K   %d D", kills, deaths))
    local ratioW = TextWidth(tlw, FONT_NUM, ratio, ratio) + 24
    local badgeH = CHIP_H - 10

    local x = pad
    tlw.icon:ClearAnchors();  tlw.icon:SetAnchor(LEFT, tlw, TOPLEFT, x, CHIP_H / 2);  x = x + 28 + gap
    tlw.text:ClearAnchors();  tlw.text:SetAnchor(LEFT, tlw, TOPLEFT, x, CHIP_H / 2);  tlw.text:SetDimensions(textW + 4, CHIP_H); x = x + textW + gap
    tlw.badge:ClearAnchors(); tlw.badge:SetAnchor(LEFT, tlw, TOPLEFT, x, CHIP_H / 2); tlw.badge:Layout(ratioW, badgeH)
    tlw.ratio:ClearAnchors(); tlw.ratio:SetAnchorFill(tlw.badge)
    x = x + ratioW + 5

    tlw:SetDimensions(x, CHIP_H)
    tlw.bg:Layout(x, CHIP_H)
    return x
end

local function PlacePop(tlw, under, width)
    tlw.pop:ClearAnchors()
    tlw.pop:SetAnchor(TOP, under, BOTTOM, 0, 4)
    tlw.pop:SetDimensions(math.max(width, 200), 34)
end

function KD:Visible()
    if BadBatch and BadBatch.IsEnabled and not BadBatch:IsEnabled() then return false end
    if not self.sv.enabled then return false end
    return (not self.sv.pvpOnly) or self:InPvPZone()
end

function KD:Render()
    if not self.tlw then return end
    local sv = self.sv
    local ratio = self:Ratio()
    local masterOn = not (BadBatch and BadBatch.IsEnabled) or BadBatch:IsEnabled()
    -- In game: only where it counts.
    local showHud = self:Visible()
    -- 0.6.1 (RustedHulk): hidden in every menu, The Bad Batch menu included.
    local showMenu = false
    local fps  = zo_round(GetFramerate and GetFramerate() or 0)
    local ping = zo_round(GetLatency and GetLatency() or 0)
    for _, tlw in ipairs({ self.tlw, self.menuTlw }) do
        local w = DrawChip(tlw, sv.kills, sv.deaths, ratio)
        local under = DrawPerf(tlw, sv.showPerf, fps, ping, sv.align, w)
        PlacePop(tlw, under, w)
    end
    self.tlw.root:SetHidden(not showHud)
    self.menuTlw.root:SetHidden(not showMenu)
end

function KD:UpdateHud()
    if not self.tlw then return end
    local hide = not HudUp()
    if self.tlw:IsHidden() ~= hide then self.tlw:SetHidden(hide) end
end

function KD:Pop(text, color)
    if not self.sv.pops then return end
    for _, tlw in ipairs({ self.tlw, self.menuTlw }) do
        tlw.pop:SetText(text)
        Paint(tlw.pop, color)
        tlw.pop:SetHidden(false)
    end
    self.popId = (self.popId or 0) + 1
    local id = self.popId
    zo_callLater(function()
        if self.popId ~= id then return end
        self.tlw.pop:SetHidden(true)
        self.menuTlw.pop:SetHidden(true)
    end, POP_SECONDS * 1000)
end

---------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------

function KD:OnPlayerActivated()
    local inPvP = self:InPvPZone()
    if self.sv.autoReset == "login" and not self.loginDone then
        self:Reset()
    elseif self.sv.autoReset == "leave" and self.wasInPvP and not inPvP then
        self:Reset()
    end
    self.loginDone = true
    self.wasInPvP = inPvP
    self:Render()
end

function KD:RegisterEvents()
    local em = EVENT_MANAGER
    if BadBatch and BadBatch.OnEnabledChanged then BadBatch:OnEnabledChanged(function() self:Render() end) end

    em:RegisterForEvent(ADDON_NAME, EVENT_PLAYER_ACTIVATED, function() self:OnPlayerActivated() end)

    -- Deaths: you, and each group member (two registrations, each filtered).
    em:RegisterForEvent(ADDON_NAME .. "_DeathPlayer", EVENT_UNIT_DEATH_STATE_CHANGED,
        function(_, unitTag, isDead) self:OnDeathState(unitTag, isDead) end)
    em:AddFilterForEvent(ADDON_NAME .. "_DeathPlayer", EVENT_UNIT_DEATH_STATE_CHANGED, REGISTER_FILTER_UNIT_TAG, "player")
    em:RegisterForEvent(ADDON_NAME .. "_DeathGroup", EVENT_UNIT_DEATH_STATE_CHANGED,
        function(_, unitTag, isDead) self:OnDeathState(unitTag, isDead) end)
    em:AddFilterForEvent(ADDON_NAME .. "_DeathGroup", EVENT_UNIT_DEATH_STATE_CHANGED, REGISTER_FILTER_UNIT_TAG_PREFIX, "group")

    -- Kills: the PvP kill feed (if this game version has it).
    if EVENT_PVP_KILL_FEED_DEATH then
        em:RegisterForEvent(ADDON_NAME .. "_Feed", EVENT_PVP_KILL_FEED_DEATH, function(_, ...) self:OnKillFeed(...) end)
        self.feedRegistered = true
    end

    -- Hide in menus: on every scene change, and a quick check as a backup.
    if SCENE_MANAGER and SCENE_MANAGER.RegisterCallback then
        SCENE_MANAGER:RegisterCallback("SceneStateChanged", function() self:UpdateHud() end)
    end
    em:RegisterForUpdate(ADDON_NAME .. "_Hud", 200, function() self:UpdateHud() end)

    -- FPS and ping: refresh once a second while the counter can be seen.
    em:RegisterForUpdate(ADDON_NAME .. "_Perf", 1000, function()
        if self.sv.showPerf and self.sv.enabled then self:Render() end
    end)

    -- Your own killing blows (diagnostic count only).
    if ACTION_RESULT_KILLING_BLOW then
        em:RegisterForEvent(ADDON_NAME .. "_KB", EVENT_COMBAT_EVENT, function(...) self:OnKillingBlow(...) end)
        em:AddFilterForEvent(ADDON_NAME .. "_KB", EVENT_COMBAT_EVENT, REGISTER_FILTER_COMBAT_RESULT, ACTION_RESULT_KILLING_BLOW)
    end
end

---------------------------------------------------------------------------
-- Settings (Bad Batch menu)
---------------------------------------------------------------------------

local function SinceText(stamp)
    if not stamp or stamp == 0 then return "not started" end
    local mins = math.floor(GetDiffBetweenTimeStamps(GetTimeStamp(), stamp) / 60)
    if mins < 60 then return string.format("%d min ago", mins) end
    return string.format("%d h %d min ago", math.floor(mins / 60), mins % 60)
end

-- Short form for the menu tile: "42 min", "1 h 23 min".
local function SinceShort(stamp)
    if not stamp or stamp == 0 then return "-" end
    local mins = math.floor(GetDiffBetweenTimeStamps(GetTimeStamp(), stamp) / 60)
    if mins < 60 then return string.format("%d min", mins) end
    return string.format("%d h %d m", math.floor(mins / 60), mins % 60)
end

function KD:RegisterBadBatchMenu()
    if not (BadBatch and BadBatch.RegisterTool) then return end
    local sv, def = self.sv, self.defaults
    local function Off() return not sv.enabled end

    -- Reset asks for a second press within 3 seconds.
    local resetOpt
    resetOpt = {
        type = "button", label = "Reset counts", buttonText = "RESET",
        tooltip = "Sets kills and deaths back to 0 and restarts the timer. Press once, then again within 3 seconds to confirm.",
        onClick = function()
            if self.confirmUntil and GetFrameTimeMilliseconds() < self.confirmUntil then
                self.confirmUntil = nil
                resetOpt.buttonText = "RESET"
                self:Reset()
                if PlaySound and SOUNDS and SOUNDS.GAMEPAD_MENU_FORWARD then PlaySound(SOUNDS.GAMEPAD_MENU_FORWARD) end
                return
            end
            self.confirmUntil = GetFrameTimeMilliseconds() + CONFIRM_MS
            resetOpt.buttonText = "PRESS AGAIN"
            zo_callLater(function()
                if self.confirmUntil and GetFrameTimeMilliseconds() >= self.confirmUntil then
                    self.confirmUntil = nil
                    resetOpt.buttonText = "RESET"
                    if BadBatch.Refresh then BadBatch:Refresh() end
                end
            end, CONFIRM_MS + 50)
        end,
    }

    local alignChoices = {}
    for _, key in ipairs(ALIGN_ORDER) do
        alignChoices[#alignChoices + 1] = { name = ALIGN[key].name, data = key }
    end

    BadBatch:RegisterTool({
        id = "kdcounter",
        icon = TEX_ICON,
        name = "K:D Counter",
        order = 40,
        isOn = function() return sv.enabled end,
        description = "Counts your group's kills and deaths in PvP and shows them on screen, with the K:D ratio.",
        pages = {
            {
                name = "Counter",
                description = "What gets counted, and resetting it.",
                options = {
                    { type = "toggle", label = "Enabled", default = def.enabled,
                      tooltip = "Counts kills and deaths and shows the counter.",
                      get = function() return sv.enabled end,
                      set = function(v) sv.enabled = v; self:Render() end },
                    resetOpt,
                    { type = "choice", label = "Count", default = def.countMode,
                      tooltip = "Whole group counts every group member's kills and deaths. Just me counts only yours.",
                      choices = { { name = "Whole group", data = "group" }, { name = "Just me", data = "me" } },
                      get = function() return sv.countMode end,
                      set = function(v) sv.countMode = v end,
                      disabled = Off },
                    { type = "choice", label = "Auto reset", default = def.autoReset,
                      tooltip = "Resets the counts for you. Never keeps them until you press Reset.",
                      choices = {
                          { name = "Never", data = "never" },
                          { name = "On leaving Cyrodiil", data = "leave" },
                          { name = "Each login", data = "login" },
                      },
                      get = function() return sv.autoReset end,
                      set = function(v) sv.autoReset = v end,
                      disabled = Off },
                    { type = "toggle", label = "Kill and death pop-ups", default = def.pops,
                      tooltip = "Shows +1 KILL or +1 DEATH under the counter for 2 seconds.",
                      get = function() return sv.pops end,
                      set = function(v) sv.pops = v end,
                      disabled = Off },
                    -- Info footer
                    { type = "info", label = "Counting since", diag = true, value = function() return SinceText(sv.since) end },
                    { type = "info", label = "Mine", diag = true, value = function()
                        return string.format("%d kills, %d deaths", sv.myKills, sv.myDeaths) end },
                    { type = "info", label = "Kill feed events seen", diag = true, value = function()
                        if not self.feedRegistered then return "not available" end
                        return tostring(self.feedSeen or 0) end },
                    { type = "info", label = "My killing blows (any target)", diag = true, value = function()
                        return tostring(self.combatKBs or 0) end },
                },
            },
            {
                name = "Display",
                description = "Where the counter sits and how big it is. It shows over this menu while you change it, so you can line it up.",
                options = {
                    { type = "choice", label = "Alignment", default = def.align,
                      tooltip = "How the counter and the FPS and ping line line up: left edges, centres or right edges. The aligned edge sits at the horizontal position.",
                      choices = alignChoices,
                      get = function() return sv.align end,
                      set = function(v) sv.align = v; self:ApplyLayout() end,
                      disabled = Off },
                    { type = "slider", label = "Horizontal position", default = def.posX, min = 0, max = 100, step = 1, unit = "%",
                      tooltip = "Left to right across the screen. 0 is the left edge, 50 the middle, 100 the right edge.",
                      get = function() return sv.posX end,
                      set = function(v) sv.posX = v; self:ApplyLayout() end,
                      disabled = Off },
                    { type = "slider", label = "Vertical position", default = def.posY, min = 0, max = 95, step = 1, unit = "%",
                      tooltip = "Top to bottom. 0 is the top edge. 9 sits just under the compass.",
                      get = function() return sv.posY end,
                      set = function(v) sv.posY = v; self:ApplyLayout() end,
                      disabled = Off },
                    { type = "slider", label = "Size", default = def.scale, min = 60, max = 150, step = 10, unit = "%",
                      tooltip = "How big the counter is.",
                      get = function() return sv.scale end,
                      set = function(v) sv.scale = v; self:ApplyLayout() end,
                      disabled = Off },
                    { type = "toggle", label = "Show FPS and ping", default = def.showPerf,
                      tooltip = "Shows your frame rate and ping under the counter. The dot is green under 100 ms, gold up to 200 ms, red above.",
                      get = function() return sv.showPerf end,
                      set = function(v) sv.showPerf = v; self:Render() end,
                      disabled = Off },
                    { type = "toggle", label = "Only in PvP zones", default = def.pvpOnly,
                      tooltip = "Counts and shows only in Cyrodiil, Imperial City and battlegrounds.",
                      get = function() return sv.pvpOnly end,
                      set = function(v) sv.pvpOnly = v; self:Render() end,
                      disabled = Off },
                },
            },
        },
    })
end

---------------------------------------------------------------------------
-- Init
---------------------------------------------------------------------------

function KD:Initialize()
    self.sv = ZO_SavedVars:NewAccountWide("KDCounter_SV", SV_VERSION, nil, self.defaults)
    local sv = self.sv
    -- 0.4.5: the four fixed spots became Alignment + Horizontal / Vertical
    -- position. Carry an old choice over once.
    if sv.position then
        local old = {
            topleft  = { "left",   3, 6 },
            topright = { "right", 97, 6 },
            skills   = { "center", 50, 74 },
        }
        local o = old[sv.position]
        if o then sv.align, sv.posX, sv.posY = o[1], o[2], o[3] end
        sv.position = nil
    end
    if not ALIGN[sv.align] then sv.align = self.defaults.align end
    sv.posX = zo_clamp(tonumber(sv.posX) or self.defaults.posX, 0, 100)
    sv.posY = zo_clamp(tonumber(sv.posY) or self.defaults.posY, 0, 95)

    self:CreateDisplay()
    self:RegisterBadBatchMenu()
    self:RegisterEvents()

    SLASH_COMMANDS["/kdreset"] = function() self:Reset() end
end

-- Bundled in the Bad Batch add-on: wait for "BadBatch" to load.
local HOST_ADDON = "BadBatch"

EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_ADD_ON_LOADED, function(_, addonName)
    if addonName ~= HOST_ADDON then return end
    EVENT_MANAGER:UnregisterForEvent(ADDON_NAME, EVENT_ADD_ON_LOADED)
    KD:Initialize()
end)
