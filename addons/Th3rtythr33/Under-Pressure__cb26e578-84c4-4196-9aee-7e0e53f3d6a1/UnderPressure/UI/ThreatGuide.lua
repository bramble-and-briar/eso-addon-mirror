-- =============================================================================
-- Under Pressure -- UI/ThreatGuide.lua
-- =============================================================================
-- "What is this?" for the Threat Meter (0.6.0, Matt's request): a button at
-- the top of Settings > Threat Meter that draws an example of every threat
-- level on screen, least threat on the left and most on the right, with a
-- sentence under each saying what it means ("You could die within 2 seconds.").
--
-- The six examples are static art in UI/ThreatGuide.xml. This file only:
--   * picks the texture(s) for each column once, at Init;
--   * writes the captions each time the panel opens, from the player's OWN
--     threshold sliders (Settings > TTD thresholds), so the numbers shown are
--     the ones the meter is really using for them;
--   * shows the panel for DURATION_MS, or until the button is pressed again,
--     or until the player leaves the menus.
--
-- Like the previews, it draws while the settings menu is open: the button
-- lives there, so that is the only moment it can be useful. Unlike them it is
-- a large panel, so it closes itself when the HUD comes back rather than
-- sitting over the game world for the rest of its timer.
--
-- No events, no update loop: one zo_callLater per press.
-- =============================================================================

UP = UP or {}
UP.ThreatGuide = UP.ThreatGuide or {}

local TEXTURE_PATH = "UnderPressure/UI/Textures/"
local DURATION_MS = 20000

-- Left to right, least threat first. tiles = how many 80 px tiles the column
-- stacks; base = the single-tile art for the non-red levels.
local LEVELS = {
    { state = "green_square",  tiles = 1, base = "green_square.dds"  },
    { state = "yellow_empty",  tiles = 1, base = "yellow_empty.dds"  },
    { state = "yellow_filled", tiles = 1, base = "yellow_filled.dds" },
    { state = "red_one",       tiles = 1 },
    { state = "red_two",       tiles = 2 },
    { state = "red_three",     tiles = 3 },
}
local RED_TEXTURE = "red_one.dds"

local root, title, subtitle, footer
local captions = {}     -- [1..6] caption labels
local untilMs = 0

-- The value the engine is using: the player's saved override if there is one,
-- else the default. Same rule as Settings.lua's tunGet and the engine's
-- getTunables.
local function tunable(key)
    local saved = UP.sv and UP.sv.tunables and UP.sv.tunables[key]
    if type(saved) == "number" then return saved end
    local d = UP.Defaults and UP.Defaults[key]
    return (type(d) == "number") and d or 0
end

-- "4 seconds", "0.5 seconds", "1 second". One decimal at most, and a whole
-- number loses its ".0". %.1f rather than %d: Lua 5.1's %d truncates.
local function seconds(v)
    local s = ("%.1f"):format(v)
    s = s:gsub("%.0$", "")
    return s .. ((s == "1") and " second" or " seconds")
end

-- The six sentences, left to right. Pure, so the harness can check them.
function UP.ThreatGuide.Captions()
    return {
        ("Calm. Nothing has hit you for %s."):format(seconds(tunable("recent_pressure_window_s"))),
        "Recently hit, but not in danger.",
        ("You could die within %s."):format(seconds(tunable("yellow_filled_ttd"))),
        ("You could die within %s."):format(seconds(tunable("red_one_ttd"))),
        ("You could die within %s."):format(seconds(tunable("red_two_ttd"))),
        ("You could die within %s."):format(seconds(tunable("red_three_ttd"))),
    }
end

function UP.ThreatGuide.TitleText()    return "Threat Meter" end
function UP.ThreatGuide.SubtitleText() return "Least threat on the left, most on the right." end
function UP.ThreatGuide.FooterText()   return "The number inside the shape is how many enemies are attacking you." end

function UP.ThreatGuide.IsShowing()
    return root ~= nil and untilMs > 0
end

function UP.ThreatGuide.DurationMs()
    return DURATION_MS
end

function UP.ThreatGuide.Hide()
    untilMs = 0
    if root then root:SetHidden(true) end
end

-- Opens the panel (or restarts its timer if it is already open). Returns false
-- if the control never initialised.
function UP.ThreatGuide.Show()
    if not root then return false end

    local text = UP.ThreatGuide.Captions()
    for i, label in ipairs(captions) do
        if label and label.SetText then label:SetText(text[i] or "") end
    end

    untilMs = GetGameTimeMilliseconds() + DURATION_MS
    root:SetHidden(false)

    -- zo_callLater cannot be cancelled, so a stale callback has to be harmless:
    -- it only closes the panel if the deadline it sees has really passed. A
    -- second press (close, then open again) moves the deadline, and the first
    -- callback then leaves the new panel alone.
    zo_callLater(function()
        if untilMs > 0 and GetGameTimeMilliseconds() >= untilMs then
            UP.ThreatGuide.Hide()
        end
    end, DURATION_MS + 50)
    return true
end

-- The button: press to open, press again to close.
function UP.ThreatGuide.Toggle()
    if UP.ThreatGuide.IsShowing() then
        UP.ThreatGuide.Hide()
        return false
    end
    return UP.ThreatGuide.Show()
end

-- Called by UI/Indicator.lua whenever "is the HUD up" changes. The panel
-- belongs to the menu it was opened from.
function UP.ThreatGuide.OnHudChanged(hudShown)
    if hudShown and UP.ThreatGuide.IsShowing() then UP.ThreatGuide.Hide() end
end

-- Returns true on success. Not fatal if it fails: the button then does nothing.
function UP.ThreatGuide.Init()
    root = UP_ThreatGuideRoot
    if not root then
        UP.Note("Threat guide control missing; the 'What is this?' button will do nothing.")
        return false
    end

    title    = root:GetNamedChild("Title")
    subtitle = root:GetNamedChild("Subtitle")
    footer   = root:GetNamedChild("Footer")
    if title    then title:SetText(UP.ThreatGuide.TitleText()) end
    if subtitle then subtitle:SetText(UP.ThreatGuide.SubtitleText()) end
    if footer   then footer:SetText(UP.ThreatGuide.FooterText()) end

    for i, level in ipairs(LEVELS) do
        local col = root:GetNamedChild("Col" .. i)
        if col then
            for n = 1, 3 do
                local tile = col:GetNamedChild("Tile" .. n)
                if tile then
                    if n <= level.tiles then
                        tile:SetTexture(TEXTURE_PATH .. (level.base or RED_TEXTURE))
                        tile:SetHidden(false)
                    else
                        tile:SetHidden(true)
                    end
                end
            end
            captions[i] = col:GetNamedChild("Caption")
        end
    end

    root:SetHidden(true)
    untilMs = 0
    return true
end
