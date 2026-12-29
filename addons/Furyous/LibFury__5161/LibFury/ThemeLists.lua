-- Lists: one way to filter, search, sort and pick rows in every Fury list.

local L = LibFury
local Inner = L.inner
local Paint, TextWidth = Inner.Paint, Inner.TextWidth

local PICK_ON = "|t16:16:EsoUI/Art/Buttons/checkbox_checked.dds|t "
local PICK_OFF = "|t16:16:EsoUI/Art/Buttons/checkbox_unchecked.dds|t "

Inner.AddPart(function(T)
    T.ARROW = "  |t14:14:EsoUI/Art/Miscellaneous/list_sortDown.dds|t"
    T.SORT_DOWN = " |t14:14:EsoUI/Art/Miscellaneous/list_sortDown.dds:inheritcolor|t"
    T.SORT_UP = " |t14:14:EsoUI/Art/Miscellaneous/list_sortUp.dds:inheritcolor|t"
    T.MULTI_HINT = GetString(SI_LIBFURY_TICK_AS_MANY_AS_YOU_LIKE)

    -- A menu line: a ticked box in front of the pick, an empty one in front of the others.
    function T.Pick(label, chosen)
        if chosen then return PICK_ON .. "|c" .. T.HEX.VIOLET .. label .. "|r" end
        return PICK_OFF .. label
    end

    -- Is `id` shown under this pick? value = nil or allId (everything), one id, or a set of ids.
    function T.IsPicked(value, id, allId)
        if type(value) == "table" then return value[id] == true end
        return value == nil or value == allId or value == id
    end

    -- Is anything picked other than "All"?
    function T.HasPick(value, allId)
        if type(value) == "table" then return next(value) ~= nil end
        return value ~= nil and value ~= allId
    end

    -- The pick after a click on `id` in a menu that takes several ticks. "All" clears the rest,
    -- and unticking the last one goes back to "All".
    function T.TogglePick(value, id, allId)
        if id == allId then return allId end
        local set = {}
        if type(value) == "table" then
            for key in pairs(value) do set[key] = true end
        elseif value ~= nil and value ~= allId then
            set[value] = true
        end
        if set[id] then set[id] = nil else set[id] = true end
        if next(set) == nil then return allId end
        return set
    end

    -- Drops picks that are no longer offered (a guild you left). Nothing left means "All".
    function T.CleanPick(choices, value, allId)
        if type(value) ~= "table" then
            for _, c in ipairs(choices) do if c.id == value then return value end end
            return allId
        end
        local set = {}
        for _, c in ipairs(choices) do
            if c.id ~= allId and value[c.id] then set[c.id] = true end
        end
        if next(set) == nil then return allId end
        return set
    end
end)

Inner.AddPart(function(T)
    -- A to Z by label, with the choice whose id is allId kept first.
    function T.SortChoices(choices, allId)
        table.sort(choices, function(a, b)
            if (a.id == allId) ~= (b.id == allId) then return a.id == allId end
            return zo_strlower(a.label) < zo_strlower(b.label)
        end)
        return choices
    end

    -- What the button says after its label: the pick, "A, B" for two, "3 picked" for more.
    function T.PickText(choices, value, allId)
        local names, first = {}, nil
        for _, c in ipairs(choices) do
            if c.id == allId then first = c.label end
            if type(value) == "table" then
                if value[c.id] and c.id ~= allId then names[#names + 1] = c.label end
            elseif c.id == value and c.id ~= allId then
                names[#names + 1] = c.label
            end
        end
        if #names == 0 then return first or (choices[1] and choices[1].label) or "" end
        if #names <= 2 then return table.concat(names, ", ") end
        return string.format(GetString(SI_LIBFURY_PICKED), #names)
    end

    -- Opens the menu under `anchor`. opts.allId: the "All" choice (default: the first one).
    -- onPick(value) gets the id, or for opts.multi the new pick.
    function T.ShowChoices(anchor, choices, value, onPick, opts)
        opts = opts or {}
        local allId = opts.allId
        if allId == nil and choices[1] then allId = choices[1].id end
        ClearMenu()
        if not opts.multi then
            for _, c in ipairs(choices) do
                local chosen
                if c.id == allId then
                    chosen = not T.HasPick(value, allId)
                elseif type(value) == "table" then
                    chosen = value[c.id] == true
                else
                    chosen = value == c.id
                end
                AddMenuItem(T.Pick(c.text or c.label, chosen), function() onPick(c.id) end)
            end
            ShowMenu(anchor)
            return
        end
        local boxes = {}          -- choice id -> its check box in the open menu
        local setting = true      -- true while this code sets boxes itself (not a click)
        local function Ticked(id)
            if id == allId then return not T.HasPick(value, allId) end
            if type(value) == "table" then return value[id] == true end
            return value == id
        end
        local function Sync()
            setting = true
            for id, box in pairs(boxes) do ZO_CheckButton_SetCheckState(box, Ticked(id)) end
            setting = false
        end
        for _, c in ipairs(choices) do
            local index = AddMenuItem(c.text or c.label, function()
                if setting then return end
                if c.id == allId then
                    value = allId
                else
                    value = T.TogglePick(value, c.id, allId)
                end
                Sync()
                onPick(value)
            end, MENU_ADD_OPTION_CHECKBOX)
            local entry = ZO_Menu.items[index]
            if entry and entry.checkbox then boxes[c.id] = entry.checkbox end
        end
        Sync()
        ShowMenu(anchor)
    end
end)

Inner.AddPart(function(T)
    local HideTip = T.HideTip

    -- A button as wide as its text (plus room each side), never narrower than `min`.
    function T.FitButton(button, min)
        -- The text is measured on its own (GetStringWidth), not as it is drawn now. A button narrower
        -- than its text draws the text cut off, and GetTextWidth then answers with the cut width
        -- ("Copy for Dis").
        local label = button:GetLabelControl()
        local width = 0
        if label then
            local icons = 0
            local text = tostring(label:GetText() or ""):gsub("|c%x%x%x%x%x%x", ""):gsub("|r", "")
            text = text:gsub("|t(%d+):[^|]*|t", function(size) icons = icons + tonumber(size); return "" end)
            -- The measured text in UI units, like everything it is added to. In pixels the button came
            -- out up to twice too wide on 1440p and 4K screens and too narrow at a small UI scale.
            width = math.max(TextWidth(label, text) + icons, label:GetTextWidth()) + 28
        end
        width = math.ceil(math.max(min or 80, width))
        button:SetWidth(width)
        return width
    end

    -- A drop-down button. Fill it (again, on every redraw) with T.SetDrop.
    function T.DropDown(name, parent)
        local button = T.Button(name, parent, "", function(self)
            local d = self.furyDrop
            if d and d.choices and #d.choices > 0 then
                HideTip()
                T.ShowChoices(self, d.choices, d.value, d.onPick, d)
            end
        end)
        T.Tip(button, function()
            local d = button.furyDrop
            if not d then return nil end
            if d.multi then return (d.tip and (d.tip .. "\n") or "") .. T.MULTI_HINT end
            return d.tip
        end)
        return button
    end

    -- d = { prefix =, choices =, value =, onPick =, tip =, multi =, allId =, min = }
    function T.SetDrop(button, d)
        if d.allId == nil and d.choices[1] then d.allId = d.choices[1].id end
        d.value = T.CleanPick(d.choices, d.value, d.allId)
        button.furyDrop = d
        button:SetText((d.prefix or "") .. T.PickText(d.choices, d.value, d.allId) .. T.ARROW)
        T.FitButton(button, d.min)
        return button
    end

    -- Filters from the left edge of `bar`, actions up to its right edge (the last one, Export /
    -- copy by the standard, at the far right). Hidden controls are skipped.
    function T.LayoutBar(bar, left, right, gap)
        gap = gap or 6
        local previous
        for _, control in ipairs(left or {}) do
            if not control:IsControlHidden() then
                control:ClearAnchors()
                if previous then
                    control:SetAnchor(LEFT, previous, RIGHT, gap, 0)
                else
                    control:SetAnchor(LEFT, bar, LEFT, 0, 0)
                end
                previous = control
            end
        end
        previous = nil
        for i = #(right or {}), 1, -1 do
            local control = right[i]
            if not control:IsControlHidden() then
                control:ClearAnchors()
                if previous then
                    control:SetAnchor(RIGHT, previous, LEFT, -gap, 0)
                else
                    control:SetAnchor(RIGHT, bar, RIGHT, 0, 0)
                end
                previous = control
            end
        end
    end
end)

Inner.AddPart(function(T)
    local HideTip = T.HideTip

    -- The search box: a dark field with a violet edge, a grey hint and an X that empties it.
    -- onChange(text) is called once you pause typing (at once when the box is emptied).
    -- Returns the box; box.edit is the text field, box:GetSearch() the text in lower case.
    T.SEARCH_DELAY_MS = 250
    function T.SearchBox(name, parent, width, hintText, onChange, tip)
        local back = WINDOW_MANAGER:CreateControlFromVirtual(name, parent, "ZO_EditBackdrop")
        back:SetDimensions(width or 250, 30)
        local edit = WINDOW_MANAGER:CreateControlFromVirtual(name .. "Edit", back, "ZO_DefaultEditForBackdrop")
        T.SkinEdit(back, edit, T.VIOLET)
        edit:ClearAnchors()
        edit:SetAnchor(TOPLEFT, back, TOPLEFT, 8, 5)
        edit:SetAnchor(BOTTOMRIGHT, back, BOTTOMRIGHT, -30, -4)
        edit:SetMaxInputChars(60)
        local hint = WINDOW_MANAGER:CreateControl(name .. "Hint", back, CT_LABEL)
        hint:SetFont(T.FONT_BODY)
        Paint(hint, T.MUTED)
        hint:SetText(hintText or GetString(SI_MARKET_SEARCH_EDIT_DEFAULT))
        hint:SetAnchor(LEFT, back, LEFT, 10, 0)
        hint:SetDrawLayer(DL_CONTROLS)
        hint:SetDrawLevel(10)
        local clear = WINDOW_MANAGER:CreateControl(name .. "Clear", back, CT_BUTTON)
        clear:SetDimensions(22, 22)
        clear:SetAnchor(RIGHT, back, RIGHT, -5, 0)
        clear:SetNormalTexture("/esoui/art/buttons/decline_up.dds")
        clear:SetPressedTexture("/esoui/art/buttons/decline_down.dds")
        clear:SetMouseOverTexture("/esoui/art/buttons/decline_over.dds")
        clear:SetDrawLayer(DL_CONTROLS)
        clear:SetDrawLevel(11)
        clear:SetAlpha(0.5)
        clear:SetHandler("OnClicked", function()
            edit:SetText("")
            edit:LoseFocus()
            HideTip()
        end)
        T.Tip(clear, GetString(SI_LIBFURY_CLEAR_THE_SEARCH))
        local timer = name .. "Wait"
        back.furyText = ""
        edit:SetHandler("OnTextChanged", function(self)
            local text = self:GetText() or ""
            hint:SetHidden(text ~= "")
            clear:SetAlpha(text == "" and 0.5 or 1)
            if text == back.furyText then return end
            back.furyText = text
            EVENT_MANAGER:UnregisterForUpdate(timer)
            if text == "" then
                onChange(text)
                return
            end
            EVENT_MANAGER:RegisterForUpdate(timer, T.SEARCH_DELAY_MS, function()
                EVENT_MANAGER:UnregisterForUpdate(timer)
                onChange(text)
            end)
        end)
        edit:SetHandler("OnEscape", function(self)
            if self:GetText() ~= "" then self:SetText("") else self:LoseFocus() end
        end)
        if tip then T.Tip(back, tip) end
        back.edit = edit
        function back:GetSearch() return zo_strlower(zo_strtrim(self.furyText or "")) end
        return back
    end
end)

Inner.AddPart(function(T)
    function T.PlainText(text) return L.Text.Bare(text) end

    -- Keeps the rows that hold what was typed. getText(row) gives a row's words; without it a
    -- row's text and cells are read.
    function T.SearchRows(rows, text, getText)
        local search = zo_strlower(zo_strtrim(text or ""))
        if search == "" then return rows end
        local kept = {}
        for _, row in ipairs(rows) do
            local words
            if getText then
                words = getText(row)
            elseif row.cells or row.text then
                local parts = { tostring(row.text or "") }
                for _, cell in pairs(row.cells or {}) do parts[#parts + 1] = tostring(cell) end
                words = table.concat(parts, " ")
            end
            if words and zo_strlower(T.PlainText(words)):find(search, 1, true) then kept[#kept + 1] = row end
        end
        return kept
    end

    -- How a cell sorts, from what it says: numbers as numbers (1,000g, #12, 6.1%, 2k), dates as
    -- dates, the rest as text. Returns kind (0 number, 1 text, 2 empty) and the value.
    function T.SortKey(text)
        if type(text) == "number" then return 0, text end
        text = T.PlainText(text)
        if text == "" then return 2, "" end
        if text:find("^%d%d%d%d%-%d%d%-%d%d") then return 1, text end
        -- "12-02 15:16" has no year: a month later than next month was last year.
        local month = text:match("^(%d%d)%-%d%d %d")
        if month then
            return 1, ((tonumber(month) > tonumber(os.date("%m")) + 1) and "0" or "1") .. text
        end
        local number, suffix = L.English(text):gsub(",", ""):match("^[#]?(%-?%d+%.?%d*)([kM]?)")
        if number then
            return 0, tonumber(number) * (suffix == "M" and 1000000 or suffix == "k" and 1000 or 1)
        end
        return 1, zo_strlower(text)
    end

    -- A sorted copy of rows. getValue(row) gives the cell (text or number). Empty cells go last either
    -- way, and rows that tie keep their order.
    function T.SortRows(rows, getValue, descending)
        local keyed = {}
        for i, row in ipairs(rows) do
            local value, own = getValue(row)
            local kind, key = T.SortKey(value)
            if own ~= nil and kind ~= 2 then kind, key = (type(own) == "number") and 0 or 1, own end
            keyed[i] = { row = row, kind = kind, key = key, at = i }
        end
        table.sort(keyed, function(a, b)
            if (a.kind == 2) ~= (b.kind == 2) then return b.kind == 2 end
            if a.kind ~= b.kind then
                if descending then return a.kind > b.kind end
                return a.kind < b.kind
            end
            if a.key == b.key then return a.at < b.at end
            if descending then return a.key > b.key end
            return a.key < b.key
        end)
        local sorted = {}
        for i, entry in ipairs(keyed) do sorted[i] = entry.row end
        return sorted
    end

    -- A column heading's text: the arrow shows which column the list is sorted by, and which way.
    function T.HeadText(title, sorted, descending)
        if not sorted then return title end
        return title .. (descending and T.SORT_DOWN or T.SORT_UP)
    end
end)

Inner.AddPart(function(T)
    -- Rows picked with the mouse. Ctrl-click adds or removes one row; Shift-click takes every row from
    -- the last one clicked to this one. Rows are kept by key (an @name), so the selection stays while
    -- the list is scrolled, sorted or searched.
    T.SELECT_ON = PICK_ON
    T.SELECT_HINT = GetString(SI_LIBFURY_CTRL_CLICK_PICKS_SEVERAL_ROWS_SHIFT)
    function T.Selection()
        local sel = { keys = {}, last = nil }
        function sel:Has(key) return self.keys[key] == true end
        function sel:Count()
            local n = 0
            for _ in pairs(self.keys) do n = n + 1 end
            return n
        end
        function sel:List()
            local list = {}
            for key in pairs(self.keys) do list[#list + 1] = key end
            table.sort(list, function(a, b) return zo_strlower(tostring(a)) < zo_strlower(tostring(b)) end)
            return list
        end
        function sel:Clear()
            self.keys, self.last = {}, nil
        end
        function sel:Toggle(key)
            if self.keys[key] then self.keys[key] = nil else self.keys[key] = true end
            self.last = key
        end
        -- Keeps only the keys in `valid` ({ [key] = true }): people who left the list drop out.
        function sel:Keep(valid)
            for key in pairs(self.keys) do
                if not valid[key] then self.keys[key] = nil end
            end
        end
        function sel:Click(key, ordered)
            if IsShiftKeyDown() and self.last and ordered then
                local from, to
                for i, other in ipairs(ordered) do
                    if other == self.last then from = i end
                    if other == key then to = i end
                end
                if from and to then
                    if from > to then from, to = to, from end
                    for i = from, to do self.keys[ordered[i]] = true end
                    self.last = key
                    return true
                end
            end
            if IsShiftKeyDown() or IsControlKeyDown() then
                self:Toggle(key)
                return true
            end
            return false
        end
        return sel
    end

    -- Runs each(item, index, count) on every item, one at a time, delayMs apart (default 1.5 s),
    -- so the game's limits on roster actions are respected. onDone(count) is called at the end.
    -- Returns the job: job.stopped = true stops it before the next item.
    function T.Paced(items, each, delayMs, onDone)
        local job = { stopped = false, at = 0 }
        local count = #items
        local function Step()
            if job.stopped then return end
            job.at = job.at + 1
            if job.at > count then
                if onDone then onDone(count) end
                return
            end
            each(items[job.at], job.at, count)
            zo_callLater(Step, delayMs or 1500)
        end
        Step()
        return job
    end
end)
