-- The rotation bar: its options on the settings page, and the two edges you drag while the boxes are being moved to
-- show more or less of the past and of what comes next.

local L = LibFury
local Hud, Rot = L.Roles.Pieces, L.Roles.Rotation

local PAST_LOW, PAST_HIGH, FUTURE_LOW, FUTURE_HIGH = 0, 6, 2, 9
local EARLY_HIGH, EARLY_STEP = 400, 50     -- ms
local GROUP_HIGH = 8                       -- seconds
local EDGE_W = 8

local function Shows(A, off)
    return { { type = "button", name = GetString(SI_LIBFURY_ROT_WINDOW), tooltip = GetString(SI_LIBFURY_ROT_OPEN_TIP), width = "half",
            func = function() Rot.Show(A) end, disabled = off },
        A.Slider("rotPast", GetString(SI_LIBFURY_ROT_PAST), GetString(SI_LIBFURY_ROT_PAST_TIP), PAST_LOW, PAST_HIGH, 1, off),
        A.Slider("rotFuture", GetString(SI_LIBFURY_ROT_FUTURE), GetString(SI_LIBFURY_ROT_FUTURE_TIP), FUTURE_LOW, FUTURE_HIGH, 1, off),
        A.Switch("rotLight", GetString(SI_LIBFURY_ROT_LIGHT), GetString(SI_LIBFURY_ROT_LIGHT_TIP), off),
        A.Switch("rotWords", GetString(SI_LIBFURY_ROT_WORDS), GetString(SI_LIBFURY_ROT_WORDS_TIP), off),
        A.Switch("rotSwap", GetString(SI_LIBFURY_ROT_SWAP_ON), GetString(SI_LIBFURY_ROT_SWAP_TIP), off),
        A.Switch("rotSynergy", GetString(SI_LIBFURY_ROT_SYNERGY), GetString(SI_LIBFURY_ROT_SYNERGY_TIP), off),
        A.Switch("rotPotion", GetString(SI_LIBFURY_ROT_POTION), GetString(SI_LIBFURY_ROT_POTION_TIP), off),
        A.Switch("rotCountdown", GetString(SI_LIBFURY_ROT_COUNTDOWN), GetString(SI_LIBFURY_ROT_COUNTDOWN_TIP), off),
        A.Switch("rotBash", GetString(SI_LIBFURY_ROT_BASH), GetString(SI_LIBFURY_ROT_BASH_TIP), off),
        A.Switch("rotImmune", GetString(SI_LIBFURY_ROT_IMMUNE_ON), GetString(SI_LIBFURY_ROT_IMMUNE_TIP), off) }
end

local function Timing(A, off)
    local names, keys = Hud.Sounds()
    table.insert(names, 1, GetString(SI_LIBFURY_NO_SOUND))
    table.insert(keys, 1, Hud.NO_SOUND)
    local sound = A.Choice("rotSound", GetString(SI_LIBFURY_ROT_SOUND), GetString(SI_LIBFURY_ROT_SOUND_TIP), names, keys, off)
    sound.setFunc = function(key)
        A.SV().rotSound = key
        Hud.Play(key)
    end
    return { heading = GetString(SI_LIBFURY_ROT_ORDER),
        A.Choice("rotFirst", GetString(SI_LIBFURY_ROT_FIRST), GetString(SI_LIBFURY_ROT_FIRST_TIP),
            { GetString(SI_LIBFURY_ROT_FIRST_TIME), GetString(SI_LIBFURY_ROT_FIRST_DOT), GetString(SI_LIBFURY_ROT_FIRST_BUFF) },
            { "time", "dot", "buff" }, off),
        A.Slider("rotGroup", GetString(SI_LIBFURY_ROT_GROUP), GetString(SI_LIBFURY_ROT_GROUP_TIP), 0, GROUP_HIGH, 1, off),
        A.Switch("rotBefore", GetString(SI_LIBFURY_ROT_BEFORE), GetString(SI_LIBFURY_ROT_BEFORE_TIP), off),
        A.Slider("rotEarly", GetString(SI_LIBFURY_ROT_EARLY), GetString(SI_LIBFURY_ROT_EARLY_TIP), 0, EARLY_HIGH, EARLY_STEP, off),
        sound }
end

local function Holding(A, off)
    return { heading = GetString(SI_LIBFURY_ROT_HOLD), tip = GetString(SI_LIBFURY_ROT_HOLD_TIP),
        { type = "description", text = GetString(SI_LIBFURY_ROT_HOLD_TIP) },
        A.Switch("rotHoldLight", GetString(SI_LIBFURY_ROT_HOLD_LIGHT), GetString(SI_LIBFURY_ROT_HOLD_LIGHT_TIP), off),
        A.Switch("rotHoldGround", GetString(SI_LIBFURY_ROT_HOLD_GROUND), GetString(SI_LIBFURY_ROT_HOLD_GROUND_TIP), off),
        A.Switch("rotHoldDue", GetString(SI_LIBFURY_ROT_HOLD_DUE), GetString(SI_LIBFURY_ROT_HOLD_DUE_TIP), off) }
end

local function Keeping(A, off)
    return { heading = GetString(SI_LIBFURY_ROT_KEEP),
        A.Choice("rotScope", GetString(SI_LIBFURY_ROT_SCOPE), GetString(SI_LIBFURY_ROT_SCOPE_TIP),
            { GetString(SI_LIBFURY_ROT_SCOPE_ALL), GetString(SI_LIBFURY_ROT_SCOPE_CHAR), GetString(SI_LIBFURY_ROT_SCOPE_BUILD) },
            { "all", "char", "build" }, off) }
end

function Rot.box.Settings(A, off)
    return { shows = Shows(A, off), groups = { Timing(A, off), Holding(A, off), Keeping(A, off) },
        when = { A.Switch("rotPvp", GetString(SI_LIBFURY_ROT_PVP), GetString(SI_LIBFURY_ROT_PVP_TIP), off) } }
end

-- The edges

local EDGES = { { "rotPast", LEFT, -1, PAST_LOW, PAST_HIGH }, { "rotFuture", RIGHT, 1, FUTURE_LOW, FUTURE_HIGH } }

-- Dragging an edge by one second's width adds or takes a second. The box keeps its place on the screen.
local function Follow(A, edge, drag, second)
    local x = GetUIMousePosition()
    local value = zo_clamp(zo_round(drag.value + (x - drag.x) * edge[3] / second()), edge[4], edge[5])
    if value == A.SV()[edge[1]] then return end
    A.SV()[edge[1]] = value
    A.RefreshAll()
end

local function NewEdge(A, name, box, edge, second)
    local drag
    local control
    local function Stop()
        drag = nil
        EVENT_MANAGER:UnregisterForUpdate(name)
    end
    local function Start()
        drag = { x = GetUIMousePosition(), value = A.SV()[edge[1]] }
        -- check-ok timer-every-frame: follows the mouse only while an edge is held down
        EVENT_MANAGER:RegisterForUpdate(name, 0, function() Follow(A, edge, drag, second) end)
    end
    local function ShowTip() A.Theme.ShowTip(control, GetString(SI_LIBFURY_ROT_EDGE_TIP)) end
    local function HideTip() A.Theme.HideTip() end
    control = L.Make(name, box, "DragControl", { OnMouseDown = Start, OnMouseUp = Stop, OnEffectivelyHidden = Stop,
        OnMouseEnter = ShowTip, OnMouseExit = HideTip })
    control:SetMouseEnabled(true)
    control:SetWidth(EDGE_W)
    control:SetAnchor(edge[2] == LEFT and TOPLEFT or TOPRIGHT, box, edge[2] == LEFT and TOPLEFT or TOPRIGHT, 0, 0)
    control:SetAnchor(edge[2] == LEFT and BOTTOMLEFT or BOTTOMRIGHT, box, edge[2] == LEFT and BOTTOMLEFT or BOTTOMRIGHT, 0, -20)
    A.Theme.Rect(name .. "Line", control, A.Theme.VIOLET, DL_OVERLAY, 4):SetAnchorFill(control)
    return control
end

-- Returns a function that shows or hides them; they are made the first time the box is moved. second() = the width of
-- a second on the screen.
function Rot.Edges(A, name, box, second)
    local controls
    return function(shown)
        if not shown and not controls then return end
        if not controls then
            controls = {}
            for i, edge in ipairs(EDGES) do controls[i] = NewEdge(A, name .. "Edge" .. i, box, edge, second) end
        end
        for _, control in ipairs(controls) do control:SetHidden(not shown) end
    end
end
