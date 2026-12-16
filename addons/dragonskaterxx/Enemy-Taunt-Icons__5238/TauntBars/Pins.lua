--[[
  Which of the game's eight target markers are in use? No function tells, but every marked enemy has a
  pin on the compass, and Compass.xml reports when one comes or goes. So the addon never takes a marker
  that somebody else has put on an enemy, and notices when one of its own is gone.

  A hidden compass (a boss health bar, the map, a menu) tells nothing: what it says then is ignored.
]]
local TB = TauntBars
local P = {}
TB.Pins = P

P.ICONS = { "Blue_Square", "Gold_Star", "Green_Circle", "Orange_Triangle", "Pink_Moons", "Purple_Oblivion", "Red_Weapons", "White_Skull" }
P.TYPES = {
    MAP_PIN_TYPE_TARGET_MARKER_TYPE_ONE, MAP_PIN_TYPE_TARGET_MARKER_TYPE_TWO, MAP_PIN_TYPE_TARGET_MARKER_TYPE_THREE,
    MAP_PIN_TYPE_TARGET_MARKER_TYPE_FOUR, MAP_PIN_TYPE_TARGET_MARKER_TYPE_FIVE, MAP_PIN_TYPE_TARGET_MARKER_TYPE_SIX,
    MAP_PIN_TYPE_TARGET_MARKER_TYPE_SEVEN, MAP_PIN_TYPE_TARGET_MARKER_TYPE_EIGHT,
}
function P.IconFile(m) return "EsoUI/Art/Compass/Target_" .. P.ICONS[m] .. ".dds" end

local pins = {}         -- [marker] = its control on the compass
local since = {}        -- [marker] = when it came up
local works = false     -- the compass has told of a marker, and was never found wrong
local visibleSince      -- nil: hidden

local function SettingOn() return GetSetting_Bool(SETTING_TYPE_UI, UI_SETTING_COMPASS_TARGET_MARKERS) end

function P.Forget() pins, since, visibleSince = {}, {}, nil end -- loading screen: the game makes new ones afterwards
function P.InUse(m) return pins[m] ~= nil end
function P.Since(m) return pins[m] and since[m] or -99 end

-- called from Compass.xml
function P.Added(m, control)
    local now = TB.Now()
    local old = not visibleSince or now - visibleSince < 0.5 -- the compass just came back, the marker was there before
    pins[m], since[m] = control, old and -99 or now
    works = true
    TB.Fact("pins seen on the compass")
    -- Compass animations can start while the add-on is still loading.
    -- Remember the pin immediately, but defer marker logic until initialization.
    if TB.ready and TB.Markers then TB.Markers.PinAdded(m, now, old) end
end
function P.Removed(m, control)
    if pins[m] ~= control then return end
    pins[m] = nil
    if TB.ready and TB.Taunts and not ZO_CompassContainer:IsHidden() and SettingOn() then
        TB.Taunts.MarkerGone(m)
    end
end

-- ten times a second: a marker that should be there but has no pin is gone, or the game never placed it
function P.Tick(now)
    if ZO_CompassContainer:IsHidden() or not SettingOn() then visibleSince = nil return end
    visibleSince = visibleSince or now
    if not works or now - visibleSince < 1.5 then return end
    for m = 1, 8 do
        local u = TB.Taunts.byMarker[m]
        if u and not pins[m] and now - (u.linkedAt or 0) > 1.5 then TB.Taunts.MarkerGone(m) end
    end
end

-- the enemy under the crosshair carries marker m, so there must be a pin. If not, for a while: define the
-- pins once more, should Compass.xml have no effect (the same numbers as there)
local missing, redefined
function P.Check(m, now)
    if pins[m] or not visibleSince or now - visibleSince < 1.5 then missing = nil return end
    if not missing or missing.marker ~= m or now - missing.last > 0.5 then missing = { marker = m, first = now } end
    missing.last = now
    if now - missing.first < 1 then return end
    works = false
    if redefined or now - missing.first < 2.5 then return end
    redefined = true
    for i = 1, 8 do
        ZO_CompassContainer:SetPinInfo(P.TYPES[i], 32, P.IconFile(i), "", "", "", "", true, true, 200, 1.25, 0.5, 0, 200, 1, 0.75, 0, 85,
            "", "TauntBarsPin" .. i, "", DL_OVERLAY, 129)
    end
    TB.Fact("pins redefined")
end

function P.EnsureSetting()
    if not TB.sv.compassSetting or not TB.sv.enabled or SettingOn() then return end
    SetSetting(SETTING_TYPE_UI, UI_SETTING_COMPASS_TARGET_MARKERS, "1")
    TB.Print("turned on the game setting that shows target markers on the compass. The addon sees there which ones are in use.")
end
