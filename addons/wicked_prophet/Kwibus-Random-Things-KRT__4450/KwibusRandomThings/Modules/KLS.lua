KwibusRandomThings = KwibusRandomThings or {}
local KRT = KwibusRandomThings

-- Module-local defaults wrapper
local DEFAULTS = { kls = {
    enabled = false,
    promptToEnglishOnTrial = true,
    promptBackToRussian = true,
    swapBackDelayMs = 300000, -- 5 minutes
    englishCode = "en",
    russianCode = "ru",
    debug = false,
} }

KRT.KLS = {
    id = "kls",
    defaults = DEFAULTS.kls,
    wasInTrial = false,
    _dialogsRegistered = false,
}

local function SV()
    return KRT.KLS:SV()
end

function KRT.KLS:Dbg(msg)
    local sv = self:SV()
    if sv and sv.debug and type(d) == "function" then
        d("[KLS] " .. tostring(msg))
    end
end

function KRT.KLS:AttemptSwapBackPrompt()
    self:CancelTimer("swapBack")
    local sv = self:SV()
    if not (self:IsActive() and sv and sv.enabled and sv.promptBackToRussian) then return end

    local currentLang = (type(GetCVar) == "function") and GetCVar("language.2") or nil
    if currentLang == sv.englishCode then
        self:Dbg("Prompting swap back to " .. tostring(sv.russianCode))
        if type(ZO_Dialogs_ShowDialog) == "function" then
            ZO_Dialogs_ShowDialog("KRT_LANG_SWAP_BACK")
        end
    end
end

function KRT.KLS:OnLocationActivated(locType)
    local sv = self:SV()
    if not (self:IsActive() and sv and sv.enabled) then return end

    local IM = KRT.InstanceMonitor
    local resolvedLoc = locType
    if resolvedLoc == nil and IM and IM.GetCurrentLocation then
        resolvedLoc = IM.GetCurrentLocation()
    end

    local isTrial = (IM ~= nil and resolvedLoc == IM.LOC_TRIAL) or (resolvedLoc == "TRIAL")

    if isTrial then
        self:CancelTimer("swapBack")
        self.wasInTrial = true
        local currentLang = (type(GetCVar) == "function") and GetCVar("language.2") or nil
        if sv.promptToEnglishOnTrial and currentLang ~= sv.englishCode then
            self:Dbg("Trial detected; prompting swap to " .. tostring(sv.englishCode))
            if type(ZO_Dialogs_ShowDialog) == "function" then
                ZO_Dialogs_ShowDialog("KRT_LANG_SWAP_EN")
            end
        end
    else
        if self.wasInTrial then
            self.wasInTrial = false
            local delay = tonumber(sv.swapBackDelayMs) or DEFAULTS.kls.swapBackDelayMs
            if delay < 0 then delay = 0 end
            self:Dbg("Left trial; scheduling swap-back prompt in " .. tostring(delay) .. "ms")
            self:SetTimer("swapBack", delay, function()
                self:AttemptSwapBackPrompt()
            end)
        end
    end
end

function KRT.KLS:OnInitialize(sv)
    if self._dialogsRegistered then return end
    if type(ZO_Dialogs_RegisterCustomDialog) ~= "function" then return end

    self._dialogsRegistered = true

    ZO_Dialogs_RegisterCustomDialog("KRT_LANG_SWAP_EN", {
        title = { text = "Trial Detected" },
        mainText = { text = "You are entering a Trial. Swap language to English?" },
        buttons = {
            [1] = {
                text = "Yes",
                callback = function()
                    local curSV = self:SV()
                    if curSV and type(SetCVar) == "function" then
                        SetCVar("language.2", curSV.englishCode or "en")
                    end
                end,
            },
            [2] = { text = "No" },
        },
    })

    ZO_Dialogs_RegisterCustomDialog("KRT_LANG_SWAP_BACK", {
        title = { text = "Trial Finished" },
        mainText = { text = "You left the Trial a while ago. Swap back to Russian?" },
        buttons = {
            [1] = {
                text = "Yes",
                callback = function()
                    local curSV = self:SV()
                    if curSV and type(SetCVar) == "function" then
                        SetCVar("language.2", curSV.russianCode or "ru")
                    end
                end,
            },
            [2] = { text = "No" },
        },
    })
end

function KRT.KLS:OnActivate(sv)
    local IM = KRT.InstanceMonitor
    if IM and IM.SubscribeLocation then
        local unsub = IM.SubscribeLocation("kls", function(locType, isVet, reason)
            if reason == "activated" then
                self:OnLocationActivated(locType)
            end
        end)
        self:TrackUnsubscriber("location", unsub)
    end
end

function KRT.KLS:OnDeactivate(sv)
    self.wasInTrial = false
end

function KRT.KLS:GetLAMSubmenu()
    return {
        type = "submenu",
        name = "Kwibus Language Swap",
        controls = {
            {
                type = "checkbox",
                name = "Enable Module",
                getFunc = function() return SV().enabled end,
                setFunc = function(v) self:SetEnabled(v) end,
                default = DEFAULTS.kls.enabled,
                width = "full",
            },
            {
                type = "checkbox",
                name = "Prompt to Swap to English on Trial Entry",
                getFunc = function() return SV().promptToEnglishOnTrial end,
                setFunc = function(v) SV().promptToEnglishOnTrial = v end,
                default = DEFAULTS.kls.promptToEnglishOnTrial,
                width = "full",
                disabled = function() return not SV().enabled end,
            },
            {
                type = "checkbox",
                name = "Prompt to Swap Back to Russian After Leaving",
                getFunc = function() return SV().promptBackToRussian end,
                setFunc = function(v) SV().promptBackToRussian = v end,
                default = DEFAULTS.kls.promptBackToRussian,
                width = "full",
                disabled = function() return not SV().enabled end,
            },
            {
                type = "slider",
                name = "Swap-Back Delay (Seconds)",
                min = 5,
                max = 900,
                step = 5,
                getFunc = function() return math.floor((SV().swapBackDelayMs or DEFAULTS.kls.swapBackDelayMs) / 1000) end,
                setFunc = function(v) SV().swapBackDelayMs = v * 1000 end,
                default = math.floor(DEFAULTS.kls.swapBackDelayMs / 1000),
                width = "full",
                disabled = function() return not SV().enabled end,
            },
            {
                type = "checkbox",
                name = "Enable Debug Logging",
                getFunc = function() return SV().debug end,
                setFunc = function(v) SV().debug = v end,
                default = DEFAULTS.kls.debug,
                width = "full",
                disabled = function() return not SV().enabled end,
            },
        },
    }
end

KRT:DefineModule(KRT.KLS)
