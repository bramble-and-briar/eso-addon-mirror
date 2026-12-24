local ME = AllinOne
local AB = ME.ActionBar
local Shared = AB.share

--------------------------------------------------
-- Visibility
--------------------------------------------------
function AB:ShouldShow()
    if not Shared.IsEnabled() then return false end
    if self.preview or self.moving or ME.placing then return true end
    if not (LibUser562:IsHudShowing()) then return false end
    if Shared.isDead then return false end
    if Shared.SV().actionBarShow == "Combat" and not Shared.inCombat then return false end
    return true
end

function AB:UpdateVisibility()
    if not self.panel then return end
    self:ApplyPotionRings()
    local show = self:ShouldShow()
    self.panel:SetHidden(not show)
    self.miniPanel:SetHidden(not show)
    self.arrowPanel:SetHidden(not show)

    if show and not Shared.ticking then
        Shared.ticking = true
        EVENT_MANAGER:RegisterForUpdate(ME.name .. "_ActionBar", Shared.UPDATE_MS, function() AB:Update() end)
        self:Update()
    elseif not show and Shared.ticking then
        Shared.ticking = false
        EVENT_MANAGER:UnregisterForUpdate(ME.name .. "_ActionBar")
        Shared.SetReady(self.potion, false)
        Shared.SetReady(self.ultimate, false)
        Shared.SetReady(self.ultimate.mini, false)
    end
end

function AB:RefreshReady()
    if not self.panel then return end
    local rounds = { self.potion, self.ultimate, self.ultimate.mini }
    for i = 1, #rounds do
        local round = rounds[i]
        local wasReady = round.readyOn == true
        round.readyKey = nil
        Shared.SetReady(round, false)
        if wasReady then Shared.SetReady(round, true) end
    end
end

function AB:RestartPulses()
    if not self.panel then return end
    local rounds = { self.potion, self.ultimate, self.ultimate.mini }
    for i = 1, #rounds do
        if Shared.IsPulsing(rounds[i]) then
            Shared.SetPulse(rounds[i], false)
            Shared.SetPulse(rounds[i], true)
        end
    end
end

function AB:OnPlacing()
    self:UpdateVisibility()
end

function AB:ApplyDefaultBar()
    if ACTION_BAR_FRAGMENT and ACTION_BAR_FRAGMENT.SetHiddenForReason then
        ACTION_BAR_FRAGMENT:SetHiddenForReason(Shared.HIDE_REASON, Shared.IsEnabled())
    end
end

local function SetBarAnchor(name, point, target, targetPoint, x, y)
    local control = GetControl(name)
    if not (control and target) then return end
    control:ClearAnchors()
    control:SetAnchor(point, target, targetPoint, x, y)
end

function AB:ApplyResourceLayout(bars)
    local mode = Shared.IsEnabled() and Shared.SV().actionBarResources or nil
    local split = mode == "Split"
    self:ApplyStacked(mode == "Stacked")
    if split then
        local size = Shared.SV().actionBarSize
        local gap = zo_floor(size * 0.25)
        local miniPad = zo_floor(zo_floor(size * 1.7) * 0.14)
        local half = (self.panel and self.panel:GetWidth() or 0) / 2
        local extra = zo_floor((Shared.StretchFactor() - 1) * (half - miniPad) + 0.5)
        SetBarAnchor("ZO_PlayerAttributeMagicka", RIGHT, self.potion, LEFT, -(miniPad + gap) - extra, 0)
        SetBarAnchor("ZO_PlayerAttributeStamina", LEFT, self.ultimate, RIGHT, miniPad + gap + extra, 0)
        self.resourceSplit = true
    elseif self.resourceSplit then
        SetBarAnchor("ZO_PlayerAttributeMagicka", RIGHT, bars, LEFT, Shared.RESOURCE_SIDE_OFFSET, 0)
        SetBarAnchor("ZO_PlayerAttributeStamina", LEFT, bars, RIGHT, -Shared.RESOURCE_SIDE_OFFSET, 0)
        self.resourceSplit = false
    end
end

function AB:ApplyResourceBars()
    local bars = GetControl("ZO_PlayerAttribute")
    if not (bars and self.panel) then return end
    if Shared.IsEnabled() then
        local lift = Shared.SV().actionBarResources == "Stacked" and -Shared.STACK_LIFT or 0
        bars:ClearAnchors()
        bars:SetAnchor(BOTTOM, self.panel, TOP, 0, lift)
        self.resourcePinned = true
    elseif self.resourcePinned then
        local offsetY = IsInGamepadPreferredMode() and Shared.RESOURCE_OFFSET_GAMEPAD or Shared.RESOURCE_OFFSET_KEYBOARD
        bars:ClearAnchors()
        bars:SetAnchor(BOTTOM, GuiRoot, BOTTOM, 0, offsetY)
        self.resourcePinned = false
    end
    self:ApplyResourceLayout(bars)
end

local function RestoreBuffs(container)
    local element
    if HUD_MANAGER then
        if IsInGamepadPreferredMode() then
            if HUD_MANAGER.GetGamepadElementForControl then
                element = HUD_MANAGER:GetGamepadElementForControl(container)
            end
        elseif HUD_MANAGER.GetKeyboardElementForControl then
            element = HUD_MANAGER:GetKeyboardElementForControl(container)
        end
    end
    if element and element.RevertOffsetModifications then
        element:RevertOffsetModifications()
        return
    end
    local bars = GetControl("ZO_PlayerAttribute")
    if not bars then return end
    container:ClearAnchors()
    container:SetAnchor(CENTER, bars, TOP, 0, -40)
end

function AB:ApplyBuffs()
    local container = GetControl(Shared.BUFF_CONTAINER)
    if not (container and self.panel) then return end
    if Shared.BuffsBelow() then
        container:ClearAnchors()
        container:SetAnchor(TOP, self.panel, BOTTOM, 0, Shared.BUFF_GAP)
        self.buffsMoved = true
    elseif self.buffsMoved then
        self.buffsMoved = false
        RestoreBuffs(container)
    end
end

function AB:HookBuffs()
    if self.buffsHooked or not (HUD_MANAGER and HUD_MANAGER.RegisterCallback) then return end
    self.buffsHooked = true
    HUD_MANAGER:RegisterCallback("PropagateSettings", function()
        if AB.buffsMoved then AB:ApplyBuffs() end
    end)
end

local function StackTarget()
    if Shared.SV().actionBarBuffs ~= "Below" then
        for i = 1, #Shared.BUFF_ROWS do
            local row = GetControl(Shared.BUFF_ROWS[i])
            if row and not row:IsHidden() and row:GetHeight() > 0 then
                local container = GetControl(Shared.BUFF_CONTAINER)
                if container then return container, 0 end
            end
        end
    end
    local bars = GetControl("ZO_PlayerAttribute")
    if not bars then return nil end
    return bars, IsInGamepadPreferredMode() and 0 or Shared.KEYBOARD_BAR_INSET
end

local function PromptReach()
    local base = GetControl(Shared.PROMPT_BASE)
    local baseBottom = base and base:GetBottom()
    if not baseBottom then return Shared.PROMPT_GUESS end
    local lowest
    for i = 1, #Shared.PROMPT_PARTS do
        local part = GetControl(Shared.PROMPT_PARTS[i])
        if part and not part:IsHidden() and part:GetHeight() > 0 then
            local bottom = part:GetBottom()
            if bottom and bottom > 0 then
                lowest = lowest and math.max(lowest, bottom) or bottom
            end
        end
    end
    if not lowest then return Shared.PROMPT_GUESS end
    return math.max(0, zo_ceil(lowest - baseBottom))
end

function AB:ApplyStack()
    local name = ME.name .. "_ActionBarStack"
    EVENT_MANAGER:UnregisterForUpdate(name)
    EVENT_MANAGER:RegisterForUpdate(name, Shared.STACK_DELAY, function()
        EVENT_MANAGER:UnregisterForUpdate(name)
        AB:PlaceStack()
    end)
end

function AB:PinStack(name, target, offsetY)
    local control = GetControl(name)
    if not control then return end
    self.stackAnchors = self.stackAnchors or {}
    if not self.stackAnchors[name] then
        local isValid, point, relativeTo, relativePoint, offsetX, originalY = control:GetAnchor(0)
        if not isValid then return end
        self.stackAnchors[name] = { point, relativeTo, relativePoint, offsetX, originalY }
    end
    local _, point, relativeTo, relativePoint, offsetX, currentY = control:GetAnchor(0)
    if point == BOTTOM and relativeTo == target and relativePoint == TOP
        and offsetX == 0 and currentY == offsetY then
        return
    end
    control:ClearAnchors()
    control:SetAnchor(BOTTOM, target, TOP, 0, offsetY)
end

function AB:UnpinStack()
    local anchors = self.stackAnchors
    if not anchors then return end
    for name, anchor in pairs(anchors) do
        local control = GetControl(name)
        if control then
            control:ClearAnchors()
            control:SetAnchor(anchor[1], anchor[2], anchor[3], anchor[4], anchor[5])
        end
    end
    self.stackAnchors = nil
end

function AB:PlaceStack()
    if self.placingStack or not self.panelHeight then return end
    self.placingStack = true
    if not Shared.IsEnabled() then
        self:UnpinStack()
    else
        local target, inset = StackTarget()
        if target then
            local offsetY = inset - Shared.STACK_GAP
            self:PinStack(Shared.PROMPT_BASE, target, offsetY - PromptReach())
            for i = 1, #Shared.STACK_PLACED do
                self:PinStack(Shared.STACK_PLACED[i], target, offsetY)
            end
        end
    end
    self.placingStack = false
end

function AB:WatchStack()
    if self.stackWatched then return end
    self.stackWatched = true
    local function OnStackChanged()
        if Shared.IsEnabled() then AB:ApplyStack() end
    end
    local function OnPlacedMoved()
        if Shared.IsEnabled() then AB:PlaceStack() end
    end
    for i = 1, #Shared.FLOOR_CONTROLS do
        local control = GetControl(Shared.FLOOR_CONTROLS[i])
        if control then control:SetHandler("OnRectChanged", OnStackChanged, ME.name) end
    end
    for i = 1, #Shared.BUFF_ROWS do
        local row = GetControl(Shared.BUFF_ROWS[i])
        if row then
            row:SetHandler("OnRectChanged", OnStackChanged, ME.name)
            row:SetHandler("OnEffectivelyShown", OnStackChanged, ME.name)
            row:SetHandler("OnEffectivelyHidden", OnStackChanged, ME.name)
        end
    end
    local base = GetControl(Shared.PROMPT_BASE)
    if base then base:SetHandler("OnEffectivelyShown", OnStackChanged, ME.name) end
    for i = 1, #Shared.PROMPT_PARTS do
        local part = GetControl(Shared.PROMPT_PARTS[i])
        if part then
            part:SetHandler("OnRectChanged", OnStackChanged, ME.name)
            part:SetHandler("OnEffectivelyShown", OnStackChanged, ME.name)
        end
    end
    for i = 1, #Shared.STACK_PLACED do
        local control = GetControl(Shared.STACK_PLACED[i])
        if control then
            control:SetHandler("OnEffectivelyShown", OnPlacedMoved, ME.name)
            control:SetHandler("OnRectChanged", OnPlacedMoved, ME.name)
        end
    end
    if base then base:SetHandler("OnRectChanged", OnPlacedMoved, ME.name) end
    if HUD_MANAGER and HUD_MANAGER.RegisterCallback then
        HUD_MANAGER:RegisterCallback("PropagateSettings", OnPlacedMoved)
    end
    if SYNERGY and SYNERGY.ApplyTextStyle then
        ZO_PostHook(SYNERGY, "ApplyTextStyle", OnPlacedMoved)
    end
    EVENT_MANAGER:RegisterForEvent(ME.name .. "_ActionBarSynergy", EVENT_SYNERGY_ABILITY_CHANGED, OnPlacedMoved)
end

function AB:HookResourceBars()
    if self.resourceHooked or not PLAYER_ATTRIBUTE_BARS then return end
    self.resourceHooked = true
    ZO_PostHook(PLAYER_ATTRIBUTE_BARS, "ApplyStyle", function()
        AB:RestyleStacked()
        if AB.resourcePinned then
            AB.resourcePinned = false
            AB:ApplyResourceBars()
        end
    end)
end

function AB:ApplyColors()
    Shared.ResolveColors()
    if not self.panel then return end
    self.arrow:SetColor(Shared.ringR, Shared.ringG, Shared.ringB, 1)
    self:RefreshReady()
    self:RefreshIcons()
    if Shared.ticking then self:Update() end
end

function AB:EnsurePanel()
    if self.panel then return end
    self:CreatePanel()
    ME:RaiseNewPreview(self)
    self:HookResourceBars()
    self:HookBuffs()
    self:WatchStack()
end

function AB:Refresh()
    Shared.ResolveColors()
    local on = Shared.IsEnabled()
    if on then self:EnsurePanel() end
    self:Listen(on)
    if not self.panel then return end
    self.arrow:SetColor(Shared.ringR, Shared.ringG, Shared.ringB, 1)
    self:Layout()
    self:ApplyPosition()
    self:ApplyDefaultBar()
    self:ApplyResourceBars()
    self:ApplyBuffs()
    self:ApplyStack()
    self:RefreshIcons()
    self:ScanFood()
    self:ScanStacks()
    self:UpdateVisibility()
    if Shared.ticking then self:Update() end
end

function AB:SetEnabled(value)
    Shared.SV().actionBarEnabled = value == true
    if not value then self.preview = false end
    self:Refresh()
    local panel = ME.settingsPanel
    if panel and panel.Refresh then panel:Refresh() end
end

function AB:SetPreview(value)
    self.preview = value == true
    if self.preview then Shared.previewStart = GetFrameTimeMilliseconds() end
    if not self.panel then return end
    self.potion.pct = nil
    self.ultimate.pct = nil
    self:RefreshIcons()
    self:UpdateVisibility()
    if Shared.ticking then self:Update() end
end
