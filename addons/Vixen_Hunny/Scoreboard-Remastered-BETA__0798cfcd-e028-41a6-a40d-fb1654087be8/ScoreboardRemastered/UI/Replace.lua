-- Replaces the native battleground scoreboards (in-game and end-of-match) with
-- Scoreboard Remastered.
--
-- ESO's scoreboard toggle key shows one of two native scenes:
--   battleground_scoreboard_in_game     a HUD scene (you can still move and fight)
--   battleground_scoreboard_in_game_ui  the same in UI mode (cursor)
-- With sv.replaceNativeScoreboard on, the native board's fragment is taken out of
-- both scenes and our table is shown in its place, with its own keybind buttons.
-- The scenes themselves stay ESO's: the same key opens and closes them, the same
-- key layer ("BattlegroundScoreboard") stays active, nothing of ESO's is wrapped,
-- and no key layer is pushed (see UI/ScoreboardHook.lua for why that matters).
--
-- Buttons while the board is up (gamepad): only keys the native board already takes,
-- plus D-pad left / right and R3, so attacking, blocking and abilities keep working:
--   D-pad up / down     select (the native board's own previous / next player keys)
--   D-pad left / right  sort by the previous / next column
--   Player options key  show / hide details
--   R3                  full screen (kill feed, history, records: UI/Gamepad.lua)
--   Scoreboard key      close            Leave key   leave the battleground
-- On PC the mouse works in UI mode; the same previous / next keys move the selection.
--
-- When the match ends ESO shows a third scene, battleground_scoreboard_end_of_game. It
-- is replaced the same way, with its own buttons:
--   Y / Triangle (Y on a keyboard)  leave the battleground (no confirmation, like ESO's)
--   D-pad, player options, R3       as above
-- Three things differ from the in-game scenes:
--   * it has no keybind strip of its own, so the strip's fragments are added to it
--   * ESO sends the player keys to its own buttons there before the keybind strip, so
--     those buttons are disabled while our board is up (the Leave key stays ESO's)
--   * it can't be closed: ESO has no way to open it again
-- During a match, leaving asks first (ESO's confirmation). Y does it on a keyboard too; on
-- a controller Y stays the game's own button, unless ESO's Leave key is on it.
local SBR = ScoreboardRemastered
local R = { active = {}, installed = false }
SBR.Replace = R

local END_SCENE = "battleground_scoreboard_end_of_game"
local SCENE_NAMES = { "battleground_scoreboard_in_game", "battleground_scoreboard_in_game_ui", END_SCENE }
local IS_REPLACED_SCENE = {}
for _, name in ipairs(SCENE_NAMES) do IS_REPLACED_SCENE[name] = true end

-- Y is also jump: ignore it for a moment after the match ends, like ESO does, so
-- nobody leaves by accident.
local LEAVE_DELAY_MS = 2000

function R:IsEnabled()
    return SBR.sv.replaceNativeScoreboard ~= false
end

function R:IsReplacedScene(name)
    return IS_REPLACED_SCENE[name] == true and self:IsEnabled()
end

local function GetScene(name)
    return SCENE_MANAGER and SCENE_MANAGER.GetScene and SCENE_MANAGER:GetScene(name) or nil
end

local function SetFragmentInScene(scene, fragment, present)
    if not (scene and scene.HasFragment and fragment) then return end
    local has = scene:HasFragment(fragment)
    if present and not has then
        scene:AddFragment(fragment)
    elseif has and not present then
        scene:RemoveFragment(fragment)
    end
end

-- Take the native board out of (or put it back into) its scenes.
function R:Apply()
    local native = not self:IsEnabled()
    for _, name in ipairs(SCENE_NAMES) do
        SetFragmentInScene(GetScene(name), BATTLEGROUND_SCOREBOARD_FRAGMENT, native)
    end
    -- ESO's own button row and closing timer on the end-of-match board
    SetFragmentInScene(GetScene(END_SCENE), BATTLEGROUND_SCOREBOARD_END_OF_GAME_OPTIONS, native)
    if native then
        self:SetNativeEndButtonsEnabled(true)
        self:SetEndKeybindStrip(false)
    end
end

-- ESO's end-of-match buttons get the previous / next / player options keys before the
-- keybind strip does. A disabled button passes its key on to the strip.
function R:SetNativeEndButtonsEnabled(enabled)
    local native = BATTLEGROUND_SCOREBOARD_END_OF_GAME
    if not native then return end
    for _, key in ipairs({ "previousPlayerButton", "nextPlayerButton" }) do
        if native[key] then native[key]:SetEnabled(enabled) end
    end
    if native.playerOptionsButton then native.playerOptionsButton:SetEnabled(enabled and SBR.IsGamepad()) end
end

-- The keybind strip for the current input mode on the end-of-match scene (ESO does the
-- same for the in-game one).
function R:SetEndKeybindStrip(shown)
    local scene = GetScene(END_SCENE)
    if not (scene and FRAGMENT_GROUP) then return end
    local gamepad = SBR.IsGamepad()
    local groups = {
        { FRAGMENT_GROUP.GAMEPAD_KEYBIND_STRIP_GROUP, shown and gamepad },
        { FRAGMENT_GROUP.KEYBOARD_KEYBIND_STRIP_GROUP, shown and not gamepad },
    }
    for _, g in ipairs(groups) do
        for _, fragment in pairs(g[1] or {}) do SetFragmentInScene(scene, fragment, g[2]) end
    end
end

function R:Install()
    if self.installed or not SCENE_MANAGER then return end
    local any = false
    for _, name in ipairs(SCENE_NAMES) do
        local scene = GetScene(name)
        if scene and scene.RegisterCallback then
            any = true
            scene:RegisterCallback("StateChange", function(_, newState) R:OnSceneState(name, newState) end)
        end
    end
    if not any then return end
    self.installed = true
    self:Apply()
end

function R:SetEnabled(on)
    SBR.sv.replaceNativeScoreboard = on
    self:Apply()
end

function R:IsShowing()
    return next(self.active) ~= nil
end

-- Our board is up in place of ESO's end-of-match one.
function R:IsEndShowing()
    return self.active[END_SCENE] == true
end

-- Our callbacks run after the native scene's own (registered first), so at SHOWING
-- the native buttons and the match-info side panel have just been added: swap them.
function R:OnSceneState(name, newState)
    if not self:IsEnabled() then return end
    if newState == SCENE_SHOWING then
        self.active[name] = true
        self:Show(GetScene(name))
    elseif newState == SCENE_HIDDEN then
        self.active[name] = nil
        if not self:IsShowing() then self:Hide() end
    end
end

-- EVENT_BATTLEGROUND_STATE_CHANGED -> finished, after the match log has the result.
function R:OnMatchFinished()
    if not (self.installed and self:IsEnabled()) then return end
    self.leaveReadyAt = GetGameTimeMilliseconds() + LEAVE_DELAY_MS
    zo_callLater(function() R:UpdateKeybinds() end, LEAVE_DELAY_MS + 50)
    -- always start on the match that just ended, not one picked from the history
    SBR.Window.viewIndex = nil
    SBR.Window:OnDataChanged()
    -- ESO's board plays these when it opens
    local match = SBR.MatchLog:GetLive()
    local won = match and (match.result == "won" or match.result == "tie")
    local sound = SOUNDS and (won and SOUNDS.BATTLEGROUND_MATCH_WON or SOUNDS.BATTLEGROUND_MATCH_LOST)
    if sound then PlaySound(sound) end
    SBR.Window:Celebrate(match ~= nil and match.result == "won")
end

function R:CanLeave()
    return GetGameTimeMilliseconds() >= (self.leaveReadyAt or 0)
end

function R:Leave()
    if not (self:IsEndShowing() and self:CanLeave()) then return end
    if SOUNDS and SOUNDS.BATTLEGROUND_LEAVE_MATCH then PlaySound(SOUNDS.BATTLEGROUND_LEAVE_MATCH) end
    LeaveBattleground()
end

-- During a match: ESO's own confirmation.
function R:ConfirmLeave()
    if ZO_Dialogs_IsShowing("CONFIRM_LEAVE_BATTLEGROUND") then return end
    if SOUNDS and SOUNDS.BATTLEGROUND_LEAVE_MATCH then PlaySound(SOUNDS.BATTLEGROUND_LEAVE_MATCH) end
    ZO_Dialogs_ShowPlatformDialog("CONFIRM_LEAVE_BATTLEGROUND")
end

-- Seconds until the game closes the battleground by itself, or nil.
function R:GetClosingSeconds()
    if not self:IsEndShowing() then return nil end
    local ms = SBR.API("GetCurrentBattlegroundStateTimeRemaining")
    return type(ms) == "number" and ms > 0 and math.ceil(ms / 1000) or nil
end

local function NativeKeybindGroups()
    local native = ZO_BATTLEGROUND_SCOREBOARD_IN_GAME
    if not native then return {} end
    return { native.keybindStripDescriptor, native.listNavigationKeybindStripDescriptor }
end

function R:Show(scene)
    -- the match info side panel would sit under our details pane
    if scene and FRAGMENT_GROUP then
        for _, group in ipairs({ FRAGMENT_GROUP.BATTLEGROUND_MATCH_INFO_KEYBOARD_GROUP, FRAGMENT_GROUP.BATTLEGROUND_MATCH_INFO_GAMEPAD_GROUP }) do
            if group then scene:RemoveFragmentGroup(group) end
        end
    end
    for _, group in ipairs(NativeKeybindGroups()) do
        if group then KEYBIND_STRIP:RemoveKeybindButtonGroup(group) end
    end
    self:RemoveKeybinds()
    local atEnd = self:IsEndShowing()
    local ticker = SBR.name .. "_ClosingTimer"
    EVENT_MANAGER:UnregisterForUpdate(ticker)
    if atEnd then
        self:SetNativeEndButtonsEnabled(false)
        self:SetEndKeybindStrip(true)
        KEYBIND_STRIP:RemoveDefaultExit()
        self.exitRemoved = true
        EVENT_MANAGER:RegisterForUpdate(ticker, 1000, function() SBR.Window:RefreshFooter() end)
    end
    self.keybinds = self:BuildKeybinds(atEnd)
    SBR.Keys:Add(self.keybinds)
    self.keybindsAdded = true
    SBR.Window:ShowReplacement(atEnd)
end

function R:RemoveKeybinds()
    SBR.Gamepad.StopDPadRepeat()
    if self.keybindsAdded then
        SBR.Keys:Remove(self.keybinds)
        self.keybindsAdded = false
    end
    if self.exitRemoved then
        KEYBIND_STRIP:RestoreDefaultExit()
        self.exitRemoved = false
    end
end

function R:Hide()
    EVENT_MANAGER:UnregisterForUpdate(SBR.name .. "_ClosingTimer")
    self:RemoveKeybinds()
    SBR.Window:HideReplacement()
end

-- Switched between keyboard and gamepad on the end-of-match board, which stays open:
-- ESO has just put its side panel back for the new mode, so set everything up again.
function R:OnInputModeChanged()
    zo_callLater(function()
        if R:IsEndShowing() then R:Show(GetScene(END_SCENE)) end
    end, 0)
end

-- Same as the native close button. The end-of-match board can't be closed.
function R:Close()
    if not self:IsShowing() or self:IsEndShowing() then return end
    SCENE_MANAGER:RestoreHUDScene()
    SCENE_MANAGER:RestoreHUDUIScene()
end

function R:UpdateKeybinds()
    if self.keybindsAdded then SBR.Keys:Update(self.keybinds) end
end

local function Repeating(fn)
    -- hold-to-repeat on a keybind that sends key ups
    return function(up)
        SBR.Gamepad.StopDPadRepeat()
        if up then return end
        fn()
        SBR.Gamepad.StartDPadRepeat(fn)
    end
end

-- End of match: Y on a keyboard (the controller has its own Y / Triangle action). The keyboard key is a default bind
-- (SBR.RegisterDefaultKeys); if it couldn't be set, the button shows ESO's Leave key.
local function LeaveKeybind()
    return SBR.KeyFor("SBR_SCOREBOARD_LEAVE_KEY", false) and "SBR_SCOREBOARD_LEAVE_KEY" or "LEAVE_BATTLEGROUND"
end

function R:BuildKeybinds(atEnd)
    local W = SBR.Window
    local gamepad = function() return SBR.IsGamepad() end
    local detailsKey = "BATTLEGROUND_SCOREBOARD_PLAYER_OPTIONS"
    local group = {
        alignment = KEYBIND_STRIP_ALIGN_LEFT,
    }
    if atEnd then
        group[1] = {
            name = GetString(SI_BATTLEGROUND_SCOREBOARD_LEAVE_BATTLEGROUND),
            keybind = LeaveKeybind(), controller = "SBR_SCOREBOARD_LEAVE",
            callback = function() R:Leave() end,
            enabled = function() return R:CanLeave() end,
        }
        -- player options may itself be on Y: then that action leaves too (either one
        -- can get the key) and details move to A / Cross
        if SBR.IsGamepad() then
            local optionsKey = SBR.KeyFor(detailsKey, true)
            if optionsKey and optionsKey == SBR.KeyFor("UI_SHORTCUT_TERTIARY", true) then
                group[#group + 1] = {
                    keybind = detailsKey,
                    ethereal = true,
                    callback = function() R:Leave() end,
                }
                detailsKey = "SBR_SCOREBOARD_DETAILS"
            end
        end
    else
        group[1] = {
            name = GetString(SI_BATTLEGROUND_SCOREBOARD_CLOSE),
            keybind = "HIDE_BATTLEGROUND_SCOREBOARD",
            callback = function() R:Close() end,
        }
        group[2] = {
            name = GetString(SI_BATTLEGROUND_SCOREBOARD_LEAVE_BATTLEGROUND),
            keybind = "LEAVE_BATTLEGROUND",
            callback = function() R:ConfirmLeave() end,
        }
        group[3] = {
            keybind = "SBR_SCOREBOARD_LEAVE_KEY",
            ethereal = true,
            callback = function() R:ConfirmLeave() end,
        }
        -- Our other actions in this key layer may sit on the same controller button as
        -- ESO's Leave key, and either one can get the press: then they leave too.
        local leaveKey = SBR.KeyFor("LEAVE_BATTLEGROUND", true)
        for _, action in ipairs({ "SBR_SCOREBOARD_LEAVE", "SBR_SCOREBOARD_OPEN_LEFT_STICK", "SBR_SCOREBOARD_OPEN_QUATERNARY", "SBR_SCOREBOARD_DETAILS" }) do
            if leaveKey and leaveKey == SBR.KeyFor(action, true) then
                group[#group + 1] = {
                    keybind = action,
                    ethereal = true,
                    callback = function() R:ConfirmLeave() end,
                }
            end
        end
    end
    for _, button in ipairs({
        {
            name = function() return W.detailsOpen and "Hide details" or "Details" end,
            keybind = detailsKey,
            callback = function() W:ToggleDetails(); R:UpdateKeybinds() end,
            visible = gamepad,
        },
        {
            keybind = "BATTLEGROUND_SCOREBOARD_PREVIOUS",
            ethereal = true,
            handlesKeyUp = true,
            callback = Repeating(function() W:MoveSelection(-1) end),
        },
        {
            keybind = "BATTLEGROUND_SCOREBOARD_NEXT",
            ethereal = true,
            handlesKeyUp = true,
            callback = Repeating(function() W:MoveSelection(1) end),
        },
        {
            keybind = "SBR_SCOREBOARD_SORT_PREVIOUS",
            ethereal = true,
            handlesKeyUp = true,
            callback = Repeating(function() W:CycleSort(-1) end),
            enabled = gamepad,
        },
        {
            keybind = "SBR_SCOREBOARD_SORT_NEXT",
            ethereal = true,
            handlesKeyUp = true,
            callback = Repeating(function() W:CycleSort(1) end),
            enabled = gamepad,
        },
        {
            name = "Full screen",
            keybind = "SBR_SCOREBOARD_FULL_KEY", controller = "SBR_SCOREBOARD_OPEN_RIGHT_STICK",
            callback = function() SBR.Gamepad:Open() end,
            visible = gamepad,
        },
    }) do
        group[#group + 1] = button
    end
    return group
end
ScoreboardRemastered.Mark("UI/Replace.lua")
