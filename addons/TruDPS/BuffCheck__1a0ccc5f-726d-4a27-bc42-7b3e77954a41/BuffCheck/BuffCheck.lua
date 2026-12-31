-- BuffCheck v2.19 (formerly QuickSkull)
-- Vigor/Resolve/Brutality/Toughness/Powerful Assault/Courage tracker, NEGATE alert, skull marker on right d-pad, and down d-pad:
-- tap = eat your chosen food (only when your food buff is about to run out), hold + right
-- stick = camera zoom. For ESO PvP ball groups.
-- The group proxy countdown (2.6) is archived: claude/archive/proxy-countdown-group-ping/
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

    eatEnabled = true,     -- "EAT NOW" alert while your food is loaded on up d-pad (in combat)
    eatFontSize = 64,
    eatPulse = true,
    eatPosX = 0,
    eatPosY = -120,

    -- Vigor / Cloak tracker panel
    trackerEnabled = true,
    trackerPvpOnly = false,
    trackerIconSize = 48,
    trackerPosX = 0,
    trackerPosY = 330,
    trackerColumns = 2,      -- tracker rows split into this many columns (1 = one tall stack)
    trackerFillDown = true,  -- true: fill each column top to bottom; false: fill across, row by row
    vigorEnabled = true,
    vigorGreenAt = 3,    -- green at or above this many vigors on you
    cloakEnabled = true,   -- Major Resolve row (key names kept so saved settings carry over)
    cloakInRangeOnly = true,  -- applies to the Resolve and Brutality rows
    brutalityEnabled = true,  -- Major Brutality row (Igneous Weapons icon)
    toughnessEnabled = true,  -- Minor Toughness row (+10% max health: Warden Maturation, War Horn)
    assaultEnabled = true,    -- Powerful Assault row (Imperial City set: +Weapon/Spell Damage)
    courageEnabled = true,    -- Minor Courage row (Blood of the Elder Dragon icon)

    -- Down d-pad: tap = eat food, hold + right stick = zoom
    downDpadProxy = true,   -- takes over down d-pad (key name kept so saved settings carry over)
    foodItemId = 0,         -- the food/drink to eat (0 = none picked)
    foodName = "",
    foodIcon = "",          -- the food's icon: its buff uses the same one
    foodRefreshMin = 5,     -- only eat when the food buff has this many minutes or less left
    foodIgnoreTime = false, -- testing: eat on every tap, however much buff time is left
}

local sv -- saved variables
local DownDpadSettingChanged, ZoomAllTheWayOut, EatFood -- down d-pad (defined near the d-pad hooks)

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
    {
        -- Not an effect alert: shown by the food code while your food is loaded on up d-pad
        id = "Eat", prefix = "eat", label = "EAT NOW",
        names = {},
        unitTag = "player",
        wantDebuff = false,
        r = 0.3, g = 1, b = 0.3, -- green
        control = "BuffCheckEat",
        menuDesc = "in combat when your food is loaded on up d-pad (press up to eat)",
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
--   Row 4: same, for Minor Toughness (+10% max health; Warden Maturation, War Horn).
--   Row 5: same, for Powerful Assault (Imperial City set: +Weapon and Spell Damage).
--   Row 6: same, for Minor Courage (shown with the Blood of the Elder Dragon icon).
--   Rows 4 and 5 use the buffs' real game icons (read from the live buffs in game). If the
--   game ever changes one, the icon of the real buff replaces it the first time it's seen.
-- One pass over the group fills every row. Polled 5x a second in combat, once a second
-- out of combat; labels are only redrawn when their number or color changes.
---------------------------------------------------------------------------
local VIGOR_NAME = "echoing vigor"
local RESOLVE_NAME = "major resolve"
local BRUTALITY_NAME = "major brutality"
local TOUGHNESS_NAME = "minor toughness"
local ASSAULT_NAME = "powerful assault"
local COURAGE_NAME = "minor courage"
-- Igneous Weapons (Dragonknight, Molten Weapons morph). Its icon comes from the game when
-- the ID really is Igneous Weapons; otherwise the fallback texture path is used.
local IGNEOUS_WEAPONS_ID = 31874
local IGNEOUS_ICON_FALLBACK = "/esoui/art/icons/ability_dragonknight_015_a.dds"
local VIGOR_ICON = "/esoui/art/icons/ability_ava_echoing_vigor.dds"
local CLOAK_ICON = "/esoui/art/icons/ability_warden_001_a.dds"
local TOUGHNESS_ICON = "/esoui/art/icons/ability_buff_minor_toughness.dds" -- Minor Toughness buff
local ASSAULT_ICON = "/esoui/art/icons/ability_healer_019.dds"             -- Powerful Assault buff
-- Blood of the Elder Dragon (Dragonknight, Dragon Blood morph; gives Minor Courage). Verified in
-- game: every ability named Blood of the Elder Dragon (32722, 32723, 259648) uses this icon.
local ELDER_DRAGON_ICON = "/esoui/art/icons/ability_dragonknight_011_a.dds"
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
local KIND_NONE, KIND_VIGOR, KIND_RESOLVE, KIND_BRUTALITY, KIND_TOUGHNESS, KIND_ASSAULT, KIND_COURAGE = 0, 1, 2, 3, 4, 5, 6
local buffKind = {}

local function KindOf(name)
    local kind = buffKind[name]
    if kind == nil then
        local lower = zo_strlower(name)
        if lower:find(VIGOR_NAME, 1, true) then kind = KIND_VIGOR
        elseif lower:find(RESOLVE_NAME, 1, true) then kind = KIND_RESOLVE
        elseif lower:find(BRUTALITY_NAME, 1, true) then kind = KIND_BRUTALITY
        elseif lower:find(TOUGHNESS_NAME, 1, true) then kind = KIND_TOUGHNESS
        elseif lower:find(ASSAULT_NAME, 1, true) then kind = KIND_ASSAULT
        elseif lower:find(COURAGE_NAME, 1, true) then kind = KIND_COURAGE
        else kind = KIND_NONE end
        buffKind[name] = kind
    end
    return kind
end

-- Icon for the Toughness / Assault rows, from the real buff on someone (saved). Only
-- matters if the game changes the icon; the built-in ones are already the real ones.
local function SetLearnedIcon(key, icon)
    if not icon or icon == "" or icon:find("icon_missing", 1, true) then return end
    if sv[key .. "Buff"] and sv[key] == icon then return end
    sv[key], sv[key .. "Buff"] = icon, true
    local tex = (key == "toughIcon") and trk.toughIcon or trk.assaultIcon
    if tex then tex:SetTexture(icon) end
end

-- One pass over a unit's buffs. Returns: vigor count, own vigor among them,
-- has Major Resolve, has Major Brutality, has Minor Toughness, has Powerful Assault,
-- has Minor Courage.
local function ScanUnit(unitTag)
    local vigors, myVigor, resolve, brutality = 0, false, false, false
    local toughness, assault, courage = false, false, false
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
            elseif kind == KIND_TOUGHNESS then
                toughness = true
                if icon ~= sv.toughIcon then SetLearnedIcon("toughIcon", icon) end
            elseif kind == KIND_ASSAULT then
                assault = true
                if icon ~= sv.assaultIcon then SetLearnedIcon("assaultIcon", icon) end
            elseif kind == KIND_COURAGE then
                courage = true
            end
        end
    end
    return vigors, myVigor, resolve, brutality, toughness, assault, courage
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
    for _, label in ipairs({ trk.vigorText, trk.cloakText, trk.brutText, trk.toughText, trk.assaultText, trk.courageText }) do
        if label then label.qsHave, label.qsTotal, label.qsColor = nil, nil, nil end
    end
end

-- One pass over the group fills all three rows.
--   possible        = live, in-range players (you included) -> who could vigor you
--   counted/have*   = live players (in range if that setting is on) -> Resolve / Brutality
local function UpdateTracker()
    if not trk.top then return end
    local inRangeOnly = sv.cloakInRangeOnly
    local needGroup = sv.cloakEnabled or sv.brutalityEnabled or sv.toughnessEnabled or sv.assaultEnabled or sv.courageEnabled

    -- You: vigors on you, and whether you have Resolve / Brutality yourself
    local vigors, myVigor, myResolve, myBrutality, myTough, myAssault, myCourage = ScanUnit("player")
    local meAlive = not IsUnitDead("player")
    local possible, counted, haveResolve, haveBrutality = 0, 0, 0, 0
    local haveTough, haveAssault, haveCourage = 0, 0, 0
    if meAlive then
        possible, counted = 1, 1
        if myResolve then haveResolve = 1 end
        if myBrutality then haveBrutality = 1 end
        if myTough then haveTough = 1 end
        if myAssault then haveAssault = 1 end
        if myCourage then haveCourage = 1 end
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
                    local _, _, resolve, brutality, tough, assault, courage = ScanUnit(tag)
                    if resolve then haveResolve = haveResolve + 1 end
                    if brutality then haveBrutality = haveBrutality + 1 end
                    if tough then haveTough = haveTough + 1 end
                    if assault then haveAssault = haveAssault + 1 end
                    if courage then haveCourage = haveCourage + 1 end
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
    if sv.toughnessEnabled then
        SetRow(trk.toughText, haveTough, counted, GroupBuffColor(haveTough, counted, myTough))
    end
    if sv.assaultEnabled then
        SetRow(trk.assaultText, haveAssault, counted, GroupBuffColor(haveAssault, counted, myAssault))
    end
    if sv.courageEnabled then
        SetRow(trk.courageText, haveCourage, counted, GroupBuffColor(haveCourage, counted, myCourage))
    end
end

local function TrackerShouldShow()
    if not sv.trackerEnabled then return false end
    if not (sv.vigorEnabled or sv.cloakEnabled or sv.brutalityEnabled or sv.toughnessEnabled or sv.assaultEnabled or sv.courageEnabled) then return false end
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
    trk.toughRow:SetHidden(not sv.toughnessEnabled)
    trk.assaultRow:SetHidden(not sv.assaultEnabled)
    trk.courageRow:SetHidden(not sv.courageEnabled)
    if sv.vigorEnabled then rows[#rows + 1] = trk.vigorRow end
    if sv.cloakEnabled then rows[#rows + 1] = trk.cloakRow end
    if sv.brutalityEnabled then rows[#rows + 1] = trk.brutRow end
    if sv.toughnessEnabled then rows[#rows + 1] = trk.toughRow end
    if sv.assaultEnabled then rows[#rows + 1] = trk.assaultRow end
    if sv.courageEnabled then rows[#rows + 1] = trk.courageRow end

    for _, pair in ipairs({ { trk.vigorIcon, trk.vigorText }, { trk.cloakIcon, trk.cloakText }, { trk.brutIcon, trk.brutText },
                            { trk.toughIcon, trk.toughText }, { trk.assaultIcon, trk.assaultText },
                            { trk.courageIcon, trk.courageText } }) do
        pair[1]:SetDimensions(size, size)
        pair[2]:SetFont(font)
        pair[2]:ClearAnchors()
        pair[2]:SetAnchor(LEFT, pair[1], RIGHT, gap, 0)
    end

    -- Columns: Down fills each column top to bottom, Across fills row by row
    local width = size * 4
    local n = zo_max(1, #rows)
    local cols = zo_max(1, zo_min(sv.trackerColumns or 1, n))
    local tall = math.ceil(n / cols)
    for i, row in ipairs(rows) do
        local col, line
        if sv.trackerFillDown then
            col, line = zo_floor((i - 1) / tall), (i - 1) % tall
        else
            col, line = (i - 1) % cols, zo_floor((i - 1) / cols)
        end
        row:ClearAnchors()
        row:SetDimensions(width, size)
        row:SetAnchor(TOPLEFT, trk.top, TOPLEFT, gap + col * (width + gap), gap + line * (size + gap))
    end
    trk.top:SetDimensions(cols * (width + gap) + gap, tall * (size + gap) + gap)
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
    trk.toughRow = container:GetNamedChild("Toughness")
    trk.toughIcon = trk.toughRow:GetNamedChild("Icon")
    trk.toughText = trk.toughRow:GetNamedChild("Text")
    trk.assaultRow = container:GetNamedChild("Assault")
    trk.assaultIcon = trk.assaultRow:GetNamedChild("Icon")
    trk.assaultText = trk.assaultRow:GetNamedChild("Text")
    trk.courageRow = container:GetNamedChild("Courage")
    trk.courageIcon = trk.courageRow:GetNamedChild("Icon")
    trk.courageText = trk.courageRow:GetNamedChild("Text")

    trk.vigorIcon:SetTexture(VIGOR_ICON)
    trk.cloakIcon:SetTexture(CLOAK_ICON)
    trk.brutIcon:SetTexture(IgneousIcon())
    -- Toughness / Assault: the real buff icons (built in), unless a live buff showed another.
    -- Forget icons that came only from 2.11's search (it could save a wrong one).
    if not sv.toughIconBuff then sv.toughIcon = nil end
    if not sv.assaultIconBuff then sv.assaultIcon = nil end
    trk.toughIcon:SetTexture(sv.toughIcon or TOUGHNESS_ICON)
    trk.assaultIcon:SetTexture(sv.assaultIcon or ASSAULT_ICON)
    -- Courage: built-in Blood of the Elder Dragon icon. Forget what the 2.14-2.17 searches saved.
    sv.courageIcon, sv.courageIconFound, sv.courageIconScanned = nil, nil, nil
    trk.courageIcon:SetTexture(ELDER_DRAGON_ICON)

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
-- Food on down d-pad tap
-- Eats the food/drink you picked, but only when your food buff has foodRefreshMin minutes
-- or less left (or you have none), so a tap never wastes food. Items are used with the
-- game's CallSecureProtected("UseItem"): addons may use items OUT of combat only (tested).
-- In combat the tap loads your food on up d-pad instead (it has to be on your quickslot
-- wheel) and shows EAT NOW; press up to eat, and up d-pad switches back to what it had.
-- Which buff is the food's: a food buff uses the same icon as the food (or its name), so
-- only a buff with your food's icon or name counts. Right after BuffCheck eats, the long
-- buff you gain is also remembered by ID. No matching buff = no food buff = it eats.
-- (Other long buffs, like event or XP buffs, are never mistaken for food.)
---------------------------------------------------------------------------
local FOOD_LONG_BUFF_S = 20 * 60  -- food and drink buffs last 30+ minutes
local FOOD_LEARN_MS = 3000        -- look for the new buff this long after eating
local FOOD_NONE = "(none)"
local foodLearnItemId, foodLearnUntil = nil, 0
local foodMenuItems = {} -- the settings dropdown's list, refilled in place (see RefreshFoodMenu)

local function IsFoodType(itemType)
    return itemType == ITEMTYPE_FOOD or itemType == ITEMTYPE_DRINK
end

local function ItemName(bag, slot)
    return zo_strformat("<<1>>", GetItemName(bag, slot))
end

local function ItemIcon(bag, slot)
    if type(GetItemInfo) ~= "function" then return "" end
    local ok, icon = pcall(GetItemInfo, bag, slot)
    return (ok and type(icon) == "string") and icon or ""
end

local function SameIcon(a, b)
    return a ~= nil and b ~= nil and a ~= "" and zo_strlower(a) == zo_strlower(b)
end

-- Foods and drinks in your backpack, one entry per kind, sorted by name
local function FoodsInBag()
    local list, seen = {}, {}
    if type(GetBagSize) ~= "function" then return list end
    for slot = 0, GetBagSize(BAG_BACKPACK) - 1 do
        if IsFoodType(GetItemType(BAG_BACKPACK, slot)) then
            local id = GetItemId(BAG_BACKPACK, slot)
            if id and id ~= 0 and not seen[id] then
                seen[id] = true
                list[#list + 1] = { name = ItemName(BAG_BACKPACK, slot), itemId = id, icon = ItemIcon(BAG_BACKPACK, slot) }
            end
        end
    end
    table.sort(list, function(a, b) return a.name < b.name end)
    return list
end

local function FindFoodSlot(itemId)
    for slot = 0, GetBagSize(BAG_BACKPACK) - 1 do
        if GetItemId(BAG_BACKPACK, slot) == itemId and IsFoodType(GetItemType(BAG_BACKPACK, slot)) then
            return slot
        end
    end
    return nil
end

-- Refill the dropdown list in place: your bag may not be loaded yet when the menu is
-- built, so it's refilled after every loading screen and whenever /bc food runs.
local function RefreshFoodMenu()
    for i = #foodMenuItems, 1, -1 do foodMenuItems[i] = nil end
    foodMenuItems[1] = { name = FOOD_NONE, data = 0 }
    local haveCurrent = false
    for _, f in ipairs(FoodsInBag()) do
        foodMenuItems[#foodMenuItems + 1] = { name = f.name, data = f.itemId, icon = f.icon }
        if f.itemId == sv.foodItemId then haveCurrent = true end
    end
    if sv.foodItemId ~= 0 and not haveCurrent then
        foodMenuItems[#foodMenuItems + 1] = { name = sv.foodName, data = sv.foodItemId }
    end
end

local EnsureFoodOnWheelLater -- set once the wheel code below exists
local function PickFood(itemId, name, icon)
    sv.foodItemId = itemId or 0
    sv.foodName = (itemId and itemId ~= 0) and name or ""
    sv.foodIcon = (itemId and itemId ~= 0) and (icon or "") or ""
    if EnsureFoodOnWheelLater and sv.foodItemId ~= 0 then EnsureFoodOnWheelLater() end
end

-- Your food's icon: from the bag if it's there (kept up to date), else the saved one
local function FoodIcon()
    if sv.foodItemId and sv.foodItemId ~= 0 then
        for slot = 0, GetBagSize(BAG_BACKPACK) - 1 do
            if GetItemId(BAG_BACKPACK, slot) == sv.foodItemId then
                local icon = ItemIcon(BAG_BACKPACK, slot)
                if icon ~= "" then sv.foodIcon = icon end
                break
            end
        end
    end
    return sv.foodIcon or ""
end

-- Your food buff: seconds left (0 = none), its name, and how it was recognized.
-- Counts only a buff with the learned ID, or your food's icon, or your food's name.
local function FindFoodBuff()
    local learned = type(sv.foodBuffIds) == "table" and sv.foodBuffIds[sv.foodItemId] or nil
    local icon = FoodIcon()
    local now = GetFrameTimeSeconds()
    for i = 1, GetNumBuffs("player") do
        local name, beginTime, endTime, _, _, buffIcon, _, effectType, _, _, abilityId = GetUnitBuffInfo("player", i)
        if effectType ~= BUFF_EFFECT_TYPE_DEBUFF and beginTime and endTime and endTime > beginTime then
            local how
            if learned and abilityId == learned then how = "learned"
            elseif SameIcon(buffIcon, icon) then how = "icon"
            elseif name and name ~= "" and name == sv.foodName then how = "name" end
            if how then
                -- remember it so the check is exact from now on
                if how ~= "learned" and abilityId and abilityId ~= 0 then
                    if type(sv.foodBuffIds) ~= "table" then sv.foodBuffIds = {} end
                    sv.foodBuffIds[sv.foodItemId] = abilityId
                end
                return zo_max(0, endTime - now), name, how
            end
        end
    end
    return 0
end

local function FoodBuffSecondsLeft()
    return (FindFoodBuff())
end

local function MinSec(seconds)
    seconds = zo_floor(seconds + 0.5)
    return string.format("%d:%02d", zo_floor(seconds / 60), seconds % 60)
end


-- Out of combat only. (Calling UseItem directly is an error: it's protected.)
local function UseBackpackItem(slot)
    if type(CallSecureProtected) ~= "function" then return false end
    local ok, result = pcall(CallSecureProtected, "UseItem", BAG_BACKPACK, slot)
    return ok and result ~= false
end

-- In combat: put your food on up d-pad (the game's own quickslot button can eat), show
-- EAT NOW, and switch up d-pad back once the food buff shows up (or after a minute).
local QS_WHEEL = HOTBAR_CATEGORY_QUICKSLOT_WHEEL
local FOOD_LOAD_TIMEOUT_MS = 60000
local FOOD_LOAD_UPDATE = ADDON_NAME .. "FoodLoad"
local foodLoaded -- { prev = quickslot up d-pad had before } while loaded

local function EatAlert() return ALERTS[2] end

local function ShowEatAlert(on)
    local alert = EatAlert()
    if not alert or not alert.slots then return end
    alert.slots.load = on and 0 or nil
    RefreshAlert(alert)
end

-- Which wheel slot has your food: ask the game first (exact), then match name / icon
local function FindFoodOnWheel()
    local bagSlot = FindFoodSlot(sv.foodItemId)
    if bagSlot and type(FindActionSlotMatchingItem) == "function" then
        local ok, s = pcall(FindActionSlotMatchingItem, BAG_BACKPACK, bagSlot, QS_WHEEL)
        if ok and type(s) == "number" and s > 0 then return s end
    end
    local icon = FoodIcon()
    for s = 1, ACTION_BAR_UTILITY_BAR_SIZE or 8 do
        local okN, name = pcall(GetSlotName, s, QS_WHEEL)
        local okT, tex = pcall(GetSlotTexture, s, QS_WHEEL)
        if (okN and type(name) == "string" and name ~= "" and zo_strformat("<<1>>", name) == sv.foodName)
            or (okT and SameIcon(tex, icon)) then
            return s
        end
    end
    return nil
end

-- Put your food on a free wheel slot (the same calls the inventory's "Assign to
-- quickslot" uses). Protected like eating: expected to work out of combat only.
-- Returns the wheel slot, or nil plus why.
local slotWhenCombatEnds = false
local function PutFoodOnWheel()
    if not sv.foodItemId or sv.foodItemId == 0 then return nil, "no food picked" end
    local onWheel = FindFoodOnWheel()
    if onWheel then return onWheel end
    local bagSlot = FindFoodSlot(sv.foodItemId)
    if not bagSlot then return nil, "no " .. sv.foodName .. " in your bag" end
    if type(GetFirstFreeValidSlotForItem) ~= "function" then return nil, "the game has no free-slot lookup" end
    local okF, free = pcall(GetFirstFreeValidSlotForItem, BAG_BACKPACK, bagSlot, QS_WHEEL)
    if not okF or type(free) ~= "number" then return nil, "your quickslot wheel is full" end
    local done = false
    if type(CallSecureProtected) == "function" then
        local ok, result = pcall(CallSecureProtected, "SelectSlotItem", BAG_BACKPACK, bagSlot, free, QS_WHEEL)
        done = ok and result ~= false
    end
    if not done and not IsUnitInCombat("player") then
        done = pcall(SelectSlotItem, BAG_BACKPACK, bagSlot, free, QS_WHEEL)
    end
    if done then
        -- the server applies it a moment later; trust the slot we asked for
        return free
    end
    return nil, IsUnitInCombat("player") and "the game won't change the wheel in combat" or "the game refused"
end

-- Out of combat: make sure your food is on the wheel, so a tap in combat can load it
local function EnsureFoodOnWheel(quiet)
    if not sv.foodItemId or sv.foodItemId == 0 or IsUnitInCombat("player") then return end
    if FindFoodOnWheel() then slotWhenCombatEnds = false return end
    local s, why = PutFoodOnWheel()
    slotWhenCombatEnds = false
    if s then
        Print(sv.foodName .. " put on your quickslot wheel (slot " .. s .. ")")
    elseif not quiet then
        Print("couldn't put " .. sv.foodName .. " on your quickslot wheel: " .. tostring(why))
    end
end

local function SetUpDpadSlot(s)
    pcall(SetCurrentQuickslot, s)
    local ok, cur = pcall(GetCurrentQuickslot)
    return ok and cur == s
end

local function UnloadFood()
    if not foodLoaded then return end
    EVENT_MANAGER:UnregisterForUpdate(FOOD_LOAD_UPDATE)
    if foodLoaded.prev then SetUpDpadSlot(foodLoaded.prev) end
    foodLoaded = nil
    ShowEatAlert(false)
end

local function LoadFoodOnUpDpad()
    if foodLoaded then
        Print(sv.foodName .. " is already on up d-pad - press up to eat")
        return
    end
    local s = FindFoodOnWheel()
    if not s then
        local why
        s, why = PutFoodOnWheel() -- may be refused in combat
        if not s then
            slotWhenCombatEnds = true
            Print(sv.foodName .. " isn't on your quickslot wheel and " .. tostring(why) ..
                " - BuffCheck puts it there when combat ends")
            return
        end
    end
    local okc, cur = pcall(GetCurrentQuickslot)
    if not SetUpDpadSlot(s) then
        Print("in combat - the game wouldn't switch up d-pad to " .. sv.foodName)
        return
    end
    foodLoaded = { prev = (okc and cur and cur ~= s) and cur or nil }
    ShowEatAlert(true)
    Print(sv.foodName .. " on up d-pad - press up to eat")
    EVENT_MANAGER:RegisterForUpdate(FOOD_LOAD_UPDATE, FOOD_LOAD_TIMEOUT_MS, UnloadFood)
end

-- Right after eating: remember which buff the food gave
local function OnFoodEffect(_, changeType, _, effectName, _, beginTime, endTime, _, iconName, _, effectType, _, _, _, _, abilityId)
    if changeType ~= EFFECT_RESULT_GAINED and changeType ~= EFFECT_RESULT_UPDATED then return end
    -- Ate from up d-pad: switch it back
    if foodLoaded and effectType ~= BUFF_EFFECT_TYPE_DEBUFF and beginTime and endTime
        and endTime - beginTime >= FOOD_LONG_BUFF_S
        and (SameIcon(iconName, sv.foodIcon) or (effectName ~= "" and effectName == sv.foodName)
             or (type(sv.foodBuffIds) == "table" and abilityId == sv.foodBuffIds[sv.foodItemId])) then
        UnloadFood()
    end
    if not foodLearnItemId or GetGameTimeMilliseconds() > foodLearnUntil then return end
    if effectType == BUFF_EFFECT_TYPE_DEBUFF or not beginTime or not endTime then return end
    if endTime - beginTime < FOOD_LONG_BUFF_S or not abilityId or abilityId == 0 then return end
    -- only the food's own buff (same icon or name), never another long buff refreshing
    local icon = sv.foodIcon or ""
    if icon ~= "" and not SameIcon(iconName, icon) and effectName ~= sv.foodName then return end
    if type(sv.foodBuffIds) ~= "table" then sv.foodBuffIds = {} end
    sv.foodBuffIds[foodLearnItemId] = abilityId
    foodLearnItemId, foodLearnUntil = nil, 0
end

EatFood = function()
    if not sv.foodItemId or sv.foodItemId == 0 then
        Print("no food picked - Settings > Add-Ons > Buff Check > Food, or /bc food")
        return
    end
    local left = FoodBuffSecondsLeft()
    local limit = sv.foodRefreshMin * 60
    if left > limit and not sv.foodIgnoreTime then
        Print(string.format("food buff has %s left - eats at %d:00 or less", MinSec(left), sv.foodRefreshMin))
        return
    end
    local slot = FindFoodSlot(sv.foodItemId)
    if not slot then
        Print("no " .. sv.foodName .. " left in your bag")
        return
    end
    if IsUnitInCombat("player") then
        LoadFoodOnUpDpad()
        return
    end
    foodLearnItemId, foodLearnUntil = sv.foodItemId, GetGameTimeMilliseconds() + FOOD_LEARN_MS
    if UseBackpackItem(slot) then
        Print("eating " .. sv.foodName)
        EnsureFoodOnWheelLater() -- eating the last of a stack can empty its wheel slot
    else
        foodLearnItemId = nil
        LoadFoodOnUpDpad() -- the game refused: let up d-pad do it
    end
end

-- /bc food: list your foods; /bc food 3: pick number 3
local function FoodSlash(rest)
    RefreshFoodMenu()
    local foods = FoodsInBag()
    local n = tonumber(rest)
    if n then
        local f = foods[n]
        if not f then Print("no food number " .. n .. " - type /bc food to see the list") return end
        PickFood(f.itemId, f.name, f.icon)
        Print("food picked: " .. f.name)
        return
    end
    Print("food picked: " .. (sv.foodItemId ~= 0 and sv.foodName or "none") ..
        ". Eats when your food buff has " .. sv.foodRefreshMin .. ":00 or less left.")
    if #foods == 0 then Print("no food or drink in your bag") return end
    for i, f in ipairs(foods) do d(string.format("  %d. %s", i, f.name)) end
    Print("pick one with /bc food <number>")
end

-- /bc foodcheck: what BuffCheck thinks your food buff is
local function FoodCheck()
    if not sv.foodItemId or sv.foodItemId == 0 then Print("no food picked") return end
    local left, name, how = FindFoodBuff()
    if left > 0 then
        Print(string.format("food buff: %s, %s left (found by %s). Eats at %d:00 or less.", tostring(name), MinSec(left), how, sv.foodRefreshMin))
    else
        Print("no " .. sv.foodName .. " buff on you - a tap would eat")
    end
end

-- /bc wheel: what BuffCheck sees on your quickslot wheel
local function WheelSlash()
    local found = FindFoodOnWheel()
    local okc, cur = pcall(GetCurrentQuickslot)
    Print("food: " .. (sv.foodItemId ~= 0 and sv.foodName or "none") .. " - on wheel slot: " .. tostring(found or "not found"))
    for s = 1, ACTION_BAR_UTILITY_BAR_SIZE or 8 do
        local okN, name = pcall(GetSlotName, s, QS_WHEEL)
        name = (okN and type(name) == "string" and name ~= "") and zo_strformat("<<1>>", name) or "(empty)"
        d(string.format("  %d. %s%s%s", s, name, (okc and cur == s) and "  <- up d-pad" or "", s == found and "  <- your food" or ""))
    end
end

local function SetupFood()
    EnsureFoodOnWheelLater = function()
        -- a moment later: lets the bag update after eating, and skips menus
        EVENT_MANAGER:UnregisterForUpdate(ADDON_NAME .. "FoodWheel")
        EVENT_MANAGER:RegisterForUpdate(ADDON_NAME .. "FoodWheel", 1000, function()
            EVENT_MANAGER:UnregisterForUpdate(ADDON_NAME .. "FoodWheel")
            EnsureFoodOnWheel(false)
        end)
    end
    EVENT_MANAGER:RegisterForEvent(ADDON_NAME .. "FoodCombat", EVENT_PLAYER_COMBAT_STATE, function(_, inCombat)
        if not inCombat and slotWhenCombatEnds then EnsureFoodOnWheelLater() end
    end)
    EVENT_MANAGER:RegisterForEvent(ADDON_NAME .. "Food", EVENT_EFFECT_CHANGED, OnFoodEffect)
    EVENT_MANAGER:AddFilterForEvent(ADDON_NAME .. "Food", EVENT_EFFECT_CHANGED, REGISTER_FILTER_UNIT_TAG, "player")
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
    options[#options + 1] = section("Buff Tracker")
    options[#options + 1] = checkbox("Show Tracker", "Panel near the bottom: Echoing Vigors on you, and group members with Major Resolve, Major Brutality, Minor Toughness, Powerful Assault and Minor Courage", "trackerEnabled", relayoutTracker)
    options[#options + 1] = checkbox("Only In PvP", "Only show the tracker in Cyrodiil, Imperial City and battlegrounds", "trackerPvpOnly", relayoutTracker)
    options[#options + 1] = slider("Icon Size", "Size of the icons (text scales with it)", "trackerIconSize", 24, 96, 4, relayoutTracker)
    options[#options + 1] = slider("Tracker X", "Move the Vigor/Resolve panel left (-) or right (+)", "trackerPosX", -1920, 1920, 10, relayoutTracker)
    options[#options + 1] = slider("Tracker Y", "Move the Vigor/Resolve panel up (-) or down (+)", "trackerPosY", -1080, 1080, 10, relayoutTracker)
    options[#options + 1] = slider("Columns", "Split the tracker rows into this many columns. 1 = one tall stack, 6 = one line across.", "trackerColumns", 1, 6, 1, relayoutTracker)
    options[#options + 1] = {
        type = LHAS.ST_DROPDOWN, label = "Fill Order",
        tooltip = "Down: fill the left column top to bottom, then the next. Across: fill left to right, row by row.",
        items = { { name = "Down", data = true }, { name = "Across", data = false } },
        default = "Down",
        getFunction = function() return sv.trackerFillDown and "Down" or "Across" end,
        setFunction = function(_, name, item)
            if item and item.data ~= nil then sv.trackerFillDown = item.data else sv.trackerFillDown = (name ~= "Across") end
            StartPreview()
            relayoutTracker()
        end,
    }
    options[#options + 1] = checkbox("Show Echoing Vigor Row", "How many Echoing Vigor heals are on you right now", "vigorEnabled", relayoutTracker)
    options[#options + 1] = slider("Vigor: Green At Or Above", "Green at or above this many vigors on you. Below it: orange if your own vigor is up, red if it isn't.", "vigorGreenAt", 1, 12, 1, recolor)
    options[#options + 1] = note("Vigor shows vigors on you / live, in-range players who could vigor you (you included). Green never needs more than that number.")
    options[#options + 1] = checkbox("Show Resolve Row", "Group members with Major Resolve / members counted (dead and offline players are not counted)", "cloakEnabled", relayoutTracker)
    options[#options + 1] = checkbox("Show Brutality Row", "Group members with Major Brutality / members counted (Igneous Weapons icon)", "brutalityEnabled", relayoutTracker)
    options[#options + 1] = checkbox("Show Minor Toughness Row", "Group members with Minor Toughness (+10% max health, e.g. Warden Maturation, War Horn) / members counted", "toughnessEnabled", relayoutTracker)
    options[#options + 1] = checkbox("Show Powerful Assault Row", "Group members with Powerful Assault (Imperial City set: +Weapon and Spell Damage) / members counted", "assaultEnabled", relayoutTracker)
    options[#options + 1] = checkbox("Show Minor Courage Row", "Group members with Minor Courage (+Weapon and Spell Damage, e.g. Blood of the Elder Dragon, Olorime) / members counted", "courageEnabled", relayoutTracker)
    options[#options + 1] = checkbox("Only Count Players In Range", "Group rows (Resolve, Brutality, Toughness, Assault, Courage): skip groupmates out of support range (the game can't show their buffs reliably)", "cloakInRangeOnly", recolor)
    options[#options + 1] = note("Group rows: green when everyone counted has it, orange when you have it but someone doesn't, red when you don't. Dead and out-of-range players aren't counted.")

    RefreshFoodMenu()

    options[#options + 1] = section("Down D-Pad: Food & Zoom")
    options[#options + 1] = checkbox("Down D-Pad: Tap = Eat Food, Hold = Zoom",
        "Tap down d-pad: eat the food picked below, but only when your food buff has the minutes below or less left (or you have none). Hold down d-pad and move the right stick up/down to zoom in/out (the camera doesn't turn while you hold). The tap no longer switches first/third person. Turning this off needs /reloadui to give down d-pad back to the game.",
        "downDpadProxy", function() DownDpadSettingChanged() end)
    options[#options + 1] = {
        type = LHAS.ST_DROPDOWN, label = "Food To Eat",
        tooltip = "Foods and drinks in your bag. The list refreshes after every loading screen and when you type /bc food.",
        items = foodMenuItems,
        default = FOOD_NONE,
        getFunction = function() return (sv.foodItemId ~= 0 and sv.foodName ~= "") and sv.foodName or FOOD_NONE end,
        setFunction = function(_, name, item) PickFood(item and item.data or 0, name, item and item.icon) end,
    }
    options[#options + 1] = {
        type = LHAS.ST_SLIDER, label = "Eat When Buff Has Less Than (Minutes)",
        tooltip = "A tap only eats when your food buff has this many minutes or less left, or you have no food buff",
        min = 1, max = 60, step = 1, format = "%d", default = defaults.foodRefreshMin,
        getFunction = function() return sv.foodRefreshMin end,
        setFunction = function(v) sv.foodRefreshMin = v end,
    }
    options[#options + 1] = checkbox("Ignore Buff Time (Testing)", "Eat on every tap no matter how much food buff time is left. For testing - this uses up food.", "foodIgnoreTime")
    options[#options + 1] = note("Out of combat a tap eats right away. In combat addons can't eat, so a tap puts your food on up d-pad and shows EAT NOW: press up to eat, and up d-pad switches back after. BuffCheck puts your food on a free wheel slot by itself out of combat (if the wheel is full, make room). Chat: /bc food, /bc eat, /bc foodcheck, /bc wheel.")
    options[#options + 1] = button("Zoom Camera All The Way Out", "Zooms your camera out as far as it goes. Runs once you're back on the HUD.", "Zoom Out", ZoomAllTheWayOut)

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
-- Down d-pad: TAP = eat food, HOLD + right stick = camera zoom
-- Down d-pad's key binding calls the game's camera-zoom functions by name (press, then
-- release). Putting our own functions under those names makes the button run ours
-- (tested in game). The game's own zoom is private (can't be called or put back), so:
--   tap  (let go within 0.25 s): eats your food if its buff is running out (on release)
--   hold: right stick up = zoom in, down = zoom out, using the one-step zoom that addons
--         may call. While you hold, your controller camera turning speed is set to 0 so
--         the stick only zooms (tested: no spinning); your own values are saved first and
--         put back when you let go, after loading screens and on every load.
-- The first/third person switch on tap is gone. Only /reloadui with the setting off
-- gives down d-pad back to the game. Never READ those names: reading a private function
-- is an error.
---------------------------------------------------------------------------
local DOWN_HOLD_MS = 250
local DOWN_POLL = ADDON_NAME .. "DownDpad"
local STICK_DEAD = 0.25
local downDpadInstalled = false
local downAt, downHolding, nextZoomAt

-- Controller camera turning speed (set to 0 while holding)
local CAM_SPEED = { GAMEPAD_SETTING_CAMERA_SENSITIVITY_X, GAMEPAD_SETTING_CAMERA_SENSITIVITY_Y }
-- PS5 / Xbox: SetSetting is private for addons (tested: UI error), so the camera speed is
-- never touched there. The stick zooms and also turns the camera a little while you hold.
local CAN_FREEZE_CAMERA = not IS_CONSOLE

local function ApplyCameraSettings()
    pcall(function() ApplySettings() end)
end

local function FreezeCameraTurning()
    if not CAN_FREEZE_CAMERA then return end
    if sv.camRestore then return end -- already frozen
    local restore = {}
    for _, id in ipairs(CAM_SPEED) do
        local ok, v = pcall(GetSetting, SETTING_TYPE_GAMEPAD, id)
        if not ok or v == nil or v == "" then return end -- can't read your value: don't touch it
        restore[#restore + 1] = { id, v }
    end
    sv.camRestore = restore -- saved before changing, so a crash can't leave it at 0
    for _, id in ipairs(CAM_SPEED) do pcall(SetSetting, SETTING_TYPE_GAMEPAD, id, "0") end
    ApplyCameraSettings()
end

local function RestoreCameraTurning()
    if not sv or type(sv.camRestore) ~= "table" then return end
    if not CAN_FREEZE_CAMERA then sv.camRestore = nil return end -- never set on console
    for _, e in ipairs(sv.camRestore) do pcall(SetSetting, SETTING_TYPE_GAMEPAD, e[1], e[2]) end
    sv.camRestore = nil
    ApplyCameraSettings()
end

local function RightStickY()
    local ok, y = pcall(function() return GetGamepadRightStickY(GAMEPAD_INCLUDE_DEADZONE) end)
    return (ok and type(y) == "number") and y or 0
end

local function DownDpadPoll()
    if not downAt then return end
    local now = GetGameTimeMilliseconds()
    if not downHolding then
        if now - downAt < DOWN_HOLD_MS then return end
        downHolding, nextZoomAt = true, now
        FreezeCameraTurning()
    end
    local y = RightStickY()
    local push = math.abs(y)
    if push < STICK_DEAD or now < nextZoomAt then return end
    -- full push: a step every 40 ms; light push: every ~200 ms
    nextZoomAt = now + zo_floor(40 + (1 - push) * 160)
    if y > 0 then pcall(function() CameraZoomIn() end) else pcall(function() CameraZoomOut() end) end
end

local function OnDownDpadPress()
    downAt, downHolding = GetGameTimeMilliseconds(), false
    EVENT_MANAGER:RegisterForUpdate(DOWN_POLL, 0, DownDpadPoll)
end

-- End a press without acting on it (loading screens can swallow the release)
local function CancelDownDpad()
    EVENT_MANAGER:UnregisterForUpdate(DOWN_POLL)
    downAt, downHolding = nil, false
    RestoreCameraTurning()
end

local function OnDownDpadRelease()
    EVENT_MANAGER:UnregisterForUpdate(DOWN_POLL)
    local wasTap = downAt and not downHolding
    downAt, downHolding = nil, false
    RestoreCameraTurning()
    if wasTap then EatFood() end
end

local function InstallDownDpad()
    if downDpadInstalled or not sv.downDpadProxy then return end
    local ok, err = pcall(function()
        GameCameraGamepadZoomDown = OnDownDpadPress
        GameCameraGamepadZoomUp = OnDownDpadRelease
    end)
    downDpadInstalled = ok
    if not ok then Print("couldn't take over down d-pad: " .. tostring(err)) end
end

DownDpadSettingChanged = function()
    if sv.downDpadProxy then
        InstallDownDpad()
    elseif downDpadInstalled then
        Print("down d-pad goes back to the game's camera after /reloadui")
    end
end

-- Zoom the camera all the way out, one step per frame (the one-step zoom works from addons)
local ZOOM_OUT_UPDATE = ADDON_NAME .. "ZoomOut"
local ZOOM_OUT_STEPS = 50
ZoomAllTheWayOut = function()
    RunOnHud(function()
        local n = 0
        EVENT_MANAGER:UnregisterForUpdate(ZOOM_OUT_UPDATE)
        EVENT_MANAGER:RegisterForUpdate(ZOOM_OUT_UPDATE, 20, function()
            n = n + 1
            pcall(function() CameraZoomOut() end)
            if n >= ZOOM_OUT_STEPS then EVENT_MANAGER:UnregisterForUpdate(ZOOM_OUT_UPDATE) end
        end)
    end)
end

---------------------------------------------------------------------------
-- Slash commands
---------------------------------------------------------------------------
local function PrintStatus()
    d("|c00CCFF=== BuffCheck 2.19 ===|r")
    d("Skull on right d-pad: " .. (sv.skullOnDpad and ("|c44FF44on|r" .. (sv.pvpOnly and " (PvP only)" or "")) or "off"))
    d("/bc skull - skull your target (nothing targeted: clear it)   /bc unlock - move frames")
    d("/bc negtest - preview NEGATE   /bc food - pick your food   /bc eat - eat it now (same as tapping down d-pad)   /bc foodcheck - show your food buff   /bc wheel - show your quickslot wheel   /bc zoomout - camera all the way out   /bc log - log effects to chat")
end

local function OnSlash(arg)
    arg = zo_strlower(zo_strtrim(arg or ""))
    if arg == "skull" then
        local ok, why = ToggleSkullOnTarget()
        if not ok then Print(why) end
    elseif arg == "food" or arg:sub(1, 5) == "food " then
        FoodSlash(zo_strtrim(arg:sub(5)))
    elseif arg == "wheel" then
        WheelSlash()
    elseif arg == "foodcheck" then
        FoodCheck()
    elseif arg == "eat" then
        EatFood()
    elseif arg == "zoomout" then
        ZoomAllTheWayOut()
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
    RestoreCameraTurning() -- a hold got cut off last session: put your camera speed back

    for _, scene in ipairs(HudScenes()) do
        scene:RegisterCallback("StateChange", OnHudStateChange)
    end

    SetupAlerts()
    SetupTracker()
    SetupFood()
    ApplyLock()
    CreateSettingsMenu()
    HookQuestCycle()
    InstallDownDpad()

    EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_PLAYER_ACTIVATED, function()
        RescanAlerts()
        RefreshTracker() -- PvP-only setting depends on the zone
        RefreshFoodMenu()
        EnsureFoodOnWheel(true)
        -- A loading screen mid-hold can swallow the release: end the hold
        CancelDownDpad()
    end)

    SLASH_COMMANDS["/buffcheck"] = OnSlash
    SLASH_COMMANDS["/bc"] = OnSlash
end

EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_ADD_ON_LOADED, OnAddonLoaded)
