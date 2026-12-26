DeathNote = DeathNote or {}
local DN = DeathNote

DN.name = "DeathNote"
DN.displayName = "DeathNote"

-- Maximum number of player slots displayed in Settings > Addons
local MAX_UI_SLOTS = 50

-- Cooldown in seconds before alerting for the same player again in Cyrodiil
local CYRODIIL_COOLDOWN_SECONDS = 600 -- 10 minutes

-- Minimum interval in seconds between alert sounds so multiple nearby targets don't overlap audio
local GLOBAL_SOUND_COOLDOWN = 5

-- Available alert sounds for the Settings dropdown
local SOUND_CHOICES = {
    "Warhorn",
    "Drum stomp",
    "Drifting Sand",
    "Bell",
    "Drum fill",
    "Drum roll",
    "None (Muted)",
}

local SOUND_MAP = {
    ["Warhorn"] = SOUNDS.BATTLEGROUND_ONE_MINUTE_WARNING,
    ["Drum stomp"] = SOUNDS.AVA_GATE_CLOSED,
    ["Drifting Sand"] = SOUNDS.CHAMPION_WINDOW_CLOSED,
    ["Bell"] = SOUNDS.DUEL_START,
    ["Drum fill"] = SOUNDS.EMPEROR_CORONATED_ALDMERI,
    ["Drum roll"] = SOUNDS.RAID_TRIAL_COMPLETED,
    ["None (Muted)"] = nil,
}

local defaults = {
    targets = {},       -- Format: ["@userid"] = { displayName = "@UserID", note = "Your note is here" }
    selectedSound = "Warhorn",
}

local alertedThisMatch = {}
local cyrodiilCooldowns = {}
local lastSoundTimestamp = 0
local sortedTargetKeys = {}
local addInputUser = ""
local addInputNote = ""
local lamPanel = nil

-- Normalize @UserID to lowercase key
local function NormalizeKey(userId)
    if not userId or userId == "" then return nil end
    userId = zo_strtrim(userId)
    if userId:sub(1, 1) ~= "@" then
        userId = "@" .. userId
    end
    return string.lower(userId), userId
end

-- Normalize character name (strips ^Mx / ^Fx grammar tags)
local function NormalizeCharName(rawCharName)
    if not rawCharName or rawCharName == "" then return nil end
    local formatted = zo_strformat("<<1>>", rawCharName)
    formatted = zo_strtrim(formatted)
    if formatted == "" then return nil end
    return string.lower(formatted), formatted
end

-- Rebuild sorted keys array for the Settings > Addons slot list
local function RebuildSortedKeys()
    sortedTargetKeys = {}
    if not DN.sv or not DN.sv.targets then return end
    for k in pairs(DN.sv.targets) do
        table.insert(sortedTargetKeys, k)
    end
    table.sort(sortedTargetKeys)
end

-- Apply clean horizontal layout and shrink the scroll container height
local function ApplyCustomSlotLayout()
    RebuildSortedKeys()

    for slotIndex = 1, MAX_UI_SLOTS do
        local key = sortedTargetKeys[slotIndex]
        local data = key and DN.sv.targets[key]
        local editControl = _G["DeathNoteSlotEdit_" .. slotIndex]
        local btnControl = _G["DeathNoteSlotBtn_" .. slotIndex]

        if editControl then
            editControl:SetHeight(28)

            if editControl.label then
                if data then
                    editControl.label:SetText("|cFF8800" .. data.displayName .. "|r")
                else
                    editControl.label:SetText("|c666666Empty|r")
                end
                editControl.label:ClearAnchors()
                editControl.label:SetAnchor(LEFT, editControl, LEFT, 0, 0)
                editControl.label:SetWidth(150)
            end

            -- Resize the editbox container AND its inner backdrop/editbox so it never overlaps Remove
            if editControl.container then
                editControl.container:ClearAnchors()
                editControl.container:SetAnchor(LEFT, editControl, LEFT, 152, 0)
                editControl.container:SetWidth(190)
            end
            if editControl.bg then
                editControl.bg:ClearAnchors()
                editControl.bg:SetAnchor(LEFT, editControl, LEFT, 152, 0)
                editControl.bg:SetWidth(190)
            end
            if editControl.editbox then
                editControl.editbox:SetWidth(180)
            end

            -- Stack each row tightly below the previous row
            if slotIndex > 1 then
                local prevEdit = _G["DeathNoteSlotEdit_" .. (slotIndex - 1)]
                if prevEdit then
                    editControl:ClearAnchors()
                    editControl:SetAnchor(TOPLEFT, prevEdit, BOTTOMLEFT, 0, 4)
                end
            end
        end

        if btnControl and editControl then
            -- Align Remove button cleanly to the right with a visible gap
            btnControl:ClearAnchors()
            btnControl:SetAnchor(LEFT, editControl, LEFT, 360, 0)
            btnControl:SetWidth(105)
            if btnControl.button then
                btnControl.button:ClearAnchors()
                btnControl.button:SetAnchor(CENTER, btnControl, CENTER, 0, 0)
                btnControl.button:SetWidth(105)
            end
        end
    end

    -- Eliminate extra empty scroll space below slot 50
    local firstEdit = _G["DeathNoteSlotEdit_1"]
    local lastEdit = _G["DeathNoteSlotEdit_" .. MAX_UI_SLOTS]
    if lamPanel and lamPanel.scroll and firstEdit and lastEdit then
        local scrollChild = lamPanel.scroll:GetNamedChild("ScrollChild")
        if scrollChild then
            local topY = scrollChild:GetTop() or 0
            local bottomY = lastEdit:GetBottom() or 0
            if topY > 0 and bottomY > 0 then
                scrollChild:SetHeight((topY - bottomY) + 24)
            end
        end
    end
end

local function RefreshSettingsPanel()
    ApplyCustomSlotLayout()
    if lamPanel and CALLBACK_MANAGER then
        CALLBACK_MANAGER:FireCallbacks("LAM-RefreshPanel", lamPanel)
        zo_callLater(ApplyCustomSlotLayout, 10)
    end
end

-- ============================================================================
-- TARGET LIST MANAGEMENT (ADD / REMOVE / UPDATE)
-- ============================================================================
function DN.AddTarget(rawUserId, note)
    local key, cleanDisplay = NormalizeKey(rawUserId)
    if not key then return end

    note = zo_strtrim(note or "")
    local isUpdate = DN.sv.targets[key] ~= nil

    if not isUpdate then
        RebuildSortedKeys()
        if #sortedTargetKeys >= MAX_UI_SLOTS then
            d(string.format("|cFF8800[DeathNote]|r List is full (%d/%d). Remove a player first.", MAX_UI_SLOTS, MAX_UI_SLOTS))
            return
        end
    end

    DN.sv.targets[key] = {
        displayName = cleanDisplay,
        note = note,
    }

    if isUpdate then
        d(string.format("|cFF8800[DeathNote]|r Updated: |cFF8800%s|r %s", cleanDisplay, note ~= "" and ("(" .. note .. ")") or ""))
    else
        d(string.format("|cFF8800[DeathNote]|r Added: |cFF8800%s|r %s", cleanDisplay, note ~= "" and ("(" .. note .. ")") or ""))
    end

    RefreshSettingsPanel()
end

function DN.RemoveTarget(rawUserId)
    local key, cleanDisplay = NormalizeKey(rawUserId)
    if not key or not DN.sv.targets[key] then return end

    local savedName = DN.sv.targets[key].displayName or cleanDisplay
    DN.sv.targets[key] = nil
    d(string.format("|cFF8800[DeathNote]|r Removed: |cAAAAAA%s|r", savedName))
    RefreshSettingsPanel()
end

function DN.IsMarked(rawUserId)
    local key = NormalizeKey(rawUserId)
    return key and DN.sv.targets[key] ~= nil
end

function DN.GetTargetData(rawUserId)
    local key = NormalizeKey(rawUserId)
    return key and DN.sv.targets[key] or nil
end

-- ============================================================================
-- ALERT SYSTEM (ORANGE TEXT + '@' INCLUDED + NO OVERLAP + SOUND COOLDOWN)
-- ============================================================================
function DN.TriggerAlerts(foundList, mode, bypassSoundCooldown)
    if not foundList or #foundList == 0 then return end

    -- Play configured sound once per batch, respecting global audio cooldown
    local soundId = SOUND_MAP[DN.sv.selectedSound]
    if DN.sv.selectedSound ~= "None (Muted)" and not soundId then
        soundId = SOUND_MAP["Warhorn"]
    end
    if soundId then
        local now = GetTimeStamp()
        if bypassSoundCooldown or (now - lastSoundTimestamp) >= GLOBAL_SOUND_COOLDOWN then
            lastSoundTimestamp = now
            PlaySound(soundId)
        end
    end

    local isCyrodiil = (mode == "CYRODIIL")

    for _, info in ipairs(foundList) do
        local hasNote = info.note and info.note ~= ""
        local noteText = hasNote and (" [" .. info.note .. "]") or ""
        local charInfo = (info.charName and info.charName ~= "") and (" (" .. info.charName .. ")") or ""

        local headline = isCyrodiil
            and string.format("%s is in the Battlefield", info.displayName)
            or string.format("You are facing %s", info.displayName)

        -- Chat message (all orange)
        d(string.format("|cFF8800[DEATH NOTE] %s%s%s|r", headline, charInfo, noteText))

        -- Center screen announcement (native CSA queue prevents overlapping, all orange)
        local params = CENTER_SCREEN_ANNOUNCE:CreateMessageParams(CSA_CATEGORY_LARGE_TEXT, nil)
        params:SetCSAType(CENTER_SCREEN_ANNOUNCE_TYPE_BATTLEGROUND_OBJECTIVE)
        params:SetText(
            string.format("|cFF8800%s|r", headline),
            hasNote and string.format("|cFF8800%s|r", info.note) or "|cFF8800Marked enemy player!|r"
        )
        params:SetLifespanMS(3500)
        CENTER_SCREEN_ANNOUNCE:AddMessageWithParams(params)
    end
end

-- ============================================================================
-- BATTLEGROUND SCOREBOARD SCANNER (STRICTLY BG ONLY)
-- ============================================================================
local function ScanBattlegroundScoreboard()
    if not IsActiveWorldBattleground() then return end

    local myAlliance = GetUnitBattlegroundAlliance("player")
    if not myAlliance or myAlliance == BATTLEGROUND_ALLIANCE_NONE then return end

    local numEntries = GetNumScoreboardEntries()
    if not numEntries or numEntries == 0 then return end

    local newlyFound = {}

    for i = 1, numEntries do
        local charName, displayName, battlegroundAlliance = GetScoreboardEntryInfo(i)
        if displayName and displayName ~= "" and battlegroundAlliance ~= BATTLEGROUND_ALLIANCE_NONE then
            if battlegroundAlliance ~= myAlliance then
                local userKey = NormalizeKey(displayName)
                if userKey and DN.sv.targets[userKey] and not alertedThisMatch[userKey] then
                    alertedThisMatch[userKey] = true
                    local _, cleanChar = NormalizeCharName(charName)
                    table.insert(newlyFound, {
                        displayName = displayName,
                        charName = cleanChar or "",
                        note = DN.sv.targets[userKey].note,
                    })
                end
            end
        end
    end

    if #newlyFound > 0 then
        DN.TriggerAlerts(newlyFound, "BG", false)
    end
end

local function ResetMatchTracking()
    alertedThisMatch = {}
end

-- ============================================================================
-- CYRODIIL DETECTION (STRICTLY CYRODIIL ONLY + 10 MIN COOLDOWN)
-- ============================================================================
local function IsStrictlyInCyrodiil()
    return IsInCyrodiil() and not IsActiveWorldBattleground()
end

local function TriggerCyrodiilAlertIfReady(userKey, displayName, charName)
    if not IsStrictlyInCyrodiil() then return end
    if not userKey or not DN.sv.targets[userKey] then return end

    local now = GetTimeStamp()
    local lastAlert = cyrodiilCooldowns[userKey]
    if lastAlert and (now - lastAlert) < CYRODIIL_COOLDOWN_SECONDS then
        return
    end

    cyrodiilCooldowns[userKey] = now
    local targetData = DN.sv.targets[userKey]

    DN.TriggerAlerts({
        {
            displayName = displayName or targetData.displayName,
            charName = charName or "",
            note = targetData.note,
        }
    }, "CYRODIIL", false)
end

-- 1. Reticle Over detection in Cyrodiil
local function OnReticleTargetChanged()
    if not IsStrictlyInCyrodiil() then return end
    if not DoesUnitExist("reticleover") then return end
    if not IsUnitPlayer("reticleover") then return end

    local reaction = GetUnitReaction("reticleover")
    if reaction ~= UNIT_REACTION_HOSTILE then return end

    local displayName = GetUnitDisplayName("reticleover")
    local userKey = NormalizeKey(displayName)

    if userKey and DN.sv.targets[userKey] then
        local rawCharName = GetUnitName("reticleover")
        local _, cleanChar = NormalizeCharName(rawCharName)
        TriggerCyrodiilAlertIfReady(userKey, displayName, cleanChar)
    end
end

-- 2. Proximity AvA Killfeed detection in Cyrodiil (type-safe across all event arguments)
local function OnAvAKillFeed(eventCode, ...)
    if not IsStrictlyInCyrodiil() then return end

    local myAlliance = GetUnitAlliance("player")
    local args = { ... }

    for i, value in ipairs(args) do
        if type(value) == "string" and value ~= "" then
            -- Check if the adjacent argument is an alliance ID; if so, ignore friendly alliance kills/deaths
            local nextVal = args[i + 1]
            local isSameAlliance = (type(nextVal) == "number" and nextVal == myAlliance)

            if not isSameAlliance and value:sub(1, 1) == "@" then
                local userKey = NormalizeKey(value)
                if userKey and DN.sv.targets[userKey] then
                    TriggerCyrodiilAlertIfReady(userKey, value, "")
                end
            end
        end
    end
end

-- ============================================================================
-- NATIVE NOTE DIALOG & CHAT RIGHT-CLICK CONTEXT MENU (NO XML REQUIRED)
-- ============================================================================
local function RegisterNoteDialog()
    ZO_Dialogs_RegisterCustomDialog("DEATHNOTE_NOTE_DIALOG", {
        gamepadInfo = {
            dialogType = GAMEPAD_DIALOGS.BASIC,
        },
        title = {
            text = "DeathNote",
        },
        mainText = {
            text = "Enter a note for <<1>>:",
        },
        editBox = {
            defaultText = "e.g. Nerf DK PLS!",
        },
        buttons = {
            {
                text = SI_DIALOG_ACCEPT,
                callback = function(dialog)
                    local targetUser = dialog.data and dialog.data.displayName
                    local noteText = ZO_Dialogs_GetEditBoxText(dialog)
                    if targetUser then
                        DN.AddTarget(targetUser, noteText)
                    end
                end,
            },
            {
                text = SI_DIALOG_CANCEL,
            },
        },
    })
end

local function OpenNoteDialog(displayName)
    local existing = DN.GetTargetData(displayName)
    ZO_Dialogs_ShowDialog("DEATHNOTE_NOTE_DIALOG", { displayName = displayName }, {
        mainTextParams = { displayName },
        initialEditText = existing and existing.note or "",
    })
end

local function AddDeathNoteContextMenuItems(displayName)
    if not displayName or displayName == "" then return end
    local _, cleanDisplay = NormalizeKey(displayName)
    local myDisplay = GetDisplayName()
    if string.lower(cleanDisplay) == string.lower(myDisplay) then return end

    if DN.IsMarked(cleanDisplay) then
        AddCustomMenuItem("DeathNote: Edit Note", function()
            OpenNoteDialog(cleanDisplay)
        end)
        AddCustomMenuItem("Remove from Deathnote", function()
            DN.RemoveTarget(cleanDisplay)
        end)
    else
        AddCustomMenuItem("Add to Deathnote", function()
            DN.AddTarget(cleanDisplay, "")
        end)
        AddCustomMenuItem("Add to Deathnote (with Note)", function()
            OpenNoteDialog(cleanDisplay)
        end)
    end
end

local function SetupChatContextMenu()
    if LibCustomMenu then
        LibCustomMenu:RegisterPlayerContextMenu(function(playerName, rawName)
            local target = (rawName and rawName:sub(1, 1) == "@") and rawName or playerName
            if target and target:sub(1, 1) == "@" then
                AddDeathNoteContextMenuItems(target)
            end
        end, LibCustomMenu.CATEGORY_LATE)
    else
        ZO_PostHook(CHAT_SYSTEM, "ShowPlayerContextMenu", function(self, playerName, rawName)
            local target = (rawName and rawName:sub(1, 1) == "@") and rawName or playerName
            if target and target:sub(1, 1) == "@" then
                AddDeathNoteContextMenuItems(target)
                ShowMenu()
            end
        end)
    end
end

-- ============================================================================
-- SETTINGS > ADDONS MENU (LibAddonMenu-2.0 WITH 50 SLOTS & CLEAN LAYOUT)
-- ============================================================================
local function SetupAddonMenu()
    local LAM = LibAddonMenu2
    if not LAM then return end

    local panelData = {
        type = "panel",
        name = "DeathNote",
        displayName = "|cFF8800DeathNote|r",
        author = "@ToRUk72",
        version = "1.0",
        registerForRefresh = true,
        registerForDefaults = false,
    }

    lamPanel = LAM:RegisterAddonPanel("DeathNoteOptionsPanel", panelData)

    local optionsData = {
        {
            type = "header",
            name = "Alert Settings & Debug",
        },
        {
            type = "button",
            name = "Test BG Alert",
            tooltip = "Simulates 2 marked targets on the enemy team in Battlegrounds.",
            func = function()
                DN.TriggerAlerts({
                    { displayName = "@TARGET_DUMMY1", charName = "Dragonknight", note = "Your note is here" },
                    { displayName = "@TARGET_DUMMY2", charName = "Werewolf", note = "Nerf DK PLS!" },
                }, "BG", true)
            end,
            width = "half",
        },
        {
            type = "button",
            name = "Test Cyrodiil Alert",
            tooltip = "Simulates detecting a marked enemy player in Cyrodiil.",
            func = function()
                DN.TriggerAlerts({
                    { displayName = "@TARGET_DUMMY1", charName = "Dragonknight", note = "Your note is here" },
                }, "CYRODIIL", true)
            end,
            width = "half",
        },
        {
            type = "dropdown",
            name = "Alert Sound",
            tooltip = "Sound played when a marked enemy player is detected.",
            choices = SOUND_CHOICES,
            getFunc = function() return DN.sv.selectedSound end,
            setFunc = function(value)
                DN.sv.selectedSound = value
                local soundId = SOUND_MAP[value]
                if soundId then PlaySound(soundId) end
            end,
            width = "full",
        },
        {
            type = "header",
            name = "Add Player to DeathNote",
        },
        {
            type = "editbox",
            name = "@UserID",
            tooltip = "Enter the player's @UserID (e.g. @PlayerName).",
            getFunc = function() return addInputUser end,
            setFunc = function(text) addInputUser = text end,
            isMultiline = false,
            width = "half",
        },
        {
            type = "editbox",
            name = "Note (Optional)",
            tooltip = "Custom note shown on the alert (e.g. Nerf DK PLS!).",
            getFunc = function() return addInputNote end,
            setFunc = function(text) addInputNote = text end,
            isMultiline = false,
            width = "half",
        },
        {
            type = "button",
            name = "Add to List",
            func = function()
                if addInputUser and zo_strtrim(addInputUser) ~= "" then
                    DN.AddTarget(addInputUser, addInputNote)
                    addInputUser = ""
                    addInputNote = ""
                end
            end,
            width = "full",
        },
        {
            type = "header",
            name = "Marked Players List",
        },
        {
            type = "description",
            text = function()
                RebuildSortedKeys()
                return string.format(
                    "Slots used: |cFF8800%d/%d|r — Edit notes directly below or click Remove:",
                    #sortedTargetKeys,
                    MAX_UI_SLOTS
                )
            end,
        },
    }

    -- Pre-allocate 50 slots; ApplyCustomSlotLayout anchors [@UserID] [Note Box] [Remove] on one row
    for slotIndex = 1, MAX_UI_SLOTS do
        local initialKey = sortedTargetKeys[slotIndex]
        local initialData = initialKey and DN.sv.targets[initialKey]
        local initialLabel = initialData and ("|cFF8800" .. initialData.displayName .. "|r") or "|c666666Empty|r"

        table.insert(optionsData, {
            type = "editbox",
            name = initialLabel,
            reference = "DeathNoteSlotEdit_" .. slotIndex,
            tooltip = "Edit the note for this player.",
            getFunc = function()
                local key = sortedTargetKeys[slotIndex]
                local data = key and DN.sv.targets[key]
                return data and (data.note or "") or ""
            end,
            setFunc = function(newText)
                local key = sortedTargetKeys[slotIndex]
                if key and DN.sv.targets[key] then
                    DN.sv.targets[key].note = zo_strtrim(newText or "")
                end
            end,
            disabled = function()
                return sortedTargetKeys[slotIndex] == nil
            end,
            width = "half",
        })

        table.insert(optionsData, {
            type = "button",
            name = "Remove",
            reference = "DeathNoteSlotBtn_" .. slotIndex,
            func = function()
                local key = sortedTargetKeys[slotIndex]
                if key then
                    DN.RemoveTarget(key)
                end
            end,
            disabled = function()
                return sortedTargetKeys[slotIndex] == nil
            end,
            width = "half",
        })
    end

    LAM:RegisterOptionControls("DeathNoteOptionsPanel", optionsData)

    if CALLBACK_MANAGER then
        CALLBACK_MANAGER:RegisterCallback("LAM-PanelControlsCreated", function(panel)
            if panel == lamPanel then
                ApplyCustomSlotLayout()
            end
        end)
        CALLBACK_MANAGER:RegisterCallback("LAM-PanelOpened", function(panel)
            if panel == lamPanel then
                ApplyCustomSlotLayout()
                zo_callLater(ApplyCustomSlotLayout, 20)
            end
        end)
    end
end

-- ============================================================================
-- SLASH COMMANDS (/dn)
-- ============================================================================
local function HandleSlashCommand(args)
    local cmd, rest = args:match("^(%S+)%s*(.-)$")
    cmd = cmd and string.lower(cmd) or ""

    if cmd == "" then
        if LibAddonMenu2 and lamPanel then
            LibAddonMenu2:OpenToPanel(lamPanel)
        end
    elseif cmd == "add" and rest ~= "" then
        local user, note = rest:match("^(%S+)%s*(.-)$")
        DN.AddTarget(user, note)
    elseif (cmd == "remove" or cmd == "del") and rest ~= "" then
        DN.RemoveTarget(rest)
    elseif cmd == "testbg" then
        DN.TriggerAlerts({
            { displayName = "@TARGET_DUMMY1", charName = "Dragonknight", note = "Your note is here" },
            { displayName = "@TARGET_DUMMY2", charName = "Werewolf", note = "Nerf DK PLS!" },
        }, "BG", true)
    elseif cmd == "testcyro" then
        DN.TriggerAlerts({
            { displayName = "@TARGET_DUMMY1", charName = "Dragonknight", note = "Your note is here" },
        }, "CYRODIIL", true)
    else
        d("|cFF8800[DeathNote Commands]|r")
        d("  |cFF8800/dn|r - Open DeathNote in Settings > Addons")
        d("  |cFF8800/dn add @UserID optional note|r - Add a player")
        d("  |cFF8800/dn remove @UserID|r - Remove a player")
        d("  |cFF8800/dn testbg|r - Test Battleground alerts + sound")
        d("  |cFF8800/dn testcyro|r - Test Cyrodiil alert + sound")
    end
end

-- ============================================================================
-- INITIALIZATION AND EVENTS
-- ============================================================================
local function OnAddonLoaded(event, addonName)
    if addonName ~= DN.name then return end
    EVENT_MANAGER:UnregisterForEvent(DN.name, EVENT_ADD_ON_LOADED)

    DN.sv = ZO_SavedVars:NewAccountWide("DeathNoteSV", 1, nil, defaults)
    -- Clean up any legacy character cache if present
    DN.sv.knownChars = nil

    -- Migrate old sound labels to the new descriptive names
    if DN.sv.selectedSound ~= "None (Muted)" and not SOUND_MAP[DN.sv.selectedSound] then
        DN.sv.selectedSound = "Warhorn"
    end

    RebuildSortedKeys()

    RegisterNoteDialog()
    SetupChatContextMenu()
    SetupAddonMenu()

    SLASH_COMMANDS["/dn"] = HandleSlashCommand
    SLASH_COMMANDS["/deathnote"] = HandleSlashCommand

    -- Battleground events
    EVENT_MANAGER:RegisterForEvent(DN.name, EVENT_PLAYER_ACTIVATED, function()
        ResetMatchTracking()
        zo_callLater(ScanBattlegroundScoreboard, 1500)
    end)

    EVENT_MANAGER:RegisterForEvent(DN.name, EVENT_BATTLEGROUND_STATE_CHANGED, function()
        ScanBattlegroundScoreboard()
    end)

    EVENT_MANAGER:RegisterForEvent(DN.name, EVENT_SCOREBOARD_UPDATED, function()
        ScanBattlegroundScoreboard()
    end)

    -- Cyrodiil events (Reticle over + Proximity AvA killfeed)
    EVENT_MANAGER:RegisterForEvent(DN.name, EVENT_RETICLE_TARGET_CHANGED, OnReticleTargetChanged)
    EVENT_MANAGER:RegisterForEvent(DN.name, EVENT_PVP_KILL_FEED_DEATH, OnAvAKillFeed)
end

EVENT_MANAGER:RegisterForEvent(DN.name, EVENT_ADD_ON_LOADED, OnAddonLoaded)
