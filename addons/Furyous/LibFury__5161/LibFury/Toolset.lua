-- The frame of Fury's role toolsets: what Tank, Healer and DPS Toolset do the same way, written once.
-- A main file calls Roles.Toolset(A, o); what is made here is added to the toolset's own table A.
-- The fields of `o` and the functions of A are listed in docs/CODE-NOTES.md on GitHub.

local L = LibFury
local Roles, RoleBox = L.Roles, L.RoleBox

local MINUTE = 60000             -- ms
local STAY_CLOSED = 99           -- the drop-down's value for "until I close it"
local ROLE_MS = 1000             -- how often a box that is not made yet asks if your role needs it

-- Text, boxes and windows in the toolset's own look.
local function AddLook(A)
    function A.Msg(text) A.Theme.Chat(text) end
    -- A group member by @name or character name, as the player picked.
    function A.Who(tag)
        local account = GetUnitDisplayName(tag)
        if A.SV().namesAs == "character" or account == "" then
            return zo_strformat("<<1>>", GetUnitName(tag))
        end
        return account
    end
    function A.Label(...) return RoleBox.Label(A.Theme, ...) end
    function A.Bar(...) return RoleBox.Bar(A.Theme, ...) end
    function A.NewWindow(...) return RoleBox.Window(A.Theme, ...) end
    function A.ShowBattleHud() Roles.BattleHud.Show(A) end
    function A.ShowWindow(win) RoleBox.Show(A.Theme, win) end
    function A.Lines(win) return RoleBox.Lines(A.Theme, win) end
end

-- The parts of the toolset, moving its boxes, and putting them back in their first places.
local function AddParts(A, o)
    local parts, task = {}, nil

    -- fn runs with every change of the settings.
    function A.OnRefresh(fn) parts[#parts + 1] = fn end
    function A.RefreshAll()
        for _, fn in ipairs(parts) do fn() end
    end

    -- Right after the load: one part per step, so making the boxes is not one long hitch.
    function A.RefreshInSteps()
        task = task or LibAsync:Create(A.name .. "FirstRefresh")
        local i = 0
        task:Call(function()
            i = i + 1
            local fn = parts[i]
            if not fn then return false end
            fn()
            return true
        end)
    end

    function A.SetMoving(on)
        A.SV().moving = on
        A.RefreshAll()
    end
    function A.ToggleMove()
        if A.Theme.IsMoving() then A.Theme.StopMoving() else A.Theme.StartMoving() end
    end

    local function PutBack()
        A.FirstPlaces()
        Roles.Refresh()
        A.Msg(string.format(GetString(SI_LIBFURY_TOOL_PLACES_BACK), o.short))
    end
    A.resetTip = string.format(GetString(SI_LIBFURY_TOOL_RESET_PLACES_TIP), o.short)
    -- Asked first: it can't be undone.
    function A.ResetPlaces()
        local yes = GetString(SI_LIBFURY_TOOL_RESET_PLACES)
        A.Theme.Confirm(yes, A.resetTip, yes, PutBack)
    end
end

local function AddRole(A, o)
    -- Your group role is this toolset's: picked in the group finder, or the role your group sees.
    function A.IsRole()
        if GetSelectedLFGRole() == o.role then return true end
        return IsUnitGrouped("player") and GetGroupMemberSelectedRole("player") == o.role
    end

    -- Lets a part run by its "Only when my group role is ..." switch. With "Follow my group role" on
    -- (two or more role toolsets installed) every part follows your role, whatever its switch says.
    function A.RoleOk(field)
        if Roles.Follow() then return A.IsRole() end
        return not A.SV()[field] or A.IsRole()
    end

    Roles.Register(o.key, {
        show = function(tab) A.ShowPage(tab) end,
        hide = function() A.HidePage() end,
        refresh = function() A.RefreshAll() end,
        fight = function(from, to) return A.Fights.Side(from, to) end,
        open = function(from, to) return A.Fights.Open(from, to) end,
        check = function(code, account) return A.Test.CheckText(code, account) end,
        slash = o.slash, toolset = A,
        -- The newest card of the account that is logged in, for "Your cards in every role".
        card = function()
            local me = GetDisplayName()
            for _, card in ipairs(A.SV()[o.cards] or {}) do
                if card.account == me then
                    return { tier = card.tier, time = card.time, code = card.code, verify = o.slash .. " verify" }
                end
            end
        end,
    })
end

-- A small X just above a box's top right corner. A click puts the boxes that stay up away.
local function CloseX(A, o, name, box)
    local x = WINDOW_MANAGER:CreateControl(name .. "Close", box, CT_LABEL)
    x:SetFont(A.Theme.Font(L.FONT_16))
    x:SetText("X")
    x:SetColor(A.Theme.VIOLET:UnpackRGBA())
    x:SetAnchor(BOTTOMRIGHT, box, TOPRIGHT, -2, -1)
    x:SetMouseEnabled(true)
    x:SetHandler("OnMouseUp", function(_, button, upInside)
        if upInside and button == MOUSE_BUTTON_INDEX_LEFT then A.CloseBoxes() end
    end)
    A.Theme.Tip(x, string.format(GetString(SI_LIBFURY_TOOL_CLOSE_X_TIP), o.slash))
    return x
end

-- When a box shows: only for your role, only in combat, and what it does after a fight. Saved as
-- <key>Stay: false = hide, a number = stay up that many minutes, true = stay up until it is closed.
local function AddRule(A, o)
    local over          -- when the last fight ended; nil in a fight, before the first one and after the X
    local listening = false

    -- The box stays up although the fight is over.
    function A.Held(key)
        local sv = A.SV()
        local stay = sv[key .. "Stay"]
        if not over or not stay or not sv[key .. "CombatOnly"] or sv.moving then return false end
        return stay == true or GetFrameTimeMilliseconds() - over < stay * MINUTE
    end

    -- fighting = true: the toolset still counts the fight, as in the 3 s after combat.
    function A.WhenOk(key, fighting)
        if not A.RoleOk(key .. o.only) then return false end
        return fighting or not A.SV()[key .. "CombatOnly"] or IsUnitInCombat("player") or A.Held(key)
    end

    function A.CloseBoxes()
        if not over then return end
        over = nil
        A.RefreshAll()
    end

    local function OnCombat(inCombat)
        local at
        if not inCombat then at = GetFrameTimeMilliseconds() end
        over = at
        A.RefreshAll()
        if not at then return end
        local asked = {}
        for _, key in ipairs(o.boxes) do
            local stay = A.SV()[key .. "Stay"]
            if type(stay) == "number" and not asked[stay] then
                asked[stay] = true
                zo_callLater(function()
                    if over == at then A.RefreshAll() end
                end, stay * MINUTE)
            end
        end
    end

    -- Listens only while a box can stay up: it is on, shows only in combat and stays after a fight.
    function A.WatchHeld()
        local sv, want = A.SV(), false
        for _, key in ipairs(o.boxes) do
            if sv[key .. "On"] and sv[key .. "CombatOnly"] and sv[key .. "Stay"] then want = true end
        end
        if want == listening then return end
        listening, over = want, nil
        if want then
            L.Fight.On(A.name .. "Held", "combat", OnCombat)
        else
            L.Fight.Off(A.name .. "Held", "combat")
        end
    end
    A.OnRefresh(A.WatchHeld)

    -- Adds the X to a box: the function that shows or hides it.
    function A.HeldX(key, name, box)
        local x
        return function(shown)
            local held = shown and A.Held(key)
            if held and not x then x = CloseX(A, o, name, box) end
            if x then x:SetHidden(not held) end
        end
    end

    -- A box placed by <key>X, <key>Y and <key>Scale (RoleBox.Frame), with the X and the outline.
    function A.MakeBox(name, key)
        local place = A.PlaceOf(key)
        local b = RoleBox.Frame(A.Theme, name, A.SV, place)
        local Show, ShowX, Glow = b.Show, A.HeldX(key, name, b.box), RoleBox.Glow(A.Theme, name, b.box)
        function b.Show(shown)
            local yields = Show(shown)
            ShowX(shown and not yields)
            Glow(not b.plain and Roles.Pieces.GlowOn(o.key) and o.key or nil)
        end
        return b
    end

    -- A box that Fill draws every ms while its switch is on. Build makes and returns it. Also(on) runs with
    -- every change of the settings.
    function A.LiveBox(key, ms, Build, Fill, Also)
        local b, Refresh
        -- Made the first time it is on in your role, so a login makes no boxes for the roles you don't play.
        -- Not only when it shows: that can be the start of a fight.
        local function May() return A.SV().moving == true or A.RoleOk(key .. o.only) end
        local Loop = L.Fight.Every(ms, Fill)
        local AskRole = L.Fight.Every(ROLE_MS, function()
            if May() then Refresh() end
        end)
        function Refresh()
            local on = A.SV()[key .. "On"] == true
            if on and not b and May() then b = Build() end
            if b then b.Place() end
            if Also then Also(on) end
            Loop(on and b ~= nil)
            AskRole(on and b == nil)
            if on and b then
                Fill()
            elseif b then
                b.Show(false)
            end
        end
        A.OnRefresh(Refresh)
    end
end

-- "Where are you?": three steps, picked in Start here and the settings. A step turns nothing on: its
-- switches say (suggested), and a later step has everything in the steps before it.
local function AddSteps(A, o)
    A.STEPS = o.steps
    local byKey = {}
    for _, step in ipairs(o.steps) do byKey[step.key] = step end

    -- The step you picked, or nil.
    function A.Step() return byKey[A.SV().step or ""] end

    function A.PickStep(index)
        local step = o.steps[index]
        if not step then return end
        A.SV().step = step.key
        if o.stepPicked then o.stepPicked() end
        A.Msg(string.format(GetString(SI_LIBFURY_TOOL_STEP_DONE), step.name))
    end

    local function Suggests(step, field)
        if not step.onSet then
            step.onSet = {}
            for _, key in ipairs(step.on) do step.onSet[key] = true end
        end
        return step.onSet[field] == true
    end

    -- The step you picked, or an earlier one, suggests this switch. Before you pick: the first step.
    function A.StepSuggests(field)
        local picked = A.SV().step
        for _, step in ipairs(o.steps) do
            if Suggests(step, field) then return true end
            if step.key == picked or not picked then return false end
        end
        return false
    end

    function A.InAStep(field)
        for _, step in ipairs(o.steps) do
            if Suggests(step, field) then return true end
        end
        return false
    end
end

local function SameInEveryRole()
    local lines = {}
    local function Add(name, text) lines[#lines + 1] = GetString(name) .. ": " .. GetString(text) end
    lines[1], lines[2] = GetString(SI_LIBFURY_GUIDE_BOXES), GetString(SI_LIBFURY_GUIDE_AFTER)
    for _, piece in ipairs(Roles.Pieces.pieces) do Add(piece.title, piece.tip) end
    if Roles.Count() > 1 then
        Add(SI_LIBFURY_PLACES_SAME, SI_LIBFURY_PLACES_SAME_TIP)
        Add(SI_LIBFURY_ROLES_BOX, SI_LIBFURY_ROLES_BOX_TEXT)
        lines[#lines + 1] = GetString(SI_LIBFURY_TOOL_HELP_ROLE)
    end
    return lines
end

-- A toolset's own sections, numbered here. Before its last one (the commands): what every role has.
local function Sections(own)
    local list = {}
    local function Add(title, lines)
        list[#list + 1] = { title = string.format("%d. %s", #list + 1, (title:gsub("^%d+%.%s*", ""))), lines = lines }
    end
    for i, section in ipairs(own) do
        if i == #own then Add(GetString(SI_LIBFURY_GUIDE_SAME), SameInEveryRole()) end
        Add(section.title, section.lines)
    end
    return list
end

-- The Video tutorial button of "What each part does", right after the title: for a toolset with o.video.
local function VideoButton(A, o, win)
    local T = A.Theme
    local video = T.SkinButton(WINDOW_MANAGER:CreateControlFromVirtual(A.name .. "_StartHereVideo", win, "ZO_DefaultButton"))
    video:SetDimensions(170, 28)
    video:SetAnchor(LEFT, win:GetNamedChild("Title"), RIGHT, T.StartOffset(win), 0)
    video:SetText(GetString(SI_LIBFURY_W_VIDEO_TUTORIAL))
    video:SetHandler("OnClicked", function() RequestOpenUnsafeURL(o.video) end)
    T.Tip(video, GetString(SI_LIBFURY_SH_VIDEO_HINT))
    return video
end

-- "What each part does": one page on how the addon works (T.StartPage). o.guide.extra(win) may add its own
-- button after the title; without one, a toolset with o.video gets the Video tutorial button.
local function AddGuide(A, o)
    local ready, sections = false, nil
    local function Window() return _G[A.name .. "_StartHere"] end

    function A.ShowGuide()
        local win, T = Window(), A.Theme
        sections = sections or Sections(o.guide.sections)
        T.StartPage(win, o.guide.intro, sections)
        if ready then return end
        ready = true
        T.SetTitle(win, A.title, A.version)
        local gear = T.Gear(win, win:GetNamedChild("Close"), A.OpenSettings, GetString(SI_LIBFURY_TOOL_SETTINGS_TIP))
        local extra = o.guide.extra and o.guide.extra(win) or not o.guide.extra and o.video and VideoButton(A, o, win)
        T.TitleIcons(win, gear, extra or nil)
    end
    function A.HideGuide() SCENE_MANAGER:HideTopLevel(Window()) end
    function A.ToggleGuide()
        if Window():IsHidden() then A.ShowGuide() else A.HideGuide() end
    end
end

-- The toolset's window. The first time it opens, Start here opens over it; in an addon that is still
-- being tested the Beta note comes before that, once.
local function AddFirstOpen(A, o)
    local function StartHere()
        if A.SV().walkthroughPending then A.ShowWalkthrough() end
    end

    function A.ShowAlpha()
        A.SV().alphaPending = false   -- not nil: a nil is filled with the default again
        A.Theme.Confirm(GetString(SI_LIBFURY_TOOL_ALPHA_TITLE), o.alpha.text, GetString(SI_LIBFURY_TOOL_ALPHA_OPEN),
            function()
                RequestOpenUnsafeURL(o.alpha.url)
                StartHere()
            end, StartHere)
    end

    function A.ShowStart()
        A.HideGuide()
        A.ShowPage()
        if o.alpha and A.SV().alphaPending then A.ShowAlpha() else StartHere() end
    end
end

-- The slash command: o.commands[word](rest) runs a word of this toolset, "" is the command alone.
local function AddSlash(A, o)
    local shared = {
        [""] = function() A.TogglePage() end,
        start = function() A.ShowWalkthrough() end,
        guide = function() A.ToggleGuide() end,
        settings = function() A.OpenSettings() end,
        move = function() A.ToggleMove() end,
        close = function() A.CloseBoxes() end,
        hud = function() A.ShowBattleHud() end,
        rotation = function() Roles.Rotation.Show(A) end,
        test = function() A.ShowPage("test") end,
        card = function() A.Test.ShowLastCard() end,
        cards = function() A.Test.ShowList() end,
        verify = function(rest) A.Test.Verify(rest) end,
    }
    shared.page = shared[""]
    for _, tab in ipairs({ "overview", "setup", "fights", "trackers", "learn" }) do
        shared[tab] = function() A.ShowPage(tab) end
    end
    shared.fight = shared.fights
    local function Run(word) return o.commands[word] or shared[word] end

    local function Help()
        A.Msg(string.format(GetString(SI_LIBFURY_W_N_VN_COMMANDS_2), A.title, A.version))
        A.Theme.SlashHelp(o.slash, "open", "start", "settings", "move")
        for _, id in ipairs({ SI_LIBFURY_TOOL_HELP_HUD, SI_LIBFURY_ROT_HELP, SI_LIBFURY_TOOL_HELP_GUIDE, SI_LIBFURY_TOOL_HELP_CLOSE,
            SI_LIBFURY_TOOL_HELP_TABS,
            SI_LIBFURY_TOOL_HELP_CARD, SI_LIBFURY_TOOL_HELP_VERIFY }) do
            A.Msg(string.format(GetString(id), o.slash))
        end
        for _, id in ipairs(o.help) do A.Msg(GetString(id)) end
        A.Msg(GetString(SI_LIBFURY_TOOL_HELP_ROLE))
    end

    function A.KnowsCommand(word) return Run(word) ~= nil or word == "options" or word == "config" or word == "help" end
    function A.RunCommand(args)
        local word, rest = string.match(args or "", "^%s*(%S*)%s*(.-)%s*$")
        word = zo_strlower(word)
        local run = Run(word)
        if run then
            run(rest)
        elseif not A.Theme.SlashWord(word) then
            Help()
        end
    end
end

-- The load: saved settings ("All characters" or "This character only"; cards stay shared), then the
-- settings page, the boxes one by one, and the slash command.
local function AddLoad(A, o)
    local sv
    function A.SV() return sv end
    AddSlash(A, o)

    local function OnActivated()
        EVENT_MANAGER:UnregisterForEvent(A.name, EVENT_PLAYER_ACTIVATED)
        A.RolesReady()
        local first = A.Theme.Welcome(sv, "welcomed", string.format(GetString(SI_LIBFURY_TOOL_INSTALLED), A.title, o.slash))
        if o.activated then o.activated(first) end
    end

    local function OnLoaded(_, name)
        if name ~= A.name then return end
        EVENT_MANAGER:UnregisterForEvent(A.name, EVENT_ADD_ON_LOADED)
        local shared, newInstall = A.Theme.SavedVars(o.saved)
        A.Theme.KeepGuide(newInstall)
        if o.prepare then o.prepare(shared, newInstall) end
        sv, A.chars = L.Characters(A.Theme, shared,
            { title = A.title, keep = { o.cards }, panel = function() return A.settingsPanel end })
        if o.upgrade then o.upgrade(sv) end
        -- A place from before the one HUD is the middle of its box.
        for _, key in ipairs(o.boxes) do
            if sv[key .. "X"] ~= nil and sv[key .. "Corner"] == nil then sv[key .. "Corner"] = false end
        end
        for key, value in pairs(A.defaults) do
            if sv[key] == nil then
                if type(value) == "table" then value = ZO_DeepTableCopy(value) end
                sv[key] = value
            end
        end
        Roles.Share.Load(A, o)
        sv.moving = false
        A.Theme.AddMover(A.SetMoving)
        if o.loaded then o.loaded() end
        A.InitSettings()
        A.RefreshInSteps()
        A.Theme.Slash(A.RunCommand, o.longSlash, o.slash)
        Roles.Command(A.Theme)
        EVENT_MANAGER:RegisterForEvent(A.name, EVENT_PLAYER_ACTIVATED, OnActivated)
    end
    EVENT_MANAGER:RegisterForEvent(A.name, EVENT_ADD_ON_LOADED, OnLoaded)
end

-- "After a fight": hide, stay up 1 to 10 minutes, or stay up until it is closed. Get() returns what is
-- saved (false, the minutes or true), Set(stay) saves it.
function Roles.StayOption(slash, Get, Set)
    local names, values = { GetString(SI_LIBFURY_TOOL_AFTER_HIDE) }, { 0 }
    for minutes = 1, 10 do
        names[#names + 1] = string.format(GetString(SI_LIBFURY_TOOL_AFTER_MINUTES), minutes)
        values[#values + 1] = minutes
    end
    names[#names + 1], values[#values + 1] = GetString(SI_LIBFURY_TOOL_AFTER_CLOSED), STAY_CLOSED
    return { type = "dropdown", name = GetString(SI_LIBFURY_TOOL_AFTER), choices = names, choicesValues = values, default = 0,
        tooltip = string.format(GetString(SI_LIBFURY_TOOL_AFTER_TIP), slash),
        getFunc = function()
            local stay = Get()
            return stay == true and STAY_CLOSED or stay or 0
        end,
        setFunc = function(value)
            local stay = value ~= 0 and value
            Set(stay == STAY_CLOSED or stay)
        end }
end

-- What a new install starts with for a box that every role toolset has. `more` adds its own fields; what
-- the toolset itself set stays.
function Roles.BoxDefaults(A, key, more)
    local start = { [key .. "On"] = false, [key .. "CombatOnly"] = false, [key .. "Stay"] = false,
        [key .. A.about.only] = false, [key .. "Scale"] = 100 }
    for field, value in pairs(more) do start[field] = value end
    for field, value in pairs(start) do
        if A.defaults[field] == nil then A.defaults[field] = value end
    end
end

-- The options every box has.
local function AddBoxOptions(A, o)
    -- "Only when my group role is Tank", in the game's own word for the role. tip = another tip than a box has.
    function A.RoleSwitch(key, disabled, tip)
        local role = GetString("SI_LFGROLE", o.role)
        return A.Switch(key .. o.only, string.format(GetString(SI_LIBFURY_ONLY_MY_ROLE), role),
            string.format(GetString(tip or SI_LIBFURY_ONLY_MY_ROLE_TIP), role), disabled)
    end

    -- The "When it shows" group of every box.
    function A.When(key)
        local name, tip = GetString(SI_LIBFURY_W_ONLY_IN_COMBAT), GetString(SI_LIBFURY_TOOL_COMBAT_ONLY_TIP)
        return { heading = GetString(SI_LIBFURY_TOOL_WHEN),
            A.Switch(key .. "CombatOnly", name, tip, A.BoxOff(key)),
            A.StayChoice(key),
            A.RoleSwitch(key, A.Off(key .. "On")) }
    end

    -- The size of a box, the one of its spot when the roles share their places.
    function A.SizeSlider(key, tip, disabled)
        local place = A.PlaceOf(key)
        local size = A.Slider(key .. "Scale", GetString(SI_LIBFURY_W_SIZE), tip, place.low, place.high, 5, disabled)
        size.getFunc = place.Size
        size.setFunc = function(value)
            place.SetSize(value)
            A.RefreshAll()
        end
        return size
    end

    -- Its "Look" group: `first`, an option of its own, and the size.
    function A.Look(key, first)
        local size = A.SizeSlider(key, GetString(SI_LIBFURY_TOOL_SIZE_TIP), A.BoxOff(key))
        return { heading = GetString(SI_LIBFURY_W_LOOK), first or size, first and size }
    end

    -- A box that opens and closes, with its settings in groups { heading, tip, option, ... }. state = the
    -- saved field of its main switch, or a function (the name then says on or off); fixed = it stays in its place.
    function A.OptionBox(name, tip, groups, state, fixed)
        local controls = {}
        for _, group in ipairs(groups) do
            if group.heading then
                controls[#controls + 1] = { type = "header", name = group.heading, tooltip = group.tip }
            end
            for _, control in ipairs(group) do controls[#controls + 1] = control end
        end
        return { type = "submenu", name = name, controls = controls, fixed = fixed,
            state = type(state) == "string" and function() return A.SV()[state] == true end or state,
            tooltip = string.format(GetString(SI_LIBFURY_TOOL_BOX_TIP), name, tip) }
    end
end

-- The settings window every Fury addon has (T.BoxWindow): the page's boxes as rows, then the boxes of the HUD as
-- a kind of their own, each with all its options on the card. The big button that opens it goes first on the page.
local function BoxWindow(A, page)
    local T, all, hud = A.Theme, {}, GetString(SI_LIBFURY_BH_TITLE)
    for _, option in ipairs(page) do all[#all + 1] = option end
    all[#all + 1] = { type = "header", name = hud, group = true }
    for _, box in ipairs(A.hudBoxes or {}) do all[#all + 1] = box end
    T.MoreOptions(all)
    table.insert(page, 1, T.DoorOption(function() A.OpenSettings() end))
    return T.BoxWindow(all, { panel = A.settingsPanel, title = A.title, version = A.version,
        texts = { [hud] = GetString(SI_LIBFURY_BH_MOVED) }, start = function() A.ShowWalkthrough() end })
end

-- The options of the settings page. Each is also kept by its saved field, so Start here shows the same.
local function AddOptions(A, o)
    local options = {}
    function A.WalkOption(field) return options[field] end

    function A.Option(field, option)
        options[field] = option
        if option.type == "button" then return option end
        option.getFunc = option.getFunc or function() return A.SV()[field] end
        option.setFunc = option.setFunc or function(value)
            A.SV()[field] = value
            A.RefreshAll()
        end
        if option.default == nil then option.default = A.defaults[field] end
        return option
    end

    function A.Switch(field, name, tooltip, disabled)
        return A.Option(field, { type = "checkbox", name = name, tooltip = tooltip, disabled = disabled })
    end

    function A.Slider(field, name, tooltip, low, high, step, disabled)
        return A.Option(field, { type = "slider", name = name, tooltip = tooltip, min = low, max = high, step = step, disabled = disabled })
    end

    function A.Choice(field, name, tooltip, names, values, disabled)
        return A.Option(field, { type = "dropdown", name = name, tooltip = tooltip, choices = names, choicesValues = values,
            disabled = disabled })
    end

    function A.Off(field) return function() return not A.SV()[field] end end

    function A.BoxOff(key) return A.Off(key .. "On") end

    function A.StayChoice(key)
        local field = key .. "Stay"
        local option = Roles.StayOption(o.slash, function() return A.SV()[field] end, function(stay)
            A.SV()[field] = stay
            A.RefreshAll()
        end)
        local Off = A.BoxOff(key)
        option.disabled = function() return Off() or not A.SV()[key .. "CombatOnly"] end
        return A.Option(field, option)
    end
    AddBoxOptions(A, o)

    -- "Move my boxes" and "Reset places".
    function A.PlaceButtons()
        return { type = "button", name = GetString(SI_LIBFURY_TOOL_MOVE), tooltip = GetString(SI_LIBFURY_TOOL_MOVE_TIP), width = "half",
                func = function() A.Theme.StartMoving(A.OpenSettings) end },
            { type = "button", name = GetString(SI_LIBFURY_TOOL_RESET_PLACES), width = "half", func = A.ResetPlaces,
                tooltip = A.resetTip }
    end

    -- "Where are you?": the text and a button for each step.
    function A.StepButtons()
        local group = { { type = "description", text = GetString(SI_LIBFURY_BH_KIT_NOTE) } }
        for index, step in ipairs(o.steps) do
            group[#group + 1] = { type = "button", name = step.name, tooltip = step.text, width = "full",
                func = function()
                    A.PickStep(index)
                    Roles.BattleHud.Kits.Ask(A, index)   -- as in Start here: the list first, then your yes
                end }
        end
        return group
    end

    -- The settings page: what A.SettingsPage() of the toolset returns, the chat and theme boxes, and
    -- the other Fury addons.
    function A.InitSettings()
        local LAM, T, id = LibAddonMenu2, A.Theme, A.name .. "_Settings"
        A.settingsPanel = LAM:RegisterAddonPanel(id, { type = "panel", name = A.title, author = "Furyous", version = A.version,
            displayName = "|c" .. T.HEX.VIOLET .. A.title .. "|r", registerForRefresh = true, registerForDefaults = true })
        local page = A.SettingsPage()
        for i, option in ipairs(page) do
            -- The first box: what changes every role toolset at once.
            if option.type == "submenu" or option.group then
                table.insert(page, i, A.RolesBox())
                break
            end
        end
        for _, option in ipairs(T.ChatOptions()) do page[#page + 1] = option end
        for _, option in ipairs(T.ThemeOptions()) do page[#page + 1] = option end
        page = T.Boxes(page)
        A.settingsWindow = BoxWindow(A, page)   -- with its big button first on the page
        T.MoreOptions(page)
        LAM:RegisterOptionControls(id, page)
        T.StylePanel(A.settingsPanel)
        A.settingsOptions = page
    end

    function A.OpenSettings()
        A.HideGuide()
        A.HidePage()
        A.settingsWindow:Show()
    end
end

-- What a step of Start here is made of.
local function AddWalkPieces(A, o, W, P)
    -- The settings page's own option for a saved field, as a copy. suggested = it always says
    -- (suggested); if not, it does when the step you picked has it.
    function W.Option(field, suggested)
        local option = ZO_ShallowTableCopy(A.WalkOption(field))
        if suggested then
            option.suggested = true
        elseif A.InAStep(field) then
            option.suggested = function() return A.StepSuggests(field) end
        end
        return option
    end

    function W.Text(id) return { type = "description", text = GetString(id) } end
    function W.Lines(...)
        local controls = {}
        for i = 1, select("#", ...) do controls[i] = W.Text((select(i, ...))) end
        return controls
    end
    function W.Step(title, intro, controls)
        return { title = GetString(title), intro = GetString(intro), controls = controls }
    end
    -- The first step.
    function W.Welcome(intro, controls)
        local step = W.Step(SI_LIBFURY_TOOL_WELCOME_TO, intro, controls)
        step.title = string.format(step.title, A.title)
        return step
    end
    function W.Add(controls, more)
        for _, control in ipairs(more) do controls[#controls + 1] = control end
        return controls
    end

    function W.Button(name, tip, fn)
        return { type = "button", name = GetString(name), tooltip = tip and GetString(tip), width = "half", func = fn }
    end
    -- A button that closes the guide and opens something else.
    function W.Leave(name, tip, fn)
        return W.Button(name, tip, function()
            P.walk:Hide()
            fn()
        end)
    end
    -- A button that needs the screen: fn(back) runs with the guide away, and back() brings it back on the
    -- same step. So does closing `window` (T.WalkAway). The first argument is not used any more.
    function W.Away(_, name, tip, fn, window)
        return W.Button(name, tip, function() A.Theme.WalkAway(P.walk, fn, window) end)
    end

    -- The switches of a box: on, its own ones, when it shows, and its size.
    function W.Box(key, ...)
        local controls = { W.Option(key .. "On") }
        for i = 1, select("#", ...) do controls[#controls + 1] = W.Option((select(i, ...))) end
        return W.Add(controls, W.BoxEnd(key))
    end
    function W.BoxEnd(key)
        return { W.Option(key .. "CombatOnly"), W.Option(key .. "Stay"), W.Option(key .. o.only, true), W.Option(key .. "Scale") }
    end
end

-- Start here: a walkthrough with the real switches in it, one part a step (T.SettingsWindow). A.Walk has
-- what a step is made of; A.WALK is { where, steps }: each of steps is a function that returns a step.
local function AddWalk(A, o)
    local P = {}
    local W = {}
    P.walk = nil
    A.Walk = W
    AddWalkPieces(A, o, W, P)

    -- "Where are you?": a button and a line for each of the three steps.
    function W.Where()
        local controls = {}
        for index, step in ipairs(o.steps) do
            controls[#controls + 1] = { type = "button", name = step.name, tooltip = step.text, width = "half",
                func = function() A.PickStep(index) end }
            controls[#controls + 1] = { type = "description", text = step.text }
        end
        return W.Step(A.WALK.where, SI_LIBFURY_TOOL_WALK_STEPS, controls)
    end

    -- "Place your boxes".
    function W.Move()
        local controls = {
            W.Away(W.Move, SI_LIBFURY_TOOL_MOVE, SI_LIBFURY_TOOL_MOVE_TIP, function(back) A.Theme.StartMoving(back) end),
            { type = "button", name = GetString(SI_LIBFURY_TOOL_RESET_PLACES), width = "half", func = A.ResetPlaces,
              tooltip = A.resetTip },
        }
        if Roles.Count() > 1 then controls[#controls + 1] = A.SamePlaces() end
        return W.Step(SI_LIBFURY_TOOL_WALK_MOVE_TITLE, SI_LIBFURY_TOOL_WALK_MOVE_INTRO, W.Add(controls,
            W.Lines(SI_LIBFURY_TOOL_WALK_MOVE_1, SI_LIBFURY_W_2_WHEN_YOU_ARE_HAPPY_CLICK, SI_LIBFURY_TOOL_WALK_MOVE_3)))
    end

    -- The last step's line: which parts are on.
    local function PartsOn()
        local parts = Roles.Parts()
        return { type = "description", text = function()
            local names = {}
            for _, part in ipairs(parts) do
                if A.SV()[part[1]] then names[#names + 1] = part[2] end
            end
            if #names == 0 then return GetString(SI_LIBFURY_TOOL_WALK_NONE) end
            return string.format(GetString(SI_LIBFURY_TOOL_WALK_COUNT), #names, #parts, table.concat(names, ", "))
        end }
    end
    local function WhatEach()
        local button = W.Leave(SI_LIBFURY_TOOL_WHAT_EACH, nil, function() A.ShowGuide() end)
        button.tooltip = string.format(GetString(SI_LIBFURY_TOOL_WHAT_EACH_TIP), o.slash)
        return button
    end
    -- The last step. note = the line at the bottom, text = the commands.
    function W.Done(note, text)
        return { title = GetString(SI_LIBFURY_TOOL_WALK_DONE), note = GetString(note), controls = { PartsOn(), WhatEach(), W.Text(text) } }
    end

    W.PartsOn, W.WhatEach = PartsOn, WhatEach

    -- The toolset's window closes first: every window is see-through, and its text showed in the guide.
    function A.ShowWalkthrough()
        A.SV().walkthroughPending = false
        A.HideGuide()
        A.HidePage()
        if not P.walk then
            local steps = {}
            for place, Step in ipairs(A.WALK.steps) do steps[place] = Step() end
            local title = string.format(GetString(SI_LIBFURY_TOOL_WALK_TITLE), A.title)
            P.walk = A.Theme.SettingsWindow(nil, { title = title, version = A.version, steps = steps, dots = A.WALK.dots,
                video = A.about.video })
        end
        P.walk:Show(1)
    end
end

-- The step "Share with your group". Always (suggested), but no kit turns it on: what leaves your game is your own click.
local function ShareStep(walk, guide)
    local switch = walk.Option("shareOn", true)
    switch.hint = SI_LIBFURY_ROLE_SHARE_HINT
    local why = guide.List(SI_LIBFURY_ROLE_SHARE_WHY_1, SI_LIBFURY_ROLE_SHARE_WHY_2, SI_LIBFURY_ROLE_SHARE_WHY_3)
    why.title = SI_LIBFURY_ROLE_SHARE_WHY
    local controls = { switch, why, guide.Know(SI_LIBFURY_ROLE_SHARE_KNOW) }
    if not Roles.Share.Ready() then
        controls[#controls + 1] = guide.Heads(SI_LIBFURY_ROLE_SHARE_MISSING)
    elseif not LibGroupCombatStats then
        controls[#controls + 1] = guide.Know(SI_LIBFURY_ROLE_SHARE_MORE)
    end
    return { title = SI_LIBFURY_SHARE_NAME, idea = SI_LIBFURY_ROLE_SHARE_IDEA, controls = controls }
end

local function Hint(button, hint)
    button.hint = hint
    return button
end

-- The list "In this guide you will" of a toolset, with the rotation bar as its third line.
local function WithRotation(will)
    local list = { unpack(will) }
    table.insert(list, math.min(3, #list + 1), SI_LIBFURY_ROLE_ROT_WILL)
    return list
end

-- The step "Rotation bar": its switch, how to read it, and the way to My skills.
local function RotationStep(A, walk, guide)
    local Rot = Roles.Rotation
    local function Marks()
        return string.format(GetString(SI_LIBFURY_ROLE_ROT_READ_3), GetString(SI_LIBFURY_ROT_SWAP_NOW),
            GetString(SI_LIBFURY_ROT_HEAVY_NOW), GetString(SI_LIBFURY_ROT_ATTACK_NOW))
    end
    local switch = walk.Option("rotOn")
    switch.hint, switch.recap = SI_LIBFURY_ROLE_ROT_HINT, SI_LIBFURY_ROT_TITLE
    local read = guide.List(SI_LIBFURY_ROLE_ROT_READ_1, SI_LIBFURY_ROLE_ROT_READ_2, Marks, SI_LIBFURY_ROLE_ROT_READ_4)
    read.title = SI_LIBFURY_ROLE_ROT_READ
    local skills = walk.Away(nil, SI_LIBFURY_ROT_WINDOW, SI_LIBFURY_ROT_OPEN_TIP, function() Rot.Show(A) end, Rot.Shown)
    skills.hint = SI_LIBFURY_ROLE_ROT_SKILLS
    return { title = SI_LIBFURY_ROT_TITLE, idea = SI_LIBFURY_ROLE_ROT_IDEA,
        controls = { switch, read, skills, guide.Know(SI_LIBFURY_ROLE_ROT_KNOW) } }
end

-- Start here in seven steps, the same in every role toolset. What differs comes in def: { title, idea, will = { ids },
-- where = id, whereMore = { { field, hint } }, fightsHint, fightsKnow (a Good to know box), test = { title, idea,
-- steps, hint }, done = { follow, open, again, settings } }.
local function AddGuideSteps(A, o)
    local W = A.Walk
    local G   -- T.Guide; the theme is made after this file ran

    -- The settings page's own switch, with its hint line. `short` = its name in the recap.
    local function Switch(field, hint, short)
        local option = W.Option(field)
        option.hint, option.recap = hint, short
        return option
    end
    -- "See them and place them": the boxes that are on, on the screen, ready to drag.
    function W.Place()
        local function Move(back) A.Theme.StartMoving(back) end
        return Hint(W.Away(nil, SI_LIBFURY_SH_PLACE, SI_LIBFURY_TOOL_MOVE_TIP, Move), SI_LIBFURY_SH_PLACE_HINT)
    end

    local function Page(name, tip, tab, hint)
        return Hint(W.Away(nil, name, tip, function() A.ShowPage(tab) end, function() return A.PageWindow() end), hint)
    end

    local function Where(def)
        local controls = {}
        for i, step in ipairs(o.steps) do
            controls[i] = { type = "button", name = step.name, hint = step.text, func = function()
                A.PickStep(i)
                Roles.BattleHud.Kits.Ask(A, i)
            end }
        end
        controls[#controls + 1] = G.Text(function()
            local step = A.Step()
            return string.format(GetString(SI_LIBFURY_SH_YOUR_PICK), step and step.name or GetString(SI_LIBFURY_SH_NONE_YET))
        end, "GOOD")
        for _, each in ipairs(def.whereMore or {}) do controls[#controls + 1] = Switch(each[1], each[2]) end
        local function Hud() A.ShowBattleHud() end
        local function HudWindow() return Roles.BattleHud.Window() end
        controls[#controls + 1] = Hint(W.Away(nil, SI_LIBFURY_BH_OPEN, SI_LIBFURY_BH_OPEN_TIP, Hud, HudWindow), SI_LIBFURY_ROLE_SH2_HUD)
        controls[#controls + 1] = G.Know(SI_LIBFURY_ROLE_SH2_KNOW_KIT)
        return { title = def.where, idea = SI_LIBFURY_ROLE_SH2_IDEA_KIT, controls = controls }
    end

    local function Fights(def)
        return { title = SI_LIBFURY_ROLE_SH5_TITLE, idea = SI_LIBFURY_ROLE_SH5_IDEA, controls = {
            Switch("fightsOn", SI_LIBFURY_ROLE_SH5_KEEP),
            Switch("fightsBossOnly", SI_LIBFURY_ROLE_SH5_BOSS),
            Switch("fightsOpen", SI_LIBFURY_ROLE_SH5_OPEN),
            Page(SI_LIBFURY_FIGHTS, o.fightsTip, "fights", def.fightsHint),
            def.fightsKnow and G.Know(def.fightsKnow) or nil,
        } }
    end

    local function Test(def)
        local function Cards() A.Test.ShowList() end
        local function CardsWindow() return A.Test.OpenWindow() end
        return { title = def.title, idea = def.idea, controls = {
            G.List(unpack(def.steps)),
            Page(o.test, o.testTip, "test", def.hint),
            Hint(W.Away(nil, SI_LIBFURY_MY_CARDS, nil, Cards, CardsWindow), SI_LIBFURY_MY_CARDS_TIP),
            G.Know(SI_LIBFURY_ROLE_SH6_KNOW),
        } }
    end

    local function Done(def, steps)
        local controls = { G.Recap(steps) }
        if Roles.Follow() then controls[#controls + 1] = G.Text(def.follow, "GOOD") end
        W.Add(controls, {
            G.Remember(def.open, def.again, SI_LIBFURY_SH_WANT_A_KEY),
            Hint(W.Leave(SI_LIBFURY_W_OPEN_THE_WINDOW, nil, function() A.ShowPage("overview") end), SI_LIBFURY_ROLE_SH7_WINDOW),
            Hint(W.WhatEach(), SI_LIBFURY_ROLE_SH7_WHAT_EACH),
            Hint(W.Leave(SI_LIBFURY_W_OPEN_SETTINGS, nil, function() A.OpenSettings() end), def.settings),
        })
        return { title = SI_LIBFURY_W_YOURE_SET, idea = SI_LIBFURY_SH_GOOD_WORK, controls = controls }
    end

    -- What A.WALK of a toolset is.
    function W.Guide(def)
        local steps = {}
        local function Add(Make) steps[#steps + 1] = Make end
        local made = {}   -- the finished steps before the last one, for its recap
        local function Keep(step)
            made[#made + 1] = step
            return step
        end
        Add(function()
            G = A.Theme.Guide
            return G.Welcome(def.title, def.idea, WithRotation(def.will), { G.Word(SI_LIBFURY_ROLE_SH1_BOX) })
        end)
        Add(function() return Keep(Where(def)) end)
        Add(function() return Keep(RotationStep(A, W, G)) end)
        Add(function() return Keep(Fights(def)) end)
        Add(function() return Keep(ShareStep(W, G)) end)
        Add(function() return Test(def.test) end)
        Add(function() return Done(def.done, made) end)
        return { where = def.where, steps = steps, dots = true }
    end
end

function Roles.Toolset(A, o)
    A.about, A.Skills = o, Roles.Skills
    AddLook(A)
    Roles.Hud(A, o)
    Roles.Places.Add(A, o)
    AddParts(A, o)
    AddRole(A, o)
    AddRule(A, o)
    AddSteps(A, o)
    AddGuide(A, o)
    AddFirstOpen(A, o)
    AddLoad(A, o)
    AddOptions(A, o)
    Roles.Options(A, o)
    Roles.Checks(A, o)
    Roles.AllBox(A, o)
    AddWalk(A, o)
    AddGuideSteps(A, o)
    Roles.HudSettings(A, o)
    Roles.HudParts(A, o)
end
