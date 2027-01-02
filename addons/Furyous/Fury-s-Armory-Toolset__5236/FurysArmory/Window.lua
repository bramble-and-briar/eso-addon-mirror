-- Fury's Armory Toolset: the window (/farmory).
--   Left: your variations, with the base each was saved on. A green dot marks the one you have on
--   now; variations saved on another base are dimmed. Click a row to see what it holds, double-click
--   to load it. Right: what the picked variation holds, or your armory backup.
--   Bottom: Load, Save new, Update, Rename, Delete, Undo, Back up armory.

local A = FurysArmory
A.windowInner = {}   -- what the Window files share
local I = A.windowInner

A.SCENE = "FurysArmoryWindow"
local ROW_TYPE, ROW_H = 1, 28
local GROUP_TYPE, GROUP_H = 2, 30
I.built, I.open = false, false
-- The icon view (Icons.lua) sits under sideLabel, the rest of the text under it, then the "Show all
-- scribed skills" link (C3)
-- I.sideRest, I.scribedLink, I.viewDrop
I.allScribed = false
local heads, buttons = {}, {}
-- I.picked: the id of the picked variation
-- I.pendingText: text for the side panel, waiting for the window to open
-- I.sideIsPicked: the side panel shows the picked variation (not a backup or other text)
local live            -- what you have on, read when the list is drawn
-- I.TidyClassSkills: below, with Update

local COLUMNS = {
    { key = "name",  text = GetString(SI_FURYSARMORY_VARIATION_2), x = 6,   w = 206,
        tip = GetString(SI_FURYSARMORY_THE_VARIATION_S_NAME_THE_STAR) },
    { key = "class", text = GetString(SI_LIBFURY_W_CLASS),     x = 216, w = 92,  tip = GetString(SI_FURYSARMORY_THE_CLASS_IT_WAS_MADE_ON) },
    { key = "base",  text = GetString(SI_FURYSARMORY_BASE_3),      x = 312, w = 160,
        tip = GetString(SI_FURYSARMORY_THE_CURSE_AND_MUNDUS_IT_WAS) },
    { key = "saved", text = GetString(SI_FURYSARMORY_SAVED),     x = 476, w = 108, tip = GetString(SI_FURYSARMORY_WHEN_IT_WAS_SAVED),
        right = true },
}

local function T() return A.Theme end
local function Vars() return A.Char().vars end

-- Shared builds load on the base they were made on (the checklist can skip it); only one saved with no
-- base goes on any base
local function AnyBase(snap) return snap.anyBase and snap.curse == nil end
local function OnItsBase(snap, now)
    if AnyBase(snap) then return true end
    return snap.curse == now.curse and A.MundusText(snap.mundus) == A.MundusText(now.mundus)
end

-- A favorite keeps var.fav = true on the variation itself (a shared build's star shows on every
-- character). Gold, so it can't be mixed up with the violet marks.
local FAV = ZO_ColorDef:New("F2C94C")

function A.SetFav(id, on)
    local var = A.Var(id)
    if var then var.fav = on or nil end
end

-- Rows
local CURSE_ORDER = { [CURSE_TYPE_NONE] = 1, [CURSE_TYPE_VAMPIRE] = 2, [CURSE_TYPE_WEREWOLF] = 3 }

local function BaseSortText(snap)
    return (CURSE_ORDER[snap.curse] or 9) .. A.MundusText(snap.mundus)
end

-- Inside a base group: by name or by when it was saved (the Base heading sorts by name).
local function SortRows(rows)
    local sv = A.SV()
    local key, up = sv.sort or "name", sv.sortUp ~= false
    table.sort(rows, function(a, b)
        -- favorites first, whatever the sort
        if (a.var.fav == true) ~= (b.var.fav == true) then return a.var.fav == true end
        local va, vb
        if key == "saved" then va, vb = a.var.at or 0, b.var.at or 0
        elseif key == "class" then va, vb = A.ClassName(A.VarClass(a.var)), A.ClassName(A.VarClass(b.var))
        else va, vb = zo_strlower(a.var.name), zo_strlower(b.var.name) end
        if va == vb then return zo_strlower(a.var.name) < zo_strlower(b.var.name) end
        if up then return va < vb end
        return va > vb
    end)
end

local function PaintHeads()
    local sv = A.SV()
    local key, up = sv.sort or "name", sv.sortUp ~= false
    if key == "base" then key = "name" end
    for _, col in ipairs(COLUMNS) do
        local b = heads[col.key]
        b:SetText(T().HeadText(col.text, col.key == key, not up))
        b:SetNormalFontColor((col.key == key and T().VIOLET or T().BLUE):UnpackRGBA())
        b:SetMouseOverFontColor(T().TEXT:UnpackRGBA())
    end
end

local function SetupRow(row, data)
    A.ThemeRow(row, "FurysArmoryRow")   -- ESO theme
    local var = data.var
    local nameLabel = row:GetNamedChild("Name")
    -- A game icon, not "●" (the font has no such letter: it showed as a box) Shared builds carry a
    -- violet Shared mark, their variations sit indented under them (indented, no line-drawing letter:
    -- the game's book font may not have one)
    nameLabel:SetText(zo_strformat(GetString(SI_FURYSARMORY_TEXT_2), tostring((data.kid and "      " or "")),
        tostring((data.same and "|t18:18:EsoUI/Art/Inventory/inventory_icon_equipped.dds|t " or "")), tostring(var.name),
        tostring((data.shared and not data.kid and (GetString(SI_FURYSARMORY_SHARED)) or "")),
        tostring((data.changed and (GetString(SI_FURYSARMORY_CHANGED)) or ""))))
    local dim = not data.sameBase or data.otherClass
    local fav = var.fav == true
    -- A copy of an armory build whose passives were never read
    local unread = A.PassivesMissing(var)
    nameLabel:SetColor((unread and T().BAD or (fav and FAV or (dim and T().MUTED or T().TEXT))):UnpackRGBA())
    local star = row:GetNamedChild("Star")
    -- the game's star is gold already
    if fav then
        star:SetColor(1, 1, 1, 1)
    else
        star:SetColor(T().MUTED:UnpackRGBA())
    end
    star:SetAlpha(fav and 1 or 0.35)
    row:GetNamedChild("Fav"):SetHidden(not fav)
    row:GetNamedChild("Class"):SetText(A.ClassName(A.VarClass(var)))
    row:GetNamedChild("Class"):SetColor((dim and T().MUTED or T().SUB):UnpackRGBA())
    row:GetNamedChild("Base"):SetText(AnyBase(var.snap) and (GetString(SI_FURYSARMORY_ANY_BASE)) or A.BaseText(var.snap))
    row:GetNamedChild("Base"):SetColor((dim and T().MUTED or T().SUB):UnpackRGBA())
    row:GetNamedChild("Saved"):SetText(T().Ago(var.at))
    row:GetNamedChild("Pick"):SetHidden(data.id ~= I.picked)
    row.data = data
end

-- The picked variation's role, set without loading it. Shown only under a picked variation; the side
-- text makes room for it.
-- I.roleDrop
local ROLE_CHOICES = {
    { id = "none", label = GetString(SI_FURYSARMORY_NONE_SAVED_2) },
    { id = LFG_ROLE_DPS,  label = zo_strformat("<<1>>", GetString("SI_LFGROLE", LFG_ROLE_DPS)) },
    { id = LFG_ROLE_HEAL, label = zo_strformat("<<1>>", GetString("SI_LFGROLE", LFG_ROLE_HEAL)) },
    { id = LFG_ROLE_TANK, label = zo_strformat("<<1>>", GetString("SI_LFGROLE", LFG_ROLE_TANK)) },
}

-- I.keepDrop: where the picked variation's gear stays when you load another one. Only with Gear storage
-- and its put back on. I.setsBtn: the picked variation's gear sets.
-- I.wornBtn: From what I wear, while the variation has no sets
local KEEP_CHOICES = { { id = "bank", label = GetString(SI_LIBFURY_W_BANK) }, { id = "bag", label = GetString(SI_FURYSARMORY_BAG_2) } }
-- Use (another enchant, quality, trait or armor weight may stand in) or Exact only; kept on the
-- variation
-- I.nearDrop
local NEAR_CHOICES = { { id = "use", label = GetString(SI_FURYSARMORY_NEAR_USE) },
    { id = "exact", label = GetString(SI_FURYSARMORY_NEAR_EXACT) } }

local function ShowNear(var, show)
    I.nearDrop:SetHidden(not show)
    if not show then return end
    local id = I.picked
    T().SetDrop(I.nearDrop,
        { prefix = GetString(SI_FURYSARMORY_NEAR_PREFIX), choices = NEAR_CHOICES, value = var.snap.noNear and "exact" or "use", min = 150,
        tip = GetString(SI_FURYSARMORY_NEAR_TIP),
        onPick = function(how)
            local v = A.Var(id)
            if not v then return end
            v.snap.noNear = how == "exact" or nil
            A.Msg(zo_strformat(how == "exact" and GetString(SI_FURYSARMORY_NEAR_MSG_EXACT) or GetString(SI_FURYSARMORY_NEAR_MSG_USE),
                v.name))
            if I.picked == id then A.SidePicked() end
        end })
end

local function ShowKeep(var, show)
    local on = show and A.StorageOn() and A.Storage().putBack
    I.keepDrop:SetHidden(not on)
    if not on then return end
    local id = I.picked
    T().SetDrop(I.keepDrop,
        { prefix = GetString(SI_FURYSARMORY_KEEP_IN), choices = KEEP_CHOICES, value = A.KeepBag(id) and "bag" or "bank", min = 140,
        tip = GetString(SI_FURYSARMORY_WHERE_THIS_VARIATION_S_GEAR_STAYS),
        onPick = function(where)
            local v = A.Var(id)
            if not v then return end
            A.SetKeepBag(id, where == "bag")
            A.Msg(((where == "bag") and zo_strformat(GetString(SI_FURYSARMORY_GEAR_STAYS_IN_YOUR_BAG_WHEN_YOU), tostring(v.name))
                or zo_strformat(GetString(SI_FURYSARMORY_GEAR_STAYS_IN_YOUR_BANK_WHEN_YOU), tostring(v.name))))
            if I.picked == id then A.SidePicked() end
        end })
end

local VIEW_CHOICES = { { id = "icons", label = GetString(SI_FURYSARMORY_VIEW_ICONS) },
    { id = "text", label = GetString(SI_FURYSARMORY_VIEW_TEXT) } }

local function ShowRole(var)
    local show = var ~= nil and not A.SetsPageOn()
    I.roleDrop:SetHidden(not show)
    I.viewDrop:SetHidden(not show)
    -- It now sits inside the side panel's top right, and the panel's text moves down under it while it
    -- shows.
    local scroll, side = I.win:GetNamedChild("SideScroll"), I.win:GetNamedChild("Side")
    scroll:ClearAnchors()
    scroll:SetAnchor(TOPLEFT, side, TOPLEFT, 10, show and 44 or 8)
    scroll:SetAnchor(BOTTOMRIGHT, side, BOTTOMRIGHT, -4, -8)
    if show then
        T().SetDrop(I.viewDrop, { prefix = GetString(SI_FURYSARMORY_VIEW), choices = VIEW_CHOICES, value = A.SideView(), min = 120,
            tip = GetString(SI_FURYSARMORY_VIEW_TIP),
            onPick = function(view)
                A.SetSideView(view)
                A.SidePicked()
            end })
    end
    I.setsBtn:SetHidden(not show)
    I.wornBtn:SetHidden(not show or (var.sets ~= nil and #var.sets > 0))
    ShowKeep(var, show)
    ShowNear(var, show)
    local scroll = I.win:GetNamedChild("SideScroll")
    local side = I.win:GetNamedChild("Side")
    -- When Near matches and View don't fit side by side, Near matches goes on a line of its own under
    -- View
    local top = 44
    I.nearDrop:ClearAnchors()
    if show and I.nearDrop:GetWidth() + I.viewDrop:GetWidth() + 24 > side:GetWidth() then
        I.nearDrop:SetAnchor(TOPRIGHT, side, TOPRIGHT, -8, 41)
        top = 78
    else
        I.nearDrop:SetAnchor(TOPLEFT, side, TOPLEFT, 8, 7)
    end
    scroll:ClearAnchors()
    -- The text starts under the top drop-downs (View, Near matches) while they show
    scroll:SetAnchor(TOPLEFT, side, TOPLEFT, 10, show and top or 8)
    scroll:SetAnchor(BOTTOMRIGHT, side, BOTTOMRIGHT, -4, show and -80 or -8)
    if not show then return end
    local id = I.picked
    T().SetDrop(I.roleDrop, { prefix = GetString(SI_FURYSARMORY_ROLE), choices = ROLE_CHOICES, value = var.snap.role or "none", min = 160,
        tip = GetString(SI_FURYSARMORY_THE_GROUP_FINDER_ROLE_THIS_VARIATION),
        onPick = function(role)
            local v = A.Var(id)
            if not v then return end
            v.snap.role = role ~= "none" and role or nil
            A.Msg(zo_strformat(GetString(SI_FURYSARMORY_ROLE_8), tostring(v.name), tostring(A.RoleName(v.snap.role))))
            if I.picked == id then A.SidePicked() end
        end })
end

function A.ShowText(text)
    if not I.built or not I.open then
        I.pendingText = text or ""
        A.ToggleWindow()
        return
    end
    I.sideLabel:SetText(text or "")
    I.sideIsPicked = false
    A.ClearSideExtras()
    ShowRole(nil)
    ZO_Scroll_ResetToTop(I.win:GetNamedChild("SideScroll"))
end

function A.RoleOff() if I.built then ShowRole(nil) end end

-- Hides the icons, the text under them and the scribed link (the side panel shows plain text).
function A.ClearSideExtras()
    if not I.built then return end
    A.HideIcons()
    I.sideRest:ClearAnchors()
    I.sideRest:SetAnchor(TOPLEFT, I.sideLabel, BOTTOMLEFT, 0, 0)
    I.sideRest:SetText("")
    I.scribedLink:SetHidden(true)
end

-- Your other characters that have every class skill line this build's bars use, from Character
-- Tracker's saved skill lines. "" without that addon or a match.
local function HasAll(lines, need)
    for lineId in pairs(need) do
        if not lines[lineId] then return false end
    end
    return true
end

local function AlsoOn(snap)
    local tracker = rawget(_G, "FurysCharacterTracker")
    if not (tracker and tracker.ClassLineIds) then return "" end
    local need, any = {}, false
    for _, bar in pairs(snap.bars or {}) do
        for _, e in ipairs(bar) do
            local line = e.l and SKILLS_DATA_MANAGER:GetSkillLineDataById(e.l)
            if line and line:GetSkillTypeData():GetSkillType() == SKILL_TYPE_CLASS then
                need[e.l], any = true, true
            end
        end
    end
    if not any then return "" end
    local list = tracker.ClassLineIds()   -- called plainly (no pcall, a code rule)
    if type(list) ~= "table" then return "" end
    local me, names = GetCurrentCharacterId(), {}
    for _, who in ipairs(list) do
        if who.id ~= me and HasAll(who.lines, need) then names[#names + 1] = who.name end
    end
    if #names == 0 then return "" end
    table.sort(names)
    return zo_strformat(GetString(SI_FURYSARMORY_ALSO_ON), table.concat(names, ", ")) .. "\n"
end

local function ShowPicked()
    local var = A.Var(I.picked)
    I.sideIsPicked = true
    ShowRole(var)
    if var then
        -- Picking a variation checks the base you are on
        local warn = ""
        local now = live or A.Capture()
        if not OnItsBase(var.snap, now) then
            warn = zo_strformat(GetString(SI_FURYSARMORY_NOT_YOUR_BASE_NOW_YOU_ARE_ON), tostring(A.BaseText(now)),
                tostring(A.BaseHint(var.snap)))
        end
        -- With Gear storage on, each piece says where it is now Who a shared build is for, and what it
        -- was based on
        local head = ""
        if var.snap.anyBase then
            head = zo_strformat(GetString(SI_FURYSARMORY_SHARED_WITH_ALL_CHARACTERS_MADE_ON_4), tostring(A.ClassName(A.VarClass(var))),
                tostring((var.who and (" (" .. var.who .. ")") or "")))
            local parent = var.parent and A.Var("s" .. var.parent)
            if parent then
                head = zo_strformat(GetString(SI_FURYSARMORY_BASED_ON_2), tostring(head), tostring(parent.name))
            end
            head = head .. "\n"
        end
        if A.PassivesMissing(var) then
            head = head .. "|c" .. A.Theme.HEX.BAD .. GetString(SI_FURYSARMORY_NO_PASSIVES_TIP) .. "|r\n"
        end
        -- An example build still says it isn't kept up to date
        if var.example then
            head = head .. "|c" .. A.Theme.HEX.ORANGE .. GetString(SI_FURYSARMORY_EX_SIDE) .. "|r\n"
        end
        -- The variation's gear sets, then everything with their pieces on top
        local sets = ""
        local all = A.Sets()
        for i, setId in ipairs(var.sets or {}) do
            local set = all[setId]
            sets = sets .. (set and zo_strformat(GetString(SI_FURYSARMORY_SET), i, set.name, A.KindName(set.kind))
                                or zo_strformat(GetString(SI_FURYSARMORY_SET_SET_DELETED), i))
        end
        if sets ~= "" then sets = GetString(SI_FURYSARMORY_GEAR_SETS) .. sets .. "\n" end
        local snap = A.VarSnap(var)
        head = head .. AlsoOn(snap)
        local where = A.StorageOn() and A.GearWhere(snap) or nil
        local icons = A.SideView() == "icons"
        local top, rest, more = A.Describe(snap, where, icons, I.allScribed)
        I.sideLabel:SetText(var.name .. "\n\n" .. head .. warn .. sets .. top)
        I.sideRest:ClearAnchors()
        if icons then
            local child = I.win:GetNamedChild("SideScroll"):GetNamedChild("ScrollChild")
            I.sideRest:SetAnchor(TOPLEFT, A.DrawIcons(child, I.sideLabel, snap, where), BOTTOMLEFT, 0, 4)
            I.sideRest:SetText(rest)
        else
            A.HideIcons()
            I.sideRest:SetAnchor(TOPLEFT, I.sideLabel, BOTTOMLEFT, 0, 0)
            I.sideRest:SetText("")
        end
        -- C3: the scribed skills not on the bars, behind a link
        I.scribedLink:SetHidden(more == 0 and not I.allScribed)
        I.scribedLink:SetText(I.allScribed and GetString(SI_FURYSARMORY_SCRIBED_SHOW_SLOTTED)
            or zo_strformat(GetString(SI_FURYSARMORY_SCRIBED_SHOW_ALL), more))
    else
        A.ClearSideExtras()
        I.sideLabel:SetText(GetString(SI_FURYSARMORY_PICK_A_VARIATION_ON_THE_LEFT)
            .. GetString(SI_FURYSARMORY_TO_START_PUT_ON_YOUR_SKILLS)
            .. GetString(SI_FURYSARMORY_DOUBLE_CLICK_A_VARIATION_TO_LOAD))
    end
end

-- Draws the picked variation again (where its gear is may have changed), unless the side panel
-- shows something else.
function A.RefreshPicked()
    if I.built and I.open and I.sideIsPicked then ShowPicked() end
end

-- What the Gear sets page hides while it shows, and the way back
function A.PageControls()
    local out = { I.win:GetNamedChild("Heads"), I.list, I.nameBox, I.search, I.win:GetNamedChild("Footer"), I.roleDrop,
        I.keepDrop, I.setsBtn, I.wornBtn, I.viewDrop, I.nearDrop }
    for _, b in pairs(buttons) do out[#out + 1] = b end
    return out
end

function A.SidePicked() ShowPicked() end
function A.SideShows(text) return I.sideLabel:GetText() == text end

local function UpdateButtons()
    local has = A.Var(I.picked) ~= nil
    for _, name in ipairs({ "Load", "SaveOver", "Rename", "Delete" }) do buttons[name]:SetEnabled(has) end
    buttons.Share:SetEnabled(has)
    -- On a shared build the same button unshares it
    buttons.Share:SetText(A.IsSharedId(I.picked) and (GetString(SI_FURYSARMORY_UNSHARE)) or GetString(SI_FURYSARMORY_SHARE))
    buttons.Undo:SetEnabled(A.Char().undo ~= nil)
end

function A.RefreshWindow()
    if not I.built or not I.open then return end
    I.TidyClassSkills()
    live = A.Capture()
    local rows = {}
    local myClass = GetUnitClassId("player")
    for id, var in pairs(Vars()) do
        local same = A.Same(A.VarSnap(var), live)
        rows[#rows + 1] = { id = id, var = var, same = same, sameBase = A.SameBase(var.snap, live),
                            changed = not same and id == A.Char().current }
    end
    local function RowText(r) return r.var.name .. " " .. A.BaseText(r.var.snap) .. " " .. A.ClassName(A.VarClass(r.var)) end
    rows = T().SearchRows(rows, I.search:GetSearch(), RowText)
    -- Shared builds first, each with its variations under it
    local shared = {}
    for id, var in pairs(A.SharedVars()) do
        local same = A.Same(A.VarSnap(var), live)
        shared[#shared + 1] = { id = id, var = var, same = same, sameBase = OnItsBase(var.snap, live), shared = true,
                                otherClass = A.VarClass(var) ~= myClass, changed = not same and id == A.Char().current }
    end
    shared = T().SearchRows(shared, I.search:GetSearch(), RowText)
    -- Grouped by base. Your base first (green, loads in one click), then Clean, then the other bases A
    -- to Z, each heading saying where to get that base.
    local groups, order = {}, {}
    for _, r in ipairs(rows) do
        local key = A.BaseText(r.var.snap)
        if not groups[key] then
            groups[key] = { key = key, snap = r.var.snap, rows = {}, current = r.sameBase }
            order[#order + 1] = groups[key]
        end
        table.insert(groups[key].rows, r)
    end
    table.sort(order, function(a, b)
        if a.current ~= b.current then return a.current end
        local sa, sb = BaseSortText(a.snap), BaseSortText(b.snap)
        return sa < sb
    end)
    local armory = A.ArmoryBases()
    local data = ZO_ScrollList_GetDataList(I.list)
    ZO_ScrollList_Clear(I.list)
    if #shared > 0 then
        data[#data + 1] = ZO_ScrollList_CreateDataEntry(GROUP_TYPE,
            { text = GetString(SI_FURYSARMORY_SHARED_WITH_ALL_CHARACTERS), hint = GetString(SI_FURYSARMORY_EACH_ON_ITS_OWN_BASE_THE),
                current = false })
        local tops, kids, shown = {}, {}, {}
        for _, r in ipairs(shared) do shown[r.id] = true end
        for _, r in ipairs(shared) do
            local parentId = r.var.parent and ("s" .. r.var.parent)
            if parentId and shown[parentId] then
                kids[parentId] = kids[parentId] or {}
                r.kid = true
                table.insert(kids[parentId], r)
            else
                tops[#tops + 1] = r
            end
        end
        SortRows(tops)
        for _, r in ipairs(tops) do
            data[#data + 1] = ZO_ScrollList_CreateDataEntry(ROW_TYPE, r)
            if kids[r.id] then SortRows(kids[r.id]) end
            for _, k in ipairs(kids[r.id] or {}) do data[#data + 1] = ZO_ScrollList_CreateDataEntry(ROW_TYPE, k) end
        end
    end
    for _, g in ipairs(order) do
        local hint = g.current and (GetString(SI_FURYSARMORY_YOUR_BASE_NOW_LOADS_IN_ONE)) or A.BaseShort(g.snap, armory)
        data[#data + 1] = ZO_ScrollList_CreateDataEntry(GROUP_TYPE, { text = g.key, hint = hint, current = g.current })
        SortRows(g.rows)
        for _, r in ipairs(g.rows) do data[#data + 1] = ZO_ScrollList_CreateDataEntry(ROW_TYPE, r) end
    end
    ZO_ScrollList_Commit(I.list)
    PaintHeads()
    I.win:GetNamedChild("Base"):SetText(zo_strformat(GetString(SI_FURYSARMORY_YOUR_BASE_NOW_4), tostring(A.BaseText(live))))
    local count = NonContiguousCount(Vars())
    I.win:GetNamedChild("Footer"):SetText(((count == 1)
        and zo_strformat(GetString(SI_FURYSARMORY_VARIATION_ON_THIS_CHARACTER_CLICK_A_ROW), count)
        or zo_strformat(GetString(SI_FURYSARMORY_VARIATIONS_ON_THIS_CHARACTER_CLICK_A_ROW), count)))
    UpdateButtons()
end

-- Row mouse
function A.RowEnter(row)
    ZO_ScrollList_MouseEnter(I.list, row)
    local data = row.data
    if not data then return end
    local lines = { zo_strformat(GetString(SI_FURYSARMORY_BASE_4),
            tostring((AnyBase(data.var.snap) and (GetString(SI_FURYSARMORY_ANY_BASE_IT_GOES_ON_THE)) or A.BaseText(data.var.snap)))),
        zo_strformat(GetString(SI_FURYSARMORY_SAVED_4), tostring(T().DateTime(data.var.at))) }
    if A.PassivesMissing(data.var) then
        table.insert(lines, 1, "|c" .. A.Theme.HEX.BAD .. GetString(SI_FURYSARMORY_NO_PASSIVES_TIP) .. "|r\n")
    end
    if data.shared then
        lines[#lines + 1] = zo_strformat(GetString(SI_FURYSARMORY_SHARED_WITH_ALL_CHARACTERS_MADE_ON_3),
            tostring(A.ClassName(A.VarClass(data.var))))
    end
    if data.otherClass then
        lines[#lines + 1] = GetString(SI_FURYSARMORY_ANOTHER_CLASS_IT_STILL_LOADS_CLASS)
    end
    if data.same then lines[#lines + 1] = GetString(SI_FURYSARMORY_YOU_HAVE_THIS_ON_NOW) end
    if data.changed then
        lines[#lines + 1] = GetString(SI_FURYSARMORY_LOADED_LAST_AND_YOU_CHANGED_SOMETHING)
    end
    if not data.sameBase then
        lines[#lines + 1] = zo_strformat(GetString(SI_FURYSARMORY_SAVED_ON_ANOTHER_BASE_LOADING_IT_CHANGES),
            tostring(A.BaseHint(data.var.snap)))
    end
    lines[#lines + 1] = GetString(SI_FURYSARMORY_DOUBLE_CLICK_TO_LOAD_IT_RIGHT)
    lines[#lines + 1] = data.var.fav and (GetString(SI_FURYSARMORY_FAVORITE_CLICK_THE_STAR_TO_TAKE))
        or GetString(SI_FURYSARMORY_CLICK_THE_STAR_IN_FRONT_TO)
    T().ShowTip(row, { title = data.var.name, text = table.concat(lines, "\n") })
end

function A.RowExit(row)
    ZO_ScrollList_MouseExit(I.list, row)
    T().HideTip()
end

-- A click on the star (the first 28 pixels of the row) favorites or unfavorites
local function OnStar(row)
    local x = GetUIMousePosition()
    return x - row:GetLeft() < 28
end

function A.RowClick(row, button)
    local data = row.data
    if not data then return end
    if button == MOUSE_BUTTON_INDEX_LEFT and OnStar(row) then
        A.SetFav(data.id, not data.var.fav)
        A.RefreshWindow()
        return
    end
    I.picked = data.id
    if button == MOUSE_BUTTON_INDEX_RIGHT then I.nameBox.edit:SetText(data.var.name) end
    ShowPicked()
    ZO_ScrollList_RefreshVisible(I.list)
    UpdateButtons()
end

function A.RowDoubleClick(row)
    local data = row.data
    if not data or OnStar(row) then return end
    I.picked = data.id
    A.TryLoad(data.id)
end

function A.HideTip() T().HideTip() end

I.ROW_TYPE, I.ROW_H, I.GROUP_TYPE, I.GROUP_H, I.heads, I.buttons = ROW_TYPE, ROW_H, GROUP_TYPE, GROUP_H, heads, buttons
I.COLUMNS, I.T, I.Vars, I.SetupRow, I.ShowPicked = COLUMNS, T, Vars, SetupRow, ShowPicked
