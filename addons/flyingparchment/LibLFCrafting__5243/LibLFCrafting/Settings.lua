-- Copyright (C) 2026 flyingparchment
--
-- Permission to use, copy, modify, and/or distribute this software for any
-- purpose with or without fee is hereby granted.
--
-- THE SOFTWARE IS PROVIDED "AS IS" AND THE AUTHOR DISCLAIMS ALL WARRANTIES
-- WITH REGARD TO THIS SOFTWARE INCLUDING ALL IMPLIED WARRANTIES OF
-- MERCHANTABILITY AND FITNESS. IN NO EVENT SHALL THE AUTHOR BE LIABLE FOR
-- ANY SPECIAL, DIRECT, INDIRECT, OR CONSEQUENTIAL DAMAGES OR ANY DAMAGES
-- WHATSOEVER RESULTING FROM LOSS OF USE, DATA OR PROFITS, WHETHER IN AN
-- ACTION OF CONTRACT, NEGLIGENCE OR OTHER TORTIOUS ACTION, ARISING OUT OF
-- OR IN CONNECTION WITH THE USE OR PERFORMANCE OF THIS SOFTWARE.

local daily, ui = LibLFCrafting.DailyWrits, LibLFCrafting.UI
local panelName = "LibLFCraftingSettings"
local groups = {
    { addon = "LFGearCrafter", label = "Equipment" },
    { addon = "LFRuneCrafter", label = "Enchanting" },
    { addon = "LFAlchemist", label = "Alchemy" },
    { addon = "LFProvisioner", label = "Provisioning" },
}

-- Numeric keys are the successive station automation levels.
local columns = {
    { key = "takeWrits", title = "Take" },
    { key = "showWritProgress", title = "Track" },
    { key = 1, title = "Open tab", hint = "Turning this off also turns off crafting and closing." },
    { key = 2, title = "Craft", hint = "Also opens the writs tab. Turning this off also turns off closing." },
    { key = 3, title = "Close", hint = "Also opens the writs tab and crafts the writ." },
    { key = "handInWrits", title = "Hand in" },
    { key = "openWritRewards", title = "Crates" },
}

local rowHeight, headerHeight = 34, 36
local registered, controls = false, {}

-- Bind each cell to the same character preference as the station checkbox.
local function CraftRow(options, skill)
    local fields, cells = {}, {}

    for _, field in ipairs(options.rows) do fields[field.key or field.step] = field end

    for i, column in ipairs(columns) do
        local field = fields[column.key]
        local tooltip = field.tooltip

        if column.hint then tooltip = tooltip .. "\n" .. column.hint end

        cells[i] = {
            name = field.label, tooltip = tooltip,
            getFunc = function() return options:Checked(skill, field) end,
            setFunc = function(value) options:Set(skill, field, value, true) end,
            warning = function() return daily.LazyWritWarning(skill, field.action) end,
        }
    end

    return { skill = skill, cells = cells }
end

-- The first row has no saved state. A mixed column reads as nil so a
-- click enables every craft, preserving any higher station levels.
local function BindAllCrafts(rows)
    for i, sample in ipairs(rows[2].cells) do
        rows[1].cells[i] = {
            tooltip = sample.tooltip,
            getFunc = function()
                local value = sample.getFunc()

                for j = 3, #rows do
                    if rows[j].cells[i].getFunc() ~= value then return nil end
                end

                return value
            end,
            setFunc = function(value)
                for j = 2, #rows do rows[j].cells[i].setFunc(value) end
            end,
        }
    end
end

local checked = "EsoUI/Art/Buttons/checkbox_checked.dds"
local unchecked = "EsoUI/Art/Buttons/checkbox_unchecked.dds"
local mixed = "EsoUI/Art/Buttons/checkbox_indeterminate.dds"

-- Read preferences and LWC's current profile whenever LAM reopens the panel.
local function Refresh(grid)
    for _, button in ipairs(grid.buttons) do
        local cell = button.cell
        local value = cell.getFunc()
        local warning = cell.warning and cell.warning()
        local text = cell.tooltip

        button.icon:SetTexture(value == nil and mixed or value and checked or unchecked)
        button.icon:SetAlpha(warning and 0.5 or 1)
        button.warning:SetHidden(not warning)

        if warning then
            text = text .. "\n\n" .. warning .. " You can still change this setting for when LWC is off."
        elseif value == nil then
            text = text .. "\n\nEnabled for some crafts. Click to enable for all."
        end

        button.tooltipText = text
    end
end

-- Keep the hovered control as owner for cleanup, but offset its left
-- anchor by the column's position so the tooltip clears the entire grid.
local function ShowTooltip(control, x)
    InitializeTooltip(InformationTooltip, control, RIGHT, -x - 12, 0, LEFT)
    SetTooltipText(InformationTooltip, control.tooltipText)
end

-- Highlight the intersecting row and column while reading a cell.
local function Hover(control, x, column, row)
    local function SetHidden(hidden)
        column:SetHidden(hidden)
        if row then row:SetHidden(hidden) end
    end

    control:SetMouseEnabled(true)
    control:SetHandler("OnMouseEnter", function()
        SetHidden(false)
        ShowTooltip(control, x)
    end)

    local function Exit()
        SetHidden(true)
        ui.ClearButtonTooltip(control)
    end

    control:SetHandler("OnMouseExit", Exit)
    control:SetHandler("OnEffectivelyHidden", Exit)
end

local function Highlight(parent, x, y, width, height)
    local fill = ui.Panel(parent, x, y, width, height, { 0.92, 0.73, 0.45, 0.12 })

    fill:SetHidden(true)

    return fill
end

-- Use the whole cell as the hit target, including the LWC warning.
local function Button(grid, cell, x, y, width)
    local button = ui.Place(WINDOW_MANAGER:CreateControl(nil, grid, CT_BUTTON), grid, x, y, width, rowHeight)

    button.cell = cell
    button.icon = ui.Icon(button, (width - 22) / 2, 6, 22)
    button.warning = ui.Label(button, width / 2 + 13, 0, 10, rowHeight, "!", "ZoFontGameBold", ui.warning)
    button:SetHandler("OnClicked", function()
        cell.setFunc(not cell.getFunc())
        -- Refresh the whole panel, including dependent top-up checkboxes.
        CALLBACK_MANAGER:FireCallbacks("LAM-RefreshPanel", grid.panel)

        if InformationTooltip:GetOwner() == button then ShowTooltip(button, x) end
    end)
    grid.buttons[#grid.buttons + 1] = button

    return button
end

-- Keep long craft names and headings on one line at different UI scales.
local function Fit(label, text, width, height)
    local measured = math.ceil(label:GetStringWidth(text) / GetUIGlobalScale())

    if measured > width then
        local scale = width / measured

        label:SetDimensions(measured, height / scale)
        label:SetScale(scale)
    end
end

-- Lay out the grid once when LAM creates its custom control.
local function Create(grid)
    local rows = grid.data.rows
    local width, height = grid:GetWidth(), grid.data.minHeight
    local columnWidth = math.floor((width - 150) / #columns)
    local left = width - columnWidth * #columns
    local highlights = {}

    grid.buttons = {}
    ui.Panel(grid, left + 2 * columnWidth, 0, 3 * columnWidth, height, { 0.92, 0.73, 0.45, 0.07 })
    ui.Panel(grid, 0, headerHeight, width, rowHeight, { 0.52, 0.37, 0.16, 0.45 })

    for i, column in ipairs(columns) do
        local x = left + (i - 1) * columnWidth
        local label = ui.Label(grid, x, 0, columnWidth, headerHeight, column.title, "ZoFontGameSmall", ui.gold)
        local cell = rows[1].cells[i]

        label:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
        Fit(label, column.title, columnWidth, headerHeight)
        label.tooltipText = cell.tooltip
        highlights[i] = Highlight(grid, x, 0, columnWidth, height)
        Hover(label, x, highlights[i])
    end

    for j, row in ipairs(rows) do
        local y = headerHeight + (j - 1) * rowHeight
        local name = row.skill and GetCraftingSkillName(row.skill) or "All crafts"
        local font = row.skill and "ZoFontGame" or "ZoFontGameBold"
        local label = ui.Label(grid, 6, y, left - 10, rowHeight, name, font)
        local highlight = Highlight(grid, 0, y, width, rowHeight)

        Fit(label, name, left - 10, rowHeight)

        for i, cell in ipairs(row.cells) do
            local x = left + (i - 1) * columnWidth
            local button = Button(grid, cell, x, y, columnWidth)

            Hover(button, x, highlights[i], highlight)
        end
    end

    Refresh(grid)
end

local function Reset(grid)
    for _, cell in ipairs(grid.data.rows[1].cells) do cell.setFunc(false) end
end

-- LAM keeps the options table and builds widgets when the player first
-- opens the panel. Rebuild its contents in a stable order as addons load.
local function Assemble()
    local rows = { { cells = {} } }
    local markers = { { type = "description", text = "Mark completed master writs in inventory" } }

    for i = #controls, 1, -1 do controls[i] = nil end

    for _, group in ipairs(groups) do
        local options = group.options

        if options then
            if options.perSkill then
                for _, craft in ipairs(options.crafts) do rows[#rows + 1] = CraftRow(options, craft.skill) end
            else
                rows[#rows + 1] = CraftRow(options, options.skill)
            end

            markers[#markers + 1] = group.marker
        end
    end

    BindAllCrafts(rows)
    controls[1] = { type = "header", name = "Writ automation — this character" }
    controls[2] = {
        type = "custom", name = "Writ automation", rows = rows, minHeight = headerHeight + #rows * rowHeight,
        createFunc = Create, refreshFunc = Refresh, resetFunc = Reset,
    }

    local note = "Hand in applies to daily and master writs."

    if WritCreater then
        note = note .. " An exclamation mark means Lazy Writ Crafter handles that action."
    end

    controls[3] = { type = "description", text = note }
    controls[4] = {
        type = "checkbox", name = "Hide writ quest announcements", default = false,
        tooltip = "Hide center-screen messages when you take daily or master writs, "
            .. "make progress on their objectives or hand them in. Applies to all crafts.",
        getFunc = LibLFCrafting.Writs.HideAnnouncements,
        setFunc = LibLFCrafting.Writs.SetHideAnnouncements,
    }
    controls[5] = { type = "submenu", name = "Inventory markers", controls = markers }

    for _, group in ipairs(groups) do
        if group.extras and #group.extras > 0 then
            local title = group.label

            if group.addon == "LFRuneCrafter" then title = title .. " — account-wide" end

            controls[#controls + 1] = { type = "submenu", name = title, controls = group.extras }
        end
    end
end

-- Register one writ addon's Options, inventory marker checkbox and optional
-- specialist LAM controls. Keep ownership of all values in the addon.
function daily.RegisterSettings(addon, options, marker, extras)
    if not LibAddonMenu2 then return end

    local group

    for _, entry in ipairs(groups) do
        if entry.addon == addon then
            group = entry
            break
        end
    end

    assert(group, "Unknown crafting addon")
    marker.name, marker.width = group.label, "half"
    group.options, group.marker, group.extras = options, marker, {}

    for i = options.firstExtra, #options.rows do
        table.insert(group.extras, options:MenuCheckbox(options.skill, i, options.rows[i].label))
    end

    for _, extra in ipairs(extras or {}) do table.insert(group.extras, extra) end

    Assemble()

    if registered then return end

    registered = true
    LibAddonMenu2:RegisterAddonPanel(panelName, {
        type = "panel", name = "LF Crafting", author = "@flyingparchment",
        keywords = "LFGearCrafter LFRuneCrafter LFAlchemist LFProvisioner writs",
        registerForDefaults = true, registerForRefresh = true,
    })
    LibAddonMenu2:RegisterOptionControls(panelName, controls)
end
