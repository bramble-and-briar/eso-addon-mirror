-- Arclight Taunt | Account-wide settings snapshots and live activation
local A = ArclightTaunt
local T = A.T
local MAX_NAME_LENGTH = 32
local shapes = {"circle", "bar"}
local geometry = {"size", "x", "y", "opacity"}
local shapeFallbackFields = {reticleSize = true, reticleOffsetX = true, reticleOffsetY = true, reticleTrackOpacity = true}
local warningPreviewFields = {"bossAlertText", "bossAlertSound", "bossAlertSoundKey", "bossAlertDuration",
    "bossEarlyWarning", "bossEarlySeconds", "bossEarlySound", "bossEarlySoundKey"}
local switching
local scalarDefaults = {}
for key, value in pairs(A.defaults) do
    local kind = type(value)
    if kind == "boolean" or kind == "number" or kind == "string" then scalarDefaults[key] = value end
end

-- Only preference defaults plus the measured row height and two crosshair
-- shapes belong in snapshots. Profile metadata, migration flags and the
-- notification switch live outside this list. New nested settings need an
-- explicit copy/validation rule, like the existing crosshair geometry.
local function Number(value)
    if type(value) == "number" and value > -math.huge and value < math.huge then return value end
end

local function CopySettings(source, forNormalization)
    local copy = {rowHeightExtra = Number(source.rowHeightExtra)}
    for key, default in pairs(scalarDefaults) do
        local value = source[key]
        if type(default) == "number" then copy[key] = Number(value)
        elseif type(value) == type(default) then copy[key] = value end
    end
    local storedShapes = source.reticleProfiles
    if forNormalization then
        -- InitializeReticleProfiles reads this input and builds both shapes
        -- afresh. Do not copy their fields twice on the way to normalization.
        copy.reticleProfiles = storedShapes
    elseif type(storedShapes) == "table" then
        copy.reticleProfiles = {}
        for _, shape in ipairs(shapes) do
            local stored = storedShapes[shape]
            if type(stored) == "table" then
                local fields = {}
                for _, key in ipairs(geometry) do fields[key] = Number(stored[key]) end
                copy.reticleProfiles[shape] = fields
            end
        end
    end
    return copy
end

local function PrepareSettings(source)
    local copy = CopySettings(source, true)
    for key, default in pairs(scalarDefaults) do
        if type(copy[key]) ~= type(default) then
            copy[key] = default
            if shapeFallbackFields[key] then copy[key] = nil end
        end
    end
    copy.rowHeight = Number(source.rowHeight) -- older snapshots may lack the measured extra height
    A.NormalizeSettings(copy)
    A.NormalizePalette(copy)
    return copy
end

local function ApplySettings(copy)
    local saved = A.saved
    for key in pairs(scalarDefaults) do saved[key] = copy[key] end
    saved.rowHeightExtra, saved.rowHeight = copy.rowHeightExtra, copy.rowHeight
    local storedShapes = saved.reticleProfiles
    if not storedShapes then
        storedShapes = {circle = {}, bar = {}}
        saved.reticleProfiles = storedShapes
    end
    for _, shape in ipairs(shapes) do
        for _, key in ipairs(geometry) do storedShapes[shape][key] = copy.reticleProfiles[shape][key] end
    end
end

local function IsWhitespace(code)
    return code == 0x20 or code == 0xA0 or code == 0x1680
        or (code >= 0x2000 and code <= 0x200A) or code == 0x202F or code == 0x205F or code == 0x3000
end

local function ProfileName(name)
    if type(name) ~= "string" then return nil, T("Enter a profile name.") end
    if #name > 4 * (MAX_NAME_LENGTH + 16) then return nil, T("Use at most 32 characters.") end
    local first, last, firstIndex, lastIndex
    local offset, index = 1, 0
    while offset <= #name do
        local lead = name:byte(offset)
        local length, code, minimum
        if lead < 0x80 then length, code, minimum = 1, lead, 0
        elseif lead >= 0xC2 and lead <= 0xDF then length, code, minimum = 2, lead - 0xC0, 0x80
        elseif lead >= 0xE0 and lead <= 0xEF then length, code, minimum = 3, lead - 0xE0, 0x800
        elseif lead >= 0xF0 and lead <= 0xF4 then length, code, minimum = 4, lead - 0xF0, 0x10000
        else break end
        for i = 1, length - 1 do
            local byte = name:byte(offset + i)
            if not byte or byte < 0x80 or byte > 0xBF then return nil, T("Use plain text for the profile name.") end
            code = code * 64 + byte - 0x80
        end
        -- Reject game markup, controls, invalid UTF-8 and invisible formatting.
        if code < minimum or code < 0x20 or (code >= 0x7F and code <= 0x9F)
            or code == 0x7C or code == 0x3C or code == 0x3E or code == 0xAD or code == 0x61C
            or (code >= 0x200B and code <= 0x200F) or (code >= 0x2028 and code <= 0x202E)
            or (code >= 0x2060 and code <= 0x206F) or (code >= 0xD800 and code <= 0xDFFF)
            or code == 0xFEFF or code > 0x10FFFF then break end
        index = index + 1
        if not IsWhitespace(code) then
            first, firstIndex = first or offset, firstIndex or index
            last, lastIndex = offset + length - 1, index
        end
        offset = offset + length
    end
    if offset <= #name then return nil, T("Use plain text for the profile name.") end
    if not first then return nil, T("Enter a profile name.") end
    if lastIndex - firstIndex + 1 > MAX_NAME_LENGTH then return nil, T("Use at most 32 characters.") end
    return name:sub(first, last)
end

local function FindProfile(profiles, id)
    if not profiles then return end
    for i, profile in ipairs(profiles.entries) do
        if profile.id == id then return profile, i end
    end
end

function A.FindSettingsProfile(id)
    return FindProfile(A.saved and A.saved.settingsProfiles, id)
end

local function ValidId(id)
    return type(id) == "number" and id >= 1 and id <= 2147483647 and id % 1 == 0
end

local function NextId(id)
    return id < 2147483647 and id + 1 or 1
end

local function AddProfile(profiles, name, settings, reserved)
    local id = profiles.nextId
    while (reserved and reserved[id]) or FindProfile(profiles, id) do id = NextId(id) end
    profiles.nextId = NextId(id)
    local profile = {id = id, name = name, settings = settings}
    profiles.entries[#profiles.entries + 1] = profile
    return profile
end

local function UniqueName(profiles, name, renamedId)
    local valid, message = ProfileName(name)
    if not valid then return nil, message end
    local folded = LocaleAwareToLower(valid)
    for _, profile in ipairs(profiles.entries) do
        if profile.id ~= renamedId and LocaleAwareToLower(profile.name) == folded then
            return nil, T("That profile name is already in use.")
        end
    end
    return valid
end

local function AvailableName(profiles, wanted, fallback)
    local name = UniqueName(profiles, wanted)
    if name then return name end
    local index = 2
    name = fallback
    while not UniqueName(profiles, name) do
        name = fallback .. " " .. index
        index = index + 1
    end
    return name
end

local function SettingsChange(saved, settings)
    local soundChanged
    for key in pairs(scalarDefaults) do
        if saved[key] ~= settings[key] then
            if key ~= "bossAlertSoundKey" and key ~= "bossEarlySoundKey" then return "other" end
            soundChanged = true
        end
    end
    if saved.rowHeightExtra ~= settings.rowHeightExtra then return "other" end
    local workingShapes, profileShapes = saved.reticleProfiles, settings.reticleProfiles
    if workingShapes ~= profileShapes then
        if not workingShapes or not profileShapes then return "other" end
        for _, shape in ipairs(shapes) do
            for _, key in ipairs(geometry) do
                if workingShapes[shape][key] ~= profileShapes[shape][key] then return "other" end
            end
        end
    end
    if soundChanged then return "sound" end
end

function A.InitializeSettingsProfiles()
    local saved = A.saved
    local previous = type(saved.settingsProfiles) == "table" and saved.settingsProfiles or {}
    local profiles = {entries = {}, nextId = ValidId(previous.nextId) and previous.nextId or 1, autoSave = true}
    local indices, reserved, taken = {}, {}, {}
    local entries = type(previous.entries) == "table" and previous.entries or {}
    for key, entry in pairs(entries) do
        -- Keep usable snapshots even with a corrupt slot, ID or name.
        if (type(key) == "number" or type(key) == "string")
            and type(entry) == "table" and type(entry.settings) == "table" then
            indices[#indices + 1] = key
            if ValidId(entry.id) then
                reserved[entry.id] = true
                if entry.id >= profiles.nextId then profiles.nextId = NextId(entry.id) end
            end
        end
    end
    table.sort(indices, function(first, second)
        if type(first) == type(second) then return first < second end
        return type(first) == "number"
    end)
    for _, key in ipairs(indices) do
        local entry = entries[key]
        local name, settings = ProfileName(entry.name), PrepareSettings(entry.settings)
        -- Never filter existing names by the current client's locale rules.
        name = name or AvailableName(profiles, T("Recovered profile"), T("Recovered profile"))
        if ValidId(entry.id) and not taken[entry.id] then
            taken[entry.id] = true
            profiles.entries[#profiles.entries + 1] = {id = entry.id, name = name, settings = settings}
        else
            AddProfile(profiles, name, settings, reserved)
        end
    end

    local working = CopySettings(saved)
    local active = FindProfile(profiles, tonumber(previous.active))
    if not active then
        local name = #profiles.entries == 0 and T("Default profile")
            or AvailableName(profiles, T("Recovered setup"), T("Recovered setup"))
        active = AddProfile(profiles, name, working)
    elseif previous.autoSave ~= true and SettingsChange(working, active.settings) then
        -- One-time migration from the manual-save test build. Keep the last
        -- explicit save as an inactive profile and adopt the working settings.
        local label = T("Previous save")
        local name = AvailableName(profiles, string.format(T("%s (previous save)"), active.name), label)
        AddProfile(profiles, name, active.settings)
    end
    active.settings = working -- ESO already persisted these values at their ordinary save boundary.
    profiles.active = active.id
    if taken[previous.favorite] then profiles.favorite = previous.favorite end
    if taken[previous.lastActive] and previous.lastActive ~= active.id then
        profiles.lastActive = previous.lastActive
    end
    saved.settingsProfiles = profiles
    saved.showProfileNotifications = saved.showProfileNotifications ~= false
end

local function Alert(message)
    ZO_Alert(UI_ALERT_CATEGORY_ALERT, nil, "|c40E0D0Arclight Taunt|r · " .. message)
end

local function Failed(message)
    Alert(message)
    return false
end

-- ESO suppresses duplicate alert text, not alerts with different names.
-- Collapse a burst of hotkeys into one native alert for the final profile.
-- The one-shot callback exists only while a confirmation is pending.
local notifyAt, notifyPending
local function FlushHotkeyNotice()
    if notifyAt then
        local remaining = notifyAt - A.Now()
        if remaining > 0 then
            zo_callLater(FlushHotkeyNotice, math.ceil(remaining * 1000))
            return
        end
        local profile = A.FindSettingsProfile(A.saved.settingsProfiles.active)
        if profile and A.saved.showProfileNotifications then
            Alert(string.format(T("Profile activated: %s"), profile.name))
        end
    end
    notifyAt, notifyPending = nil, false
end

local function NotifyActivation(profile, hotkey)
    notifyAt = nil
    if not A.saved.showProfileNotifications then return end
    if hotkey then
        notifyAt = A.Now() + 0.18
        if not notifyPending then
            notifyPending = true
            zo_callLater(FlushHotkeyNotice, 180)
        end
    else
        Alert(string.format(T("Profile activated: %s"), profile.name))
    end
end

function A.SetProfileNotifications(enabled)
    A.saved.showProfileNotifications = enabled == true
    if not enabled then notifyAt = nil end
end

local function SelectProfile(profile, catalogChanged)
    A.saved.settingsProfiles.active = profile.id
    if A.RefreshProfileControls then A.RefreshProfileControls(catalogChanged, profile.id) end
end

function A.CreateSettingsProfile(name)
    local profiles = A.saved.settingsProfiles
    local valid, message = UniqueName(profiles, name)
    if not valid then return Failed(message) end
    local finishedPlacement = A.FinishPlacement()
    local active = FindProfile(profiles, profiles.active)
    if active then active.settings = CopySettings(A.saved) end
    local profile = AddProfile(profiles, valid, CopySettings(A.saved))
    SelectProfile(profile, true)
    profiles.lastActive = active and active.id
    local visibilityChanged = A.ClearTauntListVisibilityOverride()
    if finishedPlacement or visibilityChanged then A.Tick() end
    NotifyActivation(profile)
    return true
end

function A.SuggestSettingsProfileCopyName(id)
    local profiles = A.saved.settingsProfiles
    local source = FindProfile(profiles, id)
    if source then
        return AvailableName(profiles, string.format(T("%s (copy)"), source.name), T("Profile copy"))
    end
end

function A.DuplicateSettingsProfile(id, name)
    local profiles = A.saved.settingsProfiles
    local source = FindProfile(profiles, id)
    if not source or type(source.settings) ~= "table" then return Failed(T("That profile is no longer available.")) end
    local valid, message = UniqueName(profiles, name)
    if not valid then return Failed(message) end
    local copy, finishedPlacement
    if id == profiles.active then
        finishedPlacement = A.FinishPlacement()
        copy = CopySettings(A.saved)
    else
        copy = PrepareSettings(source.settings)
    end
    local duplicate = AddProfile(profiles, valid, copy)
    if finishedPlacement then A.Tick() end
    if A.RefreshProfileControls then A.RefreshProfileControls(true, duplicate.id) end
    return true
end

function A.RenameSettingsProfile(id, name)
    local profile = A.FindSettingsProfile(id)
    if not profile then return Failed(T("That profile is no longer available.")) end
    local valid, message = UniqueName(A.saved.settingsProfiles, name, id)
    if not valid then return Failed(message) end
    if valid == profile.name then return true end
    profile.name = valid
    if A.RefreshProfileControls then A.RefreshProfileControls(true, id) end
    return true
end

function A.CanDeleteSettingsProfile(id)
    local profiles = A.saved.settingsProfiles
    if #profiles.entries <= 1 then return false, T("Keep at least one profile.") end
    if id == profiles.active then return false, T("Load another profile before deleting the active one.") end
    return A.FindSettingsProfile(id) ~= nil, T("That profile is no longer available.")
end

function A.DeleteSettingsProfile(id)
    local allowed, message = A.CanDeleteSettingsProfile(id)
    if not allowed then return Failed(message) end
    local _, index = A.FindSettingsProfile(id)
    local profiles = A.saved.settingsProfiles
    table.remove(profiles.entries, index)
    if profiles.favorite == id then profiles.favorite = nil end
    if profiles.lastActive == id then profiles.lastActive = nil end
    if A.RefreshProfileControls then A.RefreshProfileControls(true, profiles.active) end
    return true
end

function A.SetFavoriteSettingsProfile(id)
    local profiles = A.saved.settingsProfiles
    if id == 0 then
        profiles.favorite = nil
    elseif FindProfile(profiles, id) then
        profiles.favorite = id
    else
        return false
    end
    return true
end

local function RefreshAppearance(previous, restoreX, restoreY, restoreScale)
    local saved = A.saved
    local scaleChanged = previous.scale ~= saved.scale
    if not A.renderScale or scaleChanged then A.renderScale = saved.scale end
    if scaleChanged or previous.x ~= saved.x or previous.y ~= saved.y or previous.growUp ~= saved.growUp then
        if restoreScale then
            -- Restore the actual screen fit even if a paused preview has no next tick.
            A.screenX, A.screenY, A.renderScale = restoreX, restoreY, restoreScale
        else
            A.screenX, A.screenY = saved.x, saved.y
        end
        A.Layout() -- the list tick only reanchors again if it must clamp the position
    end
    local paletteChanged = A.PaletteSettingsChanged(previous)
    if paletteChanged then A.ApplyPalette(false) end
    local capacity = saved.limit * saved.columns
    local poolGrew = #A.rows < capacity
    if poolGrew then A.GrowRowPool(capacity) end
    local globalScale = GetUIGlobalScale()
    local mediaChanged = poolGrew or A.MediaSettingsChanged(previous, globalScale)
    if mediaChanged then
        A.ApplyMedia(globalScale)
    elseif paletteChanged or previous.bossAlertOpacity ~= saved.bossAlertOpacity then
        for kind, alert in pairs(A.bossAlerts) do A.ApplyAlertPalette(kind, alert) end
    end
    if previous.bossAlertOffsetY ~= saved.bossAlertOffsetY or previous.bossEarlyWarning ~= saved.bossEarlyWarning then
        A.PositionBossAlerts()
    end
    if previous.lockPosition ~= saved.lockPosition then A.ApplyPositionLock() end
    if A.settingsOpen and A.RefreshMediaChoices then
        if previous.fontKey ~= saved.fontKey or previous.timerFontKey ~= saved.timerFontKey then
            A.RefreshMediaChoices("font")
        end
        if previous.barKey ~= saved.barKey then A.RefreshMediaChoices("statusbar") end
        if previous.backgroundKey ~= saved.backgroundKey then A.RefreshMediaChoices("background") end
    end
    return mediaChanged
end

local function SelectionChanged(previous, saved)
    return previous.limit * previous.columns ~= saved.limit * saved.columns
        or previous.pinBosses ~= saved.pinBosses or previous.bossListOnly ~= saved.bossListOnly
        or ((saved.pinBosses or saved.bossListOnly) and previous.bossMode ~= saved.bossMode)
        or previous.showExpired ~= saved.showExpired or previous.dangerAt ~= saved.dangerAt
end

local function ReconcileProfile(previous, refreshPreviewControls)
    local saved = A.saved
    if previous.bossAlertText ~= saved.bossAlertText or previous.bossAlertSound ~= saved.bossAlertSound then
        A.CaptureBossLossChannels(previous.bossAlertText, previous.bossAlertSound)
    end
    if not saved.showTauntList and A.demo then A.SetDemoEnabled(false) end
    if A.IsBossWarningPreviewActive() then
        for _, key in ipairs(warningPreviewFields) do
            if saved[key] ~= previous[key] then
                A.StopBossWarningPreview(true)
                break
            end
        end
    end
    if previous.trackPlayerTargets ~= saved.trackPlayerTargets then A.PrunePlayerTargets() end
    if not previous.removeDead and saved.removeDead then A.SetRemoveDead(true, true) end
    if previous.showTargetMarkers ~= saved.showTargetMarkers then A.RefreshTargetMarkerSetting(true) end
    if not saved.bossAlertText and not A.bossAlerts.expired.isPreview and A.bossAlerts.expired.visibleUntil then
        A.HideBossWarning("expired", true)
    end
    local animationChanged = previous.reduceAnimations ~= saved.reduceAnimations
    if animationChanged then A.RefreshAnimationMode(true) end
    if (previous.reticleStyle == "off") ~= (saved.reticleStyle == "off")
        or previous.reticleBossOnly ~= saved.reticleBossOnly or previous.bossMode ~= saved.bossMode
        or previous.trackPlayerTargets ~= saved.trackPlayerTargets then
        A.reticleDirty = true
    end
    A.Tick(SelectionChanged(previous, saved))
    if animationChanged then A.UpdateBossAlert(A.Now()) end
    if refreshPreviewControls and A.settingsOpen and A.RefreshSettingsPanel then A.RefreshSettingsPanel() end
end

function A.ResetActiveProfileSettings()
    A.FinishPositionDrags()
    if not A.EndDisplayPreviews(true) then A.SetDemoEnabled(false) end
    A.reticlePreview, A.reticlePreviewAt, A.reticlePreviewCrosshair = nil, nil, nil
    A.ClearTauntListVisibilityOverride()

    local previous = CopySettings(A.saved)
    local candidate = PrepareSettings(A.defaults)
    -- Not a menu preference any more: native Defaults did not touch it.
    candidate.backgroundKey = previous.backgroundKey
    local x, y, scale = A.screenX, A.screenY, A.renderScale or previous.scale
    -- As with profile loading, commit preferences only if native appearance
    -- and event setup succeed, before any irreversible combat cleanup.
    local ok, err = pcall(function()
        ApplySettings(candidate)
        A.saved.rowHeightExtra = nil -- resolve spacing against the final media
        RefreshAppearance(previous)
        A.ConfigureTargetMarkerEvents()
    end)
    if not ok then
        ApplySettings(previous)
        pcall(A.ConfigureTargetMarkerEvents)
        pcall(RefreshAppearance, candidate, x, y, scale)
        error(err, 0)
    end
    A.reticleDirty = true
    ReconcileProfile(previous, false)
end

function A.LoadSettingsProfile(id, hotkey)
    if switching then return false end
    local profiles = A.saved.settingsProfiles
    local profile = FindProfile(profiles, id)
    if not profile or type(profile.settings) ~= "table" then return Failed(T("That profile is no longer available.")) end
    local oldId = profiles.active
    if id == oldId then return false end
    local oldProfile = FindProfile(profiles, oldId)
    local candidate = PrepareSettings(profile.settings)
    local hadPlacement = A.FinishPlacement()
    local previous = CopySettings(A.saved)
    local change = SettingsChange(previous, candidate)
    local screenX, screenY, renderScale = A.screenX, A.screenY, A.renderScale or previous.scale
    local markersChanged = previous.showTargetMarkers ~= candidate.showTargetMarkers
    local listPreview = A.demo and not candidate.showTauntList
    local crosshairPreview = A.reticlePreview and candidate.reticleStyle == "off"

    -- Complete native layout, media, LAM and subscription changes first.
    -- Nothing here prunes records, advances combat timers or plays warnings.
    local mediaChanged
    switching = true
    local ok, err = pcall(function()
        if change then
            ApplySettings(candidate)
            mediaChanged = RefreshAppearance(previous)
        end
        SelectProfile(profile)
        if markersChanged then A.ConfigureTargetMarkerEvents() end
    end)
    if not ok then
        profiles.active = oldId
        if change then ApplySettings(previous) end
        local restored = pcall(function()
            if markersChanged then A.ConfigureTargetMarkerEvents() end
            if change then RefreshAppearance(candidate, screenX, screenY, renderScale) end
            if A.RefreshProfileControls then A.RefreshProfileControls(false, oldId) end
        end)
        switching = false
        local message = restored and T("Could not load the profile. Your settings were restored.")
            or T("Could not refresh the HUD. Your settings were restored. Reload the UI.")
        return Failed(message), err
    end

    -- The profile identity and settings are now committed. Combat operations
    -- are not reversible: keep the new settings if a later HUD operation fails.
    if oldProfile then oldProfile.settings = previous end
    profiles.lastActive = oldProfile and oldId
    if change then
        candidate.rowHeightExtra, candidate.rowHeight = A.saved.rowHeightExtra, nil
        profile.settings = candidate
    end
    local visibilityChanged = A.ClearTauntListVisibilityOverride()
    if hadPlacement or visibilityChanged or mediaChanged or change == "other"
        or (change == "sound" and A.IsBossWarningPreviewActive()) then
        local reconciled, reason = pcall(ReconcileProfile, previous, listPreview or crosshairPreview)
        if not reconciled then
            switching, notifyAt = false, nil
            return Failed(T("Profile loaded, but the HUD could not finish updating. Reload the UI.")), reason
        end
    end
    switching = false
    NotifyActivation(profile, hotkey)
    return true
end

function A.CycleSettingsProfile(direction)
    local profiles = A.saved and A.saved.settingsProfiles
    if not profiles or #profiles.entries <= 1 or (direction ~= 1 and direction ~= -1) then return false end
    local _, index = FindProfile(profiles, profiles.active)
    if not index then return false end
    local nextIndex = (index - 1 + direction) % #profiles.entries + 1
    return A.LoadSettingsProfile(profiles.entries[nextIndex].id, true)
end

function A.LoadFavoriteSettingsProfile()
    local profiles = A.saved and A.saved.settingsProfiles
    if not profiles or not profiles.favorite then return false end
    return A.LoadSettingsProfile(profiles.favorite, true)
end

function A.LoadLastSettingsProfile()
    local profiles = A.saved and A.saved.settingsProfiles
    if not profiles or not profiles.lastActive then return false end
    return A.LoadSettingsProfile(profiles.lastActive, true)
end

ZO_CreateStringId("SI_BINDING_NAME_ARCLIGHT_TAUNT_NEXT_PROFILE", T("Next profile"))
ZO_CreateStringId("SI_BINDING_NAME_ARCLIGHT_TAUNT_PREVIOUS_PROFILE", T("Previous profile"))
ZO_CreateStringId("SI_BINDING_NAME_ARCLIGHT_TAUNT_FAVORITE_PROFILE", T("Load favorite profile"))
ZO_CreateStringId("SI_BINDING_NAME_ARCLIGHT_TAUNT_LAST_PROFILE", T("Load last active profile"))
ZO_CreateStringId("SI_BINDING_NAME_ARCLIGHT_TAUNT_TOGGLE_LIST", T("Toggle taunt list"))
