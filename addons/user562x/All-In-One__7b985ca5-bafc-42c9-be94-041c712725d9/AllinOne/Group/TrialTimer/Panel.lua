local ME = AllinOne
local TT = ME.TrialTimer
local Shared = TT.share

--------------------------------------------------
-- Config
--------------------------------------------------
local TICK_MS       = 500
local MOVE_SPEED    = 500
local SCALE_SPEED   = 10
local SIZE_MIN      = 18
local SIZE_MAX      = 60
local BOX_PAD_X     = 0.45
local BOX_PAD_Y     = 0.2
local BOX_CORNER    = 0.35
local HIDE_REASON = Shared.EVENT_NAME

local ticking        = false
local lastText       = nil
local appliedArchive = nil
local scoreHidden    = false
local trackerHidden  = false
local hooksDone      = false
local endlessHud     = nil

--------------------------------------------------
-- Layout
--------------------------------------------------
local LAYOUT_KEYS = {
    trial   = { x = "trialTimerPosX",        y = "trialTimerPosY",        size = "trialTimerSize",        stretch = "trialTimerStretch"        },
    archive = { x = "trialTimerArchivePosX", y = "trialTimerArchivePosY", size = "trialTimerArchiveSize", stretch = "trialTimerArchiveStretch" },
}

local function UsesArchiveLayout()
    if TT.moving then return TT.moveMode == "archive" end
    if Shared.IsPreviewing() then return TT.previewArchive == true end
    return Shared.ShowsArchive()
end

function Shared.LayoutKeys(isArchive)
    if isArchive == nil then isArchive = UsesArchiveLayout() end
    return isArchive and LAYOUT_KEYS.archive or LAYOUT_KEYS.trial
end

local function LayoutSize()
    local keys = Shared.LayoutKeys()
    return tonumber(Shared.SV()[keys.size]) or Shared.DEFAULTS[keys.size]
end

--------------------------------------------------
-- Panel
--------------------------------------------------
function TT:CreatePanel()
    local panel = WINDOW_MANAGER:CreateTopLevelWindow("AllinOne_TrialTimerPanel")
    panel:SetDrawLayer(DL_BACKGROUND)
    panel:SetDrawTier(DT_LOW)
    panel:SetDrawLevel(1)
    panel:SetMouseEnabled(false)
    panel:SetDimensions(10, 10)
    panel:SetHidden(true)
    self.panel = panel

    local box = ME:CreateRoundBox("AllinOne_TrialTimerBox", panel)
    box:SetHidden(true)
    self.box = box

    local label = WINDOW_MANAGER:CreateControl("AllinOne_TrialTimerLabel", panel, CT_LABEL)
    label:SetHorizontalAlignment(TEXT_ALIGN_LEFT)
    label:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    label:SetAnchor(LEFT, panel, LEFT, 0, 0)
    label:SetColor(1, 1, 1, 1)
    label:SetDrawLevel(2)
    self.label = label
end

function TT:EnsurePanel()
    if self.panel then return end
    self:CreatePanel()
    ME:RaiseNewPreview(self)
    self:ApplyPosition()
    self:Render(true)
end

function TT:ApplyBox()
    if not self.box then return end
    local sv = Shared.SV()
    local show = sv.trialTimerBackground == true
    self.box:SetHidden(not show)
    if not show then return end
    local size = LayoutSize()
    local padX = zo_max(4, zo_floor(size * BOX_PAD_X))
    local padY = zo_max(2, zo_floor(size * BOX_PAD_Y))
    local opacity = tonumber(sv.trialTimerBackgroundOpacity) or Shared.DEFAULTS.trialTimerBackgroundOpacity
    self.box:SetFillColor(0, 0, 0, opacity / 100)
    self.box:SetCorner(zo_max(6, size * BOX_CORNER))
    self.box.control:ClearAnchors()
    self.box.control:SetAnchor(TOPLEFT, self.label, TOPLEFT, -padX, -padY)
    self.box.control:SetAnchor(BOTTOMRIGHT, self.label, BOTTOMRIGHT, padX, padY)
end

function TT:ApplyPosition()
    if not self.panel then return end
    local sv = Shared.SV()
    local isArchive = UsesArchiveLayout()
    local keys = Shared.LayoutKeys(isArchive)
    appliedArchive = isArchive
    self.panel:ClearAnchors()
    self.panel:SetAnchor(LEFT, GuiRoot, CENTER, sv[keys.x] or Shared.DEFAULTS[keys.x], sv[keys.y] or Shared.DEFAULTS[keys.y])
    ME:ApplyStretch(self.panel, sv[keys.stretch], 0, 0.5)
end

function TT:Render(force)
    if not self.label then return end
    local info
    if Shared.IsPreviewing() or self.moving then
        info = Shared.PreviewInfo()
    elseif Shared.ShowsArchive() then
        info = Shared.ArchiveInfo()
    elseif Shared.InTrial() then
        info = Shared.CurrentInfo()
    else
        lastText = nil
        return
    end
    if UsesArchiveLayout() ~= appliedArchive then
        self:ApplyPosition()
        force = true
    end
    local size = LayoutSize()
    local text = Shared.BuildText(info, size)
    if text == lastText and not force then return end
    lastText = text
    self.label:SetFont(Shared.TextFont(size))
    self.label:SetColor(Shared.TextColor())
    self.label:SetText(text)
    self:ApplyBox()
end

--------------------------------------------------
-- Visibility
--------------------------------------------------
function TT:ShouldShow()
    if Shared.IsPreviewing() or self.moving then return true end
    if not (Shared.ShowsTrial() or Shared.ShowsArchive()) then return false end
    return LibUser562:IsHudShowing() or ME.placing == true
end

function TT:UpdateVisibility()
    local sv = Shared.SV()
    if sv.trialTimerShow or sv.trialTimerArchive or Shared.IsPreviewing() or self.moving then self:EnsurePanel() end
    if not self.panel then return end
    local show = self:ShouldShow()
    if show then self:Render() end
    self.panel:SetHidden(not show)
    self:UpdateTicking()
    self:ApplyGameHiding()
end

--------------------------------------------------
-- Game Display
--------------------------------------------------
local function HookGameDisplays()
    if hooksDone then return end
    hooksDone = true
    local endless = rawget(_G, "ZO_EndlessDungeonHUD")
    if type(endless) == "table" and type(endless.Show) == "function" then
        ZO_PreHook(endless, "Show", function(hud)
            endlessHud = hud
            if scoreHidden then return true end
        end)
    end
    local loot = rawget(_G, "ZO_LootHistory_Shared")
    if type(loot) == "table" and type(loot.AddScoreEntry) == "function" then
        ZO_PreHook(loot, "AddScoreEntry", function()
            if scoreHidden then return true end
        end)
    end
end

function TT:HidesTrackerControl(control)
    if not trackerHidden or not control then return false end
    local fragment = rawget(_G, "ENDLESS_DUNGEON_HUD_TRACKER_FRAGMENT")
    return fragment ~= nil and fragment.control == control
end

function TT:ApplyGameHiding()
    local sv = Shared.SV()
    local hideScore = (sv.trialTimerHideGameScore == true and Shared.ShowsTrial())
        or (sv.trialTimerArchiveHideGameScore == true and Shared.ShowsArchive())
    local hideTracker = sv.trialTimerHideArchiveTracker == true and Shared.ShowsArchive()
    if hideScore or hideTracker then HookGameDisplays() end

    if hideScore ~= scoreHidden then
        scoreHidden = hideScore
        local raidLife = rawget(_G, "HUD_RAID_LIFE")
        if raidLife and raidLife.SetHiddenForReason then
            pcall(raidLife.SetHiddenForReason, raidLife, HIDE_REASON, hideScore)
        end
        if hideScore and endlessHud and endlessHud.Hide then pcall(endlessHud.Hide, endlessHud) end
    end

    if hideTracker ~= trackerHidden then
        trackerHidden = hideTracker
        local fragment = rawget(_G, "ENDLESS_DUNGEON_HUD_TRACKER_FRAGMENT")
        if fragment and fragment.SetHiddenForReason then
            pcall(fragment.SetHiddenForReason, fragment, HIDE_REASON, hideTracker, DEFAULT_HUD_DURATION, DEFAULT_HUD_DURATION)
        end
        local manager = rawget(_G, "HUD_TRACKER_MANAGER")
        if manager and manager.RefreshLayout then pcall(manager.RefreshLayout, manager) end
        if ME.QuestTracker and ME.QuestTracker.Apply then ME.QuestTracker:Apply() end
    end
end

function TT:UpdateTicking()
    local trialTick = Shared.watching and not Shared.run.final and Shared.InTrial() and IsRaidInProgress()
    local archiveTick = Shared.ShowsArchive() and not (IsEndlessDungeonCompleted and IsEndlessDungeonCompleted())
    local tick = (trialTick or archiveTick) and not self.panel:IsHidden()
    if tick == ticking then return end
    ticking = tick
    if tick then
        EVENT_MANAGER:RegisterForUpdate(Shared.EVENT_NAME .. "Tick", TICK_MS, function() TT:Render() end)
    else
        EVENT_MANAGER:UnregisterForUpdate(Shared.EVENT_NAME .. "Tick")
    end
end

function TT:OnPlacing()
    self:UpdateVisibility()
end

function TT:SetPreview(kind, value)
    value = value == true
    if kind == "archive" then
        self.previewArchive = value
        if value then self.previewTrial = false end
    else
        self.previewTrial = value
        if value then self.previewArchive = false end
    end
    self:ApplyPosition()
    self:Render(true)
    self:UpdateVisibility()
end

function TT:RegisterScenes()
    LibUser562:WatchHud(function() TT:UpdateVisibility() end)
end

--------------------------------------------------
-- Move
--------------------------------------------------
function TT:StartMove(mode)
    if self.moving then return end
    self.movePreview = self.previewArchive and "archive" or (self.previewTrial and "trial") or nil
    self.moving = true
    self.moveMode = mode == "archive" and "archive" or "trial"
    self:EnsurePanel()
    local keys = Shared.LayoutKeys(self.moveMode == "archive")
    self:ApplyPosition()
    local started = LibUser562:StartMove({
        controls    = { self.panel },
        moveSpeed   = MOVE_SPEED,
        scaleSpeed  = SCALE_SPEED,
        sizeMin     = SIZE_MIN,
        sizeMax     = SIZE_MAX,
        bounds      = function()
            local screenW, screenH = GuiRoot:GetDimensions()
            return -screenW / 2, screenW / 2, -screenH / 2, screenH / 2
        end,
        defaults    = {
            x       = Shared.DEFAULTS[keys.x],
            y       = Shared.DEFAULTS[keys.y],
            size    = Shared.DEFAULTS[keys.size],
            stretch = Shared.DEFAULTS[keys.stretch],
        },
        getPosition = function() return Shared.SV()[keys.x], Shared.SV()[keys.y] end,
        setPosition = function(x, y)
            local sv = Shared.SV()
            sv[keys.x], sv[keys.y] = x, y
            TT:ApplyPosition()
        end,
        getSize    = function() return Shared.SV()[keys.size] end,
        setSize    = function(size)
            Shared.SV()[keys.size] = size
            TT:Render(true)
        end,
        getStretch = function() return Shared.SV()[keys.stretch] or 100 end,
        setStretch = function(percent)
            Shared.SV()[keys.stretch] = percent
            ME:ApplyStretch(TT.panel, percent, 0, 0.5)
        end,
        onShow = function()
            ME:SetPlacing(true)
            TT:Render(true)
            TT:UpdateVisibility()
        end,
        onHide = function()
            TT.moving = false
            TT.moveMode = nil
            ME:SetPlacing(false)
            if TT.movePreview then
                local kind = TT.movePreview
                TT.movePreview = nil
                TT:SetPreview(kind, true)
            else
                TT:Render(true)
                TT:UpdateVisibility()
            end
        end,
    })
    if not started then
        self.moving = false
        self.moveMode = nil
        self:ApplyPosition()
    end
end
