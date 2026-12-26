-- Souls Dialog: NPC conversations in the style of Dark Souls.
-- The game's own dialog window keeps running underneath. Its choices and rewards are moved into the
-- new look, so costs, warnings, countdowns, tooltips and other addons work as before.

local SD = SoulsDialog
local Look, Voice = SD.Look, SD.Voice
local ADDON_NAME = "SoulsDialog"

local DEFAULTS = {
    freeCamera = true,          -- look around and walk while an NPC talks
    keepCamera = true,          -- no zoom on the NPC
    hideGlow = true,            -- no outline around the NPC
    followVoice = true,
    readingSpeed = 15,          -- characters per second, for texts without a voice
    scale = 85,                 -- percent, for everything
    fade = 55,                  -- percent, the black at the bottom of the screen
    font = "garamond",
    subtitleSize = 36,
    height = 10,                -- percent of the screen below the subtitles and the choices
    band = false,
    choiceSize = 28,
    hideSubtitles = true,       -- while you choose
    walkKeys = false,
    autoClose = true,           -- when a goodbye is all there is to choose
    prompt = true,              -- the strip with the key when you look at something you can use
    promptName = true,
    promptX = 0,                -- percent of the screen to the right of the middle
    promptHeight = 10,          -- percent of the screen below it
    instantShops = true,
    greetOnce = true,           -- merchants do not say it again when their store opens
    voicePace = 1,              -- learned, see Voice.lua
}
SD.DEFAULTS = DEFAULTS
SD.settings = DEFAULTS

local TALK_LAYER, TOGGLE_LAYER, MOUSE_LAYER, CHOICE_LAYER, WALK_LAYER = "SoulsDialog", "SoulsDialogWalkToggle", "SoulsDialogMouse", "SoulsDialogChoices", "SoulsDialogWalkKeys"
local GAME_LAYER = "Conversation"      -- the game's own keys for a talk
local LATE_KEY_LAYER = "SoulsDialogLateKey"

local LINE_GUARD_MS = 150       -- the click that picked a choice must not skip the first line
local CHOICE_GUARD_MS = 350     -- skipping through lines must not pick the first choice
local SETTLE_MS = 1000
local LATE_KEY_MS = 600         -- a key meant for the last line must not start the talk again

-- Conversations that are really a menu get the framed one, with a sign.
local MENU_ICONS = {}
for name, icon in pairs({
    ARMORY = "outfitstation", BANK = "bank", COMPANION_MENU = "outfitstation", DYE_STATION = "dyestation", GUILDBANK = "bank", GUILDKIOSK_BID = "guildkiosk",
    GUILDKIOSK_PURCHASE = "guildkiosk", BUY_BAG_SPACE = "vendor", MAIL = "bank", RETRAIT = "transmute", SHOP = "vendor", STABLE = "stable", TRADINGHOUSE = "guildkiosk",
}) do
    local optionType = _G["CHATTER_START_" .. name]
    if optionType then MENU_ICONS[optionType] = Look.GetIcon(icon) end
end
local REWARD_ICON = "EsoUI/Art/Compass/quest_icon.dds"
local GUARD_ICON = Look.GetIcon("fence")

local STATE_OFF, STATE_LINES, STATE_CHOICES = 0, 1, 2
local state = STATE_OFF

local fullText, lines, lineIndex, lineShownAt, lineHidden = "", {}, 0, 0, false
local acceptInputAt, openedAt = 0, 0
local checkedMenu, hasRewards, menuIcon = false, false, nil
local isGreeting = false        -- the menu is up while the NPC still talks
local selected, laidOutCount = 1, 0
local zoomStopped = false
local cameraFree, cursorWanted = false, false
local activeLayers = {}
local gameKeysTaken = false
local walkToggleAt = 0

local options                   -- the game's ten choice labels
local interactScene

------------------------------------------------------------------------
-- Helpers
------------------------------------------------------------------------

local function SetLayer(name, active)
    if active and not activeLayers[name] then
        activeLayers[name] = true
        PushActionLayerByName(name)
    elseif not active and activeLayers[name] then
        activeLayers[name] = nil
        RemoveActionLayerByName(name)
    end
end

-- The game's keys for a talk swallow every number key, even one that is also the walk key. So ours take
-- their place, and theirs come back before the game removes them itself.
local function SetTalkKeys(active)
    if active and not activeLayers[TALK_LAYER] and IsActionLayerActiveByName(GAME_LAYER) then
        gameKeysTaken = true
        RemoveActionLayerByName(GAME_LAYER)
    elseif not active and gameKeysTaken then
        gameKeysTaken = false
        PushActionLayerByName(GAME_LAYER)
    end
    SetLayer(TALK_LAYER, active)
    SetLayer(TOGGLE_LAYER, active)
end

local function OptionCount()
    local count = 0
    while options[count + 1] and options[count + 1].optionIndex do
        count = count + 1
    end
    return count
end

local function FindMenuIcon(count)
    if IsUnderArrest() then return GUARD_ICON end
    for i = 1, count do
        local icon = MENU_ICONS[options[i].optionType]
        if icon then return icon end
    end
    return hasRewards and REWARD_ICON or nil
end

------------------------------------------------------------------------
-- Camera
------------------------------------------------------------------------

-- The game shows the cursor during a talk, and closes the talk when you walk or leave the cursor. Without
-- the cursor the mouse turns the camera as usual, and walking no longer closes anything.
local function SetCameraFree(free)
    cameraFree = free
    SetGameCameraUIMode(not free)
    SetLayer(MOUSE_LAYER, free)
end

local function UpdateCamera(now)
    if cameraFree and IsGameCameraUIModeActive() then
        -- Something else asked for the cursor, such as another addon's window. It may keep it.
        cameraFree = false
        SetLayer(MOUSE_LAYER, false)
        if now > openedAt + SETTLE_MS then cursorWanted = true end
    end
    local wanted = SD.settings.freeCamera and not cursorWanted and DoesGameHaveFocus() and not ZO_Dialogs_IsShowingDialog()
    if cameraFree and not wanted then
        SetCameraFree(false)
    elseif wanted and not cameraFree and IsGameCameraActive() and IsMouseWithinClientArea() and not IsUserAdjustingClientWindow() then
        SetCameraFree(true)
    end
end

-- The cursor key switches between looking around and pointing.
function SD.ToggleCursor()
    if not SD.settings.freeCamera then return false end
    cursorWanted = not cursorWanted
    return true
end

-- Runs as soon as the NPC answers, before the window opens, so the zoom hardly gets to start.
local function StopZoom()
    if SD.settings.keepCamera and IsInteractionUsingInteractCamera() then
        zoomStopped = true
        SetInteractionUsingInteractCamera(false)
    end
end

local function AllowZoom()
    if zoomStopped then
        zoomStopped = false
        SetInteractionUsingInteractCamera(true)
    end
end

-- The outline is a setting of the game. It goes off for the length of a talk and is never saved that way.
local GLOWS = { IN_WORLD_UI_SETTING_TARGET_GLOW_ENABLED, IN_WORLD_UI_SETTING_INTERACTABLE_GLOW_ENABLED }
local glowBefore = {}

local function StopGlow()
    if not SD.settings.hideGlow then return end
    for _, glow in ipairs(GLOWS) do
        if not glowBefore[glow] and GetSetting_Bool(SETTING_TYPE_IN_WORLD, glow) then
            glowBefore[glow] = GetSetting(SETTING_TYPE_IN_WORLD, glow)
            SetSetting(SETTING_TYPE_IN_WORLD, glow, "0", SETTINGS_SET_OPTION_DO_NOT_SAVE_TO_PERSISTED_DATA)
        end
    end
end

local function AllowGlow()
    for glow, value in pairs(glowBefore) do
        glowBefore[glow] = nil
        SetSetting(SETTING_TYPE_IN_WORLD, glow, value, SETTINGS_SET_OPTION_DO_NOT_SAVE_TO_PERSISTED_DATA)
    end
end

------------------------------------------------------------------------
-- Lines and choices
------------------------------------------------------------------------

local function ShowLine(index)
    lineIndex, lineHidden = index, false
    lineShownAt = GetFrameTimeMilliseconds()
    Look.ShowLine(lines[index] or "")
end

local function StartLines()
    state = STATE_LINES
    isGreeting = false
    laidOutCount = 0
    selected = 1
    acceptInputAt = GetFrameTimeMilliseconds() + LINE_GUARD_MS
    SetLayer(CHOICE_LAYER, false)
    SetLayer(WALK_LAYER, false)
    Look.SetBoxHidden(true)
    Voice.Start(fullText, lines)
    ShowLine(1)
end

local function StartChoices()
    state = STATE_CHOICES
    acceptInputAt = GetFrameTimeMilliseconds() + CHOICE_GUARD_MS
    Look.SetBoxHidden(false)
    SetLayer(CHOICE_LAYER, true)
    if SD.settings.walkKeys then
        StopAllMovement()       -- a key still held down must not leave you running
        SetLayer(WALK_LAYER, true)
    end
end

-- Fleeing from a guard does not count, and neither does a goodbye with consequences.
local function IsOnlyGoodbye(count)
    return count == 1 and #lines > 0 and SD.settings.autoClose and options[1].optionType == CHATTER_GOODBYE
        and not options[1].isImportant and not hasRewards and not IsUnderArrest()
end

local function AllowLateKeys()
    SetLayer(LATE_KEY_LAYER, false)
end

local function SayGoodbye()
    SetLayer(LATE_KEY_LAYER, true)
    zo_callLater(AllowLateKeys, LATE_KEY_MS)
    INTERACTION:HandleChatterOptionClicked(options[1])
end

local function SkipToChoices()
    local isLast, count = lineIndex >= #lines, OptionCount()
    if not isLast then ShowLine(#lines) end
    if IsOnlyGoodbye(count) then
        if isLast then SayGoodbye() end
    elseif count > 0 then
        StartChoices()
    end
end

-- Runs every frame while the dialog is on screen.
local function OnUpdate()
    if state == STATE_OFF then return end
    local now = GetFrameTimeMilliseconds()
    -- Not earlier: the game puts its own dialog keys on top when the window opens, and these have to go above.
    SetTalkKeys(true)
    UpdateCamera(now)
    Look.Animate(now)

    local count = OptionCount()
    if count > 0 and not checkedMenu then
        checkedMenu = true
        menuIcon = FindMenuIcon(count)
        -- Merchants show their menu while they greet you. A guard does too: his timer is running.
        if IsUnderArrest() or (menuIcon and not hasRewards and SD.settings.instantShops) then
            if not SD.settings.followVoice then
                lines = { fullText }
                Voice.Measure(lines)
                ShowLine(1)
            end
            isGreeting = true
            StartChoices()
        end
    end

    local follow = SD.settings.followVoice
    if lineIndex < #lines then
        if follow and Voice.IsLineOver(lineIndex, lineShownAt) then ShowLine(lineIndex + 1) end
    elseif state == STATE_LINES and count > 0 then
        if IsOnlyGoodbye(count) then
            if follow and Voice.IsLastLineRead(lineShownAt) then
                SayGoodbye()
                return
            end
        elseif not follow or Voice.IsLineOver(lineIndex, lineShownAt) then
            StartChoices()
        end
    end
    if state == STATE_CHOICES and count > 0 and count ~= laidOutCount then
        laidOutCount = count
        selected = zo_min(selected, count)
        Look.Layout(count, selected, hasRewards, menuIcon)
    end
    if state == STATE_CHOICES and not lineHidden and SD.settings.hideSubtitles and lineIndex >= #lines
        and (not isGreeting or Voice.IsLineOver(lineIndex, lineShownAt)) then
        lineHidden = true
        Look.HideLine()
    end
end

------------------------------------------------------------------------
-- Input
------------------------------------------------------------------------

function SD.Confirm()
    local now = GetFrameTimeMilliseconds()
    if state == STATE_OFF or now < acceptInputAt then return end
    if state == STATE_LINES then
        if lineIndex < #lines then ShowLine(lineIndex + 1) else SkipToChoices() end
    elseif options[selected].optionIndex then
        acceptInputAt = now + CHOICE_GUARD_MS       -- one press, one answer
        INTERACTION:HandleChatterOptionClicked(options[selected])
    end
end

function SD.MoveSelection(step)
    local count = OptionCount()
    if state ~= STATE_CHOICES or count == 0 then return end
    selected = (selected - 1 + step) % count + 1
    Look.Select(count, selected)
    PlaySound(step < 0 and SOUNDS.GAMEPAD_MENU_UP or SOUNDS.GAMEPAD_MENU_DOWN)
end

-- With the cursor: clicking anywhere in the world goes on. Clicks on the chat or another window do not count.
local function OnMouseUp(_, button)
    if cameraFree or button ~= MOUSE_BUTTON_INDEX_LEFT or state ~= STATE_LINES then return end
    local control = WINDOW_MANAGER:GetMouseOverControl()
    if not control or control == GuiRoot then SD.Confirm() end
end

-- Returning false passes a key on. Only the game itself may switch between walking and running, so when
-- the walk key is a number key too, that key goes all the way through to the game.
function SD.WalkToggleKey()
    walkToggleAt = GetFrameTimeMilliseconds()
    return false
end

function SD.NumberKey(index)
    if walkToggleAt == GetFrameTimeMilliseconds() then return false end
    INTERACT_WINDOW:SelectChatterOptionByIndex(index)
    return true
end

-- Number keys: skip to the choices while the NPC talks, pick one when they are up.
local function OnNumberKey(original, self, index)
    if state == STATE_LINES then
        SkipToChoices()
    elseif GetFrameTimeMilliseconds() >= acceptInputAt then
        original(self, index)
    end
end

-- The leave key. While the choices are still hidden it only takes a plain goodbye.
local function OnLeaveKey()
    local count = OptionCount()
    local last = options[count]
    if not last then return end
    if state == STATE_LINES and (last.optionType ~= CHATTER_GOODBYE or last.isImportant or IsUnderArrest() or IsInteractingWithMyAssistant()) then
        SkipToChoices()
    else
        INTERACTION:HandleChatterOptionClicked(last)
    end
end

------------------------------------------------------------------------
-- Following the game's window
------------------------------------------------------------------------

local function OnNewText(_, bodyText)
    StopZoom()
    fullText = bodyText or ""
    lines = SD.SplitLines(fullText)
    checkedMenu, hasRewards, menuIcon = false, false, nil
    StartLines()
end

local function OnSceneStateChange(_, newState)
    if newState == SCENE_SHOWING then
        cursorWanted = false
        openedAt = GetFrameTimeMilliseconds()
        Look.Darken()
        StopGlow()
        EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_GLOBAL_MOUSE_UP, OnMouseUp)
    elseif newState == SCENE_HIDING or newState == SCENE_HIDDEN then
        state = STATE_OFF
        Voice.Stop()
        -- The game expects its cursor when it closes the window, and then puts it away itself.
        if cameraFree then SetCameraFree(false) end
        SetLayer(WALK_LAYER, false)
        SetLayer(CHOICE_LAYER, false)
        SetTalkKeys(false)
        EVENT_MANAGER:UnregisterForEvent(ADDON_NAME, EVENT_GLOBAL_MOUSE_UP)
        -- Shops use the zoom for previews, so they get it back at once. Otherwise wait until the talk is
        -- over, or the camera would jump to the NPC for a moment.
        local nextScene = SCENE_MANAGER:GetNextScene()
        if newState == SCENE_HIDDEN or (nextScene and nextScene.GetInteractionInfo) then
            AllowZoom()
        end
        if newState == SCENE_HIDDEN then AllowGlow() end
    end
end

------------------------------------------------------------------------
-- Setup
------------------------------------------------------------------------

function SD.ApplySettings()
    Look.Apply()
    laidOutCount = 0        -- lay the choices out again if they are up
end

local function TakeOverWindow()
    -- Its parent decides when it runs, so it costs nothing while no one talks.
    WINDOW_MANAGER:CreateControl(ADDON_NAME .. "Driver", ZO_InteractWindow, CT_CONTROL):SetHandler("OnUpdate", OnUpdate)

    -- Replay starts the lines over along with the voice.
    ZO_PostHookHandler(ZO_InteractWindowReplayAudio, "OnClicked", function(_, button)
        if button == MOUSE_BUTTON_INDEX_LEFT and state == STATE_CHOICES then StartLines() end
    end)

    ZO_PostHook(INTERACTION, "ResetInteraction", OnNewText)
    ZO_PostHook(INTERACTION, "ShowQuestRewards", function() hasRewards = not ZO_InteractWindowCollapseContainerRewardArea:IsControlHidden() end)
    ZO_PostHook(INTERACTION, "OnScreenResized", SD.ApplySettings)

    local selectByIndex = INTERACTION.SelectChatterOptionByIndex
    INTERACTION.SelectChatterOptionByIndex = function(self, index) OnNumberKey(selectByIndex, self, index) end
    INTERACTION.SelectLastChatterOption = OnLeaveKey

    -- Every way to pick a choice ends up here. A companion has more to say than a greeting.
    ZO_PreHook(INTERACTION, "HandleChatterOptionClicked", function(_, label)
        if SD.settings.greetOnce and label.enabled and MENU_ICONS[label.optionType] and label.optionType ~= CHATTER_START_COMPANION_MENU then
            Voice.Mute()
        end
    end)

    ZO_PostHook("ZO_ChatterOption_MouseEnter", function(label)
        local count = OptionCount()
        for i = 1, count do
            if options[i] == label then
                selected = i
                Look.Select(count, i)
            end
        end
    end)
    ZO_PostHook("ZO_ChatterOption_MouseExit", function() Look.ColorOptions(OptionCount(), selected) end)

    interactScene = SCENE_MANAGER:GetScene("interact")
    interactScene:RegisterCallback("StateChange", OnSceneStateChange)

    -- Walking with the cursor out would close the talk. Go back to the free camera instead.
    ZO_PreHook(SCENE_MANAGER, "OnNewMovementInUIMode", function()
        if SD.settings.freeCamera and state ~= STATE_OFF and interactScene:IsShowing() and not ZO_Dialogs_IsShowingDialog() then
            cursorWanted = false
            return true
        end
    end)
    -- Switching to another program would close it too, unless the cursor is out.
    ZO_PreHook(SCENE_MANAGER, "OnGameFocusChanged", function()
        if cameraFree then SetCameraFree(false) end
    end)
    -- A loading screen or /reloadui in the middle of a talk.
    EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_PLAYER_DEACTIVATED, function()
        AllowGlow()
        Voice.Unmute()
    end)
    -- A talk that ended before its window could open.
    EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_INTERACTION_ENDED, function(_, interactType)
        if not interactScene:IsShowing() then AllowZoom() end
        -- The store is closed, and the game has cut off its voice.
        if interactType ~= INTERACTION_CONVERSATION then Voice.Unmute() end
    end)
end

EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_ADD_ON_LOADED, function(_, name)
    if name ~= ADDON_NAME then return end
    EVENT_MANAGER:UnregisterForEvent(ADDON_NAME, EVENT_ADD_ON_LOADED)
    SD.settings = ZO_SavedVars:NewAccountWide("SoulsDialog_SavedVariables", 2, nil, DEFAULTS)
    Voice.Unmute()
    options = INTERACTION.optionControls
    Look.Create()
    SD.ApplySettings()
    Look.SetBoxHidden(true)
    TakeOverWindow()
    SecurePostHook(RETICLE, "UpdateInteractText", Look.UpdatePrompt)
    SD.CreateSettingsMenu()
end)
