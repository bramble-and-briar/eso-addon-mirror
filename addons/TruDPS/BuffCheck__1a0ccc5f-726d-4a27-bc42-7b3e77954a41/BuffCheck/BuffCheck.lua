-- BuffCheck v2.0 (formerly QuickSkull)
-- Vigor/Resolve/Brutality tracker, NEGATE alert and skull marker on right d-pad for ESO PvP ball groups.
-- PC and console (PS5 / Xbox Series). Settings use LibHarvensAddonSettings.
--
-- Split from SyncOrSwim 3.7. The group-synced burst countdown lives on in SyncOrSwim
-- (project archive: claude/archive/v3.7-with-countdown/) and is not part of this addon.

local ADDON_NAME = "BuffCheck"
ZO_CreateStringId("SI_BINDING_NAME_BUFFCHECK_SKULL", "Skull Marker On Target")

local defaults = {
    skullOnDpad = true,    -- tap right d-pad = skull on your target
    emptyTapClears = true, -- tap with nobody under the crosshair = pull the skull back (on you, then off)
    pvpOnly = false,       -- only take over right d-pad in PvP zones
    blockQuestCycle = false, -- true: right d-pad only skulls; false: it skulls AND still cycles quests
    unlocked = false,

    negateEnabled = true,
    negateFontSize = 80,
    negatePulse = true,
    negatePosX = 0,
    negatePosY = -200,
    negateLog = false,

    -- Vigor / Cloak tracker panel
    trackerEnabled = true,
    trackerPvpOnly = false,
    trackerIconSize = 48,
    trackerPosX = 0,
    trackerPosY = 330,
    vigorEnabled = true,
    vigorGreenAt = 3,    -- green at or above this many vigors on you
    cloakEnabled = true,   -- Major Resolve row (key names kept so saved settings carry over)
    cloakInRangeOnly = true,  -- applies to the Resolve and Brutality rows
    brutalityEnabled = true,  -- Major Brutality row (Igneous Weapons icon)
}

local sv -- saved variables

---------------------------------------------------------------------------
-- Helpers
---------------------------------------------------------------------------
local GetGameTimeMilliseconds = GetGameTimeMilliseconds
local zo_floor, zo_max, zo_min = math.floor, math.max, math.min

local IS_CONSOLE = type(ZO_IsConsoleOrGameCoreUI) == "function" and ZO_IsConsoleOrGameCoreUI() or false

-- Font string that exists on both PC and console
local function Font(size, effect)
    local face = IS_CONSOLE and "$(GAMEPAD_BOLD_FONT)" or "$(BOLD_FONT)"
    return string.format("%s|%d|%s", face, size, effect or "soft-shadow-thick")
end

-- HUD scenes our frames live in (HUD_UI_SCENE is the keyboard cursor mode; guard in case a platform lacks it)
local function HudScenes()
    local list = { HUD_SCENE }
    if HUD_UI_SCENE then list[#list + 1] = HUD_UI_SCENE end
    return list
end

local function AddHudFragment(control)
    local fragment = ZO_HUDFadeSceneFragment:New(control)
    for _, scene in ipairs(HudScenes()) do scene:AddFragment(fragment) end
end

-- Backdrop colors are set from Lua (XML color strings are easy to get in the wrong channel order)
local function StyleBackdrop(bd, alpha)
    if not bd then return end
    bd:SetCenterColor(0, 0, 0, alpha or 0.7)
    bd:SetEdgeColor(0.45, 0.45, 0.45, 1)
end

local function Print(msg)
    d("|c00CCFFBuffCheck:|r " .. msg)
end

local function IsInPvP()
    return IsPlayerInAvAWorld() or IsActiveWorldBattleground()
end

-- Our frames only draw on the HUD. Previews started from chat (a separate screen
-- on gamepad) or the settings menu wait until the player is back on the HUD.
local pendingHudAction
local function IsOnHud()
    for _, scene in ipairs(HudScenes()) do
        if scene:IsShowing() then return true end
    end
    return false
end

local function RunOnHud(fn)
    if IsOnHud() then
        pendingHudAction = nil
        fn()
    else
        pendingHudAction = fn
    end
end

-- Settings preview: while you adjust sliders in the settings menu, every frame is drawn
-- on top of the menu so you can see where it goes. Ends when you're back on the HUD.
local previewing = false
local previewTops = {}      -- [top level control] = draw tier before preview
local EndPreview            -- defined after the UI functions it needs

-- Frames show their idle/background state when unlocked for dragging OR in preview
local function ShowingAllFrames()
    return sv.unlocked or previewing
end

local function OnHudStateChange(_, newState)
    if newState == SCENE_SHOWN then
        if previewing and EndPreview then EndPreview() end
        if pendingHudAction then
            local fn = pendingHudAction
            pendingHudAction = nil
            fn()
        end
    end
end

---------------------------------------------------------------------------
-- On-screen alerts
--   NEGATE: enemy Negate Magic / Suppression Field / Absorption Field DEBUFF on you
--           (debuff only: a friendly Absorption Field heal is a buff)
-- To add an alert: add an entry here, a matching TopLevelControl in BuffCheck.xml,
-- and its <prefix>Enabled/FontSize/Pulse/PosX/PosY defaults.
---------------------------------------------------------------------------
local ALERTS = {
    {
        id = "Negate", prefix = "negate", label = "NEGATE",
        names = { "negate magic", "suppression field", "absorption field" },
        unitTag = "player",
        wantDebuff = true,
        r = 0.75, g = 0.2, b = 1, -- purple
        control = "BuffCheckNegate",
        menuDesc = "while you're inside an enemy Negate Magic, Suppression Field or Absorption Field",
    },
}
local ALERT_TEST_MS = 3000

local function AlertSetting(alert, key)
    return sv[alert.prefix .. key]
end

local function MatchesAlert(alert, name, effectType)
    if not name or name == "" then return false end
    if (effectType == BUFF_EFFECT_TYPE_DEBUFF) ~= alert.wantDebuff then return false end
    local cache = alert.nameCache
    local hit = cache[name]
    if hit == nil then
        hit = false
        local lower = zo_strlower(name)
        for i = 1, #alert.names do
            if lower:find(alert.names[i], 1, true) then hit = true break end
        end
        cache[name] = hit
    end
    return hit
end

-- slots[key] = endTime in seconds (frame time), 0 = untimed (lasts until it fades).
-- End times are only used to hide the alert when the effect runs out; no timer is shown.
local function RemoveKey(alert, key)
    alert.slots[key] = nil
end

local function ClearAlert(alert)
    ZO_ClearTable(alert.slots)
end

local function PruneExpired(alert)
    local now = GetFrameTimeSeconds()
    for key, endTime in pairs(alert.slots) do
        if endTime > 0 and endTime <= now then
            RemoveKey(alert, key)
        end
    end
end

local function AlertActive(alert)
    PruneExpired(alert)
    if next(alert.slots) ~= nil then return true end
    return GetGameTimeMilliseconds() < alert.testUntil
end

local function OnAlertUpdate(alert)
    if not alert.shown then return end
    local c = alert.ctrl
    if not AlertActive(alert) then
        alert.shown = false
        EVENT_MANAGER:UnregisterForUpdate(alert.updateName)
        c.container:SetHidden(not ShowingAllFrames())
        c.text:SetAlpha(1)
        return
    end

    if AlertSetting(alert, "Pulse") then
        c.text:SetAlpha(0.7 + 0.3 * math.sin(GetGameTimeMilliseconds() / 125))
    else
        c.text:SetAlpha(1)
    end
end

local function RefreshAlert(alert)
    if not alert.ctrl then return end
    if AlertActive(alert) and AlertSetting(alert, "Enabled") then
        if not alert.shown then
            alert.shown = true
            alert.ctrl.container:SetHidden(false)
            OnAlertUpdate(alert)
            EVENT_MANAGER:RegisterForUpdate(alert.updateName, 0, alert.updateFn)
        end
    elseif alert.shown then
        ClearAlert(alert)
        alert.testUntil = 0
        OnAlertUpdate(alert)
    end
end

local function RefreshAllAlerts()
    for _, alert in ipairs(ALERTS) do RefreshAlert(alert) end
end

-- slots are keyed by effect slot; untimed effects (0) last until they fade
local function StoreMatch(alert, key, beginTime, endTime)
    if endTime and beginTime and endTime > beginTime then
        alert.slots[key] = endTime
    else
        alert.slots[key] = 0
    end
end

local function OnEffectChanged(_, changeType, effectSlot, effectName, unitTag, beginTime, endTime,
                               stackCount, iconName, buffType, effectType, abilityType, statusEffectType,
                               unitName, unitId, abilityId, sourceType)
    if sv.negateLog and changeType == EFFECT_RESULT_GAINED then
        Print(string.format("you gained: %s (id %s, %s)", tostring(effectName), tostring(abilityId),
            effectType == BUFF_EFFECT_TYPE_DEBUFF and "debuff" or "buff"))
    end

    for _, alert in ipairs(ALERTS) do
        if MatchesAlert(alert, effectName, effectType) then
            if changeType == EFFECT_RESULT_FADED then
                RemoveKey(alert, effectSlot)
            else
                StoreMatch(alert, effectSlot, beginTime, endTime)
            end
            RefreshAlert(alert)
        end
    end
end

-- Rebuild from the player's current effects (after loading screens / full updates)
local function RescanAlerts()
    for _, alert in ipairs(ALERTS) do ClearAlert(alert) end
    for i = 1, GetNumBuffs("player") do
        local name, beginTime, endTime, slot, _, _, _, effectType = GetUnitBuffInfo("player", i)
        for _, alert in ipairs(ALERTS) do
            if MatchesAlert(alert, name, effectType) then
                StoreMatch(alert, slot, beginTime, endTime)
            end
        end
    end
    RefreshAllAlerts()
end

local function TestAlert(alert)
    Print(alert.label .. (IsOnHud() and " preview (3s)" or " preview will show when you're back on the HUD"))
    RunOnHud(function()
        alert.testUntil = GetGameTimeMilliseconds() + ALERT_TEST_MS
        RefreshAlert(alert)
    end)
end

local function UpdateAlertLayout(alert)
    local c = alert.ctrl
    if not c then return end
    c.top:ClearAnchors()
    c.top:SetAnchor(CENTER, GuiRoot, CENTER, AlertSetting(alert, "PosX"), AlertSetting(alert, "PosY"))
    local fs = AlertSetting(alert, "FontSize")
    c.text:SetFont(Font(fs, "thick-outline"))
    c.text:SetText(alert.label)
    c.text:SetColor(alert.r, alert.g, alert.b, 1)
    c.top:SetDimensions(zo_floor(fs * 0.75 * #alert.label) + 40, zo_floor(fs * 1.4))
end

local function UpdateAllAlertLayouts()
    for _, alert in ipairs(ALERTS) do UpdateAlertLayout(alert) end
end

local function SetupAlerts()
    for _, alert in ipairs(ALERTS) do
        alert.slots = {}
        alert.nameCache = {}  -- effect name -> matches this alert (filled as names are seen)
        alert.testUntil = 0
        alert.shown = false
        alert.updateName = ADDON_NAME .. alert.id
        alert.updateFn = function() OnAlertUpdate(alert) end

        local top = _G[alert.control]
        if top then
            local container = top:GetNamedChild("Container")
            StyleBackdrop(top:GetNamedChild("MoveBG"))
            alert.ctrl = {
                top = top,
                moveBG = top:GetNamedChild("MoveBG"),
                container = container,
                text = container:GetNamedChild("Text"),
            }

            top:SetHandler("OnMoveStop", function(control)
                local cx, cy = control:GetCenter()
                local rx, ry = GuiRoot:GetCenter()
                sv[alert.prefix .. "PosX"] = zo_floor(cx - rx + 0.5)
                sv[alert.prefix .. "PosY"] = zo_floor(cy - ry + 0.5)
                UpdateAlertLayout(alert)
            end)

            AddHudFragment(top)
            UpdateAlertLayout(alert)
        else
            Print("UI for " .. alert.label .. " failed to load (BuffCheck.xml)")
        end
    end

    EVENT_MANAGER:RegisterForEvent(ADDON_NAME .. "Alerts", EVENT_EFFECT_CHANGED, OnEffectChanged)
    EVENT_MANAGER:AddFilterForEvent(ADDON_NAME .. "Alerts", EVENT_EFFECT_CHANGED, REGISTER_FILTER_UNIT_TAG, "player")
    EVENT_MANAGER:RegisterForEvent(ADDON_NAME .. "Alerts", EVENT_EFFECTS_FULL_UPDATE, RescanAlerts)
end

---------------------------------------------------------------------------
-- Vigor / Resolve tracker (separate panel, bottom of the screen)
--   Row 1: Echoing Vigor HoTs currently on YOU / players who could vigor you right now
--          (online, alive, in range, you included). Green at or above vigorGreenAt
--          (capped at that player count). Below it: orange if your OWN vigor is one of
--          them, red if it isn't.
--   Row 2: group members with Major Resolve / counted members.
--          Counted = online, alive and (optionally) in support range. Green when
--          everyone counted has it. Otherwise orange if YOU have it, red if you don't.
--   Row 3: same as row 2, for Major Brutality (shown with the Igneous Weapons icon).
-- One pass over the group fills every row. Polled 5x a second in combat, once a second
-- out of combat; labels are only redrawn when their number or color changes.
---------------------------------------------------------------------------
local VIGOR_NAME = "echoing vigor"
local RESOLVE_NAME = "major resolve"
local BRUTALITY_NAME = "major brutality"
-- Igneous Weapons (Dragonknight, Molten Weapons morph). Its icon comes from the game when
-- the ID really is Igneous Weapons; otherwise the fallback texture path is used.
local IGNEOUS_WEAPONS_ID = 31874
local IGNEOUS_ICON_FALLBACK = "/esoui/art/icons/ability_dragonknight_015_a.dds"
local VIGOR_ICON = "/esoui/art/icons/ability_ava_echoing_vigor.dds"
local CLOAK_ICON = "/esoui/art/icons/ability_warden_001_a.dds"
local TRACKER_POLL_COMBAT_MS = 200  -- 5x a second in combat (same as before)
local TRACKER_POLL_IDLE_MS = 1000   -- once a second out of combat
local COLOR_RED = { 1, 0.25, 0.25 }
local COLOR_ORANGE = { 1, 0.6, 0.1 }
local COLOR_GREEN = { 0.3, 1, 0.3 }

local trk = {}            -- controls
local trackerRunning = false
local trackerPollMs = 0   -- current poll interval (fast in combat, slow out of combat)
local vigorIconLearned = false

-- Buff name -> what it is. Each name is lowercased and searched only the first time it is
-- seen; after that it's a table lookup, so a scan creates no new strings (no garbage).
local KIND_NONE, KIND_VIGOR, KIND_RESOLVE, KIND_BRUTALITY = 0, 1, 2, 3
local buffKind = {}

local function KindOf(name)
    local kind = buffKind[name]
    if kind == nil then
        local lower = zo_strlower(name)
        if lower:find(VIGOR_NAME, 1, true) then kind = KIND_VIGOR
        elseif lower:find(RESOLVE_NAME, 1, true) then kind = KIND_RESOLVE
        elseif lower:find(BRUTALITY_NAME, 1, true) then kind = KIND_BRUTALITY
        else kind = KIND_NONE end
        buffKind[name] = kind
    end
    return kind
end

-- One pass over a unit's buffs. Returns: vigor count, own vigor among them,
-- has Major Resolve, has Major Brutality.
local function ScanUnit(unitTag)
    local vigors, myVigor, resolve, brutality = 0, false, false, false
    for i = 1, GetNumBuffs(unitTag) do
        local name, _, _, _, _, icon, _, effectType, _, _, _, _, castByPlayer = GetUnitBuffInfo(unitTag, i)
        if name and name ~= "" and effectType ~= BUFF_EFFECT_TYPE_DEBUFF then
            local kind = KindOf(name)
            if kind == KIND_VIGOR then
                vigors = vigors + 1
                if castByPlayer then myVigor = true end
                -- Use the game's own icon for vigor the first time we see one
                if not vigorIconLearned and icon and icon ~= "" and trk.vigorIcon then
                    trk.vigorIcon:SetTexture(icon)
                    vigorIconLearned = true
                end
            elseif kind == KIND_RESOLVE then
                resolve = true
            elseif kind == KIND_BRUTALITY then
                brutality = true
            end
        end
    end
    return vigors, myVigor, resolve, brutality
end

local function IgneousIcon()
    if type(GetAbilityName) == "function" and type(GetAbilityIcon) == "function" then
        local name = GetAbilityName(IGNEOUS_WEAPONS_ID)
        if name and zo_strlower(name):find("igneous", 1, true) then
            local icon = GetAbilityIcon(IGNEOUS_WEAPONS_ID)
            if icon and icon ~= "" then return icon end
        end
    end
    return IGNEOUS_ICON_FALLBACK
end

-- Green at/above the cutoff (never more than the players who could vigor you).
-- Below it: orange while your own vigor is up, red when it isn't.
local function VigorColor(n, mine, possible)
    if n >= zo_max(1, zo_min(sv.vigorGreenAt, possible)) then return COLOR_GREEN end
    if mine then return COLOR_ORANGE end
    return COLOR_RED
end

-- Green when everyone counted has it. Otherwise orange while YOU have it, red when you
-- don't. Used by Resolve and Brutality.
local function GroupBuffColor(have, counted, mine)
    if counted > 0 and have >= counted then return COLOR_GREEN end
    if mine then return COLOR_ORANGE end
    return COLOR_RED
end

-- Only touch a label when its text or color actually changed
local function SetRow(label, have, total, color)
    if label.qsHave ~= have or label.qsTotal ~= total then
        label.qsHave, label.qsTotal = have, total
        label:SetText(string.format("%d/%d", have, total))
    end
    if label.qsColor ~= color then
        label.qsColor = color
        label:SetColor(color[1], color[2], color[3], 1)
    end
end

-- Forget what's on screen so the next update redraws everything (after layout changes)
local function InvalidateRows()
    for _, label in ipairs({ trk.vigorText, trk.cloakText, trk.brutText }) do
        if label then label.qsHave, label.qsTotal, label.qsColor = nil, nil, nil end
    end
end

-- One pass over the group fills all three rows.
--   possible        = live, in-range players (you included) -> who could vigor you
--   counted/have*   = live players (in range if that setting is on) -> Resolve / Brutality
local function UpdateTracker()
    if not trk.top then return end
    local inRangeOnly = sv.cloakInRangeOnly
    local needGroup = sv.cloakEnabled or sv.brutalityEnabled

    -- You: vigors on you, and whether you have Resolve / Brutality yourself
    local vigors, myVigor, myResolve, myBrutality = ScanUnit("player")
    local meAlive = not IsUnitDead("player")
    local possible, counted, haveResolve, haveBrutality = 0, 0, 0, 0
    if meAlive then
        possible, counted = 1, 1
        if myResolve then haveResolve = 1 end
        if myBrutality then haveBrutality = 1 end
    end

    if IsUnitGrouped("player") then
        for i = 1, GetGroupSize() do
            local tag = GetGroupUnitTagByIndex(i)
            if tag and DoesUnitExist(tag) and not AreUnitsEqual(tag, "player")
                and IsUnitOnline(tag) and not IsUnitDead(tag) then
                local inRange = IsUnitInGroupSupportRange(tag)
                if inRange then possible = possible + 1 end
                if needGroup and (inRange or not inRangeOnly) then
                    counted = counted + 1
                    local _, _, resolve, brutality = ScanUnit(tag)
                    if resolve then haveResolve = haveResolve + 1 end
                    if brutality then haveBrutality = haveBrutality + 1 end
                end
            end
        end
    end
    possible = zo_max(1, possible)

    if sv.vigorEnabled then
        SetRow(trk.vigorText, vigors, possible, VigorColor(vigors, myVigor, possible))
    end
    if sv.cloakEnabled then
        SetRow(trk.cloakText, haveResolve, counted, GroupBuffColor(haveResolve, counted, myResolve))
    end
    if sv.brutalityEnabled then
        SetRow(trk.brutText, haveBrutality, counted, GroupBuffColor(haveBrutality, counted, myBrutality))
    end
end

local function TrackerShouldShow()
    if not sv.trackerEnabled then return false end
    if not (sv.vigorEnabled or sv.cloakEnabled or sv.brutalityEnabled) then return false end
    if sv.trackerPvpOnly and not IsInPvP() then return false end
    return true
end

local function LayoutTracker()
    if not trk.top then return end
    local size = sv.trackerIconSize
    local gap = zo_floor(size * 0.2)
    local font = Font(zo_floor(size * 0.8), "thick-outline")

    trk.top:ClearAnchors()
    trk.top:SetAnchor(CENTER, GuiRoot, CENTER, sv.trackerPosX, sv.trackerPosY)

    local rows = {}
    trk.vigorRow:SetHidden(not sv.vigorEnabled)
    trk.cloakRow:SetHidden(not sv.cloakEnabled)
    trk.brutRow:SetHidden(not sv.brutalityEnabled)
    if sv.vigorEnabled then rows[#rows + 1] = trk.vigorRow end
    if sv.cloakEnabled then rows[#rows + 1] = trk.cloakRow end
    if sv.brutalityEnabled then rows[#rows + 1] = trk.brutRow end

    for _, pair in ipairs({ { trk.vigorIcon, trk.vigorText }, { trk.cloakIcon, trk.cloakText }, { trk.brutIcon, trk.brutText } }) do
        pair[1]:SetDimensions(size, size)
        pair[2]:SetFont(font)
        pair[2]:ClearAnchors()
        pair[2]:SetAnchor(LEFT, pair[1], RIGHT, gap, 0)
    end

    local width = size * 4
    for i, row in ipairs(rows) do
        row:ClearAnchors()
        row:SetDimensions(width, size)
        row:SetAnchor(TOPLEFT, trk.top, TOPLEFT, gap, gap + (i - 1) * (size + gap))
    end
    trk.top:SetDimensions(width + gap * 2, zo_max(1, #rows) * (size + gap) + gap)
    InvalidateRows()
end

local function WantedPollMs()
    return IsUnitInCombat("player") and TRACKER_POLL_COMBAT_MS or TRACKER_POLL_IDLE_MS
end

local function RefreshTracker()
    if not trk.top then return end
    local show = TrackerShouldShow() or ShowingAllFrames()
    trk.container:SetHidden(not show)
    if show then
        local ms = WantedPollMs()
        if not trackerRunning or ms ~= trackerPollMs then
            if not trackerRunning then UpdateTracker() end
            trackerRunning, trackerPollMs = true, ms
            EVENT_MANAGER:UnregisterForUpdate(ADDON_NAME .. "Tracker")
            EVENT_MANAGER:RegisterForUpdate(ADDON_NAME .. "Tracker", ms, UpdateTracker)
        end
    elseif trackerRunning then
        trackerRunning, trackerPollMs = false, 0
        EVENT_MANAGER:UnregisterForUpdate(ADDON_NAME .. "Tracker")
    end
end

local function SetupTracker()
    local top = BuffCheckTracker
    if not top then
        Print("UI for the Vigor/Resolve tracker failed to load (BuffCheck.xml)")
        return
    end
    local container = top:GetNamedChild("Container")
    trk.top = top
    trk.moveBG = top:GetNamedChild("MoveBG")
    StyleBackdrop(trk.moveBG)
    trk.container = container
    trk.vigorRow = container:GetNamedChild("Vigor")
    trk.cloakRow = container:GetNamedChild("Cloak")
    trk.vigorIcon = trk.vigorRow:GetNamedChild("Icon")
    trk.vigorText = trk.vigorRow:GetNamedChild("Text")
    trk.cloakIcon = trk.cloakRow:GetNamedChild("Icon")
    trk.cloakText = trk.cloakRow:GetNamedChild("Text")
    trk.brutRow = container:GetNamedChild("Brutality")
    trk.brutIcon = trk.brutRow:GetNamedChild("Icon")
    trk.brutText = trk.brutRow:GetNamedChild("Text")

    trk.vigorIcon:SetTexture(VIGOR_ICON)
    trk.cloakIcon:SetTexture(CLOAK_ICON)
    trk.brutIcon:SetTexture(IgneousIcon())

    top:SetHandler("OnMoveStop", function(control)
        local cx, cy = control:GetCenter()
        local rx, ry = GuiRoot:GetCenter()
        sv.trackerPosX = zo_floor(cx - rx + 0.5)
        sv.trackerPosY = zo_floor(cy - ry + 0.5)
        LayoutTracker()
    end)

    AddHudFragment(top)
    LayoutTracker()
    RefreshTracker()

    -- Entering combat: check fast right away. Leaving: slow down.
    EVENT_MANAGER:RegisterForEvent(ADDON_NAME .. "Tracker", EVENT_PLAYER_COMBAT_STATE, function()
        RefreshTracker()
        if trackerRunning then UpdateTracker() end
    end)
end

---------------------------------------------------------------------------
-- UI setup, position, size, unlock
---------------------------------------------------------------------------
local function ApplyLock()
    local unlocked = sv.unlocked          -- draggable
    local showAll = ShowingAllFrames()    -- visible with background

    for _, alert in ipairs(ALERTS) do
        local c = alert.ctrl
        if c then
            c.top:SetMouseEnabled(unlocked)
            c.top:SetMovable(unlocked)
            c.moveBG:SetHidden(not showAll)
            if not alert.shown then c.container:SetHidden(not showAll) end
        end
    end

    if trk.top then
        trk.top:SetMouseEnabled(unlocked)
        trk.top:SetMovable(unlocked)
        trk.moveBG:SetHidden(not showAll)
        RefreshTracker()
    end
end

local function AllTopLevels()
    local list = {}
    for _, alert in ipairs(ALERTS) do
        if alert.ctrl then list[#list + 1] = alert.ctrl.top end
    end
    if trk.top then list[#list + 1] = trk.top end
    return list
end

-- Show every frame above the settings menu
local function StartPreview()
    -- Only from a menu: on the HUD the frames are already visible, and nothing would end it
    if previewing or IsOnHud() then return end
    previewing = true
    for _, top in ipairs(AllTopLevels()) do
        previewTops[top] = top:GetDrawTier() or DT_LOW
        top:SetDrawTier(DT_HIGH)
        top:SetHidden(false)   -- the HUD fragment hid it when the menu opened
        top:SetAlpha(1)        -- the fragment fades alpha out when hiding
    end
    ApplyLock()
end

EndPreview = function()
    if not previewing then return end
    previewing = false
    for top, tier in pairs(previewTops) do
        top:SetDrawTier(tier)
    end
    ZO_ClearTable(previewTops)
    ApplyLock()
end

local function ResetToDefaults()
    for k, v in pairs(defaults) do sv[k] = v end
    UpdateAllAlertLayouts()
    LayoutTracker()
    ApplyLock()
    RefreshTracker()
    Print("settings reset to defaults")
end

---------------------------------------------------------------------------
-- Settings panel (LibHarvensAddonSettings: works with keyboard, gamepad and console)
-- PC: Settings > Addons > Buff Check. Console: Settings > Add-Ons > Buff Check.
---------------------------------------------------------------------------
local function CreateSettingsMenu()
    local LHAS = LibHarvensAddonSettings
    if not LHAS then return end

    local panel = LHAS:AddAddon("Buff Check", {
        allowDefaults = true,
        allowRefresh = true,
        defaultsFunction = ResetToDefaults,
    })
    if not panel then return end

    local function section(label)
        return { type = LHAS.ST_SECTION, label = label }
    end

    local function note(text)
        return { type = LHAS.ST_LABEL, label = text }
    end

    local function checkbox(label, tooltip, key, onSet, disable)
        return {
            type = LHAS.ST_CHECKBOX, label = label, tooltip = tooltip,
            default = defaults[key],
            getFunction = function() return sv[key] end,
            setFunction = function(v) sv[key] = v; if onSet then onSet() end end,
            disable = disable,
        }
    end

    -- Moving any slider shows every frame on top of the menu (live preview)
    local function slider(label, tooltip, key, min, max, step, onSet)
        return {
            type = LHAS.ST_SLIDER, label = label, tooltip = tooltip,
            min = min, max = max, step = step, format = "%d",
            default = defaults[key],
            getFunction = function() return sv[key] end,
            setFunction = function(v)
                sv[key] = v
                StartPreview()
                if onSet then onSet() end
            end,
        }
    end

    local function button(label, tooltip, text, handler)
        return {
            type = LHAS.ST_BUTTON, label = label, tooltip = tooltip,
            buttonText = text, clickHandler = handler,
        }
    end

    local options = {
        note("Tip: move any slider and every frame shows on top of this menu so you can see where it goes. They go back to normal when you close the menu."),
        section("Skull Marker"),
        checkbox("Skull On Right D-Pad",
            "Tap right d-pad to put the skull on whoever is under your crosshair, tap again on them to remove it. Never on your own group members, never on players on your side in PvP (your alliance in Cyrodiil / Imperial City, your team in battlegrounds), and never over another marker like the blue square. Your group sees it. Right d-pad still cycles quests too, unless you turn on Stop Quest Cycling.",
            "skullOnDpad"),
        checkbox("Stop Quest Cycling",
            "On: right d-pad only does the skull and no longer cycles your tracked quest. Off: it does both.",
            "blockQuestCycle", nil, function() return not sv.skullOnDpad end),
        checkbox("Only In PvP",
            "Only use right d-pad for the skull in Cyrodiil, Imperial City and battlegrounds (everywhere else it just cycles quests).",
            "pvpOnly", nil, function() return not sv.skullOnDpad end),
        checkbox("Tap On Nothing Clears Skull",
            "With nobody under your crosshair, one tap pulls the skull back: it jumps to you for a split second and comes off, so it leaves whoever had it. Off: tapping on nothing does nothing.",
            "emptyTapClears"),
        note("Keyboard: bind a key in Controls > Keybindings > Buff Check > Skull Marker On Target. Chat: /bc skull."),

        section("Frames"),
        checkbox("Unlock Frames For Dragging",
            "PC keyboard: keeps every frame visible on the HUD with a background so you can drag it (press . for the cursor). Turn off when done.",
            "unlocked", ApplyLock),
    }

    for _, alert in ipairs(ALERTS) do
        local p = alert.prefix
        local relayout = function() UpdateAlertLayout(alert) end
        options[#options + 1] = section(alert.label .. " Alert")
        options[#options + 1] = checkbox("Show " .. alert.label, "Big " .. alert.label .. " on screen " .. alert.menuDesc,
            p .. "Enabled", function() RefreshAlert(alert) end)
        options[#options + 1] = checkbox("Pulse", "Pulse the text so it's harder to miss", p .. "Pulse")
        options[#options + 1] = slider("Size", "Font size of the " .. alert.label .. " alert", p .. "FontSize", 40, 160, 4, relayout)
        options[#options + 1] = slider(alert.label .. " X", "Move the " .. alert.label .. " alert left (-) or right (+)", p .. "PosX", -1920, 1920, 10, relayout)
        options[#options + 1] = slider(alert.label .. " Y", "Move the " .. alert.label .. " alert up (-) or down (+)", p .. "PosY", -1080, 1080, 10, relayout)
        options[#options + 1] = button("Test " .. alert.label, "Shows the alert for 3 seconds once you're back on the HUD",
            "Test", function() TestAlert(alert) end)
    end

    local relayoutTracker = function() LayoutTracker(); RefreshTracker(); UpdateTracker() end
    local recolor = function() UpdateTracker() end
    options[#options + 1] = section("Vigor, Resolve & Brutality Tracker")
    options[#options + 1] = checkbox("Show Tracker", "Panel near the bottom: Echoing Vigors on you, and group members with Major Resolve and Major Brutality", "trackerEnabled", relayoutTracker)
    options[#options + 1] = checkbox("Only In PvP", "Only show the tracker in Cyrodiil, Imperial City and battlegrounds", "trackerPvpOnly", relayoutTracker)
    options[#options + 1] = slider("Icon Size", "Size of the icons (text scales with it)", "trackerIconSize", 24, 96, 4, relayoutTracker)
    options[#options + 1] = slider("Tracker X", "Move the Vigor/Resolve panel left (-) or right (+)", "trackerPosX", -1920, 1920, 10, relayoutTracker)
    options[#options + 1] = slider("Tracker Y", "Move the Vigor/Resolve panel up (-) or down (+)", "trackerPosY", -1080, 1080, 10, relayoutTracker)
    options[#options + 1] = checkbox("Show Echoing Vigor Row", "How many Echoing Vigor heals are on you right now", "vigorEnabled", relayoutTracker)
    options[#options + 1] = slider("Vigor: Green At Or Above", "Green at or above this many vigors on you. Below it: orange if your own vigor is up, red if it isn't.", "vigorGreenAt", 1, 12, 1, recolor)
    options[#options + 1] = note("Vigor shows vigors on you / live, in-range players who could vigor you (you included). Green never needs more than that number.")
    options[#options + 1] = checkbox("Show Resolve Row", "Group members with Major Resolve / members counted (dead and offline players are not counted)", "cloakEnabled", relayoutTracker)
    options[#options + 1] = checkbox("Show Brutality Row", "Group members with Major Brutality / members counted (Igneous Weapons icon)", "brutalityEnabled", relayoutTracker)
    options[#options + 1] = checkbox("Only Count Players In Range", "Resolve and Brutality rows: skip groupmates out of support range (the game can't show their buffs reliably)", "cloakInRangeOnly", recolor)
    options[#options + 1] = note("Resolve and Brutality: green when everyone counted has it, orange when you have it but someone doesn't, red when you don't. Dead and out-of-range players aren't counted.")

    options[#options + 1] = section("Troubleshooting")
    options[#options + 1] = checkbox("Log Effects To Chat",
        "Print every effect you gain to chat. Use it to check the NEGATE trigger in a real fight.",
        "negateLog")

    panel:AddSettings(options)
end

---------------------------------------------------------------------------
-- Skull marker
-- Puts the game's skull target marker on whoever is under your crosshair; again on
-- them removes it (the game toggles a marker off when the same one is assigned again).
-- With nobody under the crosshair, a tap clears the skull (see ClearSkull).
-- Uses the built-in group target markers, so your whole group sees it.
-- Triggered by right d-pad, the PC keybind, or /bc skull.
-- (Down d-pad can't be used: its camera functions are private to ZOS code.)
---------------------------------------------------------------------------
local SKULL = TARGET_MARKER_TYPE_EIGHT -- skull in the game's marker table

-- Is the unit under the crosshair someone in your group?
local function TargetIsGroupMember()
    if not IsUnitGrouped("player") then return false end
    for i = 1, GetGroupSize() do
        local tag = GetGroupUnitTagByIndex(i)
        if tag and AreUnitsEqual("reticleover", tag) then return true end
    end
    return false
end

-- In Cyrodiil / Imperial City / battlegrounds: is the target a player on your side?
-- AvA: same alliance. Battlegrounds (teams aren't alliances): a player you can't attack.
local function TargetIsFriendlyPvPPlayer()
    if not IsInPvP() or not IsUnitPlayer("reticleover") then return false end
    if IsPlayerInAvAWorld() and GetUnitAlliance("reticleover") == GetUnitAlliance("player") then return true end
    if type(IsUnitAttackable) == "function" and not IsUnitAttackable("reticleover") then return true end
    return false
end

-- Clear: with nothing under the crosshair the game puts the marker on YOU. Each marker
-- can only be on one unit, so that pulls the skull off whoever had it; then we assign it
-- again to take it off you. The second assign waits until the game shows the skull on you.
local CLEAR_POLL_MS = 100
local CLEAR_TIMEOUT_MS = 1500
local CLEAR_UPDATE = ADDON_NAME .. "SkullClear"
local clearStarted

local function MarkerOn(unitTag)
    if type(GetUnitTargetMarkerType) ~= "function" then return nil end
    return GetUnitTargetMarkerType(unitTag)
end

local function StopClear()
    EVENT_MANAGER:UnregisterForUpdate(CLEAR_UPDATE)
    clearStarted = nil
end

local function ClearSkull()
    local mine = MarkerOn("player")
    if mine == SKULL then
        AssignTargetMarkerToReticleTarget(SKULL) -- already on you: one assign takes it off
        return true
    end
    if mine and mine ~= TARGET_MARKER_TYPE_NONE then
        return false, "you have another marker on you - can't clear the skull this way"
    end
    if clearStarted then return true end -- a clear is already running
    AssignTargetMarkerToReticleTarget(SKULL) -- skull jumps to you (off your old target)
    clearStarted = GetGameTimeMilliseconds()
    EVENT_MANAGER:RegisterForUpdate(CLEAR_UPDATE, CLEAR_POLL_MS, function()
        if DoesUnitExist("reticleover") then StopClear() return end -- you aimed at someone: leave it
        if MarkerOn("player") == SKULL then
            StopClear()
            AssignTargetMarkerToReticleTarget(SKULL) -- off you
        elseif GetGameTimeMilliseconds() - clearStarted > CLEAR_TIMEOUT_MS then
            StopClear()
        end
    end)
    return true
end

-- Returns true if a skull was placed/removed/cleared, or false plus a reason
local function ToggleSkullOnTarget()
    if not SKULL or type(AssignTargetMarkerToReticleTarget) ~= "function" then return false, "target markers unavailable" end
    if not DoesUnitExist("reticleover") then
        if not sv.emptyTapClears then return false, "no target under your crosshair" end
        return ClearSkull()
    end
    if clearStarted then StopClear() end
    if TargetIsGroupMember() then return false, "can't skull a group member" end
    if TargetIsFriendlyPvPPlayer() then return false, "can't skull a player on your side" end
    -- Someone already put a different marker (blue square etc.) on them: leave it alone
    if type(GetUnitTargetMarkerType) == "function" then
        local current = GetUnitTargetMarkerType("reticleover")
        if current and current ~= TARGET_MARKER_TYPE_NONE and current ~= SKULL then
            return false, "target already has another marker"
        end
    end
    AssignTargetMarkerToReticleTarget(SKULL)
    return true
end

-- Global for Bindings.xml (PC keybind, works in any mode/zone)
function BuffCheck_Skull()
    ToggleSkullOnTarget()
end

---------------------------------------------------------------------------
-- D-pad / quest-cycle hook
---------------------------------------------------------------------------
local function HookQuestCycle()
    local tracker = FOCUSED_QUEST_TRACKER
    if not (tracker and tracker.AssistNext) then
        Print("couldn't take over right d-pad - use the keybind or /bc skull")
        return
    end
    local original = tracker.AssistNext
    tracker.AssistNext = function(self, ...)
        if sv.skullOnDpad and (not sv.pvpOnly or IsInPvP()) then
            ToggleSkullOnTarget()
            if sv.blockQuestCycle then return end -- right d-pad only skulls
        end
        return original(self, ...) -- quest cycling still happens unless blocked
    end
end

---------------------------------------------------------------------------
-- Slash commands
---------------------------------------------------------------------------
local function PrintStatus()
    d("|c00CCFF=== BuffCheck 2.0 ===|r")
    d("Skull on right d-pad: " .. (sv.skullOnDpad and ("|c44FF44on|r" .. (sv.pvpOnly and " (PvP only)" or "")) or "off"))
    d("/bc skull - skull your target (nothing targeted: clear it)   /bc unlock - move frames")
    d("/bc negtest - preview NEGATE   /bc log - log effects to chat")
end

local function OnSlash(arg)
    arg = zo_strlower(zo_strtrim(arg or ""))
    if arg == "skull" then
        local ok, why = ToggleSkullOnTarget()
        if not ok then Print(why) end
    elseif arg == "negtest" then
        TestAlert(ALERTS[1])
    elseif arg == "neglog" or arg == "log" then
        sv.negateLog = not sv.negateLog
        Print("effect logging " .. (sv.negateLog and "ON - stand in a negate and read chat" or "off"))
    elseif arg == "unlock" or arg == "lock" then
        sv.unlocked = (arg == "unlock")
        ApplyLock()
        Print(sv.unlocked and "frame unlocked - drag it, then /bc lock" or "frame locked")
    else
        PrintStatus()
    end
end

---------------------------------------------------------------------------
-- Load
---------------------------------------------------------------------------
local function OnAddonLoaded(_, addonName)
    if addonName ~= ADDON_NAME then return end
    EVENT_MANAGER:UnregisterForEvent(ADDON_NAME, EVENT_ADD_ON_LOADED)

    sv = ZO_SavedVars:NewAccountWide("BuffCheckVars", 1, nil, defaults)

    for _, scene in ipairs(HudScenes()) do
        scene:RegisterCallback("StateChange", OnHudStateChange)
    end

    SetupAlerts()
    SetupTracker()
    ApplyLock()
    CreateSettingsMenu()
    HookQuestCycle()

    EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_PLAYER_ACTIVATED, function()
        RescanAlerts()
        RefreshTracker() -- PvP-only setting depends on the zone
    end)

    SLASH_COMMANDS["/buffcheck"] = OnSlash
    SLASH_COMMANDS["/bc"] = OnSlash
end

EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_ADD_ON_LOADED, OnAddonLoaded)
