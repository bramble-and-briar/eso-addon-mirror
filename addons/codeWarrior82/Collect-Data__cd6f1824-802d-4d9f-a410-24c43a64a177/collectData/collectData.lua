--[[
/cdstart    Start recording combat, effect, and boss detection events
/cdstop     Stop recording and save the current session
/cdshow     Show saved sessions and section counts in chat
/cddelete   Delete all saved sessions and reset to Session 1
]]

local collectData = {}
collectData.name = "collectData"
local appName = "collectData"

collectData.active = false
collectData.sessions = {}
collectData.currentSession = nil
collectData.nextSessionNumber = 1
collectData.savedVariables = nil

local MAX_EVENTS_PER_SECTION = 200
local BOSS_UNIT_TAGS = { "boss1", "boss2", "boss3", "boss4", "boss5", "boss6" }

-- ============================================================================
-- WATCHLIST CONFIGURATION (Populate these 2 lists with your IDs and strings)
-- ============================================================================
local WATCHLIST = {
    abilityIds = {

        -- SANITY'S EDGE
        -- ====================================================================================
        -- TRASH & SHARED ADDS
        [139581] = true, -- Pummel
        [162783] = true, -- Seethe Enragement
        [165972] = true, -- Hindered
        [183778] = true, -- Enraged Atronach Inferno
        [183784] = true, -- Enraged Atronach Flare
        [186000] = true, -- Vivify
        [186685] = true, -- Butcher
        [186898] = true, -- Lightning Rod Slam
        [186969] = true, -- Double Strike
        [187090] = true, -- Spray
        [187091] = true, -- Corrupt
        [187118] = true, -- Defile
        [187427] = true, -- Bludgeon
        [187540] = true, -- Eagle Eye Shot
        [192651] = true, -- Uppercut
        [199179] = true, -- Raze
        -- BOSS 1: EXARCHANIC YASEYLA
        [183660] = true, -- Fire Bomb Toss
        [188188] = true, -- Ignite
        [183768] = true, -- Frost Bomb
        [185392] = true, -- Frost Bomb
        [185403] = true, -- Frost Bomb Applied
        [183790] = true, -- Tomb Frost Bomb 1
        [183783] = true, -- Tomb Frost Bomb 2
        [192304] = true, -- Tomb Frost Bomb 3
        [191049] = true, -- Tomb Frost Bomb 4
        [188065] = true, -- Tomb Frost Bomb 5
        [199254] = true, -- Tomb Frost Bomb 6
        [185406] = true, -- Tomb Frost Bomb 7
        [190538] = true, -- Tomb Icey Collapse 1
        [192303] = true, -- Tomb Icey Collapse 2
        [184823] = true, -- Shrapnel
        [199131] = true, -- Shrapnel
        [183803] = true, -- Knife Blast
        [183804] = true, -- Knife Blast 2
        [184540] = true, -- Chain Pull
        [184633] = true, -- Hamstrung Strike
        [185071] = true, -- Vengeful Strike
        [184041] = true, -- Vanton's Clarity Portal Synergy
        [184802] = true, -- True Shot
        [184999] = true, -- Charged Headbutt
        [185002] = true, -- Charged Headbutt 2
        [185000] = true, -- Charged Headbutt 3
        [191133] = true, -- Wamasu Charge 1
        [191139] = true, -- Wamasu Charge 2
        [191134] = true, -- Wamasu Charge 3
        [200544] = true, -- Wamasu Charge 4
        [200558] = true, -- Wamasu Charge 5
        [200559] = true, -- Wamasu Charge 6
        [183598] = true, -- Overwhelming Lightning 1
        [198510] = true, -- Overwhelming Lightning 2
        [183599] = true, -- Overwhelming Lightning 3
        -- BOSS 2: ARCHWIZARD TWELVANE & CHIMERA
        [186884] = true, -- Field
        [183858] = true, -- Chain Lightning
        [183898] = true, -- Chain Lightning
        [183911] = true, -- Chain Lightning
        [183913] = true, -- Chain Lightning
        [184033] = true, -- Chain Lightning
        [184028] = true, -- Chain Lightning
        [184036] = true, -- Chain Lightning
        [184032] = true, -- Chain Lightning
        [184029] = true, -- Chain Lightning
        [184030] = true, -- Chain Lightning
        [183915] = true, -- Chain Lightning
        [183917] = true, -- Chain Lightning
        [183885] = true, -- Chain Lightning
        [184063] = true, -- Chain Circuit Debuff
        [184068] = true, -- Chain Circuit Debuff
        [184066] = true, -- Chain Circuit Debuff
        [184067] = true, -- Chain Circuit Debuff
        [199235] = true, -- Circuit Charge
        [183640] = true, -- Mantle: Gryphon
        [184983] = true, -- Mantle: Lion
        [184984] = true, -- Mantle: Wamasu
        [198176] = true, -- Mantle: Gryphon Spawn
        [198177] = true, -- Mantle: Lion Spawn
        [198178] = true, -- Mantle: Wamasu Spawn
        [186937] = true, -- Maul
        [184275] = true, -- Arctic Shred
        [187002] = true, -- Gryphon Peck
        [199132] = true, -- Gryphon Wind Lance
        [186948] = true, -- Inferno
        [186953] = true, -- Inferno Debuff
        [186952] = true, -- Inferno Debuff
        [198613] = true, -- Inferno Meteor
        [198619] = true, -- Inferno Sunburst
        [186960] = true, -- Lightning Bolt
        [199119] = true, -- Wamasu Impending Storm
        [186995] = true, -- Wamasu Repulsion Shock
        [185041] = true, -- Petrify
        [185038] = true, -- Petrify
        [185039] = true, -- Petrify
        -- BOSS 3: ANSUUL THE TORMENTOR
        [187059] = true, -- Sunburst
        [199344] = true, -- Sunburst
        [199346] = true, -- Sunburst Damage
        [187246] = true, -- Phobic Bolts
        [187248] = true, -- Phobic Claws
        [185117] = true, -- Manic Phobia
        [185123] = true, -- Manic Phobia
        [185171] = true, -- Manic Phobia
        [185251] = true, -- Manic Phobia
        [184707] = true, -- Poisoned Mind
        [184709] = true, -- Poisoned Mind
        [184710] = true, -- Poisoned Mind
        [184711] = true, -- Poisoned Mind
        [199644] = true, -- Poisoned Mind
        [189163] = true, -- Wrathstorm
        [198759] = true, -- Wrathstorm
        [189167] = true, -- Wrathstorm Damage
        [184621] = true, -- Wrack
        [186728] = true, -- Calamity
        [198482] = true, -- Execute
        [198797] = true, -- Execute
        [183855] = true, -- The Ritual
        [188760] = true, -- Breakdown
        [188766] = true, -- Red Split Breakdown
        [188768] = true, -- Blue Split Breakdown
        [188769] = true, -- Green Split Breakdown
        [187186] = true, -- Attuned

        -- ====================================================================================

    },
    nameFilters = {
        -- SANITY'S EDGE
        -- ====================================================================================
        "agony",                -- 2-minute portal lockout debuff
        "vanton",               -- Active buff (separate from synergy 184041)
        "deflect",              -- Damage-reflection buff Yaseyla gains during Shrapnel
        "hemorrhage",           -- Oblivion bleed applied by Knife Blast and Slash
        "armor shred",          -- Tank debuff applied by Hamstrung Strike
        "coruscating",          -- Catches Coruscating Field & Coruscating Orb variants
        "blizzard",             -- Twelvane's ice fan AoE
        "circle of immolation", -- Twelvane's donut fire AoE
        "fiery consumption",    -- Lion Control Pathway Simulacrum burn
        "simulacrum",           -- Simulacrum entities & explosion IDs
        "explosion",            -- Explosion events
        "crystal",              -- Constellation crystal entities & puzzle triggers
        "astral",               -- Astral puzzle events
        "overload",             -- Overload puzzle/fail triggers
        "attun",                -- Catches Attuned, Attun, and Attunement color crystal debuffs
        "split",                -- Split phase mechanics & color debuffs
        "portal",

        -- ====================================================================================
        "Sword Swirl",
        "Swirl",
    },
}

-- ==================
-- CHAT OUTPUT HELPER
-- ==================
local chatInstance = nil

local function printMessage(msg)
    if LibChatMessage then
        if not chatInstance then
            chatInstance = LibChatMessage(appName, "MA")
        end
        chatInstance:Print(msg)
    else
        CHAT_SYSTEM:AddMessage("[" .. appName .. "] " .. tostring(msg))
    end
end

-- ============================
-- WATCHLIST MATCHING & CACHING
-- ============================
local loweredNameFilters = {}
local nameMatchCache = {}
local seenEventKeys = {}

local function RebuildFilterCache()
    loweredNameFilters = {}
    nameMatchCache = {}
    seenEventKeys = {}

    for _, pattern in ipairs(WATCHLIST.nameFilters) do
        if type(pattern) == "string" and pattern ~= "" then
            table.insert(loweredNameFilters, pattern:lower())
        end
    end
end

local function CleanText(value)
    if not value or value == "" then return "Unknown" end
    return zo_strformat and zo_strformat("<<1>>", value) or tostring(value)
end

local function ResolveAbilityName(abilityId, rawName)
    if rawName and rawName ~= "" then
        return CleanText(rawName)
    end
    if abilityId and abilityId > 0 then
        local apiName = GetAbilityName(abilityId)
        if apiName and apiName ~= "" then
            return CleanText(apiName)
        end
    end
    return "Unknown"
end

local function GetTimestampSeconds()
    local ms = GetGameTimeMilliseconds and GetGameTimeMilliseconds() or 0
    return math.floor((ms / 1000) + 0.5)
end

local function MatchesNameFilter(text)
    if not text or text == "" or text == "Unknown" then return false end

    local lowered = text:lower()
    local cached = nameMatchCache[lowered]
    if cached ~= nil then
        return cached
    end

    for i = 1, #loweredNameFilters do
        if lowered:find(loweredNameFilters[i], 1, true) then
            nameMatchCache[lowered] = true
            return true
        end
    end

    nameMatchCache[lowered] = false
    return false
end

local function ShouldRecordEvent(abilityId, ...)
    if abilityId and WATCHLIST.abilityIds[abilityId] then
        return true
    end
    for i = 1, select("#", ...) do
        local text = select(i, ...)
        if MatchesNameFilter(text) then
            return true
        end
    end
    return false
end

-- =====================================================
-- SESSION & SECTION MANAGEMENT (200 events per section)
-- =====================================================
local function SavePersistentData()
    local sv = collectData.savedVariables
    if not sv then return end

    sv.sessions = collectData.sessions
    sv.nextSessionNumber = collectData.nextSessionNumber
    sv.currentSession = collectData.currentSession
end

local function CreateSection()
    return {
        entries = {},
        combatCount = 0,
        effectCount = 0,
        bossCount = 0,
    }
end

local function GetActiveSection(session)
    local section = session.sections[#session.sections]
    if not section or #section.entries >= MAX_EVENTS_PER_SECTION then
        section = CreateSection()
        table.insert(session.sections, section)
        printMessage(string.format(
            "Stage: Created Section %d.%d (max %d events per section).",
            session.number,
            #session.sections,
            MAX_EVENTS_PER_SECTION
        ))
    end
    return section
end

local function AppendEntry(session, line, entryType)
    local section = GetActiveSection(session)
    table.insert(section.entries, line)

    if entryType == "combat" then
        section.combatCount = section.combatCount + 1
        session.totalCombat = session.totalCombat + 1
    elseif entryType == "effect" then
        section.effectCount = section.effectCount + 1
        session.totalEffect = session.totalEffect + 1
    elseif entryType == "boss" then
        section.bossCount = section.bossCount + 1
        session.totalBosses = session.totalBosses + 1
    end
end

-- ========================================================
-- BOSS DETECTION (Name & Max HP once per boss per session)
-- ========================================================
local function GetBossHealthInfo(unitTag)
    local currentHP, maxHP, effectiveMaxHP = GetUnitPower(unitTag, COMBAT_MECHANIC_FLAGS_HEALTH)
    local finalMax = (effectiveMaxHP and effectiveMaxHP > 0) and effectiveMaxHP or maxHP
    if not finalMax or finalMax <= 0 then
        return nil, nil
    end
    return math.floor((currentHP or 0) + 0.5), math.floor(finalMax + 0.5)
end

local function FormatBossLine(timestampSec, bossName, unitTag, maxHP)
    return string.format(
        "[%ds] BOSS | %s (%s) | Max HP: %s",
        timestampSec,
        bossName,
        unitTag,
        maxHP and tostring(maxHP) or "Pending"
    )
end

local function DetectBosses(session)
    if not session then return end

    for _, bossTag in ipairs(BOSS_UNIT_TAGS) do
        if DoesUnitExist(bossTag) then
            local rawName = GetUnitName(bossTag)
            if rawName and rawName ~= "" then
                local bossName = CleanText(rawName)
                local existing = session.detectedBosses[bossName]
                local _, maxHP = GetBossHealthInfo(bossTag)

                if not existing then
                    local sectionIndex = #session.sections
                    if sectionIndex == 0 then
                        GetActiveSection(session)
                        sectionIndex = 1
                    end
                    local section = session.sections[sectionIndex]
                    local entryIndex = #section.entries + 1
                    local ts = GetTimestampSeconds()
                    local line = FormatBossLine(ts, bossName, bossTag, maxHP)

                    AppendEntry(session, line, "boss")
                    session.detectedBosses[bossName] = {
                        unitTag = bossTag,
                        maxHP = maxHP,
                        timestamp = ts,
                        sectionIndex = sectionIndex,
                        entryIndex = entryIndex,
                    }

                    printMessage(string.format(
                        "Stage: Boss detected -> %s | Max HP: %s",
                        bossName,
                        maxHP and tostring(maxHP) or "Pending"
                    ))
                elseif (not existing.maxHP or existing.maxHP <= 0) and maxHP and maxHP > 0 then
                    existing.maxHP = maxHP
                    local targetSection = session.sections[existing.sectionIndex]
                    if targetSection and targetSection.entries[existing.entryIndex] then
                        targetSection.entries[existing.entryIndex] = FormatBossLine(existing.timestamp or GetTimestampSeconds(), bossName, bossTag, maxHP)
                        printMessage(string.format(
                            "Stage: Boss Max HP updated -> %s | Max HP: %d",
                            bossName,
                            maxHP
                        ))
                    end
                end
            end
        end
    end
end

-- ==============================
-- COMBAT & EFFECT EVENT HANDLERS
-- ==============================
local function OnCombatEvent(
    eventCode, result, isError, abilityName, abilityGraphic,
    abilityActionSlotType, sourceName, sourceType, targetName,
    targetType, hitValue, powerType, damageType, log,
    sourceUnitId, targetUnitId, abilityId, overflow
)
    if not collectData.active then return end
    local session = collectData.currentSession
    if not session then return end

    local resolvedAbility = ResolveAbilityName(abilityId, abilityName)
    local cleanSource = CleanText(sourceName)
    local cleanTarget = CleanText(targetName)

    if not ShouldRecordEvent(abilityId, resolvedAbility, cleanSource, cleanTarget) then return end

    local idVal = abilityId or 0
    local resVal = result or 0
    local hitVal = hitValue or 0
    local srcUnitVal = sourceUnitId or 0
    local tgtUnitVal = targetUnitId or 0
    local ts = GetTimestampSeconds()

    -- Deduplicate identical combat entries occurring in the same second
    local dedupKey = string.format("C|%d|%d|%d|%d|%d|%d", ts, idVal, srcUnitVal, tgtUnitVal, resVal, hitVal)
    if seenEventKeys[dedupKey] then return end
    seenEventKeys[dedupKey] = true

    -- Check for newly spawned bosses when combat occurs
    DetectBosses(session)

    -- Format: [12345s] CR | abilityId | abilityName | sourceName (sourceUnitId) | targetName (targetUnitId) | result | hitValue
    local line = string.format(
        "[%ds] CR | %d | %s | %s (%d) | %s (%d) | %s | %s",
        ts,
        idVal,
        resolvedAbility,
        cleanSource,
        srcUnitVal,
        cleanTarget,
        tgtUnitVal,
        tostring(resVal),
        tostring(hitVal)
    )
    AppendEntry(session, line, "combat")
end

local function OnEffectChanged(
    eventCode, changeType, effectSlot, effectName, unitTag,
    beginTime, endTime, stackCount, iconName, buffType,
    effectType, abilityType, statusEffectType, unitName,
    unitId, abilityId, sourceType
)
    if not collectData.active then return end
    local session = collectData.currentSession
    if not session then return end

    local resolvedEffect = ResolveAbilityName(abilityId, effectName)
    local cleanUnit = CleanText(unitName)

    if not ShouldRecordEvent(abilityId, resolvedEffect, cleanUnit) then return end

    local idVal = abilityId or 0
    local unitIdVal = unitId or 0
    local chgVal = changeType or 0
    local stkVal = stackCount or 0
    local bTime = beginTime and string.format("%.2f", beginTime) or "0"
    local eTime = endTime and string.format("%.2f", endTime) or "0"
    local ts = GetTimestampSeconds()

    -- Deduplicate identical effect entries occurring in the same second
    local dedupKey = string.format("E|%d|%d|%d|%d|%d|%s|%s", ts, idVal, unitIdVal, chgVal, stkVal, bTime, eTime)
    if seenEventKeys[dedupKey] then return end
    seenEventKeys[dedupKey] = true

    -- Format: [12345s] ER | abilityId | effectName | unitName (unitId) | changeType | stackCount | beginTime | endTime
    local line = string.format(
        "[%ds] ER | %d | %s | %s (%d) | %s | %s | %s | %s",
        ts,
        idVal,
        resolvedEffect,
        cleanUnit,
        unitIdVal,
        tostring(chgVal),
        tostring(stkVal),
        bTime,
        eTime
    )
    AppendEntry(session, line, "effect")
end

local function OnBossesChanged()
    if not collectData.active or not collectData.currentSession then return end
    DetectBosses(collectData.currentSession)
end

local function OnUnitAttributeUpdate(eventCode, unitTag, attribute)
    if not collectData.active or not collectData.currentSession then return end
    if attribute ~= ATTRIBUTE_HEALTH then return end

    for _, bossTag in ipairs(BOSS_UNIT_TAGS) do
        if unitTag == bossTag then
            DetectBosses(collectData.currentSession)
            break
        end
    end
end

-- ==========================================================
-- RECORDING CONTROLS (/cdstart, /cdstop, /cdshow, /cddelete)
-- ==========================================================
local function RegisterTrackingEvents()
    EVENT_MANAGER:RegisterForEvent(appName .. "_Combat", EVENT_COMBAT_EVENT, OnCombatEvent)
    EVENT_MANAGER:RegisterForEvent(appName .. "_Effects", EVENT_EFFECT_CHANGED, OnEffectChanged)
    EVENT_MANAGER:RegisterForEvent(appName .. "_BossesChanged", EVENT_BOSSES_CHANGED, OnBossesChanged)
    EVENT_MANAGER:RegisterForEvent(appName .. "_BossHealth", EVENT_UNIT_ATTRIBUTE_UPDATE, OnUnitAttributeUpdate)
end

local function UnregisterTrackingEvents()
    EVENT_MANAGER:UnregisterForEvent(appName .. "_Combat", EVENT_COMBAT_EVENT)
    EVENT_MANAGER:UnregisterForEvent(appName .. "_Effects", EVENT_EFFECT_CHANGED)
    EVENT_MANAGER:UnregisterForEvent(appName .. "_BossesChanged", EVENT_BOSSES_CHANGED)
    EVENT_MANAGER:UnregisterForEvent(appName .. "_BossHealth", EVENT_UNIT_ATTRIBUTE_UPDATE)
end

local function StartRecording()
    if collectData.active then
        printMessage("Stage: Recording is already running. Type /cdstop to finish and save.")
        return
    end

    printMessage("Stage 1/3: Building filter cache and initializing session...")
    RebuildFilterCache()

    local sessionNum = collectData.nextSessionNumber
    collectData.currentSession = {
        number = sessionNum,
        sections = { CreateSection() },
        detectedBosses = {},
        totalCombat = 0,
        totalEffect = 0,
        totalBosses = 0,
    }

    collectData.active = true
    RegisterTrackingEvents()
    printMessage(string.format("Stage 2/3: Event listeners active for Session %d (Section %d.1).", sessionNum, sessionNum))

    DetectBosses(collectData.currentSession)
    printMessage("Stage 3/3: Recording live! Watching for bosses and matching events. Type /cdstop when done.")

    collectData.nextSessionNumber = sessionNum + 1
    SavePersistentData()
end

local function StopRecording()
    if not collectData.active then
        printMessage("Stage: No active recording to stop.")
        return
    end

    printMessage("Stage 1/3: Stopping event listeners...")
    collectData.active = false
    UnregisterTrackingEvents()

    local session = collectData.currentSession
    if session then
        printMessage("Stage 2/3: Finalizing sections and writing to SavedVariables...")
        collectData.sessions[session.number] = session
        collectData.currentSession = nil
        SavePersistentData()

        printMessage(string.format(
            "Stage 3/3: Session %d saved! (%d section(s) | %d CR | %d ER | %d Boss entries). View in Journal -> COLLECTED DATA.",
            session.number,
            #session.sections,
            session.totalCombat,
            session.totalEffect,
            session.totalBosses
        ))
    else
        printMessage("Stage: Recording stopped (no session data found).")
    end

    seenEventKeys = {}
    nameMatchCache = {}
end

local function ShowSavedSummary()
    local sessionCount = 0
    local totalSections = 0
    local orderedKeys = {}

    for sessionNum in pairs(collectData.sessions) do
        table.insert(orderedKeys, sessionNum)
    end
    table.sort(orderedKeys)

    for _, sessionNum in ipairs(orderedKeys) do
        local session = collectData.sessions[sessionNum]
        if session and session.sections then
            sessionCount = sessionCount + 1
            totalSections = totalSections + #session.sections
        end
    end

    printMessage(string.format(
        "Status: %d session(s) and %d total section(s) saved.",
        sessionCount,
        totalSections
    ))

    for _, sessionNum in ipairs(orderedKeys) do
        local session = collectData.sessions[sessionNum]
        if session and session.sections then
            local labels = {}
            for idx = 1, #session.sections do
                table.insert(labels, string.format("%d.%d", sessionNum, idx))
            end
            printMessage(string.format(
                "Session %d -> Sections [%s] | CR: %d | ER: %d | Bosses: %d",
                sessionNum,
                table.concat(labels, ", "),
                session.totalCombat or 0,
                session.totalEffect or 0,
                session.totalBosses or 0
            ))
        end
    end
end

local function DeleteAllData()
    if collectData.active then
        printMessage("Stage: Stop recording (/cdstop) before deleting saved data.")
        return
    end

    printMessage("Stage 1/2: Clearing all saved sessions and sections...")
    collectData.sessions = {}
    collectData.currentSession = nil
    collectData.nextSessionNumber = 1
    seenEventKeys = {}
    nameMatchCache = {}
    SavePersistentData()

    if COLLECT_DATA_JOURNAL_VIEWER and COLLECT_DATA_JOURNAL_VIEWER.scene and COLLECT_DATA_JOURNAL_VIEWER.scene:IsShowing() then
        COLLECT_DATA_JOURNAL_VIEWER:ReturnToSessions()
    end

    printMessage("Stage 2/2: All collected data deleted. Ready to start fresh at Session 1.")
end

-- ==================================================================================
-- GAMEPAD JOURNAL MENU VIEWER ("COLLECTED DATA")
-- Flow: Journal -> COLLECTED DATA -> Session 1/2/3... -> Section 1.1/1.2... -> Events
-- ==================================================================================
local CollectDataJournalViewer = ZO_Gamepad_ParametricList_Screen:Subclass()
CollectDataJournalViewer.mode = "sessions"
CollectDataJournalViewer.selectedSession = nil

function CollectDataJournalViewer:New(control)
    local object = ZO_Object.New(self)
    object:Initialize(control)
    return object
end

local function AddDarkPaneBackground(pane)
    if not pane or pane.darkBackground then return end

    local background = WINDOW_MANAGER:CreateControl(nil, pane, CT_BACKDROP)
    background:SetAnchor(TOPLEFT, pane, TOPLEFT, 0, 0)
    background:SetAnchor(BOTTOMRIGHT, pane, BOTTOMRIGHT, 0, 0)
    background:SetDrawLayer(DL_BACKGROUND)
    background:SetCenterColor(0.025, 0.03, 0.04, 0.94)
    background:SetEdgeColor(0.12, 0.14, 0.17, 0.9)
    pane.darkBackground = background
end

function CollectDataJournalViewer:Initialize(control)
    self.control = control
    self.sectionPane = control:GetNamedChild("SectionListPane")
    self.reportPane = control:GetNamedChild("ReportPane")
    AddDarkPaneBackground(self.reportPane)
    self.title = self.reportPane:GetNamedChild("ReportTitle")
    self.report = self.reportPane:GetNamedChild("ReportScroll"):GetNamedChild("ScrollChild"):GetNamedChild("ReportText")

    self.fragment = ZO_FadeSceneFragment:New(control)
    self.fragment:RegisterCallback("StateChange", function(_, newState)
        if newState == SCENE_FRAGMENT_SHOWING then
            self.mode = "sessions"
            self.selectedSession = nil
            self.sectionPane:SetHidden(false)
            self.reportPane:SetHidden(true)
            if self.list then
                self:RefreshSessions()
                self:SetCurrentList(self.list)
                self:SetActiveKeybinds(self.sessionKeybinds)
            end
            self.headerData = { titleText = "COLLECTED DATA" }
            ZO_GamepadGenericHeader_Refresh(self.header, self.headerData)
        elseif newState == SCENE_FRAGMENT_HIDDEN then
            self:DeactivateCurrentList()
            self:SetActiveKeybinds(nil)
        end
    end)

    self.scene = ZO_Scene:New("collectDataJournalViewer", SCENE_MANAGER)
    self.scene:AddFragmentGroup(FRAGMENT_GROUP.GAMEPAD_DRIVEN_UI_WINDOW)
    self.scene:AddFragmentGroup(FRAGMENT_GROUP.FRAME_TARGET_GAMEPAD)
    self.scene:AddFragment(FRAME_TARGET_DISTANCE_GAMEPAD_FAR_FRAGMENT)
    self.scene:AddFragment(GAMEPAD_NAV_QUADRANT_1_BACKGROUND_FRAGMENT)
    self.scene:AddFragment(GAMEPAD_GENERIC_FOOTER_FRAGMENT)
    self.scene:AddFragment(GAMEPAD_MENU_SOUND_FRAGMENT)
    self.scene:AddFragment(self.fragment)

    ZO_Gamepad_ParametricList_Screen.Initialize(self, control, ZO_GAMEPAD_HEADER_TABBAR_DONT_CREATE, true, self.scene)
end

function CollectDataJournalViewer:PerformUpdate()
    self.dirty = false
end

function CollectDataJournalViewer:OnDeferredInitialize()
    self.list = self:AddList("CollectDataSessions", function(list)
        list:AddDataTemplate("ZO_GamepadItemSubEntryTemplate", ZO_SharedGamepadEntry_OnSetup, ZO_GamepadMenuEntryTemplateParametricListFunction)
        list:SetNoItemText("No collected sessions")
        list:SetReselectBehavior(ZO_PARAMETRIC_SCROLL_LIST_RESELECT_BEHAVIOR.RESELECT_OLD_INDEX)
    end)
    self:BuildKeybinds()
    self:RefreshSessions()
    self.headerData = { titleText = "COLLECTED DATA" }
    ZO_GamepadGenericHeader_Refresh(self.header, self.headerData)
end

function CollectDataJournalViewer:SetActiveKeybinds(descriptor)
    if self.activeCollectDataKeybinds then
        KEYBIND_STRIP:RemoveKeybindButtonGroup(self.activeCollectDataKeybinds)
    end
    self.activeCollectDataKeybinds = descriptor
    if descriptor then
        KEYBIND_STRIP:AddKeybindButtonGroup(descriptor)
    end
end

function CollectDataJournalViewer:BuildKeybinds()
    self.sessionKeybinds = {
        alignment = KEYBIND_STRIP_ALIGN_LEFT,
        {
            name = "Open Session",
            keybind = "UI_SHORTCUT_PRIMARY",
            callback = function() self:OpenSelectedSession() end,
            sound = SOUNDS.DIALOG_ACCEPT,
        },
        {
            name = GetString(SI_GAMEPAD_BACK_OPTION),
            keybind = "UI_SHORTCUT_NEGATIVE",
            callback = function() SCENE_MANAGER:Hide("collectDataJournalViewer") end,
            sound = SOUNDS.GAMEPAD_MENU_BACK,
        },
    }
    self.sectionKeybinds = {
        alignment = KEYBIND_STRIP_ALIGN_LEFT,
        {
            name = "View Events",
            keybind = "UI_SHORTCUT_PRIMARY",
            callback = function() self:OpenSelectedSection() end,
            sound = SOUNDS.DIALOG_ACCEPT,
        },
        {
            name = GetString(SI_GAMEPAD_BACK_OPTION),
            keybind = "UI_SHORTCUT_NEGATIVE",
            callback = function() self:ReturnToSessions() end,
            sound = SOUNDS.GAMEPAD_MENU_BACK,
        },
    }
    self.detailKeybinds = {
        alignment = KEYBIND_STRIP_ALIGN_LEFT,
        {
            name = GetString(SI_GAMEPAD_BACK_OPTION),
            keybind = "UI_SHORTCUT_NEGATIVE",
            callback = function() self:ReturnToSections() end,
            sound = SOUNDS.GAMEPAD_MENU_BACK,
        },
    }
end

function CollectDataJournalViewer:RefreshSessions()
    if not self.list then return end
    self.list:Clear()

    local orderedKeys = {}
    for sessionNumber in pairs(collectData.sessions) do
        table.insert(orderedKeys, sessionNumber)
    end
    table.sort(orderedKeys)

    for _, sessionNumber in ipairs(orderedKeys) do
        local session = collectData.sessions[sessionNumber]
        if session and session.sections then
            local entry = ZO_GamepadEntryData:New(string.format("SESSION %d (%d sections)", sessionNumber, #session.sections))
            entry.data = { sessionNumber = sessionNumber }
            self.list:AddEntry("ZO_GamepadItemSubEntryTemplate", entry)
        end
    end
    self.list:Commit()
end

function CollectDataJournalViewer:RefreshSections()
    if not self.list then return end
    self.list:Clear()

    local session = self.selectedSession and collectData.sessions[self.selectedSession]
    for sectionIndex, section in ipairs(session and session.sections or {}) do
        local entry = ZO_GamepadEntryData:New(string.format(
            "Section %d.%d (%d events)",
            self.selectedSession,
            sectionIndex,
            #(section.entries or {})
        ))
        entry.data = { sessionNumber = self.selectedSession, sectionIndex = sectionIndex }
        self.list:AddEntry("ZO_GamepadItemSubEntryTemplate", entry)
    end
    self.list:Commit()
end

function CollectDataJournalViewer:OpenSelectedSession()
    local target = self.list:GetTargetData()
    local sessionNumber = target and target.data and target.data.sessionNumber
    local session = sessionNumber and collectData.sessions[sessionNumber]
    if not session then return end

    self.selectedSession = sessionNumber
    self.mode = "sections"
    self.sectionPane:SetHidden(false)
    self.reportPane:SetHidden(true)
    self:RefreshSections()
    self:SetCurrentList(self.list)
    self:SetActiveKeybinds(self.sectionKeybinds)
    self.headerData = { titleText = string.format("SESSION %d", sessionNumber) }
    ZO_GamepadGenericHeader_Refresh(self.header, self.headerData)
end

function CollectDataJournalViewer:OpenSelectedSection()
    local target = self.list:GetTargetData()
    local data = target and target.data
    local sessionNumber = data and data.sessionNumber or self.selectedSession
    local sectionIndex = data and data.sectionIndex
    local session = sessionNumber and collectData.sessions[sessionNumber]
    local section = session and sectionIndex and session.sections and session.sections[sectionIndex]
    if not session or not section then return end

    self.mode = "detail"
    local headerLines = {
        string.format("SESSION %d - SECTION %d.%d (%d / %d events)", sessionNumber, sessionNumber, sectionIndex, #(section.entries or {}), MAX_EVENTS_PER_SECTION),
        string.format("Combat Reports: %d | Effect Reports: %d | Boss Entries: %d", section.combatCount or 0, section.effectCount or 0, section.bossCount or 0),
        "------------------------------------------------------------",
    }

    local bodyText = table.concat(section.entries or {}, "\n")
    if bodyText == "" then
        bodyText = "No matching events recorded in this section."
    end

    self.title:SetText(string.format("Session %d - Section %d.%d", sessionNumber, sessionNumber, sectionIndex))
    self.report:SetText(table.concat(headerLines, "\n") .. "\n" .. bodyText .. "\n\n\n")

    local scroll = self.reportPane:GetNamedChild("ReportScroll")
    zo_callLater(function()
        if not scroll then return end
        if ZO_Scroll_UpdateScrollBar then
            pcall(ZO_Scroll_UpdateScrollBar, scroll, true)
        end
        if ZO_Scroll_Gamepad_UpdateScrollBar then
            pcall(ZO_Scroll_Gamepad_UpdateScrollBar, scroll)
        end
    end, 100)

    self.sectionPane:SetHidden(true)
    self.reportPane:SetHidden(false)
    self:SetActiveKeybinds(self.detailKeybinds)
    self.headerData = { titleText = string.format("Section %d.%d", sessionNumber, sectionIndex) }
    ZO_GamepadGenericHeader_Refresh(self.header, self.headerData)
end

function CollectDataJournalViewer:ReturnToSessions()
    self.mode = "sessions"
    self.selectedSession = nil
    self.sectionPane:SetHidden(false)
    self.reportPane:SetHidden(true)
    self:RefreshSessions()
    if self.list and self.scene and self.scene:IsShowing() then
        self:SetCurrentList(self.list)
        self:SetActiveKeybinds(self.sessionKeybinds)
    end
    self.headerData = { titleText = "COLLECTED DATA" }
    ZO_GamepadGenericHeader_Refresh(self.header, self.headerData)
end

function CollectDataJournalViewer:ReturnToSections()
    self.mode = "sections"
    self.sectionPane:SetHidden(false)
    self.reportPane:SetHidden(true)
    self:RefreshSections()
    if self.list and self.scene and self.scene:IsShowing() then
        self:SetCurrentList(self.list)
        self:SetActiveKeybinds(self.sectionKeybinds)
    end
    self.headerData = { titleText = string.format("SESSION %d", self.selectedSession or 0) }
    ZO_GamepadGenericHeader_Refresh(self.header, self.headerData)
end

function CollectDataJournalViewer_OnInitialized(control)
    COLLECT_DATA_JOURNAL_VIEWER = CollectDataJournalViewer:New(control)
end

local function AddCollectedDataToJournal()
    if not COLLECT_DATA_JOURNAL_VIEWER then
        WINDOW_MANAGER:CreateControlFromVirtual(
            "CollectDataJournalViewerTopLevelInstance",
            GuiRoot,
            "CollectDataJournalViewerTopLevel"
        )
    end
    if collectData.journalMenuAdded or not ZO_MENU_ENTRIES or not ZO_GamepadEntryData then return end

    local journalEntry
    for _, menuEntry in ipairs(ZO_MENU_ENTRIES) do
        if menuEntry.id == ZO_MENU_MAIN_ENTRIES.JOURNAL then
            journalEntry = menuEntry
            break
        end
    end
    if not journalEntry or not journalEntry.subMenu then return end

    local parent = ZO_GamepadEntryData:New("COLLECTED DATA", "EsoUI/Art/TreeIcons/Gamepad/gp_lorelibrary_categoryicon_places.dds")
    parent:SetIconTintOnSelection(true)
    parent:SetIconDisabledTintOnSelection(true)
    parent.id = 998
    parent.data = { name = "COLLECTED DATA", id = 998, scene = "collectDataJournalViewer" }
    parent.callback = function() SCENE_MANAGER:Show("collectDataJournalViewer") end
    table.insert(journalEntry.subMenu, parent)

    collectData.journalMenuAdded = true
    if MAIN_MENU_GAMEPAD then
        MAIN_MENU_GAMEPAD:RefreshLists()
        MAIN_MENU_GAMEPAD:UpdateEntryEnabledStates()
    end
end

-- =====================================
-- SLASH COMMANDS & ADDON INITIALIZATION
-- =====================================
SLASH_COMMANDS["/cdstart"] = StartRecording
SLASH_COMMANDS["/cdstop"] = StopRecording
SLASH_COMMANDS["/cdshow"] = ShowSavedSummary
SLASH_COMMANDS["/cddelete"] = DeleteAllData

local function OnPlayerDeactivated()
    if collectData.active and collectData.currentSession then
        collectData.sessions[collectData.currentSession.number] = collectData.currentSession
    end
    SavePersistentData()
end

local function OnAddonLoaded(eventCode, addonName)
    if addonName ~= collectData.name then return end
    EVENT_MANAGER:UnregisterForEvent(collectData.name, EVENT_ADD_ON_LOADED)

    collectData.savedVariables = ZO_SavedVars:NewCharacterIdSettings(
        "collectDataSavedVariables",
        1,
        "Sessions",
        { sessions = {}, nextSessionNumber = 1, currentSession = nil },
        GetUnitName("player")
    )

    local sv = collectData.savedVariables
    collectData.sessions = sv.sessions or {}
    collectData.nextSessionNumber = sv.nextSessionNumber or 1

    -- Recover any in-progress session if /reloadui or disconnect happened mid-fight
    if sv.currentSession then
        collectData.sessions[sv.currentSession.number] = sv.currentSession
        collectData.currentSession = nil
        sv.currentSession = nil
        SavePersistentData()
        printMessage("Stage: Recovered unsaved session from previous reload.")
    end

    collectData.active = false
    AddCollectedDataToJournal()
    printMessage(string.format(
        "Loaded! Next recording: Session %d. Commands: /cdstart | /cdstop | /cdshow | /cddelete",
        collectData.nextSessionNumber
    ))
end

EVENT_MANAGER:RegisterForEvent(collectData.name, EVENT_ADD_ON_LOADED, OnAddonLoaded)

if EVENT_PLAYER_DEACTIVATED then
    EVENT_MANAGER:RegisterForEvent(collectData.name .. "_Persistence", EVENT_PLAYER_DEACTIVATED, OnPlayerDeactivated)
end

EVENT_MANAGER:RegisterForEvent(collectData.name .. "_JournalMenu", EVENT_PLAYER_ACTIVATED, function()
    AddCollectedDataToJournal()
    EVENT_MANAGER:UnregisterForEvent(collectData.name .. "_JournalMenu", EVENT_PLAYER_ACTIVATED)
end)
