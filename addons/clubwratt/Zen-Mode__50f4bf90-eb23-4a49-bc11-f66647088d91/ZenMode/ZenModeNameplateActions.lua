-- ZenModeNameplateActions.lua: Switches the nameplates off while the UI is hidden, and back.
--
-- Names and health bars over heads are the engine's, not the UI's: fading the UI leaves them. They are three
-- settings (all nameplates, all health bars, group markers) written by SetSetting, which a console keeps private:
-- add-on code cannot even name it (field, 2026-10-02).
--
-- The game's own Screenshot Mode writes those three settings, in the listener of its scene
-- (ingame/screenshotmode/gamepad/screenshotmode_gamepad.lua:19-35):
--   - as the scene shows, it records the three in SCREENSHOT_MODE_GAMEPAD (previousNameplateSetting,
--     previousHealthBarSetting, previousGroupIndicatorSetting) and switches health bars and group markers off;
--   - as the scene hides, it writes the three back from that record.
-- So this add-on has the game's own frame run that listener (GameEntryActions), and calls no settings function
-- itself:
--   - to read the player's own settings: the listener as for showing, then as for hiding, in one frame, which
--     leaves the settings as they were and the record holding them;
--   - to write: the three wanted values put in the record, then the listener as for hiding.
-- The listener's hiding half also calls SetGuiHidden("ingame", false), which shows a UI hidden by the engine's
-- call; the visibility tick hides it again.
--
-- The player's own settings are kept in the saved variables while the add-on has them switched off, so a game
-- that ends with the UI hidden still gets them back at the next hiding and showing.

local ZenModeNameplateActions = {}

local Utils = ZenMode.NameplateUtils
local GameEntry = ZenMode.GameEntryActions

local STATE_CHANGE = "StateChange"

-- Whether add-on code may read the settings, to say in the log what a write left behind.
local readBackOpen = false

---@return string|nil missing In words what this client lacks for it; nil where all is there
local function MissingScreenshotMode()
    local screen = rawget(_G, "SCREENSHOT_MODE_GAMEPAD")
    if type(screen) ~= "table" or type(screen.IsShowing) ~= "function" then
        return "the game has no SCREENSHOT_MODE_GAMEPAD"
    end
    local scene = rawget(_G, "GAMEPAD_SCREENSHOT_MODE_SCENE")
    if type(scene) ~= "table" or type(scene.FireCallbacks) ~= "function" then
        return "the game has no GAMEPAD_SCREENSHOT_MODE_SCENE"
    end
    return nil
end

---Leave the nameplates alone for the rest of the session, and say so on screen.
---@param why string
local function Fail(why)
    local live = ZenMode.state.nameplates
    live.failed = true
    live.busy = false
    ZenMode.Alert("nameplates stay as they are until the UI reloads. " .. why)
end

---What follows a call of the game's frame runs from an add-on update, outside the visibility tick's guard.
---@param after fun(ran: boolean)
---@return fun(ran: boolean)
local function Guarded(after)
    return function(ran)
        local ok, err = pcall(after, ran)
        if not ok then
            pcall(Fail, "Error: " .. string.sub(tostring(err), 1, 300))
        end
    end
end

---@return string
local function ReadBack()
    if not readBackOpen then
        return ""
    end
    return ", read back as " .. Utils.Describe(
        GetSetting_Bool(SETTING_TYPE_NAMEPLATES, NAMEPLATE_TYPE_ALL_NAMEPLATES),
        GetSetting_Bool(SETTING_TYPE_NAMEPLATES, NAMEPLATE_TYPE_ALL_HEALTHBARS),
        GetSetting_Bool(SETTING_TYPE_NAMEPLATES, NAMEPLATE_TYPE_GROUP_INDICATORS))
end

---A step is made: take the next one, and have the visibility tick hide again a UI the listener showed.
local function AfterStep()
    ZenModeNameplateActions.Follow()
    ZenMode.VisibilityActions.Update()
end

---Have the game read the player's own settings into its record, and keep them.
local function Read()
    local state = ZenMode.state
    local live = state.nameplates
    local screen, scene = SCREENSHOT_MODE_GAMEPAD, GAMEPAD_SCREENSHOT_MODE_SCENE
    live.busy = true
    GameEntry.CallOnNextFrame(scene.FireCallbacks, {
        { scene, STATE_CHANGE, SCENE_HIDDEN, SCENE_SHOWING },
        { scene, STATE_CHANGE, SCENE_SHOWN, SCENE_HIDDEN },
    }, Guarded(function(ran)
        if not screen:IsShowing() then
            -- The showing half starts the countdown after which the game's mode hides its two buttons and the
            -- whole UI with them. The mode is not on: there is nothing to count down to.
            screen.hideKeybindsAtS = nil
        end
        if not ran then
            Fail("The game did not read them for this add-on.")
            return
        end
        local nameplates, healthBars, groupIndicators =
            screen.previousNameplateSetting, screen.previousHealthBarSetting, screen.previousGroupIndicatorSetting
        if type(nameplates) ~= "boolean" or type(healthBars) ~= "boolean" or type(groupIndicators) ~= "boolean" then
            Fail("The game's Screenshot Mode keeps no record of them under the names this add-on knows.")
            return
        end
        state.savedVars.nameplatesHeld = { nameplates = nameplates, healthBars = healthBars, groupIndicators = groupIndicators }
        live.known, live.nameplates, live.healthBars, live.groupIndicators = true, nameplates, healthBars, groupIndicators
        live.busy = false
        ZenMode.Log("nameplates: the player's own are " .. Utils.Describe(nameplates, healthBars, groupIndicators))
        AfterStep()
    end))
end

---Have the game write the three settings.
---@param nameplates boolean
---@param healthBars boolean
---@param groupIndicators boolean
local function Write(nameplates, healthBars, groupIndicators)
    local live = ZenMode.state.nameplates
    local screen, scene = SCREENSHOT_MODE_GAMEPAD, GAMEPAD_SCREENSHOT_MODE_SCENE
    live.busy = true
    screen.previousNameplateSetting = nameplates
    screen.previousHealthBarSetting = healthBars
    screen.previousGroupIndicatorSetting = groupIndicators
    GameEntry.CallOnNextFrame(scene.FireCallbacks, {
        { scene, STATE_CHANGE, SCENE_SHOWN, SCENE_HIDDEN },
    }, Guarded(function(ran)
        if not ran then
            Fail("The game did not set them for this add-on.")
            return
        end
        live.known, live.nameplates, live.healthBars, live.groupIndicators = true, nameplates, healthBars, groupIndicators
        live.busy = false
        ZenMode.Log("nameplates: set to " .. Utils.Describe(nameplates, healthBars, groupIndicators) .. ReadBack())
        AfterStep()
    end))
end

---Bring the nameplates in line with the UI: off, as the settings page says, while this add-on has the UI
---hidden; the player's own otherwise. Called every tick and after every change; one step at a time, each
---step calling this again when the game's frame has made it.
function ZenModeNameplateActions.Follow()
    local state = ZenMode.state
    local live = state.nameplates
    if not live.available or live.failed or live.busy then
        return
    end
    local settings = state.savedVars
    local own = settings.nameplatesHeld
    local hide = state.hiddenByUs and (settings.hideNameplates or settings.hideHealthBars)
    if own == nil and not hide then
        -- They are as the player has them, and his to change.
        return
    end
    if SCREENSHOT_MODE_GAMEPAD:IsShowing() then
        -- The game's own mode is on, and the record holds what it will put back.
        return
    end
    if own == nil then
        Read()
        return
    end

    local nameplates, healthBars, groupIndicators = own.nameplates, own.healthBars, own.groupIndicators
    if hide then
        nameplates, healthBars, groupIndicators = Utils.WhileHidden(own, settings)
    end
    if live.known and live.nameplates == nameplates and live.healthBars == healthBars
        and live.groupIndicators == groupIndicators then
        if not hide then
            -- Back as the player had them: his to change in the game's options again.
            settings.nameplatesHeld = nil
            live.known = false
        end
        return
    end
    Write(nameplates, healthBars, groupIndicators)
end

function ZenModeNameplateActions.Initialize()
    local live = ZenMode.state.nameplates
    local missing = GameEntry.Missing() or MissingScreenshotMode()
    if missing then
        ZenMode.Log("nameplates left alone: " .. missing)
        return
    end
    live.available = true
    readBackOpen = not (IsPrivateFunction("GetSetting_Bool") or IsProtectedFunction("GetSetting_Bool"))
    ZenMode.Log(string.format(
        "nameplates: switched by the game's own code on its frame (to add-ons SetSetting is %s, GetSetting_Bool is %s)",
        IsPrivateFunction("SetSetting") and "closed" or "open", readBackOpen and "open" or "closed"))
end

ZenMode.NameplateActions = ZenModeNameplateActions
