-- The settings page in the game's menu (LibAddonMenu): every feature in a box that opens and closes, sorted, and
-- the page's own title.

local L = LibFury
local Inner = L.inner
local Paint = Inner.Paint

local BOX_TIP = GetString(SI_LIBFURY_CLICK_TO_OPEN_OR_CLOSE_THIS)

local function PlainName(name)
    if type(name) == "function" then name = name() end
    return zo_strlower(L.Text.Plain(name))
end

local function StateName(name, state)
    return function()
        local on = state()
        if on == nil then return name end
        return string.format(GetString(on and SI_LIBFURY_BOX_NAME_ON or SI_LIBFURY_BOX_NAME_OFF), name)
    end
end

-- Sorts each run of boxes that sit next to each other, A to Z. Same names keep their order.
local function SortRun(list, i, j)
    local run = {}
    for k = i, j do run[#run + 1] = { option = list[k], key = PlainName(list[k].name), at = k } end
    table.sort(run, function(a, b)
        if a.key == b.key then return a.at < b.at end
        return a.key < b.key
    end)
    for k = i, j do list[k] = run[k - i + 1].option end
end

local function SortRuns(list)
    local i = 1
    while i <= #list do
        local j = i
        if list[i].type == "submenu" and not list[i].fixed then
            while list[j + 1] and list[j + 1].type == "submenu" and not list[j + 1].fixed do j = j + 1 end
            if j > i then SortRun(list, i, j) end
        end
        i = j + 1
    end
end

Inner.AddPart(function(T)
    -- Every feature sits in its own box (a LibAddonMenu submenu, closed at first), made from the option list's
    -- headers.
    function T.Boxes(options, keepOrder)
        local boxed, box, header = {}, nil, nil
        local function Close()
            if box and #box.controls == 0 then boxed[#boxed] = header end
            box = nil
        end
        for _, option in ipairs(options) do
            if option.type == "header" and option.group then
                -- A group heading. It stays a plain heading and splits the page: the boxes under it
                -- are sorted among themselves, up to the next group heading.
                Close()
                boxed[#boxed + 1] = option
            elseif option.type == "header" and not option.sub then
                Close()
                header = option
                box = { type = "submenu", name = option.name, controls = {}, fixed = option.fixed,
                        furyPlain = option.name, state = option.state,   -- for the settings window
                        furyRows = option.furyRows, furyRest = option.furyRest,
                        tooltip = string.format(GetString(SI_LIBFURY_CLICK_TO_SHOW_OR_HIDE_THE_SETTINGS), option.name)
                            .. (option.tip and (" " .. option.tip) or "") }
                if option.state then box.name = StateName(option.name, option.state) end
                boxed[#boxed + 1] = box
            elseif option.type == "submenu" then
                Close()
                if not option.tooltip then
                    option.tooltip = (type(option.name) ~= "string" or option.name:find("|", 1, true)) and BOX_TIP
                        or string.format(GetString(SI_LIBFURY_CLICK_TO_SHOW_OR_HIDE_THE_SETTINGS), option.name)
                end
                option.furyPlain = option.furyPlain or option.name
                if option.state then option.name = StateName(option.name, option.state) end
                boxed[#boxed + 1] = option
            elseif box then
                box.controls[#box.controls + 1] = option
            else
                boxed[#boxed + 1] = option
            end
        end
        Close()
        if not keepOrder then SortRuns(boxed) end
        return boxed
    end
end)

-- A list of ticks shows the names of the picks instead of how many there are.
local function NamePicks(option, text, drop)
    function drop:RefreshSelectedItemText()
        local picked, names = {}, {}
        -- Nothing is picked while the list is being made (the game refreshes the text before it has its picks).
        for _, item in ipairs(self:GetSelectedItemData() or {}) do picked[item.name] = true end
        for _, choice in ipairs(option.choices) do
            if picked[choice] then names[#names + 1] = choice end
        end
        text:SetText(#names > 0 and table.concat(names, ", ") or option.multiSelectNoSelectionText)
    end
end

-- A list of ticks already shows the saved picks.
local function ShowsSaved(option, drop)
    local saved = {}
    for _, value in ipairs(option.getFunc() or {}) do saved[value] = true end
    for _, item in ipairs(drop:GetSelectedItemData()) do
        local value = item.value or item.name
        if not saved[value] then return false end
        saved[value] = nil
    end
    return next(saved) == nil
end

-- LibAddonMenu sets every list again after each change, and the game closes an open list then: you had to open
-- it for every tick. Nothing is set again while it is right already.
local function KeepOpen(control)
    local option, drop = control.data, control.dropdown
    local Update, Enable = control.UpdateValue, drop.SetEnabled
    local off = option.disabled
    if type(off) == "function" then off = off() end
    local enabled = not off
    function control.UpdateValue(list, toDefault, value)
        if not toDefault and value == nil and ShowsSaved(option, drop) then return end
        Update(list, toDefault, value)
    end
    function drop.SetEnabled(list, on)
        if on == enabled then return end
        enabled = on
        Enable(list, on)
    end
end

-- The lists of ticks on LibAddonMenu's page. option.roleList: a list of the three roles is short enough to
-- show its names there too.
local function StyleLists(panel)
    for _, control in ipairs(panel.controlsToRefresh or {}) do
        local option, drop = control.data, control.dropdown
        if option and option.multiSelect == true and drop then
            KeepOpen(control)
            if option.roleList and drop.m_selectedItemText then
                NamePicks(option, drop.m_selectedItemText, drop)
                drop:RefreshSelectedItemText()
            end
        end
    end
end

Inner.NamePicks, Inner.ShowsSaved = NamePicks, ShowsSaved

Inner.AddPart(function(T, K)
    local MENU_NAME, GLYPH = K.MENU_NAME, K.GLYPH

    -- A drop-down that leads to the other Fury addons' settings.
    function T.AddonSwitch(name, parent, before, min)
        local button = T.DropDown(name, parent)
        button:SetHeight(28)
        function button.Fill()
            local choices = {}
            for _, entry in ipairs(L:Installed()) do
                if entry.settings then choices[#choices + 1] = { id = entry.name, label = entry.chat } end
            end
            button:SetHidden(#choices < 2)
            T.SetDrop(button, { choices = choices, value = MENU_NAME, min = min or 200,
                tip = GetString(SI_LIBFURY_SWITCH_TIP),
                onPick = function(id)
                    if id == MENU_NAME then return end
                    for _, entry in ipairs(L.all) do
                        if entry.name == id and entry.settings then
                            if before then before() end
                            entry.settings()
                            return
                        end
                    end
                end })
        end
        button.Fill()
        return button
    end

    -- The settings page's own title: the addon's glyph in violet and its name in the same Prose
    -- Antique as the windows. Call it with the panel LibAddonMenu's RegisterAddonPanel returned.
    function T.StylePanel(panel)
        CALLBACK_MANAGER:RegisterCallback("LAM-PanelControlsCreated", function(created)
            if created ~= panel or panel.furyStyled or not panel.label then return end
            panel.furyStyled = true
            StyleLists(panel)
            L.PageSearch(T, panel)
            -- The other Fury addons' settings, one click away, right of the title
            local switch = T.AddonSwitch(panel:GetName() .. "FurySwitch", panel)
            -- It sits on the Author / Version line under the title, which is short.
            local y = 32
            if panel.info then
                local top = panel.info:GetTop() - panel:GetTop() - 5
                if top > 10 and top < 80 then y = top end
            end
            switch:SetAnchor(TOPRIGHT, panel, TOPRIGHT, -28, y)
            switch:SetDrawLayer(DL_CONTROLS)
            -- LibAddonMenu warns about handlers set on its panels: use its callback instead.
            CALLBACK_MANAGER:RegisterCallback("LAM-PanelOpened", function(opened)
                if opened == panel then switch.Fill() end
            end)
            -- The title keeps the place LibAddonMenu gave it (the whole page hangs off it, so moving
            -- it pushed the boxes past the right edge); the glyph sits right after its text.
            panel.label:SetFont(T.FONT_TITLE)
            local glyph = WINDOW_MANAGER:CreateControl(panel:GetName() .. "FuryGlyph", panel, CT_TEXTURE)
            glyph:SetTexture(GLYPH)
            glyph:SetDimensions(30, 30)
            glyph:SetDrawLayer(DL_CONTROLS)
            Paint(glyph, T.VIOLET)
            glyph:SetAnchor(LEFT, panel.label, LEFT, panel.label:GetTextWidth() + 10, 0)
        end)
        -- Box names with on/off redraw when the page is refreshed (a setting changed).
        CALLBACK_MANAGER:RegisterCallback("LAM-RefreshPanel", function(refreshed)
            if refreshed ~= panel or not panel.controlsToRefresh then return end
            for _, control in ipairs(panel.controlsToRefresh) do
                local data = control.data
                if data and data.type == "submenu" and type(data.name) == "function" and control.label then
                    control.label:SetText(data.name())
                end
            end
        end)
    end
end)
