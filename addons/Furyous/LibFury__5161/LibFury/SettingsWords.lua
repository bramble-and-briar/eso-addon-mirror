-- The settings window, part 1: what an option list says. Reads names, tips and searchable words out of the same
-- list LibAddonMenu shows.

local L = LibFury
local S = {}   -- shared by the Settings files
L.inner.Settings = S

S.WINDOW_W, S.WINDOW_H, S.MENU_W, S.PAD = 900, 660, 250, 18   -- the settings window
S.GUIDE_W, S.GUIDE_H = 760, 640                               -- the walkthrough window

local function Value(x)
    if type(x) == "function" then return x() end
    if type(x) == "number" then return GetString(x) end
    return x
end

local function Plain(text) return L.Text.Plain(text) end

-- The words a search looks through, for one control and everything inside it.
local function Words(option, out)
    out[#out + 1] = Plain(Value(option.name))
    out[#out + 1] = Plain(Value(option.tooltip))
    out[#out + 1] = Plain(Value(option.text))
    out[#out + 1] = Plain(Value(option.title))
    if option.choices then
        for _, choice in ipairs(Value(option.choices) or {}) do out[#out + 1] = Plain(choice) end
    end
    for _, inner in ipairs(option.controls or {}) do Words(inner, out) end
    return out
end

L.inner.AddPart(function(T)
    function T.OptionWords(option) return table.concat(Words(option, {}), "\n") end
end)

-- Splits the option list into menu entries: each box is one, and a plain heading starts one
-- that runs up to the next box or heading. What comes before the first box is left out (the
-- window has its own Start here button).
local function Entries(options, opts)
    local list, current = {}, nil
    local about = opts.about or {}
    if opts.overview then
        list[1] = { title = GetString(SI_COMPANION_MENU_OVERVIEW_TITLE), controls = {}, overview = opts.overview }
    end
    for _, option in ipairs(options) do
        if option.type == "submenu" then
            current = nil
            list[#list + 1] = { title = Plain(Value(option.furyPlain or option.name)), state = option.state,
                                controls = option.controls or {} }
        elseif option.type == "header" and option.group then
            -- A group heading is a small label in the menu, not a page.
            current = nil
            list[#list + 1] = { title = Plain(Value(option.name)), group = true, controls = {} }
        elseif option.type == "header" and not option.sub then
            current = { title = Plain(Value(option.name)), state = option.state, controls = {} }
            list[#list + 1] = current
        elseif current then
            current.controls[#current.controls + 1] = option
        end
    end
    for _, entry in ipairs(list) do
        entry.about = entry.about or about[entry.title]
        local words = Words({ controls = entry.controls }, {})
        local guide = entry.about or (entry.overview and entry.overview.sections) or {}
        if entry.overview then words[#words + 1] = entry.overview.intro or "" end
        for _, section in ipairs(guide) do
            words[#words + 1] = section.title or ""
            for _, line in ipairs(section.lines or {}) do words[#words + 1] = line end
        end
        entry.words = zo_strlower(entry.title .. " " .. table.concat(words, " "))
    end
    return list
end

-- Option.suggested may be a function, asked each time the row is shown, so a walkthrough can mark
-- other switches after the player picks where they are.
local function Suggested(option)
    local suggested = option.suggested
    if type(suggested) == "function" then return suggested() end
    return suggested
end

local function TipOf(option, inWalk)
    local name, text = Plain(Value(option.name)), Value(option.tooltip)
    local extra = {}
    if text and text ~= "" then extra[#extra + 1] = text end
    -- A walkthrough's suggestion. It is only a word: the switch stays as it is until you click it
    -- yourself.
    if inWalk and Suggested(option) then
        extra[#extra + 1] = GetString(SI_LIBFURY_SUGGESTED_FOR_A_FIRST_SETUP_IT)
    end
    local warning = Value(option.warning)
    if warning and warning ~= "" then
        extra[#extra + 1] = string.format(GetString(SI_LIBFURY_NOTE_WARNING), warning)
    end
    if option.requiresReload then extra[#extra + 1] = GetString(SI_LIBFURY_NEEDS_A_UI_RELOAD_TO_TAKE) end
    if #extra == 0 then return nil end
    if name == "" then return table.concat(extra, "\n") end
    return { title = name, text = table.concat(extra, "\n") }
end

local function Off(option)
    return Value(option.disabled) == true
end

-- The addon's intro video: the last button of a guide's first and last step.
local function AddVideo(steps, url)
    for _, step in ipairs({ steps[1], steps[#steps] }) do
        step.controls[#step.controls + 1] = { type = "button", name = GetString(SI_LIBFURY_SH_VIDEO),
            hint = SI_LIBFURY_SH_VIDEO_HINT, func = function() RequestOpenUnsafeURL(url) end }
    end
end

-- The website: the last button of a guide's last step.
local function AddSite(steps, T)
    local last = steps[#steps]
    last.controls = last.controls or {}
    last.controls[#last.controls + 1] = { type = "button", name = GetString(SI_LIBFURY_SITE),
        hint = SI_LIBFURY_SITE_TIP, func = T.OpenSite }
end

S.Value, S.Plain, S.Entries, S.Suggested, S.TipOf, S.Off, S.AddVideo = Value, Plain, Entries, Suggested, TipOf, Off, AddVideo
S.AddSite, S.Words = AddSite, Words
