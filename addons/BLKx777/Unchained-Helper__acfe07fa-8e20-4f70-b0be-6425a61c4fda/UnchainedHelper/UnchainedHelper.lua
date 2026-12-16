UnchainedHelper = UnchainedHelper or { }
local UnchainedHelper = UnchainedHelper

UnchainedHelper.name		= "UnchainedHelper"
UnchainedHelper.version = "1.0.32"
UnchainedHelper.varVersion 	= "9"

UnchainedHelper.defaults	= {
	["enabled"] = true,
    ["previewOnEntry"] = false,
    ["blockBlackroseSigils"] = false,
    ["sigilBlockNotice"] = true,
    ["showProgressCallouts"] = true,
    ["showDeathCauseChat"] = true,
    ["leaderDeathEjectReset"] = false,
    ["showBRPSplitTracker"] = false, -- legacy mirror of brpSplitMode
    ["brpSplitMode"] = "off", -- off / lite / detailed
    ["brpSplitModeInitialized"] = false,
    ["brpSplitScale"] = 100,
    ["brpSplitOffsetX"] = 1540,
    ["brpSplitOffsetY"] = 610,
    ["brpBestSplits"] = {},
    ["brpAverageCheckpoints"] = {}, -- cumulative checkpoint average + sample count
    ["showBRPMechanicTracker"] = false,
    ["brpMechanicScale"] = 100,
    ["brpMechanicOffsetX"] = 1510,
    ["brpMechanicOffsetY"] = 300,
    ["brpMechanicIntervals"] = {}, -- legacy cadence store; retained for migration
    ["brpMechanicProfiles"] = {}, -- persistent self-learning profiles
    ["showSpawnCallout"] = true,
    ["spawnCalloutDuration"] = 4,
    ["spawnCalloutScale"] = 100,
    ["spawnCalloutOffsetX"] = 0,
    ["spawnCalloutOffsetY"] = -150,
    ["showTotemAlert"] = true,
    ["totemAlertDuration"] = 3,
    ["totemAlertScale"] = 100,
    ["totemAlertOffsetX"] = 0,
    ["totemAlertOffsetY"] = -260,
    ["totemAbilityId"] = 0,
    ["showTotemSmartTimer"] = true,
    ["totemTimerScale"] = 100,
    ["totemTimerOffsetX"] = 0,
    ["totemTimerOffsetY"] = -215,
    ["totemPersistentInterval"] = 0,
	["showRaisedMarkers"] = true,
    ["showCardinalMarkers"] = false,
	["markerSize"] = 175,
	["markerHeight"] = 280,
	["showMarkerLegend"] = false,
	["legendOnlyActive"] = true,
	["legendHideWhenNoMarkers"] = true,
	["legendScale"] = 80,
	["legendOffsetX"] = 1640,
	["legendOffsetY"] = 460,
	["legendBackgroundAlpha"] = 72,
	["showPriorityMarkers"] = true,
    ["groupBuffOutlines"] = false,
    ["groupBuffStandard"] = true,
    ["groupBuffOlorime"] = true,
    ["groupBuffSpaulder"] = true,
    ["groupBuffOlorimeRadius"] = 4,
    ["groupBuffStandardRadius"] = 6.5,
    ["groupBuffStandardDepth"] = false,
    ["groupBuffDiagnostics"] = false,
    ["groupBuffOutlineOpacity"] = 100,
    ["nativeBossMarkers"] = true,
    ["bossSpawnMarkers"] = true,
    ["markerIds"] = {},
    ["preserveManualMarkers"] = true,
	["showInterruptMarkers"] = true,
	["showDangerMarkers"] = true,
	["wavesInChat"]	= false,
	["hintsInChatArena1"] = false,
	["hintsInChatArena2"] = false,
	["hintsInChatArena3"] = false,
	["hintsInChatArena4"] = false,
	["hintsInChatArena5"] = false,
	["tankHints"] = false,
	["healerHints"] = false,
	["dpsHints"] = false,
	["tankPosition"] = true,
	["dpsPosition"] = true,
	["nonchainAddsPosition"] = true,
	["chainAddsPosition"] = true,
	["miniPosition"] = true,
	["bossPosition"] = true,
	["removeMarkerSeconds"] = 8,
	["nextMarkerSeconds"] = 15,
    ["wardenPortals"] = false,
    ["spawnNumbers"] = false,

    ["bossColor"] = "red",
    ["nochainColor"] = "green",
    ["chainColor"] = "blue",
    ["wardenPortalColor"] = "white",
    ["highDps332"] = true,
}



UnchainedHelper.inCombat = false


UnchainedHelper.eraseIconTime = 0
UnchainedHelper.icon1 = nil
UnchainedHelper.icon2 = nil
UnchainedHelper.icon3 = nil
UnchainedHelper.icon4 = nil
UnchainedHelper.icon5 = nil
UnchainedHelper.icon6 = nil
UnchainedHelper.icon7 = nil
UnchainedHelper.icon8 = nil
UnchainedHelper.icon9 = nil
UnchainedHelper.icon10 = nil
UnchainedHelper.activeIcons = {}
UnchainedHelper.activeMarkerRequests = {}
UnchainedHelper.replayingMarkers = false

UnchainedHelper.currentRound = 0
UnchainedHelper.currentWave = 0

UnchainedHelper.lastPortalSpawn = 0
UnchainedHelper.lastTotemAlert = 0
UnchainedHelper.totemAlertHideAt = 0
UnchainedHelper.totemFirstSpawnAt = 0
UnchainedHelper.totemLastSpawnAt = 0
UnchainedHelper.totemLearnedInterval = 0
UnchainedHelper.totemNextPredictedAt = 0
UnchainedHelper.totemSpawnCount = 0
UnchainedHelper.totemLastTimerText = nil
UnchainedHelper.cardinalMarkers = {}
UnchainedHelper.cardinalStage = 0

UnchainedHelper.brpRunSplits = {}
UnchainedHelper.brpNextSplitStep = 1
UnchainedHelper.brpLastSplitText = ""
UnchainedHelper.brpTrialState = 0
UnchainedHelper.brpRunAverageDelta = {}

UnchainedHelper.brpMechanicState = {}
UnchainedHelper.brpMechanicStage = 0
UnchainedHelper.totemIntervalSamples = {}
UnchainedHelper.uiPreviewMode = false


UnchainedHelper.drawNextFightIconTime = 0
UnchainedHelper.nextStage = 0
UnchainedHelper.nextRound = 0
UnchainedHelper.nextWave = 0



local UH_LEGEND_ORDER = { "bossSpawn", "priority", "interrupt", "tank", "group", "danger" }
local UH_LEGEND_INFO = {
    bossSpawn = { texture = "UnchainedHelper/icons/boss_spawn.dds", label = "Boss Spawn" },
    priority = { texture = "UnchainedHelper/icons/raised_priority.dds", label = "Priority Kill" },
    interrupt = { texture = "UnchainedHelper/icons/raised_interrupt.dds", label = "Interrupt" },
    tank = { texture = "UnchainedHelper/icons/raised_tank.dds", label = "Tank Position" },
    group = { texture = "UnchainedHelper/icons/raised_group.dds", label = "Stack Point" },
    danger = { texture = "UnchainedHelper/icons/raised_danger.dds", label = "Dangerous Add" },
}

function UnchainedHelper.GetLegendCategory(markerType, portal)
    if markerType == "group" then
        return "group"
    elseif markerType == "tank" then
        return "tank"
    elseif markerType == "chain" or portal == true then
        return "interrupt"
    elseif markerType == "boss" and UnchainedHelper.savedVars.bossSpawnMarkers then
        return "bossSpawn"
    elseif markerType == "boss" or markerType == "elite" then
        return "priority"
    elseif markerType == "nochain" then
        return "danger"
    end
    return nil
end

function UnchainedHelper.UpdateLegendPosition()
    if not UnchainedHelperLegend or not UnchainedHelper.savedVars then return end
    local x = UnchainedHelper.savedVars.legendOffsetX or 1640
    local y = UnchainedHelper.savedVars.legendOffsetY or 460
    UnchainedHelperLegend:ClearAnchors()
    UnchainedHelperLegend:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, x, y)
    local scale = (UnchainedHelper.savedVars.legendScale or 80) / 100
    UnchainedHelperLegend:SetScale(scale)
    if UnchainedHelperLegendBg and UnchainedHelperLegendBg.SetCenterColor then
        local a = math.max(0, math.min(100, UnchainedHelper.savedVars.legendBackgroundAlpha or 72)) / 100
        UnchainedHelperLegendBg:SetCenterColor(0, 0, 0, a * 0.72)
        UnchainedHelperLegendBg:SetEdgeColor(0.79, 0.64, 0.29, math.min(1, a + 0.12))
    end
end

function UnchainedHelper.HideLegend()
    if UnchainedHelper.uiPreviewMode then return end
    if not UnchainedHelperLegend then return end
    for i = 1, #UH_LEGEND_ORDER do
        local row = _G["UnchainedHelperLegendRow" .. tostring(i)]
        if row then row:SetHidden(true) end
    end
    UnchainedHelperLegend:SetHidden(true)
end

function UnchainedHelper.RefreshLegend()
    if UnchainedHelper.uiPreviewMode then
        if UnchainedHelper.ShowUIPreviewLegend then UnchainedHelper.ShowUIPreviewLegend() end
        return
    end
    if not UnchainedHelperLegend or not UnchainedHelper.savedVars then return end

    if not UnchainedHelper.savedVars.showMarkerLegend then
        UnchainedHelper.HideLegend()
        return
    end

    if not UnchainedHelper.IsInBlackrose or not UnchainedHelper.IsInBlackrose() then
        UnchainedHelper.HideLegend()
        return
    end

    local activeTypes = {}
    local activeCount = 0
    for _, icon in ipairs(UnchainedHelper.activeIcons or {}) do
        if icon and icon.legendType and icon.control and not icon.control:IsHidden() then
            activeTypes[icon.legendType] = true
            activeCount = activeCount + 1
        end
    end

    if activeCount == 0 then
        UnchainedHelper.HideLegend()
        return
    end

    local showOnlyActive = UnchainedHelper.savedVars.legendOnlyActive ~= false
    local rowIndex = 0

    for i = 1, #UH_LEGEND_ORDER do
        local row = _G["UnchainedHelperLegendRow" .. tostring(i)]
        if row then row:SetHidden(true) end
    end

    for _, key in ipairs(UH_LEGEND_ORDER) do
        local include = not showOnlyActive or activeTypes[key]
        if include then
            rowIndex = rowIndex + 1
            local info = UH_LEGEND_INFO[key]
            local row = _G["UnchainedHelperLegendRow" .. tostring(rowIndex)]
            if row and info then
                row:ClearAnchors()
                row:SetAnchor(TOPLEFT, UnchainedHelperLegend, TOPLEFT, 12, 36 + ((rowIndex - 1) * 26))
                row:SetDimensions(210, 24)

                local icon = _G[row:GetName() .. "Icon"]
                if icon then
                    icon:ClearAnchors()
                    icon:SetAnchor(LEFT, row, LEFT, 0, 0)
                    icon:SetDimensions(20, 20)
                    icon:SetTexture(info.texture)
                    icon:SetHidden(false)
                end

                local label = _G[row:GetName() .. "Label"]
                if label then
                    label:ClearAnchors()
                    label:SetAnchor(LEFT, row, LEFT, 28, 0)
                    label:SetDimensions(178, 24)
                    label:SetText(info.label)
                    if label.SetMaxLineCount then label:SetMaxLineCount(1) end
                    if label.SetWrapMode and TEXT_WRAP_MODE_ELLIPSIS then label:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS) end
                end
                row:SetHidden(false)
            end
        end
    end

    if rowIndex == 0 and UnchainedHelper.savedVars.legendHideWhenNoMarkers ~= false then
        UnchainedHelper.HideLegend()
        return
    end

    if UnchainedHelperLegendTitle then
        UnchainedHelperLegendTitle:SetText("Marker Key")
    end

    local h = 46 + (rowIndex > 0 and rowIndex or 1) * 26
    UnchainedHelperLegend:SetDimensions(232, h)
    UnchainedHelper.UpdateLegendPosition()
    UnchainedHelperLegend:SetHidden(false)
end


-- Blackrose sigil protection.
-- This deliberately targets Blackrose arena sigils only. It does not blanket-disable player synergies.
UnchainedHelper.sigilNames = {
    ["sigil"] = true,
    ["sigil of power"] = true,
    ["sigil of defense"] = true,
    ["sigil of healing"] = true,
    ["sigil of haste"] = true,
}

function UnchainedHelper.IsInBlackrose()
    return GetZoneId and GetUnitZoneIndex and GetZoneId(GetUnitZoneIndex("player")) == 1082
end

local function UH_Lower(value)
    if value == nil then return "" end
    return zo_strlower and zo_strlower(tostring(value)) or string.lower(tostring(value))
end

function UnchainedHelper.GetCurrentSynergyText()
    local texts = {}

    local function collectValues(...)
        local values = { ... }
        for _, value in ipairs(values) do
            if type(value) == "string" and value ~= "" then
                table.insert(texts, value)
            end
        end
    end

    local currentInfo = UnchainedHelper.originalGetCurrentSynergyInfo or GetCurrentSynergyInfo
    if type(currentInfo) == "function" then
        local ok, hasSynergy, synergyName, iconFilename, prompt = pcall(currentInfo)
        if ok and hasSynergy then
            collectValues(synergyName, prompt, iconFilename)
        end
    end

    local function collectFrom(fn)
        if type(fn) ~= "function" then return end
        local ok, a, b, c, d, e, f, g, h = pcall(fn)
        if not ok then return end
        collectValues(a, b, c, d, e, f, g, h)
    end

    collectFrom(GetSynergyInfo)
    collectFrom(GetSynergyAbilityInfo)

    return table.concat(texts, " ")
end

function UnchainedHelper.IsBlackroseSigilSynergy()
    if not UnchainedHelper.savedVars or not UnchainedHelper.savedVars.blockBlackroseSigils then return false end
    if not UnchainedHelper.savedVars.enabled then return false end
    if not UnchainedHelper.IsInBlackrose() then return false end

    local text = UH_Lower(UnchainedHelper.GetCurrentSynergyText())
    if text == "" then return false end

    local playerSynergyTerms = {
        "orb", "shard", "combustion", "conduit", "atronach", "berserk", "altar", "blood", "grave", "boneyard",
        "purify", "harvest", "bone", "spider", "passage", "runebreak", "radiate", "ignite", "liquid lightning",
        "hidden refresh", "soul leech", "bone shield", "undaunted", "necrotic", "mystic"
    }
    for _, term in ipairs(playerSynergyTerms) do
        if string.find(text, term, 1, true) then
            return false
        end
    end

    -- Blackrose sigils may surface as either full sigil names or short prompt labels.
    if string.find(text, "sigil", 1, true)
        or string.find(text, "power", 1, true)
        or string.find(text, "haste", 1, true)
        or string.find(text, "defense", 1, true)
        or string.find(text, "defence", 1, true)
        or string.find(text, "healing", 1, true)
    then
        return true
    end

    return false
end

function UnchainedHelper.IsSigilBlockingEnabled()
    return UnchainedHelper.savedVars and UnchainedHelper.savedVars.enabled and UnchainedHelper.savedVars.blockBlackroseSigils and UnchainedHelper.IsInBlackrose()
end

function UnchainedHelper.ShouldBlockSigilActivation()
    if not UnchainedHelper.IsSigilBlockingEnabled() then return false end
    if UnchainedHelper.IsBlackroseSigilSynergy() then return true end
    local now = GetGameTimeMilliseconds and GetGameTimeMilliseconds() or 0
    if UnchainedHelper.sigilBlockedUntil and now < UnchainedHelper.sigilBlockedUntil then
        return true
    end
    return false
end

function UnchainedHelper.StartSigilSuppressionWindow()
    UnchainedHelper.sigilBlockedUntil = (GetGameTimeMilliseconds and GetGameTimeMilliseconds() or 0) + 1000
end

function UnchainedHelper.HideCurrentSynergyPrompt()
    -- Do not call SHARED_INFORMATION_AREA:SetHidden() directly on console.
    -- It can throw from the base UI when its internal control reference is nil.
    -- The activation block itself is handled by the synergy hooks below; this only attempts
    -- to hide the visible prompt safely when the control exists.
    local function safeHide(control)
        if control and control.SetHidden then
            pcall(function() control:SetHidden(true) end)
        end
    end

    safeHide(SYNERGY)
    if SYNERGY then safeHide(SYNERGY.control) end
    if ZO_Synergy then safeHide(ZO_Synergy.control) end
end

function UnchainedHelper.NotifySigilBlocked()
    if not UnchainedHelper.savedVars or not UnchainedHelper.savedVars.sigilBlockNotice then return end
    local now = GetGameTimeMilliseconds and GetGameTimeMilliseconds() or 0
    if UnchainedHelper.lastSigilBlockNotice and now - UnchainedHelper.lastSigilBlockNotice < 2500 then return end
    UnchainedHelper.lastSigilBlockNotice = now
    d("Unchained Helper: Blackrose sigil blocked.")
end

function UnchainedHelper.BlockCurrentSigilIfNeeded()
    if UnchainedHelper.IsBlackroseSigilSynergy() then
        UnchainedHelper.HideCurrentSynergyPrompt()
        UnchainedHelper.NotifySigilBlocked()
        UnchainedHelper.StartSigilSuppressionWindow()
        return true
    end
    return false
end

function UnchainedHelper.InstallSigilBlocker()
    if UnchainedHelper.sigilBlockerInstalled then return end
    UnchainedHelper.sigilBlockerInstalled = true

    if type(GetCurrentSynergyInfo) == "function" and not UnchainedHelper.originalGetCurrentSynergyInfo then
        UnchainedHelper.originalGetCurrentSynergyInfo = GetCurrentSynergyInfo
        GetCurrentSynergyInfo = function(...)
            local hasSynergy, synergyName, iconFilename, prompt = UnchainedHelper.originalGetCurrentSynergyInfo(...)
            if hasSynergy and UnchainedHelper.IsInBlackrose and UnchainedHelper.IsInBlackrose() and UnchainedHelper.savedVars and UnchainedHelper.savedVars.blockBlackroseSigils then
                local text = UH_Lower(table.concat({ tostring(synergyName or ""), tostring(prompt or ""), tostring(iconFilename or "") }, " "))
                local isPlayerSynergy = false
                local playerTerms = { "orb", "shard", "combustion", "conduit", "atronach", "berserk", "altar", "blood", "grave", "boneyard", "purify", "harvest", "bone", "spider", "passage", "runebreak", "radiate", "ignite", "liquid lightning", "hidden refresh", "soul leech", "bone shield", "undaunted", "necrotic", "mystic" }
                for _, term in ipairs(playerTerms) do
                    if string.find(text, term, 1, true) then isPlayerSynergy = true break end
                end
                if not isPlayerSynergy and (string.find(text, "sigil", 1, true) or string.find(text, "power", 1, true) or string.find(text, "haste", 1, true) or string.find(text, "defense", 1, true) or string.find(text, "defence", 1, true) or string.find(text, "healing", 1, true)) then
                    UnchainedHelper.StartSigilSuppressionWindow()
                    UnchainedHelper.NotifySigilBlocked()
                    return false, nil, nil, nil
                end
            end
            return hasSynergy, synergyName, iconFilename, prompt
        end
    end

    if not ZO_PreHook then return end

    if ZO_Synergy and ZO_Synergy.OnSynergyAbilityChanged then
        ZO_PreHook(ZO_Synergy, "OnSynergyAbilityChanged", function(...)
            if UnchainedHelper.BlockCurrentSigilIfNeeded() then
                return true
            end
        end)
    end

    if ZO_Synergy and ZO_Synergy.ActivateSynergy then
        ZO_PreHook(ZO_Synergy, "ActivateSynergy", function(...)
            if UnchainedHelper.ShouldBlockSigilActivation() then
                UnchainedHelper.HideCurrentSynergyPrompt()
                UnchainedHelper.NotifySigilBlocked()
                UnchainedHelper.StartSigilSuppressionWindow()
                return true
            end
        end)
    end

    if SYNERGY and SYNERGY.Activate then
        ZO_PreHook(SYNERGY, "Activate", function(...)
            if UnchainedHelper.ShouldBlockSigilActivation() then
                UnchainedHelper.HideCurrentSynergyPrompt()
                UnchainedHelper.NotifySigilBlocked()
                UnchainedHelper.StartSigilSuppressionWindow()
                return true
            end
        end)
    end

    if type(UseSynergy) == "function" then
        local originalUseSynergy = UseSynergy
        UseSynergy = function(...)
            if UnchainedHelper.ShouldBlockSigilActivation() then
                UnchainedHelper.HideCurrentSynergyPrompt()
                UnchainedHelper.NotifySigilBlocked()
                UnchainedHelper.StartSigilSuppressionWindow()
                return
            end
            return originalUseSynergy(...)
        end
    end

    if SYNERGY and SYNERGY.IsVisible then
        ZO_PreHook(SYNERGY, "IsVisible", function(...)
            if UnchainedHelper.ShouldBlockSigilActivation() then
                UnchainedHelper.HideCurrentSynergyPrompt()
                return true
            end
        end)
    end

    if EVENT_MANAGER and EVENT_SYNERGY_ABILITY_CHANGED then
        EVENT_MANAGER:RegisterForEvent(UnchainedHelper.name .. "_SigilSynergyChanged", EVENT_SYNERGY_ABILITY_CHANGED, function()
            UnchainedHelper.BlockCurrentSigilIfNeeded()
        end)
    end

    if EVENT_MANAGER and EVENT_MANAGER.RegisterForUpdate then
        EVENT_MANAGER:RegisterForUpdate(UnchainedHelper.name .. "_SigilBlockPoll", 50, function()
            if UnchainedHelper.ShouldBlockSigilActivation() then
                UnchainedHelper.HideCurrentSynergyPrompt()
            end
        end)
    end
end


-- World-marker runtime.
UnchainedHelper.SpaceMarkers = UnchainedHelper.SpaceMarkers or {
    active = {},
    counter = 0,
    updating = false,
    lastError = "",
}

local function UH_Bool(value)
    return value and "Y" or "N"
end

function UnchainedHelper.SpaceMarkers.IsAvailable()
    return WINDOW_MANAGER ~= nil
        and GuiRoot ~= nil
        and WorldPositionToGuiRender3DPosition ~= nil
        and UnchainedHelperSpaceRoot ~= nil
        and UnchainedHelperSpaceRoot.Create3DRenderSpace ~= nil
end

function UnchainedHelper.SpaceMarkers.Diagnostics()
    local root = UnchainedHelperSpaceRoot
    local line = string.format(
        "Unchained Helper markers: root=%s create3D=%s worldTo3D=%s playerWorld=%s cameraHeading=%s",
        UH_Bool(root ~= nil),
        UH_Bool(root ~= nil and root.Create3DRenderSpace ~= nil),
        UH_Bool(WorldPositionToGuiRender3DPosition ~= nil),
        UH_Bool(GetUnitWorldPosition ~= nil),
        UH_Bool(GetPlayerCameraHeading ~= nil)
    )
    d(line)
    if UnchainedHelper.SpaceMarkers.lastError ~= "" then
        d("Unchained Helper marker detail: " .. UnchainedHelper.SpaceMarkers.lastError)
    end
end

function UnchainedHelper.SpaceMarkers.EnsureRoot()
    if not WINDOW_MANAGER or not GuiRoot then
        UnchainedHelper.SpaceMarkers.lastError = "UI root unavailable"
        return false
    end

    local root = UnchainedHelper.SpaceMarkers.root or _G["UnchainedHelperSpaceRoot"]
    if not root then
        root = WINDOW_MANAGER:CreateTopLevelWindow("UnchainedHelperSpaceRoot")
    end
    if not root then
        UnchainedHelper.SpaceMarkers.lastError = "could not create root"
        return false
    end

    root:SetHidden(false)
    root:SetMouseEnabled(false)
    if root.ClearAnchors then root:ClearAnchors() end
    if root.SetAnchor then root:SetAnchor(CENTER, GuiRoot, CENTER) end
    if root.SetDrawTier and DT_HIGH then root:SetDrawTier(DT_HIGH) end

    if root.Create3DRenderSpace then
        if (not root.Has3DRenderSpace) or (not root:Has3DRenderSpace()) then
            root:Create3DRenderSpace()
        end
        if root.Set3DRenderSpaceUsesDepthBuffer then root:Set3DRenderSpaceUsesDepthBuffer(false) end
        if root.Set3DRenderSpaceOrigin then root:Set3DRenderSpaceOrigin(0, 0, 0) end
    end

    UnchainedHelper.SpaceMarkers.root = root

    if not UnchainedHelper.SpaceMarkers.fragment and ZO_SimpleSceneFragment then
        local fragment = ZO_SimpleSceneFragment:New(root)
        UnchainedHelper.SpaceMarkers.fragment = fragment
        if HUD_SCENE then HUD_SCENE:AddFragment(fragment) end
        if HUD_UI_SCENE then HUD_UI_SCENE:AddFragment(fragment) end
    end

    return true
end

local function UH_SetMarkerPosition(control, x, y, z)
    if not WorldPositionToGuiRender3DPosition then
        UnchainedHelper.SpaceMarkers.lastError = "WorldPositionToGuiRender3DPosition missing"
        return false
    end
    local gx, gy, gz = WorldPositionToGuiRender3DPosition(x, y, z)
    if not gx or not gy or not gz then
        UnchainedHelper.SpaceMarkers.lastError = "world coordinate conversion returned nil"
        return false
    end
    if not control.Set3DRenderSpaceOrigin then
        UnchainedHelper.SpaceMarkers.lastError = "Set3DRenderSpaceOrigin missing on marker"
        return false
    end
    control:Set3DRenderSpaceOrigin(gx, gy, gz)
    return true
end

local function UH_UpdateMarkerOrientation(marker)
    local control = marker.control
    if not control or not control.Set3DRenderSpaceOrientation then return end

    if marker.facing ~= false and GetPlayerCameraHeading then
        local heading = GetPlayerCameraHeading() or 0
        local pitch = 0
        if GetPlayerCameraPitch then pitch = GetPlayerCameraPitch() or 0 end
        -- Keep the marker upright while roughly facing the player camera.
        control:Set3DRenderSpaceOrientation(pitch, heading, 0)
    else
        control:Set3DRenderSpaceOrientation(0, 0, 0)
    end
end

function UnchainedHelper.SpaceMarkers.UpdateFacing()
    local markers = UnchainedHelper.SpaceMarkers.active
    if #markers == 0 then
        EVENT_MANAGER:UnregisterForUpdate(UnchainedHelper.name .. "SpaceMarkerFacing")
        UnchainedHelper.SpaceMarkers.updating = false
        return
    end

    local cullCm = (UnchainedHelper.savedVars.markerCullingDistance or 0) * 100
    local zoneId, px, py, pz = nil, nil, nil, nil
    if GetUnitWorldPosition then
        zoneId, px, py, pz = GetUnitWorldPosition("player")
    end

    for _, marker in ipairs(markers) do
        local c = marker.control
        if c then
            UH_UpdateMarkerOrientation(marker)
            UH_SetMarkerPosition(c, marker.x, marker.y, marker.z)

            c:SetHidden(false)
        end
    end
end

function UnchainedHelper.SpaceMarkers.StartUpdating()
    if UnchainedHelper.SpaceMarkers.updating then return end
    EVENT_MANAGER:RegisterForUpdate(UnchainedHelper.name .. "SpaceMarkerFacing", 100, UnchainedHelper.SpaceMarkers.UpdateFacing)
    UnchainedHelper.SpaceMarkers.updating = true
end

function UnchainedHelper.SpaceMarkers.Create(x, y, z, texture, sizeMeters, colour, text, facing, heightMeters)
    if not UnchainedHelper.SpaceMarkers.IsAvailable() then
        UnchainedHelper.SpaceMarkers.lastError = "required 3D render functions unavailable"
        return nil
    end
    if not UnchainedHelper.SpaceMarkers.EnsureRoot() then return nil end

    UnchainedHelper.SpaceMarkers.counter = UnchainedHelper.SpaceMarkers.counter + 1
    local name = "UnchainedHelperSpaceMarker" .. tostring(UnchainedHelper.SpaceMarkers.counter)
    local root = UnchainedHelper.SpaceMarkers.root
    local control = WINDOW_MANAGER:CreateControlFromVirtual(name, root, "UnchainedHelperSpaceMarkerTextureTemplate")

    if not control then
        UnchainedHelper.SpaceMarkers.lastError = "marker texture control not created"
        return nil
    end

    control:SetHidden(false)
    control:SetMouseEnabled(false)
    control:SetTexture(texture)
    if control.SetBlendMode and TEX_BLEND_MODE_ALPHA then control:SetBlendMode(TEX_BLEND_MODE_ALPHA) end
    if control.SetDrawLevel then control:SetDrawLevel(100) end
    if control.SetAlpha then control:SetAlpha(1) end
    if colour then control:SetColor(unpack(colour)) end

    if control.Create3DRenderSpace then
        if (not control.Has3DRenderSpace) or (not control:Has3DRenderSpace()) then
            control:Create3DRenderSpace()
        end
        if control.Set3DRenderSpaceUsesDepthBuffer then control:Set3DRenderSpaceUsesDepthBuffer(false) end
    else
        UnchainedHelper.SpaceMarkers.lastError = "Create3DRenderSpace missing on marker texture"
        control:SetHidden(true)
        return nil
    end

    if control.Set3DLocalDimensions then
        local size = sizeMeters or 2.0
        control:Set3DLocalDimensions(size, heightMeters or size)
    end

    local marker = {
        control = control,
        x = x,
        y = y,
        z = z,
        facing = facing ~= false,
    }

    if not UH_SetMarkerPosition(control, x, y, z) then
        control:SetHidden(true)
        return nil
    end

    UH_UpdateMarkerOrientation(marker)
    table.insert(UnchainedHelper.SpaceMarkers.active, marker)
    UnchainedHelper.SpaceMarkers.StartUpdating()
    UnchainedHelper.SpaceMarkers.lastError = ""
    return marker
end

function UnchainedHelper.SpaceMarkers.Clear()
    EVENT_MANAGER:UnregisterForUpdate(UnchainedHelper.name .. "SpaceMarkerFacing")
    UnchainedHelper.SpaceMarkers.updating = false

    for _, marker in ipairs(UnchainedHelper.SpaceMarkers.active) do
        if marker.control then
            marker.control:SetHidden(true)
            marker.control:SetHandler("OnUpdate", nil)
            if marker.control.Destroy3DRenderSpace then marker.control:Destroy3DRenderSpace() end
            if WINDOW_MANAGER.DestroyControl then
                WINDOW_MANAGER:DestroyControl(marker.control)
            end
        end
    end

    UnchainedHelper.SpaceMarkers.active = {}
end

function UnchainedHelper.SpaceMarkers.RefreshPositions()
    for _, marker in ipairs(UnchainedHelper.SpaceMarkers.active) do
        if marker.control then
            UH_SetMarkerPosition(marker.control, marker.x, marker.y, marker.z)
        end
    end
end

function UnchainedHelper.HasMarkerRuntime()
    return UnchainedHelper.SpaceMarkers and UnchainedHelper.SpaceMarkers.IsAvailable()
end

function UnchainedHelper.WarnMissingMarkerRuntime(force)
    if UnchainedHelper.HasMarkerRuntime() then return end
    local now = GetGameTimeMilliseconds and GetGameTimeMilliseconds() or 0
    if force or not UnchainedHelper.lastMissingMarkerRuntimeWarn or now - UnchainedHelper.lastMissingMarkerRuntimeWarn > 10000 then
        d("Unchained Helper: marker layer unavailable. Logic loaded; world markers cannot draw on this client yet.")
        UnchainedHelper.SpaceMarkers.Diagnostics()
        UnchainedHelper.lastMissingMarkerRuntimeWarn = now
    end
end

function UnchainedHelper.MarkerSelfCheck()
    if not UnchainedHelper.HasMarkerRuntime() then
        UnchainedHelper.WarnMissingMarkerRuntime(true)
        return
    end
    if not GetUnitWorldPosition then
        d("Unchained Helper: player world position unavailable.")
        return
    end
    UnchainedHelper.ClearIcons()
    local zoneId, x, y, z = GetUnitWorldPosition("player")
    if not x then
        d("Unchained Helper: could not read player world position.")
        return
    end
    local texture = "UnchainedHelper/icons/raised_priority.dds"
    local sizeMeters = (UnchainedHelper.savedVars.markerSize or 220) / 100
    local height = UnchainedHelper.savedVars.markerHeight or 280
    local icon = UnchainedHelper.SpaceMarkers.Create(x, y + height, z + 500, texture, sizeMeters, {1, 0.18, 0.16, 1}, "", true)
    if icon then
        table.insert(UnchainedHelper.activeIcons, icon)
        d("Unchained Helper: marker self-check placed near your character.")
    else
        UnchainedHelper.WarnMissingMarkerRuntime(true)
    end
end




function UnchainedHelper.GetMarkerTexture(markerType, portal)
    if markerType == "group" then
        return "UnchainedHelper/icons/raised_group.dds"
    elseif markerType == "tank" then
        return "UnchainedHelper/icons/raised_tank.dds"
    elseif markerType == "chain" then
        return "UnchainedHelper/icons/raised_interrupt.dds"
    elseif markerType == "boss" and UnchainedHelper.savedVars.bossSpawnMarkers then
        return "UnchainedHelper/icons/boss_spawn.dds"
    elseif markerType == "boss" or markerType == "elite" then
        return "UnchainedHelper/icons/raised_priority.dds"
    elseif markerType == "nochain" then
        return "UnchainedHelper/icons/raised_danger.dds"
    elseif portal == true then
        return "UnchainedHelper/icons/raised_interrupt.dds"
    end
    return "UnchainedHelper/icons/raised_default.dds"
end

function UnchainedHelper.ShouldShowMarker(markerType, portal)
    if not UnchainedHelper.savedVars.enabled then return false end
    if not UnchainedHelper.HasMarkerRuntime() then return false end

    if markerType == "group" then
        return UnchainedHelper.savedVars.dpsPosition
    elseif markerType == "tank" then
        return UnchainedHelper.savedVars.tankPosition
    elseif markerType == "chain" then
        return UnchainedHelper.savedVars.chainAddsPosition and UnchainedHelper.savedVars.showInterruptMarkers
    elseif markerType == "boss" then
        return UnchainedHelper.savedVars.bossPosition and UnchainedHelper.savedVars.showPriorityMarkers
    elseif markerType == "elite" then
        return UnchainedHelper.savedVars.miniPosition and UnchainedHelper.savedVars.showPriorityMarkers
    elseif markerType == "nochain" then
        return UnchainedHelper.savedVars.nonchainAddsPosition and UnchainedHelper.savedVars.showDangerMarkers
    elseif portal == true then
        return UnchainedHelper.savedVars.wardenPortals and UnchainedHelper.savedVars.showInterruptMarkers
    end
    return true
end

function UnchainedHelper.GetMarkerColour(markerType, portal)
    return nil
end

function UnchainedHelper.marker(x, y, z, markerType, number, portal)
    if not UnchainedHelper.replayingMarkers then
        UnchainedHelper.activeMarkerRequests = UnchainedHelper.activeMarkerRequests or {}
        table.insert(UnchainedHelper.activeMarkerRequests, { x = x, y = y, z = z, markerType = markerType, number = number, portal = portal })
    end

    if not UnchainedHelper.ShouldShowMarker(markerType, portal) then return end

    local texture = UnchainedHelper.GetMarkerTexture(markerType, portal)
    local sizeMeters = (UnchainedHelper.savedVars.markerSize or 175) / 100
    local height = UnchainedHelper.savedVars.markerHeight or 280
    local colour = UnchainedHelper.GetMarkerColour(markerType, portal)
    local facing = true

    local icon = UnchainedHelper.SpaceMarkers.Create(x, y + height, z, texture, sizeMeters, colour, number, facing, sizeMeters)

    if icon then
        icon.legendType = UnchainedHelper.GetLegendCategory(markerType, portal)
        table.insert(UnchainedHelper.activeIcons, icon)
        UnchainedHelper.RefreshLegend()
    else
        UnchainedHelper.WarnMissingMarkerRuntime(false)
    end
end

function UnchainedHelper.RedrawActiveMarkers()
    if not UnchainedHelper.activeMarkerRequests or #UnchainedHelper.activeMarkerRequests == 0 then
        UnchainedHelper.RefreshLegend()
        return
    end

    local reqs = UnchainedHelper.activeMarkerRequests
    UnchainedHelper.ClearIcons(true)
    UnchainedHelper.replayingMarkers = true
    for _, req in ipairs(reqs) do
        UnchainedHelper.marker(req.x, req.y, req.z, req.markerType, req.number, req.portal)
    end
    UnchainedHelper.replayingMarkers = false
    UnchainedHelper.activeMarkerRequests = reqs
    UnchainedHelper.RefreshLegend()
end



UnchainedHelper.SpawnCallouts = {
    [1] = {
        [1] = {
            [1] = "3 Footsoldiers + 3 Archers",
            [2] = "Cleaver + 3 Archers",
            [3] = "Dreadknight + 3 Archers",
        },
        [2] = {
            [1] = "2 Footsoldiers + 2 Archers + Mage",
            [2] = "2 Archers + 6 Footsoldiers",
            [3] = "4 Archers + Dreadknight",
        },
        [3] = {
            [1] = "4 Archers + Cleaver",
            [2] = "2 Archers + Cleaver + Mage",
            [3] = "3 Archers + Dreadknight + Mage",
        },
        [4] = {
            [1] = "2 Cleavers + Archer",
            [2] = "2 Mages + Cleaver + 2 Archers",
            [3] = "2 Dreadknights + 2 Archers",
        },
        [5] = {
            [1] = "Boss",
        },
    },
    [2] = {
        [1] = {
            [1] = "3 Spiders + 2 Hackwings",
            [2] = "2 Crocodiles + 2 Hoarvors + 2 Spiders",
            [3] = "Beastmaster + 3 Hackwings",
        },
        [2] = {
            [1] = "3 Spiders + 3 Hoarvors",
            [2] = "Haj Mota + Crocodile + 3 Spiders",
            [3] = "3 Spiders + Beastmaster",
        },
        [3] = {
            [1] = "2 Hackwings + 2 Spiders + Troll",
            [2] = "Troll + 2 Crocodiles",
            [3] = "Troll + Beastmaster",
        },
        [4] = {
            [1] = "4 Spiders + 2 Crocodiles",
            [2] = "2 Beastmasters + Wamasu + 3 Spiders",
        },
        [5] = {
            [1] = "Tames-the-Beast",
        },
    },
    [3] = {
        [1] = {
            [1] = "4 Bloodfiends + Cold Mage",
            [2] = "3 Infusers",
            [3] = "2 Infusers + Gargoyle",
        },
        [2] = {
            [1] = "6 Bloodfiends + 2 Infusers",
            [2] = "2 Cold Mages",
            [3] = "Gargoyle + 2 Bats",
        },
        [3] = {
            [1] = "2 Cold Mages + 2 Infusers",
            [2] = "Gargoyle + 2 Cold Mages + Infuser + 3 Bloodfiends",
            [3] = "2 Cold Mages + Infuser + 3 Bloodfiends",
        },
        [4] = {
            [1] = "4 Infusers + 2 Bats + 2 Bloodfiends",
            [2] = "2 Cold Mages",
            [3] = "2 Gargoyles",
        },
        [5] = {
            [1] = "Lady Minara",
        },
    },
    [4] = {
        [1] = {
            [1] = "2 Footsoldiers + 2 Spiders + Cleaver",
            [2] = "Infuser + Crocodile + 2 Incinerators",
            [3] = "2 Hoarvors + 2 Bloodfiends + Beastmaster",
        },
        [2] = {
            [1] = "2 Archers + Cleaver + Incinerator",
            [2] = "2 Footsoldiers + Archer + Dreadknight",
            [3] = "2 Incinerators + Boss",
        },
        [3] = {
            [1] = "4 Hackwings + Beastmaster",
            [2] = "4 Spiders + Haj Mota",
            [3] = "Tames-the-Beast + 2 Crocodiles",
        },
        [4] = {
            [1] = "Cold Mage + 2 Bloodfiends + 2 Bats",
            [2] = "2 Infusers + Gargoyle",
            [3] = "Infuser + Cold Mage + Lady Minara",
        },
        [5] = {
            [1] = "Boss",
            [2] = "Tames-the-Beast",
            [3] = "Lady Minara",
        },
    },
    [5] = {
        [1] = {
            [1] = "2 Convicts + 2 Prisoners",
            [2] = "2 Convicts + Soul Void",
            [3] = "Vengeful Revenant",
        },
        [2] = {
            [1] = "2 Prisoners + Soul Void",
            [2] = "Prisoner + Vengeful Revenant",
            [3] = "2 Convicts + Soul Void",
        },
        [3] = {
            [1] = "Prisoner + 2 Convicts + Soul Void",
            [2] = "2 Soul Voids + Convict",
            [3] = "Prisoner + Convict + Vengeful Revenant",
        },
        [4] = {
            [1] = "2 Convicts + 2 Prisoners + Soul Void",
            [2] = "2 Prisoners + 2 Soul Voids",
            [3] = "Prisoner + 2 Convicts + Boss",
        },
        [5] = {
            [1] = "Boss",
        },
    },
}

function UnchainedHelper.GetSpawnCallout(stage, round, wave)
    local stageData = UnchainedHelper.SpawnCallouts[stage]
    local roundData = stageData and stageData[round]
    return roundData and roundData[wave] or nil
end

function UnchainedHelper.UpdateSpawnCalloutPosition()
    if not UnchainedHelperSpawnCallout or not UnchainedHelper.savedVars then return end
    UnchainedHelperSpawnCallout:ClearAnchors()
    UnchainedHelperSpawnCallout:SetAnchor(CENTER, GuiRoot, CENTER, UnchainedHelper.savedVars.spawnCalloutOffsetX or 0, UnchainedHelper.savedVars.spawnCalloutOffsetY or -150)
    UnchainedHelperSpawnCallout:SetScale((UnchainedHelper.savedVars.spawnCalloutScale or 100) / 100)
end

function UnchainedHelper.HideSpawnCallout()
    if UnchainedHelper.uiPreviewMode then return end
    EVENT_MANAGER:UnregisterForUpdate(UnchainedHelper.name .. "SpawnCalloutHide")
    if UnchainedHelperSpawnCallout then UnchainedHelperSpawnCallout:SetHidden(true) end
end

function UnchainedHelper.ShowSpawnCallout(stage, round, wave)
    if UnchainedHelper.uiPreviewMode then return end
    if not UnchainedHelper.savedVars or UnchainedHelper.savedVars.showSpawnCallout == false then return end
    if not UnchainedHelper.IsInBlackrose or not UnchainedHelper.IsInBlackrose() then
        UnchainedHelper.HideSpawnCallout()
        return
    end

    local actualStage = UnchainedHelper.GetCurrentStage and (UnchainedHelper.GetCurrentStage() or 0) or 0
    if actualStage <= 0 or stage ~= actualStage then
        UnchainedHelper.HideSpawnCallout()
        return
    end

    local spawnText = UnchainedHelper.GetSpawnCallout(stage, round, wave)
    if not spawnText then return end

    local key = string.format("%d.%d.%d", stage, round, wave)
    local now = GetGameTimeMilliseconds and GetGameTimeMilliseconds() or 0
    if UnchainedHelper.lastSpawnCalloutKey == key and UnchainedHelper.lastSpawnCalloutTime and now - UnchainedHelper.lastSpawnCalloutTime < 1000 then return end
    UnchainedHelper.lastSpawnCalloutKey = key
    UnchainedHelper.lastSpawnCalloutTime = now

    UnchainedHelper.UpdateSpawnCalloutPosition()
    if UnchainedHelperSpawnCalloutProgress then
        UnchainedHelperSpawnCalloutProgress:SetText(string.format("Round: %d/5 - Stage: %d/5", round, stage))
    end
    if UnchainedHelperSpawnCalloutText then
        UnchainedHelperSpawnCalloutText:SetText("Spawning: " .. spawnText)
    end
    if UnchainedHelperSpawnCallout then UnchainedHelperSpawnCallout:SetHidden(false) end

    EVENT_MANAGER:UnregisterForUpdate(UnchainedHelper.name .. "SpawnCalloutHide")
    local duration = math.max(1, math.min(8, UnchainedHelper.savedVars.spawnCalloutDuration or 4)) * 1000
    EVENT_MANAGER:RegisterForUpdate(UnchainedHelper.name .. "SpawnCalloutHide", duration, function()
        UnchainedHelper.HideSpawnCallout()
    end)
end

function UnchainedHelper.NotifyNewWave(nextFight)
    --d("nextFlight:",nextFight)
	local s = UnchainedHelper.GetCurrentStage()
	local r = UnchainedHelper.currentRound
	local w = UnchainedHelper.currentWave

    if nextFight==1 then
    	s = UnchainedHelper.nextStage
	    r = UnchainedHelper.nextRound
	    w = UnchainedHelper.nextWave
	    --d(string.format("Unchained Next Arena: %s. Round: %s. Wave: %s.", s, r, w))

	    UnchainedHelper.drawNextFightIconTime = 0
        UnchainedHelper.nextStage = 0
        UnchainedHelper.nextRound = 0
        UnchainedHelper.nextWave = 0
    else
        UnchainedHelper.nextStage = s
        if UnchainedHelper.savedVars.wavesInChat then
            if s==0 then
            else
    	    d(string.format("BRP: %s.%s.%s", s, r, w))
    	    end
    	end
    end

    UnchainedHelper.ShowSpawnCallout(s, r, w)
    UnchainedHelper.ClearIcons()

    if s == 1 and r == 1 and w == 1 then
        UnchainedHelper.marker(104111,60951,70730,"nochain", "1",false) -- footsoldier
        UnchainedHelper.marker(104147,60951,66109,"nochain", "2",false) -- footsoldier
        UnchainedHelper.marker(102946,60951,66175,"nochain", "3",false) -- footsoldier


        UnchainedHelper.marker(102637,60951,66181,"chain", "4",true) -- archer
        UnchainedHelper.marker(103023,60951,70699, "chain", "5",true) -- archer
        UnchainedHelper.marker(102669,60951,70674,"chain", "6",true) -- archer

        UnchainedHelper.marker(103307,60951,68357,"group", "",false) -- group



        if nextFight==0 then
            UnchainedHelper.eraseIconTime = GetGameTimeMilliseconds() + UnchainedHelper.savedVars.removeMarkerSeconds * 1000 -- remove icons after X seconds
            UnchainedHelper.drawNextFightIconTime= GetGameTimeMilliseconds() + (UnchainedHelper.savedVars.removeMarkerSeconds+UnchainedHelper.savedVars.nextMarkerSeconds) * 1000  -- display next fight after 15 seconds
            UnchainedHelper.nextRound = 1
            UnchainedHelper.nextWave = 2
        end
    elseif s == 1 and r == 1 and w == 2 then
        UnchainedHelper.marker(105911,60951,68075,"elite", "1",false) -- cleaver
        UnchainedHelper.marker(104147,60951,66109,"chain", "2",true) -- archer
        UnchainedHelper.marker(102669,60951,70674, "chain", "3",false) -- archer
        UnchainedHelper.marker(102637,60951,66181, "chain", "4",false) -- archer
        UnchainedHelper.marker(105916,60951,67793, "group", "",false) -- group


        if nextFight==0 then
            UnchainedHelper.eraseIconTime = GetGameTimeMilliseconds() + UnchainedHelper.savedVars.removeMarkerSeconds * 1000 -- remove icons after X seconds
            UnchainedHelper.drawNextFightIconTime= GetGameTimeMilliseconds() + (UnchainedHelper.savedVars.removeMarkerSeconds+UnchainedHelper.savedVars.nextMarkerSeconds) * 1000  -- display next fight after 15 seconds
            UnchainedHelper.nextRound = 1
            UnchainedHelper.nextWave = 3
        end
    elseif s == 1 and r == 1 and w == 3 then

        UnchainedHelper.marker(105786,60955,67598,"elite", "1",false) -- dreadknight
        UnchainedHelper.marker(102842,60950,66256,"chain", "2",false) -- archer
        UnchainedHelper.marker(104111,60951,70730, "chain", "3",true) -- archer
        UnchainedHelper.marker(103023,60951,70699, "chain", "4",false) -- archer
        UnchainedHelper.marker(105916,60951,67793, "group", "",false) -- group


        if nextFight==0 then
            UnchainedHelper.eraseIconTime = GetGameTimeMilliseconds() + UnchainedHelper.savedVars.removeMarkerSeconds * 1000 -- remove icons after X seconds
            UnchainedHelper.drawNextFightIconTime= GetGameTimeMilliseconds() + (UnchainedHelper.savedVars.removeMarkerSeconds+UnchainedHelper.savedVars.nextMarkerSeconds) * 1000  -- display next fight after 15 seconds
            UnchainedHelper.nextRound = 2
            UnchainedHelper.nextWave = 1
            if UnchainedHelper.savedVars.hintsInChatArena1 and (UnchainedHelper.savedVars.tankHints or UnchainedHelper.savedVars.dpsHints or UnchainedHelper.savedVars.healerHints) then
                d("UG1.1.3: dps stay against gate until tank chains in archers, else they may start taking aim out of chain range, this strat repeats several times in this arena")
            end
        end
    elseif s == 1 and r == 2 and w == 1 then

        UnchainedHelper.marker(102637,60951,66181,"nochain", "1",false) -- footsoldier
        UnchainedHelper.marker(102669,60951,70674,"nochain", "2",false) -- footsoldier
        UnchainedHelper.marker(103023,60951,70699,"chain", "3",true) -- archer
        UnchainedHelper.marker(105786,60955,67598, "chain", "4",true) -- archer
        UnchainedHelper.marker(104111,60951,70730, "elite", "5",false) -- mage
        UnchainedHelper.marker(104082,60951,70087, "group", "",false) -- group




        if nextFight==0 then
            UnchainedHelper.eraseIconTime = GetGameTimeMilliseconds() + UnchainedHelper.savedVars.removeMarkerSeconds * 1000 -- remove icons after X seconds
            UnchainedHelper.drawNextFightIconTime= GetGameTimeMilliseconds() + (UnchainedHelper.savedVars.removeMarkerSeconds+UnchainedHelper.savedVars.nextMarkerSeconds) * 1000  -- display next fight after 15 seconds
            UnchainedHelper.nextRound = 2
            UnchainedHelper.nextWave = 2
        end
    elseif s == 1 and r == 2 and w == 2 then

        UnchainedHelper.marker(102669,60951,70674, "chain", "1",true) -- archer
        UnchainedHelper.marker(104147,60951,66109, "chain", "2",true) -- archer
        UnchainedHelper.marker(104111,60951,70730,"nochain", "3",false) -- footsoldier
        UnchainedHelper.marker(103023,60951,70699, "nochain", "4",false) -- footsoldier
        UnchainedHelper.marker(102946,60951,66175, "nochain", "5",false) -- footsoldier
        UnchainedHelper.marker(102637,60951,66181, "nochain", "6",false) -- footsoldier
        UnchainedHelper.marker(105786,60955,67598, "nochain", "7",false) -- footsoldier
        UnchainedHelper.marker(105911,60951,68075, "nochain", "8",false) -- footsoldier
        UnchainedHelper.marker(103307,60951,68357, "group", "",false) -- group


        if nextFight==0 then
            UnchainedHelper.eraseIconTime = GetGameTimeMilliseconds() + UnchainedHelper.savedVars.removeMarkerSeconds * 1000 -- remove icons after X seconds
            UnchainedHelper.drawNextFightIconTime= GetGameTimeMilliseconds() + (UnchainedHelper.savedVars.removeMarkerSeconds+UnchainedHelper.savedVars.nextMarkerSeconds) * 1000  -- display next fight after 15 seconds
            UnchainedHelper.nextRound = 2
            UnchainedHelper.nextWave = 3
        end

    elseif s == 1 and r == 2 and w == 3 then


        UnchainedHelper.marker(104111,60951,70730,"chain", "1",true) -- archer
        UnchainedHelper.marker(102669,60951,70674, "chain", "2",false) -- archer
        UnchainedHelper.marker(104147,60951,66109,"chain", "3",true) -- archer
        UnchainedHelper.marker(102637,60951,66181, "chain", "4",false) -- archer

        UnchainedHelper.marker(105911,60951,68075, "elite", "5",false) -- dreadknight

        UnchainedHelper.marker(103307,60951,68357, "group", "",false) -- group


        if nextFight==0 then
            UnchainedHelper.eraseIconTime = GetGameTimeMilliseconds() + UnchainedHelper.savedVars.removeMarkerSeconds * 1000 -- remove icons after X seconds
            UnchainedHelper.drawNextFightIconTime= GetGameTimeMilliseconds() + (UnchainedHelper.savedVars.removeMarkerSeconds+UnchainedHelper.savedVars.nextMarkerSeconds) * 1000  -- display next fight after 15 seconds
            UnchainedHelper.nextRound = 3
            UnchainedHelper.nextWave = 1
        end
    elseif s == 1 and r == 3 and w == 1 then

        UnchainedHelper.marker(104111,60951,70730,"chain", "1",true) -- archer
        UnchainedHelper.marker(102669,60951,70674, "chain", "2",false) -- archer
        UnchainedHelper.marker(104147,60951,66109,"chain", "3",true) -- archer
        UnchainedHelper.marker(102637,60951,66181, "chain", "4",false) -- archer

        UnchainedHelper.marker(105786,60955,67598, "elite", "5",false) -- cleaver

        UnchainedHelper.marker(105916,60951,67793, "group", "",false) -- group


        if nextFight==0 then
            UnchainedHelper.eraseIconTime = GetGameTimeMilliseconds() + UnchainedHelper.savedVars.removeMarkerSeconds * 1000 -- remove icons after X seconds
            UnchainedHelper.drawNextFightIconTime= GetGameTimeMilliseconds() + (UnchainedHelper.savedVars.removeMarkerSeconds+UnchainedHelper.savedVars.nextMarkerSeconds) * 1000  -- display next fight after 15 seconds
            UnchainedHelper.nextRound = 3
            UnchainedHelper.nextWave = 2
        end
    elseif s == 1 and r == 3 and w == 2 then

        UnchainedHelper.marker(104111,60951,70730, "chain", "1",false) -- archer
        UnchainedHelper.marker(104147,60951,66109, "chain", "2",true) -- archer
        UnchainedHelper.marker(102669,60951,70674, "elite", "3",false) -- cleaver
        UnchainedHelper.marker(102946,60951,66175, "elite", "4",false) -- mage

        UnchainedHelper.marker(102962,60951,66815, "group", "",false) -- group

        if nextFight==0 then
            UnchainedHelper.eraseIconTime = GetGameTimeMilliseconds() + UnchainedHelper.savedVars.removeMarkerSeconds * 1000 -- remove icons after X seconds
            UnchainedHelper.drawNextFightIconTime= GetGameTimeMilliseconds() + (UnchainedHelper.savedVars.removeMarkerSeconds+UnchainedHelper.savedVars.nextMarkerSeconds) * 1000  -- display next fight after 15 seconds
            UnchainedHelper.nextRound = 3
            UnchainedHelper.nextWave = 3

        end

    elseif s == 1 and r == 3 and w == 3 then

        UnchainedHelper.marker(102669,60951,70674, "chain", "1",false) -- archer
        UnchainedHelper.marker(105911,60951,68075, "chain", "2",true) -- archer
        UnchainedHelper.marker(102637,60951,66181, "chain", "3",true) -- archer
        UnchainedHelper.marker(105786,60955,67598, "elite", "4",false) -- dreadknight
        UnchainedHelper.marker(104147,60951,66109, "elite", "5",false) -- mage

        UnchainedHelper.marker(104158,60950,66667, "group", "",false) -- group

        if nextFight==0 then
            UnchainedHelper.eraseIconTime = GetGameTimeMilliseconds() + UnchainedHelper.savedVars.removeMarkerSeconds * 1000 -- remove icons after X seconds
            UnchainedHelper.drawNextFightIconTime= GetGameTimeMilliseconds() + (UnchainedHelper.savedVars.removeMarkerSeconds+UnchainedHelper.savedVars.nextMarkerSeconds) * 1000  -- display next fight after 15 seconds
            UnchainedHelper.nextRound = 4
            UnchainedHelper.nextWave = 1
            if UnchainedHelper.savedVars.hintsInChatArena1 and (UnchainedHelper.savedVars.tankHints) then
                d("UG1.3.3: tank stack everything on mage")
            end
            if UnchainedHelper.savedVars.hintsInChatArena1 and (UnchainedHelper.savedVars.dpsHints or UnchainedHelper.savedVars.healerHints) then
                d("UG1.3.3: dps ult on mage and dreadknight")
            end
        end

    elseif s == 1 and r == 4 and w == 1 then

        UnchainedHelper.marker(103023,60951,70699, "elite", "1",false) -- cleaver
        UnchainedHelper.marker(102946,60951,66175, "elite", "2",false) -- cleaver
        UnchainedHelper.marker(105911,60951,68075, "chain", "3",true) -- archer
        UnchainedHelper.marker(103307,60951,68357, "group", "",false) -- group

        if nextFight==0 then
            UnchainedHelper.eraseIconTime = GetGameTimeMilliseconds() + UnchainedHelper.savedVars.removeMarkerSeconds * 1000 -- remove icons after X seconds
            UnchainedHelper.drawNextFightIconTime= GetGameTimeMilliseconds() + (UnchainedHelper.savedVars.removeMarkerSeconds+UnchainedHelper.savedVars.nextMarkerSeconds) * 1000  -- display next fight after 15 seconds
            UnchainedHelper.nextRound = 4
            UnchainedHelper.nextWave = 2
        end


    elseif s == 1 and r == 4 and w == 2 then


        UnchainedHelper.marker(102669,60951,70674, "elite", "1",false) -- mage
        UnchainedHelper.marker(102637,60951,66181, "elite", "2",false) -- mage
        UnchainedHelper.marker(105911,60951,68075, "elite", "3",false) -- cleaver

        UnchainedHelper.marker(104111,60951,70730, "chain", "4",false) -- archer
        UnchainedHelper.marker(104147,60951,66109, "chain", "5",true) -- archer

        UnchainedHelper.marker(102817,60951,69539, "tank", "",false) -- tank

        UnchainedHelper.marker(102815,60951,66762, "group", "",false) -- group

        if nextFight==0 then
            UnchainedHelper.eraseIconTime = GetGameTimeMilliseconds() + UnchainedHelper.savedVars.removeMarkerSeconds * 1000 -- remove icons after X seconds
            UnchainedHelper.drawNextFightIconTime= GetGameTimeMilliseconds() + (UnchainedHelper.savedVars.removeMarkerSeconds+UnchainedHelper.savedVars.nextMarkerSeconds) * 1000  -- display next fight after 15 seconds
            UnchainedHelper.nextRound = 4
            UnchainedHelper.nextWave = 3
            if UnchainedHelper.savedVars.hintsInChatArena1 and (UnchainedHelper.savedVars.tankHints) then
                d("UG1.4.2: tank chain archer to dps's mage, no taunt, move to other mage/cleaver build 2nd stack")
            end
        end


    elseif s == 1 and r == 4 and w == 3 then

        UnchainedHelper.marker(104111,60951,70730, "elite", "1",false) -- dreadknight
        UnchainedHelper.marker(104147,60951,66109, "elite", "2",false) -- dreadnight

        UnchainedHelper.marker(102669,60951,70674, "chain", "3",true) -- archer
        UnchainedHelper.marker(105786,60955,67598, "chain", "4",true) -- archer

        UnchainedHelper.marker(103307,60951,68357, "group", "",false) -- group

        if nextFight==0 then
            UnchainedHelper.eraseIconTime = GetGameTimeMilliseconds() + UnchainedHelper.savedVars.removeMarkerSeconds * 1000 -- remove icons after X seconds
            UnchainedHelper.drawNextFightIconTime= GetGameTimeMilliseconds() + (UnchainedHelper.savedVars.removeMarkerSeconds+UnchainedHelper.savedVars.nextMarkerSeconds) * 1000  -- display next fight after 15 seconds
            UnchainedHelper.nextRound = 5
            UnchainedHelper.nextWave = 1
        end


    elseif s == 1 and r == 5 and w == 1 then

        UnchainedHelper.marker(103753,60951,68455, "boss", "1",false) -- boss

        UnchainedHelper.marker(103500,60951,68410, "tank", "",false) -- tank

        UnchainedHelper.marker(104089,60951,68447, "group", "",false) -- healer
        UnchainedHelper.marker(103738,60951,68016, "group", "",false) -- right dps
        UnchainedHelper.marker(103772,60951,68887, "group", "",false) -- left dps

        if nextFight==0 then
            UnchainedHelper.eraseIconTime = GetGameTimeMilliseconds() + (UnchainedHelper.savedVars.removeMarkerSeconds/2)*1000 -- remove icons after X/2 seconds

            UnchainedHelper.drawNextFightIconTime= GetGameTimeMilliseconds() + (UnchainedHelper.savedVars.removeMarkerSeconds+UnchainedHelper.savedVars.nextMarkerSeconds) * 1000  -- display next fight after 15 seconds

            UnchainedHelper.nextStage = 2
            UnchainedHelper.nextRound = 1
            UnchainedHelper.nextWave = 1
        end



    elseif s == 2 and r == 1 and w == 1 then

        UnchainedHelper.marker(90086,57147,61117, "chain", "1",false) -- spider
        UnchainedHelper.marker(92896,57158,62884, "chain", "2",false) -- spider
        UnchainedHelper.marker(88236,57144,62666, "chain", "3",true) -- spider

        UnchainedHelper.marker(92962,57149,64405, "nochain", "4",false) -- hackwing
        UnchainedHelper.marker(88345,57153,64110, "nochain", "5",false) -- hackwing

        UnchainedHelper.marker(89653,57151,61676, "group", "",false) -- group

        if nextFight==0 then
            UnchainedHelper.eraseIconTime = GetGameTimeMilliseconds() + UnchainedHelper.savedVars.removeMarkerSeconds * 1000 -- remove icons after X seconds
            UnchainedHelper.drawNextFightIconTime= GetGameTimeMilliseconds() + (UnchainedHelper.savedVars.removeMarkerSeconds+UnchainedHelper.savedVars.nextMarkerSeconds) * 1000  -- display next fight after 15 seconds
            UnchainedHelper.nextRound = 1
            UnchainedHelper.nextWave = 2
        end


    elseif s == 2 and r == 1 and w == 2 then


        UnchainedHelper.marker(88236,57144,62666, "elite", "1",false) -- crocadile
        UnchainedHelper.marker(92896,57158,62884, "elite", "2",false) -- crocodile

        UnchainedHelper.marker(90086,57147,61117, "chain", "3",false) -- hover
        UnchainedHelper.marker(88345,57153,64110, "chain", "4",false) -- spider

        UnchainedHelper.marker(92962,57149,64405, "chain", "5",false) -- spider

        UnchainedHelper.marker(88304,57154,63792, "chain", "6",false) -- hover


        UnchainedHelper.marker(89653,57151,61676, "group", "",false) -- group

        if nextFight==0 then
            UnchainedHelper.eraseIconTime = GetGameTimeMilliseconds() + UnchainedHelper.savedVars.removeMarkerSeconds * 1000 -- remove icons after X seconds
            UnchainedHelper.drawNextFightIconTime= GetGameTimeMilliseconds() + (UnchainedHelper.savedVars.removeMarkerSeconds+UnchainedHelper.savedVars.nextMarkerSeconds) * 1000  -- display next fight after 15 seconds
            UnchainedHelper.nextRound = 1
            UnchainedHelper.nextWave = 3
        end

    elseif s == 2 and r == 1 and w == 3 then

        UnchainedHelper.marker(90086,57147,61117, "elite", "1",false) -- beastmaster

        UnchainedHelper.marker(88345,57153,64110, "nochain", "2",false) -- hackwing
        UnchainedHelper.marker(92962,57149,64405, "nochain", "3",false) -- hackwing
        UnchainedHelper.marker(92896,57158,62884, "nochain", "4",false) -- hackwing

        UnchainedHelper.marker(89653,57151,61676, "group", "",false) -- group

        if nextFight==0 then
            UnchainedHelper.eraseIconTime = GetGameTimeMilliseconds() + UnchainedHelper.savedVars.removeMarkerSeconds * 1000 -- remove icons after X seconds
            UnchainedHelper.drawNextFightIconTime= GetGameTimeMilliseconds() + (UnchainedHelper.savedVars.removeMarkerSeconds+UnchainedHelper.savedVars.nextMarkerSeconds) * 1000  -- display next fight after 15 seconds
            UnchainedHelper.nextRound = 2
            UnchainedHelper.nextWave = 1
        end

    elseif s == 2 and r == 2 and w == 1 then

        UnchainedHelper.marker(92967,57153,63974, "chain", "1",false) -- spider
        UnchainedHelper.marker(90086,57147,61117, "chain", "2",false) -- spider
        UnchainedHelper.marker(88236,57144,62666, "chain", "3",false) -- hover
        UnchainedHelper.marker(92896,57158,62884, "chain", "4",false) -- hover
        UnchainedHelper.marker(88304,57154,63792, "chain", "5",true) -- Spider
        UnchainedHelper.marker(89784,57152,61143, "chain", "6",false) -- hover

        UnchainedHelper.marker(89653,57151,61676, "group", "",false) -- group

        if nextFight==0 then
            UnchainedHelper.eraseIconTime = GetGameTimeMilliseconds() + UnchainedHelper.savedVars.removeMarkerSeconds * 1000 -- remove icons after X seconds
            UnchainedHelper.drawNextFightIconTime= GetGameTimeMilliseconds() + (UnchainedHelper.savedVars.removeMarkerSeconds+UnchainedHelper.savedVars.nextMarkerSeconds) * 1000  -- display next fight after 15 seconds
            UnchainedHelper.nextRound = 2
            UnchainedHelper.nextWave = 2
        end

    elseif s == 2 and r == 2 and w == 2 then


        UnchainedHelper.marker(90086,57147,61117, "elite", "1",false) -- Haj
        UnchainedHelper.marker(92962,57149,64405, "elite", "2",false) -- crocodile

        UnchainedHelper.marker(88345,57153,64110, "chain", "3",true) -- spider
        UnchainedHelper.marker(88236,57144,62666, "chain", "4",true) -- spider

        UnchainedHelper.marker(92896,57158,62884, "chain", "5",false) -- spider

        UnchainedHelper.marker(89653,57151,61676, "group", "",false) -- group

        if nextFight==0 then
            UnchainedHelper.eraseIconTime = GetGameTimeMilliseconds() + UnchainedHelper.savedVars.removeMarkerSeconds * 1000 -- remove icons after X seconds
            UnchainedHelper.drawNextFightIconTime= GetGameTimeMilliseconds() + (UnchainedHelper.savedVars.removeMarkerSeconds+UnchainedHelper.savedVars.nextMarkerSeconds) * 1000  -- display next fight after 15 seconds
            UnchainedHelper.nextRound = 2
            UnchainedHelper.nextWave = 3
            if UnchainedHelper.savedVars.hintsInChatArena2 and (UnchainedHelper.savedVars.tankHints or UnchainedHelper.savedVars.dpsHints or UnchainedHelper.savedVars.healerHints) then
                d("UH2.2.2: dps Haj from front, ults")
            end
        end

    elseif s == 2 and r == 2 and w == 3 then

        UnchainedHelper.marker(92967,57153,63974, "chain", "1",false) -- spider
        UnchainedHelper.marker(88236,57144,62666, "chain", "2",true) -- spider
        UnchainedHelper.marker(88304,57154,63792, "chain", "3",true) -- spider

        UnchainedHelper.marker(89784,57152,61143, "elite", "4",false) -- beastmaster

        UnchainedHelper.marker(89653,57151,61676, "group", "",false) -- group

        if nextFight==0 then
            UnchainedHelper.eraseIconTime = GetGameTimeMilliseconds() + UnchainedHelper.savedVars.removeMarkerSeconds * 1000 -- remove icons after X seconds
            UnchainedHelper.drawNextFightIconTime= GetGameTimeMilliseconds() + (UnchainedHelper.savedVars.removeMarkerSeconds+UnchainedHelper.savedVars.nextMarkerSeconds) * 1000  -- display next fight after 15 seconds
            UnchainedHelper.nextRound = 3
            UnchainedHelper.nextWave = 1
        end

    elseif s == 2 and r == 3 and w == 1 then

        UnchainedHelper.marker(92967,57153,63974, "nochain", "1",false) -- hackwing
        UnchainedHelper.marker(88304,57154,63792, "nochain", "2",false) -- hackwing

        UnchainedHelper.marker(88345,57153,64110, "chain", "3",true) -- spider
        UnchainedHelper.marker(92962,57149,64405, "chain", "4",false) -- spider

        UnchainedHelper.marker(89784,57152,61143, "elite", "5",false) -- troll

        UnchainedHelper.marker(89653,57151,61676, "group", "",false) -- group

        if nextFight==0 then
            UnchainedHelper.eraseIconTime = GetGameTimeMilliseconds() + UnchainedHelper.savedVars.removeMarkerSeconds * 1000 -- remove icons after X seconds
            UnchainedHelper.drawNextFightIconTime= GetGameTimeMilliseconds() + (UnchainedHelper.savedVars.removeMarkerSeconds+UnchainedHelper.savedVars.nextMarkerSeconds) * 1000  -- display next fight after 15 seconds
            UnchainedHelper.nextRound = 3
            UnchainedHelper.nextWave = 2
        end

    elseif s == 2 and r == 3 and w == 2 then

        UnchainedHelper.marker(90086,57147,61117, "elite", "1",false) -- troll
        UnchainedHelper.marker(88345,57153,64110, "elite", "2",false) -- crocodile
        UnchainedHelper.marker(92962,57149,64405, "elite", "3",false) -- crocodile

        UnchainedHelper.marker(89653,57151,61676, "group", "",false) -- group

        if nextFight==0 then
            UnchainedHelper.eraseIconTime = GetGameTimeMilliseconds() + UnchainedHelper.savedVars.removeMarkerSeconds * 1000 -- remove icons after X seconds
            UnchainedHelper.drawNextFightIconTime= GetGameTimeMilliseconds() + (UnchainedHelper.savedVars.removeMarkerSeconds+UnchainedHelper.savedVars.nextMarkerSeconds) * 1000  -- display next fight after 15 seconds
            UnchainedHelper.nextRound = 3
            UnchainedHelper.nextWave = 3
        end


    elseif s == 2 and r == 3 and w == 3 then

        UnchainedHelper.marker(88236,57144,62666, "elite", "1",false) -- troll
        UnchainedHelper.marker(92896,57158,62884, "elite", "2",false) -- beastmaster

        UnchainedHelper.marker(90671,57145,63240, "group", "",false) -- group

        if nextFight==0 then
            UnchainedHelper.eraseIconTime = GetGameTimeMilliseconds() + UnchainedHelper.savedVars.removeMarkerSeconds * 1000 -- remove icons after X seconds
            UnchainedHelper.drawNextFightIconTime= GetGameTimeMilliseconds() + (UnchainedHelper.savedVars.removeMarkerSeconds+UnchainedHelper.savedVars.nextMarkerSeconds) * 1000  -- display next fight after 15 seconds
            UnchainedHelper.nextRound = 4
            UnchainedHelper.nextWave = 1
        end


    elseif s == 2 and r == 4 and w == 1 then

        UnchainedHelper.marker(90086,57147,61117, "chain", "1",false) -- spider
        UnchainedHelper.marker(88345,57153,64110, "chain", "2",true) -- spider
        UnchainedHelper.marker(92962,57149,64405, "chain", "3",false) -- Spider
        UnchainedHelper.marker(89784,57152,61143, "chain", "4",false) -- spider

        UnchainedHelper.marker(92896,57158,62884, "elite", "5",false) -- croc
        UnchainedHelper.marker(88236,57144,62666, "elite", "6",false) -- croc

        UnchainedHelper.marker(89653,57151,61676, "group", "",false) -- group

        if nextFight==0 then
            UnchainedHelper.eraseIconTime = GetGameTimeMilliseconds() + UnchainedHelper.savedVars.removeMarkerSeconds * 1000 -- remove icons after X seconds
            UnchainedHelper.drawNextFightIconTime= GetGameTimeMilliseconds() + (UnchainedHelper.savedVars.removeMarkerSeconds+UnchainedHelper.savedVars.nextMarkerSeconds) * 1000  -- display next fight after 15 seconds
            UnchainedHelper.nextRound = 4
            UnchainedHelper.nextWave = 2
        end

    elseif s == 2 and r == 4 and w == 2 then

        UnchainedHelper.marker(92967,57153,63974, "elite", "1",false) -- beastmaster
        UnchainedHelper.marker(90086,57147,61117, "elite", "2",false) -- wama
        UnchainedHelper.marker(88304,57154,63792, "elite", "3",false) -- beastmaster

        UnchainedHelper.marker(88345,57153,64110, "chain", "4",false) -- spider
        UnchainedHelper.marker(92962,57149,64405, "chain", "5",false) -- spider

        UnchainedHelper.marker(89784,57152,61143, "chain", "6",false) -- spider

        UnchainedHelper.marker(90578,57147,63146, "tank", "",false) -- MT

        UnchainedHelper.marker(89653,57151,61676, "group", "",false) -- group

        if nextFight==0 then
            UnchainedHelper.eraseIconTime = GetGameTimeMilliseconds() + UnchainedHelper.savedVars.removeMarkerSeconds * 1000 -- remove icons after X seconds
            UnchainedHelper.drawNextFightIconTime= GetGameTimeMilliseconds() + (UnchainedHelper.savedVars.removeMarkerSeconds+UnchainedHelper.savedVars.nextMarkerSeconds) * 1000  -- display next fight after 15 seconds
            UnchainedHelper.nextRound = 5
            UnchainedHelper.nextWave = 1
            if UnchainedHelper.savedVars.hintsInChatArena2 and (UnchainedHelper.savedVars.tankHints) then
                d("UH2.4.2: tank - no taunt wama, stack beastmasters in middle")
            end
            if UnchainedHelper.savedVars.hintsInChatArena2 and (UnchainedHelper.savedVars.dpsHints or UnchainedHelper.savedVars.healerHints) then
                d("UH2.4.2: dps kill wama, then join tank, no ultimates")
            end
        end

    elseif s == 2 and r == 5 and w == 1 then

        UnchainedHelper.marker(90143,57142,63344, "boss", "1",false) -- tames

        UnchainedHelper.marker(90162,57143,63171,  "tank", "",false) -- MT

        UnchainedHelper.marker(90140,57150,63755, "group", "",false) -- group

        if nextFight==0 then
            UnchainedHelper.eraseIconTime = GetGameTimeMilliseconds() + (UnchainedHelper.savedVars.removeMarkerSeconds/2) * 1000 -- remove icons after X seconds

            UnchainedHelper.drawNextFightIconTime= GetGameTimeMilliseconds() + (UnchainedHelper.savedVars.removeMarkerSeconds+UnchainedHelper.savedVars.nextMarkerSeconds) * 1000  -- display next fight after 15 seconds

            UnchainedHelper.nextStage = 3
            UnchainedHelper.nextRound = 1
            UnchainedHelper.nextWave = 1

        end

    elseif s == 3 and r == 1 and w == 1 then

        UnchainedHelper.marker(97750,53899,47033, "nochain", "1",false) -- Bloodfiend
        UnchainedHelper.marker(96204,53905,47039, "nochain", "2",false) -- Bloodfiend

        UnchainedHelper.marker(97440,53909,51627, "nochain", "3",false) -- Bloodfiend
        UnchainedHelper.marker(96027,53908,51601, "nochain", "4",false) -- Bloodfiend

        UnchainedHelper.marker(99234,53909,49000, "chain", "5",true) -- Cold Mage

        UnchainedHelper.marker(97037,53906,49474, "group", "",false) -- group

        if nextFight==0 then
            UnchainedHelper.eraseIconTime = GetGameTimeMilliseconds() + UnchainedHelper.savedVars.removeMarkerSeconds * 1000 -- remove icons after X seconds
            UnchainedHelper.drawNextFightIconTime= GetGameTimeMilliseconds() + (UnchainedHelper.savedVars.removeMarkerSeconds+UnchainedHelper.savedVars.nextMarkerSeconds) * 1000  -- display next fight after 15 seconds
            UnchainedHelper.nextRound = 1
            UnchainedHelper.nextWave = 2
        end
    elseif s == 3 and r == 1 and w == 2 then

        UnchainedHelper.marker(99271,53908,48506, "chain", "1",true) -- Infuser
        UnchainedHelper.marker(96599,53917,47065, "chain", "2",true) -- Infuser
        UnchainedHelper.marker(96337,53916,51631, "chain", "3",true) -- Infuser

        UnchainedHelper.marker(97037,53906,49474, "group", "",false) -- group


        if nextFight==0 then
            UnchainedHelper.eraseIconTime = GetGameTimeMilliseconds() + UnchainedHelper.savedVars.removeMarkerSeconds * 1000 -- remove icons after X seconds
            UnchainedHelper.drawNextFightIconTime= GetGameTimeMilliseconds() + (UnchainedHelper.savedVars.removeMarkerSeconds+UnchainedHelper.savedVars.nextMarkerSeconds) * 1000  -- display next fight after 15 seconds
            UnchainedHelper.nextRound = 1
            UnchainedHelper.nextWave = 3
        end

    elseif s == 3 and r == 1 and w == 3 then

        UnchainedHelper.marker(96204,53905,47039, "chain", "1",true) -- Infuserws
        UnchainedHelper.marker(96027,53908,51601, "chain", "2",true) -- Infuser

        UnchainedHelper.marker(99234,53909,49000, "elite", "3",false) -- Gargoyle



        UnchainedHelper.marker(97037,53906,49474, "group", "",false) -- group


        if nextFight==0 then
            UnchainedHelper.eraseIconTime = GetGameTimeMilliseconds() + UnchainedHelper.savedVars.removeMarkerSeconds * 1000 -- remove icons after X seconds
            UnchainedHelper.drawNextFightIconTime= GetGameTimeMilliseconds() + (UnchainedHelper.savedVars.removeMarkerSeconds+UnchainedHelper.savedVars.nextMarkerSeconds) * 1000  -- display next fight after 15 seconds
            UnchainedHelper.nextRound = 2
            UnchainedHelper.nextWave = 1


        end

    elseif s == 3 and r == 2 and w == 1 then

        UnchainedHelper.marker(97698,53898,47113, "nochain", "1",false) -- bloodfiend
        UnchainedHelper.marker(96204,53905,47039, "nochain", "2",false) -- bloodfiend
        UnchainedHelper.marker(99234,53909,49000, "nochain", "3",false) -- bloodfiend
        UnchainedHelper.marker(97440,53909,51627, "nochain", "4",false) -- bloodfiend
        UnchainedHelper.marker(96027,53908,51601, "nochain", "5",false) -- bloodfiend
        UnchainedHelper.marker(99271,53908,48506, "nochain", "6",false) -- bloodfiend

        UnchainedHelper.marker(96599,53917,47065, "chain", "7",true) -- Infuser
        UnchainedHelper.marker(96337,53916,51631, "chain", "8",true) -- INfuser

        UnchainedHelper.marker(97037,53906,49474, "group", "",false) -- group


        if nextFight==0 then
            UnchainedHelper.eraseIconTime = GetGameTimeMilliseconds() + UnchainedHelper.savedVars.removeMarkerSeconds * 1000 -- remove icons after X seconds
            UnchainedHelper.drawNextFightIconTime= GetGameTimeMilliseconds() + (UnchainedHelper.savedVars.removeMarkerSeconds+UnchainedHelper.savedVars.nextMarkerSeconds) * 1000  -- display next fight after 15 seconds
            UnchainedHelper.nextRound = 2
            UnchainedHelper.nextWave = 2
        end

    elseif s == 3 and r == 2 and w == 2 then

        UnchainedHelper.marker(96599,53917,47065, "chain", "1",true) -- cold mage
        UnchainedHelper.marker(96337,53916,51631, "chain", "2",true) -- cold mage

        UnchainedHelper.marker(97037,53906,49474, "group", "",false) -- group


        if nextFight==0 then
            UnchainedHelper.eraseIconTime = GetGameTimeMilliseconds() + UnchainedHelper.savedVars.removeMarkerSeconds * 1000 -- remove icons after X seconds
            UnchainedHelper.drawNextFightIconTime= GetGameTimeMilliseconds() + (UnchainedHelper.savedVars.removeMarkerSeconds+UnchainedHelper.savedVars.nextMarkerSeconds) * 1000  -- display next fight after 15 seconds
            UnchainedHelper.nextRound = 2
            UnchainedHelper.nextWave = 3
        end

    elseif s == 3 and r == 2 and w == 3 then

        UnchainedHelper.marker(97698,53898,47113, "elite", "1",false) -- gargoyle

        UnchainedHelper.marker(97440,53909,51627, "nochain", "2",false) -- bat
        UnchainedHelper.marker(96027,53908,51601, "nochain", "3",false) -- bat

        UnchainedHelper.marker(97037,53906,49474, "group", "",false) -- group
        UnchainedHelper.marker(97694,53907,47613, "group", "",false) -- group

        if nextFight==0 then
            UnchainedHelper.eraseIconTime = GetGameTimeMilliseconds() + UnchainedHelper.savedVars.removeMarkerSeconds * 1000 -- remove icons after X seconds
            UnchainedHelper.drawNextFightIconTime= GetGameTimeMilliseconds() + (UnchainedHelper.savedVars.removeMarkerSeconds+UnchainedHelper.savedVars.nextMarkerSeconds) * 1000  -- display next fight after 15 seconds
            UnchainedHelper.nextRound = 3
            UnchainedHelper.nextWave = 1
            if UnchainedHelper.savedVars.hintsInChatArena3 and (UnchainedHelper.savedVars.tankHints or UnchainedHelper.savedVars.dpsHints or UnchainedHelper.savedVars.healerHints) then
                d("UH:3.2.3: Gargoyle leave AOE under your feet, stay out of combat area until AOE's drop then move to stack locations. This strat repeats in arena 3")
            end
        end


    elseif s == 3 and r == 3 and w == 1 then

        UnchainedHelper.marker(97698,53898,47113, "chain", "1",true) -- cold mage
        UnchainedHelper.marker(99234,53909,49000, "chain", "2",true) -- infuser
        UnchainedHelper.marker(96027,53908,51601, "chain", "3",false) -- cold mage
        UnchainedHelper.marker(96599,53917,47065, "chain", "4",true) -- infuser

        UnchainedHelper.marker(97037,53906,49474, "group", "",false) -- group


        if nextFight==0 then
            UnchainedHelper.eraseIconTime = GetGameTimeMilliseconds() + UnchainedHelper.savedVars.removeMarkerSeconds * 1000 -- remove icons after X seconds
            UnchainedHelper.drawNextFightIconTime= GetGameTimeMilliseconds() + (UnchainedHelper.savedVars.removeMarkerSeconds+UnchainedHelper.savedVars.nextMarkerSeconds) * 1000  -- display next fight after 15 seconds
            UnchainedHelper.nextRound = 3
            UnchainedHelper.nextWave = 2
        end
    elseif s == 3 and r == 3 and w == 2 then

        UnchainedHelper.marker(99271,53908,48506, "elite", "6",false) -- Gargoyle

        if UnchainedHelper.savedVars.highDps332 then
            -- note: techically these sawns are part of 3.3.3 however with high dps they spawn almost at the same time as 3.3.2
            UnchainedHelper.marker(97698,53898,47113, "chain", "1",true) -- cold mage
            UnchainedHelper.marker(97440,53909,51627, "chain", "2",true) -- coldmage
            UnchainedHelper.marker(96599,53917,47065, "chain", "3",true) -- infuser

            UnchainedHelper.marker(96204,53905,47039, "nochain", "4",false) -- bloodfiend
            UnchainedHelper.marker(99234,53909,49000, "nochain", "5",false) -- bloodfiend
            UnchainedHelper.marker(96027,53908,51601, "nochain", "6",false) -- bloodfiend
        end

        if nextFight==0 then
            UnchainedHelper.eraseIconTime = GetGameTimeMilliseconds() + UnchainedHelper.savedVars.removeMarkerSeconds * 1000 -- remove icons after X seconds
            UnchainedHelper.drawNextFightIconTime= GetGameTimeMilliseconds() + (UnchainedHelper.savedVars.removeMarkerSeconds+UnchainedHelper.savedVars.nextMarkerSeconds) * 1000  -- display next fight after 15 seconds
            UnchainedHelper.nextRound = 3
            UnchainedHelper.nextWave = 3

        end

    elseif s == 3 and r == 3 and w == 3 then

        UnchainedHelper.marker(97698,53898,47113, "chain", "1",true) -- cold mage
        UnchainedHelper.marker(97440,53909,51627, "chain", "2",true) -- coldmage
        UnchainedHelper.marker(96599,53917,47065, "chain", "3",true) -- infuser

        UnchainedHelper.marker(96204,53905,47039, "nochain", "4",false) -- bloodfiend
        UnchainedHelper.marker(99234,53909,49000, "nochain", "5",false) -- bloodfiend
        UnchainedHelper.marker(96027,53908,51601, "nochain", "6",false) -- bloodfiend



        UnchainedHelper.marker(97037,53906,49474, "group", "",false) -- group


        if nextFight==0 then
            UnchainedHelper.eraseIconTime = GetGameTimeMilliseconds() + UnchainedHelper.savedVars.removeMarkerSeconds * 1000 -- remove icons after X seconds
            UnchainedHelper.drawNextFightIconTime= GetGameTimeMilliseconds() + (UnchainedHelper.savedVars.removeMarkerSeconds+UnchainedHelper.savedVars.nextMarkerSeconds) * 1000  -- display next fight after 15 seconds
            UnchainedHelper.nextRound = 4
            UnchainedHelper.nextWave = 1
        end



    elseif s == 3 and r == 4 and w == 1 then

        UnchainedHelper.marker(96204,53905,47039, "chain", "1",true) -- Infuser
        UnchainedHelper.marker(99234,53909,49000, "chain", "2",true) -- Infuser
        UnchainedHelper.marker(97440,53909,51627, "chain", "3",true) -- Infuser
        UnchainedHelper.marker(96027,53908,51601, "chain", "4",false) -- Infuser

        UnchainedHelper.marker(97698,53898,47113, "nochain", "5",false) -- Bat
        UnchainedHelper.marker(99271,53908,48506, "nochain", "6",false) -- Bloodfiend
        UnchainedHelper.marker(96599,53917,47065, "nochain", "7",false) -- Bat
        UnchainedHelper.marker(96337,53916,51631, "nochain", "8",false) -- Bloodfiend

        UnchainedHelper.marker(97037,53906,49474, "group", "",false) -- group


        if nextFight==0 then
            UnchainedHelper.eraseIconTime = GetGameTimeMilliseconds() + UnchainedHelper.savedVars.removeMarkerSeconds * 1000 -- remove icons after X seconds
            UnchainedHelper.drawNextFightIconTime= GetGameTimeMilliseconds() + (UnchainedHelper.savedVars.removeMarkerSeconds+UnchainedHelper.savedVars.nextMarkerSeconds) * 1000  -- display next fight after 15 seconds
            UnchainedHelper.nextRound = 4
            UnchainedHelper.nextWave = 2
            if UnchainedHelper.savedVars.hintsInChatArena3 and (UnchainedHelper.savedVars.tankHints or UnchainedHelper.savedVars.dpsHints or UnchainedHelper.savedVars.healerHints) then
                d("UH:3.4.1: dps AOE 4 Infuser stack, ulti, bash")
            end
        end


    elseif s == 3 and r == 4 and w == 2 then

        UnchainedHelper.marker(99271,53908,48506, "chain", "1",true) -- cold mage
        UnchainedHelper.marker(96599,53917,47065, "chain", "2",true) -- cold mage

        UnchainedHelper.marker(97037,53906,49474, "group", "",false) -- group

        if nextFight==0 then
            UnchainedHelper.eraseIconTime = GetGameTimeMilliseconds() + UnchainedHelper.savedVars.removeMarkerSeconds * 1000 -- remove icons after X seconds
            UnchainedHelper.drawNextFightIconTime= GetGameTimeMilliseconds() + (UnchainedHelper.savedVars.removeMarkerSeconds+UnchainedHelper.savedVars.nextMarkerSeconds) * 1000  -- display next fight after 15 seconds
            UnchainedHelper.nextRound = 4
            UnchainedHelper.nextWave = 3
        end


    elseif s == 3 and r == 4 and w == 3 then


        UnchainedHelper.marker(96204,53905,47039, "elite", "1",false) -- gargoyle
        UnchainedHelper.marker(97440,53909,51627, "elite", "2",false) -- gargoyle

        UnchainedHelper.marker(96754,53893,47759, "group", "",false) -- group
        UnchainedHelper.marker(97037,53906,49474, "group", "",false) -- group

        if nextFight==0 then
            UnchainedHelper.eraseIconTime = GetGameTimeMilliseconds() + UnchainedHelper.savedVars.removeMarkerSeconds * 1000 -- remove icons after X seconds
            UnchainedHelper.drawNextFightIconTime= GetGameTimeMilliseconds() + (UnchainedHelper.savedVars.removeMarkerSeconds+UnchainedHelper.savedVars.nextMarkerSeconds) * 1000  -- display next fight after 15 seconds
            UnchainedHelper.nextRound = 5
            UnchainedHelper.nextWave = 1
            if UnchainedHelper.savedVars.hintsInChatArena3 and (UnchainedHelper.savedVars.tankHints or UnchainedHelper.savedVars.dpsHints or UnchainedHelper.savedVars.healerHints) then
                d("UG3.4.3: charge left gargoyle after AOE drops, no big ult")
            end
        end


    elseif s == 3 and r == 5 and w == 1 then

        UnchainedHelper.marker(97038,53900,49381, "boss", "1",false) -- lady minara

        UnchainedHelper.marker(97471,53903,49410, "tank", "",false) -- group

        UnchainedHelper.marker(96759,53912,49394, "group", "",false) -- group


        if nextFight==0 then
            UnchainedHelper.eraseIconTime = GetGameTimeMilliseconds() + (UnchainedHelper.savedVars.removeMarkerSeconds/2) * 1000 -- remove icons after X seconds

            UnchainedHelper.drawNextFightIconTime= GetGameTimeMilliseconds() + (UnchainedHelper.savedVars.removeMarkerSeconds+UnchainedHelper.savedVars.nextMarkerSeconds) * 1000  -- display next fight after 15 seconds

            UnchainedHelper.nextStage = 4
            UnchainedHelper.nextRound = 1
            UnchainedHelper.nextWave = 1

            if UnchainedHelper.savedVars.hintsInChatArena3 and (UnchainedHelper.savedVars.tankHints) then
                d("UG3.5.1: tank take swarm out of center then return directly to stack, turn Minara around quickly as she cleaves")
                d("UG3.5.1: tank chaining adds in priority over colosus taunt")
            end
            if UnchainedHelper.savedVars.hintsInChatArena3 and (UnchainedHelper.savedVars.tankHints or UnchainedHelper.savedVars.dpsHints or UnchainedHelper.savedVars.healerHints) then
                d("UG3.5.1: dps help bash Minara, dodge colosus heavy and focus, save ultimates for the moment the 3rd colosus dies (or nearly dead), burn ~35% to 0 before 4th colosus")
            end
        end
    elseif s == 4 and r == 1 and w == 1 then

        UnchainedHelper.marker(106159,50675,38636, "nochain", "1",false) -- footsoldier
        UnchainedHelper.marker(110637,50693,38991, "nochain", "2",false) -- foot

        UnchainedHelper.marker(106210,50675,37042, "chain", "3",true) -- spider

        UnchainedHelper.marker(110767,50694,37519, "chain", "4",true) -- spider

        UnchainedHelper.marker(108147,50695,35527, "elite", "5",false) -- cleaver

        UnchainedHelper.marker(108360,50675,36934, "group", "",false) -- group

        if nextFight==0 then
            UnchainedHelper.eraseIconTime = GetGameTimeMilliseconds() + UnchainedHelper.savedVars.removeMarkerSeconds * 1000 -- remove icons after X seconds
            UnchainedHelper.drawNextFightIconTime= GetGameTimeMilliseconds() + (UnchainedHelper.savedVars.removeMarkerSeconds+UnchainedHelper.savedVars.nextMarkerSeconds) * 1000  -- display next fight after 15 seconds
            UnchainedHelper.nextRound = 1
            UnchainedHelper.nextWave = 2
        end

    elseif s == 4 and r == 1 and w == 2 then


        UnchainedHelper.marker(110767,50694,37519, "chain", "1",false) -- Infuser

        UnchainedHelper.marker(107711,50682,35435, "nochain", "2",false) -- Crocodile

        UnchainedHelper.marker(110684,50676,38578, "elite", "3",false) -- Incenerator
        UnchainedHelper.marker(106222,50677,38148, "elite", "4",false) -- Incenerator

        UnchainedHelper.marker(109838,50675,38169, "tank", "",false) -- tank

        UnchainedHelper.marker(106826,50675,38114, "group", "",false) -- group


        if nextFight==0 then
            UnchainedHelper.eraseIconTime = GetGameTimeMilliseconds() + UnchainedHelper.savedVars.removeMarkerSeconds * 1000 -- remove icons after X seconds
            UnchainedHelper.drawNextFightIconTime= GetGameTimeMilliseconds() + (UnchainedHelper.savedVars.removeMarkerSeconds+UnchainedHelper.savedVars.nextMarkerSeconds) * 1000  -- display next fight after 15 seconds
            UnchainedHelper.nextRound = 1
            UnchainedHelper.nextWave = 3
        end


    elseif s == 4 and r == 1 and w == 3 then

        UnchainedHelper.marker(106210,50675,37042, "chain", "1",true) -- Hover

        UnchainedHelper.marker(110767,50694,37519, "chain", "2",true) -- Horver

        UnchainedHelper.marker(110684,50676,38578, "nochain", "3",false) -- Bloodfiend
        UnchainedHelper.marker(106222,50677,38148, "nochain", "4",false) -- Bloodfiend

        UnchainedHelper.marker(108147,50695,35527, "boss", "5",false) -- Beastmaster

        UnchainedHelper.marker(108369,50675,37029, "group", "",false) -- group


        if nextFight==0 then
            UnchainedHelper.eraseIconTime = GetGameTimeMilliseconds() + UnchainedHelper.savedVars.removeMarkerSeconds * 1000 -- remove icons after X seconds
            UnchainedHelper.drawNextFightIconTime= GetGameTimeMilliseconds() + (UnchainedHelper.savedVars.removeMarkerSeconds+UnchainedHelper.savedVars.nextMarkerSeconds) * 1000  -- display next fight after 15 seconds
            UnchainedHelper.nextRound = 2
            UnchainedHelper.nextWave = 1
        end

    elseif s == 4 and r == 2 and w == 1 then


        UnchainedHelper.marker(106210,50675,37042, "nochain", "1",false) -- archer

        UnchainedHelper.marker(110767,50694,37519, "nochain", "2",false) -- archer

        UnchainedHelper.marker(108147,50695,35527, "elite", "3",false) -- cleaver
        UnchainedHelper.marker(106159,50675,38636, "elite", "4",false) -- incinerator

        UnchainedHelper.marker(108638,50675,37960, "tank", "",false) -- tank

        UnchainedHelper.marker(106807,50675,38642, "group", "",false) -- group


        if nextFight==0 then
            UnchainedHelper.eraseIconTime = GetGameTimeMilliseconds() + UnchainedHelper.savedVars.removeMarkerSeconds * 1000 -- remove icons after X seconds
            UnchainedHelper.drawNextFightIconTime= GetGameTimeMilliseconds() + (UnchainedHelper.savedVars.removeMarkerSeconds+UnchainedHelper.savedVars.nextMarkerSeconds) * 1000  -- display next fight after 15 seconds
            UnchainedHelper.nextRound = 2
            UnchainedHelper.nextWave = 2
            if UnchainedHelper.savedVars.hintsInChatArena4 and (UnchainedHelper.savedVars.tankHints) then
                d("UG4.2.1: tank stay mid, taunt archers, cleaver but do not chain")
            end
            if UnchainedHelper.savedVars.hintsInChatArena4 and (UnchainedHelper.savedVars.tankHints or UnchainedHelper.savedVars.dpsHints) then
                d("UG4.2.1: dps single target Mage, then single target cleaver avoid archers")
            end
        end

    elseif s == 4 and r == 2 and w == 2 then

        UnchainedHelper.marker(106159,50675,38636, "nochain", "1",false) -- footsoldier
        UnchainedHelper.marker(108147,50695,35527, "nochain", "2",false) -- footsoldier

        UnchainedHelper.marker(107711,50682,35435, "nochain", "3",true) -- archer

        UnchainedHelper.marker(110767,50694,37519, "elite", "4",false) -- dreadknight

        UnchainedHelper.marker(108656,50675,37895, "group", "",false) -- group


        if nextFight==0 then
            UnchainedHelper.eraseIconTime = GetGameTimeMilliseconds() + UnchainedHelper.savedVars.removeMarkerSeconds * 1000 -- remove icons after X seconds
            UnchainedHelper.drawNextFightIconTime= GetGameTimeMilliseconds() + (UnchainedHelper.savedVars.removeMarkerSeconds+UnchainedHelper.savedVars.nextMarkerSeconds) * 1000  -- display next fight after 15 seconds
            UnchainedHelper.nextRound = 2
            UnchainedHelper.nextWave = 3
            if UnchainedHelper.savedVars.hintsInChatArena4 and (UnchainedHelper.savedVars.tankHints) then
                d("UG4.2.2: taunt dreadnight and footsoldiers as possible, wait for dreadknight to be around 50% to chain in archers")
            end
            if UnchainedHelper.savedVars.hintsInChatArena4 and (UnchainedHelper.savedVars.tankHints or UnchainedHelper.savedVars.dpsHints or UnchainedHelper.savedVars.healerHints) then
                d("UG4.2.2: dps/tank - goal is to kill the dreadknight and archers at the same time as the archer deaths triggers the boss spawn")
            end
        end
    elseif s == 4 and r == 2 and w == 3 then

        UnchainedHelper.marker(106159,50675,38636, "elite", "1",false) -- incinerator

        UnchainedHelper.marker(108484,50676,37765,"boss", "2",false) -- boss spawn

        UnchainedHelper.marker(108737,50675,37764, "group", "",false) -- three
        UnchainedHelper.marker(108319,50675,37783, "group", "",false) -- four
        UnchainedHelper.marker(108494,50675,37944, "group", "",false) -- group

        UnchainedHelper.marker(110684,50676,38578, "elite", "3",false) -- incinerator

        if UnchainedHelper.savedVars.tankPosition then
        UnchainedHelper.marker(108472,50675,37441, "tank", "",false) -- tank
        end


        if nextFight==0 then
            UnchainedHelper.eraseIconTime = GetGameTimeMilliseconds() + (UnchainedHelper.savedVars.removeMarkerSeconds/2) * 1000 -- remove icons after X seconds
            UnchainedHelper.drawNextFightIconTime= GetGameTimeMilliseconds() + (UnchainedHelper.savedVars.removeMarkerSeconds+UnchainedHelper.savedVars.nextMarkerSeconds) * 1000  -- display next fight after 15 seconds
            UnchainedHelper.nextRound = 3
            UnchainedHelper.nextWave = 1
            if UnchainedHelper.savedVars.hintsInChatArena4 and (UnchainedHelper.savedVars.tankHints or UnchainedHelper.savedVars.dpsHints or UnchainedHelper.savedVars.healerHints) then
                d("UH4.2.3: strat1: tank or healer stand facing both mages and interrupt both mages, until boss dies")
                d("UH4.2.3: strat2: dps burn boss at spawn fast, healer heals thru the mage channels")
                d("UH4.2.3: strat3: tank bring boss to right mage, where dps + tank kill it, while healer goes to left mage and bashes")
                d("UH4.2.3: strat4: healer taunts mages and drags them over the boss spawn where it dies")
            end
        end


    elseif s == 4 and r == 3 and w == 1 then

        UnchainedHelper.marker(106159,50675,38636, "nochain", "1",false) -- hackwing
        UnchainedHelper.marker(106210,50675,37042, "nochain", "2",false) -- hackwing

        UnchainedHelper.marker(110767,50694,37519, "nochain", "3",false) -- hackwing
        UnchainedHelper.marker(110637,50693,38991, "nochain", "4",false) -- hackwing

        UnchainedHelper.marker(108147,50695,35527, "elite", "5",false) -- beastmaster



        UnchainedHelper.marker(108375,50675,36853, "group", "",false) -- group


        if nextFight==0 then
            UnchainedHelper.eraseIconTime = GetGameTimeMilliseconds() + UnchainedHelper.savedVars.removeMarkerSeconds * 1000 -- remove icons after X seconds
            UnchainedHelper.drawNextFightIconTime= GetGameTimeMilliseconds() + (UnchainedHelper.savedVars.removeMarkerSeconds+UnchainedHelper.savedVars.nextMarkerSeconds) * 1000  -- display next fight after 15 seconds
            UnchainedHelper.nextRound = 3
            UnchainedHelper.nextWave = 2
        end
    elseif s == 4 and r == 3 and w == 2 then


        UnchainedHelper.marker(108147,50695,35527, "chain", "1",true) -- spider
        UnchainedHelper.marker(110767,50694,37519, "chain", "2",false) -- spider
        UnchainedHelper.marker(110637,50693,38991, "chain", "3",false) -- spider
        UnchainedHelper.marker(107711,50682,35435, "chain", "4",true) -- spider

        UnchainedHelper.marker(106159,50675,38636, "elite", "5",false) -- Haj

        UnchainedHelper.marker(108656,50675,37895, "group", "",false) -- group


        if nextFight==0 then
            UnchainedHelper.eraseIconTime = GetGameTimeMilliseconds() + UnchainedHelper.savedVars.removeMarkerSeconds * 1000 -- remove icons after X seconds
            UnchainedHelper.drawNextFightIconTime= GetGameTimeMilliseconds() + (UnchainedHelper.savedVars.removeMarkerSeconds+UnchainedHelper.savedVars.nextMarkerSeconds) * 1000  -- display next fight after 15 seconds
            UnchainedHelper.nextRound = 3
            UnchainedHelper.nextWave = 3
            if UnchainedHelper.savedVars.hintsInChatArena4 and (UnchainedHelper.savedVars.tankHints or UnchainedHelper.savedVars.dpsHints or UnchainedHelper.savedVars.healerHints) then
                d("UH4.3.2: dps burn Haj, if ult wait for charge, face Haj for 50% more damage")
            end
        end
    elseif s == 4 and r == 3 and w == 3 then

        UnchainedHelper.marker(108525,50675,37765, "boss", "1",false) -- tames

        UnchainedHelper.marker(108147,50695,35527, "nochain", "2",false) -- crocodile
        UnchainedHelper.marker(110684,50676,38578, "nochain", "3",false) -- crocodile

        UnchainedHelper.marker(108491,50675,37475,  "tank", "",false) -- tank

        UnchainedHelper.marker(108514,50675,37902, "group", "",false) -- group


        if nextFight==0 then
            UnchainedHelper.eraseIconTime = GetGameTimeMilliseconds() + (UnchainedHelper.savedVars.removeMarkerSeconds/2) * 1000 -- remove icons after X seconds
            UnchainedHelper.drawNextFightIconTime= GetGameTimeMilliseconds() + (UnchainedHelper.savedVars.removeMarkerSeconds+UnchainedHelper.savedVars.nextMarkerSeconds) * 1000  -- display next fight after 15 seconds
            UnchainedHelper.nextRound = 4
            UnchainedHelper.nextWave = 1
            if UnchainedHelper.savedVars.hintsInChatArena4 and (UnchainedHelper.savedVars.dpsHints or UnchainedHelper.savedVars.healerHints) then
                d("UH4.3.2: dps burn tames ignore all others")
            end
        end



    elseif s == 4 and r == 4 and w == 1 then

        UnchainedHelper.marker(108147,50695,35527, "chain", "1",true) -- cold mage

        UnchainedHelper.marker(106159,50675,38636, "nochain", "2",false) -- bloodfiend
        UnchainedHelper.marker(106210,50675,37042, "nochain", "3",false) -- bat

        UnchainedHelper.marker(110767,50694,37519, "nochain", "4",false) -- bat
        UnchainedHelper.marker(110637,50693,38991, "nochain", "5",false) -- bloodfiend

        UnchainedHelper.marker(108656,50675,37895, "group", "",false) -- group


        if nextFight==0 then
            UnchainedHelper.eraseIconTime = GetGameTimeMilliseconds() + UnchainedHelper.savedVars.removeMarkerSeconds * 1000 -- remove icons after X seconds
            UnchainedHelper.drawNextFightIconTime= GetGameTimeMilliseconds() + (UnchainedHelper.savedVars.removeMarkerSeconds+UnchainedHelper.savedVars.nextMarkerSeconds) * 1000  -- display next fight after 15 seconds
            UnchainedHelper.nextRound = 4
            UnchainedHelper.nextWave = 2
        end
    elseif s == 4 and r == 4 and w == 2 then

        UnchainedHelper.marker(106210,50675,37042, "chain", "1",true) -- Infuser
        UnchainedHelper.marker(108147,50695,35527, "chain", "2",true) -- Infuser

        UnchainedHelper.marker(110637,50693,38991, "elite", "3",false) -- gargoyle

        UnchainedHelper.marker(108656,50675,37895, "group", "",false) -- group


        if nextFight==0 then
            UnchainedHelper.eraseIconTime = GetGameTimeMilliseconds() + UnchainedHelper.savedVars.removeMarkerSeconds * 1000 -- remove icons after X seconds
            UnchainedHelper.drawNextFightIconTime= GetGameTimeMilliseconds() + (UnchainedHelper.savedVars.removeMarkerSeconds+UnchainedHelper.savedVars.nextMarkerSeconds) * 1000  -- display next fight after 15 seconds
            UnchainedHelper.nextRound = 4
            UnchainedHelper.nextWave = 3
        end
    elseif s == 4 and r == 4 and w == 3 then

        UnchainedHelper.marker(106159,50675,38636, "chain", "1",true) -- infuser

        UnchainedHelper.marker(110637,50693,38991, "chain", "2",true) -- coldmage

        UnchainedHelper.marker(108525,50675,37765, "elite", "3",false) -- minara

        UnchainedHelper.marker(108491,50675,37475,  "tank", "",false) -- tank

        UnchainedHelper.marker(108514,50675,37902, "group", "",false) -- group



        if nextFight==0 then
            UnchainedHelper.eraseIconTime = GetGameTimeMilliseconds() + UnchainedHelper.savedVars.removeMarkerSeconds * 1000 -- remove icons after X seconds
            UnchainedHelper.drawNextFightIconTime= GetGameTimeMilliseconds() + (UnchainedHelper.savedVars.removeMarkerSeconds+UnchainedHelper.savedVars.nextMarkerSeconds) * 1000  -- display next fight after 15 seconds
            UnchainedHelper.nextRound = 5
            UnchainedHelper.nextWave = 1
            if UnchainedHelper.savedVars.hintsInChatArena4 and (UnchainedHelper.savedVars.tankHints or UnchainedHelper.savedVars.dpsHints or UnchainedHelper.savedVars.healerHints) then
                d("UH4.4.3: tank chain in adds, dps burn Minara")
            end
        end

   elseif s == 4 and r == 5 and w == 1 then

        UnchainedHelper.marker(108126,50675,37531,"boss", "1",false) -- boss spawn

        UnchainedHelper.marker(107872,50675,37583, "group", "",false) -- group

        UnchainedHelper.marker(109218,50675,37836, "tank", "",false) -- tank



        if nextFight==0 then
            UnchainedHelper.eraseIconTime = GetGameTimeMilliseconds() + (UnchainedHelper.savedVars.removeMarkerSeconds/2) * 1000 -- remove icons after X seconds
            UnchainedHelper.drawNextFightIconTime= GetGameTimeMilliseconds() + (UnchainedHelper.savedVars.removeMarkerSeconds+UnchainedHelper.savedVars.nextMarkerSeconds) * 1000  -- display next fight after 15 seconds
            UnchainedHelper.nextRound = 5
            UnchainedHelper.nextWave = 2
            if UnchainedHelper.savedVars.hintsInChatArena4 and (UnchainedHelper.savedVars.tankHints) then
                d("UH4.5.1: tank move boss 1 to next to Tames spawm")
            end
            if UnchainedHelper.savedVars.hintsInChatArena4 and (UnchainedHelper.savedVars.dpsHints) then
                d("UH4.5.1: dps Battlemage such that Tames will be in AOE")
            end
        end
   elseif s == 4 and r == 5 and w == 2 then

        UnchainedHelper.marker(109032,50675,37540,"boss", "",false) -- tames spawn


        if nextFight==0 then
            UnchainedHelper.eraseIconTime = GetGameTimeMilliseconds() + (UnchainedHelper.savedVars.removeMarkerSeconds/2) * 1000 -- remove icons after X seconds
            UnchainedHelper.drawNextFightIconTime= GetGameTimeMilliseconds() + (UnchainedHelper.savedVars.removeMarkerSeconds+UnchainedHelper.savedVars.nextMarkerSeconds) * 1000  -- display next fight after 15 seconds
            UnchainedHelper.nextRound = 5
            UnchainedHelper.nextWave = 3
            if UnchainedHelper.savedVars.hintsInChatArena4 and (UnchainedHelper.savedVars.tankHints) then
                d("UH4.5.2: tank try to hold adds mid, if possible face Haj away from group")
            end
            if UnchainedHelper.savedVars.hintsInChatArena4 and (UnchainedHelper.savedVars.tankHints or UnchainedHelper.savedVars.dpsHints or UnchainedHelper.savedVars.healerHints) then
                d("UH4.5.2: dps on Tames spawn tab target, all ultimates, cleave Battlemage before second meteor")
            end
        end
   elseif s == 4 and r == 5 and w == 3 then

        UnchainedHelper.marker(108524,50675,37267,"boss", "",false) -- minara spawn



        if nextFight==0 then
            UnchainedHelper.eraseIconTime = GetGameTimeMilliseconds() + (UnchainedHelper.savedVars.removeMarkerSeconds/2) * 1000 -- remove icons after X seconds

            UnchainedHelper.drawNextFightIconTime= GetGameTimeMilliseconds() + (UnchainedHelper.savedVars.removeMarkerSeconds+UnchainedHelper.savedVars.nextMarkerSeconds) * 1000  -- display next fight after 15 seconds

            UnchainedHelper.nextStage = 5
            UnchainedHelper.nextRound = 1
            UnchainedHelper.nextWave = 1


            if UnchainedHelper.savedVars.hintsInChatArena4 and (UnchainedHelper.savedVars.tankHints) then
                d("UH4.5.3: tank taunt Minara, hopefully your dps will be done with Tames soon")
                d("UH4.5.3: tank chain Minara's adds, prevent Minara from spawning colosus")
            end
        end


   elseif s == 5 and r == 1 and w == 1 then

        UnchainedHelper.marker(96253,48130,32732, "chain", "1",true) -- convict
        UnchainedHelper.marker(96371,48125,28909, "chain", "2",true) -- convict

        UnchainedHelper.marker(95348,48132,32684, "nochain", "3",false) -- prisoner
        UnchainedHelper.marker(95566,48112,28918, "nochain", "4",false) -- prisoner



        UnchainedHelper.marker(95631,48088,30679, "tank", "",false) -- group

        if nextFight==0 then
            UnchainedHelper.eraseIconTime = GetGameTimeMilliseconds() + UnchainedHelper.savedVars.removeMarkerSeconds * 1000 -- remove icons after X seconds
            UnchainedHelper.drawNextFightIconTime= GetGameTimeMilliseconds() + (UnchainedHelper.savedVars.removeMarkerSeconds+UnchainedHelper.savedVars.nextMarkerSeconds) * 1000  -- display next fight after 15 seconds
            UnchainedHelper.nextRound = 1
            UnchainedHelper.nextWave = 2
            if UnchainedHelper.savedVars.hintsInChatArena5 and (UnchainedHelper.savedVars.tankHints) then
                d("UH5.1.1: taunt prisoner x2, use chain on convicts as they channel to interrupt x2 (this strat repeats)")
            end

        end


   elseif s == 5 and r == 1 and w == 2 then

        UnchainedHelper.marker(95858,48142,32705, "chain", "1",true) -- convict
        UnchainedHelper.marker(95910,48142,28889, "chain", "2",true) -- convict

        UnchainedHelper.marker(96755,48120,30730, "elite", "3",false) -- soul void

        UnchainedHelper.marker(95631,48088,30679, "tank", "",false) -- group

        if nextFight==0 then
            UnchainedHelper.eraseIconTime = GetGameTimeMilliseconds() + UnchainedHelper.savedVars.removeMarkerSeconds * 1000 -- remove icons after X seconds
            UnchainedHelper.drawNextFightIconTime= GetGameTimeMilliseconds() + (UnchainedHelper.savedVars.removeMarkerSeconds+UnchainedHelper.savedVars.nextMarkerSeconds) * 1000  -- display next fight after 15 seconds
            UnchainedHelper.nextRound = 1
            UnchainedHelper.nextWave = 3
        end
   elseif s == 5 and r == 1 and w == 3 then


        UnchainedHelper.marker(95588,48095,31201, "boss", "1",false) -- vengefull revenant boss

        if nextFight==0 then
            UnchainedHelper.eraseIconTime = GetGameTimeMilliseconds() + (UnchainedHelper.savedVars.removeMarkerSeconds/2) * 1000 -- remove icons after X seconds
            UnchainedHelper.drawNextFightIconTime= GetGameTimeMilliseconds() + (UnchainedHelper.savedVars.removeMarkerSeconds+UnchainedHelper.savedVars.nextMarkerSeconds) * 1000  -- display next fight after 15 seconds
            UnchainedHelper.nextRound = 2
            UnchainedHelper.nextWave = 1
            if UnchainedHelper.savedVars.hintsInChatArena5 and (UnchainedHelper.savedVars.dpsHints) then
                d("UH5.1.3: dps burn boss/adds, ignore totem")
            end
        end
   elseif s == 5 and r == 2 and w == 1 then

        UnchainedHelper.marker(96253,48130,32732, "nochain", "1",false) -- prisoner
        UnchainedHelper.marker(96371,48125,28909, "nochain", "2",false) -- prisoner

        UnchainedHelper.marker(95631,48091,30258, "elite", "3",false) -- soul void

        UnchainedHelper.marker(95631,48088,30679, "tank", "",false) -- group



        if nextFight==0 then
            UnchainedHelper.eraseIconTime = GetGameTimeMilliseconds() + UnchainedHelper.savedVars.removeMarkerSeconds * 1000 -- remove icons after X seconds
            UnchainedHelper.drawNextFightIconTime= GetGameTimeMilliseconds() + (UnchainedHelper.savedVars.removeMarkerSeconds+UnchainedHelper.savedVars.nextMarkerSeconds) * 1000  -- display next fight after 15 seconds
            UnchainedHelper.nextRound = 2
            UnchainedHelper.nextWave = 2
        end
   elseif s == 5 and r == 2 and w == 2 then

        UnchainedHelper.marker(96253,48130,32732, "nochain", "1",false) -- prisoner

        UnchainedHelper.marker(96755,48120,30730, "boss", "2",false) -- vengefull revenant boss


        if nextFight==0 then
            UnchainedHelper.eraseIconTime = GetGameTimeMilliseconds() + (UnchainedHelper.savedVars.removeMarkerSeconds/2) * 1000 -- remove icons after X seconds
            UnchainedHelper.drawNextFightIconTime= GetGameTimeMilliseconds() + (UnchainedHelper.savedVars.removeMarkerSeconds+UnchainedHelper.savedVars.nextMarkerSeconds) * 1000  -- display next fight after 15 seconds
            UnchainedHelper.nextRound = 2
            UnchainedHelper.nextWave = 3
        end
   elseif s == 5 and r == 2 and w == 3 then

        UnchainedHelper.marker(95858,48142,32705, "chain", "1",true) -- convict
        UnchainedHelper.marker(95910,48142,28889, "chain", "2",true) -- convict

        UnchainedHelper.marker(95588,48095,31201, "elite", "3",false) -- soul void

        UnchainedHelper.marker(95631,48088,30679, "tank", "",false) -- group


        if nextFight==0 then
            UnchainedHelper.eraseIconTime = GetGameTimeMilliseconds() + UnchainedHelper.savedVars.removeMarkerSeconds * 1000 -- remove icons after X seconds
            UnchainedHelper.drawNextFightIconTime= GetGameTimeMilliseconds() + (UnchainedHelper.savedVars.removeMarkerSeconds+UnchainedHelper.savedVars.nextMarkerSeconds) * 1000  -- display next fight after 15 seconds
            UnchainedHelper.nextRound = 3
            UnchainedHelper.nextWave = 1
            if UnchainedHelper.savedVars.hintsInChatArena5 and (UnchainedHelper.savedVars.dpsHints) then
                d("UH5.2.3: dps burn adds, ignore totem")
            end
        end

   elseif s == 5 and r == 3 and w == 1 then

        UnchainedHelper.marker(95566,48112,28918, "nochain", "1",false) -- prisoner

        UnchainedHelper.marker(95858,48142,32705, "chain", "2",true) -- convict
        UnchainedHelper.marker(95910,48142,28889, "chain", "3",true) -- convict

        UnchainedHelper.marker(95631,48091,30258, "elite", "4",false) -- soul void

        UnchainedHelper.marker(95631,48088,30679, "tank", "",false) -- group

        if nextFight==0 then
            UnchainedHelper.eraseIconTime = GetGameTimeMilliseconds() + UnchainedHelper.savedVars.removeMarkerSeconds * 1000 -- remove icons after X seconds
            UnchainedHelper.drawNextFightIconTime= GetGameTimeMilliseconds() + (UnchainedHelper.savedVars.removeMarkerSeconds+UnchainedHelper.savedVars.nextMarkerSeconds) * 1000  -- display next fight after 15 seconds
            UnchainedHelper.nextRound = 3
            UnchainedHelper.nextWave = 2
        end
   elseif s == 5 and r == 3 and w == 2 then

        UnchainedHelper.marker(95858,48142,32705, "elite", "1",false) -- soul void
        UnchainedHelper.marker(95910,48142,28889, "elite", "2",false) -- soul void

        UnchainedHelper.marker(96755,48120,30730, "chain", "3",true) -- convict

        UnchainedHelper.marker(95631,48088,30679, "tank", "",false) -- group


        if nextFight==0 then
            UnchainedHelper.eraseIconTime = GetGameTimeMilliseconds() + UnchainedHelper.savedVars.removeMarkerSeconds * 1000 -- remove icons after X seconds
            UnchainedHelper.drawNextFightIconTime= GetGameTimeMilliseconds() + (UnchainedHelper.savedVars.removeMarkerSeconds+UnchainedHelper.savedVars.nextMarkerSeconds) * 1000  -- display next fight after 15 seconds
            UnchainedHelper.nextRound = 3
            UnchainedHelper.nextWave = 3
        end


   elseif s == 5 and r == 3 and w == 3 then

        UnchainedHelper.marker(96253,48130,32732, "nochain", "1",false) -- prisoner

        UnchainedHelper.marker(96371,48125,28909, "chain", "2",true) -- convict

        UnchainedHelper.marker(95588,48095,31201, "boss", "3",false) -- vengefull


        if nextFight==0 then
            UnchainedHelper.eraseIconTime = GetGameTimeMilliseconds() + UnchainedHelper.savedVars.removeMarkerSeconds * 1000 -- remove icons after X seconds
            UnchainedHelper.drawNextFightIconTime= GetGameTimeMilliseconds() + (UnchainedHelper.savedVars.removeMarkerSeconds+UnchainedHelper.savedVars.nextMarkerSeconds) * 1000  -- display next fight after 15 seconds
            UnchainedHelper.nextRound = 4
            UnchainedHelper.nextWave = 1
            if UnchainedHelper.savedVars.hintsInChatArena5 and (UnchainedHelper.savedVars.dpsHints) then
                d("UH5.3.3: dps boss/adds, ignore totem")
            end
        end

   elseif s == 5 and r == 4 and w == 1 then

        UnchainedHelper.marker(95348,48132,32684, "chain", "1",true) -- convict
        UnchainedHelper.marker(95566,48112,28918, "chain", "2",true) -- convict

        UnchainedHelper.marker(95858,48142,32705, "nochain", "3",false) -- prisoner
        UnchainedHelper.marker(95910,48142,28889, "nochain", "4",false) -- prisoner

        UnchainedHelper.marker(95631,48091,30258, "elite", "5",false) -- soul void

        UnchainedHelper.marker(95631,48088,30679, "tank", "",false) -- group


        if nextFight==0 then
            UnchainedHelper.eraseIconTime = GetGameTimeMilliseconds() + UnchainedHelper.savedVars.removeMarkerSeconds * 1000 -- remove icons after X seconds
            UnchainedHelper.drawNextFightIconTime= GetGameTimeMilliseconds() + (UnchainedHelper.savedVars.removeMarkerSeconds+UnchainedHelper.savedVars.nextMarkerSeconds) * 1000  -- display next fight after 15 seconds
            UnchainedHelper.nextRound = 4
            UnchainedHelper.nextWave = 2
        end
   elseif s == 5 and r == 4 and w == 2 then

        UnchainedHelper.marker(96371,48125,28909, "nochain", "1",false) -- prisoner
        UnchainedHelper.marker(96253,48130,32732, "nochain", "2",false) -- prisoner

        UnchainedHelper.marker(95348,48132,32684, "elite", "3",false) -- soul void
        UnchainedHelper.marker(95566,48112,28918, "elite", "4",false) -- soul void


        UnchainedHelper.marker(95631,48088,30679, "tank", "",false) -- group

        if nextFight==0 then
            UnchainedHelper.eraseIconTime = GetGameTimeMilliseconds() + UnchainedHelper.savedVars.removeMarkerSeconds * 1000 -- remove icons after X seconds
            UnchainedHelper.drawNextFightIconTime= GetGameTimeMilliseconds() + (UnchainedHelper.savedVars.removeMarkerSeconds+UnchainedHelper.savedVars.nextMarkerSeconds) * 1000  -- display next fight after 15 seconds
            UnchainedHelper.nextRound = 4
            UnchainedHelper.nextWave = 3
        end



   elseif s == 5 and r == 4 and w == 3 then

        UnchainedHelper.marker(95566,48112,28918, "nochain", "1",false) -- prisoner

        UnchainedHelper.marker(95858,48142,32705, "chain", "2",true) -- convict
        UnchainedHelper.marker(95910,48142,28889, "chain", "3",true) -- convict

        UnchainedHelper.marker(95588,48095,31201, "boss", "4",false) -- boss


        if nextFight==0 then
            UnchainedHelper.eraseIconTime = GetGameTimeMilliseconds() + UnchainedHelper.savedVars.removeMarkerSeconds * 1000 -- remove icons after X seconds
            UnchainedHelper.drawNextFightIconTime= GetGameTimeMilliseconds() + (UnchainedHelper.savedVars.removeMarkerSeconds+UnchainedHelper.savedVars.nextMarkerSeconds) * 1000  -- display next fight after 15 seconds
            UnchainedHelper.nextRound = 5
            UnchainedHelper.nextWave = 1
            if UnchainedHelper.savedVars.hintsInChatArena5 and (UnchainedHelper.savedVars.dpsHints) then
                d("UH5.4.3: dps boss/adds, ignore totem")
            end
        end
   elseif s == 5 and r == 5 and w == 1 then

        UnchainedHelper.marker(96014,48098,30701, "boss", "1",false) -- boss

        UnchainedHelper.marker(95666,48090,30661, "tank", "",false) -- tank

        UnchainedHelper.marker(96171,48097,30710, "group", "",false) -- group


        if nextFight==0 then
            UnchainedHelper.eraseIconTime = GetGameTimeMilliseconds() + (UnchainedHelper.savedVars.removeMarkerSeconds/2) * 1000 -- remove icons after X seconds
            if UnchainedHelper.savedVars.hintsInChatArena5 and (UnchainedHelper.savedVars.dpsHints) then
                d("UH5.5.1: one dps range totems, other dps stay on boss")
            end
            if UnchainedHelper.savedVars.hintsInChatArena5 and (UnchainedHelper.savedVars.tankHints or UnchainedHelper.savedVars.dpsHints or UnchainedHelper.savedVars.healerHints) then
                d("UH5.5.1: Drakeeh jumps are brought to middle, everyone get out then go back in (except for jumps during ghost phase)")
            end
            if UnchainedHelper.savedVars.hintsInChatArena5 and (UnchainedHelper.savedVars.tankHints or UnchainedHelper.savedVars.dpsHints or UnchainedHelper.savedVars.healerHints) then
                d("UH5.5.1: healer if you have one, let Drakeeh channel for more dps, just stand in voids, major breach totems")
            end
        end
   end
end





-- Optional permanent cardinal navigation markers.
-- These are independent of wave marker semantics and never appear in the marker legend.
local UH_CARDINAL_DATA = {
    [1] = { x = 104277, y = 60952, z = 68420, radius = 2200 },
    [2] = { x = 90602,  y = 57151, z = 62761, radius = 2200 },
    [3] = { x = 97649,  y = 53908, z = 49332, radius = 2200 },
    [4] = { x = 108463, y = 50685, z = 37213, radius = 2200 },
    [5] = { x = 96052,  y = 48116, z = 30811, radius = 2200 },
}

local UH_CARDINAL_TEXTURES = {
    N = "UnchainedHelper/icons/cardinal_n.dds",
    E = "UnchainedHelper/icons/cardinal_e.dds",
    S = "UnchainedHelper/icons/cardinal_s.dds",
    W = "UnchainedHelper/icons/cardinal_w.dds",
}

function UnchainedHelper.ClearCardinalMarkerRefs()
    UnchainedHelper.cardinalMarkers = {}
    UnchainedHelper.cardinalStage = 0

UnchainedHelper.brpRunSplits = {}
UnchainedHelper.brpNextSplitStep = 1
UnchainedHelper.brpLastSplitText = ""
UnchainedHelper.brpTrialState = 0
UnchainedHelper.brpRunAverageDelta = {}
end

function UnchainedHelper.DestroyCardinalMarkers()
    local cardinalSet = {}
    for _, marker in ipairs(UnchainedHelper.cardinalMarkers or {}) do
        cardinalSet[marker] = true
        if marker and marker.control then
            marker.control:SetHidden(true)
            marker.control:SetHandler("OnUpdate", nil)
            if marker.control.Destroy3DRenderSpace then marker.control:Destroy3DRenderSpace() end
            if WINDOW_MANAGER and WINDOW_MANAGER.DestroyControl then
                WINDOW_MANAGER:DestroyControl(marker.control)
            end
            marker.control = nil
        end
    end

    if UnchainedHelper.SpaceMarkers and UnchainedHelper.SpaceMarkers.active then
        local kept = {}
        for _, marker in ipairs(UnchainedHelper.SpaceMarkers.active) do
            if not cardinalSet[marker] then
                table.insert(kept, marker)
            end
        end
        UnchainedHelper.SpaceMarkers.active = kept
    end

    UnchainedHelper.ClearCardinalMarkerRefs()
end

function UnchainedHelper.RefreshCardinalMarkers(force)
    if not UnchainedHelper.savedVars or not UnchainedHelper.savedVars.enabled or not UnchainedHelper.savedVars.showCardinalMarkers then
        UnchainedHelper.DestroyCardinalMarkers()
        return
    end
    if not UnchainedHelper.IsInBlackrose or not UnchainedHelper.IsInBlackrose() then
        UnchainedHelper.DestroyCardinalMarkers()
        return
    end
    if not UnchainedHelper.HasMarkerRuntime or not UnchainedHelper.HasMarkerRuntime() then return end

    local stage = UnchainedHelper.GetCurrentStage and (UnchainedHelper.GetCurrentStage() or 0) or 0
    local data = UH_CARDINAL_DATA[stage]
    if not data then
        UnchainedHelper.DestroyCardinalMarkers()
        return
    end

    if not force and UnchainedHelper.cardinalStage == stage and #UnchainedHelper.cardinalMarkers == 4 then
        local allLive = true
        for _, marker in ipairs(UnchainedHelper.cardinalMarkers) do
            if not marker or not marker.control then
                allLive = false
                break
            end
        end
        if allLive then return end
    end

    UnchainedHelper.DestroyCardinalMarkers()

    local r = data.radius or 2200
    local height = UnchainedHelper.savedVars.markerHeight or 280
    local sizeMeters = ((UnchainedHelper.savedVars.markerSize or 175) / 100) * 1.15
    local facing = true
    local positions = {
        -- ESO map coordinates increase downward; in BRP world coordinates lower Z tracks north.
        N = { data.x,     data.y + height, data.z - r },
        E = { data.x + r, data.y + height, data.z     },
        S = { data.x,     data.y + height, data.z + r },
        W = { data.x - r, data.y + height, data.z     },
    }

    for _, key in ipairs({ "N", "E", "S", "W" }) do
        local p = positions[key]
        local marker = UnchainedHelper.SpaceMarkers.Create(p[1], p[2], p[3], UH_CARDINAL_TEXTURES[key], sizeMeters, nil, "", facing)
        if marker then
            marker.isCardinal = true
            marker.cardinalKey = key
            table.insert(UnchainedHelper.cardinalMarkers, marker)
        end
    end
    UnchainedHelper.cardinalStage = stage
end

function UnchainedHelper.GetCurrentStage()

	local x, y = GetMapPlayerPosition('player');

	if x > 0.54 and x < 0.64 and y > 0.79 and y < 0.89 then
		return 1
	elseif x > 0.3 and x < 0.4 and y > 0.69 and y < 0.8 then
		return 2
	elseif x > 0.41 and x < 0.52 and y > 0.43 and y < 0.53 then
		return 3
	elseif x > 0.63 and x < 0.73 and y > 0.22 and y < 0.32 then
		return 4
	elseif x > 0.4 and x < 0.5 and y > 0.08 and y < 0.18 then
		return 5
	else
		return 0
	end

end


function UnchainedHelper.ShowProgressCallout()
    if not UnchainedHelper.savedVars or not UnchainedHelper.savedVars.enabled then return end
    if UnchainedHelper.savedVars.showProgressCallouts == false then return end
    if UnchainedHelper.IsInBlackrose and not UnchainedHelper.IsInBlackrose() then return end

    local stage = 0
    if UnchainedHelper.GetCurrentStage then
        stage = UnchainedHelper.GetCurrentStage() or 0
    end
    local round = UnchainedHelper.currentRound or 0
    if stage <= 0 or round <= 0 then return end

    local key = tostring(stage) .. ":" .. tostring(round)
    if UnchainedHelper.lastProgressKey == key then return end
    UnchainedHelper.lastProgressKey = key

    d(string.format("Round: %d/5 - Stage: %d/5", round, stage))
end

function UnchainedHelper.Announcement(_, title, _)

	if title == 'Final Round' or title == 'Letzte Runde' or title == 'Dernière manche' or title == 'Последний раунд' or title == '最終ラウンド' then
		UnchainedHelper.currentRound = 5
		UnchainedHelper.currentWave = 0
	else
		local round = string.match(title, '^.+%s(%d)$')
		if round then
			UnchainedHelper.currentRound = tonumber(round)
			UnchainedHelper.currentWave = 0
		end
	end

    UnchainedHelper.ShowProgressCallout()
end



function UnchainedHelper.PortalSpawn(eventCode, result, isError, abilityName, abilityGraphic, abilityActionSlotType, sourceName, sourceType, targetName, targetType, hitValue, powerType, damageType, log, sourceUnitId, targetUnitId, abilityId)

	if result == ACTION_RESULT_EFFECT_GAINED then
		local t = GetGameTimeMilliseconds()
		if t - UnchainedHelper.lastPortalSpawn > 4000 then
			UnchainedHelper.currentWave = UnchainedHelper.currentWave + 1
			UnchainedHelper.NotifyNewWave(0)

        -- change from 4000 to 1000 because of 3.3.2 -> 3.3.3 transition which is very fast
        elseif UnchainedHelper.GetCurrentStage()==3 and UnchainedHelper.currentRound == 3 and UnchainedHelper.currentWave==2 and t - UnchainedHelper.lastPortalSpawn > 1000 then
            UnchainedHelper.currentWave = UnchainedHelper.currentWave + 1
			UnchainedHelper.NotifyNewWave(0)

		end
		UnchainedHelper.lastPortalSpawn = t
	end
end


function UnchainedHelper.ClearIcons(keepRequests, skipCardinals)
    UnchainedHelper.eraseIconTime = 0
    UnchainedHelper.iconsUp = false

    if UnchainedHelper.SpaceMarkers and UnchainedHelper.SpaceMarkers.Clear then
        UnchainedHelper.SpaceMarkers.Clear()
    end
    UnchainedHelper.ClearCardinalMarkerRefs()

    UnchainedHelper.activeIcons = {}
    if not keepRequests then
        UnchainedHelper.activeMarkerRequests = {}
    end
    UnchainedHelper.replayingMarkers = false
    UnchainedHelper.icon1 = nil
    UnchainedHelper.icon2 = nil
    UnchainedHelper.icon3 = nil
    UnchainedHelper.icon4 = nil
    UnchainedHelper.icon5 = nil
    UnchainedHelper.icon6 = nil
    UnchainedHelper.icon7 = nil
    UnchainedHelper.icon8 = nil
    UnchainedHelper.icon9 = nil
    UnchainedHelper.icon10 = nil
    if keepRequests then
        UnchainedHelper.RefreshLegend()
    else
        UnchainedHelper.HideLegend()
    end
    if not skipCardinals and UnchainedHelper.RefreshCardinalMarkers then
        UnchainedHelper.RefreshCardinalMarkers(true)
    end
end

function UnchainedHelper.UpdateTotemAlertPosition()
    if not UnchainedHelperTotemAlert or not UnchainedHelper.savedVars then return end
    UnchainedHelperTotemAlert:ClearAnchors()
    UnchainedHelperTotemAlert:SetAnchor(CENTER, GuiRoot, CENTER, UnchainedHelper.savedVars.totemAlertOffsetX or 0, UnchainedHelper.savedVars.totemAlertOffsetY or -260)
    UnchainedHelperTotemAlert:SetScale((UnchainedHelper.savedVars.totemAlertScale or 100) / 100)
end

function UnchainedHelper.UpdateTotemTimerPosition()
    if not UnchainedHelperTotemTimer or not UnchainedHelper.savedVars then return end
    UnchainedHelperTotemTimer:ClearAnchors()
    UnchainedHelperTotemTimer:SetAnchor(CENTER, GuiRoot, CENTER, UnchainedHelper.savedVars.totemTimerOffsetX or 0, UnchainedHelper.savedVars.totemTimerOffsetY or -215)
    UnchainedHelperTotemTimer:SetScale((UnchainedHelper.savedVars.totemTimerScale or 100) / 100)
end

function UnchainedHelper.HideTotemAlert()
    if UnchainedHelper.uiPreviewMode then return end
    UnchainedHelper.totemAlertHideAt = 0
    if UnchainedHelperTotemAlert then
        UnchainedHelperTotemAlert:SetHidden(true)
    end
end

function UnchainedHelper.HideTotemTimer()
    if UnchainedHelper.uiPreviewMode then return end
    UnchainedHelper.totemLastTimerText = nil
    if UnchainedHelperTotemTimer then
        UnchainedHelperTotemTimer:SetHidden(true)
    end
end

function UnchainedHelper.ResetTotemSmartTimer()
    UnchainedHelper.totemFirstSpawnAt = 0
    UnchainedHelper.totemLastSpawnAt = 0
    UnchainedHelper.totemLearnedInterval = 0
    UnchainedHelper.totemNextPredictedAt = 0
    UnchainedHelper.totemSpawnCount = 0
    UnchainedHelper.totemIntervalSamples = {}
    UnchainedHelper.HideTotemTimer()
end

function UnchainedHelper.SetTotemTimerText(text, urgent)
    if UnchainedHelper.uiPreviewMode then return end
    if not UnchainedHelper.savedVars or UnchainedHelper.savedVars.showTotemSmartTimer == false then
        UnchainedHelper.HideTotemTimer()
        return
    end
    if not UnchainedHelperTotemTimerText or not UnchainedHelperTotemTimer then return end
    UnchainedHelper.UpdateTotemTimerPosition()
    if UnchainedHelper.totemLastTimerText ~= text then
        UnchainedHelper.totemLastTimerText = text
        UnchainedHelperTotemTimerText:SetText(text)
    end
    if UnchainedHelperTotemTimerText.SetColor then
        if urgent then
            UnchainedHelperTotemTimerText:SetColor(1.0, 0.56, 0.25, 1)
        else
            UnchainedHelperTotemTimerText:SetColor(0.96, 0.81, 0.45, 1)
        end
    end
    UnchainedHelperTotemTimer:SetHidden(false)
end

function UnchainedHelper.ShowTotemAlert(abilityId)
    if UnchainedHelper.uiPreviewMode then return end
    if not UnchainedHelper.savedVars or UnchainedHelper.savedVars.showTotemAlert == false then return end
    if not UnchainedHelper.IsInBlackrose or not UnchainedHelper.IsInBlackrose() then return end

    if abilityId and abilityId > 0 and (UnchainedHelper.savedVars.totemAbilityId or 0) == 0 then
        UnchainedHelper.savedVars.totemAbilityId = abilityId
    end

    UnchainedHelper.UpdateTotemAlertPosition()
    if UnchainedHelperTotemAlertText then
        UnchainedHelperTotemAlertText:SetText("TOTEM ACTIVE")
    end
    if UnchainedHelperTotemAlert then
        UnchainedHelperTotemAlert:SetHidden(false)
    end

    local now = GetGameTimeMilliseconds and GetGameTimeMilliseconds() or 0
    local seconds = UnchainedHelper.savedVars.totemAlertDuration or 3
    UnchainedHelper.totemAlertHideAt = now + (seconds * 1000)
end

function UnchainedHelper.RecordTotemSpawn(abilityId)
    local now = GetGameTimeMilliseconds and GetGameTimeMilliseconds() or 0

    -- Barrage of Stone can generate multiple combat events from a single Totem.
    -- Treat events inside this window as one spawn.
    if UnchainedHelper.totemLastSpawnAt and UnchainedHelper.totemLastSpawnAt > 0 and now - UnchainedHelper.totemLastSpawnAt < 4000 then
        return
    end

    UnchainedHelper.lastTotemAlert = now
    UnchainedHelper.ShowTotemAlert(abilityId)

    if not UnchainedHelper.savedVars or UnchainedHelper.savedVars.showTotemSmartTimer == false then
        UnchainedHelper.totemLastSpawnAt = now
        return
    end

    UnchainedHelper.totemSpawnCount = (UnchainedHelper.totemSpawnCount or 0) + 1

    if not UnchainedHelper.totemFirstSpawnAt or UnchainedHelper.totemFirstSpawnAt == 0 then
        UnchainedHelper.totemFirstSpawnAt = now
        UnchainedHelper.totemLastSpawnAt = now
        local prior = tonumber(UnchainedHelper.savedVars.totemPersistentInterval) or 0
        if prior >= 5000 and prior <= 120000 then
            UnchainedHelper.totemLearnedInterval = prior
            UnchainedHelper.totemNextPredictedAt = now + prior
            UnchainedHelper.SetTotemTimerText(string.format("NEXT TOTEM: ~%ds", math.max(1, math.floor(prior / 1000 + 0.5))), false)
        else
            UnchainedHelper.SetTotemTimerText("TOTEM TIMER: LEARNING 1/2", false)
        end
        return
    end

    if not UnchainedHelper.totemLearnedInterval or UnchainedHelper.totemLearnedInterval <= 0 then
        local sample = now - UnchainedHelper.totemFirstSpawnAt
        -- Reject impossible/accidental samples, then restart learning from this Totem.
        if sample < 5000 or sample > 120000 then
            UnchainedHelper.totemFirstSpawnAt = now
            UnchainedHelper.totemLastSpawnAt = now
            UnchainedHelper.totemSpawnCount = 1
            UnchainedHelper.SetTotemTimerText("TOTEM TIMER: LEARNING 1/2", false)
            return
        end

        UnchainedHelper.totemLearnedInterval = sample
        UnchainedHelper.totemIntervalSamples = { sample }
        UnchainedHelper.savedVars.totemPersistentInterval = sample
        UnchainedHelper.totemLastSpawnAt = now
        UnchainedHelper.totemNextPredictedAt = now + sample
        UnchainedHelper.SetTotemTimerText(string.format("NEXT TOTEM: ~%ds", math.max(1, math.floor(sample / 1000 + 0.5))), false)
        return
    end

    -- Every real Totem resynchronizes the forecast. Keep a tiny rolling sample and
    -- prefer the shortest stable cadence: delayed Totem casts can make an interval
    -- longer, but they should not make us predict a mechanic later than it is due.
    local measured = now - (UnchainedHelper.totemLastSpawnAt or now)
    local learned = UnchainedHelper.totemLearnedInterval
    if measured >= learned * 0.65 and measured <= learned * 1.55 then
        UnchainedHelper.totemIntervalSamples = UnchainedHelper.totemIntervalSamples or {}
        table.insert(UnchainedHelper.totemIntervalSamples, measured)
        while #UnchainedHelper.totemIntervalSamples > 5 do table.remove(UnchainedHelper.totemIntervalSamples, 1) end
        local ordered = {}
        for i = 1, #UnchainedHelper.totemIntervalSamples do ordered[i] = UnchainedHelper.totemIntervalSamples[i] end
        table.sort(ordered)
        if #ordered == 1 then
            learned = ordered[1]
        elseif #ordered == 2 then
            learned = ordered[1]
        else
            learned = ordered[2]
        end
        learned = math.floor(learned + 0.5)
        UnchainedHelper.totemLearnedInterval = learned
        UnchainedHelper.savedVars.totemPersistentInterval = learned
    end
    UnchainedHelper.totemLastSpawnAt = now
    UnchainedHelper.totemNextPredictedAt = now + learned
end

function UnchainedHelper.UpdateTotemSmartTimer(now)
    if UnchainedHelper.uiPreviewMode then return end
    if not UnchainedHelper.savedVars or UnchainedHelper.savedVars.showTotemSmartTimer == false then
        UnchainedHelper.HideTotemTimer()
        return
    end
    if not UnchainedHelper.IsInBlackrose or not UnchainedHelper.IsInBlackrose() then
        UnchainedHelper.ResetTotemSmartTimer()
        return
    end

    -- Totem of Stone belongs to Drakeeh's Cage (Stage 5). Keep the learned timer
    -- invisible everywhere else so an old sample cannot leak into another arena.
    local stage = UnchainedHelper.GetCurrentStage and (UnchainedHelper.GetCurrentStage() or 0) or 0
    if stage ~= 5 then
        if (UnchainedHelper.totemFirstSpawnAt or 0) > 0 then
            UnchainedHelper.ResetTotemSmartTimer()
        else
            UnchainedHelper.HideTotemTimer()
        end
        return
    end

    local first = UnchainedHelper.totemFirstSpawnAt or 0
    local interval = UnchainedHelper.totemLearnedInterval or 0
    if first <= 0 then
        UnchainedHelper.HideTotemTimer()
        return
    end

    if interval <= 0 then
        -- Do not leave a stale half-learned state forever if the second Totem never appears.
        if now - first > 120000 then
            UnchainedHelper.ResetTotemSmartTimer()
        else
            UnchainedHelper.SetTotemTimerText("TOTEM TIMER: LEARNING 1/2", false)
        end
        return
    end

    local nextAt = UnchainedHelper.totemNextPredictedAt or 0
    if nextAt <= 0 then
        nextAt = (UnchainedHelper.totemLastSpawnAt or now) + interval
        UnchainedHelper.totemNextPredictedAt = nextAt
    end

    local remainingMs = nextAt - now
    if remainingMs < -3000 then
        repeat
            nextAt = nextAt + interval
        until nextAt > now - 3000
        UnchainedHelper.totemNextPredictedAt = nextAt
        remainingMs = nextAt - now
    end

    if remainingMs <= 0 then
        UnchainedHelper.SetTotemTimerText("TOTEM EXPECTED", true)
    else
        local seconds = math.max(1, math.ceil(remainingMs / 1000))
        UnchainedHelper.SetTotemTimerText(string.format("NEXT TOTEM: ~%ds", seconds), seconds <= 5)
    end
end

function UnchainedHelper.TotemCombatEvent(eventCode, result, isError, abilityName, abilityGraphic, abilityActionSlotType, sourceName, sourceType, targetName, targetType, hitValue, powerType, damageType, combatEventLog, sourceUnitId, targetUnitId, abilityId)
    if not UnchainedHelper.savedVars then return end
    if UnchainedHelper.savedVars.showTotemAlert == false and UnchainedHelper.savedVars.showTotemSmartTimer == false then return end
    if not UnchainedHelper.IsInBlackrose or not UnchainedHelper.IsInBlackrose() then return end

    local learnedId = UnchainedHelper.savedVars.totemAbilityId or 0
    if learnedId > 0 then
        if abilityId == learnedId then
            UnchainedHelper.RecordTotemSpawn(abilityId)
        end
        return
    end

    local ability = zo_strlower and zo_strlower(abilityName or "") or string.lower(abilityName or "")
    local source = zo_strlower and zo_strlower(sourceName or "") or string.lower(sourceName or "")

    if string.find(ability, "barrage of stone", 1, true)
        or (string.find(source, "totem of stone", 1, true) and string.find(ability, "barrage", 1, true)) then
        if abilityId and abilityId > 0 then
            UnchainedHelper.savedVars.totemAbilityId = abilityId
        end
        UnchainedHelper.RecordTotemSpawn(abilityId)
    end
end

function UnchainedHelper.RegisterTotemDetector()
    local eventName = UnchainedHelper.name .. "TotemDetector"
    EVENT_MANAGER:UnregisterForEvent(eventName, EVENT_COMBAT_EVENT)
    if not UnchainedHelper.savedVars then return end
    if UnchainedHelper.savedVars.showTotemAlert == false and UnchainedHelper.savedVars.showTotemSmartTimer == false then return end

    EVENT_MANAGER:RegisterForEvent(eventName, EVENT_COMBAT_EVENT, UnchainedHelper.TotemCombatEvent)
    EVENT_MANAGER:AddFilterForEvent(eventName, EVENT_COMBAT_EVENT, REGISTER_FILTER_IS_ERROR, false)

    local learnedId = UnchainedHelper.savedVars.totemAbilityId or 0
    if learnedId > 0 then
        EVENT_MANAGER:AddFilterForEvent(eventName, EVENT_COMBAT_EVENT, REGISTER_FILTER_ABILITY_ID, learnedId)
    end
end



-- Blackrose Prison boss mechanic predictor. BRP-only and disabled by default.
-- Learned cadence profiles persist through SavedVariables so future runs improve rather
-- than relearning from scratch. Stage 4 keeps independent profiles, with the normal
-- boss cadence used only as a temporary fallback until a Stage 4 sample is learned.
local UH_BRP_MECHANICS = {
    meteor = { label = "METEOR", ids = { 110891 }, stages = { [1] = true, [4] = true } },
    bugbomb = { label = "BUG BOMB", ids = { 110183 }, stages = { [2] = true, [4] = true } },
    curse = { label = "CURSE", ids = { 110272 }, stages = { [3] = true, [4] = true } },
    batswarm = { label = "BAT SWARM", ids = { 111660 }, stages = { [3] = true, [4] = true } },
    ignition = { label = "SPIRIT IGNITION", ids = { 110613 }, stages = { [5] = true } },
}

local UH_BRP_MECHANIC_ID_MAP = {
    [110891] = "meteor",
    [110183] = "bugbomb",
    [110272] = "curse",
    [111660] = "batswarm",
    [110613] = "ignition",
}

local UH_BRP_STAGE_TITLES = {
    [1] = "ENNODIUS",
    [2] = "TAMES-THE-BEAST",
    [3] = "LADY MINARA",
    [4] = "BOSS GAUNTLET",
    [5] = "DRAKEEH",
}

local UH_BRP_STAGE_ROWS = {
    [1] = { "meteor" },
    [2] = { "bugbomb" },
    [3] = { "curse", "batswarm" },
    [4] = { "meteor", "bugbomb", "curse", "batswarm" },
    [5] = { "ignition" },
}

local function UH_MechanicProfileKey(key, stage)
    if stage == 4 then
        return key .. "_s4"
    end
    return key
end

local function UH_CopyNumericSamples(samples)
    local copy = {}
    if type(samples) ~= "table" then return copy end
    for _, value in ipairs(samples) do
        local n = tonumber(value)
        if n and n >= 8000 and n <= 120000 then
            copy[#copy + 1] = math.floor(n + 0.5)
        end
    end
    while #copy > 8 do table.remove(copy, 1) end
    return copy
end

local function UH_GetSavedMechanicProfile(key, stage, create)
    if not UnchainedHelper.savedVars then return nil, UH_MechanicProfileKey(key, stage) end
    UnchainedHelper.savedVars.brpMechanicProfiles = UnchainedHelper.savedVars.brpMechanicProfiles or {}
    local profileKey = UH_MechanicProfileKey(key, stage)
    local profile = UnchainedHelper.savedVars.brpMechanicProfiles[profileKey]

    -- Migrate the previous single-interval format into the persistent profile store.
    if not profile and stage ~= 4 and UnchainedHelper.savedVars.brpMechanicIntervals then
        local legacy = tonumber(UnchainedHelper.savedVars.brpMechanicIntervals[key]) or 0
        if legacy > 0 then
            profile = { interval = math.floor(legacy + 0.5), sampleCount = 0, samples = {} }
            UnchainedHelper.savedVars.brpMechanicProfiles[profileKey] = profile
        end
    end

    if not profile and create then
        profile = { interval = 0, sampleCount = 0, samples = {} }
        UnchainedHelper.savedVars.brpMechanicProfiles[profileKey] = profile
    end
    return profile, profileKey
end

local function UH_GetFallbackMechanicInterval(key, stage)
    if stage ~= 4 then return 0 end
    local baseProfile = UH_GetSavedMechanicProfile(key, 0, false)
    if baseProfile and (tonumber(baseProfile.interval) or 0) > 0 then
        return tonumber(baseProfile.interval) or 0
    end
    if UnchainedHelper.savedVars and UnchainedHelper.savedVars.brpMechanicIntervals then
        return tonumber(UnchainedHelper.savedVars.brpMechanicIntervals[key]) or 0
    end
    return 0
end

local function UH_MechanicState(key, stage)
    stage = stage or 0
    local profile, profileKey = UH_GetSavedMechanicProfile(key, stage, false)
    local stateKey = profileKey
    local state = UnchainedHelper.brpMechanicState[stateKey]
    if not state then
        local savedInterval = profile and (tonumber(profile.interval) or 0) or 0
        local fallback = 0
        local usingFallback = false
        if savedInterval <= 0 then
            fallback = UH_GetFallbackMechanicInterval(key, stage)
            if fallback > 0 then
                savedInterval = fallback
                usingFallback = true
            end
        end
        state = {
            key = key,
            stage = stage,
            profileKey = profileKey,
            interval = savedInterval,
            lastAt = 0,
            nextAt = 0,
            lastTrigger = 0,
            samples = profile and UH_CopyNumericSamples(profile.samples) or {},
            sampleCount = profile and (tonumber(profile.sampleCount) or 0) or 0,
            usingFallback = usingFallback,
        }
        UnchainedHelper.brpMechanicState[stateKey] = state
    end
    return state
end

local function UH_PersistMechanicState(state)
    if not state or not UnchainedHelper.savedVars then return end
    local profile = UH_GetSavedMechanicProfile(state.key, state.stage, true)
    if not profile then return end
    profile.interval = math.floor((tonumber(state.interval) or 0) + 0.5)
    profile.sampleCount = math.max(0, tonumber(state.sampleCount) or 0)
    profile.samples = UH_CopyNumericSamples(state.samples)

    -- Keep the previous store populated for backward compatibility with older builds.
    if state.stage ~= 4 and profile.interval > 0 then
        UnchainedHelper.savedVars.brpMechanicIntervals = UnchainedHelper.savedVars.brpMechanicIntervals or {}
        UnchainedHelper.savedVars.brpMechanicIntervals[state.key] = profile.interval
    end
end

local function UH_AddMechanicSample(state, measured)
    measured = tonumber(measured) or 0
    if measured < 8000 or measured > 120000 then return false end

    local learned = tonumber(state.interval) or 0
    if learned > 0 then
        -- Reject obvious phase/downtime gaps and duplicate/secondary events. Real casts
        -- may drift slightly, so keep a deliberately forgiving acceptance band.
        if measured < learned * 0.60 or measured > learned * 1.65 then return false end
    end

    state.samples[#state.samples + 1] = math.floor(measured + 0.5)
    while #state.samples > 8 do table.remove(state.samples, 1) end

    local ordered = UH_CopyNumericSamples(state.samples)
    table.sort(ordered)
    if #ordered == 0 then return false end

    -- Median is resistant to occasional delayed casts. For an even sample count use
    -- the lower middle value so a delayed upper-tail cast does not move prediction late.
    local medianIndex = math.max(1, math.floor((#ordered + 1) / 2))
    local robustEstimate = ordered[medianIndex]

    -- Once a profile exists, make small corrections rather than allowing a single run
    -- to move a well-established cadence dramatically.
    if learned > 0 and not state.usingFallback and (state.sampleCount or 0) >= 3 then
        state.interval = math.floor((learned * 0.70) + (robustEstimate * 0.30) + 0.5)
    else
        state.interval = math.floor(robustEstimate + 0.5)
    end

    state.sampleCount = (state.sampleCount or 0) + 1
    state.usingFallback = false
    UH_PersistMechanicState(state)
    return true
end

function UnchainedHelper.LayoutBRPMechanicRows()
    local tracker = UnchainedHelperBRPMechanicTracker
    if not tracker then return end

    -- Compact fixed-row layout for console readability. Each mechanic keeps its
    -- own line, but the name/value columns stay close enough to read as one item.
    local panelWidth = 372
    local rowWidth = 344
    local rowHeight = 34
    local rowGap = 2
    local rowStartY = 48

    tracker:SetWidth(panelWidth)

    local title = UnchainedHelperBRPMechanicTrackerTitle
    if title then
        title:ClearAnchors()
        title:SetAnchor(TOPLEFT, tracker, TOPLEFT, 14, 8)
        title:SetDimensions(rowWidth, 34)
    end

    for i = 1, 5 do
        local row = _G["UnchainedHelperBRPMechanicTrackerRow" .. tostring(i)]
        local name = _G["UnchainedHelperBRPMechanicTrackerRow" .. tostring(i) .. "Name"]
        local value = _G["UnchainedHelperBRPMechanicTrackerRow" .. tostring(i) .. "Value"]
        if row then
            row:ClearAnchors()
            row:SetAnchor(TOPLEFT, tracker, TOPLEFT, 14, rowStartY + ((i - 1) * (rowHeight + rowGap)))
            row:SetDimensions(rowWidth, rowHeight)
        end
        if name and row then
            name:ClearAnchors()
            name:SetAnchor(LEFT, row, LEFT, 0, 0)
            name:SetDimensions(214, rowHeight)
        end
        if value and row then
            value:ClearAnchors()
            value:SetAnchor(RIGHT, row, RIGHT, 0, 0)
            value:SetDimensions(116, rowHeight)
        end
    end
end

local function UH_SetMechanicPanelHeight(rowCount)
    if not UnchainedHelperBRPMechanicTracker then return end
    rowCount = math.max(1, math.min(5, tonumber(rowCount) or 1))
    UnchainedHelperBRPMechanicTracker:SetHeight(52 + (rowCount * 36))
end

function UnchainedHelper.UpdateBRPMechanicPosition()
    if not UnchainedHelperBRPMechanicTracker or not UnchainedHelper.savedVars then return end
    local x = UnchainedHelper.savedVars.brpMechanicOffsetX or 1510
    local y = UnchainedHelper.savedVars.brpMechanicOffsetY or 300
    UnchainedHelperBRPMechanicTracker:ClearAnchors()
    UnchainedHelperBRPMechanicTracker:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, x, y)
    UnchainedHelperBRPMechanicTracker:SetScale((UnchainedHelper.savedVars.brpMechanicScale or 100) / 100)
    UnchainedHelper.LayoutBRPMechanicRows()
end

function UnchainedHelper.HideBRPMechanicTracker()
    if UnchainedHelper.uiPreviewMode then return end
    if UnchainedHelperBRPMechanicTracker then
        UnchainedHelperBRPMechanicTracker:SetHidden(true)
    end
end

function UnchainedHelper.ResetBRPMechanicAnchors()
    for _, state in pairs(UnchainedHelper.brpMechanicState) do
        state.lastAt = 0
        state.nextAt = 0
        state.lastTrigger = 0
    end
end

function UnchainedHelper.ResetBRPMechanicLearnedTimings()
    if UnchainedHelper.savedVars then
        UnchainedHelper.savedVars.brpMechanicIntervals = {}
        UnchainedHelper.savedVars.brpMechanicProfiles = {}
    end
    UnchainedHelper.brpMechanicState = {}
    UnchainedHelper.brpMechanicStage = 0
    UnchainedHelper.UpdateBRPMechanicTracker()
end

function UnchainedHelper.BRPMechanicCombatEvent(eventCode, result, isError, abilityName, abilityGraphic, abilityActionSlotType, sourceName, sourceType, targetName, targetType, hitValue, powerType, damageType, combatEventLog, sourceUnitId, targetUnitId, abilityId)
    if not UnchainedHelper.savedVars or UnchainedHelper.savedVars.showBRPMechanicTracker ~= true then return end
    if not UnchainedHelper.IsInBlackrose or not UnchainedHelper.IsInBlackrose() then return end

    local key = UH_BRP_MECHANIC_ID_MAP[abilityId]
    if not key then return end
    local data = UH_BRP_MECHANICS[key]
    local stage = UnchainedHelper.GetCurrentStage and (UnchainedHelper.GetCurrentStage() or 0) or 0
    if not data or not data.stages[stage] then return end

    local now = GetGameTimeMilliseconds and GetGameTimeMilliseconds() or 0
    local state = UH_MechanicState(key, stage)

    -- A logged ability can generate several combat-event results. Debounce secondary
    -- events, expanding the window slightly once the cooldown is known.
    local duplicateWindow = 8000
    if (state.interval or 0) > 0 then
        duplicateWindow = math.max(8000, math.min(15000, math.floor(state.interval * 0.50)))
    end
    if state.lastTrigger > 0 and now - state.lastTrigger < duplicateWindow then return end
    state.lastTrigger = now

    if state.lastAt > 0 then
        UH_AddMechanicSample(state, now - state.lastAt)
    end

    state.lastAt = now
    if (state.interval or 0) > 0 then
        state.nextAt = now + state.interval
    else
        state.nextAt = 0
    end

    UnchainedHelper.UpdateBRPMechanicTracker()
end

local function UH_SetMechanicRow(index, key, stage, now)
    local row = _G["UnchainedHelperBRPMechanicTrackerRow" .. tostring(index)]
    local name = _G["UnchainedHelperBRPMechanicTrackerRow" .. tostring(index) .. "Name"]
    local value = _G["UnchainedHelperBRPMechanicTrackerRow" .. tostring(index) .. "Value"]
    if not row or not name or not value then return end

    if not key then
        row:SetHidden(true)
        return
    end

    local data = UH_BRP_MECHANICS[key]
    local state = UH_MechanicState(key, stage)
    name:SetText(data.label)

    local text = "SYNCING"
    local r, g, b = 0.72, 0.72, 0.72
    if state.lastAt > 0 and (state.interval or 0) <= 0 then
        text = "LEARNING"
    elseif state.lastAt <= 0 and (state.interval or 0) > 0 then
        text = "READY"
        r, g, b = 0.62, 0.86, 1.0
    elseif state.nextAt and state.nextAt > 0 then
        local remaining = state.nextAt - now
        if remaining <= 0 then
            text = "DUE"
            r, g, b = 1.00, 0.22, 0.18
        else
            local sec = remaining / 1000
            text = string.format("%.1fs", sec)
            if sec < 5 then
                r, g, b = 1.00, 0.48, 0.10
            elseif sec < 10 then
                r, g, b = 1.00, 0.88, 0.18
            elseif sec <= 15 then
                r, g, b = 0.93, 0.93, 0.93
            else
                r, g, b = 0.38, 0.92, 0.42
            end
        end
    end

    value:SetText(text)
    value:SetColor(r, g, b, 1)
    row:SetHidden(false)
end

function UnchainedHelper.UpdateBRPMechanicTracker()
    if UnchainedHelper.uiPreviewMode then return end
    if not UnchainedHelper.savedVars or UnchainedHelper.savedVars.showBRPMechanicTracker ~= true then
        UnchainedHelper.HideBRPMechanicTracker()
        return
    end
    if not UnchainedHelper.IsInBlackrose or not UnchainedHelper.IsInBlackrose() then
        UnchainedHelper.HideBRPMechanicTracker()
        return
    end

    local stage = UnchainedHelper.GetCurrentStage and (UnchainedHelper.GetCurrentStage() or 0) or 0
    local round = UnchainedHelper.currentRound or 0
    if stage <= 0 or round ~= 5 then
        UnchainedHelper.HideBRPMechanicTracker()
        return
    end

    if UnchainedHelper.brpMechanicStage ~= stage then
        UnchainedHelper.brpMechanicStage = stage
        UnchainedHelper.ResetBRPMechanicAnchors()
    end

    local rows = UH_BRP_STAGE_ROWS[stage]
    if not rows then
        UnchainedHelper.HideBRPMechanicTracker()
        return
    end

    UnchainedHelper.UpdateBRPMechanicPosition()
    if UnchainedHelperBRPMechanicTrackerTitle then
        UnchainedHelperBRPMechanicTrackerTitle:SetText(UH_BRP_STAGE_TITLES[stage] or "BOSS MECHANICS")
    end

    UnchainedHelper.LayoutBRPMechanicRows()
    UH_SetMechanicPanelHeight(#rows)

    local now = GetGameTimeMilliseconds and GetGameTimeMilliseconds() or 0
    for i = 1, 5 do
        UH_SetMechanicRow(i, rows[i], stage, now)
    end
    UnchainedHelperBRPMechanicTracker:SetHidden(false)
end

function UnchainedHelper.BRPMechanicCombatState(eventCode, inCombat)
    if not inCombat then
        UnchainedHelper.ResetBRPMechanicAnchors()
        UnchainedHelper.UpdateBRPMechanicTracker()
    end
end

function UnchainedHelper.RegisterBRPMechanicTracker()
    UnchainedHelper.UnregisterBRPMechanicTracker()
    if not UnchainedHelper.savedVars or UnchainedHelper.savedVars.showBRPMechanicTracker ~= true then return end
    if not UnchainedHelper.IsInBlackrose or not UnchainedHelper.IsInBlackrose() then return end

    local ids = { 110891, 110183, 110272, 111660, 110613 }
    for _, id in ipairs(ids) do
        local eventName = UnchainedHelper.name .. "BRPMechanic" .. tostring(id)
        EVENT_MANAGER:RegisterForEvent(eventName, EVENT_COMBAT_EVENT, UnchainedHelper.BRPMechanicCombatEvent)
        EVENT_MANAGER:AddFilterForEvent(eventName, EVENT_COMBAT_EVENT, REGISTER_FILTER_IS_ERROR, false)
        EVENT_MANAGER:AddFilterForEvent(eventName, EVENT_COMBAT_EVENT, REGISTER_FILTER_ABILITY_ID, id)
    end
    EVENT_MANAGER:RegisterForEvent(UnchainedHelper.name .. "BRPMechanicCombatState", EVENT_PLAYER_COMBAT_STATE, UnchainedHelper.BRPMechanicCombatState)
    EVENT_MANAGER:RegisterForUpdate(UnchainedHelper.name .. "BRPMechanicUpdate", 200, UnchainedHelper.UpdateBRPMechanicTracker)
    UnchainedHelper.UpdateBRPMechanicTracker()
end

function UnchainedHelper.UnregisterBRPMechanicTracker()
    local ids = { 110891, 110183, 110272, 111660, 110613 }
    for _, id in ipairs(ids) do
        EVENT_MANAGER:UnregisterForEvent(UnchainedHelper.name .. "BRPMechanic" .. tostring(id), EVENT_COMBAT_EVENT)
    end
    EVENT_MANAGER:UnregisterForEvent(UnchainedHelper.name .. "BRPMechanicCombatState", EVENT_PLAYER_COMBAT_STATE)
    EVENT_MANAGER:UnregisterForUpdate(UnchainedHelper.name .. "BRPMechanicUpdate")
    UnchainedHelper.HideBRPMechanicTracker()
end


-- Blackrose Prison split tracker. Uses the arena's native raid timer and only runs in zone 1082.
function UnchainedHelper.FormatBRPTime(milliseconds)
    local ms = math.max(0, tonumber(milliseconds) or 0)
    local totalTenths = math.floor(ms / 100)
    local tenths = totalTenths % 10
    local totalSeconds = math.floor(totalTenths / 10)
    local seconds = totalSeconds % 60
    local totalMinutes = math.floor(totalSeconds / 60)
    local minutes = totalMinutes % 60
    local hours = math.floor(totalMinutes / 60)
    if hours > 0 then
        return string.format("%d:%02d:%02d.%d", hours, minutes, seconds, tenths)
    end
    return string.format("%02d:%02d.%d", minutes, seconds, tenths)
end

function UnchainedHelper.UpdateBRPSplitPosition()
    if not UnchainedHelperBRPSplitTracker or not UnchainedHelper.savedVars then return end
    UnchainedHelperBRPSplitTracker:ClearAnchors()
    UnchainedHelperBRPSplitTracker:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, UnchainedHelper.savedVars.brpSplitOffsetX or 1540, UnchainedHelper.savedVars.brpSplitOffsetY or 610)
    UnchainedHelperBRPSplitTracker:SetScale((UnchainedHelper.savedVars.brpSplitScale or 100) / 100)
end

function UnchainedHelper.HideBRPSplitTracker()
    if UnchainedHelper.uiPreviewMode then return end
    if UnchainedHelperBRPSplitTracker then
        UnchainedHelperBRPSplitTracker:SetHidden(true)
    end
end

function UnchainedHelper.ResetBRPRunSplits()
    UnchainedHelper.brpRunSplits = {}
    UnchainedHelper.brpNextSplitStep = 1
    UnchainedHelper.brpLastSplitText = ""
    UnchainedHelper.brpTrialState = 0
    UnchainedHelper.brpRunAverageDelta = {}
end

function UnchainedHelper.GetBRPSplitMode()
    if not UnchainedHelper.savedVars then return "off" end
    local mode = UnchainedHelper.savedVars.brpSplitMode
    if mode ~= "lite" and mode ~= "detailed" then mode = "off" end
    return mode
end

function UnchainedHelper.IsBRPSplitTrackerEnabled()
    return UnchainedHelper.GetBRPSplitMode() ~= "off"
end

function UnchainedHelper.SetBRPSplitMode(mode)
    if mode ~= "lite" and mode ~= "detailed" then mode = "off" end
    if not UnchainedHelper.savedVars then return end
    UnchainedHelper.savedVars.brpSplitMode = mode
    UnchainedHelper.savedVars.brpSplitModeInitialized = true
    UnchainedHelper.savedVars.showBRPSplitTracker = mode ~= "off"
    if mode == "off" then
        if UnchainedHelper.UnregisterBRPSplitTracker then UnchainedHelper.UnregisterBRPSplitTracker() end
    else
        if UnchainedHelper.RegisterBRPSplitTracker then UnchainedHelper.RegisterBRPSplitTracker() end
    end
    if UnchainedHelper.uiPreviewMode and UnchainedHelper.RefreshUIPreview then
        UnchainedHelper.RefreshUIPreview()
    end
end

function UnchainedHelper.GetBRPCheckpointAverage(step)
    if not UnchainedHelper.savedVars then return nil, 0 end
    local stats = UnchainedHelper.savedVars.brpAverageCheckpoints and UnchainedHelper.savedVars.brpAverageCheckpoints[step] or nil
    if not stats then return nil, 0 end
    local count = tonumber(stats.count) or 0
    local average = tonumber(stats.average) or 0
    if count <= 0 or average <= 0 then return nil, 0 end
    return average, count
end

function UnchainedHelper.UpdateBRPCheckpointAverage(step, totalMs)
    if not UnchainedHelper.savedVars then return end
    UnchainedHelper.savedVars.brpAverageCheckpoints = UnchainedHelper.savedVars.brpAverageCheckpoints or {}
    local stats = UnchainedHelper.savedVars.brpAverageCheckpoints[step]
    if not stats then
        stats = { average = totalMs, count = 1 }
        UnchainedHelper.savedVars.brpAverageCheckpoints[step] = stats
        return
    end
    local count = math.max(0, tonumber(stats.count) or 0)
    local average = tonumber(stats.average) or 0
    if count <= 0 or average <= 0 then
        stats.average = totalMs
        stats.count = 1
        return
    end
    local newCount = count + 1
    stats.average = average + ((totalMs - average) / newCount)
    stats.count = newCount
end

function UnchainedHelper.ResetBRPAveragePaceData()
    if UnchainedHelper.savedVars then
        UnchainedHelper.savedVars.brpAverageCheckpoints = {}
    end
    UnchainedHelper.brpRunAverageDelta = {}
    UnchainedHelper.UpdateBRPSplitTracker()
end

function UnchainedHelper.FormatBRPPaceDelta(deltaMs)
    if deltaMs == nil then return "--" end
    local value = math.floor(math.abs(deltaMs))
    local prefix = deltaMs < 0 and "-" or "+"
    if math.abs(deltaMs) < 100 then prefix = "±" end
    return prefix .. UnchainedHelper.FormatBRPTime(value)
end

function UnchainedHelper.GetBRPDisplayStep()
    local stage = UnchainedHelper.GetCurrentStage and (UnchainedHelper.GetCurrentStage() or 0) or 0
    local round = UnchainedHelper.currentRound or 0
    if stage < 1 or stage > 5 or round < 1 or round > 5 then return 0 end
    return ((stage - 1) * 5) + round
end

function UnchainedHelper.GetBRPVitalityText()
    local current = GetRaidReviveCountersRemaining and GetRaidReviveCountersRemaining() or nil
    local maximum = GetCurrentRaidStartingReviveCounters and GetCurrentRaidStartingReviveCounters() or nil
    if current == nil or maximum == nil then return "VITALITY  --" end
    return string.format("VITALITY  %d/%d", current, maximum)
end

function UnchainedHelper.LayoutBRPDetailedSplitRows()
    local detailed = UnchainedHelperBRPSplitTrackerDetailed
    if not detailed then return end

    -- The gamepad font renders taller than the old 19px row template. Anchor every
    -- row explicitly so 25 checkpoints remain a clean vertical list at console scale.
    local rowWidth = 430
    local rowHeight = 24
    local rowGap = 2
    local stageGap = 5
    local firstRowY = 58

    detailed:SetDimensions(rowWidth, 730)

    local pace = UnchainedHelperBRPSplitTrackerDetailedPace
    if pace then
        pace:ClearAnchors()
        pace:SetAnchor(TOPLEFT, detailed, TOPLEFT, 0, 0)
        pace:SetDimensions(rowWidth, 26)
    end

    local header = UnchainedHelperBRPSplitTrackerDetailedHeader
    if header then
        header:ClearAnchors()
        header:SetAnchor(TOPLEFT, detailed, TOPLEFT, 0, 30)
        header:SetDimensions(rowWidth, 24)
    end

    local y = firstRowY
    for step = 1, 25 do
        local row = _G["UnchainedHelperBRPSplitTrackerDetailedRow" .. tostring(step)]
        local roundLabel = _G["UnchainedHelperBRPSplitTrackerDetailedRow" .. tostring(step) .. "Round"]
        local timeLabel = _G["UnchainedHelperBRPSplitTrackerDetailedRow" .. tostring(step) .. "Time"]
        local deltaLabel = _G["UnchainedHelperBRPSplitTrackerDetailedRow" .. tostring(step) .. "Delta"]
        if row then
            row:ClearAnchors()
            row:SetAnchor(TOPLEFT, detailed, TOPLEFT, 0, y)
            row:SetDimensions(rowWidth, rowHeight)
        end
        if roundLabel and row then
            roundLabel:ClearAnchors()
            roundLabel:SetAnchor(LEFT, row, LEFT, 0, 0)
            roundLabel:SetDimensions(76, rowHeight)
        end
        if timeLabel and row then
            timeLabel:ClearAnchors()
            timeLabel:SetAnchor(LEFT, row, LEFT, 96, 0)
            timeLabel:SetDimensions(142, rowHeight)
        end
        if deltaLabel and row then
            deltaLabel:ClearAnchors()
            deltaLabel:SetAnchor(RIGHT, row, RIGHT, 0, 0)
            deltaLabel:SetDimensions(154, rowHeight)
        end

        y = y + rowHeight + rowGap
        if step % 5 == 0 and step < 25 then
            y = y + stageGap
        end
    end
end

function UnchainedHelper.SetBRPSplitLayout(mode)
    if not UnchainedHelperBRPSplitTracker then return end
    local detailed = mode == "detailed"
    UnchainedHelperBRPSplitTracker:SetDimensions(detailed and 458 or 340, detailed and 842 or 190)
    if UnchainedHelperBRPSplitTrackerCurrent then UnchainedHelperBRPSplitTrackerCurrent:SetHidden(detailed) end
    if UnchainedHelperBRPSplitTrackerBest then UnchainedHelperBRPSplitTrackerBest:SetHidden(detailed) end
    if UnchainedHelperBRPSplitTrackerLast then UnchainedHelperBRPSplitTrackerLast:SetHidden(detailed) end
    if UnchainedHelperBRPSplitTrackerDetailed then UnchainedHelperBRPSplitTrackerDetailed:SetHidden(not detailed) end
    if detailed then UnchainedHelper.LayoutBRPDetailedSplitRows() end
end

local function UH_SetBRPPaceColor(label, deltaMs)
    if not label then return end
    if deltaMs == nil then
        label:SetColor(0.68, 0.68, 0.68, 1)
    elseif deltaMs < -1000 then
        label:SetColor(0.34, 1.00, 0.53, 1)
    elseif deltaMs <= 1000 then
        label:SetColor(0.95, 0.95, 0.95, 1)
    elseif deltaMs <= 5000 then
        label:SetColor(1.00, 0.64, 0.18, 1)
    else
        label:SetColor(1.00, 0.30, 0.30, 1)
    end
end

function UnchainedHelper.UpdateBRPDetailedSplitRows(raidMs)
    local rawNextStep = math.max(1, UnchainedHelper.brpNextSplitStep or 1)
    local currentStep = rawNextStep <= 25 and rawNextStep or 0
    local lastCompleted = math.max(0, math.min(25, rawNextStep - 1))
    local lastDelta = lastCompleted > 0 and UnchainedHelper.brpRunAverageDelta[lastCompleted] or nil
    if UnchainedHelperBRPSplitTrackerDetailedPace then
        if lastCompleted <= 0 then
            UnchainedHelperBRPSplitTrackerDetailedPace:SetText("PACE  LEARNING")
            UH_SetBRPPaceColor(UnchainedHelperBRPSplitTrackerDetailedPace, nil)
        elseif lastDelta == nil then
            UnchainedHelperBRPSplitTrackerDetailedPace:SetText("PACE  BASELINE")
            UH_SetBRPPaceColor(UnchainedHelperBRPSplitTrackerDetailedPace, nil)
        else
            UnchainedHelperBRPSplitTrackerDetailedPace:SetText("PACE  " .. UnchainedHelper.FormatBRPPaceDelta(lastDelta))
            UH_SetBRPPaceColor(UnchainedHelperBRPSplitTrackerDetailedPace, lastDelta)
        end
    end

    for step = 1, 25 do
        local row = _G["UnchainedHelperBRPSplitTrackerDetailedRow" .. tostring(step)]
        local roundLabel = _G["UnchainedHelperBRPSplitTrackerDetailedRow" .. tostring(step) .. "Round"]
        local timeLabel = _G["UnchainedHelperBRPSplitTrackerDetailedRow" .. tostring(step) .. "Time"]
        local deltaLabel = _G["UnchainedHelperBRPSplitTrackerDetailedRow" .. tostring(step) .. "Delta"]
        if row then row:SetHidden(false) end
        local stage = math.floor((step - 1) / 5) + 1
        local round = ((step - 1) % 5) + 1
        if roundLabel then roundLabel:SetText(string.format("S%d R%d", stage, round)) end

        local total = UnchainedHelper.brpRunSplits[step]
        local delta = UnchainedHelper.brpRunAverageDelta[step]
        if total and total > 0 then
            if timeLabel then
                timeLabel:SetText(UnchainedHelper.FormatBRPTime(total))
                timeLabel:SetColor(0.95, 0.95, 0.95, 1)
            end
            if deltaLabel then
                deltaLabel:SetText(UnchainedHelper.FormatBRPPaceDelta(delta))
                UH_SetBRPPaceColor(deltaLabel, delta)
            end
            if roundLabel then roundLabel:SetColor(0.88, 0.88, 0.88, 1) end
        elseif step == currentStep and UnchainedHelper.brpTrialState == 1 then
            if timeLabel then
                timeLabel:SetText(UnchainedHelper.FormatBRPTime(raidMs))
                timeLabel:SetColor(0.96, 0.82, 0.42, 1)
            end
            if deltaLabel then
                deltaLabel:SetText("RUNNING")
                deltaLabel:SetColor(0.96, 0.82, 0.42, 1)
            end
            if roundLabel then roundLabel:SetColor(0.96, 0.82, 0.42, 1) end
        else
            if timeLabel then
                timeLabel:SetText("--:--.-")
                timeLabel:SetColor(0.42, 0.42, 0.42, 1)
            end
            if deltaLabel then
                deltaLabel:SetText("--")
                deltaLabel:SetColor(0.42, 0.42, 0.42, 1)
            end
            if roundLabel then roundLabel:SetColor(0.48, 0.48, 0.48, 1) end
        end
    end
end

function UnchainedHelper.UpdateBRPSplitTracker()
    if UnchainedHelper.uiPreviewMode then return end
    if not UnchainedHelper.IsBRPSplitTrackerEnabled() then
        UnchainedHelper.HideBRPSplitTracker()
        return
    end
    if not UnchainedHelper.IsInBlackrose or not UnchainedHelper.IsInBlackrose() then
        UnchainedHelper.HideBRPSplitTracker()
        return
    end
    if not UnchainedHelperBRPSplitTracker then return end

    local mode = UnchainedHelper.GetBRPSplitMode()
    UnchainedHelper.SetBRPSplitLayout(mode)
    UnchainedHelper.UpdateBRPSplitPosition()
    local raidMs = GetRaidDuration and GetRaidDuration() or 0
    local stage = UnchainedHelper.GetCurrentStage and (UnchainedHelper.GetCurrentStage() or 0) or 0
    local round = UnchainedHelper.currentRound or 0
    local displayStep = UnchainedHelper.GetBRPDisplayStep()
    if displayStep <= 0 then displayStep = math.min(25, math.max(1, UnchainedHelper.brpNextSplitStep or 1)) end

    local previousMs = 0
    if displayStep > 1 and UnchainedHelper.brpRunSplits then
        previousMs = UnchainedHelper.brpRunSplits[displayStep - 1] or 0
    end
    local currentSplitMs = math.max(0, raidMs - previousMs)
    local best = UnchainedHelper.savedVars.brpBestSplits and UnchainedHelper.savedVars.brpBestSplits[displayStep] or nil

    if UnchainedHelperBRPSplitTrackerTime then
        UnchainedHelperBRPSplitTrackerTime:SetText("TIME  " .. UnchainedHelper.FormatBRPTime(raidMs))
    end
    if UnchainedHelperBRPSplitTrackerProgress then
        if stage > 0 and round > 0 then
            UnchainedHelperBRPSplitTrackerProgress:SetText(string.format("STAGE %d/5  •  ROUND %d/5", stage, round))
        elseif stage > 0 then
            UnchainedHelperBRPSplitTrackerProgress:SetText(string.format("STAGE %d/5  •  ROUND --/5", stage))
        else
            UnchainedHelperBRPSplitTrackerProgress:SetText("BLACKROSE PRISON")
        end
    end
    if UnchainedHelperBRPSplitTrackerVitality then
        UnchainedHelperBRPSplitTrackerVitality:SetText(UnchainedHelper.GetBRPVitalityText())
    end

    if mode == "detailed" then
        UnchainedHelper.UpdateBRPDetailedSplitRows(raidMs)
    else
        if UnchainedHelperBRPSplitTrackerCurrent then
            UnchainedHelperBRPSplitTrackerCurrent:SetText("CURRENT  " .. UnchainedHelper.FormatBRPTime(currentSplitMs))
        end
        if UnchainedHelperBRPSplitTrackerBest then
            if best and best > 0 then
                UnchainedHelperBRPSplitTrackerBest:SetText("PB SPLIT  " .. UnchainedHelper.FormatBRPTime(best))
            else
                UnchainedHelperBRPSplitTrackerBest:SetText("PB SPLIT  --")
            end
        end
        if UnchainedHelperBRPSplitTrackerLast then
            UnchainedHelperBRPSplitTrackerLast:SetText(UnchainedHelper.brpLastSplitText or "")
        end
    end
    UnchainedHelperBRPSplitTracker:SetHidden(false)
end

function UnchainedHelper.RecordBRPSplit(durationMs)
    if not UnchainedHelper.IsBRPSplitTrackerEnabled() then return end
    if not UnchainedHelper.IsInBlackrose or not UnchainedHelper.IsInBlackrose() then return end

    local step = UnchainedHelper.brpNextSplitStep or 1
    if step < 1 or step > 25 then return end
    local totalMs = math.floor(tonumber(durationMs) or 0)
    if totalMs <= 0 then return end

    local previousMs = step > 1 and (UnchainedHelper.brpRunSplits[step - 1] or 0) or 0
    if totalMs <= previousMs then return end
    local splitMs = totalMs - previousMs

    local historicalAverage = UnchainedHelper.GetBRPCheckpointAverage(step)
    if historicalAverage then
        UnchainedHelper.brpRunAverageDelta[step] = totalMs - historicalAverage
    else
        UnchainedHelper.brpRunAverageDelta[step] = nil
    end

    UnchainedHelper.brpRunSplits[step] = totalMs
    UnchainedHelper.UpdateBRPCheckpointAverage(step, totalMs)
    UnchainedHelper.savedVars.brpBestSplits = UnchainedHelper.savedVars.brpBestSplits or {}
    local oldBest = UnchainedHelper.savedVars.brpBestSplits[step]

    local suffix = ""
    if not oldBest or oldBest <= 0 or splitMs < oldBest then
        UnchainedHelper.savedVars.brpBestSplits[step] = splitMs
        if oldBest and oldBest > 0 then
            suffix = string.format("  |c55FF88-%s|r", UnchainedHelper.FormatBRPTime(oldBest - splitMs))
        else
            suffix = "  |c55FF88NEW PB|r"
        end
    else
        suffix = string.format("  |cFF7777+%s|r", UnchainedHelper.FormatBRPTime(splitMs - oldBest))
    end

    UnchainedHelper.brpLastSplitText = string.format("SPLIT %02d  %s%s", step, UnchainedHelper.FormatBRPTime(splitMs), suffix)
    UnchainedHelper.brpNextSplitStep = step + 1
    UnchainedHelper.UpdateBRPSplitTracker()
end

function UnchainedHelper.IsBRPStandardSplitReason(reason)
    if type(reason) ~= "number" then return false end
    if reason >= 13 and reason <= 16 then return true end
    if RAID_POINT_REASON_MIN_VALUE ~= nil and reason == RAID_POINT_REASON_MIN_VALUE then return true end
    return false
end

function UnchainedHelper.BRPSplitScoreUpdate(eventCode, scoreUpdateReason, scoreAmount, totalScore)
    if not UnchainedHelper.IsBRPSplitTrackerEnabled() then return end
    if not UnchainedHelper.IsInBlackrose or not UnchainedHelper.IsInBlackrose() then return end

    local step = UnchainedHelper.brpNextSplitStep or 1
    if step <= 24 and UnchainedHelper.IsBRPStandardSplitReason(scoreUpdateReason) then
        UnchainedHelper.RecordBRPSplit(GetRaidDuration and GetRaidDuration() or 0)
        return
    end
    if RAID_POINT_REASON_KILL_BOSS ~= nil and scoreUpdateReason == RAID_POINT_REASON_KILL_BOSS then
        UnchainedHelper.RecordBRPSplit(GetRaidDuration and GetRaidDuration() or 0)
    end
end

function UnchainedHelper.BRPSplitTrialStarted()
    if not UnchainedHelper.IsInBlackrose or not UnchainedHelper.IsInBlackrose() then return end
    UnchainedHelper.ResetBRPRunSplits()
    UnchainedHelper.brpTrialState = 1
    UnchainedHelper.UpdateBRPSplitTracker()
end

function UnchainedHelper.BRPSplitTrialComplete(eventCode, trialName, score, totalTime)
    if not UnchainedHelper.IsInBlackrose or not UnchainedHelper.IsInBlackrose() then return end
    if (UnchainedHelper.brpNextSplitStep or 1) <= 25 then
        UnchainedHelper.RecordBRPSplit(totalTime or (GetRaidDuration and GetRaidDuration() or 0))
    end
    UnchainedHelper.brpTrialState = 2
    UnchainedHelper.UpdateBRPSplitTracker()
end

function UnchainedHelper.BRPSplitTrialFailed()
    if not UnchainedHelper.IsInBlackrose or not UnchainedHelper.IsInBlackrose() then return end
    UnchainedHelper.brpTrialState = 3
    UnchainedHelper.UpdateBRPSplitTracker()
end

function UnchainedHelper.RegisterBRPSplitTracker()
    local prefix = UnchainedHelper.name .. "BRPSplit"
    EVENT_MANAGER:UnregisterForEvent(prefix .. "Score", EVENT_RAID_TRIAL_SCORE_UPDATE)
    EVENT_MANAGER:UnregisterForEvent(prefix .. "Start", EVENT_RAID_TRIAL_STARTED)
    EVENT_MANAGER:UnregisterForEvent(prefix .. "Complete", EVENT_RAID_TRIAL_COMPLETE)
    EVENT_MANAGER:UnregisterForEvent(prefix .. "Failed", EVENT_RAID_TRIAL_FAILED)
    EVENT_MANAGER:UnregisterForEvent(prefix .. "Vitality", EVENT_RAID_REVIVE_COUNTER_UPDATE)
    EVENT_MANAGER:UnregisterForUpdate(prefix .. "Update")

    if not UnchainedHelper.IsBRPSplitTrackerEnabled() then
        UnchainedHelper.HideBRPSplitTracker()
        return
    end
    if not UnchainedHelper.IsInBlackrose or not UnchainedHelper.IsInBlackrose() then
        UnchainedHelper.HideBRPSplitTracker()
        return
    end

    UnchainedHelper.ResetBRPRunSplits()
    local raidMs = GetRaidDuration and GetRaidDuration() or 0
    if raidMs > 0 then
        local estimated = UnchainedHelper.GetBRPDisplayStep()
        UnchainedHelper.brpNextSplitStep = estimated > 0 and estimated or 1
        UnchainedHelper.brpTrialState = 1
    end

    EVENT_MANAGER:RegisterForEvent(prefix .. "Score", EVENT_RAID_TRIAL_SCORE_UPDATE, UnchainedHelper.BRPSplitScoreUpdate)
    EVENT_MANAGER:RegisterForEvent(prefix .. "Start", EVENT_RAID_TRIAL_STARTED, UnchainedHelper.BRPSplitTrialStarted)
    EVENT_MANAGER:RegisterForEvent(prefix .. "Complete", EVENT_RAID_TRIAL_COMPLETE, UnchainedHelper.BRPSplitTrialComplete)
    EVENT_MANAGER:RegisterForEvent(prefix .. "Failed", EVENT_RAID_TRIAL_FAILED, UnchainedHelper.BRPSplitTrialFailed)
    EVENT_MANAGER:RegisterForEvent(prefix .. "Vitality", EVENT_RAID_REVIVE_COUNTER_UPDATE, UnchainedHelper.UpdateBRPSplitTracker)
    EVENT_MANAGER:RegisterForUpdate(prefix .. "Update", 100, UnchainedHelper.UpdateBRPSplitTracker)
    UnchainedHelper.UpdateBRPSplitTracker()
end

function UnchainedHelper.UnregisterBRPSplitTracker()
    local prefix = UnchainedHelper.name .. "BRPSplit"
    EVENT_MANAGER:UnregisterForEvent(prefix .. "Score", EVENT_RAID_TRIAL_SCORE_UPDATE)
    EVENT_MANAGER:UnregisterForEvent(prefix .. "Start", EVENT_RAID_TRIAL_STARTED)
    EVENT_MANAGER:UnregisterForEvent(prefix .. "Complete", EVENT_RAID_TRIAL_COMPLETE)
    EVENT_MANAGER:UnregisterForEvent(prefix .. "Failed", EVENT_RAID_TRIAL_FAILED)
    EVENT_MANAGER:UnregisterForEvent(prefix .. "Vitality", EVENT_RAID_REVIVE_COUNTER_UPDATE)
    EVENT_MANAGER:UnregisterForUpdate(prefix .. "Update")
    UnchainedHelper.HideBRPSplitTracker()
end

-- UI layout preview. This is intentionally session-only and can be used anywhere.
-- It previews 2D HUD elements only; Blackrose world markers remain arena-coordinate based.
function UnchainedHelper.ShowUIPreviewLegend()
    if not UnchainedHelperLegend or not UnchainedHelper.savedVars then return end
    UnchainedHelper.UpdateLegendPosition()
    if UnchainedHelperLegendTitle then UnchainedHelperLegendTitle:SetText("Marker Key") end
    for i = 1, #UH_LEGEND_ORDER do
        local category = UH_LEGEND_ORDER[i]
        local info = UH_LEGEND_INFO[category]
        local row = _G["UnchainedHelperLegendRow" .. tostring(i)]
        local icon = _G["UnchainedHelperLegendRow" .. tostring(i) .. "Icon"]
        local label = _G["UnchainedHelperLegendRow" .. tostring(i) .. "Label"]
        if row and info then
            if icon then icon:SetTexture(info.texture) icon:SetHidden(false) end
            if label then label:SetText(info.label) end
            row:SetHidden(false)
        end
    end
    UnchainedHelperLegend:SetHeight(36 + (#UH_LEGEND_ORDER * 26) + 12)
    UnchainedHelperLegend:SetHidden(false)
end

local function UH_PreviewMechanicRow(index, labelText, valueText, r, g, b)
    local row = _G["UnchainedHelperBRPMechanicTrackerRow" .. tostring(index)]
    local label = _G["UnchainedHelperBRPMechanicTrackerRow" .. tostring(index) .. "Name"]
    local value = _G["UnchainedHelperBRPMechanicTrackerRow" .. tostring(index) .. "Value"]
    if not row then return end
    if not labelText then
        row:SetHidden(true)
        return
    end
    if label then label:SetText(labelText) end
    if value then
        value:SetText(valueText or "SYNCING")
        value:SetColor(r or 0.93, g or 0.93, b or 0.93, 1)
    end
    row:SetHidden(false)
end

function UnchainedHelper.RefreshUIPreview()
    if not UnchainedHelper.uiPreviewMode or not UnchainedHelper.savedVars then return end

    UnchainedHelper.UpdateSpawnCalloutPosition()
    if UnchainedHelperSpawnCalloutProgress then UnchainedHelperSpawnCalloutProgress:SetText("Round: 5/5 - Stage: 3/5") end
    if UnchainedHelperSpawnCalloutText then UnchainedHelperSpawnCalloutText:SetText("Spawning: UI PREVIEW") end
    if UnchainedHelperSpawnCallout then UnchainedHelperSpawnCallout:SetHidden(false) end

    UnchainedHelper.UpdateTotemAlertPosition()
    if UnchainedHelperTotemAlertText then UnchainedHelperTotemAlertText:SetText("TOTEM ACTIVE") end
    if UnchainedHelperTotemAlert then UnchainedHelperTotemAlert:SetHidden(false) end

    UnchainedHelper.UpdateTotemTimerPosition()
    if UnchainedHelperTotemTimerText then
        UnchainedHelperTotemTimerText:SetText("NEXT TOTEM: ~08s")
        UnchainedHelperTotemTimerText:SetColor(0.96, 0.81, 0.45, 1)
    end
    if UnchainedHelperTotemTimer then UnchainedHelperTotemTimer:SetHidden(false) end

    local previewSplitMode = UnchainedHelper.GetBRPSplitMode()
    if previewSplitMode == "off" then previewSplitMode = "lite" end
    UnchainedHelper.SetBRPSplitLayout(previewSplitMode)
    UnchainedHelper.UpdateBRPSplitPosition()
    if UnchainedHelperBRPSplitTrackerTitle then UnchainedHelperBRPSplitTrackerTitle:SetText("BRP SPLITS") end
    if UnchainedHelperBRPSplitTrackerTime then UnchainedHelperBRPSplitTrackerTime:SetText("TIME  24:18.6") end
    if UnchainedHelperBRPSplitTrackerProgress then UnchainedHelperBRPSplitTrackerProgress:SetText("STAGE 3/5  •  ROUND 5/5") end
    if UnchainedHelperBRPSplitTrackerVitality then UnchainedHelperBRPSplitTrackerVitality:SetText("VITALITY  15/15") end
    if previewSplitMode == "detailed" then
        if UnchainedHelperBRPSplitTrackerDetailedPace then
            UnchainedHelperBRPSplitTrackerDetailedPace:SetText("PACE  -00:12.6")
            UnchainedHelperBRPSplitTrackerDetailedPace:SetColor(0.34, 1.00, 0.53, 1)
        end
        for step = 1, 25 do
            local stage = math.floor((step - 1) / 5) + 1
            local round = ((step - 1) % 5) + 1
            local roundLabel = _G["UnchainedHelperBRPSplitTrackerDetailedRow" .. tostring(step) .. "Round"]
            local timeLabel = _G["UnchainedHelperBRPSplitTrackerDetailedRow" .. tostring(step) .. "Time"]
            local deltaLabel = _G["UnchainedHelperBRPSplitTrackerDetailedRow" .. tostring(step) .. "Delta"]
            if roundLabel then roundLabel:SetText(string.format("S%d R%d", stage, round)) end
            if step <= 13 then
                if timeLabel then timeLabel:SetText(UnchainedHelper.FormatBRPTime(60000 + (step * 69000))) timeLabel:SetColor(0.95, 0.95, 0.95, 1) end
                if deltaLabel then
                    local delta = (step % 3 == 0) and 2400 or -(1200 + step * 350)
                    deltaLabel:SetText(UnchainedHelper.FormatBRPPaceDelta(delta))
                    UH_SetBRPPaceColor(deltaLabel, delta)
                end
                if roundLabel then roundLabel:SetColor(0.88, 0.88, 0.88, 1) end
            elseif step == 14 then
                if timeLabel then timeLabel:SetText("24:18.6") timeLabel:SetColor(0.96, 0.82, 0.42, 1) end
                if deltaLabel then deltaLabel:SetText("RUNNING") deltaLabel:SetColor(0.96, 0.82, 0.42, 1) end
                if roundLabel then roundLabel:SetColor(0.96, 0.82, 0.42, 1) end
            else
                if timeLabel then timeLabel:SetText("--:--.-") timeLabel:SetColor(0.42, 0.42, 0.42, 1) end
                if deltaLabel then deltaLabel:SetText("--") deltaLabel:SetColor(0.42, 0.42, 0.42, 1) end
                if roundLabel then roundLabel:SetColor(0.48, 0.48, 0.48, 1) end
            end
        end
    else
        if UnchainedHelperBRPSplitTrackerCurrent then UnchainedHelperBRPSplitTrackerCurrent:SetText("CURRENT  01:06.4") end
        if UnchainedHelperBRPSplitTrackerBest then UnchainedHelperBRPSplitTrackerBest:SetText("PB SPLIT  01:03.8") end
        if UnchainedHelperBRPSplitTrackerLast then
            UnchainedHelperBRPSplitTrackerLast:SetText("LAST  01:04.9   +01.1")
            UnchainedHelperBRPSplitTrackerLast:SetColor(1.0, 0.72, 0.25, 1)
        end
    end
    if UnchainedHelperBRPSplitTracker then UnchainedHelperBRPSplitTracker:SetHidden(false) end

    UnchainedHelper.UpdateBRPMechanicPosition()
    UnchainedHelper.LayoutBRPMechanicRows()
    UH_SetMechanicPanelHeight(4)
    if UnchainedHelperBRPMechanicTrackerTitle then UnchainedHelperBRPMechanicTrackerTitle:SetText("BOSS GAUNTLET") end
    UH_PreviewMechanicRow(1, "METEOR", "18.4s", 0.38, 0.92, 0.42)
    UH_PreviewMechanicRow(2, "BUG BOMB", "12.3s", 0.93, 0.93, 0.93)
    UH_PreviewMechanicRow(3, "CURSE", "8.7s", 1.00, 0.88, 0.18)
    UH_PreviewMechanicRow(4, "BAT SWARM", "3.4s", 1.00, 0.48, 0.10)
    UH_PreviewMechanicRow(5, nil)
    if UnchainedHelperBRPMechanicTracker then UnchainedHelperBRPMechanicTracker:SetHidden(false) end

    UnchainedHelper.ShowUIPreviewLegend()
end

function UnchainedHelper.SetUIPreviewMode(enabled)
    UnchainedHelper.uiPreviewMode = enabled == true
    EVENT_MANAGER:UnregisterForUpdate(UnchainedHelper.name .. "UIPreview")
    EVENT_MANAGER:UnregisterForUpdate(UnchainedHelper.name .. "SpawnCalloutHide")
    if UnchainedHelper.uiPreviewMode then
        UnchainedHelper.totemAlertHideAt = 0
        UnchainedHelper.RefreshUIPreview()
        EVENT_MANAGER:RegisterForUpdate(UnchainedHelper.name .. "UIPreview", 500, UnchainedHelper.RefreshUIPreview)
        return
    end

    -- Restore normal HUD visibility after preview.
    if UnchainedHelperSpawnCallout then UnchainedHelperSpawnCallout:SetHidden(true) end
    if UnchainedHelperTotemAlert then UnchainedHelperTotemAlert:SetHidden(true) end
    if UnchainedHelperTotemTimer then UnchainedHelperTotemTimer:SetHidden(true) end
    if UnchainedHelperBRPSplitTracker then UnchainedHelperBRPSplitTracker:SetHidden(true) end
    if UnchainedHelperBRPMechanicTracker then UnchainedHelperBRPMechanicTracker:SetHidden(true) end
    if UnchainedHelperLegend then UnchainedHelperLegend:SetHidden(true) end

    if UnchainedHelper.IsInBlackrose and UnchainedHelper.IsInBlackrose() then
        UnchainedHelper.RefreshLegend()
        UnchainedHelper.UpdateBRPSplitTracker()
        UnchainedHelper.UpdateBRPMechanicTracker()
        UnchainedHelper.UpdateTotemSmartTimer(GetGameTimeMilliseconds and GetGameTimeMilliseconds() or 0)
    end
end

function UnchainedHelper.UpdateTimer()
    local now = GetGameTimeMilliseconds and GetGameTimeMilliseconds() or 0
    if UnchainedHelper.totemAlertHideAt and UnchainedHelper.totemAlertHideAt > 0 and now >= UnchainedHelper.totemAlertHideAt then
        UnchainedHelper.HideTotemAlert()
    end
    UnchainedHelper.UpdateTotemSmartTimer(now)

    if UnchainedHelper.eraseIconTime==0 or UnchainedHelper.eraseIconTime > GetGameTimeMilliseconds() then
    else
       UnchainedHelper.ClearIcons()
    end

    if UnchainedHelper.drawNextFightIconTime==0 or UnchainedHelper.drawNextFightIconTime > GetGameTimeMilliseconds() then
    else
       UnchainedHelper.NotifyNewWave(1)
    end

    if UnchainedHelper.RefreshCardinalMarkers then
        UnchainedHelper.RefreshCardinalMarkers(false)
    end
end



-- BRP group death cause chat.
-- Event-driven and non-persistent. We resolve the dead group member by targetUnitId
-- instead of relying on combat targetType, which is not reliable for every group event.
UnchainedHelper.deathCauseLastAnnounced = UnchainedHelper.deathCauseLastAnnounced or {}
UnchainedHelper.deathCauseLastVictimAt = UnchainedHelper.deathCauseLastVictimAt or {}
UnchainedHelper.deathCauseUnitIdToTag = UnchainedHelper.deathCauseUnitIdToTag or {}
UnchainedHelper.deathCauseTagToUnitId = UnchainedHelper.deathCauseTagToUnitId or {}
UnchainedHelper.deathCauseNameToTag = UnchainedHelper.deathCauseNameToTag or {}

local function UH_CleanCombatName(name)
    if not name or name == "" then return "" end
    if zo_strformat then
        return zo_strformat("<<C:1>>", name)
    end
    return tostring(name):gsub("%^[%a]+$", "")
end

local function UH_IsDeathGroupTag(unitTag)
    return unitTag == "player" or string.sub(unitTag or "", 1, 5) == "group"
end

local function UH_RebuildDeathNameCache()
    UnchainedHelper.deathCauseNameToTag = {}

    local function AddTag(unitTag)
        if not unitTag or unitTag == "" then return end
        local rawName = GetRawUnitName and GetRawUnitName(unitTag) or ""
        local unitName = GetUnitName and GetUnitName(unitTag) or ""
        rawName = UH_CleanCombatName(rawName)
        unitName = UH_CleanCombatName(unitName)
        if rawName ~= "" then UnchainedHelper.deathCauseNameToTag[rawName] = unitTag end
        if unitName ~= "" then UnchainedHelper.deathCauseNameToTag[unitName] = unitTag end
    end

    AddTag("player")
    local groupSize = GetGroupSize and GetGroupSize() or 0
    for i = 1, groupSize do
        local unitTag = GetGroupUnitTagByIndex and GetGroupUnitTagByIndex(i) or ("group" .. tostring(i))
        AddTag(unitTag)
    end
end

local function UH_CacheDeathUnitTag(eventCode, changeType, effectSlot, effectName, unitTag,
        beginTime, endTime, stackCount, iconName, buffType, effectType, abilityType,
        statusEffectType, unitName, unitId)
    if not UH_IsDeathGroupTag(unitTag) then return end
    if not unitId or unitId == 0 then return end

    local oldId = UnchainedHelper.deathCauseTagToUnitId[unitTag]
    if oldId and oldId ~= unitId then
        UnchainedHelper.deathCauseUnitIdToTag[oldId] = nil
    end
    UnchainedHelper.deathCauseUnitIdToTag[unitId] = unitTag
    UnchainedHelper.deathCauseTagToUnitId[unitTag] = unitId

    local cleanName = UH_CleanCombatName(unitName)
    if cleanName ~= "" then
        UnchainedHelper.deathCauseNameToTag[cleanName] = unitTag
    end
end

local function UH_GetDisplayNameFromDeathTag(unitTag)
    if not unitTag or unitTag == "" then return "Group member" end
    local displayName = GetUnitDisplayName and GetUnitDisplayName(unitTag) or ""
    if displayName and displayName ~= "" then return displayName end
    local unitName = GetUnitName and UH_CleanCombatName(GetUnitName(unitTag)) or ""
    if unitName ~= "" then return unitName end
    return "Group member"
end

local function UH_ResolveDeathUnitTag(targetUnitId, targetName)
    if targetUnitId and targetUnitId ~= 0 then
        local unitTag = UnchainedHelper.deathCauseUnitIdToTag[targetUnitId]
        if unitTag and UH_IsDeathGroupTag(unitTag) then return unitTag end
    end

    local cleanTarget = UH_CleanCombatName(targetName)
    if cleanTarget ~= "" then
        local unitTag = UnchainedHelper.deathCauseNameToTag[cleanTarget]
        if unitTag and UH_IsDeathGroupTag(unitTag) then return unitTag end
    end

    -- Group composition can change without a reload. Refresh names once before giving up.
    UH_RebuildDeathNameCache()
    if cleanTarget ~= "" then
        local unitTag = UnchainedHelper.deathCauseNameToTag[cleanTarget]
        if unitTag and UH_IsDeathGroupTag(unitTag) then return unitTag end
    end
    return nil
end

local function UH_PrintDeathCause(unitTag, sourceName, abilityName, abilityId)
    local victim = UH_GetDisplayNameFromDeathTag(unitTag)
    local now = GetGameTimeMilliseconds and GetGameTimeMilliseconds() or 0
    local previous = UnchainedHelper.deathCauseLastVictimAt[victim] or 0
    if previous > 0 and (now - previous) < 1500 then return true end

    local killer = UH_CleanCombatName(sourceName)
    local mechanic = ""
    if abilityId and abilityId > 0 and GetAbilityName then
        mechanic = UH_CleanCombatName(GetAbilityName(abilityId))
    end
    if mechanic == "" then mechanic = UH_CleanCombatName(abilityName) end

    -- Do not let a content-free DIED event suppress a better KILLING_BLOW event
    -- that may arrive immediately after it.
    if killer == "" and mechanic == "" then return false end

    UnchainedHelper.deathCauseLastVictimAt[victim] = now
    local dedupeKey = tostring(unitTag) .. ":" .. victim
    UnchainedHelper.deathCauseLastAnnounced[dedupeKey] = now

    local message
    if killer ~= "" and mechanic ~= "" then
        message = string.format("|cFF5555Unchained:|r |cFFFFFF%s|r was killed by |cFFAA55%s|r - |cFF6666%s|r", victim, killer, mechanic)
    elseif mechanic ~= "" then
        message = string.format("|cFF5555Unchained:|r |cFFFFFF%s|r was killed by |cFF6666%s|r", victim, mechanic)
    else
        message = string.format("|cFF5555Unchained:|r |cFFFFFF%s|r was killed by |cFFAA55%s|r", victim, killer)
    end

    if CHAT_SYSTEM and CHAT_SYSTEM.AddMessage then
        CHAT_SYSTEM:AddMessage(message)
    else
        d(message)
    end
    return true
end

-- EVENT_COMBAT_EVENT signature:
-- eventCode, result, isError, abilityName, abilityGraphic, abilityActionSlotType,
-- sourceName, sourceType, targetName, targetType, hitValue, powerType, damageType,
-- log, sourceUnitId, targetUnitId, abilityId, overflow
function UnchainedHelper.BRPDeathCauseCombatEvent(eventCode, result, isError, abilityName, abilityGraphic, abilityActionSlotType,
        sourceName, sourceType, targetName, targetType, hitValue, powerType, damageType, log,
        sourceUnitId, targetUnitId, abilityId, overflow)
    if isError then return end
    if result ~= ACTION_RESULT_KILLING_BLOW and result ~= ACTION_RESULT_DIED then return end
    if not UnchainedHelper.savedVars or UnchainedHelper.savedVars.showDeathCauseChat == false then return end
    if not UnchainedHelper.IsInBlackrose or not UnchainedHelper.IsInBlackrose() then return end

    local unitTag = UH_ResolveDeathUnitTag(targetUnitId, targetName)
    if not unitTag then return end
    UH_PrintDeathCause(unitTag, sourceName, abilityName, abilityId)
end

-- Leader-controlled BRP death eject/reset.
-- The crown is the only client allowed to initiate the sequence. Group members running
-- Unchained Helper respond only to a verified leader broadcast and never initiate it.
local UH_BRP_EJECT_EVENT_ID = 39
local UH_BRP_EJECT_EVENT_NAME = "UHBRPDeathEject"
local UH_BRP_RESET_UPDATE = UnchainedHelper.name .. "_BRPResetDifficultyPoll"

UnchainedHelper.brpEjectBroadcastReady = false
UnchainedHelper.brpEjectBroadcastFire = nil
UnchainedHelper.brpEjectBroadcastHandler = nil
UnchainedHelper.brpEjectBroadcastCallback = nil
UnchainedHelper.brpDeathResetActive = false
UnchainedHelper.brpDeathResetPending = false
UnchainedHelper.brpDeathResetOriginalVeteran = nil
UnchainedHelper.brpDeathResetTriggeredAt = 0

local function UH_BRPSystemMessage(text)
    local message = "|cFF5555Unchained:|r " .. tostring(text or "")
    if CHAT_SYSTEM and CHAT_SYSTEM.AddMessage then
        CHAT_SYSTEM:AddMessage(message)
    else
        d(message)
    end
end

local function UH_GetVeteranDifficultyState()
    -- Instance resets are a group-level operation. Prefer the group's effective
    -- difficulty while grouped so the crown restores exactly what the party was using.
    if IsUnitGrouped and IsUnitGrouped("player") and IsGroupUsingVeteranDifficulty then
        local value = IsGroupUsingVeteranDifficulty()
        if value ~= nil then return value == true end
    end
    if IsUnitUsingVeteranDifficulty then
        local value = IsUnitUsingVeteranDifficulty("player")
        if value ~= nil then return value == true end
    end
    if ZO_GetEffectiveDungeonDifficulty then
        return ZO_GetEffectiveDungeonDifficulty() == DUNGEON_DIFFICULTY_VETERAN
    end
    return nil
end

local function UH_TryExitBRP(attempt)
    attempt = tonumber(attempt) or 0
    if not UnchainedHelper.IsInBlackrose or not UnchainedHelper.IsInBlackrose() then return end
    if (not CanExitInstanceImmediately) or CanExitInstanceImmediately() then
        if ExitInstanceImmediately then ExitInstanceImmediately() end
        return
    end
    if attempt < 20 then
        zo_callLater(function() UH_TryExitBRP(attempt + 1) end, 250)
    end
end

local function UH_AnyGroupMemberStillInBRP()
    local groupSize = GetGroupSize and GetGroupSize() or 0
    if groupSize <= 0 then return false end
    for i = 1, groupSize do
        local unitTag = GetGroupUnitTagByIndex and GetGroupUnitTagByIndex(i) or nil
        if unitTag and unitTag ~= "" and DoesUnitExist and DoesUnitExist(unitTag) then
            local zoneIndex = GetUnitZoneIndex and GetUnitZoneIndex(unitTag) or nil
            if zoneIndex and zoneIndex > 0 and GetZoneId and GetZoneId(zoneIndex) == 1082 then
                return true
            end
        end
    end
    return false
end

function UnchainedHelper.IsBRPLeaderEjectBroadcastReady()
    return UnchainedHelper.brpEjectBroadcastReady == true and type(UnchainedHelper.brpEjectBroadcastFire) == "function"
end

function UnchainedHelper.SetupBRPLeaderEjectBroadcast()
    if UnchainedHelper.IsBRPLeaderEjectBroadcastReady() then return true end
    local LGB = _G.LibGroupBroadcast
    if not LGB or not LGB.RegisterHandler then return false end

    local okHandler, handler = pcall(function()
        return LGB:RegisterHandler("UnchainedHelperBRPReset", "UHBRPReset")
    end)
    if not okHandler or not handler then return false end

    if handler.SetDisplayName then handler:SetDisplayName("Unchained Helper BRP Reset") end
    if handler.SetDescription then handler:SetDescription("Leader-controlled Blackrose death eject and instance reset.") end

    local okEvent, fireEvent = pcall(function()
        return handler:DeclareCustomEvent(UH_BRP_EJECT_EVENT_ID, UH_BRP_EJECT_EVENT_NAME, {
            displayName = "BRP death eject",
            description = "Exit Blackrose when the current group leader triggers an Unchained reset.",
            isRelevantInCombat = true,
        })
    end)
    if not okEvent or type(fireEvent) ~= "function" then return false end

    local callback = function(unitTag)
        if not UnchainedHelper.savedVars or UnchainedHelper.savedVars.enabled == false then return end
        if not unitTag or not IsUnitGroupLeader or not IsUnitGroupLeader(unitTag) then return end
        if not UnchainedHelper.IsInBlackrose or not UnchainedHelper.IsInBlackrose() then return end
        UH_TryExitBRP(0)
    end

    local okRegister, registered = pcall(function()
        return LGB:RegisterForCustomEvent(UH_BRP_EJECT_EVENT_NAME, callback)
    end)
    if not okRegister or registered == false then return false end

    UnchainedHelper.brpEjectBroadcastHandler = handler
    UnchainedHelper.brpEjectBroadcastFire = fireEvent
    UnchainedHelper.brpEjectBroadcastCallback = callback
    UnchainedHelper.brpEjectBroadcastReady = true
    return true
end

local function UH_FinishBRPDeathReset(success, reason)
    EVENT_MANAGER:UnregisterForUpdate(UH_BRP_RESET_UPDATE)
    UnchainedHelper.brpDeathResetActive = false
    UnchainedHelper.brpDeathResetPending = false
    UnchainedHelper.brpDeathResetOriginalVeteran = nil
    if success then
        UH_BRPSystemMessage("BRP instance reset complete.")
    elseif reason and reason ~= "" then
        UH_BRPSystemMessage("BRP reset stopped - " .. reason)
    end
end

function UnchainedHelper.StartBRPDifficultyReset()
    if not UnchainedHelper.brpDeathResetPending then return end
    if not IsUnitGroupLeader or not IsUnitGroupLeader("player") then
        UH_FinishBRPDeathReset(false, "you are no longer group leader")
        return
    end
    if UnchainedHelper.IsInBlackrose and UnchainedHelper.IsInBlackrose() then return end

    local canChange = true
    if CanPlayerChangeGroupDifficulty then
        canChange = select(1, CanPlayerChangeGroupDifficulty())
    end
    if canChange == false then return false end

    local originalVeteran = UnchainedHelper.brpDeathResetOriginalVeteran
    if originalVeteran == nil then originalVeteran = UH_GetVeteranDifficultyState() end
    if originalVeteran == nil or not SetVeteranDifficulty then
        UH_FinishBRPDeathReset(false, "dungeon difficulty state unavailable")
        return true
    end
    UnchainedHelper.brpDeathResetOriginalVeteran = originalVeteran

    local oppositeVeteran = not originalVeteran
    local phase = "switch"
    local restoreRequested = false
    local phaseDeadline = (GetGameTimeMilliseconds and GetGameTimeMilliseconds() or 0) + 3000

    SetVeteranDifficulty(oppositeVeteran)
    EVENT_MANAGER:UnregisterForUpdate(UH_BRP_RESET_UPDATE)
    EVENT_MANAGER:RegisterForUpdate(UH_BRP_RESET_UPDATE, 100, function()
        if not UnchainedHelper.brpDeathResetPending then
            EVENT_MANAGER:UnregisterForUpdate(UH_BRP_RESET_UPDATE)
            return
        end
        local now = GetGameTimeMilliseconds and GetGameTimeMilliseconds() or 0
        local currentVeteran = UH_GetVeteranDifficultyState()

        if phase == "switch" then
            if currentVeteran == oppositeVeteran then
                phase = "restore"
                phaseDeadline = now + 3000
            elseif now > phaseDeadline then
                UH_FinishBRPDeathReset(false, "difficulty switch timed out")
            end
            return
        end

        if phase == "restore" then
            if currentVeteran == originalVeteran and restoreRequested then
                UH_FinishBRPDeathReset(true)
                return
            end
            if not restoreRequested then
                local canRestore = true
                if CanPlayerChangeGroupDifficulty then
                    canRestore = select(1, CanPlayerChangeGroupDifficulty())
                end
                if canRestore ~= false then
                    SetVeteranDifficulty(originalVeteran)
                    restoreRequested = true
                    phaseDeadline = now + 3000
                end
            elseif now > phaseDeadline then
                UH_FinishBRPDeathReset(false, "difficulty restore timed out")
            end
        end
    end)
    return true
end

function UnchainedHelper.ProcessPendingBRPDeathReset()
    if not UnchainedHelper.brpDeathResetPending then return end
    if not IsUnitGroupLeader or not IsUnitGroupLeader("player") then
        UH_FinishBRPDeathReset(false, "you are no longer group leader")
        return
    end
    if UnchainedHelper.IsInBlackrose and UnchainedHelper.IsInBlackrose() then return end

    local attempts = 0
    local function TryResetWhenClear()
        if not UnchainedHelper.brpDeathResetPending then return end
        attempts = attempts + 1

        if UH_AnyGroupMemberStillInBRP() then
            if attempts < 30 then
                zo_callLater(TryResetWhenClear, 500)
            else
                UH_FinishBRPDeathReset(false, "a group member is still inside Blackrose")
            end
            return
        end

        local started = UnchainedHelper.StartBRPDifficultyReset()
        if started == false then
            if attempts < 30 then
                zo_callLater(TryResetWhenClear, 500)
            else
                UH_FinishBRPDeathReset(false, "group difficulty cannot be changed")
            end
        end
    end

    zo_callLater(TryResetWhenClear, 500)
end

function UnchainedHelper.InitiateBRPDeathEjectReset(triggerText)
    if not UnchainedHelper.savedVars then return end
    if UnchainedHelper.savedVars.leaderDeathEjectReset ~= true then return end
    if not UnchainedHelper.savedVars.enabled then return end
    if not UnchainedHelper.IsInBlackrose or not UnchainedHelper.IsInBlackrose() then return end
    if not IsUnitGroupLeader or not IsUnitGroupLeader("player") then return end
    if UnchainedHelper.brpDeathResetActive then return end

    local now = GetGameTimeMilliseconds and GetGameTimeMilliseconds() or 0
    if UnchainedHelper.brpDeathResetTriggeredAt > 0 and (now - UnchainedHelper.brpDeathResetTriggeredAt) < 5000 then return end

    if not UnchainedHelper.SetupBRPLeaderEjectBroadcast() then
        UH_BRPSystemMessage("leader eject/reset requires LibGroupBroadcast on the group clients.")
        return
    end

    local handler = UnchainedHelper.brpEjectBroadcastHandler
    if handler and handler.IsCustomEventEnabled and not handler:IsCustomEventEnabled(UH_BRP_EJECT_EVENT_ID) then
        UH_BRPSystemMessage("BRP death eject broadcast is disabled in LibGroupBroadcast settings.")
        return
    end

    UnchainedHelper.brpDeathResetTriggeredAt = now
    UnchainedHelper.brpDeathResetActive = true
    UnchainedHelper.brpDeathResetPending = true
    UnchainedHelper.brpDeathResetOriginalVeteran = UH_GetVeteranDifficultyState()

    local okSend, sendResult = pcall(UnchainedHelper.brpEjectBroadcastFire)
    if not okSend or sendResult == false then
        UH_FinishBRPDeathReset(false, "group eject broadcast could not be sent")
        return
    end

    UH_BRPSystemMessage((triggerText or "reset trigger reached") .. " - crown ejecting group; BRP reset queued.")

    -- Queue the broadcast first, then give it a short head start before the crown exits.
    -- UH_TryExitBRP retries briefly if ESO has not made immediate exit available yet
    -- (for example, during the death transition).
    zo_callLater(function()
        if not UnchainedHelper.brpDeathResetPending then return end
        if UnchainedHelper.IsInBlackrose and not UnchainedHelper.IsInBlackrose() then
            UnchainedHelper.ProcessPendingBRPDeathReset()
            return
        end
        UH_TryExitBRP(0)
    end, 750)
end

function UnchainedHelper.BRPDeathStateChanged(eventCode, unitTag, isDead)
    if not isDead then return end
    if not UnchainedHelper.savedVars then return end
    if not UnchainedHelper.IsInBlackrose or not UnchainedHelper.IsInBlackrose() then return end
    if unitTag ~= "player" and string.sub(unitTag or "", 1, 5) ~= "group" then return end

    if UnchainedHelper.savedVars.leaderDeathEjectReset == true and IsUnitGroupLeader and IsUnitGroupLeader("player") then
        UnchainedHelper.InitiateBRPDeathEjectReset("death detected")
    end

    if UnchainedHelper.savedVars.showDeathCauseChat == false then return end

    local victim = UH_GetDisplayNameFromDeathTag(unitTag)
    local deathAt = GetGameTimeMilliseconds and GetGameTimeMilliseconds() or 0

    -- Give the direct ACTION_RESULT_KILLING_BLOW callback a fraction of a second to arrive.
    -- Nothing is persisted; this is only a one-shot fallback for the current death.
    zo_callLater(function()
        if not UnchainedHelper.savedVars or UnchainedHelper.savedVars.showDeathCauseChat == false then return end
        local announcedAt = UnchainedHelper.deathCauseLastVictimAt[victim] or 0
        if announcedAt >= deathAt - 100 and announcedAt <= deathAt + 1000 then return end

        local message = string.format("|cFF5555Unchained:|r |cFFFFFF%s|r died - cause unavailable", victim)
        if CHAT_SYSTEM and CHAT_SYSTEM.AddMessage then
            CHAT_SYSTEM:AddMessage(message)
        else
            d(message)
        end
        UnchainedHelper.deathCauseLastVictimAt[victim] = GetGameTimeMilliseconds and GetGameTimeMilliseconds() or deathAt
    end, 450)
end

function UnchainedHelper.RegisterBRPDeathCauseChat()
    UnchainedHelper.UnregisterBRPDeathCauseChat()
    if not UnchainedHelper.savedVars then return end
    local needDeathChat = UnchainedHelper.savedVars.showDeathCauseChat ~= false
    local needLeaderReset = UnchainedHelper.savedVars.leaderDeathEjectReset == true
    if not needDeathChat and not needLeaderReset then return end
    if not UnchainedHelper.IsInBlackrose or not UnchainedHelper.IsInBlackrose() then return end

    if needDeathChat then
        UnchainedHelper.deathCauseUnitIdToTag = {}
        UnchainedHelper.deathCauseTagToUnitId = {}
        UnchainedHelper.deathCauseNameToTag = {}
        UH_RebuildDeathNameCache()

        -- Cache the transient unitId -> group unitTag relationship. Combat targetType is
        -- not reliable enough to use as the victim filter, but targetUnitId is.
        local groupCacheEvent = UnchainedHelper.name .. "_DeathCauseCacheGroup"
        local playerCacheEvent = UnchainedHelper.name .. "_DeathCauseCachePlayer"
        EVENT_MANAGER:RegisterForEvent(groupCacheEvent, EVENT_EFFECT_CHANGED, UH_CacheDeathUnitTag)
        EVENT_MANAGER:AddFilterForEvent(groupCacheEvent, EVENT_EFFECT_CHANGED, REGISTER_FILTER_UNIT_TAG_PREFIX, "group")
        EVENT_MANAGER:RegisterForEvent(playerCacheEvent, EVENT_EFFECT_CHANGED, UH_CacheDeathUnitTag)
        EVENT_MANAGER:AddFilterForEvent(playerCacheEvent, EVENT_EFFECT_CHANGED, REGISTER_FILTER_UNIT_TAG_PREFIX, "player")

        -- Do not filter by TARGET_COMBAT_UNIT_TYPE here. Some valid group-member combat
        -- events report an unexpected targetType; resolve targetUnitId against the cache.
        local killingBlowEvent = UnchainedHelper.name .. "_DeathCauseKillingBlow"
        local diedEvent = UnchainedHelper.name .. "_DeathCauseDied"
        EVENT_MANAGER:RegisterForEvent(killingBlowEvent, EVENT_COMBAT_EVENT, UnchainedHelper.BRPDeathCauseCombatEvent)
        EVENT_MANAGER:AddFilterForEvent(killingBlowEvent, EVENT_COMBAT_EVENT,
            REGISTER_FILTER_COMBAT_RESULT, ACTION_RESULT_KILLING_BLOW,
            REGISTER_FILTER_IS_ERROR, false)
        EVENT_MANAGER:RegisterForEvent(diedEvent, EVENT_COMBAT_EVENT, UnchainedHelper.BRPDeathCauseCombatEvent)
        EVENT_MANAGER:AddFilterForEvent(diedEvent, EVENT_COMBAT_EVENT,
            REGISTER_FILTER_COMBAT_RESULT, ACTION_RESULT_DIED,
            REGISTER_FILTER_IS_ERROR, false)
    end

    local playerDeathEvent = UnchainedHelper.name .. "_DeathStatePlayer"
    local groupDeathEvent = UnchainedHelper.name .. "_DeathStateGroup"
    EVENT_MANAGER:RegisterForEvent(playerDeathEvent, EVENT_UNIT_DEATH_STATE_CHANGED, UnchainedHelper.BRPDeathStateChanged)
    EVENT_MANAGER:AddFilterForEvent(playerDeathEvent, EVENT_UNIT_DEATH_STATE_CHANGED, REGISTER_FILTER_UNIT_TAG_PREFIX, "player")
    EVENT_MANAGER:RegisterForEvent(groupDeathEvent, EVENT_UNIT_DEATH_STATE_CHANGED, UnchainedHelper.BRPDeathStateChanged)
    EVENT_MANAGER:AddFilterForEvent(groupDeathEvent, EVENT_UNIT_DEATH_STATE_CHANGED, REGISTER_FILTER_UNIT_TAG_PREFIX, "group")
end

function UnchainedHelper.UnregisterBRPDeathCauseChat()
    EVENT_MANAGER:UnregisterForEvent(UnchainedHelper.name .. "_DeathCauseKillingBlow", EVENT_COMBAT_EVENT)
    EVENT_MANAGER:UnregisterForEvent(UnchainedHelper.name .. "_DeathCauseDied", EVENT_COMBAT_EVENT)
    EVENT_MANAGER:UnregisterForEvent(UnchainedHelper.name .. "_DeathCauseCacheGroup", EVENT_EFFECT_CHANGED)
    EVENT_MANAGER:UnregisterForEvent(UnchainedHelper.name .. "_DeathCauseCachePlayer", EVENT_EFFECT_CHANGED)
    EVENT_MANAGER:UnregisterForEvent(UnchainedHelper.name .. "_DeathStatePlayer", EVENT_UNIT_DEATH_STATE_CHANGED)
    EVENT_MANAGER:UnregisterForEvent(UnchainedHelper.name .. "_DeathStateGroup", EVENT_UNIT_DEATH_STATE_CHANGED)
    UnchainedHelper.deathCauseLastAnnounced = {}
    UnchainedHelper.deathCauseLastVictimAt = {}
    UnchainedHelper.deathCauseUnitIdToTag = {}
    UnchainedHelper.deathCauseTagToUnitId = {}
    UnchainedHelper.deathCauseNameToTag = {}
end

function UnchainedHelper.UnregisterZoneEvents()
    if UnchainedGroupBuffOutlines then UnchainedGroupBuffOutlines.Stop() end
    if UnchainedBossMarkers then UnchainedBossMarkers.Stop() end
    UnchainedHelper.HideSpawnCallout()
    EVENT_MANAGER:UnregisterForEvent(UnchainedHelper.name .. "Ability" .. 114578, EVENT_COMBAT_EVENT)
    EVENT_MANAGER:UnregisterForEvent(UnchainedHelper.name .. "Announcement", EVENT_DISPLAY_ANNOUNCEMENT)
    EVENT_MANAGER:UnregisterForUpdate(UnchainedHelper.name.."Update")
    EVENT_MANAGER:UnregisterForEvent(UnchainedHelper.name .. "TotemDetector", EVENT_COMBAT_EVENT)
    UnchainedHelper.HideTotemAlert()
    UnchainedHelper.ResetTotemSmartTimer()
    UnchainedHelper.ClearIcons(false, true)
    if UnchainedHelper.UnregisterBRPSplitTracker then UnchainedHelper.UnregisterBRPSplitTracker() end
    if UnchainedHelper.UnregisterBRPMechanicTracker then UnchainedHelper.UnregisterBRPMechanicTracker() end
    if UnchainedHelper.UnregisterBRPDeathCauseChat then UnchainedHelper.UnregisterBRPDeathCauseChat() end
    UnchainedHelper.brpMechanicStage = 0
end

function UnchainedHelper.PlayerActivated()
    -- PlayerActivated can fire more than once on console. Always reset our registrations first
    -- so we do not duplicate chat output, combat-event callbacks, or marker timers.
    UnchainedHelper.UnregisterZoneEvents()

	if GetZoneId(GetUnitZoneIndex("player")) == 1082 and UnchainedHelper.savedVars.enabled then
	    d("Unchained Helper Active "..UnchainedHelper.version)

        if not UnchainedHelper.HasMarkerRuntime() then
            UnchainedHelper.WarnMissingMarkerRuntime(true)
        end

        EVENT_MANAGER:RegisterForEvent(UnchainedHelper.name .. "Ability" .. 114578, EVENT_COMBAT_EVENT, UnchainedHelper.PortalSpawn)
	    EVENT_MANAGER:AddFilterForEvent(UnchainedHelper.name .. "Ability" .. 114578, EVENT_COMBAT_EVENT, REGISTER_FILTER_ABILITY_ID, 114578)

        EVENT_MANAGER:RegisterForEvent(UnchainedHelper.name .. "Announcement", EVENT_DISPLAY_ANNOUNCEMENT, UnchainedHelper.Announcement)
        EVENT_MANAGER:RegisterForUpdate(UnchainedHelper.name.."Update", 1000, UnchainedHelper.UpdateTimer)

        if UnchainedBossMarkers then UnchainedBossMarkers.Start(UnchainedHelper.savedVars) end
        if UnchainedGroupBuffOutlines then UnchainedGroupBuffOutlines.Start(UnchainedHelper.savedVars) end
        UnchainedHelper.RegisterTotemDetector()
        if UnchainedHelper.RegisterBRPSplitTracker then UnchainedHelper.RegisterBRPSplitTracker() end
        if UnchainedHelper.RegisterBRPMechanicTracker then UnchainedHelper.RegisterBRPMechanicTracker() end
        if UnchainedHelper.RegisterBRPDeathCauseChat then UnchainedHelper.RegisterBRPDeathCauseChat() end



        -- Normal Blackrose uses the same zone and fixed world-coordinate table.
        -- Normal Blackrose marker preview is allowed when enabled.
        if UnchainedHelper.savedVars.previewOnEntry then
            UnchainedHelper.nextStage = 1
            UnchainedHelper.nextRound = 1
            UnchainedHelper.nextWave = 1
            UnchainedHelper.NotifyNewWave(1)
        end

        if UnchainedHelper.RefreshCardinalMarkers then
            UnchainedHelper.RefreshCardinalMarkers(true)
        end

    else

        UnchainedHelper.UnregisterZoneEvents()

        if UnchainedHelperLegend and not UnchainedHelper.uiPreviewMode then UnchainedHelperLegend:SetHidden(true) end

        if UnchainedHelper.brpDeathResetPending and UnchainedHelper.ProcessPendingBRPDeathReset then
            UnchainedHelper.ProcessPendingBRPDeathReset()
        end

    end
end

function UnchainedHelper.Init(event, addon)
	if addon ~= UnchainedHelper.name then return end

	UnchainedHelper.inCombat = IsUnitInCombat("player")


    UnchainedHelper.savedVars = ZO_SavedVars:New(UnchainedHelper.name.."SavedVars", UnchainedHelper.varVersion, nil, UnchainedHelper.defaults)
    -- Retire obsolete settings without changing the independent death-reset option.
    UnchainedHelper.savedVars.leaderVitalityEjectReset = nil
    UnchainedHelper.savedVars.leaderVitalityThreshold = nil
    if not UnchainedHelper.savedVars.groupBuffStandardCalibration31 then
        if UnchainedHelper.savedVars.groupBuffStandardRadius == 8 then
            UnchainedHelper.savedVars.groupBuffStandardRadius = 6.5
        end
        UnchainedHelper.savedVars.groupBuffStandardCalibration31 = true
    end
    if UnchainedHelper.SetupBRPLeaderEjectBroadcast then UnchainedHelper.SetupBRPLeaderEjectBroadcast() end
    if UnchainedHelper.savedVars.brpSplitModeInitialized ~= true then
        UnchainedHelper.savedVars.brpSplitMode = UnchainedHelper.savedVars.showBRPSplitTracker == true and "lite" or "off"
        UnchainedHelper.savedVars.brpSplitModeInitialized = true
    end
    if UnchainedHelper.savedVars.brpSplitMode ~= "lite" and UnchainedHelper.savedVars.brpSplitMode ~= "detailed" then
        UnchainedHelper.savedVars.brpSplitMode = "off"
    end
    UnchainedHelper.savedVars.showBRPSplitTracker = UnchainedHelper.savedVars.brpSplitMode ~= "off"
    UnchainedHelper.uiPreviewMode = false
    UnchainedHelper.UpdateSpawnCalloutPosition()
    if UnchainedHelper.UpdateTotemAlertPosition then UnchainedHelper.UpdateTotemAlertPosition() end
    if UnchainedHelper.UpdateTotemTimerPosition then UnchainedHelper.UpdateTotemTimerPosition() end
    if UnchainedHelper.UpdateBRPSplitPosition then UnchainedHelper.UpdateBRPSplitPosition() end
    if UnchainedHelper.UpdateBRPMechanicPosition then UnchainedHelper.UpdateBRPMechanicPosition() end
    UnchainedHelper.InstallSigilBlocker()
    UnchainedHelper.UpdateLegendPosition()
    UnchainedHelper.RefreshLegend()
	UnchainedHelper.setupMenu()

	EVENT_MANAGER:UnregisterForEvent(UnchainedHelper.name.."Load", EVENT_ADD_ON_LOADED)
	EVENT_MANAGER:RegisterForEvent(UnchainedHelper.name .. "_PlayerActivated", EVENT_PLAYER_ACTIVATED, UnchainedHelper.PlayerActivated)
    EVENT_MANAGER:RegisterForEvent(UnchainedHelper.name .. "_ZoneChanged", EVENT_ZONE_CHANGED, function()
        if UnchainedHelper.SpaceMarkers and UnchainedHelper.SpaceMarkers.RefreshPositions then
            UnchainedHelper.SpaceMarkers.RefreshPositions()
        end
        if not UnchainedHelper.IsInBlackrose or not UnchainedHelper.IsInBlackrose() then
            if UnchainedHelper.HideLegend then UnchainedHelper.HideLegend() end
        end
    end)
end

EVENT_MANAGER:RegisterForEvent(UnchainedHelper.name.."Load", EVENT_ADD_ON_LOADED, UnchainedHelper.Init)











--[[
    --------------- ARENA 5 TEMPLATE ----------------
    elseif s == 5 and r == 6 and w == 6 then

        UnchainedHelper.marker(96253,48130,32732, "1",false) -- one
        UnchainedHelper.marker(95348,48132,32684, "2",false) -- two
        UnchainedHelper.marker(95566,48112,28918, "3",false) -- three
        UnchainedHelper.marker(96371,48125,28909, "4",false) -- four
        UnchainedHelper.marker(95858,48142,32705, "5",false) -- five
        UnchainedHelper.marker(95910,48142,28889, "6",false) -- six
        UnchainedHelper.marker(96755,48120,30730, "7",false) -- seven
        UnchainedHelper.marker(95588,48095,31201, "8",false) -- eight
        UnchainedHelper.marker(95631,48091,30258, "9",false) -- nine
        UnchainedHelper.marker(96244,48099,30895, "group", "",false) -- group

        if nextFight==0 then
            UnchainedHelper.eraseIconTime = GetGameTimeMilliseconds() + UnchainedHelper.savedVars.removeMarkerSeconds * 1000 -- remove icons after X seconds
            UnchainedHelper.drawNextFightIconTime= GetGameTimeMilliseconds() + (UnchainedHelper.savedVars.removeMarkerSeconds+UnchainedHelper.savedVars.nextMarkerSeconds) * 1000  -- display next fight after 15 seconds
            UnchainedHelper.nextRound = 1
            UnchainedHelper.nextWave = 2
        end





    --------------- ARENA 4 TEMPLATE ----------------
    elseif s == 4 and r == 6 and w == 6 then

        UnchainedHelper.marker(106159,50675,38636, "1",false) -- one
        UnchainedHelper.marker(106210,50675,37042, "2",false) -- two
        UnchainedHelper.marker(108147,50695,35527, "3",false) -- three
        UnchainedHelper.marker(110767,50694,37519, "4",false) -- four
        UnchainedHelper.marker(110637,50693,38991, "5",false) -- five
        UnchainedHelper.marker(110684,50676,38578, "6",false) -- six
        UnchainedHelper.marker(106222,50677,38148, "7",false) -- seven
        UnchainedHelper.marker(107711,50682,35435, "8",false) -- eight
        UnchainedHelper.marker(0,53916,51631, "9",false) -- nine
        UnchainedHelper.marker(108656,50675,37895, "group", "",false) -- group

        if nextFight==0 then
            UnchainedHelper.eraseIconTime = GetGameTimeMilliseconds() + UnchainedHelper.savedVars.removeMarkerSeconds * 1000 -- remove icons after X seconds
            UnchainedHelper.drawNextFightIconTime= GetGameTimeMilliseconds() + (UnchainedHelper.savedVars.removeMarkerSeconds+UnchainedHelper.savedVars.nextMarkerSeconds) * 1000  -- display next fight after 15 seconds
            UnchainedHelper.nextRound = 1
            UnchainedHelper.nextWave = 2
        end



    --------------- ARENA 3 TEMPLATE ----------------
    elseif s == 3 and r == 6 and w == 6 then

        UnchainedHelper.marker(97698,53898,47113, "1","",false) -- one
        UnchainedHelper.marker(96204,53905,47039, "2","",false) -- two
        UnchainedHelper.marker(99234,53909,49000, "3","",false) -- three
        UnchainedHelper.marker(97440,53909,51627, "4","",false) -- four
        UnchainedHelper.marker(96027,53908,51601, "5","",false) -- five
        UnchainedHelper.marker(99271,53908,48506, "6","",false) -- six
        UnchainedHelper.marker(96599,53917,47065, "7","",false) -- seven
        UnchainedHelper.marker(96579,53925,51589, "8","",false) -- eight
        UnchainedHelper.marker(96337,53916,51631, "9","",false) -- nine
        UnchainedHelper.marker(97037,53906,49474, "group", "",false) -- group

        if nextFight==0 then
            UnchainedHelper.eraseIconTime = GetGameTimeMilliseconds() + UnchainedHelper.savedVars.removeMarkerSeconds * 1000 -- remove icons after X seconds
            UnchainedHelper.drawNextFightIconTime= GetGameTimeMilliseconds() + (UnchainedHelper.savedVars.removeMarkerSeconds+UnchainedHelper.savedVars.nextMarkerSeconds) * 1000  -- display next fight after 15 seconds
            UnchainedHelper.nextRound = 1
            UnchainedHelper.nextWave = 2
        end




    --------------- ARENA 2 TEMPLATE ----------------
    elseif s == 2 and r == 6 and w == 6 then
        UnchainedHelper.marker(92967,57153,63974, "1",false) -- one
        UnchainedHelper.marker(90086,57147,61117, "2",false) -- two
        UnchainedHelper.marker(88345,57153,64110, "3",false) -- three
        UnchainedHelper.marker(88236,57144,62666, "4",false) -- four
        UnchainedHelper.marker(92962,57149,64405, "5",false) -- five
        UnchainedHelper.marker(92896,57158,62884, "6",false) -- six
        UnchainedHelper.marker(88304,57154,63792, "7",false) -- seven
        UnchainedHelper.marker(89784,57152,61143, "8",false) -- eight
        UnchainedHelper.marker(89653,57151,61676, "group", "",false) -- group
        if nextFight==0 then
            UnchainedHelper.eraseIconTime = GetGameTimeMilliseconds() + UnchainedHelper.savedVars.removeMarkerSeconds * 1000 -- remove icons after X seconds
            UnchainedHelper.drawNextFightIconTime= GetGameTimeMilliseconds() + (UnchainedHelper.savedVars.removeMarkerSeconds+UnchainedHelper.savedVars.nextMarkerSeconds) * 1000  -- display next fight after 15 seconds
            UnchainedHelper.nextRound = 1
            UnchainedHelper.nextWave = 2
        end


    --------------- ARENA 1 TEMPLATE ----------------
    elseif s == 1 and r == 6 and w == 6 then
        UnchainedHelper.marker(104111,60951,70730, "1",false) -- one
        UnchainedHelper.marker(103023,60951,70699, "2",false) -- two
        UnchainedHelper.marker(102669,60951,70674, "3",false) -- three
        UnchainedHelper.marker(104147,60951,66109, "4",false) -- four
        UnchainedHelper.marker(102946,60951,66175, "5",false) -- five
        UnchainedHelper.marker(102637,60951,66181, "6",false) -- six
        UnchainedHelper.marker(105786,60955,67598, "7",false) -- seven
        UnchainedHelper.marker(105911,60951,68075, "8",false) -- eight
        UnchainedHelper.marker(104158,60950,66667, "group", "",false) -- group
        if nextFight==0 then
            UnchainedHelper.eraseIconTime = GetGameTimeMilliseconds() + UnchainedHelper.savedVars.removeMarkerSeconds * 1000 -- remove icons after X seconds
            UnchainedHelper.drawNextFightIconTime= GetGameTimeMilliseconds() + (UnchainedHelper.savedVars.removeMarkerSeconds+UnchainedHelper.savedVars.nextMarkerSeconds) * 1000  -- display next fight after 15 seconds
            UnchainedHelper.nextRound = 4
            UnchainedHelper.nextWave = 2
        end
    end
    --]]