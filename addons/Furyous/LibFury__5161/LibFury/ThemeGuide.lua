-- Start here guides: the parts a guide's steps are made of, and T.WalkAway, which puts a guide away and brings it
-- back.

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
