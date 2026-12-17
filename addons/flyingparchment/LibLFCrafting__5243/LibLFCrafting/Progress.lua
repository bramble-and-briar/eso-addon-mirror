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

local progress = LibLFCrafting.Progress
local root, panel, editing
local WIDTH, HEADER, ROW = 388, 68, 26

local function Size(count)
    root:SetDimensions(WIDTH, HEADER + ROW * count)
end

local function CreateWindow(maxCrafts)
    root = WINDOW_MANAGER:CreateTopLevelWindow("LibLFCraftingRewards")
    root:SetHidden(true)
    root:SetMouseEnabled(false)
    root:SetClampedToScreen(true)

    -- Stock keyboard chat is 267 high, 82 above the bottom. Leave a
    -- 20-pixel gap at full height and grow down from a fixed heading.
    local fullHeight = HEADER + ROW * maxCrafts

    root:SetAnchor(TOPLEFT, GuiRoot, BOTTOMLEFT, 28, -(82 + 267 + 20 + fullHeight))
    Size(maxCrafts)
end

-- Keep the counts in a separate column even when a journal objective wraps.
local tooltip, owner
local PADDING, CONTENT, COUNT = 16, 296, 56

local function TooltipLabel(parent, font)
    local label = WINDOW_MANAGER:CreateControl(nil, parent, CT_LABEL)
    label:SetFont(font)

    return label
end

local function CreateTooltip()
    local tip = WINDOW_MANAGER:CreateTopLevelWindow("LibLFCraftingWritTooltip")
    tip:SetHidden(true)
    tip:SetMouseEnabled(false)
    tip:SetDrawTier(DT_HIGH)
    tip:SetClampedToScreen(true)

    local bg = WINDOW_MANAGER:CreateControl(nil, tip, CT_BACKDROP)
    bg:SetAnchorFill(tip)
    bg:SetDrawLayer(DL_BACKGROUND)
    bg:SetCenterColor(0.055, 0.048, 0.04, 0.98)
    bg:SetEdgeColor(0.49, 0.39, 0.25, 1)
    tip.title = TooltipLabel(tip, "ZoFontGameBold")
    tip.title:SetColor(0.92, 0.73, 0.45, 1)
    tip.divider = WINDOW_MANAGER:CreateControl(nil, tip, CT_BACKDROP)
    tip.divider:SetDimensions(CONTENT, 1)
    tip.divider:SetCenterColor(0.49, 0.39, 0.25, 1)
    tip.divider:SetEdgeColor(0.49, 0.39, 0.25, 1)
    tip.rows = {}

    return tip
end

local function CreateTooltipRow()
    local row = {
        name = TooltipLabel(tooltip, "ZoFontGame"),
        count = TooltipLabel(tooltip, "ZoFontGameBold"),
        stock = TooltipLabel(tooltip, "ZoFontGameSmall"),
    }
    row.count:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
    row.stock:SetColor(0.76, 0.72, 0.64, 1)

    return row
end

-- Position a tooltip label and return its wrapped height, or zero if empty.
local function Position(label, x, y, width, text)
    label:SetHidden(not text)

    if not text then return 0 end

    label:ClearAnchors()
    label:SetAnchor(TOPLEFT, tooltip, TOPLEFT, PADDING + x, y)
    label:SetWidth(width)
    label:SetText(text)

    return label:GetTextHeight()
end

-- Lay out the title and requirement rows, allowing optional counts and stock.
local function DrawTooltip(details)
    local y = 10 + Position(tooltip.title, 0, 10, CONTENT, details.title) + 6

    tooltip.divider:ClearAnchors()
    tooltip.divider:SetAnchor(TOPLEFT, tooltip, TOPLEFT, PADDING, y)
    y = y + 9

    for i, item in ipairs(details) do
        local row = tooltip.rows[i] or CreateTooltipRow()
        tooltip.rows[i] = row

        local count = item.required and (item.count .. "/" .. item.required)
        local stock = item.backpack and item.bank and string.format("Backpack %d    ·    Bank %d", item.backpack, item.bank)
        local ready = item.required and item.count == item.required
        local r, g, b = 0.92, 0.73, 0.45

        if ready then r, g, b = 0.65, 0.88, 0.58 end

        row.name:SetColor(r, g, b, 1)
        row.count:SetColor(r, g, b, 1)

        local height = Position(row.name, 0, y, count and CONTENT - COUNT - 10 or CONTENT, item.name)

        y = y + math.max(height, Position(row.count, CONTENT - COUNT, y, COUNT, count))
        y = y + Position(row.stock, 12, y, CONTENT - 12, stock) + 12
    end

    for i = #details + 1, #tooltip.rows do
        local row = tooltip.rows[i]
        row.name:SetHidden(true)
        row.count:SetHidden(true)
        row.stock:SetHidden(true)
    end

    tooltip:SetDimensions(CONTENT + 2 * PADDING, y)
end

local inventoryKey = "LibLFCraftingWritTooltip"
local scheduled, ShowTooltip

-- Coalesce stock changes while the current row is hovered. Hiding or
-- replacing its tooltip invalidates the scheduled update.
local function InventoryChanged()
    if not owner or scheduled then return end

    local token = {}
    scheduled = token

    zo_callLater(function()
        if scheduled == token then ShowTooltip(owner) end
    end, 100)
end

local function WatchBanks(enable)
    for _, bag in ipairs({ BAG_BANK, BAG_SUBSCRIBER_BANK }) do
        local key = inventoryKey .. bag

        if enable then
            EVENT_MANAGER:RegisterForEvent(key, EVENT_INVENTORY_SINGLE_SLOT_UPDATE, InventoryChanged)
            EVENT_MANAGER:AddFilterForEvent(key, EVENT_INVENTORY_SINGLE_SLOT_UPDATE, REGISTER_FILTER_BAG_ID, bag)
        else
            EVENT_MANAGER:UnregisterForEvent(key, EVENT_INVENTORY_SINGLE_SLOT_UPDATE)
        end
    end
end

local function HideTooltip(control)
    if owner == control then
        WatchBanks(false)
        tooltip:SetHidden(true)
        owner, scheduled = nil, nil
    end
end

-- Ask the row for fresh details and open towards the centre of the screen.
ShowTooltip = function(control)
    local details = control.tooltip and control.tooltip()
    if not details then return HideTooltip(control) end

    tooltip = tooltip or CreateTooltip()

    if not owner then WatchBanks(true) end

    owner, scheduled = control, nil
    DrawTooltip(details)
    tooltip:ClearAnchors()

    if control:GetCenter() > GuiRoot:GetCenter() then
        tooltip:SetAnchor(RIGHT, control, LEFT, -26, 0)
    else
        tooltip:SetAnchor(LEFT, control, RIGHT, 26, 0)
    end

    tooltip:SetHidden(false)
end

local function SetTooltip(row, tooltip)
    local control = row.hover

    -- Reuse the displayed counts until the journal or inventory changes.
    if tooltip and tooltip == control.tooltip then return end

    control.tooltip = tooltip
    control:SetHidden(not tooltip)

    if tooltip and owner == control then ShowTooltip(control) end
end

-- The heading needs backpack updates even when no writ is being hovered.
local bagKey = "LibLFCraftingProgress"
local watching, pending = false, nil

local function UpdateBag()
    local total = GetBagSize(BAG_BACKPACK)
    local used = total - GetNumBagFreeSlots(BAG_BACKPACK)
    panel.bag:SetText("· |t18:18:EsoUI/Art/Tooltips/icon_bag.dds|t " .. used .. " / " .. total)
end

-- Refresh the heading and any visible tooltip after a backpack change.
local function BackpackChanged()
    InventoryChanged()

    if pending then return end

    local token = {}
    pending = token

    zo_callLater(function()
        if pending ~= token then return end

        pending = nil
        UpdateBag()
    end, 100)
end

local function WatchBackpack(enable)
    if watching == enable then return end

    watching = enable

    if enable then
        EVENT_MANAGER:RegisterForEvent(bagKey, EVENT_INVENTORY_SINGLE_SLOT_UPDATE, BackpackChanged)
        EVENT_MANAGER:AddFilterForEvent(bagKey, EVENT_INVENTORY_SINGLE_SLOT_UPDATE, REGISTER_FILTER_BAG_ID, BAG_BACKPACK)
        EVENT_MANAGER:RegisterForEvent(bagKey, EVENT_INVENTORY_FULL_UPDATE, BackpackChanged)

        if EVENT_INVENTORY_BAG_CAPACITY_CHANGED then
            EVENT_MANAGER:RegisterForEvent(bagKey, EVENT_INVENTORY_BAG_CAPACITY_CHANGED, BackpackChanged)
        end

        UpdateBag()
    else
        pending = nil
        EVENT_MANAGER:UnregisterForEvent(bagKey, EVENT_INVENTORY_SINGLE_SLOT_UPDATE)
        EVENT_MANAGER:UnregisterForEvent(bagKey, EVENT_INVENTORY_FULL_UPDATE)

        if EVENT_INVENTORY_BAG_CAPACITY_CHANGED then
            EVENT_MANAGER:UnregisterForEvent(bagKey, EVENT_INVENTORY_BAG_CAPACITY_CHANGED)
        end
    end
end

local function CreatePanel()
    local wm = WINDOW_MANAGER

    local function Control(kind, x, y, width, height)
        local c = wm:CreateControl(nil, root, kind)
        c:SetAnchor(TOPLEFT, root, TOPLEFT, x, y)
        c:SetDimensions(width, height)

        return c
    end

    local bg = wm:CreateControl(nil, root, CT_BACKDROP)
    bg:SetAnchorFill(root)
    bg:SetDrawLayer(DL_BACKGROUND)
    bg:SetCenterColor(0.055, 0.048, 0.04, 0.96)
    bg:SetEdgeColor(0.49, 0.39, 0.25, 1)

    local function Label(x, y, width, right)
        local label = Control(CT_LABEL, x, y, width, ROW)
        label:SetFont("ZoFontGame")
        label:SetMaxLineCount(1)
        label:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
        label:SetVerticalAlignment(TEXT_ALIGN_CENTER)

        if right then label:SetHorizontalAlignment(TEXT_ALIGN_RIGHT) end

        return label
    end

    local title = Label(16, 8, 164)
    title:SetFont("ZoFontGameBold")
    title:SetColor(0.92, 0.73, 0.45, 1)

    local track = Control(CT_BACKDROP, 16, 41, 356, 10)
    track:SetDrawLayer(DL_BACKGROUND)
    track:SetDrawLevel(1)
    track:SetCenterColor(0.21, 0.18, 0.15, 1)
    track:SetEdgeColor(0, 0, 0, 0)

    local bar = Control(CT_STATUSBAR, 16, 41, 356, 10)
    bar:SetTexture("EsoUI/Art/UnitAttributeVisualizer/attributeBar_small_fill_center.dds")
    bar:SetColor(0.92, 0.73, 0.45, 1)

    local function Row(i)
        local y = 58 + (i - 1) * ROW
        local row = { name = Label(16, y, 175), status = Label(194, y, 178, true) }

        -- Only live writ rows need the mouse. Leave the rest of the panel
        -- and the Edit HUD preview free for the game's own controls.
        local hover = Control(CT_CONTROL, 16, y, 356, ROW)
        hover:SetMouseEnabled(true)
        hover:SetHandler("OnMouseEnter", ShowTooltip)
        hover:SetHandler("OnMouseExit", HideTooltip)
        hover:SetHandler("OnEffectivelyHidden", HideTooltip)
        row.hover = hover

        return row
    end

    -- Let the two counters size to their text so the dot stays next to the phase.
    local bag = wm:CreateControl(nil, root, CT_LABEL)
    bag:SetFont("ZoFontGame")
    bag:SetAnchor(RIGHT, root, TOPLEFT, WIDTH - 16, 8 + ROW / 2)

    local count = wm:CreateControl(nil, root, CT_LABEL)
    count:SetFont("ZoFontGame")
    count:SetAnchor(RIGHT, bag, LEFT, -5, 0)

    return { title = title, bar = bar, count = count, bag = bag, rows = {}, row = Row }
end

-- Draw live or sample rows, reusing controls and hiding surplus rows.
local function Draw(batch)
    if not batch then
        WatchBackpack(false)
        root:SetHidden(true)
        return
    end

    panel = panel or CreatePanel()
    WatchBackpack(true)

    local total = #batch

    Size(total)
    panel.title:SetText(editing and "Daily writs (preview)" or "Daily writs")
    panel.count:SetText(batch.value .. "/" .. batch.total .. " " .. batch.phase)
    panel.bar:SetMinMax(0, batch.total)
    panel.bar:SetValue(batch.value)

    for i, job in ipairs(batch) do
        local row = panel.rows[i] or panel.row(i)

        panel.rows[i] = row
        row.name:SetHidden(false)
        row.status:SetHidden(false)
        row.name:SetText(GetCraftingSkillName(job.skill))
        row.status:SetText(job.status or "Waiting")
        SetTooltip(row, job.tooltip)

        if job.done then
            row.status:SetColor(0.65, 0.88, 0.58, 1)
        elseif job.muted then
            row.status:SetColor(0.75, 0.70, 0.64, 1)
        elseif job.warning then
            row.status:SetColor(1, 0.63, 0.51, 1)
        else
            row.status:SetColor(0.92, 0.73, 0.45, 1)
        end
    end

    for i = total + 1, #panel.rows do
        panel.rows[i].name:SetHidden(true)
        panel.rows[i].status:SetHidden(true)
        SetTooltip(panel.rows[i], nil)
    end

    root:SetHidden(false)
end

-- Tracker supplies an array of rows with skill, status and an optional
-- tooltip callback. Set value, total and phase on the array for the header.
-- Pass nil to hide the live panel.
function progress.Show(batch)
    -- Queue updates must not resize or hide the preview during a drag.
    if not editing then Draw(batch) end
end

-- Create the shared HUD once. Reserve space for maxCrafts and call
-- enabledSkills() for the ordered list of crafts to preview in Edit HUD.
function progress.Initialize(maxCrafts, enabledSkills)
    CreateWindow(maxCrafts)

    local editor = HUD_EDITOR_SCENE_KEYBOARD
    if not editor or not HUD_MANAGER then return end

    root.hudElementRef = WINDOW_MANAGER:CreateControl(nil, root, CT_CONTROL)
    root.hudElementRef:SetAnchorFill(root)

    local function CanEdit()
        return not IsInGamepadPreferredMode() and #enabledSkills() > 0
    end

    local element = HUD_MANAGER:RegisterKeyboardElement(root, "Daily writs", { isValid = CanEdit })

    -- Normally the HUD manager restores all anchors on EVENT_ADD_ONS_LOADED.
    if HUD_MANAGER:GetSavedProfile(1) then element:RevertOffsetModifications() end

    editor:RegisterCallback("StateChange", function(_, state)
        if state == SCENE_SHOWING and CanEdit() then
            editing = true

            local skills = enabledSkills()
            local sample = { value = 0, total = #skills, phase = "crafted" }

            for i, skill in ipairs(skills) do
                local done = i == 1 and #skills > 1
                local busy = i == 2 or #skills == 1
                if done then sample.value = sample.value + 1 end

                sample[i] = { skill = skill, done = done, muted = not done and not busy,
                    status = done and "Crafted" or busy and "Crafting (1/3)" or "Not crafted" }
            end

            Draw(sample)
            HUD_EDITOR_KEYBOARD:RefreshAllElements()
        elseif editing and (state == SCENE_HIDING or state == SCENE_HIDDEN) then
            editing = false
            Draw(nil)
        end
    end)
end
