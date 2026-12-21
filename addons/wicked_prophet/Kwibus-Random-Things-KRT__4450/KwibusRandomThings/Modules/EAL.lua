KwibusRandomThings = KwibusRandomThings or {}
local KRT = KwibusRandomThings

local DEFAULTS = { eal = {
    enabled = true,
    showIndicator = true,
    chatNotifications = false,
    delaySeconds = 5,
    logNormal = false,
    logTrials = true,
    logDungeons = false,
    logArenas = false,
    logHouses = false,
    logPvP = false,
    indicatorUnlocked = false,
    indicatorLeft = nil,
    indicatorTop = nil,
} }

local COLOR_LOGGING = { 0.1, 0.9, 0.1, 1 }
local COLOR_NOT_LOGGING = { 0.9, 0.1, 0.1, 1 }

KRT.EAL = {
    id = "eal",
    defaults = DEFAULTS.eal,
    overlay = nil,
    indicator = nil,
    label = nil,
    bg = nil,
    lastKnownLogState = nil,
}

local function SV()
    return KRT.EAL:SV()
end

local function IsLoggingActive()
    if type(IsEncounterLogEnabled) == "function" then
        return IsEncounterLogEnabled() == true
    end
    return false
end

local function PrintChatNotification(message)
    if CHAT_ROUTER and CHAT_ROUTER.AddSystemMessage then
        CHAT_ROUTER:AddSystemMessage("[Kwibus Auto Log] " .. message)
    elseif type(d) == "function" then
        d("[Kwibus Auto Log] " .. message)
    end
end

function KRT.EAL:EnsureOverlay(force)
    if self.overlay and not force then
        return self.overlay
    end
    if type(KRT.CreateTextOverlay) ~= "function" then
        return nil
    end

    local sv = self:SV()
    self.overlay = KRT.CreateTextOverlay({
        mod = self,
        name = "KRT_EAL_Indicator",
        labelName = "KRT_EAL_IndicatorLabel",
        getSV = function() return self:SV() end,
        svKeys = {
            x = "indicatorLeft",
            y = "indicatorTop",
            reposition = "indicatorUnlocked",
        },
        anchorMode = "TOPLEFT",
        defaultX = nil,
        defaultY = nil,
        width = 220,
        height = 40,
        font = "ZoFontWinH4",
        wrapMode = "ellipsis",
        alignment = "center",
        defaultText = "No logging",
        color = COLOR_NOT_LOGGING,
        dragTarget = "tlw",
        fillLabel = true,
        autoResize = false,
        dragBackdrop = {
            name = "KRT_EAL_IndicatorBG",
            centerColor = { 0, 0, 0, 0 },
            edgeColor = { 1, 1, 1, 1 },
            edgeSize = 2,
        },
        sceneFragment = {
            type = "hudFade",
            scenes = { "hud", "hudui" },
        },
        detachFragmentOnReposition = true,
        enabled = (self:IsActive() and sv ~= nil and sv.enabled == true),
    })

    self.indicator = self.overlay.control
    self.label = self.overlay.label
    self.bg = self.overlay.dragBG
    return self.overlay
end

function KRT.EAL:UpdatePollState()
    local sv = self:SV()
    local shouldPoll = self:IsActive() and sv ~= nil and (sv.showIndicator == true or sv.indicatorUnlocked == true)
    if shouldPoll then
        if not self:HasUpdate("indicatorPoll") then
            self:RegisterUpdate("indicatorPoll", 1000, function()
                self:OnUpdate()
            end)
        end
    else
        self:UnregisterUpdate("indicatorPoll")
    end
end

function KRT.EAL:UpdateIndicatorState()
    self:UpdatePollState()

    local overlay = self.overlay
    if not overlay then return end

    local sv = self:SV()
    if not (self:IsActive() and sv and sv.enabled) then
        overlay:SetEnabled(false)
        return
    end

    if not overlay:IsEnabled() then
        overlay:SetEnabled(true)
    end

    local unlocked = (sv.indicatorUnlocked == true)
    local visible = (sv.showIndicator == true) or unlocked

    if overlay:IsRepositioning() ~= unlocked then
        overlay:SetRepositioning(unlocked)
    end

    overlay:SyncSceneFragments({ show = visible })

    if not visible then
        return
    end

    local isLogging = IsLoggingActive()
    self.lastKnownLogState = isLogging
    if isLogging then
        overlay:SetText("Logging", COLOR_LOGGING)
    else
        overlay:SetText("No logging", COLOR_NOT_LOGGING)
    end
end

function KRT.EAL:SetEncounterLog(state)
    local desired = (state == true)
    local currentState = IsLoggingActive()
    if currentState ~= desired then
        if type(SetEncounterLogEnabled) == "function" then
            SetEncounterLogEnabled(desired)
        end
        local sv = self:SV()
        if sv and sv.chatNotifications then
            if desired then
                PrintChatNotification("Logging started.")
            else
                PrintChatNotification("Logging stopped.")
            end
        end
    end
    self:UpdateIndicatorState()
end

function KRT.EAL:EvaluateAndApplyLogState()
    local sv = self:SV()
    if not (self:IsActive() and sv and sv.enabled) then return end
    local IM = KRT.InstanceMonitor
    if not IM then return end

    local locType, isVet = IM.GetCurrentLocation()
    local shouldLog = IM.ShouldLogEncounter(locType, isVet, sv)
    self:SetEncounterLog(shouldLog)
end

function KRT.EAL:Refresh(immediate)
    local sv = self:SV()
    if not (self:IsActive() and sv and sv.enabled) then return end

    self:CancelTimer("refresh")
    self:CancelTimer("failsafe")

    if immediate then
        self:EvaluateAndApplyLogState()
        return
    end

    local delaySeconds = tonumber(sv.delaySeconds)
    if delaySeconds == nil then
        delaySeconds = DEFAULTS.eal.delaySeconds
    end
    local delayMs = math.max(0, delaySeconds * 1000)

    if delayMs > 0 then
        self:SetTimer("refresh", delayMs, function()
            self:EvaluateAndApplyLogState()
        end)
    else
        self:EvaluateAndApplyLogState()
    end

    -- Failsafe: Re-check 3 seconds later just in case ESO API was lagging during zone-in
    self:SetTimer("failsafe", delayMs + 3000, function()
        self:EvaluateAndApplyLogState()
    end)
end

function KRT.EAL:OnUpdate()
    local sv = self:SV()
    if not (self:IsActive() and sv and sv.enabled) then
        self:UnregisterUpdate("indicatorPoll")
        return
    end
    if not (sv.showIndicator or sv.indicatorUnlocked) then
        self:UnregisterUpdate("indicatorPoll")
        return
    end

    local isLogging = IsLoggingActive()
    if self.lastKnownLogState ~= isLogging then
        self.lastKnownLogState = isLogging
        self:UpdateIndicatorState()
    end
end

function KRT.EAL:CenterIndicator(axis)
    local overlay = self.overlay
    if not overlay then return end

    if axis == "horizontal" then
        overlay:ResetHorizontal()
    elseif axis == "vertical" then
        overlay:ResetVertical()
    end
end

function KRT.EAL:OnInitialize(sv)
    self:EnsureOverlay(true)
    self.lastKnownLogState = IsLoggingActive()
end

function KRT.EAL:OnActivate(sv)
    local overlay = self:EnsureOverlay()
    if overlay then
        overlay:SetEnabled(true)
    end

    self.lastKnownLogState = IsLoggingActive()

    local IM = KRT.InstanceMonitor
    if IM and IM.SubscribeLocation then
        local unsub = IM.SubscribeLocation("eal", function()
            self:Refresh()
        end)
        self:TrackUnsubscriber("location", unsub)
    end

    self:UpdateIndicatorState()
    self:Refresh()
end

function KRT.EAL:OnDeactivate(sv)
    if self.overlay then
        self.overlay:SetEnabled(false)
    end
end

function KRT.EAL:GetLAMSubmenu()
    local controls = {
        {
            type = "checkbox",
            name = "Enable Module",
            getFunc = function() return SV().enabled end,
            setFunc = function(v) self:SetEnabled(v) end,
            default = DEFAULTS.eal.enabled,
            width = "full",
        },
        {
            type = "checkbox",
            name = "Enable On-Screen Indicator",
            getFunc = function() return SV().showIndicator end,
            setFunc = function(v)
                SV().showIndicator = v
                self:UpdateIndicatorState()
            end,
            default = DEFAULTS.eal.showIndicator,
            width = "full",
            disabled = function() return not SV().enabled end,
        },
        {
            type = "checkbox",
            name = "Enable Chat Notifications",
            getFunc = function() return SV().chatNotifications end,
            setFunc = function(v) SV().chatNotifications = v end,
            default = DEFAULTS.eal.chatNotifications,
            width = "full",
            disabled = function() return not SV().enabled end,
        },
    }

    local overlay = self:EnsureOverlay()
    if overlay then
        overlay:AppendPositionLAMControls(controls, {
            repositionName = "Enable Repositioning (Drag)",
            repositionDefault = DEFAULTS.eal.indicatorUnlocked,
            repositionDisabled = function() return not SV().enabled or not SV().showIndicator end,
            resetDisabled = function() return not SV().enabled or not SV().showIndicator or not SV().indicatorUnlocked end,
            onRepositionSet = function() self:UpdateIndicatorState() end,
        })
    end

    local trailingControls = {
        {
            type = "slider",
            name = "Start Delay (Seconds)",
            tooltip = "Seconds to wait after entering a zone before evaluating and starting/stopping logging.",
            min = 0,
            max = 10,
            step = 1,
            getFunc = function() return SV().delaySeconds end,
            setFunc = function(v) SV().delaySeconds = v end,
            default = DEFAULTS.eal.delaySeconds,
            width = "full",
            disabled = function() return not SV().enabled end,
        },
        { type = "divider" },
        {
            type = "checkbox",
            name = "Log Normal Instances",
            tooltip = "If enabled, logs Normal difficulty instances. If disabled, Normal Trials, Dungeons, and Arenas will never be logged.",
            getFunc = function() return SV().logNormal end,
            setFunc = function(v) SV().logNormal = v; self:Refresh(true) end,
            default = DEFAULTS.eal.logNormal,
            width = "full",
            disabled = function() return not SV().enabled end,
        },
        { type = "divider" },
        {
            type = "checkbox",
            name = "Trials",
            getFunc = function() return SV().logTrials end,
            setFunc = function(v) SV().logTrials = v; self:Refresh(true) end,
            default = DEFAULTS.eal.logTrials,
            width = "full",
            disabled = function() return not SV().enabled end,
        },
        {
            type = "checkbox",
            name = "Dungeons",
            getFunc = function() return SV().logDungeons end,
            setFunc = function(v) SV().logDungeons = v; self:Refresh(true) end,
            default = DEFAULTS.eal.logDungeons,
            width = "full",
            disabled = function() return not SV().enabled end,
        },
        {
            type = "checkbox",
            name = "Arenas",
            getFunc = function() return SV().logArenas end,
            setFunc = function(v) SV().logArenas = v; self:Refresh(true) end,
            default = DEFAULTS.eal.logArenas,
            width = "full",
            disabled = function() return not SV().enabled end,
        },
        {
            type = "checkbox",
            name = "Houses",
            getFunc = function() return SV().logHouses end,
            setFunc = function(v) SV().logHouses = v; self:Refresh(true) end,
            default = DEFAULTS.eal.logHouses,
            width = "full",
            disabled = function() return not SV().enabled end,
        },
        {
            type = "checkbox",
            name = "PvP (Cyrodiil/IC/BGs)",
            getFunc = function() return SV().logPvP end,
            setFunc = function(v) SV().logPvP = v; self:Refresh(true) end,
            default = DEFAULTS.eal.logPvP,
            width = "full",
            disabled = function() return not SV().enabled end,
        },
    }

    for i = 1, #trailingControls do
        controls[#controls + 1] = trailingControls[i]
    end

    return {
        type = "submenu",
        name = "Kwibus Auto Log",
        controls = controls,
    }
end

KRT:DefineModule(KRT.EAL)
