-- Fury's Inventory Toolset - the inventory window. Every item you own on every account, in a window
-- that sits beside the bag, the bank, the guild bank and house storage, or opens on its own (/ledger
-- window or a key you bind). Filters: account, place, item type, slot, weight, quality and trait, each
-- with several picks at once (any of the picks in one filter, all of the filters together), plus the
-- Find box.

local FIL = FurysInventoryLedger
FIL.browserInner = {}   -- what the Browser files share
local I = FIL.browserInner

FIL.BROWSER_SCENE = "FurysInventoryLedgerBrowser"
local DOCK_GAP   = 30        -- space between the window and the game's bag panel
local REFRESH_MS = 400       -- after an item moves while the window is open

-- The game screens it can sit beside, and the settings key for each.
local DOCK_SCENES = {
    { key = "bag",       scene = "inventory" },
    { key = "bank",      scene = "bank" },
    { key = "guildBank", scene = "guildBank" },
    { key = "houseBank", scene = "houseBank" },
    { key = "houseBank", scene = "furnitureVault" },   -- house storage too, but the game gives it its own screen
}

local built = false
local open = false   -- true from the moment the window starts to show (the game unhides it a moment later)
local fragment
local drops = {}             -- filter name -> drop-down button (LibFury drop-downs)
I.picks = {}             -- filter name -> 0 (everything) or { [value] = true }; remembered
local PICKERS = {
    Account = { all = GetString(SI_FURYSINVENTORYLEDGER_ALL_ACCOUNTS), width = 210,
        tip = GetString(SI_FURYSINVENTORYLEDGER_ACCOUNTS_NONE_TICKED_SHOWS_EVERY_ACCOUNT) },
    Place = { all = GetString(SI_FURYSINVENTORYLEDGER_ALL_PLACES),
        tip = GetString(SI_FURYSINVENTORYLEDGER_PLACES_NONE_TICKED_SHOWS_EVERYWHERE) },
    Slot = { all = GetString(SI_FURYSINVENTORYLEDGER_ANY_SLOT), width = 127,
        tip = GetString(SI_FURYSINVENTORYLEDGER_WHERE_THE_GEAR_IS_WORN) },
    Weight = { all = GetString(SI_FURYSINVENTORYLEDGER_ANY_WEIGHT), width = 127, tip = GetString(SI_FURYSINVENTORYLEDGER_ARMOR_WEIGHT) },
    Quality = { all = GetString(SI_FURYSINVENTORYLEDGER_ANY_QUALITY), width = 127, tip = GetString(SI_FURYSINVENTORYLEDGER_QUALITY) },
    Trait = { all = GetString(SI_FURYSINVENTORYLEDGER_ANY_TRAIT), width = 127,
        tip = GetString(SI_FURYSINVENTORYLEDGER_TRAIT_ONLY_TRAITS_YOU_OWN_ARE) },
}
I.pickedTypes = {}       -- display category -> true; empty = every type
I.sortKey, I.sortUp = "name", true
-- I.entries, I.entriesRev: every item, grouped, built from the saved data
-- I.traitsSeen: trait name -> true, for the Trait picker (by name)
local listening = false

-- Refreshing in steps. When the window opens beside the bag or a bank, or an item moves while it
-- shows, nothing is read or built in that same frame any more.
local browserTask = LibAsync:Create(FIL.name .. "BrowserSteps")
local OPEN_DELAY_MS = 300     -- after the window shows, before the first step
local WAIT_MS = 100           -- while the reader reads what changed: look again this much later
local COMBAT_WAIT_MS = 1000   -- made ahead: never in a fight
local job                     -- the refresh in progress: { build =, warm = }
local shownRev                -- the data the rows on screen were filled from

local function StopSteps()
    job = nil
    browserTask:Cancel()
end

-- Answers true while it wants to be called again (LibAsync's rule for a task function).
local function Step(task)
    if not built or not job or not (open or job.warm) then
        job = nil
        return false
    end
    if not open and IsUnitInCombat("player") then
        task:Delay(COMBAT_WAIT_MS, Step)
        return false
    end
    -- 1. what changed since the last read: the reader reads it (when it is calm), this waits
    if FIL.HasPending() then
        FIL.FlushSoon()
        task:Delay(WAIT_MS, Step)
        return false
    end
    -- 2. the list of everything
    if not I.entries or I.entriesRev ~= FIL.dataRev then
        local b = job.build
        if not b or b.rev ~= FIL.dataRev then   -- a new build, or the data changed under this one
            b = I.NewBuild()
            b.rev, b.todo, b.at, b.sortAt = FIL.dataRev, {}, 1, 1
            FIL.EachContainer(function(cont, acctKey) b.todo[#b.todo + 1] = { cont, acctKey } end, true, FIL.GuildBanksOn())
            job.build = b
            return true
        end
        -- one item of one container
        if b.items then
            local it = b.items[b.item]
            if it then
                I.AddOne(b, b.place, it)
                b.item = b.item + 1
            else
                b.items, b.place = nil, nil
            end
            return true
        end
        local t = b.todo[b.at]
        if t then
            b.at = b.at + 1
            b.place = I.ContainerPlace(t[1], t[2])
            if b.place then b.items, b.item = FIL.Items(t[1]), 1 end
            return true
        end
        -- each item's places, most first
        local entry = b.out[b.sortAt]
        if entry then
            if #entry.places > 1 then table.sort(entry.places, I.MostFirst) end
            b.sortAt = b.sortAt + 1
            return true
        end
        -- the items in name order
        if not b.sorted then
            b.sorted = true
            I.SortByName(b.out)
            return true
        end
        I.traitsSeen = b.traits
        I.entries, I.entriesRev = b.out, b.rev
        job.build = nil
        return true
    end
    -- 3. the rows on screen, only when they are out of date
    job = nil
    if open and shownRev ~= FIL.dataRev then FIL.RefreshBrowser() end
    return false
end

-- Starts the steps `delay` milliseconds from now. Steps under way stop first.
local function StartSteps(delay)
    browserTask:Cancel()
    if job and job.build then job.build.sorted = nil end
    browserTask:Delay(delay, Step)
end

-- Brings the window up to date a moment from now, in steps. Does nothing while it is closed.
function FIL.QueueBrowserRefresh(delay)
    if not built or not open then return end
    job = job or {}
    StartSteps(delay or OPEN_DELAY_MS)
end

-- The places of an entry that pass the account and place filters, and how many pieces they hold.
local function ShownPlaces(entry, f)
    local qty, places = 0, entry.places
    if not (f.account or f.place) then
        for _, p in ipairs(places) do qty = qty + p.qty end
        return qty, places
    end
    places = {}
    for _, p in ipairs(entry.places) do
        if (not f.account or f.account[p.acct] or p.kind == "guildbank") and (not f.place or f.place[p.kind]) then
            places[#places + 1] = p
            qty = qty + p.qty
        end
    end
    return qty, places
end

-- Market value of one row. tally adds up the total and the rows with no price, and notes a price still being read.
local function PriceRow(row, tally)
    local P = FIL.Price
    local link = row.entry.link
    for _, p in ipairs(row.places) do row.sell = row.sell + (p.sell or 0) end
    if row.sell <= 0 then return end
    local worth = P.Worth(link, row.sell)
    if worth == nil then
        P.Want(link)
        tally.reading = true
    elseif P.Get(link) == false then
        row.worth = false
        tally.noPrice = tally.noPrice + 1
    else
        row.worth = worth
        tally.total = tally.total + worth
    end
end

function FIL.RefreshBrowser()
    if not built or not open then return end
    StopSteps()   -- everything is done here and now
    local all = I.Entries()
    shownRev = FIL.dataRev
    I.FillAccounts()
    I.FillTraits()
    I.FillPlaces()
    local f = I.CurrentFilters()
    local rows, pieces = {}, 0
    -- Market value of each row, when it is on
    local P = FIL.Price
    local worthOn = I.WorthWanted()
    I.LayOutWorth(worthOn)
    if worthOn then P.Begin() end
    local tally = { total = 0, reading = false, noPrice = 0 }
    for _, entry in ipairs(all) do
        local qty, places = 0, nil
        if I.Matches(entry, f) then qty, places = ShownPlaces(entry, f) end
        if qty > 0 then
            local row = { entry = entry, qty = qty, places = places, sell = 0 }
            if worthOn then PriceRow(row, tally) end
            rows[#rows + 1] = row
            pieces = pieces + qty
        end
    end
    local total, reading, noPrice = tally.total, tally.reading, tally.noPrice
    I.SortRows(rows)
    I.shown = rows
    I.PaintRows()   -- fixed rows, no scrolling area (see PaintRows)
    I.win:GetNamedChild("Showing"):SetText(I.ShowingText(f))
    if worthOn then
        local T = FIL.Theme
        local lines = {}
        if reading then
            lines[1] = GetString(SI_FURYSINVENTORYLEDGER_WORTH_READING_PRICES)
        else
            lines[1] = zo_strformat(GetString(SI_FURYSINVENTORYLEDGER_WORTH_ABOUT_GOLD), T.GOLD:Colorize(LibFury.Num(total)))
        end
        local old = P.OldText()
        if old then lines[#lines + 1] = T.WARN:Colorize(old) end
        if noPrice > 0 and not reading then
            lines[#lines + 1] = T.WARN:Colorize(zo_strformat(GetString(SI_FURYSINVENTORYLEDGER_ITEMS_HAVE_NO_PRICE_AND_ARE),
                LibFury.Num(noPrice)))
        end
        I.win:GetNamedChild("Worth"):SetText(table.concat(lines, "  "))
        if reading then
            P.Warm("browser", function() if open then FIL.RefreshBrowser() end end)
        end
    end
    I.win:GetNamedChild("Footer"):SetText(zo_strformat(GetString(SI_FURYSINVENTORYLEDGER_ITEMS_PIECES_DOUBLE_CLICK_LINK_IN),
        LibFury.Num(#rows), LibFury.Num(pieces)))
    I.PaintSortHeads()
end

function FIL.SortBrowser(key)
    if I.sortKey == key then I.sortUp = not I.sortUp else I.sortKey, I.sortUp = key, true end
    FIL.RefreshBrowser()
end

function FIL.OnBrowserFind()
    FIL.RefreshBrowser()
end

function FIL.ToggleSetOnly()
    local box = I.win:GetNamedChild("SetOnly")
    ZO_CheckButton_SetCheckState(box, not ZO_CheckButton_IsChecked(box))
    FIL.RefreshBrowser()
end

function FIL.ClearBrowserFilters()
    I.pickedTypes = {}
    I.PaintTypes()
    for name in pairs(drops) do
        I.picks[name] = 0
        I.PaintPicker(name)
    end
    I.win:GetNamedChild("FindBg"):GetNamedChild("Edit"):SetText("")
    ZO_CheckButton_SetCheckState(I.win:GetNamedChild("SetOnly"), false)
    FIL.RefreshBrowser()
end

local function SetFind(text, setOnly)
    ZO_CheckButton_SetCheckState(I.win:GetNamedChild("SetOnly"), setOnly == true)
    I.win:GetNamedChild("FindBg"):GetNamedChild("Edit"):SetText(text)   -- refreshes through OnTextChanged
    FIL.RefreshBrowser()
end

function FIL.ShowingTip(label)
    if label:WasTruncated() then FIL.Theme.ShowTip(label, label:GetText()) end
end

-- Row mouse: hover shows the item, double-click links it, right-click has more
local function ChatLink(link)
    return (link:gsub("^|H0:", "|H1:"))
end

function FIL.BrowserRowEnter(row)
    I.hovered = row
    if row.highlight then row.highlight:SetAlpha(1) end
    local data = row.data
    if not data then return end
    local link = data.entry.link
    if link and link:find(":item:", 1, true) then
        InitializeTooltip(ItemTooltip, row, RIGHT, -12, 0, LEFT)
        ItemTooltip:SetLink(link)
    else
        local lines = {}
        for _, p in ipairs(data.places) do lines[#lines + 1] = p.label .. " x " .. LibFury.Num(p.qty) end
        FIL.Theme.ShowTip(row, { title = data.entry.info.name, text = table.concat(lines, "\n") })
    end
end

function FIL.BrowserRowExit(row)
    if I.hovered == row then I.hovered = nil end
    if row.highlight then row.highlight:SetAlpha(0) end
    ClearTooltip(ItemTooltip)
    FIL.Theme.HideTip()
end

function FIL.BrowserRowDoubleClick(row, button)
    if button ~= MOUSE_BUTTON_INDEX_LEFT or not row.data then return end
    local link = row.data.entry.link
    if link then ZO_LinkHandler_InsertLink(ChatLink(link)) end
end

function FIL.BrowserRowClick(row, button, upInside)
    if button ~= MOUSE_BUTTON_INDEX_RIGHT or not upInside or not row.data then return end
    local entry = row.data.entry
    ClearMenu()
    if entry.link then
        AddMenuItem(GetString(SI_FURYSINVENTORYLEDGER_LINK_IN_CHAT), function() ZO_LinkHandler_InsertLink(ChatLink(entry.link)) end)
    end
    AddMenuItem(GetString(SI_FURYSINVENTORYLEDGER_SHOW_ONLY_THIS_ITEM), function() SetFind(entry.info.name, false) end)
    if entry.info.set and entry.info.set ~= "" then
        AddMenuItem(GetString(SI_FURYSINVENTORYLEDGER_SHOW_THIS_SET), function() SetFind(entry.info.set, true) end)
    end
    ShowMenu(row)
end

-- Gold and bag space pop-ups. Every currency of the accounts ticked in the Account filter (none ticked:
-- all of them) together, then gold per account. Hover or click the coin.
local CURRENCY_WALLETS = { ["Wallet"] = true, ["Bank Wallet"] = true, ["Account Wallet"] = true }

-- "Currencies, all accounts", or the ticked accounts by name (a count when there are many).
local TITLE_NAMES = 3
local function GoldTitle()
    local names = I.PickedNames("Account")
    if #names == 0 then return GetString(SI_FURYSINVENTORYLEDGER_CURRENCIES_ALL_ACCOUNTS) end
    local who = #names > TITLE_NAMES and string.format(GetString(SI_LIBFURY_PICKED), #names) or table.concat(names, ", ")
    return zo_strformat(GetString(SI_FURYSINVENTORYLEDGER_CURRENCIES_OF), who)
end

local function GoldTip()
    local T = FIL.Theme
    local gold = zo_strformat("<<1>>", GetCurrencyName(CURT_MONEY, false, false))
    local perAccount, totals, names = {}, {}, {}
    local accounts = I.Picked("Account")
    FIL.EachContainer(function(cont, acctKey)
        if accounts and not accounts[acctKey] then return end
        for _, it in ipairs(CURRENCY_WALLETS[cont.container] and FIL.Items(cont) or {}) do
            if it.cur and it.n then
                if not totals[it.n] then totals[it.n] = 0; names[#names + 1] = it.n end
                totals[it.n] = totals[it.n] + it.q
                if it.n == gold then perAccount[acctKey] = (perAccount[acctKey] or 0) + it.q end
            end
        end
    end, true)
    -- Gold first, the rest A to Z. The old test said "gold comes before gold", which the game's sort
    -- can refuse with an error.
    table.sort(names, function(a, b)
        if (a == gold) ~= (b == gold) then return a == gold end
        return a < b
    end)
    local lines = {}
    for _, n in ipairs(names) do
        local amount = LibFury.Num(totals[n])
        if n == gold then amount = T.Secret(amount) end
        lines[#lines + 1] = FIL.CurrencyIcon(n) .. n .. ": " .. amount
    end
    local keys = {}
    for k in pairs(perAccount) do keys[#keys + 1] = k end
    table.sort(keys, function(a, b) return perAccount[a] > perAccount[b] end)
    if #keys > 1 then
        lines[#lines + 1] = ""
        lines[#lines + 1] = zo_strformat(GetString(SI_FURYSINVENTORYLEDGER_CURRENCY_PER_ACCOUNT), gold)
        for _, k in ipairs(keys) do
            lines[#lines + 1] = I.ShortAccount(k) .. ": " .. T.Secret(LibFury.Num(perAccount[k]))
        end
    end
    return { title = GoldTitle(),
             text = (#names > 0 and table.concat(lines, "\n") or GetString(SI_FURYSINVENTORYLEDGER_NO_CURRENCIES_READ_YET))
                 .. GetString(SI_FURYSINVENTORYLEDGER_CHARACTERS_BANK_AND_ACCOUNT_WIDE_TOGETHER) }
end

local SPACE_LINES = 12

local function SpaceTip()
    local bags, banks = {}, {}
    FIL.EachContainer(function(cont, acctKey)
        if cont.size and cont.used then
            local free = cont.size - cont.used
            if cont.container == "Backpack" then
                bags[#bags + 1] = { text = FIL.AccountPrefix(acctKey) .. cont.owner, free = free, size = cont.size }
            elseif cont.location == "Bank" then
                banks[#banks + 1] = { text = zo_strformat(GetString(SI_FURYSINVENTORYLEDGER_ACCOUNT_BANK), I.ShortAccount(acctKey)),
                    free = free, size = cont.size }
            end
        end
    end, true)
    local function byFree(a, b) return a.free < b.free end
    table.sort(bags, byFree)
    table.sort(banks, byFree)
    local lines = {}
    for i, b in ipairs(bags) do
        if i > SPACE_LINES then
            lines[#lines + 1] = zo_strformat(GetString(SI_FURYSINVENTORYLEDGER_AND_MORE_CHARACTERS), #bags - SPACE_LINES)
            break
        end
        lines[#lines + 1] = zo_strformat(GetString(SI_FURYSINVENTORYLEDGER_FREE_OF), b.text, b.free, b.size)
    end
    if #banks > 0 then lines[#lines + 1] = "" end
    for _, b in ipairs(banks) do
        lines[#lines + 1] = zo_strformat(GetString(SI_FURYSINVENTORYLEDGER_FREE_OF), b.text, b.free, b.size)
    end
    return { title = GetString(SI_FURYSINVENTORYLEDGER_BAG_SPACE_FULLEST_FIRST), text = #lines > 0 and table.concat(lines, "\n")
        or GetString(SI_FURYSINVENTORYLEDGER_NOTHING_READ_YET) }
end

-- Where it sits: beside the game's bag panel, or on its own where you put it
local function IsAlone()
    return SCENE_MANAGER:IsShowing(FIL.BROWSER_SCENE)
end

-- Movable and resizable both beside the bag and on its own. Each keeps its own place and size
-- (SV.browserSpots.dock / .alone); until you move it, it sits beside the bag panel.
local WIDTH, HEIGHT, MIN_W, MIN_H = 560, 780, 560, 480

local function Spots()
    local sv = FIL.GetSV()
    sv.browserSpots = sv.browserSpots or {}
    return sv.browserSpots
end

local function SpotKey() return IsAlone() and "alone" or "dock" end

local function Place()
    local spot = Spots()[SpotKey()]
    I.win:ClearAnchors()
    if spot then
        I.win:SetDimensions(zo_max(spot.w, MIN_W), zo_max(spot.h, MIN_H))
        I.win:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, spot.x, spot.y)
    elseif IsAlone() then
        I.win:SetDimensions(WIDTH, HEIGHT)
        I.win:SetAnchor(CENTER, GuiRoot, CENTER, 0, 0)
    else
        I.win:SetWidth(WIDTH)
        I.win:SetAnchor(TOPRIGHT, ZO_SharedRightPanelBackground, TOPLEFT, -DOCK_GAP, -20)
        I.win:SetAnchor(BOTTOMRIGHT, ZO_SharedRightPanelBackground, BOTTOMLEFT, -DOCK_GAP, -30)
    end
end

local function SaveSpot()
    Spots()[SpotKey()] = { x = zo_round(I.win:GetLeft()), y = zo_round(I.win:GetTop()),
                           w = zo_round(I.win:GetWidth()), h = zo_round(I.win:GetHeight()) }
end

function FIL.BrowserMoved()
    if open then SaveSpot() end
end

-- Settings button: back beside the bag, and the window's own place, at their first size.
function FIL.ResetBrowserSpot()
    local sv = FIL.GetSV()
    sv.browserSpots = nil
    sv.browserPos = nil
    if built and open then Place() end
end

-- While the window shows, items you move show up in it a moment later.
local function OnItemsChanged()
    EVENT_MANAGER:UnregisterForUpdate(FIL.name .. "BrowserRefresh")
    EVENT_MANAGER:RegisterForUpdate(FIL.name .. "BrowserRefresh", REFRESH_MS, function()
        EVENT_MANAGER:UnregisterForUpdate(FIL.name .. "BrowserRefresh")
        FIL.QueueBrowserRefresh(0)   -- in steps, not all in one frame
    end)
end

local function Listen(on)
    if on == listening then return end
    listening = on
    local name = FIL.name .. "Browser"
    if on then
        EVENT_MANAGER:RegisterForEvent(name, EVENT_INVENTORY_SINGLE_SLOT_UPDATE, OnItemsChanged)
        EVENT_MANAGER:AddFilterForEvent(name, EVENT_INVENTORY_SINGLE_SLOT_UPDATE, REGISTER_FILTER_INVENTORY_UPDATE_REASON,
            INVENTORY_UPDATE_REASON_DEFAULT)
    else
        EVENT_MANAGER:UnregisterForEvent(name, EVENT_INVENTORY_SINGLE_SLOT_UPDATE)
        EVENT_MANAGER:UnregisterForUpdate(FIL.name .. "BrowserRefresh")
    end
end

-- Building it (the first time it is needed)
local function Build()
    if built then return end
    built = true
    I.win = FurysInventoryLedgerBrowser
    local T = FIL.Theme
    T.Window(I.win)
    T.SetTitle(I.win, FIL.title, FIL.version)
    T.CloseTip(I.win:GetNamedChild("Close"))
    T.Resizable(I.win, { minW = MIN_W, minH = MIN_H, save = SaveSpot, moved = SaveSpot })

    I.MakeList()

    -- The six pickers are Fury drop-downs (tick several), and stay as you left them.
    local settings = FIL.GetSettings()
    if type(settings.browserPicks) ~= "table" then settings.browserPicks = {} end
    I.picks = settings.browserPicks
    for name in pairs(PICKERS) do
        if I.picks[name] == nil then I.picks[name] = 0 end
        I.MakePicker(name)
    end
    -- Quality picks saved by earlier builds move to the new ids, once
    if not settings.qualityIds then
        if type(I.picks.Quality) == "table" then
            local moved = {}
            for q in pairs(I.picks.Quality) do moved[q + I.QUALITY_ID] = true end
            I.picks.Quality = next(moved) and moved or 0
        elseif type(I.picks.Quality) == "number" and I.picks.Quality ~= 0 then
            I.picks.Quality = I.picks.Quality + I.QUALITY_ID
        end
        settings.qualityIds = true
    end
    I.FillPlaces()
    local slots = I.EnumChoices("SI_EQUIPTYPE", I.SLOTS)
    table.sort(slots, function(a, b) return a.name < b.name end)
    I.Fill("Slot", slots)
    I.Fill("Weight", I.EnumChoices("SI_ARMORTYPE", { ARMORTYPE_LIGHT, ARMORTYPE_MEDIUM, ARMORTYPE_HEAVY }))
    local qualities = {}
    for q = ITEM_DISPLAY_QUALITY_TRASH, ITEM_DISPLAY_QUALITY_MYTHIC_OVERRIDE do
        qualities[#qualities + 1] = { name = GetString("SI_ITEMDISPLAYQUALITY", q) .. " (" .. (I.QUALITY_WORD[q] or "") .. ")",
            value = q + I.QUALITY_ID }
    end
    I.Fill("Quality", qualities)
    T.Tip(I.win:GetNamedChild("Gold"), GoldTip)
    I.win:GetNamedChild("Gold"):SetHandler("OnClicked", function(self) T.ShowTip(self, GoldTip()) end)
    T.Tip(I.win:GetNamedChild("Space"), SpaceTip)

    I.MakeTypeButtons()
    I.PaintTypes()
    ZO_CheckButton_SetToggleFunction(I.win:GetNamedChild("SetOnly"), function() FIL.RefreshBrowser() end)
    T.Tip(I.win:GetNamedChild("SetOnly"), GetString(SI_FURYSINVENTORYLEDGER_THE_FIND_BOX_LOOKS_AT_SET))
    I.win:GetNamedChild("FindBg"):GetNamedChild("Edit"):SetDefaultText(GetString(SI_FURYSINVENTORYLEDGER_FIND_AN_ITEM_OR_SET))
    T.SkinAll(I.win)

    -- Its own scene for opening it alone (Esc closes it); the same piece sits in the game's screens.
    fragment = ZO_SimpleSceneFragment:New(I.win)
    fragment:RegisterCallback("StateChange", function(_, newState)
        if newState == SCENE_FRAGMENT_SHOWING then
            open = true
            Place()
            Listen(true)
            -- Nothing is read or built in the frame the bag or bank opens
            FIL.QueueBrowserRefresh()
        elseif newState == SCENE_FRAGMENT_HIDDEN then
            open = false
            StopSteps()
            Listen(false)
            ClearTooltip(ItemTooltip)
        end
    end)
    local scene = ZO_Scene:New(FIL.BROWSER_SCENE, SCENE_MANAGER)
    scene:AddFragmentGroup(FRAGMENT_GROUP.MOUSE_DRIVEN_UI_WINDOW)
    scene:AddFragment(fragment)
end

-- Adds or takes the window off the game's screens, as the settings say.
function FIL.ApplyBrowserDock()
    local dock = FIL.GetSettings().browserDock or {}
    local any = false
    for _, d in ipairs(DOCK_SCENES) do any = any or dock[d.key] end
    if not any and not built then return end   -- off means off: nothing built
    Build()
    for _, d in ipairs(DOCK_SCENES) do
        local scene = SCENE_MANAGER:GetScene(d.scene)
        local has = scene and scene:HasFragment(fragment)
        if scene and dock[d.key] and not has then
            scene:AddFragment(fragment)
        elseif scene and not dock[d.key] and has then
            scene:RemoveFragment(fragment)
        end
    end
end

function FIL.ToggleBrowser()
    Build()
    if IsAlone() then
        SCENE_MANAGER:Hide(FIL.BROWSER_SCENE)
    else
        SCENE_MANAGER:Show(FIL.BROWSER_SCENE)
    end
end

function FIL.CloseBrowser()
    if IsAlone() then
        SCENE_MANAGER:Hide(FIL.BROWSER_SCENE)
    else
        SCENE_MANAGER:ShowBaseScene()   -- docked: close the bag screen it sits in, like Esc does
    end
end

-- 25 seconds after login, the list is made ahead when the window sits beside a game screen, so
-- the first bag opening is quick.
function FIL.WarmBrowser()
    -- In steps too, and never in a fight
    if not built or job then return end
    job = { warm = true }
    StartSteps(0)
end

I.drops, I.PICKERS = drops, PICKERS
