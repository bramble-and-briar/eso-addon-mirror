-- Garage Sale window
--   Items tab:    every marked item (even ones you no longer hold) with a live
--                 price preview, a Post on/off switch, a price adjustment, a
--                 listing size, and an Unmark button.
--   Defaults tab: the listing size for all items (global) and for each item
--                 type. An item inherits its type's setting, which inherits
--                 the global one, unless you set the item's own.
-- Open with /garagesale marks, or the buttons at the guild store / inventory.
--
-- "Listing size" is how big each guild store listing is: Whole = post the
-- stack as is, Single = one unit per listing, Split xN = up to N per listing.
-- A "*" on the button means it's set on that row; no "*" means inherited.
--
-- Built entirely in Lua (no XML) so a problem here is caught and logged
-- instead of stopping the whole addon from loading.

GarageSale = GarageSale or {}
local GS = GarageSale
GS.UI = GS.UI or {}
local UI = GS.UI

-------------------------------------------------------------------------------
-- Layout
-------------------------------------------------------------------------------
local ROWS = 10
local ROW_H = 40
local WIN_W = 860
local PAD = 14
local LIST_TOP = 92
local ROW_W = WIN_W - PAD * 2
local WIN_H = LIST_TOP + ROWS * ROW_H + 64
local RIGHT_CONTROLS_W = 380      -- width reserved for the buttons on the right
local ADJ_STEP = 5                -- percent per click of the +/- buttons
local ADJ_MAX = 50

UI.window = nil
UI.rows = {}
UI.page = 1
UI.tab = "items"                  -- "items" or "defaults"

-------------------------------------------------------------------------------
-- Small helpers
-------------------------------------------------------------------------------
local function NewLabel(name, parent, font, width, height)
    local label = WINDOW_MANAGER:CreateControl(name, parent, CT_LABEL)
    label:SetFont(font or "ZoFontGame")
    if width and height then label:SetDimensions(width, height) end
    if label.SetMaxLineCount then label:SetMaxLineCount(1) end
    if TEXT_WRAP_MODE_ELLIPSIS and label.SetWrapMode then
        label:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
    end
    return label
end

local function NewButton(name, parent, text, width, height, onClick)
    local button = WINDOW_MANAGER:CreateControlFromVirtual(name, parent, "ZO_DefaultButton")
    button:SetDimensions(width, height)
    button:SetText(text)
    button:SetHandler("OnClicked", onClick)
    return button
end

-- Button text for a listing size. A leading * means "set on this row".
local function SplitText(value, explicit)
    local text
    if value == nil or value == 0 then
        text = "Whole"
    elseif value == 1 then
        text = "Single"
    else
        text = "Split x" .. value
    end
    return (explicit and "*" or "") .. text
end

-- Cycle: inherit (nil) -> each option in GS.SPLIT_OPTIONS -> back to inherit.
-- Where inheriting isn't possible (the global row), it wraps to the first option.
local function NextSplit(current, allowInherit)
    local options = GS.SPLIT_OPTIONS
    if current == nil then return options[1] end
    for i, value in ipairs(options) do
        if value == current then
            if i < #options then return options[i + 1] end
            if allowInherit then return nil end
            return options[1]
        end
    end
    return options[1]
end

local function TypeName(itemType)
    local name = GetString and GetString("SI_ITEMTYPE", itemType)
    if not name or name == "" then
        return "Item type " .. tostring(itemType)
    end
    return zo_strformat("<<C:1>>", name)
end

-- Item name colored by quality (falls back to plain text).
local function ColoredName(link)
    local name = GetItemLinkName(link)
    if SI_TOOLTIP_ITEM_NAME then
        name = zo_strformat(SI_TOOLTIP_ITEM_NAME, name)
    end
    local ok, colored = pcall(function()
        return GetItemQualityColor(GS.ItemQuality(link)):Colorize(name)
    end)
    return name, (ok and colored) or name
end

local function ItemIcon(link)
    if GetItemLinkIcon then return GetItemLinkIcon(link) end
    return (GetItemLinkInfo(link))
end

-------------------------------------------------------------------------------
-- Rows
-------------------------------------------------------------------------------
local function AdjustRow(row, delta)
    local e = row.entry
    if not e or e.kind ~= "item" then return end
    local value = (e.rule.adjustPct or 0) + delta
    e.rule.adjustPct = math.max(-ADJ_MAX, math.min(ADJ_MAX, value))
    UI.Refresh()
end

local function OnSplitClicked(row)
    local e = row.entry
    if not e then return end
    if e.kind == "item" then
        e.rule.splitSize = NextSplit(e.rule.splitSize, true)
    elseif e.kind == "type" then
        local types = GS.sv.rules.types
        local current = types[e.itemType] and types[e.itemType].splitSize
        local nextValue = NextSplit(current, true)
        if nextValue == nil then
            types[e.itemType] = nil
        else
            types[e.itemType] = { splitSize = nextValue }
        end
    elseif e.kind == "global" then
        GS.sv.rules.global.splitSize = NextSplit(GS.sv.rules.global.splitSize, false)
    end
    UI.Refresh()
end

local function CreateRow(parent, index)
    local id = "GarageSaleRow" .. index
    local row = WINDOW_MANAGER:CreateControl(id, parent, CT_CONTROL)
    row:SetDimensions(ROW_W, ROW_H)
    row:SetAnchor(TOPLEFT, parent, TOPLEFT, PAD, LIST_TOP + (index - 1) * ROW_H)

    row.icon = WINDOW_MANAGER:CreateControl(id .. "Icon", row, CT_TEXTURE)
    row.icon:SetDimensions(32, 32)
    row.icon:SetAnchor(LEFT, row, LEFT, 0, 0)

    local textWidth = ROW_W - 32 - 8 - RIGHT_CONTROLS_W
    row.name = NewLabel(id .. "Name", row, "ZoFontGame", textWidth, 20)
    row.name:SetAnchor(TOPLEFT, row.icon, TOPRIGHT, 8, -2)
    row.sub = NewLabel(id .. "Sub", row, "ZoFontGameSmall", textWidth, 16)
    row.sub:SetAnchor(TOPLEFT, row.name, BOTTOMLEFT, 0, 0)
    row.sub:SetColor(0.7, 0.7, 0.7, 1)

    -- Right-hand controls, laid out right to left.
    row.unmark = NewButton(id .. "Unmark", row, "Unmark", 72, 26, function()
        local e = row.entry
        if not e or e.kind ~= "item" then return end
        GS.Unmark(e.key)
        UI.Refresh()
    end)
    row.unmark:SetAnchor(RIGHT, row, RIGHT, 0, 0)

    row.plus = NewButton(id .. "Plus", row, "+", 28, 26, function() AdjustRow(row, ADJ_STEP) end)
    row.plus:SetAnchor(RIGHT, row.unmark, LEFT, -8, 0)

    row.adj = NewLabel(id .. "Adj", row, "ZoFontGame", 48, 26)
    row.adj:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    row.adj:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    row.adj:SetAnchor(RIGHT, row.plus, LEFT, -2, 0)

    row.minus = NewButton(id .. "Minus", row, "-", 28, 26, function() AdjustRow(row, -ADJ_STEP) end)
    row.minus:SetAnchor(RIGHT, row.adj, LEFT, -2, 0)

    row.toggle = NewButton(id .. "Toggle", row, "ON", 60, 26, function()
        local e = row.entry
        if not e or e.kind ~= "item" then return end
        -- enabled == false means paused; anything else means active.
        e.rule.enabled = (e.rule.enabled == false)
        UI.Refresh()
    end)
    row.toggle:SetAnchor(RIGHT, row.minus, LEFT, -12, 0)

    row.split = NewButton(id .. "Split", row, "Whole", 100, 26, function() OnSplitClicked(row) end)
    row.split:SetAnchor(RIGHT, row.toggle, LEFT, -12, 0)

    row:SetHidden(true)
    return row
end

-- The icon and the post/price/unmark controls only make sense on the Items tab.
local function SetItemControlsHidden(row, hidden)
    row.icon:SetHidden(hidden)
    row.unmark:SetHidden(hidden)
    row.plus:SetHidden(hidden)
    row.adj:SetHidden(hidden)
    row.minus:SetHidden(hidden)
    row.toggle:SetHidden(hidden)
end

local SOURCE_TEXT = { item = "set on item", type = "type default", global = "global default" }

local function FillItemRow(row, e)
    row.entry = e
    local rule = e.rule
    local paused = rule.enabled == false
    SetItemControlsHidden(row, false)

    row.icon:SetTexture(ItemIcon(e.link))

    local held = e.held
    local bagText = held and string.format("  |c999999x%d in bag|r", held.units) or "  |c999999not in bag|r"
    row.name:SetText(e.coloredName .. bagText)

    -- Preview: what we'd list your biggest stack of it for right now,
    -- including how it would be split under its listing size.
    local stack = held and held.maxStack or 1
    local splitSize, source = GS.EffectiveSplit(rule)
    local size, count = GS.PlanListing(stack, splitSize)
    local ok, price, info = pcall(GS.Pricing.Suggest, e.link, size, rule.adjustPct)
    local sub
    if not ok then
        sub = "price error: " .. tostring(price)
    elseif price then
        if count > 1 then
            sub = string.format("%d listings of x%d at %dg each (%.1fg ea) [%s -%d%%]",
                count, size, price, info.unit, info.source, info.discountPct)
        else
            sub = string.format("%dg for x%d (%.1fg ea) [%s -%d%%]",
                price, size, info.unit, info.source, info.discountPct)
        end
        sub = sub .. "  (" .. SOURCE_TEXT[source] .. ")"
    else
        sub = "won't post: " .. tostring(info)
    end
    if paused then sub = "PAUSED  " .. sub end
    row.sub:SetText(sub)

    row.split:SetText(SplitText(splitSize, source == "item"))
    row.toggle:SetText(paused and "OFF" or "ON")
    row.adj:SetText(string.format("%+d%%", rule.adjustPct or 0))
    row:SetAlpha(paused and 0.5 or 1)
    row:SetHidden(false)
end

local function FillDefaultsRow(row, e)
    row.entry = e
    SetItemControlsHidden(row, true)
    row:SetAlpha(1)

    local value, explicit
    if e.kind == "global" then
        value, explicit = GS.sv.rules.global.splitSize or 0, false
        row.name:SetText("All items (global default)")
        row.sub:SetText("Used unless the item's type, or the item itself, sets a listing size")
    else
        local typeRule = GS.sv.rules.types[e.itemType]
        if typeRule and typeRule.splitSize ~= nil then
            value, explicit = typeRule.splitSize, true
        else
            value, explicit = GS.sv.rules.global.splitSize or 0, false
        end
        row.name:SetText(TypeName(e.itemType))
        row.sub:SetText(string.format("%d marked item(s) of this type%s", e.count,
            explicit and "" or "  (inherits the global default)"))
    end
    row.split:SetText(SplitText(value, explicit))
    row:SetHidden(false)
end

-------------------------------------------------------------------------------
-- Window
-------------------------------------------------------------------------------
local function SetTab(tab)
    UI.tab = tab
    UI.page = 1
    UI.Refresh()
end

local function Create()
    local win = WINDOW_MANAGER:CreateTopLevelWindow("GarageSaleWindow")
    win:SetDimensions(WIN_W, WIN_H)
    win:SetAnchor(CENTER, GuiRoot, CENTER, 0, 0)
    win:SetMouseEnabled(true)
    win:SetMovable(true)
    win:SetClampedToScreen(true)
    if DT_HIGH and win.SetDrawTier then win:SetDrawTier(DT_HIGH) end
    win:SetHidden(true)

    -- Background (best effort; the window still works without it).
    local okBG, bg = pcall(WINDOW_MANAGER.CreateControlFromVirtual, WINDOW_MANAGER,
        "GarageSaleWindowBG", win, "ZO_DefaultBackdrop")
    if okBG and bg then bg:SetAnchorFill(win) end

    UI.title = NewLabel("GarageSaleWindowTitle", win, "ZoFontWinH2", 500, 30)
    UI.title:SetAnchor(TOPLEFT, win, TOPLEFT, PAD, 10)

    UI.countLabel = NewLabel("GarageSaleWindowCount", win, "ZoFontGame", 220, 24)
    UI.countLabel:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
    UI.countLabel:SetAnchor(TOPRIGHT, win, TOPRIGHT, -PAD, 14)

    -- Tabs.
    UI.tabItems = NewButton("GarageSaleTabItems", win, "Items", 120, 26, function() SetTab("items") end)
    UI.tabItems:SetAnchor(TOPLEFT, win, TOPLEFT, PAD, 44)
    UI.tabDefaults = NewButton("GarageSaleTabDefaults", win, "Defaults", 120, 26, function() SetTab("defaults") end)
    UI.tabDefaults:SetAnchor(LEFT, UI.tabItems, RIGHT, 8, 0)

    UI.empty = NewLabel("GarageSaleWindowEmpty", win, "ZoFontGame", WIN_W - PAD * 4, 24)
    UI.empty:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    UI.empty:SetAnchor(TOP, win, TOP, 0, LIST_TOP + 20)
    UI.empty:SetText("Nothing marked yet. Right-click an item in your backpack and choose Mark for Garage Sale.")
    UI.empty:SetHidden(true)

    for i = 1, ROWS do
        UI.rows[i] = CreateRow(win, i)
    end

    -- Column headers, anchored above the first row's controls.
    UI.hdrSplit = NewLabel("GarageSaleHdrSplit", win, "ZoFontGameSmall", 100, 16)
    UI.hdrSplit:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    UI.hdrSplit:SetAnchor(BOTTOM, UI.rows[1].split, TOP, 0, -4)
    UI.hdrSplit:SetText("Listing size")

    UI.hdrPost = NewLabel("GarageSaleHdrPost", win, "ZoFontGameSmall", 60, 16)
    UI.hdrPost:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    UI.hdrPost:SetAnchor(BOTTOM, UI.rows[1].toggle, TOP, 0, -4)
    UI.hdrPost:SetText("Post")

    UI.hdrAdj = NewLabel("GarageSaleHdrAdj", win, "ZoFontGameSmall", 108, 16)
    UI.hdrAdj:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    UI.hdrAdj:SetAnchor(BOTTOM, UI.rows[1].adj, TOP, 0, -4)
    UI.hdrAdj:SetText("Price adjust")

    UI.hdrItem = NewLabel("GarageSaleHdrItem", win, "ZoFontGameSmall", 460, 16)
    UI.hdrItem:SetAnchor(TOPLEFT, win, TOPLEFT, PAD + 40, LIST_TOP - 20)

    -- Footer.
    local prev = NewButton("GarageSaleWindowPrev", win, "Prev", 64, 28, function()
        UI.page = UI.page - 1
        UI.Refresh()
    end)
    prev:SetAnchor(BOTTOMLEFT, win, BOTTOMLEFT, PAD, -PAD)

    UI.pageLabel = NewLabel("GarageSaleWindowPage", win, "ZoFontGame", 110, 28)
    UI.pageLabel:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    UI.pageLabel:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    UI.pageLabel:SetAnchor(LEFT, prev, RIGHT, 4, 0)

    local nextButton = NewButton("GarageSaleWindowNext", win, "Next", 64, 28, function()
        UI.page = UI.page + 1
        UI.Refresh()
    end)
    nextButton:SetAnchor(LEFT, UI.pageLabel, RIGHT, 4, 0)

    UI.legend = NewLabel("GarageSaleWindowLegend", win, "ZoFontGameSmall", 400, 28)
    UI.legend:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    UI.legend:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    UI.legend:SetColor(0.7, 0.7, 0.7, 1)
    UI.legend:SetAnchor(BOTTOM, win, BOTTOM, 20, -PAD)

    local close = NewButton("GarageSaleWindowClose", win, "Close", 80, 28, function() UI.Hide() end)
    close:SetAnchor(BOTTOMRIGHT, win, BOTTOMRIGHT, -PAD, -PAD)

    local refresh = NewButton("GarageSaleWindowRefresh", win, "Refresh", 80, 28, function() UI.Refresh() end)
    refresh:SetAnchor(RIGHT, close, LEFT, -8, 0)

    -- Mouse wheel pages through the list.
    win:SetHandler("OnMouseWheel", function(_, delta)
        UI.page = UI.page - delta
        UI.Refresh()
    end)

    UI.window = win
end

local function BuildItemEntries()
    local held = GS.ScanBackpack()
    local entries = {}
    for key, rule in pairs(GS.sv.marked) do
        local plain, colored = ColoredName(rule.link)
        table.insert(entries, {
            kind = "item",
            key = key,
            rule = rule,
            link = rule.link,
            sortName = plain:lower(),
            coloredName = colored,
            held = held[key],
        })
    end
    table.sort(entries, function(a, b)
        if a.sortName ~= b.sortName then return a.sortName < b.sortName end
        return a.key < b.key
    end)
    return entries
end

-- The global row, then one row per item type that has marked items or its own
-- setting.
local function BuildDefaultsEntries()
    local counts = {}
    for _, rule in pairs(GS.sv.marked) do
        local itemType = GS.ItemTypeOf(rule)
        counts[itemType] = (counts[itemType] or 0) + 1
    end
    for itemType in pairs(GS.sv.rules.types) do
        counts[itemType] = counts[itemType] or 0
    end

    local typeEntries = {}
    for itemType, count in pairs(counts) do
        table.insert(typeEntries, {
            kind = "type",
            itemType = itemType,
            count = count,
            sortName = TypeName(itemType):lower(),
        })
    end
    table.sort(typeEntries, function(a, b)
        if a.sortName ~= b.sortName then return a.sortName < b.sortName end
        return a.itemType < b.itemType
    end)

    local entries = { { kind = "global" } }
    for _, entry in ipairs(typeEntries) do table.insert(entries, entry) end
    return entries
end

function UI.Refresh()
    if not UI.window then return end

    local onItems = (UI.tab == "items")
    local entries = onItems and BuildItemEntries() or BuildDefaultsEntries()

    local pages = math.max(1, math.ceil(#entries / ROWS))
    UI.page = math.max(1, math.min(UI.page, pages))

    for i = 1, ROWS do
        local e = entries[(UI.page - 1) * ROWS + i]
        local row = UI.rows[i]
        if e then
            if onItems then FillItemRow(row, e) else FillDefaultsRow(row, e) end
        else
            row.entry = nil
            row:SetHidden(true)
        end
    end

    -- Tab-specific labels.
    UI.tabItems:SetText(onItems and "[Items]" or "Items")
    UI.tabDefaults:SetText(onItems and "Defaults" or "[Defaults]")
    UI.hdrPost:SetHidden(not onItems)
    UI.hdrAdj:SetHidden(not onItems)
    if onItems then
        UI.title:SetText("Garage Sale: Marked Items")
        UI.hdrItem:SetText("Item, and what we'd list your largest stack for right now")
        UI.countLabel:SetText(string.format("%d marked item(s)", #entries))
        UI.legend:SetText("Listing size: * = set on this row, otherwise inherited (item > type > global)")
        UI.empty:SetHidden(#entries > 0)
    else
        UI.title:SetText("Garage Sale: Default Listing Sizes")
        UI.hdrItem:SetText("Item type (the first row applies to everything)")
        UI.countLabel:SetText(string.format("%d item type(s)", #entries - 1))
        UI.legend:SetText("Listing size: * = set on this row, otherwise inherited from the global default")
        UI.empty:SetHidden(true)
    end
    UI.pageLabel:SetText(string.format("Page %d / %d", UI.page, pages))

    -- Keep the inventory row markers in step with pause/unmark changes.
    if GS.RefreshInventoryMarkers then GS.RefreshInventoryMarkers() end
end

function UI.Show()
    if not UI.window then
        local ok, err = pcall(Create)
        if not ok then
            UI.window = nil
            GS.Log("error", "couldn't create the marked-items window: %s", tostring(err))
            return
        end
    end
    UI.Refresh()
    UI.window:SetHidden(false)
    -- Outside the guild store / inventory there's no mouse cursor by default;
    -- ask the scene manager to show the window as a top-level UI so it appears.
    local inUIMode = SCENE_MANAGER and SCENE_MANAGER.IsInUIMode and SCENE_MANAGER:IsInUIMode()
    UI.usedTopLevel = false
    if not GS.tradingHouseOpen and not inUIMode and SCENE_MANAGER and SCENE_MANAGER.ShowTopLevel then
        UI.usedTopLevel = pcall(SCENE_MANAGER.ShowTopLevel, SCENE_MANAGER, UI.window)
    end
end

function UI.Hide()
    if not UI.window or UI.window:IsHidden() then return end
    UI.window:SetHidden(true)
    if UI.usedTopLevel and SCENE_MANAGER and SCENE_MANAGER.HideTopLevel then
        pcall(SCENE_MANAGER.HideTopLevel, SCENE_MANAGER, UI.window)
    end
    UI.usedTopLevel = false
end

function UI.Toggle()
    if UI.window and not UI.window:IsHidden() then
        UI.Hide()
    else
        UI.Show()
    end
end
