-- Scribe Presets
-- Save scribing setups (grimoire + Focus/Signature/Affix scripts) and re-scribe one
-- with a single click while at a Scribing Altar.
--
-- Game API used (public, unprotected, API 101051):
--   RequestScribe(craftedAbilityId, primaryScriptId, secondaryScriptId, tertiaryScriptId)
--   GetCraftedAbilityActiveScriptIds, GetCostToScribeScripts, IsScribableScriptCombinationForCraftedAbility,
--   IsCraftedAbilityUnlocked, IsCraftedAbilityScriptUnlocked, IsCraftedAbilityScribed, ...

ScribePresets = ScribePresets or {}
local SP = ScribePresets

SP.name = "ScribePresets"
SP.displayName = "Scribe Presets"
SP.version = "1.3.0"
SP.callbacks = ZO_CallbackObject:New()

local CHAT_PREFIX = "|c7FD4FF[Scribe Presets]|r "
local RUNNER_NS = "ScribePresets_Runner"
local STEP_TIMEOUT_MS = 15000
local BUSY_RETRY_MS = 250
local MAX_BUSY_RETRIES = 60 -- 15 seconds
local BETWEEN_STEPS_MS = 300

local ACCOUNT_DEFAULTS =
{
    confirmBeforeApply = true,
    chatMessages = true,
    panel = {},
    characters = {}, -- [characterId] = { name = "...", setups = { ... } }
}

---------------------------------------------------------------------------
-- Messages
---------------------------------------------------------------------------

-- Chat messages can be turned off with /spre chat. force is for replies to a
-- command you just typed, which always show.
function SP.Msg(text, force)
    if force or not SP.accountSV or SP.accountSV.chatMessages then
        d(CHAT_PREFIX .. text)
    end
end

-- Errors still show on screen when chat messages are off.
function SP.Alert(text)
    ZO_Alert(UI_ALERT_CATEGORY_ALERT, SOUNDS.NEGATIVE_CLICK, text)
    SP.Msg(text)
end

---------------------------------------------------------------------------
-- Names, icons, game state
---------------------------------------------------------------------------

function SP.GetGrimoireName(craftedAbilityId)
    local name = GetCraftedAbilityDisplayName(craftedAbilityId)
    if not name or name == "" then
        return string.format("Unknown grimoire (%d)", craftedAbilityId)
    end
    return zo_strformat("<<1>>", name)
end

function SP.GetScriptName(scriptId)
    local name = GetCraftedAbilityScriptDisplayName(scriptId)
    if not name or name == "" then
        return string.format("Unknown script (%d)", scriptId)
    end
    return zo_strformat("<<1>>", name)
end

function SP.GetGrimoireIcon(craftedAbilityId)
    return GetCraftedAbilityIcon(craftedAbilityId)
end

function SP.IsAtScribingAltar()
    return GetCraftingInteractionType() == CRAFTING_TYPE_SCRIBING
end

function SP.GetInkAmount()
    return ZO_Scribing_Manager.GetScribingInkAmount()
end

function SP.GetInkIconText(size)
    size = size or 18
    return zo_iconFormat(ZO_Scribing_Manager.GetScribingInkIcon(), size, size)
end

-- The game's scribing window object (keyboard or gamepad), only while it is open.
function SP.GetScribingUI()
    if SCRIBING_KEYBOARD and SCRIBING_KEYBOARD:IsShowing() then
        return SCRIBING_KEYBOARD
    end
    if SCRIBING_GAMEPAD and SCRIBING_GAMEPAD.IsShowing and SCRIBING_GAMEPAD:IsShowing() then
        return SCRIBING_GAMEPAD
    end
    return nil
end

function SP.IsEntryActive(entry)
    local p, s, t = GetCraftedAbilityActiveScriptIds(entry.craftedAbilityId)
    return p == entry.primary and s == entry.secondary and t == entry.tertiary
end

function SP.GetMissingScripts(entry)
    local missing = {}
    for _, scriptId in ipairs({ entry.primary, entry.secondary, entry.tertiary }) do
        if not IsCraftedAbilityScriptUnlocked(scriptId) then
            table.insert(missing, SP.GetScriptName(scriptId))
        end
    end
    return missing
end

-- The setup's custom name if it has one, otherwise the grimoire name.
function SP.GetSetupTitle(entry)
    if entry.customName and entry.customName ~= "" then
        return entry.customName
    end
    return SP.GetGrimoireName(entry.craftedAbilityId)
end

function SP.DescribeScripts(entry)
    return string.format("%s / %s / %s",
        SP.GetScriptName(entry.primary),
        SP.GetScriptName(entry.secondary),
        SP.GetScriptName(entry.tertiary))
end

function SP.DescribeEntry(entry)
    return SP.GetSetupTitle(entry) .. ": " .. SP.DescribeScripts(entry)
end

-- The default line text: grimoire name plus scripts.
function SP.GetDefaultLineText(entry)
    return SP.GetGrimoireName(entry.craftedAbilityId) .. ": " .. SP.DescribeScripts(entry)
end

-- What the panel line shows: the custom name on its own, or the default text.
function SP.GetLineText(entry)
    if entry.customName and entry.customName ~= "" then
        return entry.customName
    end
    return SP.GetDefaultLineText(entry)
end

local function IsSameSetup(a, b)
    return a.craftedAbilityId == b.craftedAbilityId and a.primary == b.primary
        and a.secondary == b.secondary and a.tertiary == b.tertiary
end

---------------------------------------------------------------------------
-- Saved setups: one list per character, all stored account-wide so the panel
-- can show any character's list. A flat list; setups for the same grimoire are
-- kept next to each other.
---------------------------------------------------------------------------

local function GetCharacterData(characterId)
    local characters = SP.accountSV.characters
    local data = characters[characterId]
    if not data then
        data = { setups = {} }
        characters[characterId] = data
    end
    data.setups = data.setups or {}
    return data
end

-- All characters on this account (this server), in the game's character order.
function SP.GetCharacterList()
    local list = {}
    for index = 1, GetNumCharacters() do
        local name, _, _, _, _, _, characterId = GetCharacterInfo(index)
        table.insert(list, { id = characterId, name = zo_strformat("<<1>>", name) })
    end
    return list
end

function SP.GetCharacterName(characterId)
    for _, character in ipairs(SP.GetCharacterList()) do
        if character.id == characterId then
            return character.name
        end
    end
    local data = SP.accountSV.characters[characterId]
    return data and data.name or "Unknown character"
end

function SP.GetViewedCharacterId()
    return SP.viewedCharacterId
end

function SP.SetViewedCharacter(characterId)
    if characterId == SP.viewedCharacterId then return end
    SP.viewedCharacterId = characterId
    SP.callbacks:FireCallbacks("SetupsChanged")
end

-- The list being shown: your own on login, or the one picked in the dropdown.
function SP.GetSetups()
    return GetCharacterData(SP.viewedCharacterId).setups
end

-- Returns the stored setup and whether it was newly added.
function SP.AddSetup(entry)
    local setups = SP.GetSetups()
    for _, existing in ipairs(setups) do
        if IsSameSetup(existing, entry) then
            return existing, false
        end
    end
    local newSetup =
    {
        craftedAbilityId = entry.craftedAbilityId,
        primary = entry.primary,
        secondary = entry.secondary,
        tertiary = entry.tertiary,
    }
    -- Insert after the last setup of the same grimoire so variants stay grouped.
    local insertAt = #setups + 1
    for index = #setups, 1, -1 do
        if setups[index].craftedAbilityId == entry.craftedAbilityId then
            insertAt = index + 1
            break
        end
    end
    table.insert(setups, insertAt, newSetup)
    return newSetup, true
end

function SP.RemoveSetup(setup)
    for index, other in ipairs(SP.GetSetups()) do
        if other == setup then
            table.remove(SP.GetSetups(), index)
            SP.callbacks:FireCallbacks("SetupsChanged")
            return true
        end
    end
    return false
end

-- Move a setup one place up (-1) or down (+1) in its list.
function SP.MoveSetup(setup, step)
    local setups = SP.GetSetups()
    for index, other in ipairs(setups) do
        if other == setup then
            local newIndex = zo_clamp(index + step, 1, #setups)
            if newIndex ~= index then
                table.remove(setups, index)
                table.insert(setups, newIndex, setup)
                SP.callbacks:FireCallbacks("SetupsChanged")
            end
            return
        end
    end
end

-- The custom name replaces the whole line text. An empty name (or the unchanged
-- default text) goes back to showing the grimoire name and scripts.
function SP.RenameSetup(setup, newName)
    newName = zo_strtrim(newName or "")
    if newName == "" or newName == SP.GetDefaultLineText(setup) then
        setup.customName = nil
    else
        setup.customName = newName
    end
    SP.callbacks:FireCallbacks("SetupsChanged")
end

-- Earlier versions kept this character's data in per-character saved variables
-- (first as named presets, then as a flat list). Move it into the account-wide
-- table once, the first time each character logs in with this version.
local function MigrateCharacterData(charSV)
    if type(charSV.presets) == "table" then
        for _, preset in ipairs(charSV.presets) do
            for _, entry in ipairs(preset.entries or {}) do
                SP.AddSetup(entry)
            end
        end
        charSV.presets = nil
    end
    if type(charSV.setups) == "table" then
        for _, entry in ipairs(charSV.setups) do
            local added = SP.AddSetup(entry)
            added.customName = entry.customName
        end
        charSV.setups = nil
    end
end

---------------------------------------------------------------------------
-- Capturing setups
---------------------------------------------------------------------------

-- What's selected in the scribing window right now. Falls back to the grimoire's
-- currently scribed scripts if not all three script slots are filled.
function SP.GetCurrentSelection()
    local ui = SP.GetScribingUI()
    if not ui then
        return nil, "Open the scribing window at a Scribing Altar first."
    end
    local craftedAbilityId = ui:GetSlottedCraftedAbilityId()
    if not craftedAbilityId or craftedAbilityId == 0 then
        return nil, "Select a grimoire in the scribing window first."
    end
    local p, s, t = ui:GetSlottedScriptIds()
    local usedActive = false
    if p == 0 or s == 0 or t == 0 then
        if IsCraftedAbilityScribed(craftedAbilityId) then
            p, s, t = GetCraftedAbilityActiveScriptIds(craftedAbilityId)
            usedActive = true
        else
            return nil, "Pick all three scripts (Focus, Signature, Affix) first."
        end
    end
    if not IsScribableScriptCombinationForCraftedAbility(craftedAbilityId, p, s, t) then
        return nil, "Those scripts can't be scribed together on this grimoire."
    end
    return { craftedAbilityId = craftedAbilityId, primary = p, secondary = s, tertiary = t }, nil, usedActive
end

-- Scribed grimoires. With onBarsOnly, only those slotted on an action bar.
function SP.GetScribedEntries(onBarsOnly)
    local entries = {}
    local function AddEntry(craftedAbilityId)
        local p, s, t = GetCraftedAbilityActiveScriptIds(craftedAbilityId)
        if p ~= 0 and s ~= 0 and t ~= 0 then
            table.insert(entries, { craftedAbilityId = craftedAbilityId, primary = p, secondary = s, tertiary = t })
        end
    end

    if onBarsOnly then
        for _, craftedAbilityId in ipairs(SP.GetCraftedAbilitiesOnBars()) do
            AddEntry(craftedAbilityId)
        end
    else
        for index = 1, GetNumCraftedAbilities() do
            local craftedAbilityId = GetCraftedAbilityIdAtIndex(index)
            if IsCraftedAbilityScribed(craftedAbilityId) then
                AddEntry(craftedAbilityId)
            end
        end
    end
    return entries
end

-- Scribed grimoires slotted on the front or back bar (both, not just the active one),
-- front bar first, left to right.
function SP.GetCraftedAbilitiesOnBars()
    local found, seen = {}, {}
    for _, hotbarCategory in ipairs({ HOTBAR_CATEGORY_PRIMARY, HOTBAR_CATEGORY_BACKUP }) do
        for slotIndex = ACTION_BAR_FIRST_NORMAL_SLOT_INDEX, ACTION_BAR_ULTIMATE_SLOT_INDEX do
            local boundId = GetSlotBoundId(slotIndex, hotbarCategory)
            if boundId and boundId ~= 0 then
                local craftedAbilityId = 0
                if GetSlotType(slotIndex, hotbarCategory) == ACTION_TYPE_CRAFTED_ABILITY and IsCraftedAbilityScribed(boundId) then
                    -- Some slots report the grimoire id directly...
                    craftedAbilityId = boundId
                else
                    -- ...others the ability id of the scribed skill.
                    craftedAbilityId = GetAbilityCraftedAbilityId(boundId) or 0
                end
                if craftedAbilityId ~= 0 and not seen[craftedAbilityId] and IsCraftedAbilityScribed(craftedAbilityId) then
                    seen[craftedAbilityId] = true
                    table.insert(found, craftedAbilityId)
                end
            end
        end
    end
    return found
end

function SP.SaveSelection()
    local selection, err, usedActive = SP.GetCurrentSelection()
    if not selection then
        SP.Alert(err)
        return false
    end
    local _, added = SP.AddSetup(selection)
    if added then
        local suffix = usedActive and " (its currently scribed scripts)" or ""
        SP.Msg("Saved " .. SP.DescribeEntry(selection) .. suffix)
        SP.callbacks:FireCallbacks("SetupsChanged")
    else
        SP.Msg("Already saved: " .. SP.DescribeEntry(selection))
    end
    return true
end

function SP.SnapshotBars()
    local entries = SP.GetScribedEntries(true)
    local source = "on your front and back bars"
    if #entries == 0 then
        entries = SP.GetScribedEntries(false)
        source = "scribed"
    end
    if #entries == 0 then
        SP.Alert("You don't have any scribed skills to save.")
        return false
    end
    local addedCount = 0
    for _, entry in ipairs(entries) do
        local _, added = SP.AddSetup(entry)
        if added then addedCount = addedCount + 1 end
    end
    SP.Msg(string.format("Saved %d new setup(s) from %d skill(s) %s.", addedCount, #entries, source))
    SP.callbacks:FireCallbacks("SetupsChanged")
    return true
end

---------------------------------------------------------------------------
-- Planning an apply
---------------------------------------------------------------------------

function SP.BuildPlan(entries)
    local plan = { steps = {}, alreadyActive = {}, problems = {}, totalCost = 0 }
    for _, entry in ipairs(entries) do
        local id = entry.craftedAbilityId
        local name = SP.GetGrimoireName(id)
        if not IsCraftedAbilityUnlocked(id) then
            table.insert(plan.problems, name .. ": grimoire not unlocked on this character")
        else
            local missing = SP.GetMissingScripts(entry)
            if #missing > 0 then
                table.insert(plan.problems, name .. ": missing " .. table.concat(missing, ", "))
            elseif not IsScribableScriptCombinationForCraftedAbility(id, entry.primary, entry.secondary, entry.tertiary) then
                table.insert(plan.problems, name .. ": script combination is no longer valid")
            elseif SP.IsEntryActive(entry) then
                table.insert(plan.alreadyActive, name)
            else
                local cost = GetCostToScribeScripts(id, entry.primary, entry.secondary, entry.tertiary)
                plan.totalCost = plan.totalCost + cost
                table.insert(plan.steps,
                {
                    craftedAbilityId = id,
                    primary = entry.primary,
                    secondary = entry.secondary,
                    tertiary = entry.tertiary,
                    customName = entry.customName,
                    cost = cost,
                    name = name,
                })
            end
        end
    end
    return plan
end

---------------------------------------------------------------------------
-- Running an apply: one RequestScribe at a time, waiting for each to finish
---------------------------------------------------------------------------

local runner = nil

function SP.IsBusy()
    return runner ~= nil
end

local function StopRunnerTimers()
    EVENT_MANAGER:UnregisterForUpdate(RUNNER_NS .. "Timeout")
    EVENT_MANAGER:UnregisterForUpdate(RUNNER_NS .. "Retry")
end

local function FinishRun(success, reason)
    StopRunnerTimers()
    local finished = runner
    runner = nil
    if not finished then return end

    if success then
        SP.Msg(string.format("Scribed %d skill(s).", finished.completed))
    else
        SP.Alert(string.format("Stopped after %d of %d skill(s): %s",
            finished.completed, #finished.steps, reason or "unknown error"))
    end
    SP.callbacks:FireCallbacks("SetupsChanged")
end

-- Mirror the step in the game's own scribing window, so it shows what is being scribed
-- and records the result correctly in its "Recent" list.
local function SyncGameWindow(step)
    local ui = SP.GetScribingUI()
    if ui and ui.SetupRecentCraftedAbilityToCraft then
        pcall(ui.SetupRecentCraftedAbilityToCraft, ui, step.craftedAbilityId, step.primary, step.secondary, step.tertiary)
    end
end

local RequestCurrentStep

local function ScheduleRetry(delayMs)
    EVENT_MANAGER:UnregisterForUpdate(RUNNER_NS .. "Retry")
    EVENT_MANAGER:RegisterForUpdate(RUNNER_NS .. "Retry", delayMs, function()
        EVENT_MANAGER:UnregisterForUpdate(RUNNER_NS .. "Retry")
        RequestCurrentStep()
    end)
end

RequestCurrentStep = function()
    if not runner then return end
    if not SP.IsAtScribingAltar() then
        FinishRun(false, "you left the Scribing Altar")
        return
    end
    if ZO_CraftingUtils_IsPerformingCraftProcess() then
        runner.busyRetries = runner.busyRetries + 1
        if runner.busyRetries > MAX_BUSY_RETRIES then
            FinishRun(false, "the altar stayed busy")
        else
            ScheduleRetry(BUSY_RETRY_MS)
        end
        return
    end
    runner.busyRetries = 0

    local step = runner.steps[runner.index]
    runner.awaitingResult = true

    SyncGameWindow(step)
    RequestScribe(step.craftedAbilityId, step.primary, step.secondary, step.tertiary)

    EVENT_MANAGER:UnregisterForUpdate(RUNNER_NS .. "Timeout")
    EVENT_MANAGER:RegisterForUpdate(RUNNER_NS .. "Timeout", STEP_TIMEOUT_MS, function()
        FinishRun(false, "timed out waiting for " .. step.name)
    end)
end

local function OnStepCompleted()
    if not runner or not runner.awaitingResult then return end
    runner.awaitingResult = false
    StopRunnerTimers()
    runner.completed = runner.completed + 1

    if runner.index >= #runner.steps then
        FinishRun(true)
    else
        runner.index = runner.index + 1
        ScheduleRetry(BETWEEN_STEPS_MS)
    end
end

local function StartRun(plan)
    runner =
    {
        steps = plan.steps,
        index = 1,
        completed = 0,
        busyRetries = 0,
        awaitingResult = false,
    }
    RequestCurrentStep()
end

local function BuildConfirmText(plan, ink)
    local lines = {}
    if #plan.steps == 1 then
        local step = plan.steps[1]
        table.insert(lines, string.format("Scribe %s for %d %s?  (you have %d)",
            SP.DescribeEntry(step), plan.totalCost, SP.GetInkIconText(20), ink))
    else
        table.insert(lines, string.format("Scribe %d skill(s) for %d %s?  (you have %d)",
            #plan.steps, plan.totalCost, SP.GetInkIconText(20), ink))
        for _, step in ipairs(plan.steps) do
            table.insert(lines, SP.DescribeEntry(step))
        end
    end
    if #plan.problems > 0 then
        table.insert(lines, "")
        table.insert(lines, "|cFF6666Skipped:|r")
        for _, problem in ipairs(plan.problems) do
            table.insert(lines, problem)
        end
    end
    return table.concat(lines, "\n")
end

-- Scribe one or more setups.
function SP.ApplySetups(entries, skipConfirm)
    if SP.IsBusy() then
        SP.Alert("Already scribing, wait for it to finish.")
        return
    end
    if not SP.IsAtScribingAltar() then
        SP.Alert("You need to be using a Scribing Altar.")
        return
    end

    local plan = SP.BuildPlan(entries)
    for _, problem in ipairs(plan.problems) do
        SP.Msg("|cFF6666Can't scribe|r " .. problem)
    end
    if #plan.steps == 0 then
        if #plan.problems == 0 then
            SP.Msg("Already scribed that way.")
        else
            SP.Alert("Nothing here can be scribed on this character.")
        end
        return
    end

    local ink = SP.GetInkAmount()
    if plan.totalCost > ink then
        SP.Alert(string.format("Not enough ink: needs %d, you have %d.", plan.totalCost, ink))
        return
    end

    if SP.accountSV.confirmBeforeApply and not skipConfirm then
        SP.Confirm(BuildConfirmText(plan, ink), function()
            -- Re-plan in case anything changed while the dialog was open.
            SP.ApplySetups(entries, true)
        end)
    else
        StartRun(plan)
    end
end

function SP.ApplySetup(setup, skipConfirm)
    SP.ApplySetups({ setup }, skipConfirm)
end

---------------------------------------------------------------------------
-- Confirmation dialog
---------------------------------------------------------------------------

local CONFIRM_DIALOG = "SCRIBEPRESETS_CONFIRM"
local RENAME_DIALOG = "SCRIBEPRESETS_RENAME"

-- "Don't ask again" checkbox, created once and moved onto whichever dialog
-- window the game uses for the confirm box.
local dontAskCheckbox

local function GetDontAskCheckbox(dialog)
    if not dontAskCheckbox then
        dontAskCheckbox = WINDOW_MANAGER:CreateControlFromVirtual("ScribePresetsDontAskCheck", dialog, "ZO_CheckButton")
        ZO_CheckButton_SetLabelText(dontAskCheckbox, "Don't ask again")
    end
    dontAskCheckbox:SetParent(dialog)
    dontAskCheckbox:ClearAnchors()
    dontAskCheckbox:SetAnchor(BOTTOMLEFT, dialog:GetNamedChild("Text"), BOTTOMLEFT, 0, 0)
    return dontAskCheckbox
end

local function RegisterDialogs()
    ZO_Dialogs_RegisterCustomDialog(RENAME_DIALOG,
    {
        title = { text = "Rename" },
        mainText = { text = "<<1>>" },
        editBox =
        {
            defaultText = "Leave empty to show the grimoire and scripts",
            maxInputCharacters = 100,
        },
        buttons =
        {
            {
                requiresTextInput = false,
                text = SI_DIALOG_CONFIRM,
                callback = function(dialog)
                    local setup = dialog.data and dialog.data.setup
                    if setup then
                        SP.RenameSetup(setup, ZO_Dialogs_GetEditBoxText(dialog))
                    end
                end,
            },
            {
                text = SI_DIALOG_CANCEL,
            },
        },
    })

    ZO_Dialogs_RegisterCustomDialog(CONFIRM_DIALOG,
    {
        title = { text = SP.displayName },
        mainText = { text = "<<1>>" },
        finishedCallback = function()
            if dontAskCheckbox then dontAskCheckbox:SetHidden(true) end
        end,
        buttons =
        {
            {
                text = SI_DIALOG_CONFIRM,
                callback = function(dialog)
                    -- The checkbox only takes effect when you confirm.
                    if dontAskCheckbox then
                        SP.accountSV.confirmBeforeApply = not ZO_CheckButton_IsChecked(dontAskCheckbox)
                    end
                    if dialog.data and dialog.data.onConfirm then
                        dialog.data.onConfirm()
                    end
                end,
            },
            {
                text = SI_DIALOG_CANCEL,
            },
        },
    })
end

function SP.ShowRenameDialog(setup)
    ZO_Dialogs_ShowDialog(RENAME_DIALOG, { setup = setup },
    {
        mainTextParams = { SP.GetDefaultLineText(setup) },
        initialEditText = SP.GetLineText(setup),
    })
end

function SP.Confirm(text, onConfirm)
    -- Blank lines at the end leave room for the checkbox under the text.
    local dialog = ZO_Dialogs_ShowDialog(CONFIRM_DIALOG, { onConfirm = onConfirm }, { mainTextParams = { text .. "\n\n " } })
    -- The game's dialogs have no checkbox option, so attach one to the window it used.
    if dialog then
        local checkbox = GetDontAskCheckbox(dialog)
        ZO_CheckButton_SetCheckState(checkbox, not SP.accountSV.confirmBeforeApply)
        checkbox:SetHidden(false)
    end
end

---------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------

local function OnCraftCompleted(_, craftSkill)
    if craftSkill == CRAFTING_TYPE_SCRIBING then
        OnStepCompleted()
    end
end

local function OnCraftFailed(_, tradeskillResult)
    if runner and runner.awaitingResult then
        FinishRun(false, GetString("SI_TRADESKILLRESULT", tradeskillResult))
    end
end

local function OnScribingError(_, result)
    if runner and runner.awaitingResult then
        local stringId = _G["SI_SCRIBINGERRORRESULT" .. tostring(result)]
        local text = stringId and GetString(stringId) or ("scribing error " .. tostring(result))
        FinishRun(false, text)
    end
end

local function OnEndCraftingStationInteract(_, craftSkill)
    if craftSkill == CRAFTING_TYPE_SCRIBING and runner then
        FinishRun(false, "you left the Scribing Altar")
    end
end

local function RegisterEvents()
    EVENT_MANAGER:RegisterForEvent(RUNNER_NS, EVENT_CRAFT_COMPLETED, OnCraftCompleted)
    EVENT_MANAGER:RegisterForEvent(RUNNER_NS, EVENT_CRAFT_FAILED, OnCraftFailed)
    EVENT_MANAGER:RegisterForEvent(RUNNER_NS, EVENT_SCRIBING_ERROR_RESULT, OnScribingError)
    EVENT_MANAGER:RegisterForEvent(RUNNER_NS, EVENT_END_CRAFTING_STATION_INTERACT, OnEndCraftingStationInteract)
    -- The game's scribing window advances on this callback too; whichever comes first wins.
    CALLBACK_MANAGER:RegisterCallback("CraftingAnimationsStopped", OnStepCompleted)
end

---------------------------------------------------------------------------
-- Slash commands
---------------------------------------------------------------------------

-- /spre          shows the panel again after it was closed with the x.
-- /spre confirm  turns the scribe confirm box on or off.
-- /spre chat     turns this addon's chat messages on or off.
local function HandleSlashCommand(args)
    local command = zo_strlower(zo_strtrim(args or ""))
    if command == "confirm" then
        SP.accountSV.confirmBeforeApply = not SP.accountSV.confirmBeforeApply
        SP.Msg("Confirm box before scribing: " .. (SP.accountSV.confirmBeforeApply and "on" or "off"), true)
    elseif command == "chat" then
        SP.accountSV.chatMessages = not SP.accountSV.chatMessages
        SP.Msg("Chat messages: " .. (SP.accountSV.chatMessages and "on" or "off"), true)
    elseif SP.UI and SP.UI.Show then
        SP.UI.Show()
    end
end


---------------------------------------------------------------------------
-- Init
---------------------------------------------------------------------------

local function OnAddOnLoaded(_, addonName)
    if addonName ~= SP.name then return end
    EVENT_MANAGER:UnregisterForEvent(SP.name, EVENT_ADD_ON_LOADED)

    SP.accountSV = ZO_SavedVars:NewAccountWide("ScribePresets_SV", 1, nil, ACCOUNT_DEFAULTS)

    -- Always start on the logged-in character's own list.
    SP.currentCharacterId = GetCurrentCharacterId()
    SP.viewedCharacterId = SP.currentCharacterId
    GetCharacterData(SP.currentCharacterId).name = zo_strformat("<<1>>", GetUnitName("player"))

    -- Only read to move older per-character data over.
    local charSV = ZO_SavedVars:NewCharacterIdSettings("ScribePresets_SV", 1, nil, {})
    MigrateCharacterData(charSV)

    RegisterDialogs()
    RegisterEvents()

    SLASH_COMMANDS["/spre"] = HandleSlashCommand

    if SP.UI and SP.UI.Initialize then
        SP.UI.Initialize()
    end
end

EVENT_MANAGER:RegisterForEvent(SP.name, EVENT_ADD_ON_LOADED, OnAddOnLoaded)
