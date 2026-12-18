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
]]

local ADDON_NAME = "BadBatch_AutoAccept"

AutoAccept = AutoAccept or {}
local AA = AutoAccept

AA.name        = ADDON_NAME
AA.displayName = "Auto Accept"
AA.version     = "1.2.0"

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

-- 0.8.1 style guide: the notice is a card (#1A110E, round corners, 4 px blue
-- line on top): small label, big JOINING CYRODIIL, a plain sub-line, and the
-- countdown as a big gold number on the right.
local CARD_W_MIN, CARD_H, PAD, COUNT_W, CARD_R = 520, 132, 26, 130, 14
local C_CARD = { 0.102, 0.067, 0.055, 0.92 }
local C_BLUE = { 0.435, 0.659, 0.863, 1 }
local C_RED  = { 0.878, 0.404, 0.361, 1 }
local C_TEXT = { 0.957, 0.937, 0.918, 1 }
local C_FAINT = { 0.702, 0.612, 0.565, 1 } -- muted #B39C90 reads better than faint on the HUD
local C_GOLD = { 1, 0.875, 0.431, 1 }
local C_EDGE = { 0.165, 0.102, 0.078, 1 }

local function GameFont(name, fallback) return _G[name] and name or fallback end

function AA:CreateNotice()
    local wm = WINDOW_MANAGER
    local tlw = wm:CreateTopLevelWindow(ADDON_NAME .. "_TLW")
    tlw:SetDimensions(1400, CARD_H)
    tlw:SetAnchor(TOP, GuiRoot, TOP, 0, 150)
    tlw:SetMouseEnabled(false)
    tlw:SetMovable(false)
    tlw:SetDrawTier(DT_HIGH)
    tlw:SetDrawLayer(DL_OVERLAY)

    local style = BadBatch and BadBatch.style
    local card
    if style and style.RBox then
        card = style.RBox(ADDON_NAME .. "_Card", tlw, CARD_R, C_CARD, 0)
    else
        card = wm:CreateControl(ADDON_NAME .. "_Card", tlw, CT_TEXTURE)
        card:SetColor(C_CARD[1], C_CARD[2], C_CARD[3], C_CARD[4])
    end
    card:SetAnchor(TOP, tlw, TOP, 0, 0)
    card:SetHeight(CARD_H)

    local line = wm:CreateControl(ADDON_NAME .. "_Line", card, CT_TEXTURE)
    line:SetHeight(4)
    line:SetAnchor(TOPLEFT, card, TOPLEFT, CARD_R, 0)
    line:SetAnchor(TOPRIGHT, card, TOPRIGHT, -CARD_R, 0)
    line:SetDrawLevel(1)

    local function Lbl(suffix, font, fallback, color, align)
        local l = wm:CreateControl(ADDON_NAME .. suffix, card, CT_LABEL)
        l:SetFont(GameFont(font, fallback))
        l:SetColor(color[1], color[2], color[3], color[4])
        l:SetHorizontalAlignment(align or TEXT_ALIGN_LEFT)
        l:SetVerticalAlignment(TEXT_ALIGN_CENTER)
        l:SetDrawLevel(2)
        return l
    end
    local kicker = Lbl("_Kicker", "ZoFontGamepad20", "ZoFontWinH5", C_BLUE)
    kicker:SetAnchor(TOPLEFT, card, TOPLEFT, PAD, 14)
    kicker:SetHeight(26)
    local title = Lbl("_Title", "ZoFontGamepad42", "ZoFontWinH1", C_TEXT)
    title:SetAnchor(TOPLEFT, card, TOPLEFT, PAD, 38)
    title:SetHeight(52)
    local sub = Lbl("_Sub", "ZoFontGamepad20", "ZoFontWinH5", C_FAINT)
    sub:SetAnchor(TOPLEFT, card, TOPLEFT, PAD, 92)
    sub:SetHeight(26)

    local divider = wm:CreateControl(ADDON_NAME .. "_Divider", card, CT_TEXTURE)
    divider:SetColor(C_EDGE[1], C_EDGE[2], C_EDGE[3], 1)
    divider:SetWidth(2)
    divider:SetAnchor(TOPRIGHT, card, TOPRIGHT, -COUNT_W, 20)
    divider:SetAnchor(BOTTOMRIGHT, card, BOTTOMRIGHT, -COUNT_W, -20)
    divider:SetDrawLevel(1)
    local count = Lbl("_Count", "ZoFontGamepad54", "ZoFontWinH1", C_GOLD, TEXT_ALIGN_CENTER)
    count:SetAnchor(TOPRIGHT, card, TOPRIGHT, 0, 18)
    count:SetDimensions(COUNT_W, 70)
    local countLabel = Lbl("_CountLabel", "ZoFontGamepad20", "ZoFontWinH5", C_FAINT, TEXT_ALIGN_CENTER)
    countLabel:SetAnchor(TOPRIGHT, card, TOPRIGHT, 0, 88)
    countLabel:SetDimensions(COUNT_W, 26)
    countLabel:SetText("SECONDS")

    -- Never-sized label, only to measure text.
    local ruler = wm:CreateControl(ADDON_NAME .. "_Ruler", tlw, CT_LABEL)
    ruler:SetAnchor(TOPLEFT, tlw, TOPLEFT, 0, 0)
    ruler:SetHidden(true)

    tlw.card, tlw.line, tlw.kicker, tlw.title, tlw.sub = card, line, kicker, title, sub
    tlw.divider, tlw.count, tlw.countLabel, tlw.ruler = divider, count, countLabel, ruler
    tlw:SetHidden(true)
    self.tlw = tlw
    self.noticeUntil = 0
end

function AA:TextWidth(font, fallback, text, perChar)
    local r = self.tlw.ruler
    r:SetFont(GameFont(font, fallback))
    r:SetText(text or "")
    local w = r.GetTextWidth and r:GetTextWidth() or 0
    local guess = #(text or "") * perChar -- GUESS: rough width if the game can't tell us
    if not w or w <= 0 then return guess end
    return math.max(w, guess * 0.5)
end

-- opts (all optional): kicker = small label, count = seconds shown big, bad = true for a problem.
function AA:ShowNotice(title, sub, seconds, opts)
    if not self.tlw then return end
    if not (self.sv.notice or self.previewing) then return end
    opts = opts or {}
    local t = self.tlw
    local accent = opts.bad and C_RED or C_BLUE
    local kicker = zo_strupper(opts.kicker or "Auto Accept")
    t.kicker:SetText(kicker)
    t.kicker:SetColor(accent[1], accent[2], accent[3], 1)
    t.line:SetColor(accent[1], accent[2], accent[3], 1)
    t.title:SetText(title or "")
    t.sub:SetText(sub or "")
    local hasCount = opts.count ~= nil
    t.count:SetHidden(not hasCount)
    t.countLabel:SetHidden(not hasCount)
    t.divider:SetHidden(not hasCount)
    t.count:SetText(hasCount and tostring(opts.count) or "")
    t.countLabel:SetText(opts.count == 1 and "SECOND" or "SECONDS")
    local textW = math.max(
        self:TextWidth("ZoFontGamepad42", "ZoFontWinH1", title, 22),
        self:TextWidth("ZoFontGamepad20", "ZoFontWinH5", sub, 10),
        self:TextWidth("ZoFontGamepad20", "ZoFontWinH5", kicker, 11))
    local w = math.max(CARD_W_MIN, textW + 2 * PAD + (hasCount and (COUNT_W + 10) or 0))
    w = math.min(w, 1400)
    local textRoom = w - 2 * PAD - (hasCount and COUNT_W or 0)
    t.kicker:SetWidth(textRoom)
    t.title:SetWidth(textRoom)
    t.sub:SetWidth(textRoom)
    t.card:SetWidth(w)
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
            { kicker = "Auto Accept  ·  " .. p.name })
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
                waiting and "Waiting for the fight to end. Decline on the pop-up to stay." or "Press Decline on the pop-up to stay",
                1, { kicker = "Auto Accept  ·  " .. p.name, count = (not waiting) and secs or nil })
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
    self:ShowNotice("JOINING CYRODIIL", "Press Decline on the pop-up to stay", 5, { kicker = "Auto Accept  ·  Preview", count = 3 })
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
        description = "Accepts the Campaign Ready pop-up for you when your queue pops.",
        pages = {
            {
                name = "Auto Accept",
                description = "Queue as normal. When the Campaign Ready pop-up shows, Bad Batch presses Accept for you.",
                options = {
                    { type = "toggle", label = "Enabled", default = def.enabled,
                      tooltip = "On: Bad Batch accepts the Campaign Ready pop-up for the areas you turn on below. Off: you accept it yourself.",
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
