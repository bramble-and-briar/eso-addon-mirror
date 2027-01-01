-- Arclight Taunt | Load, migrate and normalize saved preferences
-- Loaded in manifest order; Core.lua supplies defaults and normalization helpers.
local A = ArclightTaunt
local ALERT_SOUNDS = A.ALERT_SOUNDS
local FiniteBoundedNumber = A.FiniteBoundedNumber
local MAX_PER_COLUMN = A.MAX_PER_COLUMN
local MEDIA_BAR_FLAT = A.MEDIA_BAR_FLAT
local MEDIA_BAR_SIGNAL = A.MEDIA_BAR_SIGNAL
local MEDIA_BG_NONE = A.MEDIA_BG_NONE
local MEDIA_BG_OBSIDIAN = A.MEDIA_BG_OBSIDIAN
local defaults = A.defaults

local function MigrateSettings()
    -- Migrate untouched 0.5 defaults 5/2 to 7/4 without overriding custom
    -- values. An old value equal to the old default cannot be distinguished
    -- from a manually selected identical value.
    if (tonumber(A.saved.settingsVersion) or 0) < 501 then
        if tonumber(A.saved.warningAt) == 5 then A.saved.warningAt = 7 end
        if tonumber(A.saved.dangerAt) == 2 then A.saved.dangerAt = 4 end
        A.saved.settingsVersion = 501
    end
    -- Upgrade 0.5.1 -> 0.6: the former default was "show expired".
    -- There is no explicit-change flag in older saves, so the first upgrade
    -- resets this option to the new off-by-default behavior. Afterwards it is
    -- fully user-configurable and will no longer be changed by migrations.
    if (tonumber(A.saved.settingsVersion) or 0) < 600 then
        A.saved.showExpired = false
        A.saved.settingsVersion = 600
    end
    -- Upgrade to 0.8.2: users still on the original Glatt preset get
    -- Signal once. Explicitly selected Signature/third-party media are kept.
    -- Older releases did not store whether Glatt was selected intentionally,
    -- so this one-time migration cannot tell those two cases apart.
    if (tonumber(A.saved.settingsVersion) or 0) < 802 then
        if A.saved.barKey == MEDIA_BAR_FLAT then
            A.saved.barKey = MEDIA_BAR_SIGNAL
        end
        A.saved.settingsVersion = 802
    end
    -- 0.9: restore the clean urgency-tinted background. Carbon remains
    -- explicitly available; saved custom third-party media are preserved.
    -- Previous defaults were Obsidian and a textured track; as with older
    -- migrations, explicit selections equal to those defaults cannot be told apart.
    if (tonumber(A.saved.settingsVersion) or 0) < 900 then
        if A.saved.backgroundKey == MEDIA_BG_OBSIDIAN then
            A.saved.backgroundKey = MEDIA_BG_NONE
        end
        A.saved.texturedTrack = false
        A.saved.settingsVersion = 900
    end
    -- 0.9.3: a longer, lower-on-screen boss warning for fresh installs.
    -- Migrate only the two former defaults. Explicit nondefault values survive.
    -- Older releases did not record user intent when the chosen value was
    -- identical to the default, so those exact values will also be updated.
    if (tonumber(A.saved.settingsVersion) or 0) < 903 then
        if tonumber(A.saved.bossAlertDuration) == 2.0 then
            A.saved.bossAlertDuration = 2.5
        end
        if tonumber(A.saved.bossAlertOffsetY) == 155 then
            A.saved.bossAlertOffsetY = 290
        end
        A.saved.settingsVersion = 903
    end
    -- 0.9.5: move only the former early-warning default to 2.5 seconds.
    -- User-selected non-default thresholds remain unchanged. Old releases
    -- could not distinguish an explicitly chosen 2.0 from the old default.
    if (tonumber(A.saved.settingsVersion) or 0) < 905 then
        if tonumber(A.saved.bossEarlySeconds) == 2.0 then
            A.saved.bossEarlySeconds = 2.5
        end
        A.saved.settingsVersion = 905
    end
    -- 0.9.10 updated defaults without replacing existing preferences.
    if (tonumber(A.saved.settingsVersion) or 0) < 910 then
        A.saved.settingsVersion = 910
    end
    -- 1.0.0: release metadata and corrected displayed HUD-size default only.
    -- Never replace an existing player's settings when upgrading from beta.
    A.saved.settingsVersion = math.max(tonumber(A.saved.settingsVersion) or 0, 1000)
end

function A.NormalizeSettings(saved)
    -- The old pulse option was removed: no dangling UI state is needed.
    saved.pulseDanger = nil
    saved.showStunWarning = nil -- retired, unreleased experiments
    saved.urgencyCues = nil
    saved.showUnconfirmedReticle = saved.showUnconfirmedReticle == true
    saved.x = FiniteBoundedNumber(saved.x, defaults.x, -10000, 10000)
    saved.y = FiniteBoundedNumber(saved.y, defaults.y, -10000, 10000)
    saved.columns = (saved.columns == 2) and 2 or 1
    saved.limit = math.floor(FiniteBoundedNumber(saved.limit, defaults.limit, 4, MAX_PER_COLUMN))
    saved.opacity = FiniteBoundedNumber(saved.opacity, defaults.opacity, 0.25, 1)
    saved.width = math.floor(FiniteBoundedNumber(saved.width, defaults.width, 240, 360))
    saved.subtleWarningBg = saved.subtleWarningBg ~= false
    saved.showExpired = saved.showExpired == true
    saved.showBossIcon = saved.showBossIcon ~= false
    if type(saved.showTargetMarkers) ~= "boolean" then saved.showTargetMarkers = defaults.showTargetMarkers end
    saved.highlightBossNames = saved.highlightBossNames ~= false
    saved.pinBosses = saved.pinBosses == true
    saved.bossAlertText = saved.bossAlertText ~= false
    saved.bossAlertSound = saved.bossAlertSound == true
    saved.bossAlertElites = saved.bossAlertElites == true
    saved.bossAlertDuration = math.floor(
        FiniteBoundedNumber(saved.bossAlertDuration, defaults.bossAlertDuration, 1, 4) * 2 + 0.5
    ) / 2
    saved.bossAlertOpacity = math.floor(FiniteBoundedNumber(saved.bossAlertOpacity, defaults.bossAlertOpacity, 60, 100) + 0.5)
    saved.bossAlertOffsetY = math.floor(FiniteBoundedNumber(saved.bossAlertOffsetY, defaults.bossAlertOffsetY, 50, 600))
    if not ALERT_SOUNDS[saved.bossAlertSoundKey] then
        saved.bossAlertSoundKey = defaults.bossAlertSoundKey
    end
    saved.bossEarlySound = saved.bossEarlySound == true
    if not ALERT_SOUNDS[saved.bossEarlySoundKey] then
        saved.bossEarlySoundKey = defaults.bossEarlySoundKey
    end
    -- Keep strict selection; the removed deadly-only tier joins the broader
    -- strong-enemy option. Existing warning preferences remain independent.
    saved.bossMode = saved.bossMode == "strict" and "strict" or defaults.bossMode
    saved.texturedTrack = saved.texturedTrack ~= false
    saved.sortMode = nil -- the former alternative ordering has been removed
    saved.showImmunity, saved.showTauntStacks = nil, nil -- obsolete diagnostic preferences
    saved.highlightTarget = saved.highlightTarget ~= false
    saved.reduceAnimations = saved.reduceAnimations == true
    saved.focusStyle = nil -- obsolete visual designs; never restore their controls
    saved.targetHighlightStyle = saved.targetHighlightStyle == "strong" and "strong" or "subtle"
    saved.onlyMine = nil -- remove the obsolete tracking-mode preference
    saved.trackPlayerTargets = saved.trackPlayerTargets == true
    saved.header = nil -- obsolete status header removed
    saved.rowGap = math.floor(FiniteBoundedNumber(saved.rowGap, defaults.rowGap, 0, 8))
    if saved.rowHeightExtra ~= nil then
        saved.rowHeightExtra = math.floor(FiniteBoundedNumber(saved.rowHeightExtra, 0, 0, 40) + 0.5)
    end
    -- Legacy percentage is converted once after the selected fonts are measured.
    if saved.rowHeightExtra == nil then
        saved.rowHeight = FiniteBoundedNumber(saved.rowHeight, 100, 80, 160)
    else
        saved.rowHeight = nil
    end
    saved.barDisplay = (saved.barDisplay == "full") and "full" or "compact"
    saved.warningAt = math.floor(FiniteBoundedNumber(saved.warningAt, defaults.warningAt, 5, 12))
    saved.dangerAt = math.floor(FiniteBoundedNumber(saved.dangerAt, defaults.dangerAt, 1, 8))
    if saved.dangerAt >= saved.warningAt then
        saved.warningAt = math.min(12, saved.dangerAt + 1)
    end
    saved.removeDead = saved.removeDead ~= false
    saved.lockPosition = saved.lockPosition ~= false
    saved.hideInMenus = saved.hideInMenus ~= false
    saved.showTauntList = saved.showTauntList ~= false
    saved.mirrorTauntList = saved.mirrorTauntList == true
    saved.highContrast = saved.highContrast == true
    saved.bossListOnly = saved.bossListOnly == true
    saved.reticleBossOnly = saved.reticleBossOnly == true
    saved.reticleCombatOnly = nil -- live indicator is always combat-only
    saved.reticleBossMarker = nil -- retire the unshipped visual experiment
    if saved.reticleStyle ~= "circle" and saved.reticleStyle ~= "bar" then saved.reticleStyle = "off" end
    -- Preserve an enabled shape; remember it across disable/enable without
    -- changing the existing style field or any saved size/placement.
    if saved.reticleStyle ~= "off" then saved.reticleLastStyle = saved.reticleStyle
    elseif saved.reticleLastStyle ~= "bar" then saved.reticleLastStyle = "circle" end
    saved.reticleBarHeight = math.floor(FiniteBoundedNumber(saved.reticleBarHeight, defaults.reticleBarHeight, 2, 8) * 2 + 0.5) / 2
    saved.reticleRingWeight = math.floor(FiniteBoundedNumber(saved.reticleRingWeight, defaults.reticleRingWeight, 2, 8) * 2 + 0.5) / 2
    A.InitializeReticleProfiles(saved)
    saved.smartTime = saved.smartTime ~= false
    saved.growUp = saved.growUp == true
    saved.fitToScreen = saved.fitToScreen ~= false
    -- New installs default to enabled; respect existing users who disabled it.
    saved.bossEarlyWarning = saved.bossEarlyWarning ~= false
    saved.bossEarlySeconds = math.floor(FiniteBoundedNumber(
        saved.bossEarlySeconds, defaults.bossEarlySeconds, 1, 4) * 2 + 0.5) / 2
    saved.scale = FiniteBoundedNumber(saved.scale, defaults.scale, 0.7, 1.6)
    saved.fontSize = math.floor(FiniteBoundedNumber(saved.fontSize, defaults.fontSize, 85, 115))
    saved.barHeight = math.floor(FiniteBoundedNumber(saved.barHeight, defaults.barHeight, 2, 6))
    -- Keep nonempty keys for providers that register later or return after an
    -- update. Media.lua supplies a temporary fallback during rendering.
    for _, key in ipairs({"fontKey", "timerFontKey", "backgroundKey", "barKey"}) do
        if type(saved[key]) ~= "string" or saved[key] == "" then saved[key] = defaults[key] end
    end
end

-- Reticle profile helpers must be loaded before Bootstrap calls this.
-- Font-dependent row-height conversion remains in ApplyMedia after font measurement.
function A.LoadSettings()
    -- Profiles and the statistics switch are shared across megaservers.
    -- Only totals and their start date belong to a character on one world.
    -- The crosshair display is opt-in on fresh installs and upgrades alike.
    -- Explicit bar/circle selections remain ordinary saved preferences.
    local loadDefaults = {}
    for key, value in pairs(defaults) do
        if key ~= "reticleSize" and key ~= "reticleOffsetX" and key ~= "reticleOffsetY" and key ~= "reticleTrackOpacity" then
            loadDefaults[key] = value
        end
    end
    A.saved = ZO_SavedVars:NewAccountWide("ArclightTauntSaved", 1, nil, loadDefaults)
    -- Show one unobtrusive setup tip only to genuinely new installations.
    -- Older profiles already have a settingsVersion from previous migrations.
    -- Do not show a welcome banner after each update or UI reload.
    local firstInstall = A.saved.welcomeNoticeShown ~= true
        and (tonumber(A.saved.settingsVersion) or 0) == 0
    if not firstInstall then A.saved.welcomeNoticeShown = true end
    MigrateSettings()
    A.NormalizeSettings(A.saved)
    A.InitializeTauntTotals(ZO_SavedVars:NewCharacterIdSettings(
        "ArclightTauntSaved", 1, "Statistics", {}, GetWorldName()))
    return firstInstall
end
