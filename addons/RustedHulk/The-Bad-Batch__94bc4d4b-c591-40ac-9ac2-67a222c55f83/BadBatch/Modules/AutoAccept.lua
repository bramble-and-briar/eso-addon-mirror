--[[
    Auto Accept
    Part of "The Bad Batch" PvP suite for The Elder Scrolls Online (PS5 / console), by RustedHulk.

    Accepts the "Campaign Ready" pop-up for you ("You may now enter the
    Cyrodiil campaign ... Expires in 45s"), so you don't miss your spot while
    you're in a menu or away from the controller.
    Cyrodiil and Imperial City each have their own On/Off.

    How it works (checked against the game's UI source, Dec 2026,
    esoui/ingame/playertoplayer/playertoplayer.lua):
      * The game raises EVENT_CAMPAIGN_QUEUE_STATE_CHANGED(campaignId, isGroup,
        state). When state is CAMPAIGN_QUEUE_REQUEST_STATE_CONFIRMING it shows
        the Campaign Ready prompt, whose Accept button calls
        ConfirmCampaignEntry(campaignId, isGroup, true).
      * We make the same call. When the state changes, the game removes its own
        prompt.
      * Imperial City vs Cyrodiil: IsImperialCityCampaign(campaignId).
      GUESS: that ConfirmCampaignEntry is allowed for add-ons on console (other
      console add-ons do this). The call is wrapped in pcall; if the console
      blocks it, Status says so and the game's own prompt stays up.

    1.7.3 (RustedHulk's ask) adds two more chores, each on its own page:
      * Weapon charge: when an equipped weapon's enchant charge drops below the
        chosen level, charge it with a filled soul gem from your bag, the same
        call as the game's charge screen (soulgemitemcharger.lua):
        ChargeItemWithSoulGem(itemBag, itemSlot, gemBag, gemSlot). Checked
        when a worn item's charge changes (EVENT_INVENTORY_SINGLE_SLOT_UPDATE on
        BAG_WORN) and every 10 s as a backup. Crown soul gems are left alone
        unless "Use Crown soul gems" is on.
      * Gear repair: when you open a merchant who repairs (EVENT_OPEN_STORE +
        CanStoreRepair), call RepairAll() if your most worn piece is under the
        chosen level and you can pay GetRepairAllCost(). Same call as the
        game's Repair All button (ingamedialogs.lua).
      GUESS: both calls are allowed for add-ons on console. Both are pcall'd;
      a refusal shows on the page's "For bug reports" line.
      Memory rule (addon-memory.md): the event handlers and the 10 s check
      make no tables, closures or new strings unless they actually charge.
]]

local ADDON_NAME = "BadBatch_AutoAccept"

AutoAccept = AutoAccept or {}
local AA = AutoAccept

AA.name        = ADDON_NAME
AA.displayName = "Auto Accept"
AA.version     = "1.7.6"

local SV_VERSION = 1

local TEX_ICON = "BadBatch/textures/bb_queue.dds"

local COL_GOLD = "FFDF6E"
local COL_MUTED = "B39C90"

AA.defaults = {
    enabled   = true,
    cyrodiil  = true,
    imperial  = true,
    delay     = 3,      -- seconds before we accept (0 = at once)
    combat    = false,  -- wait until out of combat
    notice    = true,   -- show "JOINING ..." on screen
    accepted  = 0,      -- how many times we accepted (Info)
    -- 1.7.3
    charge      = true,  -- auto charge weapons
    chargeAt    = 10,    -- charge when a weapon is below this % (0 = only when empty)
    chargeCrown = false, -- also use Crown soul gems
    repair      = true,  -- auto repair at merchants
    repairAt    = 100,   -- repair when the most worn piece is below this %
    charged     = 0,     -- counts for bug reports
    repaired    = 0,
}

local CHARGE_CHOICES = {
    { name = "When empty",  data = 0 },
    { name = "Below 10%",   data = 10 },
    { name = "Below 25%",   data = 25 },
    { name = "Below 50%",   data = 50 },
}

local REPAIR_CHOICES = {
    { name = "Any wear",   data = 100 },
    { name = "Below 75%",  data = 75 },
    { name = "Below 50%",  data = 50 },
    { name = "Below 25%",  data = 25 },
}

local DELAY_CHOICES = {
    { name = "At once",    data = 0 },
    { name = "3 seconds",  data = 3 },
    { name = "5 seconds",  data = 5 },
    { name = "10 seconds", data = 10 },
}

local SAFETY_SECONDS = 3   -- never wait past this many seconds before the prompt expires
local TICK_MS = 250

local function MasterOn()
    return not (BadBatch and BadBatch.IsEnabled) or BadBatch:IsEnabled()
end

function AA:Active()
    return self.sv.enabled and MasterOn()
end

local function Refresh()
    if BadBatch and BadBatch.Refresh then BadBatch:Refresh() end
end

local function IsImperial(campaignId)
    return IsImperialCityCampaign and IsImperialCityCampaign(campaignId) or false
end

local function AreaName(campaignId)
    return IsImperial(campaignId) and "Imperial City" or "Cyrodiil"
end

local function CampaignName(campaignId)
    local n = GetCampaignName and GetCampaignName(campaignId)
    if n == nil or n == "" then return AreaName(campaignId) end
    return zo_strformat("<<1>>", n)
end

function AA:Wants(campaignId)
    if not self:Active() then return false end
    if IsImperial(campaignId) then return self.sv.imperial end
    return self.sv.cyrodiil
end

---------------------------------------------------------------------------
-- On-screen notice
---------------------------------------------------------------------------

-- 1.4.0 (RustedHulk: match the Bars / War Analytics look): one flat square
-- strip, dark backing like War Analytics (#0B0706 at 82%), no rounding, no
-- coloured line, no small label. Left: JOINING CYRODIIL in bold white. Middle:
-- campaign name and what to do, in muted text. Right: the countdown as a bold
-- gold number ("3s"). A problem shows the title in red.
-- Position: at the very top of the screen in menus (the old spot, 150 down,
-- sat on the Campaigns screen's header), and under the compass on the HUD.
local STRIP_H, PAD, GAP = 56, 22, 20
local TOP_MENU, TOP_HUD = 14, 96 -- GUESS: compass ends above 96 on PS5 gamepad HUD
local function Hex(hex, a)
    return { tonumber(hex:sub(1, 2), 16) / 255, tonumber(hex:sub(3, 4), 16) / 255, tonumber(hex:sub(5, 6), 16) / 255, a or 1 }
end
local C_BG    = Hex("0B0706", 0.82)
local C_TEXT  = Hex("F4EFEA")
local C_MUTED = Hex("B39C90")
local C_GOLD  = Hex("FFDF6E")
local C_RED   = Hex("E0675C")
local TEX_WHITE = "BadBatch/textures/bb_white.dds"

local FONT_TITLE = "ZoFontGamepadBold34"
local FONT_SUB   = "ZoFontGamepad22"
local FONT_COUNT = "ZoFontGamepadBold34"

local function GameFont(name, fallback) return _G[name] and name or fallback end

local HUD_SCENES = { hud = true, hudui = true, siegeBar = true, siegeBarUI = true }
local function HudUp()
    if not (SCENE_MANAGER and SCENE_MANAGER.IsShowing) then return true end
    for name in pairs(HUD_SCENES) do
        if SCENE_MANAGER:IsShowing(name) then return true end
    end
    return false
end

function AA:CreateNotice()
    local wm = WINDOW_MANAGER
    local tlw = wm:CreateTopLevelWindow(ADDON_NAME .. "_TLW")
    tlw:SetDimensions(1600, STRIP_H)
    tlw:SetAnchor(TOP, GuiRoot, TOP, 0, TOP_MENU)
    tlw:SetMouseEnabled(false)
    tlw:SetMovable(false)
    tlw:SetDrawTier(DT_HIGH)
    tlw:SetDrawLayer(DL_OVERLAY)

    local bg = wm:CreateControl(ADDON_NAME .. "_Bg", tlw, CT_TEXTURE)
    bg:SetTexture(TEX_WHITE)
    bg:SetColor(C_BG[1], C_BG[2], C_BG[3], C_BG[4])
    bg:SetAnchor(TOP, tlw, TOP, 0, 0)
    bg:SetHeight(STRIP_H)
    bg:SetDrawLevel(0)

    local function Lbl(suffix, font, fallback, color)
        local l = wm:CreateControl(ADDON_NAME .. suffix, bg, CT_LABEL)
        l:SetFont(GameFont(font, fallback))
        l:SetColor(color[1], color[2], color[3], color[4])
        l:SetHorizontalAlignment(TEXT_ALIGN_LEFT)
        l:SetVerticalAlignment(TEXT_ALIGN_CENTER)
        l:SetHeight(STRIP_H)
        l:SetDrawLevel(2)
        return l
    end
    local title = Lbl("_Title", FONT_TITLE, "ZoFontWinH2", C_TEXT)
    title:SetAnchor(LEFT, bg, LEFT, PAD, 0)
    local sub = Lbl("_Sub", FONT_SUB, "ZoFontWinH4", C_MUTED)
    sub:SetAnchor(LEFT, title, RIGHT, GAP, 2)
    local count = Lbl("_Count", FONT_COUNT, "ZoFontWinH2", C_GOLD)
    count:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
    count:SetAnchor(RIGHT, bg, RIGHT, -PAD, 0)

    -- Never-sized label, only to measure text.
    local ruler = wm:CreateControl(ADDON_NAME .. "_Ruler", tlw, CT_LABEL)
    ruler:SetAnchor(TOPLEFT, tlw, TOPLEFT, 0, 0)
    ruler:SetHidden(true)

    tlw.bg, tlw.title, tlw.sub, tlw.count, tlw.ruler = bg, title, sub, count, ruler
    tlw:SetHidden(true)
    self.tlw = tlw
    self.noticeUntil = 0
end

function AA:TextWidth(font, fallback, text, perChar)
    if not text or text == "" then return 0 end
    local r = self.tlw.ruler
    r:SetFont(GameFont(font, fallback))
    r:SetText(text)
    local w = r.GetTextWidth and r:GetTextWidth() or 0
    local guess = #text * perChar -- GUESS: rough width if the game can't tell us
    if not w or w <= 0 then return guess end
    return math.max(w, guess * 0.5)
end

function AA:PlaceNotice()
    local t = self.tlw
    if not t then return end
    t:ClearAnchors()
    t:SetAnchor(TOP, GuiRoot, TOP, 0, HudUp() and TOP_HUD or TOP_MENU)
end

-- opts (all optional): place = campaign name, count = seconds left, bad = true for a problem.
function AA:ShowNotice(title, sub, seconds, opts)
    if not self.tlw then return end
    if not (self.sv.notice or self.previewing) then return end
    opts = opts or {}
    local t = self.tlw
    local tc = opts.bad and C_RED or C_TEXT
    t.title:SetColor(tc[1], tc[2], tc[3], tc[4])
    local detail = sub or ""
    if opts.place and opts.place ~= "" then
        detail = (detail ~= "") and (opts.place .. "  ·  " .. detail) or opts.place
    end
    local countText = opts.count and (tostring(opts.count) .. "s") or ""
    t.title:SetText(title or "")
    t.sub:SetText(detail)
    t.count:SetText(countText)
    t.count:SetHidden(countText == "")

    local wTitle = self:TextWidth(FONT_TITLE, "ZoFontWinH2", title, 18)
    local wSub   = self:TextWidth(FONT_SUB, "ZoFontWinH4", detail, 10)
    local wCount = self:TextWidth(FONT_COUNT, "ZoFontWinH2", countText ~= "" and "88s" or "", 18)
    t.title:SetWidth(wTitle + 4)
    t.sub:SetWidth(wSub + 4)
    t.count:SetWidth(wCount + 4)
    local w = PAD + wTitle + (wSub > 0 and (GAP + wSub) or 0) + (wCount > 0 and (GAP * 2 + wCount) or 0) + PAD + 8
    t.bg:SetWidth(math.min(w, 1600))

    self:PlaceNotice()
    t:SetHidden(false)
    self.noticeUntil = GetFrameTimeSeconds() + (seconds or 3)
    self:StartTick()
end

function AA:HideNotice()
    if self.tlw then self.tlw:SetHidden(true) end
    self.noticeUntil = 0
end

---------------------------------------------------------------------------
-- Pending prompts
---------------------------------------------------------------------------

-- key = campaignId .. ":" .. (isGroup and 1 or 0)
AA.pending = {}

local function Key(campaignId, isGroup) return tostring(campaignId) .. ":" .. (isGroup and "1" or "0") end

local function Remaining(campaignId, isGroup)
    local s = GetCampaignQueueRemainingConfirmationSeconds and GetCampaignQueueRemainingConfirmationSeconds(campaignId, isGroup)
    return tonumber(s) or 45
end

function AA:Accept(p)
    self.pending[p.key] = nil
    local ok, err = pcall(ConfirmCampaignEntry, p.campaignId, p.isGroup, true)
    if ok then
        self.sv.accepted = (tonumber(self.sv.accepted) or 0) + 1
        self.lastText = p.name .. " (" .. AreaName(p.campaignId) .. ")"
        self.lastError = nil
        self:ShowNotice("JOINING " .. zo_strupper(AreaName(p.campaignId)), "Accepted for you", 3,
            { place = p.name })
    else
        self.lastError = tostring(err or "blocked")
        self:ShowNotice("ACCEPT THE POP-UP", "Bad Batch could not accept it for you", 4, { bad = true })
    end
    Refresh()
end

function AA:OnTick()
    local now = GetFrameTimeSeconds()
    local any = false
    for key, p in pairs(self.pending) do
        any = true
        local left = Remaining(p.campaignId, p.isGroup)
        local wait = p.acceptAt - now
        local inCombat = self.sv.combat and IsUnitInCombat("player")
        if not self:Wants(p.campaignId) then
            self.pending[key] = nil
            self:HideNotice()
        elseif wait <= 0 and (not inCombat or left <= SAFETY_SECONDS) then
            self:Accept(p)
        else
            local secs = math.max(1, math.ceil(wait))
            local waiting = inCombat and wait <= 0
            self:ShowNotice("JOINING " .. zo_strupper(AreaName(p.campaignId)),
                waiting and "Waiting for the fight to end, Decline to stay" or "Decline on the pop-up to stay",
                1, { place = p.name, count = (not waiting) and secs or nil })
        end
    end
    if self.noticeUntil > 0 and now >= self.noticeUntil then
        self:HideNotice()
        if self.previewing then self.previewing = false end
    end
    if not any and self.noticeUntil == 0 then self:StopTick() end
end

function AA:StartTick()
    if self.ticking then return end
    self.ticking = true
    EVENT_MANAGER:RegisterForUpdate(ADDON_NAME .. "_Tick", TICK_MS, function() self:OnTick() end)
end

function AA:StopTick()
    if not self.ticking then return end
    self.ticking = false
    EVENT_MANAGER:UnregisterForUpdate(ADDON_NAME .. "_Tick")
end

function AA:OnConfirming(campaignId, isGroup)
    if not self:Wants(campaignId) then return end
    local key = Key(campaignId, isGroup)
    if self.pending[key] then return end
    local left = Remaining(campaignId, isGroup)
    local delay = tonumber(self.sv.delay) or 0
    delay = math.min(delay, math.max(0, left - SAFETY_SECONDS))
    self.pending[key] = {
        key = key,
        campaignId = campaignId,
        isGroup = isGroup,
        name = CampaignName(campaignId),
        acceptAt = GetFrameTimeSeconds() + delay,
    }
    self:StartTick()
    self:OnTick()
end

function AA:OnStateChanged(campaignId, isGroup, state)
    if state == CAMPAIGN_QUEUE_REQUEST_STATE_CONFIRMING then
        self:OnConfirming(campaignId, isGroup)
    else
        -- Accepted, declined (by the player) or expired: stop waiting.
        local key = Key(campaignId, isGroup)
        if self.pending[key] then
            self.pending[key] = nil
            self:HideNotice()
        end
    end
end

-- After a load screen or /reloadui a prompt may already be up.
function AA:ScanQueue()
    if not (GetNumCampaignQueueEntries and GetCampaignQueueEntry and GetCampaignQueueState) then return end
    for i = 1, GetNumCampaignQueueEntries() do
        local campaignId, isGroup = GetCampaignQueueEntry(i)
        if campaignId and GetCampaignQueueState(campaignId, isGroup) == CAMPAIGN_QUEUE_REQUEST_STATE_CONFIRMING then
            self:OnConfirming(campaignId, isGroup)
        end
    end
end

function AA:QueueText()
    if not (GetNumCampaignQueueEntries and GetCampaignQueueEntry) then return "Unknown" end
    local n = GetNumCampaignQueueEntries()
    if n == 0 then return "Not in a queue" end
    local names = {}
    for i = 1, n do
        local campaignId, isGroup = GetCampaignQueueEntry(i)
        if campaignId then
            names[#names + 1] = CampaignName(campaignId) .. (isGroup and " (group)" or "")
        end
    end
    return table.concat(names, ", ")
end

function AA:StatusText()
    local sv = self.sv
    if not sv.enabled then return "Off" end
    if not MasterOn() then return "Off: All Tools is off" end
    if not (sv.cyrodiil or sv.imperial) then return "Off: Cyrodiil and Imperial City are both off" end
    if self.lastError then return "Blocked by the console, accept by hand" end
    if next(self.pending) then return "Accepting..." end
    return "Ready"
end

function AA:Preview()
    self.previewing = true
    self:ShowNotice("JOINING CYRODIIL", "Decline on the pop-up to stay", 5, { place = "Preview", count = 3 })
end

---------------------------------------------------------------------------
-- Weapon charge (1.7.3)
---------------------------------------------------------------------------

local WEAPON_SLOTS = { EQUIP_SLOT_MAIN_HAND, EQUIP_SLOT_OFF_HAND, EQUIP_SLOT_BACKUP_MAIN, EQUIP_SLOT_BACKUP_OFF }
local CHARGE_RETRY_S = 5   -- don't try the same weapon again sooner than this
AA.chargeTried = {}        -- slot -> last try time (numbers only, reused)

local function NeedsCharge(slot, below)
    if not (IsItemChargeable and IsItemChargeable(BAG_WORN, slot)) then return false end
    local charges, maxCharges = GetChargeInfoForItem(BAG_WORN, slot)
    if not maxCharges or maxCharges <= 0 then return false end
    if below <= 0 then return charges <= 0 end
    return charges * 100 < maxCharges * below
end

-- Best filled gem in the backpack: a normal one first, Crown ones only if allowed.
local function FindGem(allowCrown)
    local crownSlot
    local size = GetBagSize(BAG_BACKPACK)
    for slot = 0, size - 1 do
        if IsItemSoulGem(SOUL_GEM_TYPE_FILLED, BAG_BACKPACK, slot) then
            local crown = IsItemFromCrownStore and IsItemFromCrownStore(BAG_BACKPACK, slot)
            if not crown then return slot end
            if allowCrown and not crownSlot then crownSlot = slot end
        end
    end
    return crownSlot
end

function AA:ChargeActive()
    return self:Active() and self.sv.charge
end

function AA:ConfirmCharge()
    local slot = self.watchSlot
    if not slot then return end
    local now = GetChargeInfoForItem(BAG_WORN, slot)
    if now and now > self.watchBefore then
        self.watchSlot = nil
        self.sv.charged = (tonumber(self.sv.charged) or 0) + 1
        local name = zo_strformat("<<1>>", GetItemName(BAG_WORN, slot))
        self.chargeStatus = "Charged " .. name
        self:ShowNotice("WEAPON CHARGED", name, 2)
    end
end

function AA:CheckCharge()
    self:ConfirmCharge()
    if not self:ChargeActive() then return end
    if IsUnitDead("player") then return end
    local below = tonumber(self.sv.chargeAt) or 10
    local now = GetFrameTimeSeconds()
    for i = 1, #WEAPON_SLOTS do
        local slot = WEAPON_SLOTS[i]
        if NeedsCharge(slot, below) and now - (self.chargeTried[slot] or -99) >= CHARGE_RETRY_S then
            self.chargeTried[slot] = now
            local gem = FindGem(self.sv.chargeCrown)
            if not gem then
                if not self.noGemWarned then
                    self.noGemWarned = true
                    self.chargeStatus = "No filled soul gems"
                    self:ShowNotice("NO SOUL GEMS", "Bad Batch can't charge your weapon", 3, { bad = true })
                end
                return
            end
            self.noGemWarned = false
            local before = GetChargeInfoForItem(BAG_WORN, slot)
            local ok, err = pcall(ChargeItemWithSoulGem, BAG_WORN, slot, BAG_BACKPACK, gem)
            if ok then
                -- The server may still refuse, so only say "charged" once the charge goes up.
                self.watchSlot, self.watchBefore = slot, before or 0
                self.chargeStatus = "Asked to charge, waiting"
            else
                self.chargeStatus = "Blocked: " .. tostring(err or "?")
            end
            return -- one weapon per check; the next check does the next one
        end
    end
end

function AA:OnWornSlotUpdate(slot, updateReason)
    if updateReason ~= INVENTORY_UPDATE_REASON_ITEM_CHARGE and updateReason ~= INVENTORY_UPDATE_REASON_DEFAULT then return end
    if slot ~= EQUIP_SLOT_MAIN_HAND and slot ~= EQUIP_SLOT_OFF_HAND and slot ~= EQUIP_SLOT_BACKUP_MAIN and slot ~= EQUIP_SLOT_BACKUP_OFF then return end
    self:CheckCharge()
end

function AA:ChargeText()
    local parts = ""
    for i = 1, #WEAPON_SLOTS do
        local slot = WEAPON_SLOTS[i]
        if IsItemChargeable and IsItemChargeable(BAG_WORN, slot) then
            local c, m = GetChargeInfoForItem(BAG_WORN, slot)
            if m and m > 0 then
                parts = parts .. (parts == "" and "" or ", ") .. math.floor(c * 100 / m + 0.5) .. "%"
            end
        end
    end
    return parts == "" and "No enchanted weapons" or parts
end

---------------------------------------------------------------------------
-- Gear repair (1.7.3)
---------------------------------------------------------------------------

local function LowestCondition()
    local low = 100
    for slot = 0, GetBagSize(BAG_WORN) - 1 do
        if DoesItemHaveDurability(BAG_WORN, slot) then
            local c = GetItemCondition(BAG_WORN, slot)
            if c and c < low then low = c end
        end
    end
    return low
end

function AA:OnOpenStore()
    if not (self:Active() and self.sv.repair) then return end
    if not (CanStoreRepair and CanStoreRepair()) then return end
    local cost = GetRepairAllCost()
    if not cost or cost <= 0 then return end
    local at = tonumber(self.sv.repairAt) or 100
    if at < 100 and LowestCondition() >= at then return end
    if cost > GetCurrencyAmount(CURT_MONEY, CURRENCY_LOCATION_CHARACTER) then
        self.repairStatus = "Not enough gold (" .. cost .. ")"
        self:ShowNotice("CAN'T REPAIR", "Not enough gold", 3, { bad = true })
        return
    end
    local ok, err = pcall(RepairAll)
    if ok then
        self.sv.repaired = (tonumber(self.sv.repaired) or 0) + 1
        local gold = ZO_CommaDelimitNumber and ZO_CommaDelimitNumber(cost) or tostring(cost)
        self.repairStatus = "Repaired for " .. gold .. " gold"
        self:ShowNotice("GEAR REPAIRED", gold .. " gold", 3)
    else
        self.repairStatus = "Blocked: " .. tostring(err or "?")
    end
end

---------------------------------------------------------------------------
-- Bad Batch menu
---------------------------------------------------------------------------

function AA:RegisterBadBatchMenu()
    if not (BadBatch and BadBatch.RegisterTool) then return end
    local sv, def = self.sv, self.defaults
    local function Off() return not sv.enabled end

    BadBatch:RegisterTool({
        id = "autoaccept",
        icon = TEX_ICON,
        name = "Auto Accept",
        order = 25,
        isOn = function() return sv.enabled end,
        description = "Accepts the Campaign Ready pop-up for you, charges your weapons and repairs your gear.",
        pages = {
            {
                name = "Queue",
                description = "Queue as normal. When the Campaign Ready pop-up shows, Bad Batch presses Accept for you.",
                options = {
                    { type = "toggle", label = "Enabled", default = def.enabled,
                      tooltip = "Turns all of Auto Accept on or off: the queue pop-up, weapon charge and gear repair.",
                      get = function() return sv.enabled end,
                      set = function(v) sv.enabled = v; Refresh() end },
                    { type = "toggle", label = "Cyrodiil", default = def.cyrodiil,
                      tooltip = "Accept when a Cyrodiil campaign is ready.",
                      get = function() return sv.cyrodiil end,
                      set = function(v) sv.cyrodiil = v; Refresh() end,
                      disabled = Off },
                    { type = "toggle", label = "Imperial City", default = def.imperial,
                      tooltip = "Accept when an Imperial City campaign is ready.",
                      get = function() return sv.imperial end,
                      set = function(v) sv.imperial = v; Refresh() end,
                      disabled = Off },
                    { type = "choice", label = "Accept after", default = def.delay,
                      tooltip = "How long to wait before accepting. While it counts down you can still press Decline on the game's pop-up to stay where you are.",
                      choices = DELAY_CHOICES,
                      get = function() return sv.delay end,
                      set = function(v) sv.delay = v; Refresh() end,
                      disabled = Off },
                    { type = "toggle", label = "Wait until out of combat", default = def.combat,
                      tooltip = "On: if you're fighting when the queue pops, wait until the fight ends. It still accepts 3 seconds before the pop-up runs out.",
                      get = function() return sv.combat end,
                      set = function(v) sv.combat = v; Refresh() end,
                      disabled = Off },
                    { type = "toggle", label = "Show on screen", default = def.notice,
                      tooltip = "Shows JOINING CYRODIIL with a countdown at the top of the screen.",
                      get = function() return sv.notice end,
                      set = function(v) sv.notice = v; Refresh() end,
                      disabled = Off },
                    { type = "button", label = "Preview", buttonText = "PREVIEW",
                      tooltip = "Shows the on-screen notice for 5 seconds. Close the menu to see it.",
                      onClick = function() self:Preview() end },
                    -- Info footer (for bug reports)
                    { type = "info", label = "Status", diag = true, value = function() return self:StatusText() end },
                    { type = "info", label = "Queue", diag = true, value = function() return self:QueueText() end },
                    { type = "info", label = "Last accepted", diag = true, value = function() return self.lastText or "None yet" end },
                    { type = "info", label = "Accepted so far", diag = true, value = function() return tostring(tonumber(sv.accepted) or 0) end },
                    { type = "info", label = "Error", diag = true, value = function() return self.lastError or "None" end },
                },
            },
            {
                name = "Weapon charge",
                description = "Charges your weapon enchants with a filled soul gem from your bag. Front and back bar.",
                options = {
                    { type = "toggle", label = "Auto charge", default = def.charge,
                      tooltip = "On: when a weapon's charge drops below the level you pick, Bad Batch uses a filled soul gem on it.",
                      get = function() return sv.charge end,
                      set = function(v) sv.charge = v; Refresh(); self:CheckCharge() end,
                      disabled = Off },
                    { type = "choice", label = "Charge when", default = def.chargeAt,
                      tooltip = "How low the charge gets before a gem is used. When empty saves gems; higher keeps the enchant always working.",
                      choices = CHARGE_CHOICES,
                      get = function() return sv.chargeAt end,
                      set = function(v) sv.chargeAt = v; Refresh(); self:CheckCharge() end,
                      disabled = function() return Off() or not sv.charge end },
                    { type = "toggle", label = "Use Crown soul gems", default = def.chargeCrown,
                      tooltip = "On: when you have no normal filled soul gems left, Crown soul gems are used too.",
                      get = function() return sv.chargeCrown end,
                      set = function(v) sv.chargeCrown = v; Refresh() end,
                      disabled = function() return Off() or not sv.charge end },
                    { type = "info", label = "Weapon charge", diag = true, value = function() return self:ChargeText() end },
                    { type = "info", label = "Last", diag = true, value = function() return self.chargeStatus or "None yet" end },
                    { type = "info", label = "Charged so far", diag = true, value = function() return tostring(tonumber(sv.charged) or 0) end },
                },
            },
            {
                name = "Repair",
                description = "Repairs all your worn gear when you talk to a merchant who repairs.",
                options = {
                    { type = "toggle", label = "Auto repair", default = def.repair,
                      tooltip = "On: when you open a merchant who can repair, Bad Batch presses Repair All for you if you can pay.",
                      get = function() return sv.repair end,
                      set = function(v) sv.repair = v; Refresh() end,
                      disabled = Off },
                    { type = "choice", label = "Repair when", default = def.repairAt,
                      tooltip = "Any wear repairs every visit. A lower level waits until your most worn piece drops below it.",
                      choices = REPAIR_CHOICES,
                      get = function() return sv.repairAt end,
                      set = function(v) sv.repairAt = v; Refresh() end,
                      disabled = function() return Off() or not sv.repair end },
                    { type = "info", label = "Gear condition", diag = true, value = function() return LowestCondition() .. "% lowest piece" end },
                    { type = "info", label = "Last", diag = true, value = function() return self.repairStatus or "None yet" end },
                    { type = "info", label = "Repaired so far", diag = true, value = function() return tostring(tonumber(sv.repaired) or 0) end },
                },
            },
        },
    })
end

---------------------------------------------------------------------------
-- Init
---------------------------------------------------------------------------

function AA:Initialize()
    self.sv = ZO_SavedVars:NewAccountWide("AutoAccept_SV", SV_VERSION, nil, self.defaults)
    local okDelay = false
    for _, c in ipairs(DELAY_CHOICES) do if c.data == self.sv.delay then okDelay = true end end
    if not okDelay then self.sv.delay = self.defaults.delay end
    local function Valid(list, v) for _, c in ipairs(list) do if c.data == v then return true end end return false end
    if not Valid(CHARGE_CHOICES, self.sv.chargeAt) then self.sv.chargeAt = self.defaults.chargeAt end
    if not Valid(REPAIR_CHOICES, self.sv.repairAt) then self.sv.repairAt = self.defaults.repairAt end

    self:CreateNotice()
    self:RegisterBadBatchMenu()

    EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_CAMPAIGN_QUEUE_STATE_CHANGED, function(_, campaignId, isGroup, state)
        self:OnStateChanged(campaignId, isGroup, state)
    end)
    EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_CAMPAIGN_QUEUE_LEFT, function(_, campaignId, isGroup)
        self:OnStateChanged(campaignId, isGroup, nil)
    end)
    EVENT_MANAGER:RegisterForEvent(ADDON_NAME .. "_Activated", EVENT_PLAYER_ACTIVATED, function()
        self:ScanQueue()
        self:CheckCharge()
    end)

    -- Weapon charge: worn slot changes + a 10 s backup check.
    EVENT_MANAGER:RegisterForEvent(ADDON_NAME .. "_Worn", EVENT_INVENTORY_SINGLE_SLOT_UPDATE, function(_, _, slot, _, _, updateReason)
        self:OnWornSlotUpdate(slot, updateReason)
    end)
    EVENT_MANAGER:AddFilterForEvent(ADDON_NAME .. "_Worn", EVENT_INVENTORY_SINGLE_SLOT_UPDATE, REGISTER_FILTER_BAG_ID, BAG_WORN)
    EVENT_MANAGER:RegisterForUpdate(ADDON_NAME .. "_ChargeCheck", 10000, function() self:CheckCharge() end)

    -- Gear repair: when a merchant opens.
    EVENT_MANAGER:RegisterForEvent(ADDON_NAME .. "_Store", EVENT_OPEN_STORE, function()
        self:OnOpenStore()
    end)

    if BadBatch and BadBatch.OnEnabledChanged then
        BadBatch:OnEnabledChanged(function() if self:Active() then self:ScanQueue() end Refresh() end)
    end
end

-- Bundled in the Bad Batch add-on: wait for "BadBatch" to load.
local HOST_ADDON = "BadBatch"

EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_ADD_ON_LOADED, function(_, addonName)
    if addonName ~= HOST_ADDON then return end
    EVENT_MANAGER:UnregisterForEvent(ADDON_NAME, EVENT_ADD_ON_LOADED)
    AA:Initialize()
end)
