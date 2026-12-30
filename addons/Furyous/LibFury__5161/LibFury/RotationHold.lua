-- The rotation bar: holding back a key. Three switches, all off at first: until your light attack is out, a ground
-- skill you just placed, and a skill that is not due. The game's press is stopped before it does anything.

local Rot = LibFury.Roles.Rotation
local Track = Rot.Track
local Hold = {}
Rot.Hold = Hold

local TWICE_MS = 800            -- two presses this close cast the skill anyway
local GROUND_MS = 1500          -- the same ground skill is not placed again this soon
local ANYWAY = { light = true, due = true }

local users = {}                -- toolset -> { Options, onHeld }: Options gives { setup, state, light, ground, due } or nil
local lastKey, lastAt = nil, 0

-- Why this skill waits now: "ground", "light", "due" or nil.
function Hold.Why(o, state, skill, now)
    if state.immune or not state.combat then return nil end
    local cast = Track.CastAt(skill.key)
    if o.ground and skill.ground and cast and now - cast < GROUND_MS then return "ground" end
    if skill.ult or Rot.ALWAYS[skill.job] or skill.free then return nil end
    if o.light and state.share and not Track.LightDone() then return "light" end
    if o.due and Rot.NotDue(o.setup, state, skill, now) then return "due" end
    return nil
end

-- The skill on a key of the bar you are on.
local function SkillAt(setup, slot, bar)
    for _, skill in ipairs(setup.skills) do   -- lean-ok: at most twelve skills
        if skill.where[bar] == slot then return skill end
    end
end

-- The game calls one function for every key of the action bar and does not say which: the call's own trail does.
local function PressedSlot() return tonumber(string.match(debug.traceback(), "ACTION_BUTTON_(%d)")) end

-- The switches of the toolset whose bar is on the screen.
local function OptionsNow()
    for _, user in pairs(users) do
        local o = user.Options()
        if o then return o, user.onHeld end
    end
end

-- True = the press is dropped.
local function OnPress()
    local o, onHeld = OptionsNow()
    if not o then return false end
    local slot = PressedSlot()
    local skill = slot and SkillAt(o.setup, slot, GetActiveHotbarCategory())
    if not skill then return false end
    local now = GetFrameTimeMilliseconds()
    local why = Hold.Why(o, o.state, skill, now)
    local twice = lastKey == skill.key and now - lastAt < TWICE_MS
    lastKey, lastAt = skill.key, now
    if not why or (twice and ANYWAY[why]) then return false end
    onHeld(skill, why)
    return true
end

local hooked = false
-- fn() gives the switches, nil while nothing is held; no fn = this toolset holds nothing. held(skill, why) is told of
-- a press that was dropped. The game's function is hooked the first time a switch is on.
function Hold.Use(owner, fn, held)
    users[owner] = fn and { Options = fn, onHeld = held } or nil
    if hooked or not fn then return end
    hooked = true
    ZO_PreHook("ZO_ActionBar_CanUseActionSlots", OnPress)
end
