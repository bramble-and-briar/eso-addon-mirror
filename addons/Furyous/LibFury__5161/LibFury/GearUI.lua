-- LibFury: the windows of the gear sets: the side window at the bank, a storage chest or the
-- inventory, the editor of a set, kit or group, and Add to a gear set. They take the look of the addon
-- that shows them (the first host that is on). See Gear.lua.
local L = LibFury
local G = L.Gear

local ROW_TYPE, HEAD_TYPE, ROW_H = 1, 2, 26
local CHECK_ON = "|t16:16:EsoUI/Art/Buttons/checkbox_checked.dds|t "
local CHECK_OFF = "|t16:16:EsoUI/Art/Buttons/checkbox_unchecked.dds|t "
local ICON_ON = "|t16:16:EsoUI/Art/Inventory/inventory_icon_equipped.dds|t "
local TAGS = { { key = "dps", text = "DPS" }, { key = "heal", text = GetString(SI_LIBFURY_GEAR_HEAL) },
    { key = "tank", text = GetString(SI_LIBFURY_W_TANK) } }

local function Host()
    for _, h in ipairs(G.hosts) do
        if h.active() then return h end
    end
    return G.hosts[1]
end
local function T() return Host().T end
local function Msg(text)
    local h = Host()
    if h and h.chat then h.chat(text) end
end

local function SortByName(a, b) return zo_strlower(a.name) < zo_strlower(b.name) end

-- An edit box with the addon's look.
local function EditBox(name, parent, width)
    local back = WINDOW_MANAGER:CreateControlFromVirtual(name, parent, "ZO_EditBackdrop")
    back:SetDimensions(width, 30)
    local edit = WINDOW_MANAGER:CreateControlFromVirtual(name .. "Edit", back, "ZO_DefaultEditForBackdrop")
    edit:ClearAnchors()
    edit:SetAnchor(TOPLEFT, back, TOPLEFT, 8, 5)
    edit:SetAnchor(BOTTOMRIGHT, back, BOTTOMRIGHT, -8, -4)
    edit:SetMaxInputChars(60)
    T().SkinEdit(back, edit, T().VIOLET)
    back.edit = edit
    return back
end

-- The side window
local side = { picked = {} }

local function Shows()
    local list = {
        { id = "sets", label = GetString(SI_LIBFURY_GEAR_GEAR_SETS) },
        { id = "groups", label = GetString(SI_LIBFURY_GEAR_GROUPS) },
    }
    for _, h in ipairs(G.hosts) do
        if h.active() then
            for _, s in ipairs(h.shows or {}) do list[#list + 1] = s end
        end
    end
    return list
end

local function ShowNow()
    local want = G.Opts().show or "groups"
    for _, s in ipairs(Shows()) do
        if s.id == want then return s end
    end
    return Shows()[2]
end

-- The picked row: show, id, name, pieces, carried.
local function Picked()
    local show = ShowNow()
    local id = side.picked[show.id]
    if id == nil then return end
    if show.gear then
        local gear, name = show.gear(id)
        if name then return show, id, name, gear, false end
        return
    end
    local gear, carried, name = G.GearOf(show.id, id)
    if name then return show, id, name, gear, carried end
end

local function SetupRow(row, data)
    if not row.libFuryFont then
        row.libFuryFont = true
        row:GetNamedChild("Name"):SetFont(T().Font("$(ANTIQUE_FONT)|16|soft-shadow-thin"))
        row:GetNamedChild("Where"):SetFont(T().Font("$(ANTIQUE_FONT)|14|soft-shadow-thin"))
    end
    row:GetNamedChild("Name"):SetText((data.on and ICON_ON or "") .. data.name)
    row:GetNamedChild("Where"):SetText(data.where or "")
    row:GetNamedChild("Pick"):SetHidden(not data.picked or not data.picked())
    row.data = data
end

local function SetupHead(row, data)
    row:GetNamedChild("Name"):SetText(data.text)
end

local function ListAdd(list, rows, text, test)
    local data = ZO_ScrollList_GetDataList(list)
    local first = true
    for _, r in ipairs(rows) do
        if test(r) then
            if first then
                data[#data + 1] = ZO_ScrollList_CreateDataEntry(HEAD_TYPE, { text = text })
                first = false
            end
            local copy = {}
            for k, v in pairs(r) do copy[k] = v end
            data[#data + 1] = ZO_ScrollList_CreateDataEntry(ROW_TYPE, copy)
        end
    end
end

local function DrawDetail(items)
    local show, id, name, gear, carried = Picked()
    if not show then
        side.detail:SetText(GetString(SI_LIBFURY_GEAR_PICK_A_ROW))
        return
    end
    local lines = { "|c" .. T().HEX.TEXT .. name .. "|r" }
    if show.detail then
        lines[#lines + 1] = show.detail(id)
    elseif show.id == "sets" then
        lines[#lines + 1] = carried and zo_strformat(GetString(SI_LIBFURY_GEAR_KIT_N), #gear)
            or zo_strformat(GetString(SI_LIBFURY_GEAR_SET_N), #gear)
    else
        local names = {}
        for _, setId in ipairs(G.Groups()[id].list or {}) do
            local set = G.Sets()[setId]
            if set then names[#names + 1] = set.name end
        end
        lines[#lines + 1] = table.concat(names, ", ")
    end
    lines[#lines + 1] = (G.Where(gear, items, carried))
    local key = not show.gear and G.KeyOf(show.id, id)
    if key then lines[#lines + 1] = zo_strformat(GetString(SI_LIBFURY_GEAR_ON_KEY), key) end
    side.detail:SetText(table.concat(lines, "\n"))
end

function G.RefreshSide()
    if not side.built or side.win:IsHidden() then return end
    local show = ShowNow()
    T().SetDrop(side.showDrop, { prefix = GetString(SI_LIBFURY_W_SHOW), choices = Shows(), value = show.id, min = 200,
        tip = GetString(SI_LIBFURY_GEAR_SHOW_TIP),
        onPick = function(id)
            G.Opts().show = id
            side.search.edit:SetText("")
            G.RefreshSide()
        end })
    local items = G.OwnedItems(true)
    local rows = {}
    local function IsPicked(id) return function() return side.picked[show.id] == id end end
    if show.rows then
        for _, r in ipairs(show.rows(items)) do
            r.picked = IsPicked(r.id)
            rows[#rows + 1] = r
        end
    else
        for id, entry in pairs(show.id == "groups" and G.Groups() or G.Sets()) do
            local gear, carried = G.GearOf(show.id, id)
            local where, on = G.Where(gear, items, carried)
            rows[#rows + 1] = { id = id, name = entry.name, where = where, on = on, tags = entry.tags or {}, carried = carried,
                picked = IsPicked(id) }
        end
    end
    rows = T().SearchRows(rows, side.search:GetSearch(),
        function(r) return r.name .. " " .. (r.heading or "") .. " " .. T().PlainText(r.where or "") end)
    table.sort(rows, SortByName)
    local list = side.list
    ZO_ScrollList_Clear(list)
    if show.rows then
        local heads, seen = {}, {}
        for _, r in ipairs(rows) do
            local h = r.heading or ""
            if not seen[h] then
                seen[h] = true
                heads[#heads + 1] = { text = h, first = r.first }
            end
        end
        table.sort(heads, function(a, b)
            if (a.first == true) ~= (b.first == true) then return a.first == true end
            return a.text < b.text
        end)
        for _, h in ipairs(heads) do
            ListAdd(list, rows, h.text, function(r) return (r.heading or "") == h.text end)
        end
    else
        ListAdd(list, rows, show.id == "groups" and GetString(SI_LIBFURY_GEAR_CARRY_ONLY) or GetString(SI_LIBFURY_GEAR_KITS),
            function(r) return r.carried end)
        for _, tag in ipairs(TAGS) do
            ListAdd(list, rows, tag.text, function(r) return not r.carried and r.tags[tag.key] == true end)
        end
        ListAdd(list, rows, GetString(SI_LIBFURY_GEAR_NO_TAG),
            function(r) return not r.carried and not r.tags.dps and not r.tags.heal and not r.tags.tank end)
    end
    ZO_ScrollList_Commit(list)
    local pShow, _, _, _, carried = Picked()
    local has, atBank = pShow ~= nil, #G.OpenBags() > 0
    side.wear:SetText(show.actText or GetString(SI_LIBFURY_GEAR_WEAR))
    side.wear:SetEnabled(has and not carried)
    side.take:SetEnabled(has and atBank)
    side.store:SetEnabled(has and atBank)
    side.new:SetHidden(show.rows ~= nil)
    DrawDetail(items)
    if #rows == 0 and not has then
        if show.id == "groups" then
            side.detail:SetText(GetString(SI_LIBFURY_GEAR_NO_GROUPS_YET))
        elseif show.id == "sets" then
            side.detail:SetText(GetString(SI_LIBFURY_GEAR_NO_SETS_YET))
        end
    end
end

local function WearPicked()
    local show, id = Picked()
    if not show then return end
    if show.act then show.act(id) else G.Wear(show.id, id) end
    G.RefreshSide()
end

local function TakePicked()
    local show, _, name, gear, carried = Picked()
    if show then G.TakeOut(gear, name, carried) end
end

local function StorePicked()
    local show, _, name, gear, carried = Picked()
    if show then G.StoreGear(gear, name, carried) end
end

local function NewMenu()
    local choices = {
        { id = "kit", label = GetString(SI_LIBFURY_GEAR_NEW_KIT) },
        { id = "set", label = GetString(SI_LIBFURY_GEAR_NEW_SET_WORN) },
        { id = "group", label = GetString(SI_LIBFURY_GEAR_NEW_GROUP) },
    }
    T().ShowChoices(side.new, choices, "nothing", function(id)
        if id == "kit" then
            local setId = G.NewSet(GetString(SI_LIBFURY_GEAR_CARRY_KIT), true)
            side.picked.sets = setId
            G.Opts().show = "sets"
            G.Changed()
            G.Edit("sets", setId)
        elseif id == "set" then
            local setId = G.NewSet(GetString(SI_LIBFURY_GEAR_GEAR_SET), false)
            G.AddWorn(setId)
            side.picked.sets = setId
            G.Opts().show = "sets"
            G.Changed()
            G.Edit("sets", setId)
        else
            local groupId = G.NewGroupId()
            local groups = G.Groups()
            groups[groupId] = { id = groupId, name = G.FreeName(groups, GetString(SI_LIBFURY_GEAR_GROUP)), list = {}, tags = {},
                at = os.time() }
            side.picked.groups = groupId
            G.Opts().show = "groups"
            G.Changed()
            G.Edit("groups", groupId)
        end
    end, { allId = "nothing" })
end

function G.RowEnter(row)
    local list = row:GetParent():GetParent()
    ZO_ScrollList_MouseEnter(list, row)
    local data = row.data
    if data and data.tip then T().ShowTip(row, data.tip) end
end

function G.RowExit(row)
    local list = row:GetParent():GetParent()
    ZO_ScrollList_MouseExit(list, row)
    T().HideTip()
end

function G.RowClick(row, button)
    local data = row.data
    if not data then return end
    if data.onClick then data.onClick(button) return end
    local show = ShowNow()
    side.picked[show.id] = data.id
    G.RefreshSide()
    if button == MOUSE_BUTTON_INDEX_RIGHT and not show.rows then
        ClearMenu()
        AddMenuItem(GetString(SI_LIBFURY_GEAR_EDIT), function() G.Edit(show.id, data.id) end)
        AddMenuItem(GetString(SI_LIBFURY_W_DELETE), function() G.AskDelete(show.id, data.id) end)
        ShowMenu(row)
    end
end

function G.RowDoubleClick(row)
    local data = row.data
    if not data or data.onClick then return end
    side.picked[ShowNow().id] = data.id
    local _, _, _, _, carried = Picked()
    if carried then
        if #G.OpenBags() > 0 then TakePicked() end
        return
    end
    WearPicked()
end

function G.SideMoved()
    if side.built then
        G.Opts()[side.at == "bag" and "bagSpot" or "spot"] = { x = zo_round(side.win:GetLeft()), y = zo_round(side.win:GetTop()) }
    end
end

local function BuildSide()
    if side.built then return end
    side.built = true
    local win = LibFuryGearSide
    side.win = win
    win:GetNamedChild("Title"):SetText(GetString(SI_LIBFURY_GEAR_GEAR_SETS))
    T().Window(win, { small = true })
    T().CloseTip(win:GetNamedChild("Close"), GetString(SI_LIBFURY_GEAR_CLOSE_TIP))
    side.detail = win:GetNamedChild("Detail")
    side.showDrop = T().DropDown("LibFuryGearSideShow", win)
    side.showDrop:SetHeight(30)
    side.showDrop:SetAnchor(TOPLEFT, win, TOPLEFT, 16, 52)
    side.new = T().Button("LibFuryGearSideNew", win, GetString(SI_LIBFURY_GEAR_NEW) .. T().ARROW, NewMenu,
        GetString(SI_LIBFURY_GEAR_NEW_TIP))
    side.new:SetDimensions(110, 30)
    side.new:SetAnchor(TOPRIGHT, win, TOPRIGHT, -16, 52)
    side.search = T().SearchBox("LibFuryGearSideSearch", win, 318, GetString(SI_LIBFURY_W_SEARCH), function() G.RefreshSide() end,
        GetString(SI_LIBFURY_GEAR_SEARCH_TIP))
    side.search:SetAnchor(TOPLEFT, win, TOPLEFT, 16, 88)
    side.search:SetAnchor(TOPRIGHT, win, TOPRIGHT, -16, 88)
    side.list = win:GetNamedChild("List")
    ZO_ScrollList_AddDataType(side.list, ROW_TYPE, "LibFuryGearRow", ROW_H, SetupRow)
    ZO_ScrollList_AddDataType(side.list, HEAD_TYPE, "LibFuryGearHead", ROW_H, SetupHead)
    ZO_ScrollList_EnableHighlight(side.list, "ZO_ThinListHighlight")
    ZO_ScrollList_AddCommitOnHeightChange(side.list)
    side.wear = T().Button("LibFuryGearSideWear", win, GetString(SI_LIBFURY_GEAR_WEAR), WearPicked, GetString(SI_LIBFURY_GEAR_WEAR_TIP),
        "main")
    side.take = T().Button("LibFuryGearSideTake", win, GetString(SI_LIBFURY_GEAR_TAKE_OUT), TakePicked,
        GetString(SI_LIBFURY_GEAR_TAKE_OUT_TIP))
    side.store = T().Button("LibFuryGearSideStore", win, GetString(SI_LIBFURY_GEAR_STORE), StorePicked,
        GetString(SI_LIBFURY_GEAR_STORE_TIP))
    for _, b in ipairs({ side.wear, side.take, side.store }) do b:SetDimensions(126, 30) end
    side.wear:SetAnchor(BOTTOMLEFT, win, BOTTOMLEFT, 16, -14)
    side.take:SetAnchor(BOTTOM, win, BOTTOM, 0, -14)
    side.store:SetAnchor(BOTTOMRIGHT, win, BOTTOMRIGHT, -16, -14)
    local h
    for _, x in ipairs(G.hosts) do
        if not h and x.full and x.active() then h = x end
    end
    if h then
        side.full = T().Button("LibFuryGearSideFull", win, h.full.text, h.full.fn, h.full.tip)
        side.full:SetDimensions(116, 26)
        T().FitButton(side.full, 116)
        side.full:SetAnchor(TOPRIGHT, win, TOPRIGHT, -44, 11)
    end
    T().SkinAll(win)
    side.resize = T().Resizable(win, {
        minW = 440, minH = 600,
        get = function() return G.Opts().size end,
        save = function(w, hgt) G.Opts().size = { w = w, h = hgt } end,
        moved = function() G.SideMoved() end,
        onSize = function() if not win:IsHidden() then G.RefreshSide() end end,
    })
end

-- at = "bank" or "bag".
function G.ShowSide(at)
    if not G.Active() or #G.hosts == 0 then return end
    BuildSide()
    side.at = at
    local spot = G.Opts()[at == "bag" and "bagSpot" or "spot"]
    side.win:ClearAnchors()
    if spot then
        side.win:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, spot.x, spot.y)
    else
        side.win:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, 30, 140)
    end
    side.resize:Fit()
    side.win:SetHidden(false)
    G.RefreshSide()
end

-- where: only a window opened there closes (nil: either way).
function G.HideSide(where)
    if side.built and (not where or where == side.at) then side.win:SetHidden(true) end
end

function G.SideShowing() return side.built and not side.win:IsHidden() end

-- Delete
function G.AskDelete(kind, id)
    local entry = (kind == "groups" and G.Groups() or G.Sets())[id]
    if not entry then return end
    local text = kind == "groups" and zo_strformat(GetString(SI_LIBFURY_GEAR_DELETE_GROUP), entry.name)
        or zo_strformat(GetString(SI_LIBFURY_GEAR_DELETE_SET), entry.name)
    T().Confirm(GetString(SI_LIBFURY_W_DELETE), text, GetString(SI_LIBFURY_W_DELETE), function()
        if kind == "groups" then G.DeleteGroup(id) else G.DeleteSet(id) end
        G.HideEdit()
        Msg(zo_strformat(GetString(SI_LIBFURY_GEAR_DELETED), entry.name))
    end, nil, "danger")
end

-- The editor: every change is saved as you make it
local ed = {}

local function EditEntry()
    return ed.kind and (ed.kind == "groups" and G.Groups() or G.Sets())[ed.id]
end

local DrawEdit

-- A kit becomes a gear set, which holds one piece per slot: the first piece for each slot stays.
local function KeepOnePerSlot(e)
    local keep, seen, slots = {}, {}, {}
    for _, g in ipairs(e.gear or {}) do
        if not seen[g.e] then
            seen[g.e] = true
            keep[#keep + 1] = g
            slots[#slots + 1] = g.e
        end
    end
    if #keep < #(e.gear or {}) then
        Msg(zo_strformat(GetString(SI_LIBFURY_GEAR_KIT_TO_SET), #(e.gear or {}) - #keep))
    end
    e.gear, e.slots, e.kit = keep, slots, nil
    e.kind = G.KindOf(slots)
end

local function DrawTypePick(isGroup, carried)
    T().SetDrop(ed.typeDrop, { prefix = GetString(SI_LIBFURY_W_TYPE), min = 200, value = carried and "carry" or "wear",
        choices = isGroup
            and { { id = "wear", label = GetString(SI_LIBFURY_GEAR_WORN_TOGETHER) },
                { id = "carry", label = GetString(SI_LIBFURY_GEAR_CARRY_ONLY) } }
            or { { id = "wear", label = GetString(SI_LIBFURY_GEAR_GEAR_SET) },
                { id = "carry", label = GetString(SI_LIBFURY_GEAR_CARRY_KIT) } },
        tip = isGroup and GetString(SI_LIBFURY_GEAR_TYPE_GROUP_TIP) or GetString(SI_LIBFURY_GEAR_TYPE_SET_TIP),
        onPick = function(id)
            local e = EditEntry()
            if not e then return end
            if isGroup then
                e.carry = (id == "carry") or nil
            elseif id == "carry" then
                e.kit, e.kind = true, "kit"
            else
                KeepOnePerSlot(e)
            end
            G.Changed()
            DrawEdit()
        end })
end

local function DrawTagPick(entry)
    local tagChoices = { { id = "none", label = GetString(SI_LIBFURY_GEAR_NO_TAG) } }
    for _, tag in ipairs(TAGS) do tagChoices[#tagChoices + 1] = { id = tag.key, label = tag.text } end
    local tags = entry.tags or {}
    local value = {}
    for _, tag in ipairs(TAGS) do
        if tags[tag.key] then value[tag.key] = true end
    end
    if not next(value) then value = "none" end
    T().SetDrop(ed.tagDrop, { prefix = GetString(SI_LIBFURY_GEAR_TAGS), min = 200, value = value, multi = true, allId = "none",
        choices = tagChoices, tip = GetString(SI_LIBFURY_GEAR_TAGS_TIP),
        onPick = function(v)
            local e = EditEntry()
            if not e then return end
            e.tags = {}
            if type(v) == "table" then
                for k in pairs(v) do e.tags[k] = true end
            end
            G.Changed()
            DrawEdit()
        end })
end

local function DrawKeyPick()
    local keyChoices = { { id = 0, label = GetString(SI_LIBFURY_GEAR_NONE) } }
    for n = 1, 5 do keyChoices[#keyChoices + 1] = { id = n, label = zo_strformat(GetString(SI_LIBFURY_GEAR_KEY_N), n) } end
    T().SetDrop(ed.keyDrop, { prefix = GetString(SI_LIBFURY_GEAR_KEY), min = 200, value = G.KeyOf(ed.kind, ed.id) or 0,
        choices = keyChoices, tip = GetString(SI_LIBFURY_GEAR_KEY_TIP),
        onPick = function(n)
            G.SetKey(ed.kind, ed.id, n ~= 0 and n or nil)
            G.Changed()
            DrawEdit()
        end })
end

-- The sets of a group: one row each, and the pick of which ones.
local function DrawGroupSets(entry, rows)
    local all = G.Sets()
    for i, setId in ipairs(entry.list or {}) do
        local set = all[setId]
        if set then
            rows[#rows + 1] = { name = zo_strformat(GetString(SI_LIBFURY_GEAR_SET_I), i, set.name),
                where = GetString(SI_LIBFURY_GEAR_REMOVE_X),
                tip = GetString(SI_LIBFURY_GEAR_CLICK_TO_REMOVE),
                onClick = function()
                    table.remove(entry.list, i)
                    G.Changed()
                    DrawEdit()
                end }
        end
    end
    local setChoices, picked = {}, {}
    for setId, set in pairs(all) do setChoices[#setChoices + 1] = { id = setId, label = set.name, name = set.name } end
    table.sort(setChoices, SortByName)
    table.insert(setChoices, 1, { id = "none", label = GetString(SI_LIBFURY_GEAR_NONE) })
    for _, setId in ipairs(entry.list or {}) do picked[setId] = true end
    T().SetDrop(ed.setsDrop,
        { prefix = GetString(SI_LIBFURY_GEAR_GEAR_SETS) .. ": ", min = 200, value = next(picked) and picked or "none", multi = true,
            allId = "none",
        choices = setChoices, tip = GetString(SI_LIBFURY_GEAR_SETS_TIP),
        onPick = function(v)
            local e = EditEntry()
            if not e then return end
            local want = type(v) == "table" and v or {}
            local list = {}
            for _, setId in ipairs(e.list or {}) do
                if want[setId] then list[#list + 1] = setId end
            end
            local have = {}
            for _, setId in ipairs(list) do have[setId] = true end
            for _, c in ipairs(setChoices) do
                if want[c.id] and not have[c.id] then list[#list + 1] = c.id end
            end
            e.list = list
            G.Changed()
            DrawEdit()
        end })
    ed.count:SetText(zo_strformat(GetString(SI_LIBFURY_GEAR_GROUP_COUNT), #rows))
end

local function DrawPieces(entry, carried, rows)
    for i, g in ipairs(entry.gear or {}) do
        rows[#rows + 1] = { name = (carried and "" or (G.SlotName(g.e) .. ": ")) .. G.PieceText(g.link),
            where = GetString(SI_LIBFURY_GEAR_REMOVE_X),
            tip = GetString(SI_LIBFURY_GEAR_CLICK_TO_REMOVE),
            onClick = function()
                local e = EditEntry()
                if e and e.gear[i] then G.RemovePiece(ed.id, e.gear[i].u) end
                DrawEdit()
            end }
    end
    ed.count:SetText(zo_strformat(GetString(SI_LIBFURY_GEAR_PIECE_COUNT), #rows))
end

function DrawEdit()
    local entry = EditEntry()
    if not entry then G.HideEdit() return end
    local isGroup = ed.kind == "groups"
    local carried = isGroup and entry.carry == true or entry.kit == true
    ed.win:GetNamedChild("Title"):SetText(isGroup and GetString(SI_LIBFURY_GEAR_EDIT_GROUP)
        or (carried and GetString(SI_LIBFURY_GEAR_EDIT_KIT) or GetString(SI_LIBFURY_GEAR_EDIT_SET)))
    DrawTypePick(isGroup, carried)
    DrawTagPick(entry)
    DrawKeyPick()
    -- the list: a set's pieces, or a group's sets (click one to take it out)
    local rows = {}
    if isGroup then
        DrawGroupSets(entry, rows)
    else
        DrawPieces(entry, carried, rows)
    end
    ed.setsDrop:SetHidden(not isGroup)
    ed.worn:SetHidden(isGroup)
    local list = ed.list
    ZO_ScrollList_Clear(list)
    local data = ZO_ScrollList_GetDataList(list)
    for _, r in ipairs(rows) do data[#data + 1] = ZO_ScrollList_CreateDataEntry(ROW_TYPE, r) end
    ZO_ScrollList_Commit(list)
    ed.hint:SetText(isGroup and (carried and GetString(SI_LIBFURY_GEAR_CARRY_GROUP_HINT) or GetString(SI_LIBFURY_GEAR_WEAR_GROUP_HINT))
        or (carried and GetString(SI_LIBFURY_GEAR_KIT_HINT) or GetString(SI_LIBFURY_GEAR_SET_HINT)))
end
G.RefreshEdit = function() if ed.built and not ed.win:IsHidden() then DrawEdit() end end

local function BuildEdit()
    if ed.built then return end
    ed.built = true
    local win = LibFuryGearEdit
    ed.win = win
    T().Window(win, { small = true })
    T().CloseTip(win:GetNamedChild("Close"), GetString(SI_LIBFURY_CLOSE_ESC))
    win:SetDrawTier(T().POPUP_TIER)
    ed.name = EditBox("LibFuryGearEditName", win, 428)
    ed.name:SetAnchor(TOPLEFT, win, TOPLEFT, 16, 52)
    ed.name.edit:SetHandler("OnTextChanged", function(self)
        local e = EditEntry()
        local text = zo_strtrim(self:GetText())
        if e and text ~= "" and text ~= e.name then
            e.name = text
            G.Changed()
        end
    end)
    ed.name.edit:SetHandler("OnEnter", function(self) self:LoseFocus() end)
    ed.typeDrop = T().DropDown("LibFuryGearEditType", win)
    ed.typeDrop:SetHeight(30)
    ed.typeDrop:SetAnchor(TOPLEFT, win, TOPLEFT, 16, 92)
    ed.tagDrop = T().DropDown("LibFuryGearEditTags", win)
    ed.tagDrop:SetHeight(30)
    ed.tagDrop:SetAnchor(TOPLEFT, win, TOPLEFT, 236, 92)
    ed.keyDrop = T().DropDown("LibFuryGearEditKey", win)
    ed.keyDrop:SetHeight(30)
    ed.keyDrop:SetAnchor(TOPLEFT, win, TOPLEFT, 16, 130)
    ed.setsDrop = T().DropDown("LibFuryGearEditSets", win)
    ed.setsDrop:SetHeight(30)
    ed.setsDrop:SetAnchor(TOPLEFT, win, TOPLEFT, 236, 130)
    ed.hint = WINDOW_MANAGER:CreateControl("LibFuryGearEditHint", win, CT_LABEL)
    ed.hint:SetFont(T().Font(L.FONT_15))
    ed.hint:SetColor(T().MUTED:UnpackRGBA())
    ed.hint:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
    ed.hint:SetAnchor(TOPLEFT, win, TOPLEFT, 16, 168)
    ed.hint:SetAnchor(TOPRIGHT, win, TOPRIGHT, -16, 168)
    ed.count = win:GetNamedChild("Count")
    ed.count:SetFont(T().Font(L.FONT_15))
    ed.list = win:GetNamedChild("List")
    ZO_ScrollList_AddDataType(ed.list, ROW_TYPE, "LibFuryGearRow", ROW_H, SetupRow)
    ZO_ScrollList_EnableHighlight(ed.list, "ZO_ThinListHighlight")
    ed.worn = T().Button("LibFuryGearEditWorn", win, GetString(SI_LIBFURY_GEAR_ADD_WORN), function()
        G.AddWorn(ed.id)
        DrawEdit()
    end, GetString(SI_LIBFURY_GEAR_ADD_WORN_TIP))
    ed.worn:SetDimensions(190, 30)
    T().FitButton(ed.worn, 190)
    ed.worn:SetAnchor(BOTTOMLEFT, win, BOTTOMLEFT, 16, -16)
    ed.delete = T().Button("LibFuryGearEditDelete", win, GetString(SI_LIBFURY_W_DELETE), function() G.AskDelete(ed.kind, ed.id) end,
        GetString(SI_LIBFURY_GEAR_DELETE_TIP), "danger")
    ed.delete:SetDimensions(100, 30)
    ed.delete:SetAnchor(BOTTOMRIGHT, win, BOTTOMRIGHT, -126, -16)
    ed.done = T().Button("LibFuryGearEditDone", win, GetString(SI_LIBFURY_GEAR_DONE), function() G.HideEdit() end,
        GetString(SI_LIBFURY_GEAR_DONE_TIP), "main")
    ed.done:SetDimensions(100, 30)
    ed.done:SetAnchor(BOTTOMRIGHT, win, BOTTOMRIGHT, -16, -16)
    T().SkinAll(win)
    -- Taller only: the boxes above the list have fixed places.
    T().KeepSize(win, { sides = "height", onSize = function() ZO_ScrollList_Commit(ed.list) end })
end

-- kind "sets" or "groups".
function G.Edit(kind, id)
    if #G.hosts == 0 then return end
    BuildEdit()
    ed.kind, ed.id = kind, id
    local entry = EditEntry()
    if not entry then return end
    ed.name.edit:SetText(entry.name)
    ed.win:SetHidden(false)
    DrawEdit()
end

function G.HideEdit()
    if ed.built then ed.win:SetHidden(true) end
    ClearMenu()
end

-- Add to a gear set (right-click a piece > Add to a gear set...)
local add = {}

local function DrawAdd()
    local o = G.Opts()
    local choices = {}
    for id, set in pairs(G.Sets()) do
        choices[#choices + 1] = { id = id, name = set.name, label = set.name .. "  |c" .. T().HEX.MUTED
            .. (set.kit and GetString(SI_LIBFURY_GEAR_CARRY_KIT) or GetString(SI_LIBFURY_GEAR_GEAR_SET)) .. "|r" }
    end
    table.sort(choices, SortByName)
    -- the set you added to last comes first
    for i, c in ipairs(choices) do
        if c.id == o.last then
            table.remove(choices, i)
            table.insert(choices, 1, c)
            break
        end
    end
    add.choices = choices
    if not add.pick or not G.Sets()[add.pick] then add.pick = choices[1] and choices[1].id end
    add.setDrop:SetHidden(#choices == 0)
    add.addBtn:SetHidden(#choices == 0)
    if #choices > 0 then
        T().SetDrop(add.setDrop, { prefix = "", min = 260, value = add.pick, choices = choices, allId = "nothing",
            tip = GetString(SI_LIBFURY_GEAR_PICK_SET_TIP),
            onPick = function(id)
                add.pick = id
                DrawAdd()
            end })
    end
    add.kitBtn:SetText((add.kit and CHECK_ON or CHECK_OFF) .. GetString(SI_LIBFURY_GEAR_KIT_TICK))
end

local function BuildAdd()
    if add.built then return end
    add.built = true
    local win = LibFuryGearAdd
    add.win = win
    win:GetNamedChild("Title"):SetText(GetString(SI_LIBFURY_GEAR_ADD_TO_A_SET_TITLE))
    T().Window(win, { small = true })
    T().CloseTip(win:GetNamedChild("Close"), GetString(SI_LIBFURY_CLOSE_ESC))
    win:SetDrawTier(T().POPUP_TIER)
    add.item = win:GetNamedChild("Item")
    add.item:SetFont(T().Font(L.FONT_16))
    win:GetNamedChild("Or"):SetText(GetString(SI_LIBFURY_GEAR_OR_A_NEW_ONE))
    add.setDrop = T().DropDown("LibFuryGearAddSet", win)
    add.setDrop:SetHeight(30)
    add.setDrop:SetAnchor(TOPLEFT, win, TOPLEFT, 16, 82)
    add.addBtn = T().Button("LibFuryGearAddTo", win, GetString(SI_LIBFURY_GEAR_ADD), function()
        if add.pick and add.bag then
            G.AddPiece(add.pick, add.bag, add.slot)
            G.HideAdd()
        end
    end, GetString(SI_LIBFURY_GEAR_ADD_TIP), "main")
    add.addBtn:SetDimensions(100, 30)
    add.addBtn:SetAnchor(TOPRIGHT, win, TOPRIGHT, -16, 82)
    add.name = EditBox("LibFuryGearAddName", win, 388)
    add.name:SetAnchor(TOPLEFT, win, TOPLEFT, 16, 154)
    add.kitBtn = T().Button("LibFuryGearAddKit", win, "", function()
        add.kit = not add.kit
        DrawAdd()
    end, GetString(SI_LIBFURY_GEAR_KIT_TICK_TIP))
    add.kitBtn:SetDimensions(388, 28)
    add.kitBtn:SetAnchor(TOPLEFT, win, TOPLEFT, 16, 194)
    add.make = T().Button("LibFuryGearAddMake", win, GetString(SI_LIBFURY_GEAR_MAKE_AND_ADD), function()
        local name = zo_strtrim(add.name.edit:GetText())
        if name == "" then Msg(GetString(SI_LIBFURY_GEAR_TYPE_A_NAME)) return end
        if not add.bag then return end
        local id = G.NewSet(name, add.kit)
        G.AddPiece(id, add.bag, add.slot)
        G.HideAdd()
    end, GetString(SI_LIBFURY_GEAR_MAKE_AND_ADD_TIP), "main")
    add.make:SetDimensions(180, 30)
    T().FitButton(add.make, 180)
    add.make:SetAnchor(BOTTOMLEFT, win, BOTTOMLEFT, 16, -16)
    add.cancel = T().Button("LibFuryGearAddCancel", win, GetString(SI_DIALOG_CANCEL), function() G.HideAdd() end)
    add.cancel:SetDimensions(110, 30)
    add.cancel:SetAnchor(BOTTOMRIGHT, win, BOTTOMRIGHT, -16, -16)
    T().SkinAll(win)
end

function G.ShowAdd(bag, slot)
    if #G.hosts == 0 then return end
    BuildAdd()
    add.bag, add.slot = bag, slot
    add.item:SetText(G.PieceText(GetItemLink(bag, slot)))
    add.name.edit:SetText("")
    add.pick = G.Opts().last
    add.win:SetHidden(false)
    DrawAdd()
end

function G.HideAdd()
    if add.built then add.win:SetHidden(true) end
    ClearMenu()
end
