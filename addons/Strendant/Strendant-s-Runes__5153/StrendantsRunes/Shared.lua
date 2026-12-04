-- Strendant's Runes - shared helpers and state for the other files
--
-- Runes sit on rings (one or more) around the character's waist. Every ring has a number
-- of slots; slot 1 is in front (where the character faces, or away from the camera),
-- the others follow clockwise as seen from above. Runes are sprites placed in the game's
-- 3D space and turned to face the camera every frame. Runes on the far side of the ring
-- (away from the camera) fade out, so the ring reads as a "C" around the character.
--
-- The code is split into files (3.20), loaded in this order:
--   Shared.lua    helpers, state, runtime data per rune
--   Game.lua      reading the game (resources, buffs, effect rings, cooldowns, crowd control, Poll)
--   Events.lua    event handlers (hits, own skills, effects) and the per-profile rune lists
--   Draw.lua      3D sprite helpers, heading, sparks, texture levels
--   Compass.lua   compass lights and movement tracking
--   Update.lua    the frame: places and colours every rune
--   StrendantsRunes.lua  profiles, slash commands, start-up
-- Values the files share live in R.I (private: not part of the public API in API.lua).
--
-- /runes            open the setup window
-- /runes debug      print camera / position / heading data (for testing jumps etc.)
-- /runes reset      reset this character's settings

local R = StrendantsRunes
R.name = "StrendantsRunes"
local I = {}
R.I = I

I.IN_SPEED, I.OUT_SPEED, I.FAST_OUT = 1 / 0.35, 1 / 0.20, 1 / 0.10
I.SPARKS_PER_RUNE = 12
I.atan2 = math.atan2 or math.atan
I.TWO_PI = 2 * math.pi

local function Say(t) d("|cffcc66[Strendant's Runes]|r " .. tostring(t)) end
local function Clamp(v, lo, hi) if v < lo then return lo elseif v > hi then return hi end return v end
local function Lower(s) return zo_strlower and zo_strlower(s or "") or string.lower(s or "") end
local function Approach(cur, target, dt, up, down)
    if cur < target then return math.min(target, cur + up * dt) end
    return math.max(target, cur - down * dt)
end
R.Say, R.Clamp, R.Lower = Say, Clamp, Lower
I.Say, I.Clamp, I.Lower, I.Approach = Say, Clamp, Lower, Approach

---------------------------------------------------------------------------
-- State
---------------------------------------------------------------------------

local st = {
    combat = false,
    power = { stamina = 1, magicka = 1, health = 1 },
    ult = false,
    potion = false,
    buffs = {},             -- player buffs, flattened: lowercase name, ability id, ...
    tbuffs = {},            -- buffs of a hostile target under the reticle
    hidden = false,         -- sneaking
    mounted = false,
    ults = { active = {}, front = {}, back = {}, companion = {} },
    zoneAt = 0,             -- ms: entered the zone (food check)
    dodgeUntil = 0,
    jumpOffset = 0,         -- metres
    blocking = false,       -- 3.20: holding block (or Shield Wall)
    blockRes = "stamina",   -- the resource blocking costs now: "stamina" or "magicka"
    shieldWall = false,
}
R.st = st
I.st = st

-- runtime data per rune (keyed by the saved rune table)
local rtab = setmetatable({}, { __mode = "k" })
local function RT(rune)
    local t = rtab[rune]
    if not t then
        t = { alpha = 0, lit = false, blink = false, alertUntil = 0, dot = {}, vis = 0 }
        rtab[rune] = t
    end
    return t
end
R.RT = RT
I.RT = RT
-- a new profile: forget all runtime data
function I.ResetRT() rtab = setmetatable({}, { __mode = "k" }) end

local function EachRune(fn)
    local P = R.P
    if not P then return end
    for ri, ring in ipairs(P.rings) do
        for si = 1, ring.count do
            local rune = ring.slots[si]
            if rune then fn(rune, ring, ri, si) end
        end
    end
end
I.EachRune = EachRune

-- bumped when the runes on the rings may have changed (settings, profile, effect rings):
-- the drawing code keeps per-ring slot lists until this changes
I.slotGen = 0
function I.SlotsChanged() I.slotGen = I.slotGen + 1 end
