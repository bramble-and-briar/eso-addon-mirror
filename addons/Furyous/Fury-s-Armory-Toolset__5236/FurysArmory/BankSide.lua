-- Fury's Armory Toolset: the side window at the bank (2026.12.15.42, Albert: "I want a side window for
-- armory with storage so I can pick while in the bank window ... open the bank, choose anything
-- they want in the Fury's Armory Toolset interface in one place").
--   The main window can't stay open while you talk to a banker, so this small window of its own
--   opens next to the bank or a house storage chest and closes with it. It lists your gear sets,
--   groups or variations (the Show drop-down), says where each one's pieces are, and wears or
--   loads the picked one right there. Store puts the picked one's pieces from your bag into the
--   open bank.
--   Only with Gear storage on, and with its own tick there (on unless you turn it off).
local A = FurysArmory

local ROW_TYPE, ROW_H = 1, 26
local GROUP_TYPE, GROUP_H = 2, 26
local win, built, list, search, showDrop, detail, resize
local buttons = {}
local picked = {}   -- the picked id, by what is shown

local SHOWS = {
    { id = "sets",   label = GetString(SI_FURYSARMORY_GEAR_SETS_2) },
    { id = "groups", label = GetString(SI_FURYSARMORY_GROUPS_3) },
    { id = "vars",   label = GetString(SI_FURYSARMORY_VARIATIONS_2) },
}
local TAGS = { { key = "dps", text = "DPS" }, { key = "heal", text = GetString(SI_FURYSARMORY_HEAL) }, { key = "tank", text = GetString(SI_LIBFURY_W_TANK) } }

local function T() return A.Theme end

function A.BankSideOn() return A.StorageOn() and A.Storage().side ~= false end

-- 2026.12.15.50 (Albert: "I would like to be able to look at armory while my inventory is open
-- too"): the same window next to the inventory. Its own switch, off until you turn it on; it
-- does not need Gear storage. at = where the window is showing: "bank" or "bag".
local at
function A.BagSideOn() return A.IsOn() and A.SV().sideBag == true end

local function Show()
    local sv = A.SV()
    return sv.sideShow or "groups"
end

-- Where a list of pieces is, in a few words: "On now", or a count per place, each place by its
-- name ("5 in bank, 2 in bag"). 2026.12.15.45 (Albert: "I don't like the here, where is here? In
-- my bag, in my bank, laying on the floor?"): no "here", the bank or the chest is named.
local function Where(gear, items)
    if #gear == 0 then return GetString(SI_FURYSARMORY_NO_PIECES), false end
    local on, missing = 0, 0
    local count, order, color = {}, {}, {}
    local function Add(place, tint)
        if not count[place] then
            count[place], color[place] = 0, tint
            order[#order + 1] = place
        end
        count[place] = count[place] + 1
    end
    for _, p in ipairs(A.GearPlan({ gear = gear }, items)) do
        if p.src == "worn" or p.src == "later" then on = on + 1
        elseif p.src == "missing" then missing = missing + 1
        -- 2026.12.20.02 (Voracity): the bag and the bank by their names in your language
        elseif p.src == "bag" then Add(GetString(SI_FURYSARMORY_BAG_2), "5CC2FF")
        elseif p.item.where == GetString(SI_LIBFURY_W_BANK) then Add(GetString(SI_LIBFURY_W_BANK), "FFC857")
        else Add(p.item.where, "FFC857") end   -- a storage chest, by its name
    end
    if on == #gear then return GetString(SI_FURYSARMORY_ON_NOW), true end
    local parts = {}
    if missing > 0 then parts[#parts + 1] = zo_strformat(GetString(SI_FURYSARMORY_C_NOT_FOUND), tostring(A.Theme.HEX.BAD), tostring(missing)) end
    for _, place in ipairs(order) do
        parts[#parts + 1] = zo_strformat(GetString(SI_FURYSARMORY_C_IN), tostring(color[place]), tostring(count[place]), tostring(place))
    end
    if on > 0 then parts[#parts + 1] = zo_strformat(GetString(SI_FURYSARMORY_C_ON), tostring(A.Theme.HEX.GOOD), tostring(on)) end
    return table.concat(parts, ", "), false
end

-- The pieces of a row: { e, u, link } each.
local function GearOf(show, id)
    if show == "sets" then
        local set = A.Sets()[id]
        return set and set.gear or {}
    elseif show == "groups" then
        local group = A.Groups()[id]
        if not group then return {} end
        return (A.GroupPieces(group))
    end
    local var = A.Char().vars[id]
    return var and A.VarSnap(var).gear or {}
end

------------------------------------------------------------------------------
-- Drawing
------------------------------------------------------------------------------
local function SetupRow(row, data)
    A.ThemeRow(row, "FurysArmoryBankRow")   -- 2026.12.19: ESO theme
    row:GetNamedChild("Name"):SetText((data.on and "|t16:16:EsoUI/Art/Inventory/inventory_icon_equipped.dds|t " or "") .. data.name)
    row:GetNamedChild("Where"):SetText(data.where)
    row:GetNamedChild("Pick"):SetHidden(data.id ~= picked[data.show])
    row.data = data
end

local function SetupGroup(row, data)
    A.ThemeRow(row, "FurysArmoryBankGroup")   -- 2026.12.19: ESO theme
    row:GetNamedChild("Name"):SetText(data.text)
end

local function PickedRow()
    local show = Show()
    local id = picked[show]
    if not id then return end
    local name
    if show == "sets" then
        local set = A.Sets()[id]
        name = set and set.name
    elseif show == "groups" then
        local group = A.Groups()[id]
        name = group and group.name
    else
        local var = A.Char().vars[id]
        name = var and var.name
    end
    if name then return show, id, name end
end

local function DrawDetail(items)
    local show, id, name = PickedRow()
    if not show then
        detail:SetText(GetString(SI_FURYSARMORY_PICK_A_ROW_THEN_WEAR_DOUBLE))
        return
    end
    local lines = { "|c" .. A.Theme.HEX.TEXT .. name .. "|r" }
    if show == "sets" then
        lines[#lines + 1] = zo_strformat(GetString(SI_FURYSARMORY_SET_8), tostring(A.KindName(A.Sets()[id].kind)))
    elseif show == "groups" then
        lines[#lines + 1] = table.concat(A.GroupSetNames(A.Groups()[id]), ", ")
    else
        lines[#lines + 1] = zo_strformat(GetString(SI_FURYSARMORY_BASE_4), tostring(A.BaseText(A.Char().vars[id].snap)))
    end
    lines[#lines + 1] = (Where(GearOf(show, id), items))
    detail:SetText(table.concat(lines, "\n"))
end

function A.RefreshBankSide()
    if not built or win:IsHidden() then return end
    local show = Show()
    T().SetDrop(showDrop, { prefix = GetString(SI_LIBFURY_W_SHOW), choices = SHOWS, value = show, min = 318,
        tip = GetString(SI_FURYSARMORY_WHAT_THE_LIST_SHOWS_YOUR_GEAR),
        onPick = function(id)
            A.SV().sideShow = id
            search.edit:SetText("")
            A.RefreshBankSide()
        end })
    local items = A.OwnedItems()
    local rows = {}
    if show == "vars" then
        local live = A.Capture()
        for id, var in pairs(A.Char().vars) do
            local where, on = Where(A.VarSnap(var).gear or {}, items)
            local mine = A.SameBase(var.snap, live)
            rows[#rows + 1] = { show = show, id = id, name = var.name, where = where, on = on and id == A.Char().current,
                                heading = A.BaseText(var.snap), first = mine }
        end
    else
        for id, entry in pairs(show == "groups" and A.Groups() or A.Sets()) do
            local where, on = Where(GearOf(show, id), items)
            rows[#rows + 1] = { show = show, id = id, name = entry.name, where = where, on = on, tags = entry.tags or {} }
        end
    end
    rows = T().SearchRows(rows, search:GetSearch(), function(r) return r.name .. " " .. (r.heading or "") .. " " .. T().PlainText(r.where) end)
    table.sort(rows, function(a, b) return zo_strlower(a.name) < zo_strlower(b.name) end)
    local data = ZO_ScrollList_GetDataList(list)
    ZO_ScrollList_Clear(list)
    local function Group(text, test)
        local first = true
        for _, r in ipairs(rows) do
            if test(r) then
                if first then
                    data[#data + 1] = ZO_ScrollList_CreateDataEntry(GROUP_TYPE, { text = text })
                    first = false
                end
                local copy = {}
                for k, v in pairs(r) do copy[k] = v end
                data[#data + 1] = ZO_ScrollList_CreateDataEntry(ROW_TYPE, copy)
            end
        end
    end
    if show == "vars" then
        -- under their base: yours first, then the others A to Z
        local heads, seen = {}, {}
        for _, r in ipairs(rows) do
            if not seen[r.heading] then
                seen[r.heading] = true
                heads[#heads + 1] = { text = r.heading, first = r.first }
            end
        end
        table.sort(heads, function(a, b)
            if a.first ~= b.first then return a.first end
            return a.text < b.text
        end)
        for _, h in ipairs(heads) do
            Group(((h.first) and zo_strformat(GetString(SI_FURYSARMORY_YOUR_BASE_NOW_3), tostring(h.text)) or zo_strformat(GetString(SI_FURYSARMORY_TEXT), tostring(h.text))), function(r) return r.heading == h.text end)
        end
    else
        for _, tag in ipairs(TAGS) do
            Group(tag.text, function(r) return r.tags[tag.key] == true end)
        end
        Group(GetString(SI_FURYSARMORY_NO_TAG), function(r) return not r.tags.dps and not r.tags.heal and not r.tags.tank end)
    end
    ZO_ScrollList_Commit(list)
    local has = PickedRow() ~= nil
    buttons.Wear:SetText(show == "vars" and (GetString(SI_FURYSARMORY_LOAD)) or GetString(SI_FURYSARMORY_WEAR))
    buttons.Wear:SetEnabled(has and not A.IsLoading())
    buttons.Store:SetEnabled(has and not A.IsLoading())
    buttons.Store:SetHidden(#A.OpenBags() == 0)   -- nothing to store into away from the bank
    DrawDetail(items)
    if #rows == 0 and not has then
        detail:SetText(show == "vars" and (GetString(SI_FURYSARMORY_NO_VARIATIONS_YET_PRESS_FULL_WINDOW))
            or (show == "groups" and (GetString(SI_FURYSARMORY_NO_GROUPS_YET_PRESS_FULL_WINDOW))
            or GetString(SI_FURYSARMORY_NO_GEAR_SETS_YET_PRESS_FULL)))
    end
end

------------------------------------------------------------------------------
-- Wear and Store
------------------------------------------------------------------------------
local function WearPicked()
    local show, id = PickedRow()
    if not show then return end
    if show == "sets" then A.WearSet(id)
    elseif show == "groups" then A.WearGroup(id)
    else A.TryLoad(id) end
    A.RefreshBankSide()
end

-- Puts the picked row's pieces into the open bank or chest: the ones in your bag, and
-- (2026.12.15.43, Albert: "warn that you are moving gear you are wearing but if they confirm,
-- move it") the ones you wear, which come off first. The pop-up names both lists before anything
-- moves.
local function StorePicked()
    local show, id, name = PickedRow()
    if not show then return end
    if A.IsLoading() then A.Msg(GetString(SI_FURYSARMORY_STILL_LOADING_TRY_AGAIN_IN_A)) return end
    if #A.OpenBags() == 0 then A.Msg(GetString(SI_FURYSARMORY_OPEN_YOUR_BANK_OR_A_STORAGE)) return end
    local moves, names, worn, wornNames = {}, {}, {}, {}
    for _, p in ipairs(A.GearPlan({ gear = GearOf(show, id) })) do
        if p.src == "bag" then
            local text = A.PieceText(p.item.link)
            moves[#moves + 1] = { bag = p.item.bag, slot = p.item.slot, u = p.item.u, name = text }
            names[#names + 1] = text
        elseif p.src == "worn" or p.src == "later" then
            -- the piece that is on you: in its own slot, or in another one
            local slot = p.src == "later" and p.item.slot or p.g.e
            local link = GetItemLink(BAG_WORN, slot)
            local uid = GetItemUniqueId(BAG_WORN, slot)
            if link ~= "" and uid then
                local text = A.PieceText(link)
                worn[#worn + 1] = { slot = slot, u = Id64ToString(uid), name = text }
                wornNames[#wornNames + 1] = text
            end
        end
    end
    local total = #moves + #worn
    if total == 0 then
        A.Msg(zo_strformat(GetString(SI_FURYSARMORY_NO_PIECE_OF_IS_ON_YOU_OR), tostring(name)))
        return
    end
    local text = zo_strformat(GetString(SI_FURYSARMORY_PUT_OF_INTO_THIS_BANK), total == 1 and (GetString(SI_FURYSARMORY_THIS_PIECE)) or (zo_strformat(GetString(SI_FURYSARMORY_THESE_PIECES), tostring(total))), name)
    if #names > 0 then text = text .. GetString(SI_FURYSARMORY_FROM_YOUR_BAG) .. table.concat(names, "\n") end
    if #wornNames > 0 then
        text = ((#wornNames == 1) and zo_strformat(GetString(SI_FURYSARMORY_YOU_ARE_WEARING_THIS_ONE_IT_COMES), tostring(text), table.concat(wornNames, "\n")) or zo_strformat(GetString(SI_FURYSARMORY_YOU_ARE_WEARING_THESE_THEY_COME_OFF), tostring(text), table.concat(wornNames, "\n")))
    end
    local function Run()
        A.StoreMoves(moves, function(left, stopped)
            if stopped == "closed" then
                A.Msg(zo_strformat(GetString(SI_FURYSARMORY_THE_BANK_WAS_CLOSED_BEFORE_STORE), #moves - #left, #moves, table.concat(left, ", ")))
            elseif stopped == "slow" then
                A.Msg(zo_strformat(GetString(SI_FURYSARMORY_THE_BANK_DID_NOT_ANSWER_IN_2), #moves - #left, #moves, table.concat(left, ", ")))
            elseif #left > 0 then
                A.Msg(zo_strformat(GetString(SI_FURYSARMORY_STORED_OF_STAYED_IN_YOUR_BAG), #moves - #left, #moves, table.concat(left, ", ")))
            else
                A.Msg(zo_strformat(GetString(SI_FURYSARMORY_STORED_OF), #moves, #moves == 1 and (GetString(SI_FURYSARMORY_PIECE)) or GetString(SI_FURYSARMORY_PIECES_4), name))
            end
            A.RememberOpenChest()
            A.RefreshBankSide()
            A.RefreshSets()
        end)
    end
    T().Confirm(GetString(SI_FURYSARMORY_STORE), text, total == 1 and (GetString(SI_FURYSARMORY_STORE_1_PIECE)) or (zo_strformat(GetString(SI_FURYSARMORY_STORE_PIECES), tostring(total))), function()
        -- 2026.12.15.47: looked at again now, so nothing comes off when the bank closed meanwhile
        if #A.OpenBags() == 0 then A.Msg(GetString(SI_FURYSARMORY_THE_BANK_IS_CLOSED_SO_NOTHING)) return end
        if #worn == 0 then Run() return end
        -- worn pieces come off into the bag first, one at a time, then go with the rest
        T().Paced(worn, function(w) RequestUnequipItem(BAG_WORN, w.slot) end, 250, function()
            zo_callLater(function()
                local stuck = {}
                for _, w in ipairs(worn) do
                    local found
                    for slot = 0, GetBagSize(BAG_BACKPACK) - 1 do
                        local uid = GetItemUniqueId(BAG_BACKPACK, slot)
                        if uid and Id64ToString(uid) == w.u then
                            found = true
                            moves[#moves + 1] = { bag = BAG_BACKPACK, slot = slot, u = w.u, name = w.name }
                            break
                        end
                    end
                    if not found then stuck[#stuck + 1] = w.name end
                end
                if #stuck > 0 then A.Msg(GetString(SI_FURYSARMORY_DIDN_T_COME_OFF_IS_YOUR) .. table.concat(stuck, ", ") .. ".") end
                if #moves == 0 then A.RefreshBankSide() return end
                Run()
            end, 900)
        end)
    end)
end

------------------------------------------------------------------------------
-- Row mouse
------------------------------------------------------------------------------
function A.BankRowEnter(row)
    ZO_ScrollList_MouseEnter(list, row)
    local data = row.data
    if not data then return end
    T().ShowTip(row, { title = data.name, text = GetString(SI_FURYSARMORY_WHERE_ITS_PIECES_ARE) .. T().PlainText(data.where) .. GetString(SI_FURYSARMORY_DOUBLE_CLICK_TO) .. (data.show == "vars" and (GetString(SI_FURYSARMORY_LOAD_3)) or GetString(SI_FURYSARMORY_WEAR_2)) .. GetString(SI_FURYSARMORY_IT_2) })
end

function A.BankRowExit(row)
    ZO_ScrollList_MouseExit(list, row)
    T().HideTip()
end

function A.BankRowClick(row)
    local data = row.data
    if not data then return end
    picked[data.show] = data.id
    A.RefreshBankSide()
end

function A.BankRowDoubleClick(row)
    local data = row.data
    if not data then return end
    picked[data.show] = data.id
    WearPicked()
end

------------------------------------------------------------------------------
-- The window
------------------------------------------------------------------------------
-- The window keeps one place at the bank and another at the inventory.
function A.BankSideMoved()
    if built then A.SV()[at == "bag" and "sideBagSpot" or "sideSpot"] = { x = zo_round(win:GetLeft()), y = zo_round(win:GetTop()) } end
end

local function Build()
    if built then return end
    built = true
    win = FurysArmoryBank
    T().Window(win, { small = true })
    T().CloseTip(win:GetNamedChild("Close"), GetString(SI_FURYSARMORY_CLOSE_IT_OPENS_AGAIN_THE_NEXT))
    detail = win:GetNamedChild("Detail")
    showDrop = T().DropDown("FurysArmoryBankShow", win)
    showDrop:SetHeight(30)
    showDrop:SetAnchor(TOPLEFT, win, TOPLEFT, 16, 52)
    search = T().SearchBox("FurysArmoryBankSearch", win, 318, GetString(SI_LIBFURY_W_SEARCH), function() A.RefreshBankSide() end,
        GetString(SI_FURYSARMORY_TYPE_PART_OF_A_NAME_TO))
    search:SetAnchor(TOPLEFT, win, TOPLEFT, 16, 88)
    search:SetAnchor(TOPRIGHT, win, TOPRIGHT, -16, 88)   -- 2026.12.19.15: grows with the window
    list = win:GetNamedChild("List")
    ZO_ScrollList_AddDataType(list, ROW_TYPE, "FurysArmoryBankRow", ROW_H, SetupRow)
    ZO_ScrollList_AddDataType(list, GROUP_TYPE, "FurysArmoryBankGroup", GROUP_H, SetupGroup)
    ZO_ScrollList_EnableHighlight(list, "ZO_ThinListHighlight")
    buttons.Wear = T().Button("FurysArmoryBankWear", win, GetString(SI_FURYSARMORY_WEAR), WearPicked,
        GetString(SI_FURYSARMORY_PUTS_THE_PICKED_ROW_ON_RIGHT), "main")
    buttons.Wear:SetDimensions(150, 30)
    buttons.Wear:SetAnchor(BOTTOMLEFT, win, BOTTOMLEFT, 16, -14)
    buttons.Store = T().Button("FurysArmoryBankStore", win, GetString(SI_FURYSARMORY_STORE), StorePicked,
        GetString(SI_FURYSARMORY_PUTS_THE_PICKED_ROW_S_PIECES))
    buttons.Store:SetDimensions(150, 30)
    buttons.Store:SetAnchor(BOTTOMRIGHT, win, BOTTOMRIGHT, -16, -14)
    -- 2026.12.15.52: the whole Fury's Armory Toolset window, right here, to make or change things
    buttons.Full = T().Button("FurysArmoryBankFull", win, GetString(SI_FURYSARMORY_FULL_WINDOW), function() A.ToggleWindow() end,
        GetString(SI_FURYSARMORY_OPENS_THE_WHOLE_FURY_S_ARMORY))
    buttons.Full:SetDimensions(116, 26)
    T().FitButton(buttons.Full, 116)   -- 2026.12.19.15: room for the word in every language
    buttons.Full:SetAnchor(TOPRIGHT, win, TOPRIGHT, -44, 11)
    T().SkinAll(win)
    -- 2026.12.19.15 (Voracity: "Full window" sat on the title, no way to resize): 440 wide so the
    -- title and the button both fit, and any edge or corner drags it bigger. The size is kept.
    resize = T().Resizable(win, {
        minW = 440, minH = 600,
        get = function() return A.SV().sideSize end,
        save = function(w, h) A.SV().sideSize = { w = w, h = h } end,
        moved = function() A.BankSideMoved() end,
        onSize = function() if not win:IsHidden() then A.RefreshBankSide() end end,
    })
end

local function Open(where)
    Build()
    at = where
    local spot = A.SV()[at == "bag" and "sideBagSpot" or "sideSpot"]
    win:ClearAnchors()
    if spot then
        win:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, spot.x, spot.y)
    else
        win:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, 30, 140)
    end
    resize:Fit()
    win:SetHidden(false)
    A.RefreshBankSide()
end

function A.ShowBankSide()
    if not A.BankSideOn() or #A.OpenBags() == 0 then return end
    Open("bank")
end

-- where = "bank" or "bag": only a window opened there is closed (nil: closed either way).
function A.HideBankSide(where)
    if built and (not where or where == at) then win:SetHidden(true) end
end

function A.BankSideShowing() return built and not win:IsHidden() end

-- Back after the full window closed: at the bank, or at the inventory.
function A.SideAgain()
    if #A.OpenBags() > 0 then
        A.ShowBankSide()
    elseif A.BagSideOn() and SCENE_MANAGER:IsShowing("inventory") then
        Open("bag")
    end
end

-- The inventory opened or closed (only listened to while the switch is on).
local function OnInventory(_, newState)
    if newState == SCENE_SHOWN then
        if A.BagSideOn() then Open("bag") end
    elseif newState == SCENE_HIDDEN then
        A.HideBankSide("bag")
    end
end

local listening = false
function A.BagSideListen()
    local on = A.BagSideOn()
    if on == listening then return end
    listening = on
    local scene = SCENE_MANAGER:GetScene("inventory")
    if on then
        scene:RegisterCallback("StateChange", OnInventory)
        if scene:IsShowing() then Open("bag") end
    else
        scene:UnregisterCallback("StateChange", OnInventory)
        A.HideBankSide("bag")
    end
end
