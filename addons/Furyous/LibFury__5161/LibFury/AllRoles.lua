-- "All role toolsets": the first box on the settings pages of Fury's Tank, Healer and DPS Toolset. A change
-- there goes to every one of them that is installed.

local L = LibFury
local Roles = L.Roles

local MIXED = -1                 -- the drop-down's value when the boxes are not all set the same

-- What else can be on in a role than its boxes: saved field, name.
local MORE = { { "fightsOn", SI_LIBFURY_KEEP_FIGHTS, SI_LIBFURY_KEEP_FIGHTS_TIP },
    { "fightsBossOnly", SI_LIBFURY_BOSS_ONLY, SI_LIBFURY_BOSS_ONLY_TIP },
    { "fightsOpen", SI_LIBFURY_OPEN_AFTER, SI_LIBFURY_OPEN_AFTER_TIP }, { "shareOn", SI_LIBFURY_SHARE_NAME, SI_LIBFURY_SHARE_TIP } }

-- Numbers of the Fights box that one slider here sets in every role.
local SLIDERS = { "fightsMinSeconds", "fightsMax" }

local function Refresh() Roles.Refresh() end

local function FieldRule(field)
    return {
        Has = function(A) return A.defaults[field] ~= nil end,
        Get = function(A) return A.SV()[field] == true end,
        Set = function(A, _, on) A.SV()[field] = on end,
        Start = function(A) return A.defaults[field] == true end,
    }
end

-- fn(sv, field) for that field of every box of a toolset ("CombatOnly" -> alertsCombatOnly, ...).
local function EachField(A, o, ending, fn)
    for _, key in ipairs(o.boxes) do fn(A.SV(), key .. ending) end
end
local function EachBox(ending, fn)
    Roles.Each(function(A, o) EachField(A, o, ending, fn) end)
end

local function CombatOnly(A, o)
    local on = true
    EachField(A, o, "CombatOnly", function(sv, field) on = on and sv[field] == true end)
    return on
end

local COMBAT = {
    Get = CombatOnly,
    Set = function(A, o, on) EachField(A, o, "CombatOnly", function(sv, field) sv[field] = on end) end,
}

local function PlacesSet(A, _, on)
    if on then Roles.Places.Join(A) else Roles.Places.Leave(A) end
end

local PLACES = {
    Get = function(_, o) return Roles.Places.On(o.key) end,
    Set = PlacesSet,
}

local OUTLINE = {
    Get = function(_, o) return Roles.Pieces.GlowOn(o.key) end,
    Set = function(_, o, on) Roles.Pieces.SetGlowOn(o.key, on) end,
}

-- A list of the installed roles to tick, in place of a switch. The rule says for one toolset: Has (it has the
-- thing; left out = yes), Get and Set (on or off there), Start (what a new install has; left out = off).
local function RolesToTick(own, rule, name, tip)
    local function Each(fn)
        Roles.Each(function(A, o)
            if not rule.Has or rule.Has(A, o) then fn(A, o) end
        end)
    end
    local function Ticked(On)
        local list = {}
        Each(function(A, o)
            if On(A, o) then list[#list + 1] = o.key end
        end)
        return list
    end

    local option = { type = "dropdown", name = name, tooltip = tip, choices = {}, choicesValues = {},
        multiSelect = true, multiSelectNames = true, roleList = true, multiSelectNoSelectionText = GetString(SI_LIBFURY_GEAR_NONE),
        getFunc = function() return Ticked(rule.Get) end,
        -- "Defaults" on this settings page is about this toolset: the other roles stay as they are.
        default = function()
            return Ticked(function(A, o)
                if A ~= own then return rule.Get(A, o) end
                return rule.Start ~= nil and rule.Start(A, o)
            end)
        end }

    -- Only a role whose tick changed is touched, this page's own toolset first.
    function option.setFunc(list)
        local ticked = {}
        for _, key in ipairs(list) do ticked[key] = true end
        local function Apply(A, o)
            local on = ticked[o.key] == true
            if on ~= rule.Get(A, o) then rule.Set(A, o, on) end
        end
        Each(function(A, o)
            if A == own then Apply(A, o) end
        end)
        Each(Apply)
        Refresh()
    end

    -- Once every addon is loaded.
    function option.Fill()
        ZO_ClearNumericallyIndexedTable(option.choices)
        ZO_ClearNumericallyIndexedTable(option.choicesValues)
        Each(function(_, o)
            table.insert(option.choices, Roles.Name(o.key))
            table.insert(option.choicesValues, o.key)
        end)
        return option
    end
    return option
end

local function PartTip(name) return string.format(GetString(SI_LIBFURY_ALL_PART_TIP), name) end

-- Nothing to change in any role: the switch of each one is greyed out.
local function OffInAll(field)
    return function()
        local off = true
        Roles.Each(function(other)
            local switch = other.WalkOption(field)
            if switch and not (switch.disabled and switch.disabled()) then off = false end
        end)
        return off
    end
end

-- A switch in the toolset's own box becomes the same list when two or more roles are installed. Start here keeps
-- the switch: it is about this toolset. rule = where it is saved, when that is not the field.
local function SwitchToList(A, field, name, rule)
    local switch = A.WalkOption(field)
    if not switch or switch.type ~= "checkbox" then return end
    local title = switch.name
    if name then title = GetString(SI_LIBFURY_SHOW_IN) end
    local tip = switch.tooltip .. "\n\n" .. PartTip(title)
    local list = RolesToTick(A, rule or FieldRule(field), name or switch.name, tip).Fill()
    if #list.choices < 2 then return end
    list.disabled = OffInAll(field)
    A.Option(field, ZO_ShallowTableCopy(switch))
    ZO_ClearTable(switch)
    for key, value in pairs(list) do switch[key] = value end
end

-- "Defaults" on a settings page is about one toolset: what sets every role at once stays as it is.
local function NoDefault(option)
    option.default = option.getFunc
    return option
end

local function AfterFight(o)
    local function Get()
        local first, same = nil, true
        EachBox("Stay", function(sv, field)
            if first == nil then first = sv[field] or false end
            same = same and (sv[field] or false) == first
        end)
        if same then return first end
        return MIXED
    end
    local option = Roles.StayOption(o.slash, Get, function(stay)
        if stay == MIXED then return end
        EachBox("Stay", function(sv, field) sv[field] = stay end)
        Refresh()
    end)
    table.insert(option.choices, GetString(SI_LIBFURY_ALL_MIXED))
    table.insert(option.choicesValues, MIXED)
    return NoDefault(option)
end

local function PlayerNames()
    local names = { GetString(SI_LIBFURY_AT_ACCOUNT), GetString(SI_LIBFURY_CHARACTER), GetString(SI_LIBFURY_ALL_MIXED) }
    return NoDefault({ type = "dropdown", name = GetString(SI_LIBFURY_SHOW_PLAYERS_AS), tooltip = GetString(SI_LIBFURY_SHOW_PLAYERS_AS_TIP),
        choices = names, choicesValues = { "account", "character", "mixed" },
        getFunc = function()
            local first, same = nil, true
            Roles.Each(function(A)
                local as = A.SV().namesAs
                first = first or as
                same = same and (as == nil or as == first)
            end)
            return same and first or "mixed"
        end,
        setFunc = function(value)
            if value == "mixed" then return end
            Roles.Each(function(A)
                if A.defaults.namesAs then A.SV().namesAs = value end
            end)
            Refresh()
        end })
end

-- The toolset's own slider, setting every role. When they differ it shows this toolset's number.
local function ForAll(A, field)
    local slider = NoDefault(ZO_ShallowTableCopy(A.WalkOption(field)))
    slider.tooltip = slider.tooltip .. "\n\n" .. GetString(SI_LIBFURY_ALL_SLIDER_TIP)
    slider.disabled = OffInAll(field)
    slider.setFunc = function(value)
        Roles.Each(function(other) other.SV()[field] = value end)
        Refresh()
    end
    return slider
end

-- The game has one encounter log, so its two switches are for every role: on when any role has it on.
local LOGS = { { "logDungeons", SI_LIBFURY_LOG_DUNGEONS, SI_LIBFURY_LOG_DUNGEONS_TIP },
    { "logTrials", SI_LIBFURY_LOG_TRIALS, SI_LIBFURY_LOG_TRIALS_TIP } }

local function LogSwitch(A, field, name, tip)
    local function IsOn()
        local on = false
        Roles.Each(function(other) on = on or other.SV()[field] == true end)
        return on
    end
    return A.Option(field, { type = "checkbox", name = GetString(name),
        tooltip = GetString(tip) .. "\n\n" .. GetString(SI_LIBFURY_LOG_ALL_TIP),
        default = function() return Roles.Count() > 1 and IsOn() end, getFunc = IsOn,
        setFunc = function(on)
            Roles.Each(function(other) other.SV()[field] = on end)
            Refresh()
        end })
end

local function FirstPlaces(A)
    Roles.Each(function(other) other.FirstPlaces() end)
    A.TakeSpots()
    Refresh()
    A.Msg(GetString(SI_LIBFURY_ALL_PLACES_BACK))
end

local function PlaceButtons(A)
    local yes, tip = GetString(SI_LIBFURY_TOOL_RESET_PLACES), GetString(SI_LIBFURY_ALL_RESET_TIP)
    return { type = "button", name = GetString(SI_LIBFURY_TOOL_MOVE), tooltip = GetString(SI_LIBFURY_TOOL_MOVE_TIP), width = "half",
            func = function() A.Theme.StartMoving(A.OpenSettings) end },
        { type = "button", name = yes, tooltip = tip, width = "half",
            func = function() A.Theme.Confirm(yes, tip, yes, function() FirstPlaces(A) end) end }
end

-- The same rules for Battle HUD, each asked for one toolset: { name, tip, rule }.
local function OneToolset(rule)
    return {
        Has = function(A) return rule.Has == nil or rule.Has(A, A.about) end,
        Get = function(A) return rule.Get(A, A.about) end,
        Set = function(A, on) rule.Set(A, A.about, on) end,
    }
end

function Roles.SharedRules()
    local list = { { SI_LIBFURY_W_ONLY_IN_COMBAT, SI_LIBFURY_ALL_COMBAT_TIP, OneToolset(COMBAT) },
        { SI_LIBFURY_PLACES_SAME, SI_LIBFURY_PLACES_SAME_TIP, OneToolset(PLACES) },
        { SI_LIBFURY_GLOW, SI_LIBFURY_GLOW_TIP, OneToolset(OUTLINE) },
        { SI_LIBFURY_DARK_BACKGROUND, SI_LIBFURY_BOX_BG_TIP, OneToolset(FieldRule("boxBg")) } }
    for _, part in ipairs(MORE) do list[#list + 1] = { part[2], part[3], OneToolset(FieldRule(part[1])) } end
    return list
end
Roles.SharedAfterFight, Roles.SharedNames = AfterFight, PlayerNames

function Roles.AllBox(A, o)
    local lists, box = {}, nil
    local function List(rule, name, tip)
        lists[#lists + 1] = RolesToTick(A, rule, name, tip)
        return lists[#lists]
    end
    local function PartList(field, name) return List(FieldRule(field), name, PartTip(name)) end

    function A.SamePlaces() return List(PLACES, GetString(SI_LIBFURY_PLACES_SAME), GetString(SI_LIBFURY_PLACES_SAME_TIP)).Fill() end

    -- Adds the encounter log switches to a group of options.
    function A.AddLogSwitches(group)
        for _, log in ipairs(LOGS) do group[#group + 1] = LogSwitch(A, unpack(log)) end
    end

    function A.RolesBox()
        local shows = { heading = GetString(SI_LIBFURY_WHAT_IT_SHOWS) }
        for _, piece in ipairs(Roles.Pieces.pieces) do shows[#shows + 1] = PartList(piece.key .. "On", GetString(piece.title)) end
        local fights = { heading = GetString(SI_LIBFURY_FIGHTS) }
        for _, part in ipairs(MORE) do fights[#fights + 1] = PartList(part[1], GetString(part[2])) end
        for _, field in ipairs(SLIDERS) do fights[#fights + 1] = ForAll(A, field) end
        fights[#fights + 1] = PlayerNames()
        A.AddLogSwitches(fights)
        local outline = List(OUTLINE, GetString(SI_LIBFURY_GLOW), GetString(SI_LIBFURY_GLOW_TIP))
        local dark = List(FieldRule("boxBg"), GetString(SI_LIBFURY_DARK_BACKGROUND), GetString(SI_LIBFURY_BOX_BG_TIP))
        box = A.OptionBox(GetString(SI_LIBFURY_ROLES_BOX), GetString(SI_LIBFURY_ROLES_BOX_TIP), {
            { { type = "description", text = GetString(SI_LIBFURY_ROLES_BOX_TEXT) },
              { type = "button", name = GetString(SI_LIBFURY_BH_OPEN), tooltip = GetString(SI_LIBFURY_BH_OPEN_TIP), width = "full",
                func = function() A.ShowBattleHud() end } },
            { heading = GetString(SI_LIBFURY_TOOL_WHEN),
              { type = "checkbox", name = GetString(SI_LIBFURY_FOLLOW_ROLE), tooltip = GetString(SI_LIBFURY_FOLLOW_ROLE_TIP),
                default = true, getFunc = Roles.Follow, setFunc = Roles.SetFollow },
              List(COMBAT, GetString(SI_LIBFURY_W_ONLY_IN_COMBAT), GetString(SI_LIBFURY_ALL_COMBAT_TIP)), AfterFight(o) },
            shows, A.BoxLook({ "tank", "healer", "dps" }, outline, dark), fights,
            { heading = GetString(SI_LIBFURY_PLACES), A.SamePlaces(), PlaceButtons(A) },
        }, nil, true)
        return box
    end

    -- Called when every addon is loaded: which roles there are to tick. With one toolset the box has nothing to add.
    function A.RolesReady()
        Roles.Each(function(other) other.Fights.Ready() end)
        if Roles.Count() > 1 then
            for _, list in ipairs(lists) do list.Fill() end
            for _, piece in ipairs(Roles.Pieces.pieces) do
                SwitchToList(A, piece.key .. "On", GetString(SI_LIBFURY_SHOW_IN))
                SwitchToList(A, piece.key .. "CombatOnly")
                for field in pairs(piece.defaults or {}) do SwitchToList(A, field) end
            end
            SwitchToList(A, "glow", nil, OUTLINE)
            SwitchToList(A, "boxBg")
            for _, part in ipairs(MORE) do SwitchToList(A, part[1]) end
            A.OtherLines()
            return
        end
        for i, option in ipairs(A.settingsOptions) do
            if option == box then table.remove(A.settingsOptions, i) end
        end
    end
end
