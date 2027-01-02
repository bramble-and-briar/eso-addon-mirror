-- The rotation bar as a box of the HUD: what is cast next goes from your setup to the picture. One of the boxes every
-- role has; the order, the reading of the game and the drawing are in the other Rotation files.

local L = LibFury
local Hud, Rot = L.Roles.Pieces, L.Roles.Rotation
local Track, Hold = Rot.Track, Rot.Hold

local FRAME_MS = 15             -- the bar slides with every frame or so
local PLAN_MS, PLAN_BIG_MS = 200, 400   -- between two plans of what comes next; the longer one in a big group
local BIG_GROUP = 12
local TICK_LEAD_MS = 150        -- the sound comes this long before the skill
local GCD_MS = 1000
local CHANNEL_END_MS = 200      -- a channel really ends this long after the time in its text
local HELD_MS = 900             -- how long the word stays that says why a key was held

local function Say(id, ...) return string.format(GetString(id), ...) end

-- The name of an action's key: a skill's, and the one that swaps bars.
local function KeyName(action, gamepad)
    local key, mod1, mod2, mod3, mod4 = GetHighestPriorityActionBindingInfoFromName(action, gamepad)
    if key == KEY_INVALID then return nil end
    return ZO_Keybindings_GetBindingStringFromKeys(key, mod1, mod2, mod3, mod4)
end
function Rot.KeyOf(skill, bar)
    local slot = skill.where[bar]
    if not slot then return nil end
    local gamepad = IsInGamepadPreferredMode()
    return KeyName((gamepad and "GAMEPAD_" or "") .. "ACTION_BUTTON_" .. slot, gamepad)
end
local EXTRA_KEYS = { synergy = "USE_SYNERGY", potion = "ACTION_BUTTON_9" }
local function ExtraKey(what)
    local gamepad = IsInGamepadPreferredMode()
    return KeyName((gamepad and "GAMEPAD_" or "") .. EXTRA_KEYS[what], gamepad)
end
Rot.ExtraKey = ExtraKey
function Rot.SwapKey() return KeyName("SPECIAL_MOVE_WEAPON_SWAP", IsInGamepadPreferredMode()) end

-- A choice that the werewolf bar can have for itself: Own(sv, saved, "rotHeal").
local function Own(sv, saved, field)
    local own = saved.own and saved.own[field]
    if own ~= nil then return own end
    return sv[field]
end
Rot.Own = Own

-- Your choices, as the order wants them.
local function OptionsOf(sv, saved)
    local execute, ult, charges, heal = Own(sv, saved, "rotExecute"), Own(sv, saved, "rotUlt"), Own(sv, saved, "rotCharges"),
        Own(sv, saved, "rotHeal")
    return {
        first = sv.rotFirst ~= "time" and sv.rotFirst or nil,
        executeShare = execute > 0 and execute / 100 or nil,
        ultAt = ult == "ready" and 0 or tonumber(ult) or "off",
        groupMs = (sv.rotGroup or 0) * 1000,
        chargesAt = charges > 0 and charges or nil,
        healAt = heal > 0 and heal / 100 or nil,
        beforePull = sv.rotBefore,
    }
end

-- Your setup is kept for every character, for this one, or for what is on your bars now.
local MOST_BUILDS = 40
local function BuildKey()
    local ids = {}
    L.Loadout.EachSkill(function(id) ids[#ids + 1] = id end)
    return table.concat(ids, ",")
end
local function KeptOf(A)
    local sv = A.SV()
    local kept = sv.rotSetups
    local key = (sv.rotScope == "char" and GetCurrentCharacterId()) or (sv.rotScope == "build" and BuildKey()) or "all"
    if kept.by[key] then
        kept.last = key
        return kept.by[key]
    end
    -- a new one starts as a copy of the one you used last
    local from = kept.last and kept.by[kept.last]
    kept.by[key] = from and ZO_DeepTableCopy(from) or Rot.NewSaved()
    kept.last = key
    kept.order[#kept.order + 1] = key
    if #kept.order > MOST_BUILDS then kept.by[table.remove(kept.order, 1)] = nil end
    return kept.by[key]
end

-- wolf = the part for the werewolf bar
function Rot.SavedOf(A, wolf)
    local saved = KeptOf(A)
    if not wolf then return saved end
    saved.wolf = saved.wolf or Rot.Wolf.NewSaved()
    return saved.wolf
end

-- One driver for each toolset: its setup, its plan, and what was drawn last.
local function NewDriver(A)
    local D = { planAt = 0, slips = 0, step = 1, tickedFor = 0, extras = {}, made = {} }

    -- Your skills with their jobs, made again after a change of the bars or of a setting.
    -- wolf = for the werewolf bar; left out = for the bar you are on.
    function D.Setup(wolf)
        if wolf == nil then
            wolf = Track.IsWolf()
            if D.preview then wolf = D.preview.wolf end
        end
        local skills, kept = wolf and Rot.Wolf.Skills() or Track.Skills(), D.made[wolf]
        if kept and skills == kept.skills then return kept.setup, kept.saved end
        local saved = Rot.SavedOf(A, wolf)
        local known = #saved.order > 0
        local fresh = Rot.Learn(saved, skills, Track.Facts)
        if known and #fresh > 0 then Rot.TellNew(A, saved, fresh) end
        local setup = Rot.Setup(saved, skills, OptionsOf(A.SV(), saved))
        D.made[wolf], D.drawn = { skills = skills, saved = saved, setup = setup }, nil
        return setup, saved
    end
    function D.Changed() D.made, D.drawn, D.planAt = {}, nil, 0 end

    -- The real fight, or the preview.
    function D.Source(now)
        local setup, saved = D.Setup()
        D.setup = setup
        if D.preview then return D.preview, D.preview:Read(setup, now), D.preview.casts end
        return Track, Track.Read(setup, saved, now), Track.casts
    end

    function D.OnCast(mark)
        D.step, mark.step, D.slips = Rot.OpenerAfter(D.Setup().opener, D.step, D.slips, mark.skill.key)
        Track.SetOpener(D.step)
        D.planAt = 0
    end
    function D.OnFightEnd() D.step, D.slips, D.planAt = 1, 0, 0 end
    return D
end

local FIRST_WORDS = { heal = SI_LIBFURY_ROT_SAY_HEAL, refill = SI_LIBFURY_ROT_SAY_REFILL, toggle = SI_LIBFURY_ROT_SAY_TOGGLE }

-- The resource you have least of, by the game's own name.
local function LowName(state)
    return GetString((state.magicka or 1) < (state.stamina or 1) and SI_ATTRIBUTES2 or SI_ATTRIBUTES3)
end

-- What stands above the bar.
local function WordFor(D, state, first, now)
    if D.heldText and now < D.heldUntil then return D.heldText end
    if state.immune then return "" end
    local extra = D.extras[1]
    if extra and extra.before == 1 and extra.at <= now then
        return Say(SI_LIBFURY_ROT_SAY, extra.key or "-", extra.name)
    end
    if not first then
        return GetString(state.combat and SI_LIBFURY_ROT_SAY_NONE or SI_LIBFURY_ROT_SAY_WAITING)
    end
    if first.skill.heavy then return Say(SI_LIBFURY_ROT_SAY_SHORT, LowName(state)) end
    local key = Rot.KeyOf(first.skill, first.bar) or "-"
    local words = FIRST_WORDS[first.why]
    if words then return Say(words, key, first.skill.name) end
    return Say(first.swap and SI_LIBFURY_ROT_SAY_SWAP or SI_LIBFURY_ROT_SAY, key, first.skill.name)
end

-- A text that is new when the picture of what comes next is.
local parts = {}
local function Signature(list, extras)
    local n = 0
    for _, cast in ipairs(list) do
        parts[n + 1], parts[n + 2], parts[n + 3] = cast.skill.key, cast.bar, cast.at - list[1].at
        parts[n + 4], parts[n + 5] = cast.step or 0, cast.swap and 1 or 0
        n = n + 5
    end
    for _, extra in ipairs(extras) do
        parts[n + 1], parts[n + 2], parts[n + 3] = extra.before, extra.icon, extra.key or ""
        n = n + 3
    end
    return table.concat(parts, ",", 1, n)
end

local function PlanMs() return GetGroupSize() >= BIG_GROUP and PLAN_BIG_MS or PLAN_MS end

-- The synergy and the potion get their place among the coming casts: before the first one that is not earlier.
-- They cost no time. One that is ready only after the last cast is left out. The potion is placed by its own wait:
-- it comes before the next skill also when the wait after the last one ends a hair later than that skill is due.
local function Extras(source, look, list, now)
    local all = source == Track and Track.Extras(now, look) or source:Extras(now, look)
    local shown = {}
    for _, extra in ipairs(all) do
        local before, due = 1, extra.due or extra.at
        while list[before] and list[before].at < due do before = before + 1 end
        extra.before, extra.key = before, ExtraKey(extra.what)
        if list[before] or extra.at <= now then shown[#shown + 1] = extra end
    end
    return shown
end

-- Plans again when it is time, you swapped bars or the synergy you are offered changed, and draws what became different.
local function Plan(D, bar, look, source, state, now)
    if now - D.planAt < PlanMs() and state.bar == D.bar and D.offers == Track.offers then return end
    D.planAt, D.bar, D.offers = now, state.bar, Track.offers
    local at = source.ReadyAt == Track.ReadyAt and Track.ReadyAt(now) or source:ReadyAt(now)
    D.list = Rot.Ahead(D.setup, state, at, at + look.future * 1000)
    D.extras = Extras(source, look, D.list, now)
    local sign = Signature(D.list, D.extras)
    if sign ~= D.drawn then
        D.drawn = sign
        bar.Future(D.list, look, D.extras)
    else
        bar.When(D.extras)
    end
    bar.Word(look.words and WordFor(D, state, D.list[1], now) or "")
end

-- A light attack's fate is known a moment after its skill, so the past is drawn again then.
local function PastSign(casts)
    local newest = casts[1]
    if not newest then return "" end
    local open = 0
    for _, cast in ipairs(casts) do
        if not cast.light then open = open + 1 end
    end
    return newest.at .. ":" .. #casts .. ":" .. open
end

local function Tick(D, sv, ready, now)
    if sv.rotSound == Hud.NO_SOUND or ready == D.tickedFor or now < ready - TICK_LEAD_MS or ready <= now then
        return
    end
    D.tickedFor = ready
    Hud.Play(sv.rotSound)
end

-- How long before the wait ends the skill stands at the line: the game keeps a press that comes a little early and
-- casts it the moment it can. Not after a channel or a cast time, which ends a little later than its text says.
local function EarlyMs(casts, look)
    local newest = casts[1]
    return newest and newest.skill.busyMs <= GCD_MS and look.early or 0
end

-- From when on a swap cuts nothing off: at any time after a normal skill, after the end of a channel or a cast time.
local function SwapAt(casts)
    local newest = casts[1]
    if not newest or not (newest.skill.channeled or newest.skill.busyMs > GCD_MS) then return 0 end
    return newest.at + newest.skill.busyMs + CHANNEL_END_MS
end

local function Draw(D, bar, A, now)
    local sv = A.SV()
    local source, state, casts = D.Source(now)
    local own = D.preview ~= nil
    local look = D.look
    Plan(D, bar, look, source, state, now)
    local past = PastSign(casts)
    if past ~= D.pastDrawn then
        D.pastDrawn = past
        bar.Past(casts, now, look)
    end
    local ready = own and source:ReadyAt(now) or Track.ReadyAt(now)
    local lost = own and source:Lost(now) or Track.Lost(now)
    local early = EarlyMs(casts, look)
    local first = D.list and D.list[1]
    if first and first.skill.heavy then lost = 0 end      -- a heavy attack takes its time: none of it is lost
    bar.Slide(now, math.max(ready, first and first.at or 0) - early, SwapAt(casts))
    bar.Count(ready - early - now, lost, look)
    bar.Immune(state.immune == true and sv.rotImmune)
    if state.combat and not own then Tick(D, sv, ready - early, now) end
end

-- 200 ms was the first value: with it you light attack too early, and the game drops that one. Set back once.
local OLD_EARLY, EARLY = 200, 50
local function MoveEarly(sv)
    if sv.rotEarlyMoved then return end
    sv.rotEarlyMoved = true
    if sv.rotEarly == OLD_EARLY then sv.rotEarly = EARLY end
end

local function LookOf(sv)
    return { past = sv.rotPast, future = sv.rotFuture, countdown = sv.rotCountdown, lightMarks = sv.rotLight, bashMarks = sv.rotBash,
        words = sv.rotWords, flashSwap = sv.rotSwap, synergy = sv.rotSynergy, potion = sv.rotPotion,
        early = sv.rotEarly }
end

local function InPvp() return IsPlayerInAvAWorld() or IsActiveWorldBattleground() end

local rotBox = {
    key = "rot", title = SI_LIBFURY_ROT_TITLE, tip = SI_LIBFURY_ROT_TIP,
    openName = SI_LIBFURY_ROT_WINDOW, openTip = SI_LIBFURY_ROT_OPEN_TIP, first = { -210, 190 }, group = 1, low = 50, high = 200,
    defaults = { rotPast = 3, rotFuture = 5, rotCountdown = true, rotLight = true, rotBash = false, rotWords = true, rotSwap = true,
        rotSynergy = false, rotPotion = false, rotImmune = true, rotSound = Hud.NO_SOUND, rotEarly = EARLY, rotFirst = "time",
        rotGroup = 3,
        rotExecute = 0, rotUlt = "ready", rotCharges = 0, rotHeal = 40, rotBefore = false,
        rotPvp = false, rotScope = "all", rotHoldLight = false, rotHoldGround = false, rotHoldDue = false,
        rotSetups = { by = {}, order = {} } },
}

-- The toolsets that have the bar on, in the role you play.
local running = {}
local function RunFor(A, on)
    running[A.about.key] = on or nil
    Track.Run(next(running) ~= nil)
end

local HELD_WORDS = { light = SI_LIBFURY_ROT_HELD_LIGHT, ground = SI_LIBFURY_ROT_HELD_GROUND, due = SI_LIBFURY_ROT_HELD_DUE }

-- Keys are held only while the bar is on the screen, in a fight, and never against players.
local function UseHold(A, D)
    local key = "rot"
    Hold.Use(A.about.key, function()
        local sv = A.SV()
        if D.preview or not A.BoxShows(key) or InPvp() then return nil end
        return { setup = D.Setup(), state = Track.state, light = sv.rotHoldLight, ground = sv.rotHoldGround, due = sv.rotHoldDue }
    end, function(skill, why)
        D.heldText, D.heldUntil, D.planAt = Say(HELD_WORDS[why], skill.name), GetFrameTimeMilliseconds() + HELD_MS, 0
    end)
end

function rotBox.Open(A) Rot.Show(A) end

function rotBox.Make(A, piece, o)
    local key, name = piece.key, A.name .. "_Hud_rot"
    local D = NewDriver(A)
    local b, bar, Edges
    A.Rotation = D
    local function Shows()
        local away = Track.Away() and not A.SV().moving
        return D.preview ~= nil or (A.BoxShows(key) and not away and not (A.SV().rotPvp and InPvp()))
    end
    A.LiveBox(key, FRAME_MS, function()
        b = A.MakeBox(name, key)
        bar = Rot.NewBar(A.Theme, b, name, Rot.KeyOf, Rot.SwapKey)
        Edges = Rot.Edges(A, name, b.box, function() return Rot.SECOND * A.PlaceOf(key).Size() / 100 end)
        return b
    end, function()
        local shows = Shows()
        b.Show(shows)
        Edges(shows and A.SV().moving == true)
        if shows then Draw(D, bar, A, GetFrameTimeMilliseconds()) end
    end, function(on)
        local sv = A.SV()
        on = on and b ~= nil and A.RoleOk(key .. o.only)
        if on then MoveEarly(sv) end
        D.look, D.pastDrawn = LookOf(sv), nil
        D.Changed()
        RunFor(A, on)
        if on then
            bar.Size(sv.rotPast, sv.rotFuture)
            Track.OnCast(A.about.key, D.OnCast, D.OnFightEnd)
        else
            Track.OnCast(A.about.key, nil)
            D.preview = nil
        end
        if on and (sv.rotHoldLight or sv.rotHoldGround or sv.rotHoldDue) then
            UseHold(A, D)
        else
            Hold.Use(A.about.key, nil)
        end
    end)

    -- The skill the bar asks for at this moment, for a kept fight. nil while the bar is not on the screen.
    function D.Asked()
        local first = D.preview == nil and Shows() and D.list and D.list[1]
        return first and first.skill.name or nil
    end

    -- Shows the bar on a made-up fight (wolf = with the werewolf bar), or stops that. It stops by itself when a real one starts.
    function D.TogglePreview(wolf)
        D.preview = not D.preview and Rot.NewPreview(GetFrameTimeMilliseconds(), wolf) or nil
        D.planAt, D.pastDrawn = 0, nil
    end
end

Rot.box = rotBox
Hud.Add(rotBox)
