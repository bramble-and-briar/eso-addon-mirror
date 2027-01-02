-- The settings pages: the search box on every Fury addon's page, then the parts of a role toolset's page that every
-- role has (the buttons at the top, "Where are you?", a box per part, Fights and Places).

local L = LibFury
local Roles = L.Roles

-- The search box on a settings page.
local ROW_GAP = 15   -- LibAddonMenu's own space between two rows

-- LibAddonMenu lists the controls it made in panel.controlsToRefresh, all but these two kinds.
local UNLISTED = { divider = true, texture = true }

local function Listed(options)
    local count = 0
    for _, option in ipairs(options or {}) do
        if not UNLISTED[option.type] then count = count + 1 end
    end
    return count
end

local function AddRow(T, rows, control)
    local option, last = control.data, rows[#rows]
    local _, _, above = control:GetAnchor(0)
    if above and above.data and UNLISTED[above.data.type] then
        rows[#rows + 1] = { control = above, words = "" }
    end
    if option.type == "submenu" then
        rows[#rows + 1] = { control = control, words = zo_strlower(T.OptionWords({ name = option.furyPlain or option.name })),
            inner = {} }
        return
    end
    local words = zo_strlower(T.OptionWords(option))
    -- Two half-width options side by side sit in one holder and stay together: this is the right one.
    if control.lineControl and last then
        last.control, last.words = control:GetParent(), last.words .. "\n" .. words
        return
    end
    rows[#rows + 1] = { control = control, words = words, heading = option.type == "header" }
end

-- The list holds the page's own rows first, then what is in each box, box by box. The game can't be asked for the rows
-- (GetChild): a page has empty child slots where LibAddonMenu moved an option into a holder.
local function ReadRows(T, panel)
    local list = panel.controlsToRefresh
    local own = #list
    for _, control in ipairs(list) do own = own - Listed(control.data.controls) end
    local rows, boxes, at = {}, {}, 0
    local function Take(count, into)
        for i = at + 1, at + count do
            AddRow(T, into, list[i])
            if into[#into].inner then boxes[#boxes + 1] = into[#into] end
        end
        at = at + count
    end
    Take(own, rows)
    for _, box in ipairs(boxes) do Take(Listed(box.control.data.controls), box.inner) end
    return rows
end

local function OpenBox(row, open)
    local box = row.control
    if box.open == open or box.disabled then return end
    box.open, row.opened = open, open
    if open then box.animation:PlayFromStart() else box.animation:PlayFromEnd() end
end

-- A hidden row still counts for the height of its box unless it is taken out.
local function PlaceRows(rows)
    local last
    for _, row in ipairs(rows) do
        local control = row.control
        control:SetHidden(not row.show)
        control:SetExcludeFromResizeToFitExtents(not row.show)
        control:ClearAnchors()
        if row.show and last then
            control:SetAnchor(TOPLEFT, last, BOTTOMLEFT, 0, ROW_GAP)
        else
            control:SetAnchor(TOPLEFT)
        end
        if row.show then last = control end
    end
end

-- Shows the rows that hold the text; "" shows them all. A box found by its name keeps all its options, a box found by
-- its options opens with only those. A heading shows with the first row found under it.
local function FilterRows(rows, text)
    local found, heading = false, nil
    for _, row in ipairs(rows) do
        row.show = text == "" or (not row.heading and zo_plainstrfind(row.words, text))
        if row.heading then heading = row end
        if row.inner then
            local inside = FilterRows(row.inner, row.show and "" or text)
            if not row.show and inside then
                row.show = true
                OpenBox(row, true)
            elseif row.opened then   -- by an earlier search, not by you
                OpenBox(row, false)
            end
        end
        if row.show and not row.heading then
            found = true
            if heading then heading.show = true end
        end
    end
    PlaceRows(rows)
    return found
end

-- LibAddonMenu's own search box, on the left, looks for addons; this one looks through the page.
function L.PageSearch(T, panel)
    local name = panel:GetName() .. "FurySearch"
    local rows, none
    local search = T.SearchBox(name, panel, panel:GetWidth() - 60, GetString(SI_LIBFURY_SEARCH_SETTINGS), function(typed)
        local text = zo_strlower(zo_strtrim(typed))
        if text == "" and not rows then return end
        rows = rows or ReadRows(T, panel)
        none:SetHidden(FilterRows(rows, text))
        ZO_Scroll_ResetToTop(panel.container)
        if text == "" then rows = nil end
    end, GetString(SI_LIBFURY_TYPE_A_WORD_TO_KEEP_ONLY))
    search:SetAnchor(TOPLEFT, panel.info or panel.label, BOTTOMLEFT, 0, 12)
    panel.container:ClearAnchors()
    panel.container:SetAnchor(TOPLEFT, search, BOTTOMLEFT, 0, 12)
    panel.container:SetAnchor(BOTTOMRIGHT, panel, BOTTOMRIGHT, -3, -3)
    none = WINDOW_MANAGER:CreateControl(name .. "None", panel, CT_LABEL)
    none:SetFont(T.FONT_BODY)
    none:SetColor(T.MUTED:UnpackRGBA())
    none:SetText(GetString(SI_LIBFURY_NOTHING_FOUND_ESC_CLEARS_THE_SEARCH))
    none:SetAnchor(TOPLEFT, panel.container, TOPLEFT, 0, 0)
    none:SetHidden(true)
    -- The page is whole again the next time it opens.
    CALLBACK_MANAGER:RegisterCallback("LAM-PanelClosed", function(closed)
        if closed == panel then search.edit:SetText("") end
    end)
end

function Roles.Options(A, o)
    local function Button(name, tip, onClick)
        return { type = "button", name = GetString(name), tooltip = tip, width = "half", func = onClick }
    end

    -- The start of the page: what the addon does, then the buttons.
    function A.TopOptions(intro)
        local move, reset = A.PlaceButtons()
        return { type = "description", text = GetString(intro) },
            { type = "button", name = GetString(SI_LIBFURY_BH_OPEN), tooltip = GetString(SI_LIBFURY_BH_OPEN_TIP), width = "full",
              func = function() A.ShowBattleHud() end },
            { type = "description", text = GetString(SI_LIBFURY_BH_MOVED) },
            Button(SI_LIBFURY_START_HERE, string.format(GetString(SI_LIBFURY_START_HERE_TIP), A.title), function() A.ShowWalkthrough() end),
            Button(SI_LIBFURY_FIGHTS, GetString(o.fightsTip), function() A.ShowPage("fights") end),
            move, reset,
            Button(o.test, GetString(o.testTip), function() A.ShowPage("test") end)
    end

    -- "Where are you as a healer?", first on the page. more = an option of the toolset's own.
    function A.StepsBox(more)
        local steps = A.StepButtons()
        steps[#steps + 1] = more
        return A.OptionBox(GetString(A.WALK.where), GetString(SI_LIBFURY_BH_KIT_NOTE), { steps }, nil, true)
    end

    -- Fights. shows and opens = more options for its two groups; the rest = more groups.
    function A.FightsBox(shows, opens, ...)
        local off = A.Off("fightsOn")
        local first = { heading = GetString(SI_LIBFURY_WHAT_IT_SHOWS),
            A.Switch("fightsOn", GetString(SI_LIBFURY_KEEP_FIGHTS), GetString(SI_LIBFURY_KEEP_FIGHTS_TIP)),
            A.Fights.PartsOption(),
            A.Switch("fightsBossOnly", GetString(SI_LIBFURY_BOSS_ONLY), GetString(SI_LIBFURY_BOSS_ONLY_TIP), off),
            A.RoleSwitch("fights", off, SI_LIBFURY_FIGHTS_ONLY_TIP),
            A.Slider("fightsMinSeconds", GetString(SI_LIBFURY_MIN_SECONDS), GetString(SI_LIBFURY_MIN_SECONDS_TIP), 5, 120, 5, off),
            A.Slider("fightsMax", GetString(SI_LIBFURY_MOST_FIGHTS), GetString(SI_LIBFURY_MOST_FIGHTS_TIP), 1, 30, 1, off) }
        for _, option in ipairs(shows or {}) do first[#first + 1] = option end
        local after = { heading = GetString(SI_LIBFURY_TOOL_WHEN),
            A.Switch("fightsOpen", GetString(SI_LIBFURY_OPEN_AFTER), GetString(SI_LIBFURY_OPEN_AFTER_TIP), off) }
        A.AddLogSwitches(after)
        for _, option in ipairs(opens or {}) do after[#after + 1] = option end
        local clean = Button(SI_LIBFURY_W_DELETE_ALL_FIGHTS, GetString(SI_LIBFURY_DELETE_FIGHTS_TIP), function()
            A.SV().fights = {}
            A.RefreshPage("fights")
        end)
        clean.isDangerous, clean.warning = true, clean.tooltip
        after[#after + 1] = clean
        return A.OptionBox(GetString(SI_LIBFURY_FIGHTS), GetString(o.fightsTip), { first, after, ... }, "fightsOn")
    end

    -- "Show players as": the names of others in this toolset's windows.
    function A.NamesOption()
        return A.Choice("namesAs", GetString(SI_LIBFURY_SHOW_PLAYERS_AS), GetString(SI_LIBFURY_SHOW_PLAYERS_AS_TIP),
            { GetString(SI_LIBFURY_AT_ACCOUNT), GetString(SI_LIBFURY_CHARACTER) }, { "account", "character" })
    end

    function A.PlacesBox()
        return A.OptionBox(GetString(SI_LIBFURY_PLACES), GetString(SI_LIBFURY_PLACES_TIP), { { A.PlaceButtons() }, A.BoxLook({ o.key }) })
    end
    function A.CharactersBox()
        return A.OptionBox(GetString(SI_LIBFURY_W_CHARACTERS), GetString(SI_LIBFURY_CHAR_BOX_TIP), { A.chars.Controls() })
    end

    -- The whole page. more = an option of the toolset's own in "Where are you?"; the rest = its own boxes. The boxes
    -- of the HUD are not on it: Battle HUD shows their options (A.hudBoxes, in the order of the pieces).
    function A.PageOptions(intro, more, ...)
        local page = { A.TopOptions(intro) }
        local boxes = { A.StepsBox(more), A.CharactersBox(), A.PlacesBox(), Roles.Share.Box(A), ... }
        A.hudBoxes = A.HudBoxes()
        for _, box in ipairs(boxes) do page[#page + 1] = box end
        return page
    end
end
