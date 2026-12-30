-- Start here guides: the parts a guide's steps are made of, where a new player is in it, and T.WalkAway, which puts
-- a guide away and brings it back.

local L = LibFury
local Inner = L.inner
local Value = Inner.Settings.Value

local WALK_BACK_MS = 100

local function OnGameScreen()
    local scene = SCENE_MANAGER:GetCurrentScene()
    return scene == HUD_SCENE or scene == HUD_UI_SCENE
end

Inner.AddPart(function(T)
    -- Puts a guide away, runs open(back) and brings the guide back on the same step: when back() is called,
    -- or when `window` (a window, or a function that returns the one that is open) closes. Opening the guide by hand meanwhile
    -- ends the wait.
    function T.WalkAway(sw, open, window)
        local step, away = sw.index, {}
        sw.away = away
        sw:Hide()
        local function Back()
            if sw.away == away then sw:Show(step) end
        end
        open(Back)
        local Watch
        -- Asked again when it closes: a list may have opened a card in a window of its own.
        local function Closed()
            local win = Value(window)
            if not win:IsHidden() then return Watch(win) end
            if OnGameScreen() then
                Back()
            elseif sw.away == away then
                sw.away = nil   -- the player went to another screen: the guide stays closed
            end
        end
        -- A moment later: the game is still closing the window when it tells us.
        function Watch(win)
            win:SetHandler("OnEffectivelyHidden", function() zo_callLater(Closed, WALK_BACK_MS) end, "FuryWalkAway")
        end
        if window then
            Watch(Value(window))
            zo_callLater(Closed, 3 * WALK_BACK_MS)   -- it did not open
        end
    end
end)

Inner.AddPart(function(T)
    -- Where a new player is in the guide: T.saved.furyGuide = { step, steps, title }, from the install until the last
    -- step or "I know my way around". Everyone else has none, and nothing is bright for them.
    local draws = {}
    local function Changed()
        for _, draw in ipairs(draws) do draw() end
    end

    -- draw() runs now and whenever the player gets on with the guide.
    function T.OnGuide(draw)
        draws[#draws + 1] = draw
        draw()
    end

    -- For an addon with a guide, once its saved settings are there. isNew: installed just now.
    function T.KeepGuide(isNew)
        T.hasGuide = true
        if isNew then T.saved.furyGuide = { step = 1 } end
        Changed()
    end

    -- The guide the player is not done with yet, or nil.
    function T.OpenGuide()
        return T.hasGuide and T.saved.furyGuide or nil
    end

    function T.GuideDone()
        T.saved.furyGuide = nil
        Changed()
    end

    -- The guide shows step `index` of `steps`. The last one ends it.
    function T.GuideStep(index, steps, title)
        local open = T.OpenGuide()
        if not open then return end
        if index == steps then return T.GuideDone() end
        open.step, open.steps, open.title = index, steps, title
        Changed()
    end

    -- A Start here button in a title bar: bright with a soft light until the player is done with the guide.
    -- While it is, it stays wide enough for "Continue: step 2 of 7", so nothing beside it has to move.
    local function Widest(button)
        button:SetWidth(400)
        return zo_max(110, zo_ceil(T.TextWidth(button:GetLabelControl(), GetString(SI_LIBFURY_START_HERE))),
            zo_ceil(T.TextWidth(button:GetLabelControl(), string.format(GetString(SI_LIBFURY_NEW_CONTINUE_STEP), 8, 8)))) + 26
    end

    function T.KeepStart(button)
        local width, bright = button:GetWidth(), false
        T.OnGuide(function()
            local open = T.OpenGuide()
            if bright ~= (open ~= nil) then
                bright = open ~= nil
                T.SkinButton(button, bright and "main" or "normal")
                if bright and T.ESO then button:SetNormalFontColor(T.WARN:UnpackRGBA()) end
                button:SetWidth(bright and Widest(button) or width)
                T.Glow(button, bright, T.ESO and T.WARN or T.VIOLET, true)
            end
            local text = GetString(SI_LIBFURY_START_HERE)
            if open and open.step > 1 then
                text = string.format(GetString(SI_LIBFURY_NEW_CONTINUE_STEP), open.step, open.steps)
            end
            button:SetText(text)
        end)
    end
end)

-- For a look at what a new player sees: every Fury addon's guide starts over. Nothing calls it, it is typed:
-- /script LibFury:NewGuides()
function L:NewGuides()
    for _, T in ipairs(L.themes) do
        if T.hasGuide then T.KeepGuide(true) end
    end
end

Inner.AddPart(function(T)
    -- What a Start here guide is made of. Every text may be a string, a string id or a function.
    -- A guide with these parts sets opts.dots = true.
    local Guide = {}
    T.Guide = Guide

    function Guide.Text(text, color) return { type = "description", text = text, color = color } end

    -- The numbered lines "1. ...", "2. ...".
    function Guide.List(...)
        local lines = { ... }
        for i, line in ipairs(lines) do lines[i] = string.format("%d. %s", i, Value(line)) end
        return Guide.Text(table.concat(lines, "\n"), "TEXT")
    end

    -- The three kinds of note box: a new word, good to know, heads up.
    local function Note(title, box, text) return { type = "description", title = title, box = box, text = text } end
    function Guide.Word(text) return Note(SI_LIBFURY_SH_NEW_WORD, "accent", text) end
    function Guide.Know(text) return Note(SI_LIBFURY_SH_GOOD_TO_KNOW, true, text) end
    function Guide.Heads(text) return Note(SI_LIBFURY_SH_HEADS_UP, "warn", text) end

    function Guide.Remember(...)
        local list = Guide.List(...)
        list.title = SI_LIBFURY_SH_REMEMBER
        return list
    end

    -- The first step: "In this guide you will:" with the numbered list `will`, then the controls in `more`.
    function Guide.Welcome(title, idea, will, more)
        local controls = { Guide.Text(SI_LIBFURY_SH_YOU_WILL), Guide.List(unpack(will)) }
        for _, control in ipairs(more or {}) do controls[#controls + 1] = control end
        return { title = title, idea = idea, note = SI_LIBFURY_SH_WELCOME_NOTE, controls = controls }
    end

    -- The recap of the last step: every check box of these steps. A check box with recap = false stays out;
    -- recap = a text is a shorter name for it.
    function Guide.Recap(steps)
        local options = {}
        for _, step in ipairs(steps) do
            for _, control in ipairs(step.controls) do
                if control.type == "checkbox" and control.recap ~= false then
                    options[#options + 1] = control
                end
            end
        end
        return { type = "recap", rows = function()
            local rows = {}
            for i, option in ipairs(options) do
                rows[i] = { label = option.recap or option.name, on = option.getFunc() == true }
            end
            return rows
        end }
    end
end)
