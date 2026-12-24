--[[
    PvP Alerts
    Part of "The Bad Batch" PvP suite for The Elder Scrolls Online (PS5 / console).

    Big on-screen alerts for:
      * Enemy Corrosive Armor hitting you (its poison aura ticks on nearby enemies)
      * Enemy Negate (Negate Magic / Suppression Field / Absorption Field) on you
      * Crowd control on you, with what to press: BREAK FREE, DODGE ROLL, or move
      * Potion reminder (your selected quickslot potion is ready)
      * Food reminder (no food buff, or it is about to run out)

    What the game lets add-ons see (checked Dec 2026, see README.md):
      * EVENT_COMBAT_EVENT gives full details when YOU are the source or target.
        So we can see an enemy's ability once it hits you, but not an enemy
        casting something near you that hasn't touched you yet.
      * Abilities are matched by their English name, so this works on an
        English client. Ability IDs are not hard-coded because they change
        between patches.

    Lines marked "GUESS:" are assumptions to confirm in game or with RustedHulk.

    Structure note for the suite: one table (PvPAlerts) with separate Display /
    Detection / Settings sections, the same layout as UltReadyChat, so it can
    move into a shared suite add-on as one module later.
]]

local ADDON_NAME = "PvPAlerts"

PvPAlerts = PvPAlerts or {}
local PA = PvPAlerts

PA.name        = ADDON_NAME
PA.displayName = "PvP Alerts"
PA.version     = "1.7.2"

local SV_VERSION = 1

PA.defaults = {
    pvpOnly         = true,   -- only alert in Cyrodiil / Imperial City (and battlegrounds if enabled)
    enabled         = true,    -- 0.4.2: Alerts' own on/off ("Enabled")
    battlegrounds   = true,
    sound           = true,
    offsetY         = -240,   -- alert position, pixels from screen centre (negative = higher); 0.4.2: where ENEMY CORROSIVE sat
    scale           = 100,    -- percent

    -- Colours per alert (0.4.2), keys from ALERT_COLORS
    colBreak        = "red",
    colRoll         = "orange",
    colNegate       = "purple",
    colCorrosive    = "yellow",
    colPotion       = "green",
    colFood         = "green",

    corrosive       = true,
    negate          = true,

    cc              = true,
    ccSnare         = false,  -- snares are constant in Cyrodiil; off by default
    ccStagger       = false,
    ccSeconds       = 2.5,    -- GUESS: how long the CC alert stays up if we can't tell when it ends
    lowStamPct      = 30,     -- GUESS: below this stamina %, add a "low stamina" warning to break-free alerts

    potion          = true,
    potionMode      = "low",   -- RustedHulk chose "low" on 2026-12-07 ("ready" fired at full resources); "ready" = whenever off cooldown in combat
    potionLowPct    = 50,      -- used by "low" mode: health, stamina or magicka below this %
    potionRepeat    = 10,      -- seconds between repeat reminders while the potion stays ready

    food            = true,
    foodWarnMinutes = 5,       -- warn when the food buff has this many minutes left
    foodRepeat      = 120,     -- seconds between "no food" reminders (only out of combat)
}

---------------------------------------------------------------------------
-- What to look for
---------------------------------------------------------------------------

-- Matched case-insensitively against the ability name in combat events and
-- effects on the player. English client only.
local CORROSIVE_NAMES = { "corrosive armor" }
-- GUESS: Vengeance campaign versions are assumed to use the same names.
local NEGATE_NAMES    = { "negate magic", "suppression field", "absorption field" }

-- Crowd control: what to tell the player for each combat result.
-- Built from the ACTION_RESULT_* names so a constant that does not exist in
-- this game version is simply skipped instead of breaking the add-on.
-- Break Free removes stuns, fears and charms (not snares, immobilizes,
-- silences or forced movement). Dodge roll escapes most immobilizes.
-- Source: in-game help (Combat), copied at eso-hub.com/en/ingame-help/combat
local BREAK, ROLL, MOVE, NONE = "break", "roll", "move", "none"

local CC_TYPES = {
    { result = "ACTION_RESULT_STUNNED",     label = "STUNNED",       action = BREAK, text = "BREAK FREE" },
    { result = "ACTION_RESULT_FEARED",      label = "FEARED",        action = BREAK, text = "BREAK FREE" },
    { result = "ACTION_RESULT_CHARMED",     label = "CHARMED",       action = BREAK, text = "BREAK FREE" },
    { result = "ACTION_RESULT_DISORIENTED", label = "DISORIENTED",   action = BREAK, text = "BREAK FREE" },
    -- Forced movement can't be broken mid-air; the stun after landing can.
    { result = "ACTION_RESULT_KNOCKBACK",   label = "KNOCKED BACK",  action = BREAK, text = "BREAK FREE" },
    { result = "ACTION_RESULT_PULLED",      label = "PULLED",        action = BREAK, text = "BREAK FREE" },
    { result = "ACTION_RESULT_LEVITATED",   label = "LIFTED",        action = BREAK, text = "BREAK FREE" }, -- GUESS
    { result = "ACTION_RESULT_ROOTED",      label = "ROOTED",        action = ROLL,  text = "DODGE ROLL" },
    { result = "ACTION_RESULT_IMMOBILIZED", label = "IMMOBILIZED",   action = ROLL,  text = "DODGE ROLL" },
    -- GUESS: dodge roll for snares. In-game help only promises immobilize removal.
    { result = "ACTION_RESULT_SNARED",      label = "SNARED",        action = ROLL,  text = "DODGE ROLL", setting = "ccSnare" },
    { result = "ACTION_RESULT_SILENCED",    label = "SILENCED",      action = MOVE,  text = "ENEMY NEGATE" },
    { result = "ACTION_RESULT_STAGGERED",   label = "STAGGERED",     action = NONE,  text = "STAGGERED", setting = "ccStagger" },
}

-- Combat results that carry damage (used to spot Corrosive Armor / Negate ticks on you).
local DAMAGE_RESULTS = {
    "ACTION_RESULT_DAMAGE", "ACTION_RESULT_CRITICAL_DAMAGE",
    "ACTION_RESULT_DOT_TICK", "ACTION_RESULT_DOT_TICK_CRITICAL",
    "ACTION_RESULT_BLOCKED_DAMAGE", "ACTION_RESULT_DAMAGE_SHIELDED",
}

-- Colours the player can pick for each alert (0.4.2).
local ALERT_COLORS = {
    { name = "Red",    data = "red",    rgb = { 1.00, 0.25, 0.25 } },
    { name = "Orange", data = "orange", rgb = { 1.00, 0.60, 0.10 } },
    { name = "Yellow", data = "yellow", rgb = { 1.00, 0.85, 0.20 } },
    { name = "Gold",   data = "gold",   rgb = { 1.00, 0.87, 0.43 } },
    { name = "Green",  data = "green",  rgb = { 0.40, 0.90, 0.50 } },
    { name = "Cyan",   data = "cyan",   rgb = { 0.31, 0.94, 1.00 } },
    { name = "Blue",   data = "blue",   rgb = { 0.44, 0.72, 1.00 } },
    { name = "Purple", data = "purple", rgb = { 0.70, 0.45, 1.00 } },
    { name = "White",  data = "white",  rgb = { 1.00, 1.00, 1.00 } },
}
local GREY = { 0.85, 0.85, 0.85 } -- staggers and "no potions": not player-coloured

-- Colour for an alert, from the player's setting (key = sv field).
local function AlertColor(key)
    local want = PA.sv and PA.sv[key]
    for _, c in ipairs(ALERT_COLORS) do
        if c.data == want then return c.rgb end
    end
    return GREY
end

local function Now()
    return GetFrameTimeSeconds()
end

local function Lower(s)
    return s and zo_strlower(s) or ""
end

local function NameMatches(name, list)
    local lname = Lower(name)
    if lname == "" then return false end
    for _, needle in ipairs(list) do
        if zo_plainstrfind(lname, needle) then return true end
    end
    return false
end

local function PowerPct(powerType)
    local current, max = GetUnitPower("player", powerType)
    if not max or max <= 0 then return 100 end
    return current / max * 100
end

local POWER_HEALTH  = COMBAT_MECHANIC_FLAGS_HEALTH  or POWERTYPE_HEALTH
local POWER_STAMINA = COMBAT_MECHANIC_FLAGS_STAMINA or POWERTYPE_STAMINA
local POWER_MAGICKA = COMBAT_MECHANIC_FLAGS_MAGICKA or POWERTYPE_MAGICKA

local function PlayAlertSound(...)
    if not PA.sv.sound then return end
    for i = 1, select("#", ...) do
        local id = SOUNDS[select(i, ...)]
        if id then PlaySound(id) return end
    end
end

---------------------------------------------------------------------------
-- Display: one line, one size, one spot (0.4.2, RustedHulk)
---------------------------------------------------------------------------
-- Each alert kind keeps its own text and timer, but only the most urgent
-- one that is active is shown, all at the BREAK FREE size, in the spot where
-- ENEMY CORROSIVE used to sit. "preview" (menu tests) beats everything.

-- Priority, most urgent first.
local SLOTS = { "cc", "negate", "corrosive", "potion", "food" }
local PRIORITY = { "preview", "cc", "negate", "corrosive", "potion", "food" }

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

local ALERT_FONT = "ZoFontGamepad54"
local FALLBACK_FONT = "ZoFontWinH1"

local function MakeAlertWindow(name)
    local wm = WINDOW_MANAGER
    local tlw = wm:CreateTopLevelWindow(name)
    tlw:SetDimensions(1400, 80)
    tlw:SetMouseEnabled(false)
    tlw:SetMovable(false)
    tlw:SetDrawTier(DT_HIGH)
    local label = wm:CreateControl(name .. "Label", tlw, CT_LABEL)
    label:SetFont(_G[ALERT_FONT] and ALERT_FONT or FALLBACK_FONT)
    label:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    label:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    label:SetAnchorFill(tlw)
    label:SetHidden(true)
    tlw.label = label
    return tlw
end

function PA:CreateDisplay()
    -- In game (HUD) ...
    self.tlw = MakeAlertWindow(ADDON_NAME .. "_TLW")
    -- ... and a twin shown only over the Bad Batch menu, so previews show
    -- while you change size, colour and position. Two windows because one
    -- control driven by two scene fragments can end up hidden.
    self.menuTlw = MakeAlertWindow(ADDON_NAME .. "_MenuTLW")

    self.lines = {}
    for _, slot in ipairs(PRIORITY) do
        self.lines[slot] = { expires = 0 }
    end

    self:ApplyLayout()

    -- Show on the HUD only (hidden in menus, map, inventory). 0.5.7: our own
    -- check (PA:UpdateHud) instead of a scene fragment, same as K:D Counter.
    self.tlw:SetHidden(not HudUp())
    if SCENE_MANAGER and SCENE_MANAGER.RegisterCallback then
        SCENE_MANAGER:RegisterCallback("SceneStateChanged", function() self:UpdateHud() end)
    end
    if BadBatch and BadBatch.scene then
        BadBatch.scene:AddFragment(ZO_SimpleSceneFragment:New(self.menuTlw))
    else
        self.menuTlw:SetHidden(true)
    end
end

function PA:ApplyLayout()
    for _, tlw in ipairs({ self.tlw, self.menuTlw }) do
        tlw:ClearAnchors()
        tlw:SetAnchor(CENTER, GuiRoot, CENTER, 0, self.sv.offsetY)
        tlw:SetScale((self.sv.scale or 100) / 100)
    end
end

function PA:UpdateHud()
    if not self.tlw then return end
    local hide = not HudUp()
    if self.tlw:IsHidden() ~= hide then self.tlw:SetHidden(hide) end
end

-- Draws the most urgent active alert, or nothing.
function PA:Render()
    if not self.tlw then return end
    local shown
    for _, slot in ipairs(PRIORITY) do
        local line = self.lines[slot]
        if line.expires > 0 then shown = line break end
    end
    for _, tlw in ipairs({ self.tlw, self.menuTlw }) do
        local label = tlw.label
        if shown then
            local c = shown.color or GREY
            label:SetText(shown.text or "")
            label:SetColor(c[1], c[2], c[3], 1)
            label:SetHidden(false)
        else
            label:SetHidden(true)
        end
    end
end

-- Show text in a slot for `seconds`. Calling again refreshes it.
function PA:Show(slot, text, color, seconds, force)
    if not force then
        if BadBatch and BadBatch.IsEnabled and not BadBatch:IsEnabled() then return end -- master switch off
        if self.sv and self.sv.enabled == false then return end -- Alerts switched off
    end
    local line = self.lines and self.lines[slot]
    if not line then return end
    line.text, line.color = text, color
    line.expires = Now() + (seconds or 2.5)
    self:Render()
end

function PA:Hide(slot)
    local line = self.lines and self.lines[slot]
    if not line then return end
    line.expires = 0
    self:Render()
end

function PA:ExpireLines()
    local t, changed = Now(), false
    for _, line in pairs(self.lines) do
        if line.expires > 0 and t >= line.expires then
            line.expires = 0
            changed = true
        end
    end
    if changed then self:Render() end
end

---------------------------------------------------------------------------
-- Where alerts are active
---------------------------------------------------------------------------

function PA:UpdateZone()
    local inAvA = IsPlayerInAvAWorld and IsPlayerInAvAWorld() or false
    local inBG  = IsActiveWorldBattleground and IsActiveWorldBattleground() or false
    self.inPvP = inAvA or (inBG and self.sv.battlegrounds)
end

function PA:Active()
    return (not self.sv.pvpOnly) or self.inPvP
end

---------------------------------------------------------------------------
-- Detection: crowd control on you
---------------------------------------------------------------------------

-- Mounting fires crowd control results on you (RustedHulk saw BREAK FREE
-- every time he mounted in 0.4.0). Ignore CC you caused yourself, and any
-- CC in the moment around getting on or off a mount.
local MOUNT_QUIET_MS = 2500

function PA:OnCrowdControl(cc, sourceType)
    if not self.sv.cc or not self:Active() then return end
    if sourceType == COMBAT_UNIT_TYPE_PLAYER or sourceType == COMBAT_UNIT_TYPE_PLAYER_PET then return end
    if GetFrameTimeMilliseconds() < (self.mountQuietUntil or 0) then return end
    if cc.setting and not self.sv[cc.setting] then return end

    -- Action only (RustedHulk, 2026-12-07): "BREAK FREE", "DODGE ROLL", "ENEMY NEGATE".
    local text = cc.text
    if cc.action == BREAK and PowerPct(POWER_STAMINA) < self.sv.lowStamPct then
        text = text .. "  (LOW STAMINA)"
    end

    local color = (cc.action == BREAK and AlertColor("colBreak"))
               or (cc.action == ROLL and AlertColor("colRoll"))
               or (cc.action == MOVE and AlertColor("colNegate"))
               or GREY
    self:Show("cc", text, color, self.sv.ccSeconds)

    if cc.action == BREAK then
        PlayAlertSound("DUEL_BOUNDARY_WARNING", "NEGATIVE_CLICK")
    elseif cc.action ~= NONE then
        PlayAlertSound("NEGATIVE_CLICK")
    end
end

-- Break Free result on you: clear the CC line right away.
function PA:OnBreakFree()
    self:Hide("cc")
end

---------------------------------------------------------------------------
-- Detection: Corrosive Armor and Negate
---------------------------------------------------------------------------

-- abilityId -> "corrosive" | "negate" | false, so each name is checked once.
local abilityKindCache = {}

local function AbilityKind(abilityId, abilityName)
    local kind = abilityKindCache[abilityId]
    if kind ~= nil then return kind end
    local name = (abilityName and abilityName ~= "") and abilityName or GetAbilityName(abilityId)
    if NameMatches(name, CORROSIVE_NAMES) then
        kind = "corrosive"
    elseif NameMatches(name, NEGATE_NAMES) then
        kind = "negate"
    else
        kind = false
    end
    if abilityId and abilityId ~= 0 then abilityKindCache[abilityId] = kind end
    return kind
end

-- Both abilities tick about once per second, so each tick refreshes the alert
-- and it disappears ~1.6s after the last tick (you left the area or it ended).
local TICK_HOLD = 1.6

function PA:OnThreatTick(kind)
    if not self:Active() then return end
    local line = self.lines[kind]
    local wasShown = line and line.expires > 0

    if kind == "corrosive" and self.sv.corrosive then
        self:Show("corrosive", "ENEMY CORROSIVE", AlertColor("colCorrosive"), TICK_HOLD)
        if not wasShown then PlayAlertSound("DUEL_BOUNDARY_WARNING", "NEGATIVE_CLICK") end
    elseif kind == "negate" and self.sv.negate then
        self:Show("negate", "ENEMY NEGATE", AlertColor("colNegate"), TICK_HOLD)
        if not wasShown then PlayAlertSound("DUEL_BOUNDARY_WARNING", "NEGATIVE_CLICK") end
    end
end

-- EVENT_COMBAT_EVENT, already filtered to target = player and a damage result.
function PA:OnDamageToPlayer(abilityName, sourceType, abilityId)
    -- Ignore our own abilities (e.g. we are the DK with Corrosive Armor).
    if sourceType == COMBAT_UNIT_TYPE_PLAYER then return end
    local kind = AbilityKind(abilityId, abilityName)
    if kind then self:OnThreatTick(kind) end
end

-- EVENT_EFFECT_CHANGED on the player: catches the Negate silence debuff even
-- if the globe's damage ticks are missed.
function PA:OnPlayerEffect(changeType, effectName, abilityId, beginTime, endTime)
    local kind = AbilityKind(abilityId, effectName)
    if kind ~= "negate" then return end
    if changeType == EFFECT_RESULT_FADED then
        self:Hide("negate")
    else
        self:OnThreatTick("negate")
        -- Hold the line for the debuff's remaining time when the game gives one.
        if endTime and beginTime and endTime > beginTime and self.lines.negate.expires > 0 then
            self.lines.negate.expires = math.max(self.lines.negate.expires, endTime)
        end
    end
end

---------------------------------------------------------------------------
-- Potion reminder
---------------------------------------------------------------------------

-- GUESS: reads the currently selected quickslot (the one the quickslot button
-- uses). Needs a check in game that these calls behave this way on console.
function PA:GetPotionState()
    if not GetCurrentQuickslot then return "unknown" end
    local slot = GetCurrentQuickslot()
    local cat  = HOTBAR_CATEGORY_QUICKSLOT_WHEEL
    if not slot or not cat then return "unknown" end

    local link = GetSlotItemLink(slot, cat)
    if not link or link == "" then return "empty" end
    self.potionLink = link -- 1.6.5: kept, so the same text isn't made again 4x a second
    if GetItemLinkItemType(link) ~= ITEMTYPE_POTION then return "notpotion" end

    if GetSlotItemCount then
        local count = GetSlotItemCount(slot, cat)
        if count and count <= 0 then return "empty" end
    end

    local remain = GetSlotCooldownInfo(slot, cat)
    if remain and remain > 0 then return "cooldown" end
    return "ready"
end

function PA:CheckPotion()
    if not self.sv.potion or not self:Active() then return end
    -- 0.5.6: nothing to drink while dead (your health reads 0, which looked
    -- like "low"), and a 3 second pause after you're back up.
    local dead = IsUnitDead("player") or (IsUnitDeadOrReincarnating and IsUnitDeadOrReincarnating("player"))
    if dead then
        self.potionNextAt = Now() + 3
        if not self.potionDead then
            self.potionDead = true
            self:Hide("potion")
        end
        return
    end
    self.potionDead = false
    if not IsUnitInCombat("player") then
        self.potionNextAt = 0
        self.warnedEmpty = false
        return
    end

    local state = self:GetPotionState()
    if state == "empty" and not self.warnedEmpty then
        self.warnedEmpty = true
        self:Show("potion", "NO POTIONS", GREY, 3)
        return
    end
    if state ~= "ready" then
        if state == "cooldown" then self:Hide("potion") end
        return
    end

    if self.sv.potionMode == "low" then
        local pct = self.sv.potionLowPct
        local low = PowerPct(POWER_HEALTH) < pct or PowerPct(POWER_STAMINA) < pct or PowerPct(POWER_MAGICKA) < pct
        if not low then return end
    end

    local t = Now()
    if t < (self.potionNextAt or 0) then return end
    self.potionNextAt = t + self.sv.potionRepeat
    self:Show("potion", "USE POTION", AlertColor("colPotion"), 3)
    PlayAlertSound("NEGATIVE_CLICK")
end

---------------------------------------------------------------------------
-- Food reminder
---------------------------------------------------------------------------

-- GUESS: the game has no "is this food" flag, so a food/drink buff is taken to
-- be a timed buff lasting between 15 minutes and 3 hours, skipping experience
-- scrolls and similar. Use "List my timed buffs" in the settings to check
-- what it sees.
--
-- 0.5.1 (false EAT FOOD with Bewitched Sugar Skulls, a 2-hour event food):
--   * No longer requires the game to say you cast the buff yourself. Event
--     and Crown foods may not be flagged that way.
--   * Uses the longer of "total length" and "time left". After a login or
--     load screen the game can restart a buff's start time, which made a
--     food with time left look too short.
--   * Remembers every buff it has recognised as food (saved per account),
--     so that food still counts later even if the game stops sending a
--     timer for it.
--   * Needs two misses in a row before it says EAT FOOD, so a buff list
--     that is still loading doesn't trigger it.
local FOOD_MIN_SECONDS = 15 * 60
local FOOD_MAX_SECONDS = 3 * 60 * 60
local FOOD_IDS_MAX = 200
-- 0.7.7: Cyrodiil's Ayleid Well buff (Max Health, about 30 minutes) was taken
-- for food, so REBUFF FOOD showed when the well buff was ending. Added
-- "ayleid" here, and when more than one buff looks like food the
-- one with the longest total time wins (real food lasts 1 to 2 hours).
local NOT_FOOD_WORDS = { "experience", "skill line", "alliance", "scroll", "pelinal", "battle spirit",
                         "boon", "ambrosia", "mundus", "vampir", "lycanthrop", "werewolf",
                         "ayleid" }

-- All buffs on the player. "timed" is false when the game sends no timer.
local function GetPlayerBuffs()
    local list = {}
    for i = 1, GetNumBuffs("player") do
        local name, started, ending, _, _, _, _, _, _, _, abilityId, _, castByPlayer = GetUnitBuffInfo("player", i)
        local timed = (ending and started and ending > started) and true or false
        list[#list + 1] = { name = name, started = started or 0, ending = ending or 0, id = abilityId,
                            castByPlayer = castByPlayer, timed = timed }
    end
    return list
end

function PA:KnownFoodIds()
    self.sv.foodIds = self.sv.foodIds or {}
    return self.sv.foodIds
end

function PA:RememberFood(abilityId)
    if not abilityId or abilityId == 0 then return end
    local ids = self:KnownFoodIds()
    if ids[abilityId] then return end
    local count = 0
    for _ in pairs(ids) do count = count + 1 end
    if count >= FOOD_IDS_MAX then return end
    ids[abilityId] = true
end

-- 1.6.5: is this buff on the "not food" list? Asked once per ability.
local notFood = {}
local function IsNotFood(abilityId, name)
    if not abilityId or abilityId == 0 then return NameMatches(name, NOT_FOOD_WORDS) end
    local v = notFood[abilityId]
    if v == nil then v = NameMatches(name, NOT_FOOD_WORDS); notFood[abilityId] = v end
    return v
end

-- Returns the food buff, or nil. A buff found only by its remembered id and
-- with no timer is returned with timed = false (time left unknown).
-- 1.6.5: reads the buffs without making a table for each; the answer is one
-- table that is filled in again on each call.
local foundFood = {}
local keptText = {} -- buff names and icon paths, kept so they aren't made again each time
function PA:FindFoodBuff()
    local t = Now()
    local ids = self:KnownFoodIds()
    local bestLength, bestIndex, idIndex
    for i = 1, GetNumBuffs("player") do
        local name, started, ending, _, _, icon, _, _, _, _, abilityId = GetUnitBuffInfo("player", i)
        if name then keptText[name] = true end
        if icon then keptText[icon] = true end
        if IsNotFood(abilityId, name) then
            -- 0.7.7: forget a buff that was wrongly learned as food (Ayleid Well).
            if abilityId and ids[abilityId] then ids[abilityId] = nil end
        elseif ending and started and ending > started then
            local length = math.max(ending - started, ending - t)
            if (length >= FOOD_MIN_SECONDS and length <= FOOD_MAX_SECONDS) or (abilityId and ids[abilityId]) then
                if not bestIndex or length > bestLength then bestIndex, bestLength = i, length end
            end
        elseif abilityId and ids[abilityId] and not idIndex then
            idIndex = i
        end
    end
    local index = bestIndex or idIndex
    if not index then return nil end
    local name, started, ending, _, _, _, _, _, _, _, abilityId = GetUnitBuffInfo("player", index)
    foundFood.name, foundFood.started, foundFood.ending = name, started or 0, ending or 0
    foundFood.id, foundFood.timed = abilityId, bestIndex ~= nil
    if bestIndex then self:RememberFood(abilityId) end
    return foundFood
end

function PA:CheckFood()
    if not self.sv.food or not self:Active() then return end
    if IsUnitDead("player") then return end
    local t = Now()
    if t < (self.foodNextAt or 0) then return end

    local buff = self:FindFoodBuff()
    if not buff then
        -- Don't nag mid-fight; eating has a short animation lock.
        if IsUnitInCombat("player") then return end
        -- 0.5.1: two misses in a row (5 seconds apart) before warning.
        self.foodMisses = (self.foodMisses or 0) + 1
        if self.foodMisses < 2 then return end
        self.foodMisses = 0
        self.foodNextAt = t + self.sv.foodRepeat
        self:Show("food", "EAT FOOD", AlertColor("colFood"), 5)
        PlayAlertSound("NEGATIVE_CLICK")
        return
    end

    self.foodMisses = 0
    if not buff.timed then return end -- known food, but the game sent no timer: stay quiet
    local left = buff.ending - t
    -- Early warning: rebuff when the time left reaches the player's setting (default 5 min).
    if left <= self.sv.foodWarnMinutes * 60 then
        self.foodNextAt = t + 60
        self:Show("food", string.format("REBUFF FOOD: %d MIN LEFT", math.max(1, zo_ceil(left / 60))), AlertColor("colFood"), 5)
        if self.foodWarnedFor ~= buff.ending then
            -- one sound per food buff, on the first warning
            self.foodWarnedFor = buff.ending
            PlayAlertSound("NEGATIVE_CLICK")
        end
    end
end

function PA:ListTimedBuffs()
    local t = Now()
    d("[PvP Alerts] Buffs on you:")
    for _, buff in ipairs(GetPlayerBuffs()) do
        local timing
        if buff.timed then
            timing = string.format("%d min total, %d min left",
                zo_floor((buff.ending - buff.started) / 60), zo_floor((buff.ending - t) / 60))
        else
            timing = "no timer"
        end
        d(string.format("  %s (id %s) %s%s%s", tostring(buff.name), tostring(buff.id), timing,
            buff.castByPlayer == false and ", not cast by you" or "",
            self:KnownFoodIds()[buff.id] and ", known food" or ""))
    end
    local food = self:FindFoodBuff()
    d("  Counted as food: " .. (food and tostring(food.name) or "none"))
end

---------------------------------------------------------------------------
-- Test
---------------------------------------------------------------------------

-- Every alert, as the player sees it with their colours.
local PREVIEWS = {
    { id = "break",     text = "BREAK FREE",      color = "colBreak" },
    { id = "roll",      text = "DODGE ROLL",      color = "colRoll" },
    { id = "negate",    text = "ENEMY NEGATE",    color = "colNegate" },
    { id = "corrosive", text = "ENEMY CORROSIVE", color = "colCorrosive" },
    { id = "potion",    text = "USE POTION",      color = "colPotion" },
    { id = "food",      text = "EAT FOOD",        color = "colFood" },
    { id = "rebuff",    text = "REBUFF FOOD: 5 MIN LEFT", color = "colFood" },
}

-- Shows one alert for 3 seconds (also over the Bad Batch menu).
function PA:Preview(id)
    for _, p in ipairs(PREVIEWS) do
        if p.id == id then
            self:Show("preview", p.text, AlertColor(p.color), 3, true)
            PlayAlertSound("DUEL_BOUNDARY_WARNING", "NEGATIVE_CLICK")
            return
        end
    end
end

-- Shows each alert one after another, 2 seconds apiece.
function PA:ShowTest()
    self.testRun = (self.testRun or 0) + 1
    local run = self.testRun
    for i, p in ipairs(PREVIEWS) do
        zo_callLater(function()
            if self.testRun ~= run then return end -- a newer test started
            self:Show("preview", p.text, AlertColor(p.color), (i == #PREVIEWS) and 2 or 2.2, true)
        end, (i - 1) * 2000)
    end
    PlayAlertSound("DUEL_BOUNDARY_WARNING", "NEGATIVE_CLICK")
end

---------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------

function PA:RegisterEvents()
    local em = EVENT_MANAGER
    local function TargetIsPlayer(namespace)
        em:AddFilterForEvent(namespace, EVENT_COMBAT_EVENT,
            REGISTER_FILTER_TARGET_COMBAT_UNIT_TYPE, COMBAT_UNIT_TYPE_PLAYER,
            REGISTER_FILTER_IS_ERROR, false)
    end

    -- One registration per result so the game filters in C before Lua runs
    -- (cheaper in big Cyrodiil fights).
    for _, cc in ipairs(CC_TYPES) do
        local result = _G[cc.result]
        if result then
            local ns = ADDON_NAME .. "_CC_" .. cc.result
            em:RegisterForEvent(ns, EVENT_COMBAT_EVENT,
                function(_, _, _, _, _, _, _, sourceType) self:OnCrowdControl(cc, sourceType) end)
            TargetIsPlayer(ns)
            em:AddFilterForEvent(ns, EVENT_COMBAT_EVENT, REGISTER_FILTER_COMBAT_RESULT, result)
        end
    end

    if ACTION_RESULT_BREAK_FREE then
        local ns = ADDON_NAME .. "_BreakFree"
        em:RegisterForEvent(ns, EVENT_COMBAT_EVENT, function() self:OnBreakFree() end)
        em:AddFilterForEvent(ns, EVENT_COMBAT_EVENT,
            REGISTER_FILTER_SOURCE_COMBAT_UNIT_TYPE, COMBAT_UNIT_TYPE_PLAYER,
            REGISTER_FILTER_COMBAT_RESULT, ACTION_RESULT_BREAK_FREE)
    end

    for _, name in ipairs(DAMAGE_RESULTS) do
        local result = _G[name]
        if result then
            local ns = ADDON_NAME .. "_DMG_" .. name
            em:RegisterForEvent(ns, EVENT_COMBAT_EVENT,
                function(_, _, _, abilityName, _, _, _, sourceType, _, _, _, _, _, _, _, _, abilityId)
                    self:OnDamageToPlayer(abilityName, sourceType, abilityId)
                end)
            TargetIsPlayer(ns)
            em:AddFilterForEvent(ns, EVENT_COMBAT_EVENT, REGISTER_FILTER_COMBAT_RESULT, result)
        end
    end

    em:RegisterForEvent(ADDON_NAME .. "_Mount", EVENT_MOUNTED_STATE_CHANGED, function()
        self.mountQuietUntil = GetFrameTimeMilliseconds() + MOUNT_QUIET_MS
        self:Hide("cc")
    end)

    em:RegisterForEvent(ADDON_NAME .. "_Effect", EVENT_EFFECT_CHANGED,
        function(_, changeType, _, effectName, _, beginTime, endTime, _, _, _, _, _, _, _, _, abilityId)
            self:OnPlayerEffect(changeType, effectName, abilityId, beginTime, endTime)
        end)
    em:AddFilterForEvent(ADDON_NAME .. "_Effect", EVENT_EFFECT_CHANGED, REGISTER_FILTER_UNIT_TAG, "player")

    if EVENT_PLAYER_DEAD then
        em:RegisterForEvent(ADDON_NAME .. "_Dead", EVENT_PLAYER_DEAD, function()
            self:Hide("potion")
            self:Hide("food")
        end)
    end

    em:RegisterForEvent(ADDON_NAME .. "_Activated", EVENT_PLAYER_ACTIVATED, function()
        self:UpdateZone()
        self.foodNextAt = Now() + 10 -- give buffs a moment to load after a zone change
        self.foodMisses = 0
    end)

    -- Light 4x-per-second tick for expiring lines; potion/food checks are cheap.
    local foodTimer = 0
    em:RegisterForUpdate(ADDON_NAME .. "_Tick", 250, function()
        self:UpdateHud()
        self:ExpireLines()
        self:CheckPotion()
        foodTimer = foodTimer + 1
        if foodTimer >= 20 then -- every 5 seconds
            foodTimer = 0
            self:CheckFood()
        end
    end)
end

---------------------------------------------------------------------------
-- Settings (LibHarvensAddonSettings / LibVotans on console)
---------------------------------------------------------------------------

function PA:CreateSettingsMenu()
    local LHAS = LibHarvensAddonSettings or LibVotans
    if not LHAS then return end

    local panel = LHAS:AddAddon(self.displayName, { allowDefaults = true, allowRefresh = true })
    if not panel then return end

    local sv, def = self.sv, self.defaults

    local function Section(label)
        panel:AddSetting({ type = LHAS.ST_SECTION, label = label })
    end
    local function Checkbox(key, label, tooltip, disable)
        panel:AddSetting({
            type = LHAS.ST_CHECKBOX, label = label, tooltip = tooltip, default = def[key],
            getFunction = function() return sv[key] end,
            setFunction = function(value) sv[key] = value; self:UpdateZone() end,
            disable = disable,
        })
    end
    local function Slider(key, label, tooltip, min, max, step, onSet, disable)
        panel:AddSetting({
            type = LHAS.ST_SLIDER, label = label, tooltip = tooltip, default = def[key],
            min = min, max = max, step = step,
            getFunction = function() return sv[key] end,
            setFunction = function(value) sv[key] = value; if onSet then onSet() end end,
            disable = disable,
        })
    end

    Section("General")
    Checkbox("pvpOnly", "Only in PvP zones", "Alerts only in Cyrodiil and Imperial City (plus battlegrounds if on).")
    Checkbox("battlegrounds", "Include battlegrounds", nil, function() return not sv.pvpOnly end)
    Checkbox("sound", "Play sounds")
    Slider("offsetY", "Vertical position", "Pixels from screen centre. Negative is higher.", -500, 500, 10, function() self:ApplyLayout() end)
    Slider("scale", "Size (%)", nil, 50, 200, 5, function() self:ApplyLayout() end)
    panel:AddSetting({
        type = LHAS.ST_BUTTON, label = "Preview alerts", buttonText = "Test",
        tooltip = "Shows every alert for 5 seconds. Close the menu to see them.",
        clickHandler = function() self:ShowTest() end,
    })

    Section("Enemy ultimates")
    Checkbox("corrosive", "Corrosive Armor", "When an enemy Dragonknight's Corrosive Armor aura is hitting you.")
    Checkbox("negate", "Negate", "When you are inside an enemy Negate Magic, Suppression Field or Absorption Field.")

    Section("Crowd control")
    Checkbox("cc", "Crowd control alerts", "Tells you to Break Free, Dodge Roll or move when you are CC'd.")
    Checkbox("ccSnare", "Include snares", "Snares are constant in Cyrodiil, so this is off by default.", function() return not sv.cc end)
    Checkbox("ccStagger", "Include staggers", nil, function() return not sv.cc end)
    Slider("ccSeconds", "CC alert time (sec)", nil, 1, 6, 0.5, nil, function() return not sv.cc end)
    Slider("lowStamPct", "Low stamina warning (%)", "Adds LOW STAMINA to Break Free alerts below this.", 0, 80, 5, nil, function() return not sv.cc end)

    Section("Potion")
    Checkbox("potion", "Potion reminder", "Uses the potion on your selected quickslot.")
    panel:AddSetting({
        type = LHAS.ST_DROPDOWN, label = "Remind me", default = def.potionMode,
        items = {
            { name = "Whenever it's ready in combat", data = "ready" },
            { name = "Only when health or resources are low", data = "low" },
        },
        getFunction = function()
            return sv.potionMode == "low" and "Only when health or resources are low" or "Whenever it's ready in combat"
        end,
        setFunction = function(_, name, item) sv.potionMode = item and item.data or "ready" end,
        disable = function() return not sv.potion end,
    })
    Slider("potionLowPct", "Low threshold (%)", "Health, stamina or magicka below this.", 10, 90, 5, nil,
        function() return not sv.potion or sv.potionMode ~= "low" end)
    Slider("potionRepeat", "Repeat every (sec)", nil, 3, 60, 1, nil, function() return not sv.potion end)

    Section("Food")
    Checkbox("food", "Food reminder")
    Slider("foodWarnMinutes", "Rebuff warning (min left)", "Shows REBUFF FOOD when your food buff has this many minutes left.", 1, 30, 1, nil, function() return not sv.food end)
    Slider("foodRepeat", "No-food reminder every (sec)", nil, 30, 600, 30, nil, function() return not sv.food end)
    panel:AddSetting({
        type = LHAS.ST_BUTTON, label = "Check food detection", buttonText = "List my timed buffs",
        tooltip = "Prints your timed buffs to chat and which one counts as food.",
        clickHandler = function() self:ListTimedBuffs() end,
    })
end

---------------------------------------------------------------------------
-- Bad Batch menu pages (main menu > Bad Batch > Alerts)
---------------------------------------------------------------------------

function PA:RegisterBadBatchMenu()
    if not (BadBatch and BadBatch.RegisterTool) then return end
    if BadBatch.OnEnabledChanged then
        BadBatch:OnEnabledChanged(function(on)
            if not on then for _, slot in ipairs(SLOTS) do self:Hide(slot) end end
        end)
    end
    local sv, def = self.sv, self.defaults

    local function Toggle(key, label, tooltip, disabled)
        return {
            type = "toggle", label = label, tooltip = tooltip, default = def[key],
            get = function() return sv[key] end,
            set = function(value) sv[key] = value; self:UpdateZone() end,
            disabled = disabled,
        }
    end
    local function Slider(key, label, tooltip, min, max, step, onSet, disabled, unit)
        return {
            type = "slider", label = label, tooltip = tooltip, default = def[key],
            min = min, max = max, step = step, unit = unit,
            get = function() return sv[key] end,
            set = function(value) sv[key] = value; if onSet then onSet() end end,
            disabled = disabled,
        }
    end
    local function ApplyLayout() self:ApplyLayout() self:Preview("break") end -- preview so you see the change

    local colorChoices = {}
    for i, c in ipairs(ALERT_COLORS) do colorChoices[i] = { name = c.name, data = c.data } end
    -- Colour picker that previews the alert as you change it.
    local function Colour(key, label, previewId, disabled)
        return {
            type = "choice", label = label, default = def[key], choices = colorChoices,
            tooltip = "Left or right changes the colour and shows the alert for 3 seconds, so you see it as you pick.",
            get = function() return sv[key] end,
            set = function(value) sv[key] = value; self:Preview(previewId) end,
            disabled = disabled,
        }
    end
    local function PreviewButton(label, previewId, disabled)
        return {
            type = "button", label = label, buttonText = "PREVIEW",
            tooltip = "Shows this alert for 3 seconds, over this menu.",
            onClick = function() self:Preview(previewId) end,
            disabled = disabled,
        }
    end
    local function NoCorrosive() return not sv.corrosive end
    local function NoNegate() return not sv.negate end
    local function NoCC() return not sv.cc end
    local function NoPotion() return not sv.potion end
    local function NoFood() return not sv.food end

    BadBatch:RegisterTool({
        id = "pvpalerts",
        icon = "BadBatch/textures/bb_alerts.dds",
        name = "Alerts",
        order = 20,
        isOn = function() return sv.enabled ~= false end,
        description = "On-screen PvP alerts: enemy Corrosive Armor and Negate, crowd control with what to press, potion and food reminders.",
        pages = {
            {
                name = "General",
                description = "Where alerts show up and when they are active.",
                options = {
                    { type = "toggle", label = "Enabled", default = def.enabled,
                      tooltip = "Turns all Alerts on or off. Your other Alerts settings are kept.",
                      get = function() return sv.enabled ~= false end,
                      set = function(value)
                          sv.enabled = value
                          if not value then for _, slot in ipairs(SLOTS) do self:Hide(slot) end end
                      end },
                    { type = "button", label = "Test all alerts", buttonText = "TEST",
                      tooltip = "Shows each alert one after another, 2 seconds apiece, over this menu. Every alert uses the same size and spot.",
                      onClick = function() self:ShowTest() end },
                    Toggle("pvpOnly", "Only in PvP zones", "Alerts only in Cyrodiil and Imperial City (plus battlegrounds if on)."),
                    Toggle("battlegrounds", "Include battlegrounds", "Also alert in battlegrounds.", function() return not sv.pvpOnly end),
                    Toggle("sound", "Play sounds", "Plays a sound with each alert."),
                    Slider("scale", "Size", "Size of every alert. Previews as you change it.", 50, 200, 5, ApplyLayout, nil, "%"),
                    Slider("offsetY", "Vertical position", "Where alerts show, in pixels from screen centre. Negative is higher. Previews as you change it.", -500, 500, 10, ApplyLayout, nil, " px"),
                },
            },
            {
                name = "Enemy ultimates",
                description = "Alerts when an enemy ultimate is hitting you.",
                options = {
                    Toggle("corrosive", "Corrosive Armor", "When an enemy Dragonknight's Corrosive Armor aura is hitting you."),
                    Toggle("negate", "Negate", "When you are inside an enemy Negate Magic, Suppression Field or Absorption Field."),
                    Colour("colCorrosive", "ENEMY CORROSIVE colour", "corrosive", NoCorrosive),
                    Colour("colNegate", "ENEMY NEGATE colour", "negate", NoNegate),
                },
            },
            {
                name = "Crowd control",
                description = "Tells you to Break Free, Dodge Roll or move when you are CC'd.",
                options = {
                    Toggle("cc", "Crowd control alerts", "Tells you to Break Free, Dodge Roll or move when you are CC'd."),
                    Toggle("ccSnare", "Include snares", "Snares are constant in Cyrodiil, so this is off by default.", NoCC),
                    Toggle("ccStagger", "Include staggers", "Staggers are short and can't be broken.", NoCC),
                    Slider("ccSeconds", "CC alert time", "How long the alert stays up when the game doesn't say when the CC ends.", 1, 6, 0.5, nil, NoCC, " sec"),
                    Slider("lowStamPct", "Low stamina warning", "Adds LOW STAMINA to Break Free alerts below this.", 0, 80, 5, nil, NoCC, "%"),
                    Colour("colBreak", "BREAK FREE colour", "break", NoCC),
                    Colour("colRoll", "DODGE ROLL colour", "roll", NoCC),
                },
            },
            {
                name = "Potion",
                description = "Reminds you to drink the potion on your selected quickslot.",
                options = {
                    Toggle("potion", "Potion reminder", "Uses the potion on your selected quickslot."),
                    { type = "choice", label = "Remind me", default = def.potionMode,
                      tooltip = "Whenever it's ready in combat, or only when health, stamina or magicka is low.",
                      choices = {
                          { name = "When ready", data = "ready" },
                          { name = "When low", data = "low" },
                      },
                      get = function() return sv.potionMode end,
                      set = function(value) sv.potionMode = value end,
                      disabled = NoPotion },
                    Slider("potionLowPct", "Low threshold", "Health, stamina or magicka below this.", 10, 90, 5, nil,
                        function() return not sv.potion or sv.potionMode ~= "low" end, "%"),
                    Slider("potionRepeat", "Repeat every", "Seconds between reminders while the potion stays ready.", 3, 60, 1, nil, NoPotion, " sec"),
                    Colour("colPotion", "USE POTION colour", "potion", NoPotion),
                },
            },
            {
                name = "Food",
                description = "Warns when your food buff is running out, or missing.",
                options = {
                    Toggle("food", "Food reminder", "Warns when your food is running out, or you have none."),
                    Slider("foodWarnMinutes", "Rebuff warning", "Shows REBUFF FOOD when your food buff has this many minutes left. When it runs out you get the EAT FOOD alert.", 1, 30, 1, nil, NoFood, " min left"),
                    Slider("foodRepeat", "No-food reminder every", "Seconds between EAT FOOD reminders (out of combat only).", 30, 600, 30, nil, NoFood, " sec"),
                    Colour("colFood", "Food alerts colour", "food", NoFood),
                    PreviewButton("Preview REBUFF FOOD", "rebuff", NoFood),
                    { type = "button", label = "Check food detection", buttonText = "LIST BUFFS",
                      tooltip = "Prints your timed buffs to chat and which one counts as food.",
                      onClick = function() self:ListTimedBuffs() end },
                },
            },
        },
    })
end

---------------------------------------------------------------------------
-- Init
---------------------------------------------------------------------------

function PA:Initialize()
    self.sv = ZO_SavedVars:NewAccountWide("PvPAlerts_SV", SV_VERSION, nil, self.defaults)
    if self.sv.potionMode ~= "ready" and self.sv.potionMode ~= "low" then
        self.sv.potionMode = self.defaults.potionMode
    end
    -- 0.4.2: alerts moved to one spot (where ENEMY CORROSIVE was). Move
    -- setups still on the old default position there, once.
    if not self.sv.oneSpotMigrated then
        if self.sv.offsetY == -180 then self.sv.offsetY = self.defaults.offsetY end
        self.sv.oneSpotMigrated = true
    end
    -- 0.4.0: switch existing setups to the new "when low" default once.
    if not self.sv.potionLowMigrated then
        self.sv.potionMode = "low"
        self.sv.potionLowMigrated = true
    end

    self.inPvP = false
    self.potionNextAt = 0
    self.foodNextAt = 0

    self:CreateDisplay()
    self:CreateSettingsMenu()
    self:RegisterBadBatchMenu()
    self:RegisterEvents()

    -- Slash commands, for anyone typing in chat with a keyboard.
    SLASH_COMMANDS["/pvpalerts"] = function(arg)
        arg = Lower(arg)
        if arg == "buffs" then self:ListTimedBuffs() else self:ShowTest() end
    end
end

-- Bundled in the Bad Batch add-on: wait for "BadBatch" to load, not our own name.
local HOST_ADDON = "BadBatch"

local function OnAddOnLoaded(_, addonName)
    if addonName ~= HOST_ADDON then return end
    EVENT_MANAGER:UnregisterForEvent(ADDON_NAME, EVENT_ADD_ON_LOADED)
    PA:Initialize()
end

EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_ADD_ON_LOADED, OnAddOnLoaded)
