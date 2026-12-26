-- Fury's Quality of Life - Auto deconstruct (bank and crafted gear). When the player opens a
-- deconstruct screen (a smithing station, an enchanting table or a deconstruction assistant) whose
-- Select all tick is on, everything Select all would pick from the backpack is deconstructed, a batch
-- at a time within the game's limits, through the game's own deconstruct call. By default a pop-up
-- asks first.

local QOL = FurysQualityOfLife

local EVENT_NAME = QOL.name .. "AutoDecon"

local SMITHING = {
    [CRAFTING_TYPE_BLACKSMITHING] = "atBlacksmith",
    [CRAFTING_TYPE_CLOTHIER] = "atClothier",
    [CRAFTING_TYPE_WOODWORKING] = "atWoodworking",
    [CRAFTING_TYPE_JEWELRYCRAFTING] = "atJewelry",
}


-- the screen open now: { craft = craft type or nil (assistant) }, nil when none. A new table every
-- visit, so a delayed step can tell whether its own visit is still on.
local here = nil
local waitingForRefine = false
local run = nil   -- this visit's work: counts by quality, tried items, left out

local function Say(text, kind)
    QOL.Msg(text, "decon", kind)
end

-- Every visit ends with a colored line.
-- Green = ran, yellow = waiting, red = didn't run (important, so chat levels and pop-ups apply).
local function Ran(text) Say("|c" .. QOL.Theme.HEX.GOOD .. text .. "|r", "minor") end
local function Waiting(text) Say("|c" .. QOL.Theme.HEX.WARN .. text .. "|r", "minor") end
local function DidNot(text) Say("|c" .. QOL.Theme.HEX.BAD .. text .. "|r", "imp") end
-- Red too, but informational when it didn't run because of your own setting or choice (passive not
-- maxed, Not now, you left)
local function Skipped(text) Say("|c" .. QOL.Theme.HEX.BAD .. text .. "|r", "minor") end
local writWaitingDecon = false
local refineOnWrit = false   -- auto refine, which goes first, was waiting for a writ

local function QualityName(q)
    return QOL.QUALITY_NAMES[q] or tostring(q)
end

local function BestFor(kind)
    local cap = QOL.SV().autoDeconQuality or ITEM_FUNCTIONAL_QUALITY_MAGIC
    return zo_min(cap, QOL.BestQuality(kind))
end

-- nil when auto deconstruct may run here, else the reason for the "blocked" line (and true when the
-- reason is bag room, the one that is important)
local function BlockedBecause()
    local sv = QOL.SV()
    local C = QOL.CraftChecks
    -- Enchanting tables are checked too (Meticulous Disassembly, Runestone Extraction); at the
    -- assistant each item is checked against its own craft in Collect
    if sv.deconNeedMeticulous then
        local why = C.MeticulousShort()
        if why then return why end
    end
    if sv.deconNeedExtraction and here.craft then
        local maxed, why = C.ExtractionMaxed(here.craft)
        if not maxed then return why end
    end
    if sv.deconNeedRoom and not IsESOPlusSubscriber() then
        local free = GetNumBagFreeSlots(BAG_BACKPACK)
        if free < C.FREE_SLOTS then
            return zo_strformat(GetString(SI_FURYSQUALITYOFLIFE_ONLY_N_FREE_BAG_SLOTS), tostring(free)), true
        end
    end
    return nil
end

local function KeyOf(bag, slot)
    local id = GetItemUniqueId(bag, slot)   -- nil for an empty slot
    if not id then return "" end
    return Id64ToString(id)
end

-- The bags to look in; the bank (and ESO Plus bank) only with its switch on
local function Bags()
    if QOL.SV().deconBank then return { BAG_BACKPACK, BAG_BANK, BAG_SUBSCRIBER_BANK } end
    return { BAG_BACKPACK }
end

-- Everything that would be deconstructed now; `left` counts what was left out.
-- Why auto deconstruct leaves an item (nil when it takes it), and the item's quality.
local function LeftBecause(bag, slot, skipCrafted, needExtraction)
    local reason = QOL.LeftOutBecause(bag, slot)
    -- Crafted gear stays out of auto deconstruct even when Select all takes it, so items
    -- made for a writ are never deconstructed before they are handed in
    if not reason and skipCrafted and IsItemLinkCrafted(GetItemLink(bag, slot)) then reason = "crafted" end
    -- At the assistant, an item whose craft's extraction passive isn't maxed stays
    if not reason and needExtraction and not here.craft then
        local c = QOL.CraftChecks.CraftOfItem(bag, slot)
        if c and not QOL.CraftChecks.ExtractionMaxed(c) then reason = "extraction" end
    end
    local quality = GetItemFunctionalQuality(bag, slot)
    if not reason and quality > BestFor(QOL.ItemKind(bag, slot)) then reason = "quality" end
    return reason, quality
end

local function Collect(left)
    local list = {}
    local skipCrafted = QOL.SV().deconSkipCrafted ~= false
    local needExtraction = QOL.SV().deconNeedExtraction ~= false
    for _, bag in ipairs(Bags()) do
        for slot = 0, GetBagSize(bag) - 1 do
            local open = CanItemBeDeconstructed(bag, slot, here.craft)
                and not (run and run.tried[KeyOf(bag, slot)])
                and not (run and run.only and not run.only[KeyOf(bag, slot)])
            local reason, quality
            if open then reason, quality = LeftBecause(bag, slot, skipCrafted, needExtraction) end
            if open and reason and left then left[reason] = (left[reason] or 0) + 1 end
            if open and not reason then
                list[#list + 1] = { bag = bag, slot = slot, quality = quality, key = KeyOf(bag, slot) }
            end
        end
    end
    return list
end

local function CountText(counts)
    local total, parts = 0, {}
    for q = ITEM_FUNCTIONAL_QUALITY_NORMAL, ITEM_FUNCTIONAL_QUALITY_LEGENDARY do
        if counts[q] then
            total = total + counts[q]
            parts[#parts + 1] = counts[q] .. " " .. QualityName(q)
        end
    end
    return total, table.concat(parts, ", ")
end

-- A whole sentence for one item or for several: the one-item text takes the other values from <<1>>,
-- the several-items text has the count as <<1>> and the other values from <<2>>.
local function CountLine(total, oneId, manyId, ...)
    if total == 1 then return zo_strformat(GetString(oneId), ...) end
    return zo_strformat(GetString(manyId), tostring(total), ...)
end

local function LeftSuffix(left)
    local leftText = QOL.LeftOutText(left or {})
    if leftText == "" then return "" end
    return " " .. zo_strformat(GetString(SI_FURYSQUALITYOFLIFE_LEFT_OUT_LIST), leftText)
end

local function Report()
    if not run then return end
    local kept = ""
    if run.kept and run.kept > 0 then
        kept = " " .. zo_strformat(GetString(SI_FURYSQUALITYOFLIFE_KEPT_N_YOU_UNTICKED), tostring(run.kept))
    end
    if run.done == 0 then
        if run.busySince and not run.stopped then
            Skipped(GetString(SI_FURYSQUALITYOFLIFE_AUTO_DECONSTRUCT_DIDN_T_RUN_YOU))
            return
        end
        if not run.stopped then
            Ran(GetString(SI_FURYSQUALITYOFLIFE_AUTO_DECONSTRUCT_RAN_NOTHING_WAS_DECONSTRUCTED) .. kept .. LeftSuffix(run.left))
        end
        return
    end
    local total, split = CountText(run.counts)
    Ran(CountLine(total, SI_FURYSQUALITYOFLIFE_AUTO_DECONSTRUCT_RAN_1_ITEM, SI_FURYSQUALITYOFLIFE_AUTO_DECONSTRUCT_RAN_N_ITEMS, split)
        .. kept .. LeftSuffix(run.left))
end

local function Finish()
    EVENT_MANAGER:UnregisterForEvent(EVENT_NAME, EVENT_CRAFT_COMPLETED)
    EVENT_MANAGER:UnregisterForEvent(EVENT_NAME, EVENT_CRAFT_FAILED)
    Report()
    run = nil
end

-- A batch the game refused. Its items are still in the bag, so they come off the count again.
local function UncountBatch()
    local sent = run and run.sent
    if not sent then return end
    run.sent = nil
    for i = 1, #sent do
        run.done = run.done - 1
        run.counts[sent[i]] = (run.counts[sent[i]] or 1) - 1
    end
end

-- One batch: as much as the game takes in one go. Returns true when a batch was sent. "busy" while
-- crafting is still going (was false, which ended the run with "nothing was deconstructed" right after
-- a writ finished).
local function NextBatch()
    if not here or not run then return false end
    if QOL.CraftChecks.CraftBusy() then return "busy" end
    if QOL.SV().deconNeedRoom and not IsESOPlusSubscriber()
        and GetNumBagFreeSlots(BAG_BACKPACK) < QOL.CraftChecks.FREE_SLOTS then
        run.stopped = true
        local free = GetNumBagFreeSlots(BAG_BACKPACK)
        local b = run.batches or 0
        if b == 0 then
            DidNot(zo_strformat(GetString(SI_FURYSQUALITYOFLIFE_AUTO_DECONSTRUCT_DIDN_T_RUN_ONLY_N_FREE_BAG_SLOTS), tostring(free)))
        elseif b == 1 then
            DidNot(zo_strformat(GetString(SI_FURYSQUALITYOFLIFE_AUTO_DECONSTRUCT_STOPPED_AFTER_1_BATCH_ONLY_N_FREE), tostring(free)))
        else
            DidNot(zo_strformat(GetString(SI_FURYSQUALITYOFLIFE_AUTO_DECONSTRUCT_STOPPED_AFTER_N_BATCHES_ONLY_N_FREE), tostring(b),
                tostring(free)))
        end
        return false
    end
    local list = Collect(nil)
    if #list == 0 then return false end
    local room = zo_min(MAX_ITEM_SLOTS_PER_DECONSTRUCTION, MAX_ITERATIONS_PER_DECONSTRUCTION)
    PrepareDeconstructMessage()
    local sent = {}
    for _, item in ipairs(list) do
        if #sent == room then break end
        local added = AddItemToDeconstructMessage(item.bag, item.slot, 1)
        -- refused with others in the batch: the batch may be full, so it goes first in the next one
        if not added and #sent > 0 then break end
        -- an item refused on its own, or still there after its batch, is never tried again
        run.tried[item.key] = true
        if added then
            run.done = run.done + 1
            run.counts[item.quality] = (run.counts[item.quality] or 0) + 1
            sent[#sent + 1] = item.quality
        end
    end
    if #sent > 0 then
        run.sent = sent
        -- The game says at once when it does not take the batch
        if not SendDeconstructMessage() then
            UncountBatch()
            return false
        end
        run.batches = (run.batches or 0) + 1
    end
    return #sent > 0
end

-- One step at a time; a newer Schedule replaces an older one, so crafts from other addons can't start
-- a second chain. While crafting is busy it tries again every half second.
local tick = 0
local Schedule
local function Step()
    if not run then return end
    local C = QOL.CraftChecks
    local r = NextBatch()
    if r == "busy" then
        local now = GetGameTimeMilliseconds()
        run.busySince = run.busySince or now
        if now - run.busySince < C.BUSY_GIVE_UP_MS then
            Schedule(C.BUSY_RETRY_MS)
            return
        end
        run.stopped = true
        local b = run.batches or 0
        if b == 0 then
            DidNot(GetString(SI_FURYSQUALITYOFLIFE_AUTO_DECONSTRUCT_DIDN_T_RUN_THE))
        else
            if b == 1 then
                DidNot(GetString(SI_FURYSQUALITYOFLIFE_AUTO_DECONSTRUCT_STOPPED_AFTER_1_BATCH_STATION_STILL_CRAFTING))
            else
                DidNot(zo_strformat(GetString(SI_FURYSQUALITYOFLIFE_AUTO_DECONSTRUCT_STOPPED_AFTER_N_BATCHES_STATION_STILL_CRAFTING),
                    tostring(b)))
            end
        end
        Finish()
        return
    end
    run.busySince = nil
    if not r then Finish() end
end
Schedule = function(ms)
    tick = tick + 1
    local mine = tick
    zo_callLater(function() if mine == tick then Step() end end, ms)
end

local function OnCraftCompleted()
    if run then run.sent = nil end
    -- a moment for the bag to update before the next batch is collected
    Schedule(300)
end

-- The game refused the batch after it was sent. No "craft completed" follows, so the run used to hang
-- until the station closed, and the closing line counted items that were never deconstructed. The run
-- ends here with the right count.
local function OnCraftFailed()
    if not run or not run.sent then return end   -- not our batch (another craft at this station)
    UncountBatch()
    tick = tick + 1   -- a step already scheduled does nothing
    Finish()
end

-- `approved`: the keys of the items ticked in the pop-up; nothing else is touched. nil when no pop-up
-- was asked.
local function Go(approved, kept)
    if not here then return end
    run = { counts = {}, tried = {}, left = run and run.left or {}, done = 0, only = approved, kept = kept, batches = 0 }
    EVENT_MANAGER:RegisterForEvent(EVENT_NAME, EVENT_CRAFT_COMPLETED, OnCraftCompleted)
    EVENT_MANAGER:RegisterForEvent(EVENT_NAME, EVENT_CRAFT_FAILED, OnCraftFailed)
    Step()
end

-- The pop-up names every item. One row per item: tick, icon, name in its quality color, type and
-- trait, set name. Hover a row for the game's item tooltip. About 8 rows show at once; more scroll.
-- Not now / Deconstruct N.
local POP_W, POP_PAD, ROW_H, ROWS_SHOWN = 600, 20, 44, 8
local pop = nil

local function QualityColor(quality)
    return ZO_ColorDef:New(GetInterfaceColor(INTERFACE_COLOR_TYPE_ITEM_QUALITY_COLORS, quality))
end

-- "Medium, Head, Divines" / "Bow, Precise" / "Ring, Arcane" / the item type for glyphs
local function KindText(bag, slot)
    local parts = {}
    local weapon = GetItemWeaponType(bag, slot)
    local armor = GetItemArmorType(bag, slot)
    local equip = GetItemEquipType(bag, slot)
    if weapon ~= WEAPONTYPE_NONE then
        parts[#parts + 1] = GetString("SI_WEAPONTYPE", weapon)
    else
        if armor ~= ARMORTYPE_NONE then parts[#parts + 1] = GetString("SI_ARMORTYPE", armor) end
        if equip ~= EQUIP_TYPE_INVALID then
            parts[#parts + 1] = GetString("SI_EQUIPTYPE", equip)
        else
            parts[#parts + 1] = GetString("SI_ITEMTYPE", GetItemType(bag, slot))
        end
    end
    local trait = GetItemTrait(bag, slot)
    if trait ~= ITEM_TRAIT_TYPE_NONE then parts[#parts + 1] = GetString("SI_ITEMTRAITTYPE", trait) end
    return table.concat(parts, ", ")
end

local function Ticked()
    local n = 0
    for i = 1, #pop.list do
        if ZO_CheckButton_IsChecked(pop.rows[i].check) then n = n + 1 end
    end
    return n
end

local function UpdateYes()
    local n = Ticked()
    pop.yes:SetText(zo_strformat(GetString(SI_FURYSQUALITYOFLIFE_DECONSTRUCT_N), tostring(n)))
    pop.yes:SetEnabled(n > 0)
end

-- `left`: true when the station closed with the pop-up still open
local function ClosePop(go, left)
    if not pop or pop.win:IsHidden() then return end
    ClearTooltip(ItemTooltip)
    pop.win:SetHidden(true)
    if go then
        local approved, kept = {}, 0
        for i, item in ipairs(pop.list) do
            if ZO_CheckButton_IsChecked(pop.rows[i].check) then
                approved[item.key] = true   -- the item that was listed, whatever sits in that slot now
            else
                kept = kept + 1
            end
        end
        pop.list = {}
        Go(approved, kept)
    else
        local n = #pop.list
        pop.list = {}
        run = nil
        if left then
            Skipped(GetString(SI_FURYSQUALITYOFLIFE_AUTO_DECONSTRUCT_DIDN_T_RUN_YOU_2))
        else
            Skipped(CountLine(n, SI_FURYSQUALITYOFLIFE_NOT_NOW_1_ITEM_KEPT, SI_FURYSQUALITYOFLIFE_NOT_NOW_N_ITEMS_KEPT))
        end
    end
end

local function MakeRow(index)
    local T = QOL.Theme
    local name = "FurysQualityOfLife_DeconPopRow" .. index
    local row = WINDOW_MANAGER:CreateControl(name, pop.child, CT_CONTROL)
    row:SetDimensions(POP_W - 2 * POP_PAD - 20, ROW_H)
    row:SetAnchor(TOPLEFT, pop.child, TOPLEFT, 0, (index - 1) * ROW_H)
    row:SetMouseEnabled(true)
    local hl = T.Rect(name .. "Highlight", row, T.VIOLET, DL_BACKGROUND, 1)
    hl:SetAnchorFill(row)
    hl:SetAlpha(0.12)
    hl:SetHidden(true)
    local divider = T.Rect(name .. "Line", row, T.EDGE, DL_BACKGROUND, 1)
    divider:SetAnchor(BOTTOMLEFT, row, BOTTOMLEFT, 0, 0)
    divider:SetAnchor(BOTTOMRIGHT, row, BOTTOMRIGHT, 0, 0)
    divider:SetHeight(1)
    divider:SetAlpha(0.4)

    local check = WINDOW_MANAGER:CreateControlFromVirtual(name .. "Check", row, "ZO_CheckButton")
    check:SetAnchor(LEFT, row, LEFT, 6, 0)
    ZO_CheckButton_SetToggleFunction(check, UpdateYes)
    local icon = WINDOW_MANAGER:CreateControl(name .. "Icon", row, CT_TEXTURE)
    icon:SetDimensions(32, 32)
    icon:SetAnchor(LEFT, row, LEFT, 34, 0)
    local set = WINDOW_MANAGER:CreateControl(name .. "Set", row, CT_LABEL)
    set:SetFont(T.FONT_SMALL)
    set:SetDimensions(170, 20)
    set:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
    set:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
    set:SetAnchor(RIGHT, row, RIGHT, -8, 0)
    local label = WINDOW_MANAGER:CreateControl(name .. "Name", row, CT_LABEL)
    label:SetFont(T.FONT_BODY)
    label:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
    label:SetHeight(22)
    label:SetAnchor(TOPLEFT, icon, TOPRIGHT, 10, -4)
    label:SetAnchor(RIGHT, set, LEFT, -10, 0, ANCHOR_CONSTRAINS_X)
    local sub = WINDOW_MANAGER:CreateControl(name .. "Sub", row, CT_LABEL)
    sub:SetFont(T.FONT_SMALL)
    sub:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
    sub:SetHeight(18)
    T.Paint(sub, T.MUTED)
    sub:SetAnchor(TOPLEFT, label, BOTTOMLEFT, 0, 0)
    sub:SetAnchor(RIGHT, set, LEFT, -10, 0, ANCHOR_CONSTRAINS_X)

    row:SetHandler("OnMouseEnter", function()
        hl:SetHidden(false)
        local item = pop.list[index]
        if not item then return end
        InitializeTooltip(ItemTooltip, pop.win, RIGHT, -8, 0, LEFT)
        ItemTooltip:SetBagItem(item.bag, item.slot)
    end)
    row:SetHandler("OnMouseExit", function()
        hl:SetHidden(true)
        ClearTooltip(ItemTooltip)
    end)
    -- a click anywhere on the row flips its tick
    row:SetHandler("OnMouseUp", function(_, button, upInside)
        if upInside and button == MOUSE_BUTTON_INDEX_LEFT then
            ZO_CheckButton_SetCheckState(check, not ZO_CheckButton_IsChecked(check))
            UpdateYes()
        end
    end)
    return { control = row, check = check, icon = icon, label = label, sub = sub, set = set }
end

local function BuildPop()
    local T = QOL.Theme
    local name = "FurysQualityOfLife_DeconPop"
    local win = WINDOW_MANAGER:CreateTopLevelWindow(name)
    -- The game's pop-up layer (LibFury), not DT_HIGH, so game pop-ups show over it
    win:SetDrawTier(T.POPUP_TIER)
    win:SetDrawLevel(T.POPUP_LEVEL)
    win:SetDrawLayer(DL_OVERLAY)
    win:SetMouseEnabled(true)
    win:SetMovable(true)
    win:SetClampedToScreen(true)
    win:SetWidth(POP_W)
    win:SetAnchor(CENTER, GuiRoot, CENTER, 0, -40)
    win:SetHidden(true)
    local edge = T.Rect(name .. "Edge", win, T.EDGE, DL_BACKGROUND, 0)
    edge:SetAnchorFill(win)
    local fill = T.Rect(name .. "Fill", win, T.PANEL, DL_BACKGROUND, 1)
    fill:SetAnchor(TOPLEFT, win, TOPLEFT, 1, 1)
    fill:SetAnchor(BOTTOMRIGHT, win, BOTTOMRIGHT, -1, -1)
    local line = T.Rect(name .. "TopLine", win, T.VIOLET, DL_BACKGROUND, 2)
    line:SetAnchor(TOPLEFT, win, TOPLEFT, 1, 1)
    line:SetAnchor(TOPRIGHT, win, TOPRIGHT, -1, 1)
    line:SetHeight(2)

    local title = WINDOW_MANAGER:CreateControl(name .. "Title", win, CT_LABEL)
    title:SetFont(T.FONT_SECTION)
    T.Paint(title, T.TEXT)
    title:SetText(GetString(SI_FURYSQUALITYOFLIFE_AUTO_DECONSTRUCT))
    title:SetAnchor(TOPLEFT, win, TOPLEFT, POP_PAD, 16)
    local summary = WINDOW_MANAGER:CreateControl(name .. "Summary", win, CT_LABEL)
    summary:SetFont(T.FONT_BODY)
    summary:SetWidth(POP_W - 2 * POP_PAD)
    T.Paint(summary, T.SUB)
    summary:SetAnchor(TOPLEFT, title, BOTTOMLEFT, 0, 8)

    local scroll = WINDOW_MANAGER:CreateControlFromVirtual(name .. "Scroll", win, "ZO_ScrollContainer")
    scroll:SetAnchor(TOPLEFT, summary, BOTTOMLEFT, 0, 10)
    scroll:SetWidth(POP_W - 2 * POP_PAD)

    local yes = T.Button(name .. "Yes", win, GetString(SI_LIBFURY_W_DECONSTRUCT), function() ClosePop(true) end,
        GetString(SI_FURYSQUALITYOFLIFE_DECONSTRUCTS_THE_TICKED_ITEMS_THIS_CAN), "danger")
    yes:SetDimensions(170, 30)
    yes:SetAnchor(BOTTOMRIGHT, win, BOTTOMRIGHT, -POP_PAD, -16)
    local no = T.Button(name .. "No", win, GetString(SI_FURYSQUALITYOFLIFE_NOT_NOW), function() ClosePop(false) end,
        GetString(SI_FURYSQUALITYOFLIFE_LEAVES_EVERYTHING_AS_IT_IS_ESC))
    no:SetDimensions(120, 30)
    no:SetAnchor(RIGHT, yes, LEFT, -10, 0)

    -- Esc: an invisible text box holds the keyboard while the pop-up is open
    local keys = WINDOW_MANAGER:CreateControl(name .. "Keys", win, CT_EDITBOX)
    keys:SetFont(T.FONT_BODY)
    keys:SetDimensions(1, 1)
    keys:SetAlpha(0)
    keys:SetAnchor(TOPLEFT, win, TOPLEFT, 0, 0)
    keys:SetHandler("OnEscape", function() ClosePop(false) end)
    keys:SetHandler("OnTextChanged", function(self) if self:GetText() ~= "" then self:SetText("") end end)
    win:SetHandler("OnMouseUp", function() keys:TakeFocus() end)

    pop = { win = win, summary = summary, scroll = scroll, child = GetControl(scroll, "ScrollChild"),
        yes = yes, keys = keys, rows = {}, list = {} }
end

local function Ask(list)
    if IsInGamepadPreferredMode() then
        -- the gamepad keeps the plain question (this window is for mouse and keyboard)
        local counts, approved, visit = {}, {}, here
        for _, item in ipairs(list) do
            counts[item.quality] = (counts[item.quality] or 0) + 1
            approved[item.key] = true
        end
        local total, split = CountText(counts)
        QOL.Theme.Confirm(GetString(SI_FURYSQUALITYOFLIFE_AUTO_DECONSTRUCT),
            CountLine(total, SI_FURYSQUALITYOFLIFE_DECONSTRUCT_1_ITEM_QUESTION, SI_FURYSQUALITYOFLIFE_DECONSTRUCT_N_ITEMS_QUESTION, split),
            GetString(SI_LIBFURY_W_DECONSTRUCT),
            function() if here == visit then Go(approved, 0) end end, function()
                if here ~= visit then return end   -- an answer after leaving is about no station
                run = nil
                Skipped(CountLine(total, SI_FURYSQUALITYOFLIFE_NOT_NOW_1_ITEM_KEPT, SI_FURYSQUALITYOFLIFE_NOT_NOW_N_ITEMS_KEPT))
            end, "danger")
        return
    end
    if not pop then BuildPop() end
    pop.list = list
    local counts = {}
    for i, item in ipairs(list) do
        counts[item.quality] = (counts[item.quality] or 0) + 1
        local row = pop.rows[i] or MakeRow(i)
        pop.rows[i] = row
        local bag, slot = item.bag, item.slot
        local link = GetItemLink(bag, slot)
        row.icon:SetTexture((GetItemInfo(bag, slot)))
        row.label:SetText(zo_strformat("<<1>>", GetItemName(bag, slot)))
        row.label:SetColor(QualityColor(item.quality):UnpackRGBA())
        row.sub:SetText(bag ~= BAG_BACKPACK and zo_strformat(GetString(SI_FURYSQUALITYOFLIFE_KIND_BANK), KindText(bag, slot))
            or KindText(bag, slot))
        local hasSet, setName = GetItemLinkSetInfo(link, false)
        if hasSet then
            row.set:SetText(zo_strformat("<<1>>", setName))
            QOL.Theme.Paint(row.set, QOL.Theme.SUB)
        elseif GetItemEquipType(bag, slot) ~= EQUIP_TYPE_INVALID then
            row.set:SetText(GetString(SI_FURYSQUALITYOFLIFE_NO_SET))
            QOL.Theme.Paint(row.set, QOL.Theme.MUTED)
        else
            row.set:SetText("")
        end
        ZO_CheckButton_SetCheckState(row.check, true)
        row.control:SetHidden(false)
    end
    for i = #list + 1, #pop.rows do pop.rows[i].control:SetHidden(true) end

    local total, split = CountText(counts)
    pop.summary:SetText(CountLine(total, SI_FURYSQUALITYOFLIFE_N1_ITEM_UNTICK_ANY_YOU_WANT_TO_KEEP,
        SI_FURYSQUALITYOFLIFE_N_ITEMS_UNTICK_ANY_YOU_WANT_TO_KEEP, split))
    local listH = zo_min(#list, ROWS_SHOWN) * ROW_H
    pop.child:SetHeight(#list * ROW_H)
    pop.scroll:SetHeight(listH)
    ZO_Scroll_ResetToTop(pop.scroll)
    UpdateYes()
    pop.win:SetHeight(16 + 30 + 8 + pop.summary:GetTextHeight() + 10 + listH + 16 + 30 + 16)
    QOL.Theme.FadeIn(pop.win)
    pop.win:SetHidden(false)
    pop.keys:TakeFocus()
end

local function Start()
    waitingForRefine = false
    if not here then return end
    -- A writ for this station goes first; auto deconstruct starts once its items are made (not at a
    -- deconstruction assistant, where nothing is crafted) The checks come first, then the writ wait
    -- (only "craft this" steps count)
    local reason, room = BlockedBecause()
    if reason then
        writWaitingDecon = false
        local line = zo_strformat(GetString(SI_FURYSQUALITYOFLIFE_AUTO_DECONSTRUCT_DIDN_T_RUN_REASON), reason)
        if room then DidNot(line) else Skipped(line) end
        return
    end
    local step = here.craft and QOL.CraftChecks.HasWrit(here.craft)
    if step and QOL.CraftChecks.WhenWritDone("decon", here.craft, Start) then
        local name = QOL.CraftChecks.CRAFT_NAMES[here.craft] or GetString(SI_FURYSQUALITYOFLIFE_ENCHANTING)
        writWaitingDecon = true
        Waiting(zo_strformat(GetString(SI_FURYSQUALITYOFLIFE_AUTO_DECONSTRUCT_WAITING_FOR_WRIT), name, step))
        return
    end
    writWaitingDecon = false
    local left = {}
    local list = Collect(left)
    if #list == 0 then
        Ran(GetString(SI_FURYSQUALITYOFLIFE_AUTO_DECONSTRUCT_RAN_NOTHING_TO_DECONSTRUCT) .. LeftSuffix(left))
        return
    end
    run = { counts = {}, tried = {}, left = left, done = 0 }
    if QOL.SV().deconAsk ~= false then
        Ask(list)
    else
        Go(nil)
    end
end

-- auto refine calls this when it finishes
function QOL.AutoDeconAfterRefine()
    if not waitingForRefine then return end
    local visit = here
    zo_callLater(function() if here == visit then Start() end end, 300)
end

-- nil at a station with nothing to deconstruct (alchemy, cooking...), else whether it is ticked
local function StationTicked(craftType, assistant)
    local sv = QOL.SV()
    if assistant then return sv.atAssistant ~= false end
    if craftType == CRAFTING_TYPE_ENCHANTING then return sv.atEnchanting ~= false end
    local field = SMITHING[craftType]
    if field == nil then return nil end
    return sv[field] ~= false
end

local function OnStationOpened(_, craftType, _, craftMode)
    local assistant = ZO_Smithing_IsUniversalDeconstructionCraftingMode(craftMode)
    local ticked = StationTicked(craftType, assistant)
    if ticked == nil then return end
    if not ticked then
        Skipped(GetString(SI_FURYSQUALITYOFLIFE_AUTO_DECONSTRUCT_DIDN_T_RUN_THIS))
        return
    end
    local visit = { craft = (not assistant) and craftType or nil }
    here = visit
    run = nil
    -- after the station's own screens are up, and after auto refine has started
    zo_callLater(function()
        if here ~= visit then return end
        if QOL.AutoRefineBusy and QOL.AutoRefineBusy() then
            waitingForRefine = true
            refineOnWrit = QOL.AutoRefineWritWaiting()
            Waiting(GetString(SI_FURYSQUALITYOFLIFE_AUTO_DECONSTRUCT_WAITING_AUTO_REFINE_GOES))
        else
            Start()
        end
    end, 600)
end

local function OnStationClosed()
    if pop then ClosePop(false, true) end
    if here and (waitingForRefine or writWaitingDecon) then
        if writWaitingDecon or refineOnWrit then
            Skipped(GetString(SI_FURYSQUALITYOFLIFE_AUTO_DECONSTRUCT_DIDN_T_RUN_YOU_4))
        else
            Skipped(GetString(SI_FURYSQUALITYOFLIFE_AUTO_DECONSTRUCT_DIDN_T_RUN_YOU_5))
        end
    end
    writWaitingDecon, refineOnWrit = false, false
    here = nil
    waitingForRefine = false
    QOL.CraftChecks.StopWritWait("decon")
    tick = tick + 1   -- drops any step still scheduled
    if run then Finish() end
end

-- Listens only while the switch is on.
local listening = false
function QOL.RefreshAutoDecon()
    local on = QOL.SV().autoDecon == true
    if on == listening then return end
    listening = on
    if on then
        EVENT_MANAGER:RegisterForEvent(EVENT_NAME, EVENT_CRAFTING_STATION_INTERACT, OnStationOpened)
        EVENT_MANAGER:RegisterForEvent(EVENT_NAME, EVENT_END_CRAFTING_STATION_INTERACT, OnStationClosed)
    else
        EVENT_MANAGER:UnregisterForEvent(EVENT_NAME, EVENT_CRAFTING_STATION_INTERACT)
        EVENT_MANAGER:UnregisterForEvent(EVENT_NAME, EVENT_END_CRAFTING_STATION_INTERACT)
        OnStationClosed()
    end
end
