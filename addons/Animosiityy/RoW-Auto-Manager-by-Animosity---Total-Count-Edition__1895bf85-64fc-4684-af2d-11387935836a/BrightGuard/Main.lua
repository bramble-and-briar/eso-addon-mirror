--[[
    BrightGuard 1.5.0
    Console-focused ESO add-on for restoring the player's calibrated gamma.

    BrightGuard automatically learns confirmed gamma calibration changes and
    restores the remembered value if ESO resets brightness during login.
]]

if BRIGHTGUARD then return end

local ADDON_NAME = "BrightGuard"
local CVAR_NAME = "GAMMA_ADJUSTMENT"
local DEFAULT_GAMMA = 100
local MIN_GAMMA = 75
local MAX_GAMMA = 150
local TOLERANCE = 0.5
local SAVED_VARIABLES = "BrightGuard_SavedVariables"
local RESTORE_CHECK_OFFSETS_MS = { 0, 2000, 5000, 10000, 20000, 30000 }
local LOG_LIMIT = 60
local AUTO_REMEMBER_UPDATE_MS = 500
local AUTO_REMEMBER_STABLE_SAMPLES = 3
local CONFIRMED_CALIBRATION_CHECK_DELAY_MS = 250

local addon = {
    name = ADDON_NAME,
    version = "1.5.0",
    activated = false,
    activationToken = 0,
    calls = 0,
    log = {},
    lastResult = "not started",
}
BRIGHTGUARD = addon

local function NowMs()
    return GetGameTimeMilliseconds and GetGameTimeMilliseconds() or 0
end

local loadedAtMs = NowMs()

local function Log(message, ...)
    local ok, formatted = pcall(string.format, message, ...)
    if not ok then formatted = tostring(message) end
    addon.log[#addon.log + 1] = string.format("+%.1fs %s", (NowMs() - loadedAtMs) / 1000, formatted)
    if #addon.log > LOG_LIMIT then
        table.remove(addon.log, 1)
    end
end

local function Say(message)
    local text = "|cFFB74DBrightGuard|r " .. tostring(message)
    if CHAT_ROUTER and CHAT_ROUTER.AddSystemMessage then
        CHAT_ROUTER:AddSystemMessage(text)
    elseif CHAT_SYSTEM and CHAT_SYSTEM.AddMessage then
        CHAT_SYSTEM:AddMessage(text)
    elseif d then
        d(text)
    end
end

local function Line(message, ...)
    local ok, formatted = pcall(string.format, message, ...)
    Say(ok and formatted or message)
end

local function Same(a, b)
    return a ~= nil and b ~= nil and math.abs(a - b) < TOLERANCE
end

local function ValidGamma(value)
    return value ~= nil and value >= MIN_GAMMA and value <= MAX_GAMMA
end

local function ReadLive()
    if type(GetCVar) ~= "function" then
        return nil, "GetCVar unavailable"
    end
    local ok, raw = pcall(GetCVar, CVAR_NAME)
    if not ok then
        return nil, "read failed: " .. tostring(raw)
    end
    return tonumber(raw), tostring(raw or "unavailable")
end

local function ReadProfile()
    if type(GetSetting) ~= "function" or not SETTING_TYPE_GRAPHICS or not GRAPHICS_SETTING_GAMMA_ADJUSTMENT then
        return nil, "graphics setting API unavailable"
    end

    local ok, raw = pcall(GetSetting, SETTING_TYPE_GRAPHICS, GRAPHICS_SETTING_GAMMA_ADJUSTMENT)
    if not ok then
        return nil, "profile read failed: " .. tostring(raw)
    end
    local value = tonumber(raw)
    if value == nil then
        return nil, "profile setting returned " .. tostring(raw)
    end
    return value, tostring(raw)
end

local function FunctionAccess(name)
    if type(_G[name]) ~= "function" then
        return "missing"
    end
    if type(IsPrivateFunction) == "function" then
        local ok, isPrivate = pcall(IsPrivateFunction, name)
        if ok and isPrivate then return "private" end
    end
    if type(IsProtectedFunction) == "function" then
        local ok, isProtected = pcall(IsProtectedFunction, name)
        if ok and isProtected then return "protected" end
    end
    return "normal"
end

-- Invoke a client function safely, using the secure path only when the client
-- marks the function as protected. Private functions cannot be called by addons.
local function CallClientFunction(name, ...)
    local access = FunctionAccess(name)
    if access == "missing" then
        return false, name .. " is unavailable"
    elseif access == "private" then
        return false, name .. " is private to the game"
    elseif access == "protected" then
        if type(CallSecureProtected) ~= "function" then
            return false, "CallSecureProtected is unavailable"
        end
        local callOK, succeeded, reason = pcall(CallSecureProtected, name, ...)
        if callOK and succeeded then return true end
        return false, tostring(callOK and (reason or "secure call was rejected") or succeeded)
    end

    local ok, result = pcall(_G[name], ...)
    if not ok then return false, tostring(result) end
    return true, nil, result
end

local function SaveConsoleProfile()
    if type(ZO_SavePlayerConsoleProfile) ~= "function" then
        return false, "console profile save function unavailable"
    end
    return CallClientFunction("ZO_SavePlayerConsoleProfile")
end

local function RememberGamma(value, source)
    if not ValidGamma(value) then return false end
    addon.settings.rememberedGamma = value
    Log("remembered gamma %.2f from %s", value, source or "current value")
    return true
end

-- Keep a non-default calibration available if the game later resets both its
-- live CVar and profile setting to the default (100).
local function RefreshRememberedValue(profileValue, liveValue)
    if Same(profileValue, liveValue) and ValidGamma(profileValue) then
        if not Same(profileValue, DEFAULT_GAMMA) or addon.settings.rememberedGamma == nil then
            RememberGamma(profileValue, "matching profile/live values")
        end
    elseif addon.settings.rememberedGamma == nil and ValidGamma(liveValue)
        and not Same(liveValue, DEFAULT_GAMMA) then
        RememberGamma(liveValue, "live gamma CVar")
    end
end

local function ChooseTarget(profileValue, liveValue)
    local remembered = tonumber(addon.settings.rememberedGamma)

    -- A non-default in-game profile value is the primary source of truth.
    if ValidGamma(profileValue) and not Same(profileValue, DEFAULT_GAMMA) then
        return profileValue, "game profile"
    end

    -- If the profile has fallen back to 100, use the last known calibration.
    if ValidGamma(remembered) then
        return remembered, "remembered calibration"
    end

    -- On first installation, preserve a non-default live value when possible.
    if ValidGamma(liveValue) and not Same(liveValue, DEFAULT_GAMMA) then
        return liveValue, "current live value"
    end

    if ValidGamma(profileValue) then return profileValue, "game profile" end
    if ValidGamma(liveValue) then return liveValue, "current live value" end
    return nil, "no usable gamma value"
end

-- Automatically learn a confirmed calibration. ESO keeps its current slider
-- preview in a file-local variable, so we observe both actual slider controls
-- with ZO_PostHookHandler. The game commits the choice to GAMMA_ADJUSTMENT only
-- when the player confirms; we verify that committed CVar after the scene closes.
-- Outside that scene, a short stable-value sampler catches non-default values
-- that are already present in either the game profile or live CVar.
local autoRememberCandidate = nil
local autoRememberCandidateSource = nil
local autoRememberCandidateCount = 0
local gammaSceneWasShowing = false
local gammaPreviewValue = nil
local gammaPreviewWasCaptured = false
addon.hookedGammaSliders = {}
local pendingConfirmedGamma = nil
local pendingConfirmedGammaAt = nil
local IsGammaCalibrationSceneShowing

local function RememberIfChanged(value, source)
    if not ValidGamma(value) then return false end
    local remembered = tonumber(addon.settings and addon.settings.rememberedGamma)
    if Same(remembered, value) then return false end
    return RememberGamma(value, source)
end

local function OnGammaSliderValueChanged(_, value)
    local preview = tonumber(value)
    if ValidGamma(preview) and IsGammaCalibrationSceneShowing() then
        gammaPreviewValue = preview
        gammaPreviewWasCaptured = true
    end
end

local function TryHookGammaSlider(slider, label)
    if not slider then return false end
    if addon.hookedGammaSliders[slider] then return true end
    if type(ZO_PostHookHandler) ~= "function" then return false end

    local ok, err = pcall(ZO_PostHookHandler, slider, "OnValueChanged", OnGammaSliderValueChanged)
    if ok then
        addon.hookedGammaSliders[slider] = true
        Log("installed %s gamma slider handler hook", label)
        return true
    end

    addon.gammaSliderHookError = tostring(err)
    Log("could not hook %s gamma slider: %s", label, tostring(err))
    return false
end

local function InstallGammaSliderHook()
    if not GAMMA_SCENE_FRAGMENT then return false end
    local fragment = GAMMA_SCENE_FRAGMENT
    local gamepadSlider, keyboardSlider
    local ok, err = pcall(function()
        gamepadSlider = fragment.gamepadSlider
        keyboardSlider = fragment.keyboardSlider
    end)
    if not ok then
        addon.gammaSliderHookError = tostring(err)
        return false
    end

    local gamepadHooked = TryHookGammaSlider(gamepadSlider, "gamepad")
    local keyboardHooked = TryHookGammaSlider(keyboardSlider, "keyboard")
    addon.gammaSliderHookInstalled = gamepadHooked or keyboardHooked
    return addon.gammaSliderHookInstalled
end

IsGammaCalibrationSceneShowing = function()
    if not SCENE_MANAGER or type(SCENE_MANAGER.IsShowing) ~= "function" then
        return false
    end
    local ok, showing = pcall(SCENE_MANAGER.IsShowing, SCENE_MANAGER, "gammaAdjust")
    return ok and showing == true
end

local function AutoRememberTick()
    if not addon.settings then return end

    local now = NowMs()
    local isShowing = IsGammaCalibrationSceneShowing()

    InstallGammaSliderHook()

    if isShowing then
        if not gammaSceneWasShowing then
            gammaSceneWasShowing = true
            -- The slider starts at the current live CVar. The post-hook above
            -- replaces this with the preview value whenever the player moves it.
            if not ValidGamma(gammaPreviewValue) then
                local liveAtSceneOpen = ReadLive()
                if ValidGamma(liveAtSceneOpen) then gammaPreviewValue = liveAtSceneOpen end
            end
        end
        -- While the slider is open, do not mistake a temporary value for a
        -- committed choice. The confirm/decline transition below resolves it.
        return
    elseif gammaSceneWasShowing or gammaPreviewWasCaptured then
        gammaSceneWasShowing = false
        if ValidGamma(gammaPreviewValue) then
            pendingConfirmedGamma = gammaPreviewValue
            pendingConfirmedGammaAt = now + CONFIRMED_CALIBRATION_CHECK_DELAY_MS
        end
        gammaPreviewValue = nil
        gammaPreviewWasCaptured = false
    end

    -- A confirmed calibration writes the chosen slider value to the live CVar
    -- before the game hides the scene. A declined preview leaves the CVar at
    -- its previous value, so it will not match and will not be remembered.
    if pendingConfirmedGamma and now >= (pendingConfirmedGammaAt or 0) then
        local liveValue = ReadLive()
        if ValidGamma(liveValue) and Same(liveValue, pendingConfirmedGamma) then
            if RememberIfChanged(liveValue, "confirmed in-game gamma calibration") then
                Log("automatically remembered confirmed calibration %.2f", liveValue)
            end
        end
        pendingConfirmedGamma = nil
        pendingConfirmedGammaAt = nil
    end

    local profileValue = ReadProfile()
    local liveValue = ReadLive()
    local candidate, source

    -- The profile value is preferable when it contains a non-default setting;
    -- the live CVar is the fallback when the profile has not caught up yet.
    if ValidGamma(profileValue) and not Same(profileValue, DEFAULT_GAMMA) then
        candidate, source = profileValue, "game profile auto-detect"
    elseif ValidGamma(liveValue) and not Same(liveValue, DEFAULT_GAMMA) then
        candidate, source = liveValue, "live CVar auto-detect"
    end

    if not candidate then
        autoRememberCandidate = nil
        autoRememberCandidateSource = nil
        autoRememberCandidateCount = 0
        return
    end

    if Same(candidate, autoRememberCandidate) and source == autoRememberCandidateSource then
        autoRememberCandidateCount = autoRememberCandidateCount + 1
    else
        autoRememberCandidate = candidate
        autoRememberCandidateSource = source
        autoRememberCandidateCount = 1
    end

    if autoRememberCandidateCount >= AUTO_REMEMBER_STABLE_SAMPLES then
        if RememberIfChanged(candidate, source) then
            Log("automatically remembered stable gamma %.2f from %s", candidate, source)
        end
        autoRememberCandidateCount = AUTO_REMEMBER_STABLE_SAMPLES
    end
end

local function Restore(reason, manual)
    if not addon.settings then
        addon.lastResult = "not initialized"
        return addon.lastResult
    end

    if not manual and addon.settings.enabled == false then
        addon.lastResult = "disabled"
        Log("%s: automatic restore is disabled", reason)
        return addon.lastResult
    end

    local profileValue, profileRaw = ReadProfile()
    local liveValue, liveRaw = ReadLive()

    if ValidGamma(profileValue) then
        RefreshRememberedValue(profileValue, liveValue)
    elseif addon.settings.rememberedGamma == nil and ValidGamma(liveValue)
        and not Same(liveValue, DEFAULT_GAMMA) then
        RememberGamma(liveValue, "live gamma CVar")
    end

    local target, targetSource = ChooseTarget(profileValue, liveValue)
    if not ValidGamma(target) then
        addon.lastResult = "no calibration"
        Log("%s: no usable saved or remembered calibration (profile %s, live %s)", reason, profileRaw, liveRaw)
        return addon.lastResult
    end

    if Same(liveValue, target) then
        addon.lastResult = "already correct"
        Log("%s: live gamma %.2f already matches %s", reason, liveValue, targetSource)
        return addon.lastResult
    end

    addon.calls = addon.calls + 1
    local setOK, setError = CallClientFunction("SetCVar", CVAR_NAME, string.format("%.2f", target))
    if not setOK then
        addon.lastResult = "set failed"
        addon.lastError = setError
        Log("%s: SetCVar failed: %s", reason, tostring(setError))
        return addon.lastResult
    end

    local liveAfter = ReadLive()
    if Same(liveAfter, target) then
        RememberGamma(target, targetSource)
        addon.lastResult = "restored"

        -- The game's own console calibration confirmation saves the profile
        -- after setting GAMMA_ADJUSTMENT. Mirror that when the function is usable.
        local saveOK, saveError = SaveConsoleProfile()
        if not saveOK then
            Log("%s: gamma restored; profile save not available: %s", reason, tostring(saveError))
        else
            Log("%s: console profile save requested", reason)
        end
    else
        addon.lastResult = "unchanged"
        addon.lastError = "SetCVar completed but the live CVar did not change"
        Log("%s: requested %.2f, live remains %s", reason, target, tostring(liveAfter))
    end

    return addon.lastResult
end

local function DescribeLastResult()
    local result = addon.lastResult
    if result == "restored" then return "brightness restored to the remembered calibration." end
    if result == "already correct" then return "brightness already matches the saved calibration." end
    if result == "disabled" then return "automatic login restore is disabled." end
    if result == "no calibration" then
        return "no non-default calibration is available yet. Confirm your preferred value in the in-game brightness calibration screen; BrightGuard will remember it automatically."
    end
    if result == "set failed" then
        return "the game rejected the brightness change: " .. tostring(addon.lastError)
    end
    if result == "unchanged" then
        return "the game did not apply the requested value. Use /brightguard status for details."
    end
    return "could not verify the brightness restore (" .. tostring(result) .. "). Use /brightguard status for details."
end

local function ReportStatus()
    local profileValue, profileRaw = ReadProfile()
    local liveValue, liveRaw = ReadLive()
    local remembered = tonumber(addon.settings.rememberedGamma)

    Line("|cFFB74DBrightGuard 1.5.0|r")
    Line("  automatic login restore : %s", addon.settings.enabled == false and "off" or "on")
    Line("  live gamma CVar         : %s", liveRaw)
    Line("  game profile gamma      : %s", profileRaw)
    Line("  remembered calibration : %s", remembered and string.format("%.2f", remembered) or "none")
    Line("  automatic memory        : active (confirmed calibration + stable profile/CVar detection)")
    Line("  last result             : %s", tostring(addon.lastResult))
    Line("  SetCVar access          : %s", FunctionAccess("SetCVar"))
    Line("  console profile save   : %s", FunctionAccess("ZO_SavePlayerConsoleProfile"))
    Line("  calibration auto-hook  : %s", addon.gammaSliderHookInstalled and "installed" or "waiting for gamma sliders")
    if addon.gammaSliderHookError then
        Line("  calibration hook error : %s", addon.gammaSliderHookError)
    end

    if addon.lastError then
        Line("  last error              : %s", addon.lastError)
    end

    Line("  recent log:")
    for _, entry in ipairs(addon.log) do
        Line("    %s", entry)
    end
end

local function Usage()
    Line("Commands: /brightguard status | resync | remember | forget | on | off")
    Line("  BrightGuard now remembers confirmed calibrations automatically; remember is an optional manual override.")
end

local function OnSlashCommand(text)
    local command = (text or ""):match("^%s*(.-)%s*$"):lower()

    if command == "" or command == "status" then
        ReportStatus()
        return
    end

    if command == "resync" or command == "restore" then
        local result = Restore("manual resync", true)
        Line("%s", DescribeLastResult())
        return result
    end

    if command == "remember" then
        local live = ReadLive()
        if not ValidGamma(live) then
            Line("Cannot remember the current value; live gamma is unavailable or outside %.0f-%.0f.", MIN_GAMMA, MAX_GAMMA)
            return
        end
        RememberGamma(live, "manual /brightguard remember")
        local saved, saveError = SaveConsoleProfile()
        if saved then
            Line("Stored %.2f as your preferred calibration and requested a console profile save.", live)
        else
            Line("Stored %.2f for BrightGuard. The game profile save was unavailable: %s", live, tostring(saveError))
        end
        return
    end

    if command == "forget" then
        addon.settings.rememberedGamma = nil
        Line("Remembered calibration cleared. BrightGuard will use the game profile/live value.")
        return
    end

    if command == "on" then
        addon.settings.enabled = true
        Line("Automatic login restore enabled.")
        return
    end

    if command == "off" then
        addon.settings.enabled = false
        addon.activationToken = addon.activationToken + 1
        Line("Automatic login restore disabled. Manual resync remains available.")
        return
    end

    Usage()
end

local function FinishLoginMonitoring()
    local result = addon.lastResult
    if result == "restored" or result == "already correct" then
        Say("login check complete: " .. DescribeLastResult())
    elseif result == "disabled" then
        -- Deliberately quiet when the user has disabled automatic restoration.
    else
        Say("login check: " .. DescribeLastResult())
    end
end

local function OnPlayerActivated()
    if addon.activated then return end
    addon.activated = true

    if addon.settings.enabled == false then
        addon.lastResult = "disabled"
        Log("player activated: automatic restore disabled")
        return
    end

    addon.activationToken = addon.activationToken + 1
    local token = addon.activationToken

    -- Check throughout the first 30 seconds. This catches a late startup reset
    -- instead of declaring success after the first frame and missing a later one.
    local function ScheduleLoginCheck(checkIndex, offsetMs)
        zo_callLater(function()
            if token ~= addon.activationToken or addon.settings.enabled == false then return end
            Restore(string.format("login check +%ds", math.floor(offsetMs / 1000)), false)
            if checkIndex == #RESTORE_CHECK_OFFSETS_MS then
                FinishLoginMonitoring()
            end
        end, offsetMs)
    end

    for index, offsetMs in ipairs(RESTORE_CHECK_OFFSETS_MS) do
        ScheduleLoginCheck(index, offsetMs)
    end
end

local function OnAddOnLoaded(_, loadedName)
    if loadedName ~= ADDON_NAME then return end

    EVENT_MANAGER:UnregisterForEvent(ADDON_NAME, EVENT_ADD_ON_LOADED)
    addon.settings = ZO_SavedVars:NewAccountWide(SAVED_VARIABLES, 1, nil, {
        enabled = true,
        rememberedGamma = nil,
    })

    SLASH_COMMANDS["/brightguard"] = OnSlashCommand
    EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_PLAYER_ACTIVATED, OnPlayerActivated)

    -- Keep a lightweight watcher running so calibrations made later in the
    -- session are remembered without requiring a slash command.
    if EVENT_MANAGER and type(EVENT_MANAGER.RegisterForUpdate) == "function" then
        EVENT_MANAGER:RegisterForUpdate(ADDON_NAME .. "_AutoRemember", AUTO_REMEMBER_UPDATE_MS, AutoRememberTick)
    else
        Log("automatic memory watcher unavailable: RegisterForUpdate missing")
    end
    AutoRememberTick()

    Log("loaded; live %s, profile %s", select(2, ReadLive()), select(2, ReadProfile()))
end

EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_ADD_ON_LOADED, OnAddOnLoaded)
