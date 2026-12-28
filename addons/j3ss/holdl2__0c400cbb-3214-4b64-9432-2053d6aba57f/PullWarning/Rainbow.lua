-- Recolours the game's own enemy AOEs: always, or only while a pull is happening.
-- The game has one colour for every enemy AOE, so it is borrowed and always given back.
local PW = PullWarning
local UPDATE = PW.name .. "Rainbow"
local STEP_MS = 100

-- setting id, console variable name, used if SetSetting is closed to add-ons
local SETTINGS = {
    color      = { COMBAT_SETTING_MONSTER_TELLS_ENEMY_COLOR,        "MonsterTellsEnemyColor" },
    brightness = { COMBAT_SETTING_MONSTER_TELLS_ENEMY_BRIGHTNESS,   "MonsterTellsEnemyBrightness" },
    custom     = { COMBAT_SETTING_MONSTER_TELLS_COLOR_SWAP_ENABLED, "MonsterTellsColorSwapEnabled" },
}

local running, untilMs, phase = false, 0, 0
local Step, Start, Stop

-- Asking for a private function by name raises an error on console, so check first.
local function Read(key)
    if IsPrivateFunction("GetSetting") then return GetCVar(SETTINGS[key][2]) end
    return GetSetting(SETTING_TYPE_COMBAT, SETTINGS[key][1])
end

local function Write(key, value)
    if IsPrivateFunction("SetSetting") then
        SetCVar(SETTINGS[key][2], value)
    else
        SetSetting(SETTING_TYPE_COMBAT, SETTINGS[key][1], value, SETTINGS_SET_OPTION_DO_NOT_SAVE_TO_PERSISTED_DATA)
    end
end

local function Hue(h)
    local function channel(shift)
        local d = math.abs((h + shift) % 1 * 6 - 3) - 1
        return zo_clamp(d, 0, 1)
    end
    return channel(0), channel(2 / 3), channel(1 / 3)
end

-- "Red rainbow": every other beat returns to red, so it never looks like a plain colour.
local function ColorAt(p)
    local r, g, b = Hue(p)
    if PW.sv.aoeRed then
        local keep = 0.5 - 0.5 * math.cos(p * 6 * math.pi)     -- 0 = red, 1 = rainbow
        r, g, b = 1 + (r - 1) * keep, g * keep, b * keep
    end
    -- Starting with "fe" instead of "ff" marks the colour as ours if the game closes suddenly.
    return string.format("fe%02x%02x%02x", math.floor(r * 255 + 0.5), math.floor(g * 255 + 0.5), math.floor(b * 255 + 0.5))
end

local function Restore()
    local saved = PW.sv.aoeSaved
    if saved.color == "" then return end
    Write("color", saved.color)
    Write("brightness", saved.brightness)
    Write("custom", saved.custom)
end

function Stop()
    EVENT_MANAGER:UnregisterForUpdate(UPDATE)
    if not running then return end
    running = false
    Restore()
end

local function Wanted()
    local mode = PW.sv.aoeMode
    return mode == "always" and PW.InPvP() or mode ~= "off" and GetFrameTimeMilliseconds() < untilMs
end

function Step()
    if not Wanted() then return Stop() end
    phase = (phase + STEP_MS / 1000 / PW.sv.aoeSeconds) % 1
    Write("color", ColorAt(phase))
end

function Start()
    if running or not Wanted() then return end
    local color, saved = Read("color"), PW.sv.aoeSaved
    -- "fe" at the front is our mark: the player's own colours always start with "ff".
    if color and color:sub(1, 2):lower() ~= "fe" then
        saved.color, saved.brightness, saved.custom = color, tostring(Read("brightness")), tostring(Read("custom"))
    end
    if saved.color == "" then return end
    running, phase = true, 0
    Write("custom", "1")
    Write("brightness", "50")
    Step()
    if running then EVENT_MANAGER:RegisterForUpdate(UPDATE, STEP_MS, Step) end
end

local function Guard(fn)
    return function(...)
        local ok, err = pcall(fn, ...)
        if not ok then
            EVENT_MANAGER:UnregisterForUpdate(UPDATE)
            PW.sv.aoeMode = "off"
            PW.Print("Rainbow AOE turned off: " .. tostring(err))
        end
    end
end
Step, Start, Stop = Guard(Step), Guard(Start), Guard(Stop)

function PW.RainbowPull(ms)
    untilMs = math.max(untilMs, GetFrameTimeMilliseconds() + ms)
    Start()
end

function PW.RefreshRainbow()
    if Wanted() then Start() else Stop() end
end

function PW.InitRainbow()
    local function Arrived()
        -- Left over from a game that closed mid-pull.
        if not running and PW.sv.aoeSaved.color ~= "" then
            local color = Read("color")
            if color and color:sub(1, 2):lower() == "fe" then Restore() end
        end
        PW.RefreshRainbow()
    end
    EVENT_MANAGER:RegisterForEvent(UPDATE, EVENT_PLAYER_ACTIVATED, Guard(Arrived))
    EVENT_MANAGER:RegisterForEvent(UPDATE, EVENT_PLAYER_DEACTIVATED, function() Stop() end)
end
