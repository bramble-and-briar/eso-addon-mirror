-- Blackmoon Herald. Copyright 2026 Soral. All rights reserved. Free for personal use, see LICENSE.txt.
-- Our own windows at the crafting stations. Each one takes the place of the game's window, whose
-- parts are only hidden: one click brings them back. Nothing is made or taken apart without a
-- click, taking apart wants a second one, and locked things are never used or shown.
-- A station whose window another addon replaces is left alone, so there is only ever one.
local HUD = BlackmoonHerald
local WM, EM = WINDOW_MANAGER, EVENT_MANAGER
local NAME = "BlackmoonHeraldCraft"
local GOOD, BAD, NOTE, GOLD, WHITE = { 0.6, 0.85, 0.52 }, { 0.95, 0.5, 0.4 }, { 0.75, 0.72, 0.65 }, { 0.93, 0.74, 0.36 }, { 0.96, 0.9, 0.78 }
local BIG, BODY, SMALL = "$(ANTIQUE_FONT)|24|soft-shadow-thick", "$(BOLD_FONT)|18|soft-shadow-thin", "$(MEDIUM_FONT)|15|soft-shadow-thin"
local HEIGHT, LIST_Y, ROW, ROWS = 880, 200, 42, 11
local Kit, X, W -- the pieces of Settings.lua, the left edge and the width of the right side

-- Herbs worth a lot of gold: used last.
HUD.PRECIOUS_HERBS = { [30161] = true, [30164] = true, [139019] = true, [139020] = true, [150669] = true, [150670] = true, [150671] = true, [150672] = true, [150731] = true, [150789] = true }

local STATIONS = {}
local open -- the station whose window is up

local function Guard(func) return HUD.Guarded("craftError", nil, func) end
local function Clean(text) return zo_strformat("<<C:1>>", text or "") end
local function Paint(label, colour) label:SetColor(colour[1], colour[2], colour[3], 1) end
local function Text(parent, name, font, x, y, width, height, align, colour)
    return HUD.Page.Text(parent, name, font, x, y, width, height, align or TEXT_ALIGN_LEFT, colour[1], colour[2], colour[3])
end
local function Quality(quality) return { GetInterfaceColor(INTERFACE_COLOR_TYPE_ITEM_QUALITY_COLORS, quality) } end

-- Bag, bank and craft bag, without anything that is locked.
local function EachItem(bags, run)
    for _, bag in ipairs(bags) do
        if bag == BAG_VIRTUAL then
            local slot = GetNextVirtualBagSlotId(nil)
            while slot do
                run(bag, slot)
                slot = GetNextVirtualBagSlotId(slot)
            end
        else
            for slot = 0, GetBagSize(bag) - 1 do
                if GetItemId(bag, slot) ~= 0 and not IsItemPlayerLocked(bag, slot) then run(bag, slot) end
            end
        end
    end
end

-- One window at a time: ours or the game's ---------------------------------------------------

function HUD.CraftWanted(key) return HUD.sv.craft[key] ~= false end

-- The dark panels that the game puts behind its window: empty while ours is up.
local PANELS, hidden = { "ZO_SharedRightPanelBackground", "ZO_SharedRightBackground", "ZO_SharedTreeUnderlay" }, {}
local function HidePanels()
    for _, name in ipairs(PANELS) do
        local panel = _G[name]
        if panel and not panel:IsControlHidden() then
            panel:SetHidden(true)
            hidden[panel] = true
        end
    end
end
local function ShowPanels()
    for panel in pairs(hidden) do panel:SetHidden(false) end
    hidden = {}
end

local back -- the small button that leads from the game's window to ours
local PadShow, PadGame -- the same two with a controller, further down
local function ShowOurs(station)
    open = station
    if HUD.IsPad() then return PadShow(station) end
    station.ToOurs()
    HidePanels()
    if back then back:SetHidden(true) end
    if not station.window then station.Create() end
    station.window:SetHidden(false)
    station.Opened()
    HUD.Look.Flare(station.window, 0.6)
    HUD.PlaceWritPanel()
end

local function ShowGames(station, recipes)
    if HUD.IsPad() then return PadGame(station.parent or station) end
    if station.window then station.window:SetHidden(true) end
    station = station.parent or station
    open = nil
    ShowPanels()
    station.ToGame(recipes)
    if not back then
        back = WM:CreateTopLevelWindow(NAME .. "Back")
        back:SetDimensions(240, 44)
        back:SetAnchor(BOTTOM, GuiRoot, BOTTOM, 0, -110)
        back:SetDrawTier(DT_HIGH)
        Kit.Button(back, back, "Button", "Our crafting window", 240, Guard(function() ShowOurs(back.station) end)):SetAnchor(CENTER, back, CENTER, 0, 0)
        HUD.Look.Button(_G[NAME .. "BackButton"])
    end
    back.station = station
    back:SetHidden(false)
    HUD.PlaceWritPanel()
end

local function Leave(station)
    if open and open.parent == station then -- the second window of the same station
        open.window:SetHidden(true)
        HUD.PadFree(open.window)
    end
    open = nil
    if station.window then station.window:SetHidden(true) end
    if back then back:SetHidden(true) end
    if station.window then HUD.PadFree(station.window) end
    if not HUD.IsPad() then station.Left() end
    hidden = {} -- the game shows them again by itself
    ClearTooltip(ItemTooltip)
end

-- Where the panel of the writ helper goes while one of our windows is up.
function HUD.CraftWindow() return open and open.window end

local function Free(station) return HUD.CraftWanted(station.key) and not station.Taken() end

-- With a controller ------------------------------------------------------------------------------
-- The game's station screens steer their lists all the time, so ours is a screen of its own that
-- takes the place of the game's first one. The station stays open while one follows the other.
local PAD_GAME = { enchanting = "gamepad_enchanting_mode", provisioner = "gamepad_provisioner_root", alchemy = "gamepad_alchemy_mode", smithing = "gamepad_smithing_root" }
local padScenes, padStation, gameWanted, padKeys = {}, nil, nil, nil
local function PadScene(station) return "BlackmoonHeraldStation_" .. station.scene end
local function LeaveStation(station) SCENE_MANAGER:Hide(HUD.IsPad() and PadScene(station) or station.scene) end

function PadShow(station, choice)
    if not station.window then station.Create() end
    station.window:SetHidden(false)
    station.Opened(choice)
    local panel = HUD.WritPanel()
    -- On a wide screen the writ panel fits at the left of it, else ours moves aside.
    HUD.PadFit(station.window, zo_clamp(HUD.Page.WIDTH / 2 + 520 - GuiRoot:GetWidth() / 2, 0, zo_max((GuiRoot:GetWidth() - HUD.Page.WIDTH) / 2, 0)))
    HUD.PlaceWritPanel()
    HUD.Look.Flare(station.window, 0.6)
    HUD.PadAttach({ station.window, panel }, function() LeaveStation(station) end)
end
-- A station with two windows of the same look (enchanting): the other one takes the place of this one.
local function Swap(from, to, choice)
    from.window:SetHidden(true)
    ClearTooltip(ItemTooltip)
    open = to
    if HUD.IsPad() then
        HUD.PadFree(from.window)
        return PadShow(to, choice)
    end
    if not to.window then to.Create() end
    to.window:SetHidden(false)
    to.Opened(choice)
    HUD.PlaceWritPanel()
end
function PadGame(station)
    gameWanted = station
    SCENE_MANAGER:Show(PAD_GAME[station.scene])
end
function HUD.PadStationWindow() return HUD.IsPad() and open and open.window end

-- In the game's own screen: the way to ours, and the writ helper's button.
local function PadKeys()
    padKeys = padKeys or {
        alignment = KEYBIND_STRIP_ALIGN_LEFT,
        { keybind = "UI_SHORTCUT_RIGHT_STICK", name = "Our crafting window", visible = function() return padStation ~= nil and Free(padStation) end, callback = Guard(function()
            gameWanted = nil
            SCENE_MANAGER:Show(PadScene(padStation))
        end) },
        { keybind = "UI_SHORTCUT_QUATERNARY", name = function() local p = HUD.WritPanel() return p and p.button.label:GetText() or "" end,
            visible = function() local p = HUD.WritPanel() return p ~= nil and not p:IsHidden() and not p.button:IsHidden() end,
            callback = Guard(function()
                local p = HUD.WritPanel()
                p.button:GetHandler("OnMouseUp")(p.button, MOUSE_BUTTON_INDEX_LEFT, true)
                HUD.PadRefresh()
            end) },
    }
    return padKeys
end
function HUD.PadWritChanged() if padKeys and KEYBIND_STRIP:HasKeybindButtonGroup(padKeys) then KEYBIND_STRIP:UpdateKeybindButtonGroup(padKeys) end end

local function InitPadStation(kind)
    local game = SCENE_MANAGER:GetScene(PAD_GAME[kind])
    if not game or not game.GetInteractionInfo then return end
    local function Which()
        for _, S in pairs(STATIONS) do if S.scene == kind and (kind ~= "smithing" or GetCraftingInteractionType() == S.craft) then return S end end
    end
    local ours = ZO_InteractScene:New("BlackmoonHeraldStation_" .. kind, SCENE_MANAGER, game:GetInteractionInfo())
    ours:AddFragmentGroup(FRAGMENT_GROUP.GAMEPAD_DRIVEN_UI_WINDOW)
    ours:RegisterCallback("StateChange", Guard(function(_, state)
        if state == SCENE_SHOWING then
            local S = Which()
            if S then ShowOurs(S) end
        elseif state == SCENE_HIDDEN and open and open.scene == kind then
            HUD.PadDetach()
            Leave(open)
        end
    end))
    padScenes[#padScenes + 1] = "BlackmoonHeraldStation_" .. kind
    game:RegisterCallback("StateChange", Guard(function(_, state)
        if state == SCENE_SHOWING then
            local S = Which()
            padStation = S
            if S and Free(S) and gameWanted ~= S then
                zo_callLater(Guard(function() if SCENE_MANAGER:IsShowing(PAD_GAME[kind]) then SCENE_MANAGER:Show("BlackmoonHeraldStation_" .. kind) end end), 10)
            else
                KEYBIND_STRIP:AddKeybindButtonGroup(PadKeys())
            end
        elseif state == SCENE_HIDDEN then
            KEYBIND_STRIP:RemoveKeybindButtonGroup(PadKeys())
        end
    end))
end

local function InitPadStations()
    if not ZO_InteractScene or not FRAGMENT_GROUP or not FRAGMENT_GROUP.GAMEPAD_DRIVEN_UI_WINDOW then return end
    for kind in pairs(PAD_GAME) do InitPadStation(kind) end
    EM:RegisterForEvent(NAME .. "Pad", EVENT_END_CRAFTING_STATION_INTERACT, function()
        gameWanted, padStation = nil, nil
        for _, name in ipairs(padScenes) do if SCENE_MANAGER:IsShowing(name) then SCENE_MANAGER:Hide(name) end end
    end)
end

function HUD.CraftState(key)
    local station = STATIONS[key]
    return station.Taken() and station.taken or station.about
end

function HUD.OnCraftCommand(key)
    HUD.sv.craft[key] = not HUD.CraftWanted(key)
    HUD.Print(string.format("Blackmoon Herald: our window for %s is %s.", STATIONS[key].name, HUD.sv.craft[key] and "on, from the next visit to the station" or "off"))
end

-- A window with a list ---------------------------------------------------------------------------

-- Rows with a picture, two lines and something on the right. fill(row, item) writes one.
local function AddList(window, fill, click, link, count, top)
    count, top = count or ROWS, top or LIST_Y
    window.rows, window.items, window.first = {}, {}, 0
    for i = 1, count do
        local row = WM:CreateControl(window:GetName() .. "Row" .. i, window, CT_CONTROL)
        row:SetDimensions(W, ROW)
        row:SetAnchor(TOPLEFT, window, TOPLEFT, X, top + (i - 1) * ROW)
        row:SetMouseEnabled(true)
        row.back = Kit.Flat(window, row, "RowBack" .. i, W, ROW - 2, { 0.85, 0.65, 0.35, 0.05 }, 3)
        row.back:SetAnchor(TOPLEFT, row, TOPLEFT, 0, 0)
        row.icon = WM:CreateControl(window:GetName() .. "RowIcon" .. i, row, CT_TEXTURE)
        row.icon:SetDimensions(34, 34)
        row.icon:SetAnchor(LEFT, row, LEFT, 6, -1)
        row.icon:SetMouseEnabled(false)
        row.name = Text(row, "RowName" .. i, BODY, 50, 0, W - 300, 22, nil, WHITE)
        row.about = Text(row, "RowAbout" .. i, SMALL, 50, 20, W - 300, 20, nil, NOTE)
        row.right = Text(row, "RowRight" .. i, BODY, W - 250, 0, 206, 22, TEXT_ALIGN_RIGHT, GOOD)
        row.below = Text(row, "RowBelow" .. i, SMALL, W - 330, 20, 286, 20, TEXT_ALIGN_RIGHT, NOTE)
        row.star = Text(row, "RowStar" .. i, BIG, W - 34, 4, 30, 32, TEXT_ALIGN_CENTER, NOTE)
        row:SetHandler("OnMouseEnter", Guard(function()
            row.over = true
            window.Shade(row)
            local text = row.item and link(row.item)
            if text and text ~= "" then
                InitializeTooltip(ItemTooltip, row, RIGHT, -12, 0, LEFT)
                ItemTooltip:SetLink(text)
            end
        end))
        row:SetHandler("OnMouseExit", Guard(function()
            row.over = false
            window.Shade(row)
            ClearTooltip(ItemTooltip)
        end))
        row:SetHandler("OnMouseUp", Guard(function(_, mouse, inside) if not inside or not row.item then return end
            if mouse == MOUSE_BUTTON_INDEX_LEFT then return click(row.item) end
            local text = mouse == MOUSE_BUTTON_INDEX_RIGHT and link(row.item)
            if text and text ~= "" then ZO_LinkHandler_InsertLink(zo_strformat(SI_TOOLTIP_ITEM_NAME, (text:gsub("^|H0", "|H1")))) end -- into the chat
        end))
        window.rows[i] = row
    end
    window.count = Text(window, "Count", SMALL, X, top + count * ROW + 2, W, 20, TEXT_ALIGN_RIGHT, NOTE)
    function window.Shade(row)
        local item = row.item
        local alpha = item and item.chosen and 0.24 or row.over and 0.14 or 0.05
        row.back:SetColor(0.85, 0.65, 0.35, alpha)
        HUD.Look.Shade(row)
    end
    function window.Draw()
        window.first = zo_clamp(window.first, 0, zo_max(#window.items - count, 0))
        for i, row in ipairs(window.rows) do
            local item = window.items[window.first + i]
            row.item = item
            row:SetHidden(item == nil)
            if item then
                fill(row, item)
                window.Shade(row)
            end
        end
        window.Count()
    end
    -- With a controller the way from a long list down to the amount is long, so on the picked row left
    -- and right change it. Both windows call this once they know whether an amount is asked for.
    function window.Count()
        local steps = false
        for _, row in ipairs(window.rows) do
            local on = HUD.IsPad() and #window.items > count and row.item ~= nil and row.item.chosen and not window.more:IsHidden()
            row.padStep = on and function(way)
                local button = way > 0 and window.more or window.less
                button:GetHandler("OnMouseUp")(button, MOUSE_BUTTON_INDEX_LEFT, true)
            end or nil
            steps = steps or on
        end
        window.count:SetText(#window.items > count and string.format("%s%d to %d of %d. %s", steps and "Left and right change the amount. " or "", window.first + 1, zo_min(window.first + count, #window.items), #window.items, HUD.MoreHint()) or "")
    end
    -- A controller at the first or last row moves the list, as long as there is more.
    function window.padScroll(control, way)
        local edge = window.rows[way > 0 and count or 1]
        if control ~= edge and control ~= edge.star then return false end
        local first = window.first
        window.first = first + way
        window.Draw()
        return window.first ~= first
    end
    window:SetHandler("OnMouseWheel", Guard(function(_, delta)
        window.first = window.first - delta * 2
        window.Draw()
    end))
end

local function Link(window, name, text, x, y, width, run)
    local l = Text(window, name, BODY, x, y, width, 26, TEXT_ALIGN_CENTER, WHITE)
    l:SetText(text)
    l:SetMouseEnabled(true)
    l:SetHandler("OnMouseUp", Guard(function(_, mouse, inside) if inside and mouse == MOUSE_BUTTON_INDEX_LEFT then run() end end))
    return l
end

-- Where it was dragged to, else the middle: on narrow screens a bit to the right, so that the writ
-- panel fits beside it.
local function PlaceWindow(window)
    window:ClearAnchors()
    local at = HUD.sv.craftPos
    if at then
        window:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, at[1], at[2])
    else
        window:SetAnchor(CENTER, GuiRoot, CENTER, zo_clamp(HUD.Page.WIDTH / 2 + 520 - GuiRoot:GetWidth() / 2, 0, zo_max((GuiRoot:GetWidth() - HUD.Page.WIDTH) / 2, 0)), 0)
    end
end

-- The window that the other stations share -----------------------------------------------------------
-- A station gives: choices (names at the left), game (choices that open the game's window),
-- Read() before each look, List(choice, search) for the rows, Plan(row, amount) for the picked row,
-- Options(choice) for the things to choose above the list, and Many(choice) where rows are ticked.
local Craft = { Text = Text, Clean = Clean, Quality = Quality, EachItem = EachItem, Guard = Guard, GOOD = GOOD, BAD = BAD, NOTE = NOTE, GOLD = GOLD, WHITE = WHITE }
HUD.Craft = Craft

function Craft.Plain(text) return (text or ""):gsub("|c%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|t.-|t", ""):gsub("%s*\n%s*", " ") end
function Craft.Reason(kind) local text = kind and kind ~= 0 and GetString("SI_TRADESKILLRESULT", kind) or "" return text ~= "" and text or "Not possible now" end
function Craft.Level(level, champion) return champion and champion > 0 and "Champion " .. champion or "Level " .. zo_max(level or 1, 1) end
function Craft.Time(seconds)
    if not seconds or seconds <= 0 then return "a moment" end
    local days, hours = zo_floor(seconds / 86400), zo_floor(seconds % 86400 / 3600)
    if days > 0 then return string.format("%d d %d h", days, hours) end
    return hours > 0 and string.format("%d h %d min", hours, zo_floor(seconds % 3600 / 60)) or string.format("%d min", zo_ceil(seconds / 60))
end
local SETS = { BAG_BACKPACK, BAG_BANK, BAG_SUBSCRIBER_BANK }
Craft.BAGS = SETS
function Craft.Where(bag) return bag == BAG_BACKPACK and "In your bag" or bag == BAG_WORN and "You wear it" or bag == BAG_VIRTUAL and "In the craft bag" or "In the bank" end

-- The sound that comes with what is made. list: a list of recipes, else the sound itself.
function Craft.Sound(list, sound)
    local results = HUD.IsPad() and GAMEPAD_CRAFTING_RESULTS or CRAFTING_RESULTS
    if list then sound = select(7, GetRecipeListInfo(list)) end
    if results then results:SetTooltipAnimationSounds(sound and sound ~= "" and sound or SOUNDS.DEFAULT_RECIPE_CRAFTED) end
end

local ASK_FOR = 6 -- seconds in which the second click counts
local TOP_COMMON, ROWS_COMMON = 226, 9
local BELOW = TOP_COMMON + ROWS_COMMON * ROW + 24

function Craft.Station(S)
    if not S.parent then STATIONS[S.key] = S end
    local window, picked, amount, message, picking, plan
    local ticked, askedAt, askedAbout = {}, -100, nil
    S.state = {}

    local function Asked() return GetGameTimeSeconds() - askedAt < ASK_FOR end
    local function AskAgain() -- the first click only asks; true once it is the second
        if Asked() then askedAt = -100 return true end
        askedAt = GetGameTimeSeconds()
        zo_callLater(Guard(function() if window and not window:IsHidden() then S.DrawBelow() end end), ASK_FOR * 1000 + 100)
        return false
    end
    local function Search() return zo_strlower(window.search:GetText() or "") end
    function S.Matches(...)
        local search = Search()
        if search == "" then return true end
        for i = 1, select("#", ...) do
            local text = select(i, ...)
            if text and zo_strlower(text):find(search, 1, true) then return true end
        end
        return false
    end

    -- The lower part: what it takes, how many, the buttons
    function S.DrawBelow()
        local many = not picking and S.Many and S.Many(window.chosen)
        plan = nil
        if picked and not picking and (not many or S.PlanTicked) then plan = S.Plan(picked, amount) end
        if many and S.PlanTicked and not picking then
            local items = {}
            for _, item in ipairs(window.items) do if item.chosen then items[#items + 1] = item end end
            plan = #items > 0 and S.PlanTicked(items, amount) or nil
        end
        local uses, busy = plan and plan.uses or {}, ZO_CraftingUtils_IsPerformingCraftProcess()
        local most = plan and plan.most or 0
        if plan and (amount < 1 or amount > zo_max(most, 1)) then
            amount = zo_clamp(amount, 1, zo_max(most, 1))
            return S.DrawBelow() -- the texts depend on the amount
        end
        for i, line in ipairs(window.uses) do
            local use = uses[i]
            if (#uses > 5) ~= (window.dense or false) then
                line:ClearAnchors()
                line:SetAnchor(TOPLEFT, window, TOPLEFT, X + 6, BELOW + 32 + (i - 1) * (#uses > 5 and 19 or 22))
            end
            line:SetHidden(use == nil)
            if use then
                local need = use[2] * amount
                line:SetText(string.format("%d %s, you have %d", need, use[1], use[3]))
                Paint(line, use[3] >= need and NOTE or BAD)
            end
        end
        window.dense = #uses > 5 -- six materials stand closer
        local counted = plan and most > 0 and not plan.single
        for _, part in ipairs({ window.less, window.amount, window.more, window.most }) do part:SetHidden(not counted) end
        window.Count()
        window.amount:SetText(tostring(amount))
        window.result:SetText(plan and plan.title or HUD.Words(picking and (picking.many and "Tick all that you want. Click the choice above to go back." or "Click what you want.") or #window.items > 0 and not message and (many and S.manyHint or S.Hint and S.Hint(window.chosen) or S.hint) or ""))
        Paint(window.result, plan and plan.colour or plan and WHITE or NOTE)
        window.go:SetHidden(not (plan and most > 0))
        if plan and most > 0 then
            local cost = plan.cost and plan.cost(amount) or 0
            window.go.label:SetText(busy and "Working" or plan.ask and Asked() and plan.ask or string.format(plan.verb or "Make %d", amount) .. (cost > 0 and string.format(" for %d gold", cost) or ""))
        end
        local caution = many and many.caution and many.caution(window.items) -- what of worth is ticked
        local note = caution and (Asked() or not message) and { caution, GOLD } or message or plan and plan.why and { plan.why, plan.whyColour or most > 0 and GOOD or BAD }
        window.message:SetHidden(not note)
        if note then
            window.message:SetText(note[1])
            Paint(window.message, note[2])
        end
        local kinds, pieces = 0, 0
        if many then for _, item in ipairs(window.items) do if item.chosen then kinds, pieces = kinds + 1, pieces + (item.count or 1) end end end
        local destroys = many and many.run
        window.apart:SetHidden(not destroys or pieces == 0)
        window.all:SetHidden(not (many and many.all) or #window.items == 0)
        window.every:SetHidden(not (many and many.every) or #window.items == 0)
        if many and many.every then window.every.label:SetText(many.every) end
        if many and many.all then window.all.label:SetText(kinds > 0 and "Untick all" or many.all) end
        if destroys then
            window.apart.label:SetText(busy and "Working" or string.format(Asked() and many.ask or many.take, pieces))
        end
    end

    local function DrawOptions()
        local options = S.Options and S.Options(window.chosen) or {}
        for i, slot in ipairs(window.slots) do
            local option = options[i]
            slot.option = option
            for n, part in ipairs(slot) do part:SetHidden(option == nil or option.many and n % 2 == 0) end -- no arrows where several can be ticked
            if option then
                slot[1]:SetText(option.name)
                slot[3]:SetText(option.text())
                Paint(slot[3], picking and picking.name == option.name and GOLD or WHITE)
            end
        end
        window.optionHint:SetHidden(#options == 0 or #options > 3)
    end

    local function Refresh()
        if not window or window:IsHidden() then return end
        S.Read(window.chosen)
        local items = {}
        if picking then
            for _, value in ipairs(picking.values()) do
                if S.Matches(value.name, value.about) then
                    if picking.many then value.chosen = value.on else value.chosen = value.value == picking.get() end
                    items[#items + 1] = value
                end
            end
        else
            items = S.List(window.chosen)
            local many = S.Many and S.Many(window.chosen)
            for _, item in ipairs(items) do
                if many then item.chosen = ticked[item.key] == true else item.chosen = picked ~= nil and item.key == picked.key end
                if item.chosen and not many then picked = item end
            end
            if picked and not many then
                local there = false
                for _, item in ipairs(items) do there = there or item == picked end
                if not there then picked = nil end -- filtered out by the search
            end
        end
        window.items = items
        window.heading:SetText(picking and picking.name or S.choices[window.chosen])
        window.empty:SetText(#items > 0 and "" or Search() ~= "" and "Nothing with that in its name or effect." or HUD.Words(S.Empty(window.chosen)))
        DrawOptions()
        window.Draw()
        S.DrawBelow()
    end
    S.Refresh = Refresh

    local function Fill(row, item)
        local many = not picking and S.Many and S.Many(window.chosen)
        row.icon:SetHidden(not item.icon and not item.link)
        if item.icon or item.link then row.icon:SetTexture(item.icon or GetItemLinkIcon(item.link)) end
        row.icon:SetDesaturation(item.grey and 0.8 or 0)
        row.name:SetText(item.name .. (many and many.run and item.count and item.count > 1 and " x " .. item.count or ""))
        Paint(row.name, item.colour or item.grey and NOTE or WHITE)
        row.about:SetText(item.about or "")
        row.right:SetText(item.right or "")
        Paint(row.right, item.rightColour or item.writ and GOLD or item.grey and NOTE or GOOD)
        row.below:SetText(item.below or "")
        Paint(row.below, item.belowColour or NOTE)
        many = many or picking and picking.many and {}
        row.star:SetText(many and (item.chosen and "x" or "") or not picking and item.fav and "*" or "")
        Paint(row.star, many and (many.run and BAD or GOLD) or item.fav and HUD.sv.craftFavourites[item.fav] and GOLD or { 0.35, 0.33, 0.3 })
    end

    local function Click(item)
        message, askedAt = nil, -100
        if picking then
            picking.set(item.value)
            if picking.many and item.value ~= nil then return Refresh() end -- the list stays for the next one
            picking, window.first = nil, 0
            if window.search:GetText() ~= "" then window.search:SetText("") end
        elseif S.Many and S.Many(window.chosen) then
            local most = S.Many(window.chosen).most
            local on = 0
            for _, other in ipairs(window.items) do if other.chosen then on = on + 1 end end
            if not item.chosen and most and on >= most then return end
            ticked[item.key] = not item.chosen or nil
            amount = item.first or 1
        else
            picked, amount = item, item.first or type(item.writ) == "number" and item.writ or 1
        end
        Refresh()
    end

    local function Run()
        if not plan or plan.most < 1 or ZO_CraftingUtils_IsPerformingCraftProcess() then return end
        Refresh() -- as things are now
        if not plan or plan.most < amount then return end
        -- The second click counts only for the very thing that the first one asked about.
        local about = plan.title .. (plan.why or "")
        if about ~= askedAbout then askedAt = -100 end
        askedAbout = about
        if plan.ask and not AskAgain() then return S.DrawBelow() end
        message, S.making = nil, plan.done or string.format("Made: %d x %s", amount * (plan.each or 1), plan.name or plan.title)
        HUD.craftGives = not plan.keeps
        plan.run(amount)
        zo_callLater(Guard(function() Refresh() end), 200)
    end

    local function RunMany()
        local many = S.Many(window.chosen)
        if ZO_CraftingUtils_IsPerformingCraftProcess() then return end
        if not AskAgain() then return S.DrawBelow() end
        S.Read(window.chosen)
        local items = {}
        for _, item in ipairs(S.List(window.chosen)) do if ticked[item.key] then items[#items + 1] = item end end
        PrepareDeconstructMessage()
        local sent, left = 0, 0
        for _, item in ipairs(items) do
            local count = item.count or 1
            if left == 0 and not IsItemPlayerLocked(item.bag, item.slot) and AddItemToDeconstructMessage(item.bag, item.slot, count) then
                sent = sent + count
                ticked[item.key] = nil
            else
                left = left + count
            end
        end
        if sent > 0 then
            S.making = string.format("Deconstructed: %d.%s", sent, left > 0 and string.format(HUD.Words(" %d more did not fit, click again for them."), left) or "")
            HUD.craftGives = true
            SendDeconstructMessage()
        end
        zo_callLater(Guard(function() Refresh() end), 200)
    end

    function S.Create()
        Kit = HUD.Kit
        X, W = Kit.RIGHT_X + 6, Kit.RIGHT_W - 6
        amount = 1
        window = Kit.Window(NAME .. (S.control or S.title), S.title, "Point at a row for the whole description. Drag the window by an empty place.", HEIGHT, not S.away)
        S.window = window
        window.padBack = function() return S.PadBack() end
        window.padLeave = S.game -- these lead to the game's window, so only a choice of its own opens them
        local name = window:GetName()
        window:SetHandler("OnMoveStop", function() HUD.sv.craftPos = { window:GetLeft(), window:GetTop() } end)
        window.heading = Text(window, "Heading", BIG, X, 96, 420, 32, nil, WHITE)
        window.searchName = Text(window, "SearchName", BODY, X + W - 330, 99, 70, 28, TEXT_ALIGN_RIGHT, GOLD)
        window.searchName:SetText("Search")
        local hole = WM:CreateControl(name .. "Hole", window, CT_BACKDROP)
        hole:SetDimensions(250, 30)
        hole:SetAnchor(TOPLEFT, window, TOPLEFT, X + W - 250, 98)
        hole:SetCenterColor(0.02, 0.018, 0.014, 1)
        hole:SetEdgeTexture("", 1, 1, 1)
        hole:SetEdgeColor(0.55, 0.4, 0.2, 1)
        window.search = WM:CreateControlFromVirtual(name .. "Search", hole, "ZO_DefaultEditForBackdrop")
        window.search:SetMaxInputChars(40)
        window.search:SetHandler("OnTextChanged", Guard(function()
            if not window.chosen then return end
            window.first = 0
            Refresh()
        end))

        window.optionHint = Text(window, "OptionHint", SMALL, X, 184, W, 20, TEXT_ALIGN_CENTER, NOTE)
        window.optionHint:SetText("The arrows step. The text between them opens the whole list.")
        -- Up to six things to choose, three in a line. The arrows step, a click on the text shows them all.
        window.slots = {}
        local wide = zo_floor(W / 3)
        for i = 1, 6 do
            local x, y = X + (i - 1) % 3 * wide, 134 + zo_floor((i - 1) / 3) * 44
            local slot = {}
            local function Step(by)
                return function()
                    local option = slot.option
                    if not option then return end
                    local values, at = option.values(), 0
                    for n, value in ipairs(values) do if value.value == option.get() then at = n end end
                    local to = values[zo_clamp(at + by, 1, zo_max(#values, 1))]
                    if to then option.set(to.value) end
                    message, picking, askedAt = nil, nil, -100
                    Refresh()
                end
            end
            slot[1] = Text(window, "OptionName" .. i, SMALL, x + 26, y, wide - 60, 18, TEXT_ALIGN_CENTER, GOLD)
            slot[2] = Link(window, "OptionDown" .. i, "<", x, y + 16, 26, Step(-1))
            slot[3] = Link(window, "OptionText" .. i, "", x + 26, y + 16, wide - 60, function()
                if not slot.option then return end
                picking = not (picking and picking.name == slot.option.name) and slot.option or nil
                window.first, message = 0, nil
                if window.search:GetText() ~= "" then window.search:SetText("") end
                Refresh()
            end)
            slot[4] = Link(window, "OptionUp" .. i, ">", x + wide - 34, y + 16, 26, Step(1))
            window.slots[i] = slot
        end

        AddList(window, Fill, Click, function(item) return item.link or item.Link and item.Link() end, ROWS_COMMON, TOP_COMMON)
        for _, row in ipairs(window.rows) do
            row.star:SetMouseEnabled(true)
            row.star:SetHandler("OnMouseUp", Guard(function(_, _, inside)
                local item = row.item
                if not inside or not item then return end
                if picking or not item.fav or S.Many and S.Many(window.chosen) then return Click(item) end
                HUD.sv.craftFavourites[item.fav] = not HUD.sv.craftFavourites[item.fav] or nil
                Refresh()
            end))
        end
        window.empty = Text(window, "Empty", BODY, X + 40, TOP_COMMON + 60, W - 80, 100, TEXT_ALIGN_CENTER, NOTE)

        local y = BELOW
        Kit.Flat(window, window, "UseLine", W, 1, { 0.55, 0.4, 0.2, 0.9 }, 3):SetAnchor(TOPLEFT, window, TOPLEFT, X, y)
        window.result = Text(window, "Result", BODY, X + 6, y + 6, W - 12, 24, nil, WHITE)
        window.uses = {}
        for i = 1, 6 do window.uses[i] = Text(window, "Use" .. i, BODY, X + 6, y + 32 + (i - 1) * 22, W - 350, 22, nil, NOTE) end
        local function Amount(change)
            return function()
                amount = change == 0 and zo_max(plan and plan.most or 1, 1) or zo_max(amount + change, 1)
                message, askedAt = nil, -100
                S.DrawBelow()
            end
        end
        window.less = Link(window, "Less", "-", X + W - 330, y + 38, 40, Amount(-1))
        window.amount = Text(window, "Amount", BIG, X + W - 290, y + 34, 70, 32, TEXT_ALIGN_CENTER, WHITE)
        window.more = Link(window, "More", "+", X + W - 220, y + 38, 40, Amount(1))
        window.most = Link(window, "Most", "all possible", X + W - 170, y + 38, 160, Amount(0))
        window.message = Text(window, "Message", BODY, X + 6, HEIGHT - 104, W - 12, 24, nil, GOOD)
        window.go = Kit.Button(window, window, "Make", "Make 1", 290, Guard(Run))
        window.go:SetAnchor(TOPLEFT, window, TOPLEFT, X + W - 330, y + 76)
        window.apart = Kit.Button(window, window, "Apart", "Deconstruct", 290, Guard(RunMany))
        window.apart:SetAnchor(TOPLEFT, window, TOPLEFT, X + W - 330, y + 76)
        window.all = Kit.Button(window, window, "All", "Tick all", 220, Guard(function()
            local on = next(ticked) == nil
            ticked, askedAt = {}, -100
            if on then for _, item in ipairs(window.items) do ticked[item.key] = item.plain or nil end end
            Refresh()
        end))
        window.all:SetAnchor(TOPLEFT, window, TOPLEFT, X + 6, y + 76)
        window.every = Kit.Button(window, window, "Every", "Tick everything", 220, Guard(function()
            ticked, askedAt, message = {}, -100, nil
            for _, item in ipairs(window.items) do ticked[item.key] = true end -- what the list shows now
            Refresh()
        end))
        window.every:SetAnchor(TOPLEFT, window, TOPLEFT, X + 236, y + 76)

        -- away: a window to plan with, that opens anywhere
        if not S.away then Kit.Button(window, window, "Game", "The game's window", 220, Guard(function() ShowGames(S, S.gamePage and S.gamePage[window.chosen]) end)):SetAnchor(BOTTOMLEFT, window, BOTTOMLEFT, 30, -20) end
        Kit.Button(window, window, "Close", S.away and "Close" or "Leave", 150, function() if S.away then HUD.HideWindow(window) else LeaveStation(S) end end):SetAnchor(BOTTOMRIGHT, window, BOTTOMRIGHT, -48, -20)
        if not S.away then HUD.AddCross(window, function() LeaveStation(S) end) end -- the other kind has one already
        Kit.AddChoices(window, S.choices, Guard(function(number)
            if S.Elsewhere and S.Elsewhere(number) then return end
            local before = S.last or 1
            message, picked, picking, window.first, ticked, askedAt, amount = nil, nil, nil, 0, {}, -100, 1
            if S.game[number] then
                window.chosen = before
                return ShowGames(S, S.game[number])
            end
            S.last = number
            Refresh()
        end))
        HUD.Look.Station(window, TOP_COMMON, BELOW)
    end

    function S.PadBack()
        if not picking then return false end
        picking, window.first, message = nil, 0, nil
        if window.search:GetText() ~= "" then window.search:SetText("") end
        Refresh()
        return true
    end

    function S.Opened()
        message, picked, picking, ticked, S.making, askedAt, amount = nil, nil, nil, {}, nil, -100, 1
        if window.search:GetText() ~= "" then window.search:SetText("") end
        PlaceWindow(window)
        local choice, writ = S.Start()
        window.Choose(choice or S.last or 1)
        if writ then
            for i, item in ipairs(window.items) do
                if item.writ then
                    window.first = i - 1
                    Click(item)
                    break
                end
            end
        end
    end

    function S.Done()
        if S.making then message, S.making = { S.making, GOOD }, nil end
        if S.Made then S.Made() end
        amount = 1
        Refresh()
    end

    function S.Failed(why)
        message, S.making = { why and why ~= 0 and Craft.Reason(why) or "The station refused it.", BAD }, nil
        Refresh()
    end

    -- The game's window as a whole is hidden, so that nothing in it can come back by itself.
    function S.ToOurs()
        local game = S.Game()
        if S.LeaveRecipes then S.LeaveRecipes() end
        KEYBIND_STRIP:RemoveKeybindButtonGroup(S.Keys())
        game.control:SetHidden(true)
    end
    function S.ToGame(what)
        S.Game().control:SetHidden(false)
        if not KEYBIND_STRIP:HasKeybindButtonGroup(S.Keys()) then KEYBIND_STRIP:AddKeybindButtonGroup(S.Keys()) end
        S.GoTo(what)
    end
    function S.Left() end
    return S
end

-- Enchanting ---------------------------------------------------------------------------------------
do
local TA = { 45850, 45851, 45852, 45853, 45854 } -- the aspect runes, plain to legendary
local TA_NAME = { "Plain", "Fine", "Superior", "Epic", "Legendary" }
-- Potency runes by step: those that add and those that take away.
local ADD = { 45855, 45856, 45857, 45806, 45807, 45808, 45809, 45810, 45811, 45812, 45813, 45814, 45815, 45816, 64509, 68341 }
local TAKE = { 45817, 45818, 45819, 45820, 45821, 45822, 45823, 45824, 45825, 45826, 45827, 45828, 45829, 45830, 64508, 68340 }
-- Each step: what it is for, the character level it needs, the rank of Potency Improvement, and how
-- the game writes a glyph of it: level, first quality code, step between qualities.
local STEPS = {}
for i, s in ipairs({ { 1, 10, 1 }, { 5, 15, 1 }, { 10, 20, 2 }, { 15, 25, 2 }, { 20, 30, 3 }, { 25, 35, 3 }, { 30, 40, 4 }, { 35, 45, 4 }, { 40, 50, 5 } }) do
    STEPS[i] = { text = string.format("Level %d to %d", s[1], s[2]), level = s[1], rank = s[3], code = { i * 5, 19, 1 } }
end
for _, s in ipairs({ { 10, 5, 115, 10 }, { 30, 6, 117, 10 }, { 50, 7, 119, 10 }, { 70, 8, 121, 10 }, { 100, 9, 271, 1 }, { 150, 10, 307, 1 }, { 160, 10, 365, 1 } }) do
    STEPS[#STEPS + 1] = { text = "Champion " .. s[1], champion = s[1], rank = s[2], code = { 50, s[3], s[4] } }
end
-- Glyph, essence rune, and whether the potency adds or takes away.
local GLYPHS = {
    { "Armor", { 26580, 45831, ADD }, { 26582, 45832, ADD }, { 26588, 45833, ADD }, { 68343, 68342, ADD } },
    { "Weapons", { 54484, 45843, ADD }, { 26848, 45838, ADD }, { 5365, 45839, ADD }, { 26844, 45840, ADD }, { 26587, 45837, ADD }, { 26841, 45841, ADD }, { 43573, 45831, TAKE }, { 45868, 45832, TAKE },
        { 45867, 45833, TAKE }, { 68344, 68342, TAKE }, { 45869, 45834, TAKE }, { 26845, 45842, TAKE }, { 26591, 45843, TAKE }, { 5366, 45842, ADD } },
    { "Jewelry", { 26581, 45834, ADD }, { 26583, 45835, ADD }, { 26589, 45836, ADD }, { 166047, 166045, ADD }, { 45883, 45847, ADD }, { 45884, 45848, ADD }, { 45871, 45836, TAKE }, { 45870, 45835, TAKE }, { 166046, 166045, TAKE },
        { 45874, 45846, ADD }, { 45875, 45846, TAKE }, { 45872, 45849, ADD }, { 45873, 45849, TAKE }, { 45885, 45847, TAKE }, { 45886, 45848, TAKE },
        { 26849, 45838, TAKE }, { 5364, 45839, TAKE }, { 43570, 45840, TAKE }, { 26586, 45837, TAKE }, { 26847, 45841, TAKE } },
}
local CHOICES = { "For armor", "For weapons", "For jewelry", "Favorites", "Deconstruct", "Furnishings" }
local FAVOURITES, APART, FURNISHINGS = 4, 5, 6

local S = { key = "enchanting", scene = "enchanting", name = "enchanting", craft = CRAFTING_TYPE_ENCHANTING,
    about = "Glyphs by what they do, with what your runes allow. Deconstructing glyphs too.",
    taken = "Waits: CraftStore replaces this station. Switch off its enchanting window, or CraftStore, to see ours." }
STATIONS.enchanting = S
local window, runes, wanted, picked, amount, message
local F -- the furnishings, at the end
local ticked, askedAt = {}, -100 -- glyphs to take apart

function S.Taken()
    local other = CraftStoreFixedAndImprovedLongClassName
    if not other then return false end
    local options = other.Account and other.Account.options
    return not options or options.userune ~= false
end

-- The game's page behind ours stands on what we do: on "Creation" the game lets the runes speak,
-- and a glyph that is deconstructed there has none, which ends in an error of the game.
local function Page(mode)
    if ENCHANTING.enchantingMode ~= mode then ZO_MenuBar_SelectDescriptor(ENCHANTING.modeBar, mode) end
    ENCHANTING:ClearSelections()
    KEYBIND_STRIP:RemoveKeybindButtonGroup(ENCHANTING.keybindStripDescriptor)
    for _, part in ipairs({ "ModeMenu", "Inventory", "RuneSlotContainer", "ExtractionSlotContainer", "Tooltip" }) do ENCHANTING.control:GetNamedChild(part):SetHidden(true) end
end
function S.ToOurs() Page(ENCHANTING_MODE_CREATION) end

-- The voices of the runes: the game's page notes them before it makes a glyph, so whoever makes one
-- without that page has to do the same.
function HUD.MakeGlyph(...)
    local page, at = ZO_Enchanting_GetVisibleEnchanting(), { ... }
    if page then
        page.potencySound, page.potencyLength = GetRunestoneSoundInfo(at[1], at[2])
        page.essenceSound, page.essenceLength = GetRunestoneSoundInfo(at[3], at[4])
        page.aspectSound, page.aspectLength = GetRunestoneSoundInfo(at[5], at[6])
    end
    CraftEnchantingItem(...)
end

function S.ToGame(recipes)
    ENCHANTING.control:GetNamedChild("ModeMenu"):SetHidden(false)
    ENCHANTING:OnModeUpdated()
    if recipes then ZO_MenuBar_SelectDescriptor(ENCHANTING.modeBar, ENCHANTING_MODE_RECIPES) end
end

-- The next visit must find the game's window whole, in case ours is switched off by then.
function S.Left() ENCHANTING.control:GetNamedChild("ModeMenu"):SetHidden(false) end

local function RuneLink(id) return string.format("|H0:item:%d:20:1:0:0:0:0:0:0:0:0:0:0:0:0:0:0:0:0:0:0|h|h", id) end
local function GlyphLink(id, step, quality)
    local c = STEPS[step].code
    return string.format("|H0:item:%d:%d:%d:0:0:0:0:0:0:0:0:0:0:0:0:0:0:0:0:0:0|h|h", id, c[2] + quality * c[3], c[1])
end

local function CountRunes()
    runes = {}
    EachItem({ BAG_BACKPACK, BAG_BANK, BAG_SUBSCRIBER_BANK, BAG_VIRTUAL }, function(bag, slot)
        local kind = GetItemType(bag, slot)
        if kind == ITEMTYPE_ENCHANTING_RUNE_ASPECT or kind == ITEMTYPE_ENCHANTING_RUNE_ESSENCE or kind == ITEMTYPE_ENCHANTING_RUNE_POTENCY then
            local id = GetItemId(bag, slot)
            local r = runes[id] or { bag = bag, slot = slot, count = 0 }
            r.count = r.count + GetSlotStackSize(bag, slot)
            runes[id] = r
        end
    end)
    -- What the writs in the journal still want, as "potency essence aspect".
    wanted = {}
    for _, n in ipairs(HUD.WritNeeds()) do
        if n.craft == CRAFTING_TYPE_ENCHANTING and not n.bring then
            local p, e, a = GetRunesForItemIdIfKnown(n.id, n.material, n.quality)
            if p then wanted[p .. " " .. e .. " " .. a] = { p, e, a, n.count } end
        end
    end
end

local function Recipe(glyph) return { glyph[3][window.step], glyph[2], TA[window.quality] } end

-- How many of a glyph the runes allow, or why none.
local function Possible(glyph)
    local recipe, at, missing = Recipe(glyph), {}, {}
    for i, id in ipairs(recipe) do
        local r = runes[id]
        if r then at[#at + 1], at[#at + 2] = r.bag, r.slot else missing[#missing + 1] = Clean(GetItemLinkName(RuneLink(id))) end
    end
    if STEPS[window.step].rank > GetNonCombatBonus(NON_COMBAT_BONUS_ENCHANTING_LEVEL) then return 0, "Potency Improvement " .. STEPS[window.step].rank .. " needed" end
    if window.quality - 1 > GetNonCombatBonus(NON_COMBAT_BONUS_ENCHANTING_RARITY_LEVEL) then return 0, "Aspect Improvement " .. window.quality - 1 .. " needed" end
    if #missing > 0 then return 0, "Missing: " .. table.concat(missing, ", ") end
    local most, why = GetMaxIterationsPossibleForEnchantingItem(unpack(at))
    if most < 1 then return 0, why and why ~= 0 and GetString("SI_TRADESKILLRESULT", why) or "Not possible now" end
    -- The game wants the first one alone while a rune is not translated: making it teaches the rune.
    if not AreAllEnchantingRunesKnown(unpack(at)) then return 1, "Teaches you a rune", at end
    return most, nil, at
end

local function Describe(link)
    local _, _, about = GetItemLinkEnchantInfo(link)
    return about and about:gsub("|c%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("%s*\n%s*", " ") or ""
end

local function DrawCraft()
    local show = picked and window.chosen ~= APART
    for i, line in ipairs(window.uses) do line:SetHidden(not show) end
    for _, part in ipairs({ window.less, window.amount, window.more, window.most }) do part:SetHidden(not show) end
    window.Count()
    window.go:SetHidden(true)
    window.message:SetHidden(message == nil)
    if message then
        window.message:SetText(message[1])
        Paint(window.message, message[2])
    end
    if not show then return end
    local most, why, at = Possible(picked)
    amount = zo_clamp(amount, 1, zo_max(most, 1))
    window.result:SetText(Clean(GetItemLinkName(GlyphLink(picked[1], window.step, window.quality))))
    Paint(window.result, Quality(window.quality))
    for i, id in ipairs(Recipe(picked)) do
        local have = runes[id] and runes[id].count or 0
        window.uses[i]:SetText(string.format("%d %s, you have %d", amount, Clean(GetItemLinkName(RuneLink(id))), have))
        Paint(window.uses[i], have >= amount and NOTE or BAD)
    end
    window.amount:SetText(tostring(amount))
    if most > 0 then
        window.go:SetHidden(false)
        local cost = GetCostToCraftEnchantingItem(at[1], at[2], at[3], at[4], at[5], at[6], amount)
        window.go.label:SetText(ZO_CraftingUtils_IsPerformingCraftProcess() and "Working" or string.format("Make %d%s", amount, cost and cost > 0 and string.format(" for %d gold", cost) or ""))
    end
    if not message and why then
        window.message:SetHidden(false)
        window.message:SetText(why)
        Paint(window.message, most > 0 and GOOD or BAD)
    end
end

local function DrawApart()
    local pieces = 0
    for _, item in ipairs(window.items) do if item.chosen then pieces = pieces + item.count end end
    window.apart:SetHidden(pieces == 0)
    window.all:SetHidden(#window.items == 0)
    local rest = false -- the button leaves out what a writ wants
    for _, item in ipairs(window.items) do rest = rest or not item.chosen and not item.writ end
    window.all.label:SetText(rest and "Tick all" or "Untick all")
    window.apart.label:SetText(ZO_CraftingUtils_IsPerformingCraftProcess() and "Working"
        or GetGameTimeSeconds() - askedAt < 6 and string.format("Really deconstruct %d?", pieces) or string.format("Deconstruct %d", pieces))
end

local function List()
    local items, search = {}, zo_strlower(window.search:GetText() or "")
    local favourites = HUD.sv.craftFavourites
    local function Add(glyph)
        local link = GlyphLink(glyph[1], window.step, window.quality)
        local name = Clean(GetItemLinkName(link))
        local about = Describe(link)
        if search ~= "" and not zo_strlower(name .. " " .. about):find(search, 1, true) then return end
        local most, why = Possible(glyph)
        items[#items + 1] = { glyph = glyph, link = link, name = name, about = about, most = most, why = why, chosen = glyph == picked, writ = wanted[table.concat(Recipe(glyph), " ")] }
    end
    for number, group in ipairs(GLYPHS) do
        for i = 2, #group do
            if search ~= "" or window.chosen == number or window.chosen == FAVOURITES and favourites[group[i][1]] then Add(group[i]) end
        end
    end
    window.items = items
    window.empty:SetText(#items > 0 and "" or search ~= "" and "No glyph with that in its name or effect." or HUD.Words("Click the star of a glyph to keep it here."))
end

local function ListApart()
    local items, search = {}, zo_strlower(window.search:GetText() or "")
    EachItem({ BAG_BACKPACK, BAG_BANK, BAG_SUBSCRIBER_BANK }, function(bag, slot)
        local kind = GetItemType(bag, slot)
        if kind ~= ITEMTYPE_GLYPH_ARMOR and kind ~= ITEMTYPE_GLYPH_WEAPON and kind ~= ITEMTYPE_GLYPH_JEWELRY then return end
        local link = GetItemLink(bag, slot)
        local name, about = Clean(GetItemLinkName(link)), Describe(link)
        if search ~= "" and not zo_strlower(name .. " " .. about):find(search, 1, true) then return end
        local key = bag .. ":" .. slot .. ":" .. GetItemId(bag, slot)
        local by = GetItemCreatorName(bag, slot)
        items[#items + 1] = { bag = bag, slot = slot, key = key, link = link, name = name, about = about, count = GetSlotStackSize(bag, slot), quality = GetItemDisplayQuality(bag, slot),
            by = by ~= "" and by, writ = HUD.WritKeeps(bag, slot), chosen = ticked[key] == true }
    end)
    table.sort(items, function(a, b)
        if a.quality ~= b.quality then return a.quality < b.quality end
        if a.name ~= b.name then return a.name < b.name end
        return a.key < b.key
    end)
    window.items = items
    window.empty:SetText(#items > 0 and "" or "No glyphs in your bag or bank. Locked ones are never shown here.")
end

local function Refresh()
    if not window or window:IsHidden() then return end
    local apart = window.chosen == APART
    CountRunes()
    if apart then
        ListApart()
    else
        List()
        local there = false
        for _, item in ipairs(window.items) do there = there or item.chosen end
        if not there then picked = nil end -- filtered out by the search
    end
    for _, part in ipairs(window.makeParts) do part:SetHidden(apart) end
    window.stepText:SetText(STEPS[window.step].text)
    for i, l in ipairs(window.qualities) do
        Paint(l, Quality(i))
        l:SetAlpha(i == window.quality and 1 or 0.6)
        l.line:SetHidden(apart or i ~= window.quality)
    end
    window.apart:SetHidden(true)
    window.all:SetHidden(true)
    window.result:SetText("")
    window.Draw()
    DrawCraft()
    if apart then DrawApart() elseif not picked and #window.items > 0 and not message then window.result:SetText(HUD.Words("Click a glyph to see what it takes.")) Paint(window.result, NOTE) end
end

local function Fill(row, item)
    local apart = item.key ~= nil
    row.icon:SetTexture(GetItemLinkIcon(item.link))
    row.name:SetText(item.name .. (item.count and item.count > 1 and " x " .. item.count or ""))
    Paint(row.name, Quality(apart and item.quality or window.quality))
    row.about:SetText(item.about)
    if apart then
        row.right:SetText(item.writ and "Your writ wants it" or item.bag == BAG_BACKPACK and "In your bag" or "In the bank")
        Paint(row.right, item.writ and GOLD or NOTE)
        row.below:SetText(item.by and "Made by " .. Clean(item.by) or "")
        Paint(row.below, NOTE)
        row.star:SetText(item.chosen and "x" or "")
        Paint(row.star, BAD)
        row.icon:SetDesaturation(0)
        return
    end
    row.right:SetText(item.most > 0 and string.format("%s%d possible", item.writ and "Writ, " or "", item.most) or item.writ and "Writ" or "")
    Paint(row.right, item.writ and GOLD or GOOD)
    row.below:SetText(item.why or "")
    Paint(row.below, item.most > 0 and GOOD or BAD)
    row.icon:SetDesaturation(item.most > 0 and 0 or 0.8)
    row.star:SetText("*")
    Paint(row.star, HUD.sv.craftFavourites[item.glyph[1]] and GOLD or { 0.35, 0.33, 0.3 })
end

local function Click(item)
    message = nil
    if item.key then
        askedAt = -100
        ticked[item.key] = not item.chosen or nil
    else
        picked, amount = item.glyph, item.writ and item.writ[4] or 1
    end
    Refresh()
end

local function Make()
    if not picked or ZO_CraftingUtils_IsPerformingCraftProcess() then return end
    CountRunes()
    local most, _, at = Possible(picked)
    if most < amount then return Refresh() end
    message = nil
    S.making = { Clean(GetItemLinkName(GlyphLink(picked[1], window.step, window.quality))), amount }
    if not HUD.IsPad() then Page(ENCHANTING_MODE_CREATION) end
    HUD.MakeGlyph(at[1], at[2], at[3], at[4], at[5], at[6], amount)
    zo_callLater(Guard(function() Refresh() end), 200)
end

local function TakeApart()
    if ZO_CraftingUtils_IsPerformingCraftProcess() then return end
    if GetGameTimeSeconds() - askedAt >= 6 then
        askedAt = GetGameTimeSeconds()
        DrawApart()
        zo_callLater(Guard(function() if window.chosen == APART and not window:IsHidden() then DrawApart() end end), 6100)
        return
    end
    askedAt = -100
    ListApart() -- as things are now: a slot that has something else in it is no longer ticked
    PrepareDeconstructMessage()
    local sent, left = 0, 0
    for _, item in ipairs(window.items) do
        if item.chosen and not IsItemPlayerLocked(item.bag, item.slot) then
            if left == 0 and AddItemToDeconstructMessage(item.bag, item.slot, item.count) then
                sent = sent + item.count
                ticked[item.key] = nil
            else
                left = left + item.count
            end
        end
    end
    if sent > 0 then
        S.making = { left > 0 and string.format(HUD.Words("%d glyphs. %d more did not fit, click again for them"), sent, left) or sent == 1 and "1 glyph" or sent .. " glyphs", nil }
        if not HUD.IsPad() then Page(ENCHANTING_MODE_EXTRACTION) end
        SendDeconstructMessage()
    end
    zo_callLater(Guard(function() Refresh() end), 200)
end

function S.Create()
    Kit = HUD.Kit
    X, W = Kit.RIGHT_X + 6, Kit.RIGHT_W - 6
    window = Kit.Window(NAME .. "Enchanting", "Enchanting", "Point at a glyph for the whole description. Drag the window by an empty place.", HEIGHT, true)
    S.window = window
    window:SetHandler("OnMoveStop", function() HUD.sv.craftPos = { window:GetLeft(), window:GetTop() } end)
    window.step, window.quality, amount = 1, 1, 1
    window.heading = Text(window, "Heading", BIG, X, 100, 260, 32, nil, WHITE)

    -- Search
    window.searchName = Text(window, "SearchName", BODY, X + W - 330, 103, 70, 28, TEXT_ALIGN_RIGHT, GOLD)
    window.searchName:SetText("Search")
    local hole = WM:CreateControl(NAME .. "EnchantingHole", window, CT_BACKDROP)
    hole:SetDimensions(250, 30)
    hole:SetAnchor(TOPLEFT, window, TOPLEFT, X + W - 250, 102)
    hole:SetCenterColor(0.02, 0.018, 0.014, 1)
    hole:SetEdgeTexture("", 1, 1, 1)
    hole:SetEdgeColor(0.55, 0.4, 0.2, 1)
    window.search = WM:CreateControlFromVirtual(NAME .. "EnchantingSearch", hole, "ZO_DefaultEditForBackdrop")
    window.search:SetMaxInputChars(40)
    window.search:SetHandler("OnTextChanged", Guard(function()
        if not window.chosen then return end
        window.first = 0
        Refresh()
    end))

    -- Level and quality
    local function Step(by)
        return function()
            window.step = zo_clamp(window.step + by, 1, #STEPS)
            message = nil
            Refresh()
        end
    end
    local down = Link(window, "StepDown", "<", X, 150, 36, Step(-1))
    window.stepText = Text(window, "StepText", BODY, X + 36, 150, 150, 26, TEXT_ALIGN_CENTER, WHITE)
    local up = Link(window, "StepUp", ">", X + 186, 150, 36, Step(1))
    window.makeParts = { down, window.stepText, up }
    window.qualities = {}
    for i, name in ipairs(TA_NAME) do
        local x = X + W - 560 + (i - 1) * 112
        local l = Link(window, "Quality" .. i, name, x, 150, 112, function()
            window.quality, message = i, nil
            Refresh()
        end)
        l.line = Kit.Flat(window, window, "QualityLine" .. i, 80, 2, { 0.9, 0.68, 0.32, 0.9 }, 3)
        l.line:SetAnchor(TOPLEFT, window, TOPLEFT, x + 16, 178)
        window.qualities[i] = l
        window.makeParts[#window.makeParts + 1] = l
    end

    AddList(window, Fill, Click, function(item) return item.link end)
    for i, row in ipairs(window.rows) do
        row.star:SetMouseEnabled(true)
        row.star:SetHandler("OnMouseUp", Guard(function(_, _, inside)
            local item = row.item
            if not inside or not item then return end
            if item.key then return Click(item) end
            local id = item.glyph[1]
            HUD.sv.craftFavourites[id] = not HUD.sv.craftFavourites[id] or nil
            Refresh()
        end))
    end
    window.empty = Text(window, "Empty", BODY, X, LIST_Y + 60, W, 30, TEXT_ALIGN_CENTER, NOTE)

    -- What it takes, and the buttons
    local y = LIST_Y + ROWS * ROW + 26
    Kit.Flat(window, window, "UseLine", W, 1, { 0.55, 0.4, 0.2, 0.9 }, 3):SetAnchor(TOPLEFT, window, TOPLEFT, X, y)
    window.result = Text(window, "Result", BODY, X + 6, y + 8, W - 12, 24, nil, WHITE)
    window.uses = {}
    for i = 1, 3 do window.uses[i] = Text(window, "Use" .. i, BODY, X + 6, y + 34 + (i - 1) * 24, 420, 24, nil, NOTE) end
    local function Amount(change)
        return function()
            local most = Possible(picked)
            amount = change == 0 and zo_max(most, 1) or zo_clamp(amount + change, 1, zo_max(most, 1))
            message = nil
            DrawCraft()
        end
    end
    window.less = Link(window, "Less", "-", X + W - 330, y + 40, 40, Amount(-1))
    window.amount = Text(window, "Amount", BIG, X + W - 290, y + 36, 70, 32, TEXT_ALIGN_CENTER, WHITE)
    window.more = Link(window, "More", "+", X + W - 220, y + 40, 40, Amount(1))
    window.most = Link(window, "Most", "all possible", X + W - 170, y + 40, 160, Amount(0))
    window.message = Text(window, "Message", BODY, X + 6, HEIGHT - 84, W - 300, 24, nil, GOOD)
    window.go = Kit.Button(window, window, "Make", "Make 1", 260, Guard(Make))
    window.go:SetAnchor(TOPLEFT, window, TOPLEFT, X + W - 300, y + 78)
    window.apart = Kit.Button(window, window, "Apart", "Deconstruct", 260, Guard(TakeApart))
    window.apart:SetAnchor(TOPLEFT, window, TOPLEFT, X + W - 300, y + 78)
    window.all = Kit.Button(window, window, "All", "Tick all", 180, Guard(function()
        local on = false
        for _, item in ipairs(window.items) do on = on or not item.chosen and not item.writ end
        for _, item in ipairs(window.items) do ticked[item.key] = on and not item.writ or nil end
        askedAt = -100
        Refresh()
    end))
    window.all:SetAnchor(TOPLEFT, window, TOPLEFT, X + 6, y + 78)

    Kit.Button(window, window, "Game", "The game's window", 220, Guard(function() ShowGames(S) end)):SetAnchor(BOTTOMLEFT, window, BOTTOMLEFT, 30, -20)
    Kit.Button(window, window, "Close", "Leave", 150, function() LeaveStation(S) end):SetAnchor(BOTTOMRIGHT, window, BOTTOMRIGHT, -48, -20)
    HUD.AddCross(window, function() LeaveStation(S) end)
    Kit.AddChoices(window, CHOICES, Guard(function(number)
        if number == FURNISHINGS then
            window.chosen = 1
            return Swap(S, F, FURNISHINGS)
        end
        message, picked, window.first = nil, nil, 0
        window.heading:SetText(CHOICES[number])
        Refresh()
    end))
    HUD.Look.Station(window, LIST_Y, LIST_Y + ROWS * ROW + 26)
end

-- Opens with the best level you can make and use, or with what a writ asks for.
function S.Opened(given)
    message, picked, ticked, S.making = nil, nil, {}, nil
    if window.search:GetText() ~= "" then window.search:SetText("") end
    PlaceWindow(window)
    if given then return window.Choose(given) end -- back from the furnishings: level and quality stay
    CountRunes()
    local level, champion, rank = GetUnitLevel("player"), GetUnitEffectiveChampionPoints("player"), GetNonCombatBonus(NON_COMBAT_BONUS_ENCHANTING_LEVEL)
    window.step = 1
    for i, step in ipairs(STEPS) do
        if step.rank <= rank and (step.level and step.level <= level or step.champion and level >= 50 and step.champion <= champion) then window.step = i end
    end
    window.quality = 1
    local choice = window.chosen and window.chosen < APART and window.chosen or 1
    for _, w in pairs(wanted) do
        for i = 1, #STEPS do if ADD[i] == w[1] or TAKE[i] == w[1] then window.step = i end end
        for i = 1, #TA do if TA[i] == w[3] then window.quality = i end end
        for number, group in ipairs(GLYPHS) do
            for i = 2, #group do if group[i][2] == w[2] and group[i][3][window.step] == w[1] then choice, S.first = number, group[i] end end
        end
        break
    end
    window.Choose(choice)
    if S.first then
        local _, w = next(wanted)
        picked, amount, S.first = S.first, w[4], nil
        Refresh()
    end
end

function S.Done()
    if S.making then
        message = { S.making[2] and string.format("Made: %d x %s", S.making[2], S.making[1]) or "Deconstructed: " .. S.making[1], GOOD }
        S.making = nil
    end
    amount = 1
    Refresh()
end

function S.Failed(why)
    message, S.making = { why and why ~= 0 and GetString("SI_TRADESKILLRESULT", why) or "The station refused it.", BAD }, nil
    Refresh()
end
S.Refresh = Refresh

-- The furnishings have the list of the other stations, so they are a window of their own that looks
-- like this one and takes its place.
F = { key = "enchantingFurnishings", parent = S, scene = S.scene, name = S.name, title = "Enchanting", control = "EnchantingFurnishings", craft = S.craft, choices = CHOICES, game = {} }
Craft.Station(F)
Craft.EnchantingFurnishings = F -- its page comes from Furnish.lua
function F.Start() return FURNISHINGS end
function F.Elsewhere(number)
    if number == FURNISHINGS then return false end
    Swap(F, S, number)
    return true
end
-- On "Creation" the game's page would let the runes speak, and a furnishing has none.
function F.BeforeFurnish() if not HUD.IsPad() then Page(ENCHANTING_MODE_EXTRACTION) end end
end

-- Start ----------------------------------------------------------------------------------------------

function HUD.InitCrafting()
    HUD.sv.craftError = nil
    -- Improving and research give no goods. The game knows that only from the page that is open in its
    -- own window, and would say that nothing could be extracted.
    CALLBACK_MANAGER:RegisterCallback("CraftingAnimationsStarted", Guard(function()
        if HUD.craftGives == nil then return end
        local results = HUD.IsPad() and GAMEPAD_CRAFTING_RESULTS or CRAFTING_RESULTS
        if results then results.craftingProcessProducesItems = HUD.craftGives end
        HUD.craftGives = nil
    end))
    -- The runes speak for some seconds: until then the station is busy.
    CALLBACK_MANAGER:RegisterCallback("CraftingAnimationsStopped", Guard(function() if open then open.Refresh() end end))
    InitPadStations()
    for _, S in pairs(STATIONS) do
        local scene = S.scene == "enchanting" and ENCHANTING_SCENE or S.scene == "provisioner" and PROVISIONER_SCENE or S.scene == "alchemy" and ALCHEMY_SCENE or S.scene == "smithing" and SMITHING_SCENE
        if scene then
            scene:RegisterCallback("StateChange", Guard(function(_, state)
                if state == SCENE_SHOWING then
                    if (S.scene ~= "smithing" or GetCraftingInteractionType() == S.craft) and Free(S) then ShowOurs(S) end
                elseif state == SCENE_SHOWN then
                    if open == S then -- what the game put there after us
                        S.ToOurs()
                        HidePanels()
                    end
                elseif state == SCENE_HIDDEN and (open == S or open and open.parent == S or back and back.station == S) then
                    Leave(S)
                end
            end))
        end
    end
    local function Later(name, delay) -- many slots change at once
        return function()
            if not open then return end
            EM:UnregisterForUpdate(NAME .. name)
            EM:RegisterForUpdate(NAME .. name, delay, Guard(function()
                EM:UnregisterForUpdate(NAME .. name)
                if open and not ZO_CraftingUtils_IsPerformingCraftProcess() then open.Refresh() end
            end))
        end
    end
    EM:RegisterForEvent(NAME, EVENT_CRAFT_COMPLETED, function() if open then zo_callLater(Guard(function() if open then open.Done() HUD.Look.Flare(open.window, 1) end end), 400) end end)
    EM:RegisterForEvent(NAME, EVENT_CRAFT_FAILED, Guard(function(_, why) if open then open.Failed(why) end end))
    HUD.HearBags(NAME, Later("Slots", 300), BAG_BACKPACK, BAG_VIRTUAL, BAG_BANK, BAG_SUBSCRIBER_BANK, BAG_WORN) -- all that a station uses
    EM:RegisterForEvent(NAME, EVENT_SMITHING_TRAIT_RESEARCH_STARTED, function() if open then zo_callLater(Guard(function() if open then open.Done() HUD.Look.Flare(open.window, 1) end end), 300) end end)
end

-- The page "Furnishings" of every station -------------------------------------------------------------
-- The plans that this character knows, what each one takes and how many can be made. It stands in this
-- file and not in one of its own, so that /reloadui is enough to get it.
do
-- What the game calls the plans of a craft.
local PLANS = { [CRAFTING_TYPE_BLACKSMITHING] = "Diagrams", [CRAFTING_TYPE_CLOTHIER] = "Patterns", [CRAFTING_TYPE_ENCHANTING] = "Praxis", [CRAFTING_TYPE_ALCHEMY] = "Formulae",
    [CRAFTING_TYPE_PROVISIONING] = "Designs", [CRAFTING_TYPE_WOODWORKING] = "Blueprints", [CRAFTING_TYPE_JEWELRYCRAFTING] = "Sketches" }
local known = {} -- a plan by its place in the game's list: what never changes about it

-- The skills that a plan still needs, or nil.
local function Lacks(p)
    local list = {}
    for i = 1, GetNumRecipeTradeskillRequirements(p.list, p.index) do
        local craft, level = GetRecipeTradeskillRequirement(p.list, p.index, i)
        if GetNonCombatBonus(GetNonCombatBonusLevelTypeForTradeskillType(craft)) < level then
            list[#list + 1] = Craft.Clean(GetAbilityName(GetTradeskillLevelPassiveAbilityId(craft))) .. " " .. level
        end
    end
    return #list > 0 and "Needs " .. table.concat(list, ", ") or nil
end

-- Puts the page into the window of a station, as the choice with that number. game: what opens the
-- same page in the game's window.
function Craft.Furnish(S, PAGE, game)
    local plans, state, old = {}, S.state, {}
    for _, name in ipairs({ "Read", "Options", "List", "Empty", "Plan", "Hint" }) do old[name] = S[name] or function() end end
    S.gamePage = S.gamePage or {}
    S.gamePage[PAGE] = game

    function S.Read(choice)
        if choice ~= PAGE then return old.Read(choice) end
        plans = {}
        for list = 1, GetNumRecipeLists() do
            local index = GetNextKnownRecipeForCraftingStation(list, S.craft, nil)
            while index do
                local key = list * 10000 + index
                local p = known[key]
                if not p then
                    local _, name, parts, _, _, kind = GetRecipeInfo(list, index)
                    local link = GetRecipeResultItemLink(list, index, LINK_STYLE_DEFAULT)
                    p = { key = "plan" .. key, list = list, index = index, parts = parts, furniture = kind == PROVISIONER_SPECIAL_INGREDIENT_TYPE_FURNISHING, name = Craft.Clean(name), link = link,
                        icon = GetItemLinkIcon(link), colour = Craft.Quality(GetItemLinkDisplayQuality(link)), about = Craft.Clean((GetRecipeListInfo(list))) }
                    known[key] = p
                end
                if p.furniture then plans[#plans + 1] = p end
                index = GetNextKnownRecipeForCraftingStation(list, S.craft, index)
            end
        end
    end

    function S.Options(choice)
        if choice ~= PAGE then return old.Options(choice) or {} end
        local values, seen = { { key = "", name = "All kinds", right = #plans .. " known" } }, {}
        for _, p in ipairs(plans) do
            local v = seen[p.about]
            if not v then
                v = { key = p.about, name = p.about, value = p.about, many = 0 }
                seen[p.about], values[#values + 1] = v, v
            end
            v.many = v.many + 1
            v.right = v.many .. " known"
        end
        if #values < 3 then return {} end -- one kind is no choice
        return { { name = "Kind", text = function() return state.furnish or "All kinds" end, values = function() return values end,
            get = function() return state.furnish end, set = function(value) state.furnish = value end } }
    end

    function S.List(choice)
        if choice ~= PAGE then return old.List(choice) end
        local there
        for _, p in ipairs(plans) do there = there or p.about == state.furnish end
        if not there then state.furnish = nil end
        local items = {}
        for _, p in ipairs(plans) do
            if (not state.furnish or p.about == state.furnish) and S.Matches(p.name, p.about) then
                p.lacks, p.most, p.why = Lacks(p), 0, nil
                if not p.lacks then p.most, p.why = GetMaxIterationsPossibleForRecipe(p.list, p.index) end
                p.grey = p.most < 1
                p.right = p.most > 0 and p.most .. " possible" or "Not possible"
                p.below = p.lacks or ""
                if p.most < 1 and not p.lacks then
                    local short = false
                    for i = 1, p.parts do short = short or GetCurrentRecipeIngredientCount(p.list, p.index, i) < GetRecipeIngredientRequiredQuantity(p.list, p.index, i) end
                    p.below = short and "Materials missing" or Craft.Reason(p.why)
                end
                p.sort = p.most > 0 and 1 or p.lacks and 3 or 2
                items[#items + 1] = p
            end
        end
        table.sort(items, function(a, b)
            if a.sort ~= b.sort then return a.sort < b.sort end
            if a.name ~= b.name then return a.name < b.name end
            return a.key < b.key
        end)
        return items
    end

    function S.Hint(choice)
        if choice ~= PAGE then return old.Hint(choice) end
        return "Click a furnishing to see what it takes."
    end

    function S.Empty(choice)
        if choice ~= PAGE then return old.Empty(choice) end
        return string.format("This character knows no furnishing plans for this station yet. Here they are called %s. They turn up in drawers, desks and other furniture you search, and guild traders sell them. Use one in your bag to learn it.", PLANS[S.craft])
    end

    function S.Plan(p, amount)
        if S.window.chosen ~= PAGE then return old.Plan(p, amount) end
        local uses = {}
        for i = 1, p.parts do
            local name = GetRecipeIngredientItemInfo(p.list, p.index, i)
            uses[#uses + 1] = { Craft.Clean(name), GetRecipeIngredientRequiredQuantity(p.list, p.index, i), GetCurrentRecipeIngredientCount(p.list, p.index, i) }
        end
        return { title = p.name, name = p.name, uses = uses, most = p.most, why = p.lacks or p.most < 1 and Craft.Reason(p.why) or nil,
            cost = function(n) return GetCostToCraftProvisionerItem(p.list, p.index, n) end,
            run = function(n)
                if S.BeforeFurnish then S.BeforeFurnish() end
                Craft.Sound(p.list)
                CraftProvisionerItem(p.list, p.index, n)
            end }
    end
end
Craft.Furnish(Craft.EnchantingFurnishings, 6, true)
end
