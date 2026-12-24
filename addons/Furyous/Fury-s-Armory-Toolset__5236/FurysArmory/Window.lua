-- Fury's Armory Toolset: the window (/farmory).
--   Left: your variations, with the base each was saved on. A green dot marks the one you have on
--   now; variations saved on another base are dimmed. Click a row to see what it holds, double-click
--   to load it. Right: what the picked variation holds, or your armory backup.
--   Bottom: Load, Save new, Update, Rename, Delete, Undo, Back up armory.
--   2026.12.15.36: two tabs under the title, Variations (all of the above) and Gear sets
--   (SetsPage.lua).
local A = FurysArmory

A.SCENE = "FurysArmoryWindow"
local ROW_TYPE, ROW_H = 1, 28
local GROUP_TYPE, GROUP_H = 2, 30
local built, open = false, false
local win, list, fragment, search, nameBox, sideLabel
local resize, sideW   -- 2026.12.20.04: the window can be resized (Voracity)
-- 2026.12.19.14: the icon view (Icons.lua) sits under sideLabel, the rest of the text under it,
-- then the "Show all scribed skills" link (C3)
local sideRest, scribedLink, viewDrop
local allScribed = false
local heads, buttons = {}, {}
local picked          -- the id of the picked variation
local pendingText     -- text for the side panel, waiting for the window to open
local sideIsPicked    -- the side panel shows the picked variation (not a backup or other text)
local live            -- what you have on, read when the list is drawn
local TidyClassSkills -- below, with Update

local COLUMNS = {
    { key = "name",  text = GetString(SI_FURYSARMORY_VARIATION_2), x = 6,   w = 214, tip = GetString(SI_FURYSARMORY_THE_VARIATION_S_NAME_THE_STAR) },
    { key = "class", text = GetString(SI_LIBFURY_W_CLASS),     x = 224, w = 100, tip = GetString(SI_FURYSARMORY_THE_CLASS_IT_WAS_MADE_ON) },
    { key = "base",  text = GetString(SI_FURYSARMORY_BASE_3),      x = 328, w = 168, tip = GetString(SI_FURYSARMORY_THE_CURSE_AND_MUNDUS_IT_WAS) },
    { key = "saved", text = GetString(SI_FURYSARMORY_SAVED),     x = 500, w = 84,  tip = GetString(SI_FURYSARMORY_WHEN_IT_WAS_SAVED), right = true },
}

local function T() return A.Theme end
local function Vars() return A.Char().vars end

-- 2026.12.17.04: shared builds load on the base they were made on (the checklist can skip it);
-- only one saved with no base goes on any base
local function AnyBase(snap) return snap.anyBase and snap.curse == nil end
local function OnItsBase(snap, now)
    if AnyBase(snap) then return true end
    return snap.curse == now.curse and A.MundusText(snap.mundus) == A.MundusText(now.mundus)
end

-- 2026.12.17.01 (Albert: "a way to favorite builds, make them highlighted so they are easy to
-- pick out in the list"): a favorite keeps var.fav = true on the variation itself (a shared
-- build's star shows on every character). Gold, so it can't be mixed up with the violet marks.
local FAV = ZO_ColorDef:New("F2C94C")
function A.IsFav(id)
    local var = A.Var(id)
    return var ~= nil and var.fav == true
end

function A.SetFav(id, on)
    local var = A.Var(id)
    if var then var.fav = on or nil end
end

------------------------------------------------------------------------------
-- Rows
------------------------------------------------------------------------------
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
    A.ThemeRow(row, "FurysArmoryRow")   -- 2026.12.19: ESO theme
    local var = data.var
    local nameLabel = row:GetNamedChild("Name")
    -- 2026.12.14.09: a game icon, not "●" (the font has no such letter: it showed as a box)
    -- 2026.12.16.02 (SB1, SB3): shared builds carry a violet Shared mark, their variations sit indented under them
    -- (indented, no line-drawing letter: the game's book font may not have one)
    nameLabel:SetText(zo_strformat(GetString(SI_FURYSARMORY_TEXT_2), tostring((data.kid and "      " or "")), tostring((data.same and "|t18:18:EsoUI/Art/Inventory/inventory_icon_equipped.dds|t " or "")), tostring(var.name), tostring((data.shared and not data.kid and (GetString(SI_FURYSARMORY_SHARED)) or "")), tostring((data.changed and (GetString(SI_FURYSARMORY_CHANGED)) or ""))))
    local dim = not data.sameBase or data.otherClass
    local fav = var.fav == true
    -- 2026.12.21.51 (Albert: "make the name red and when mouseover show the error"): a copy of an
    -- armory build whose passives were never read
    local unread = var.fromArmory and var.snap.partial
    nameLabel:SetColor((unread and T().BAD or (fav and FAV or (dim and T().MUTED or T().TEXT))):UnpackRGBA())
    local star = row:GetNamedChild("Star")
    if fav then star:SetColor(1, 1, 1, 1) else star:SetColor(T().MUTED:UnpackRGBA()) end   -- the game's star is gold already
    star:SetAlpha(fav and 1 or 0.35)
    row:GetNamedChild("Fav"):SetHidden(not fav)
    row:GetNamedChild("Class"):SetText(A.ClassName(A.VarClass(var)))
    row:GetNamedChild("Class"):SetColor((dim and T().MUTED or T().SUB):UnpackRGBA())
    row:GetNamedChild("Base"):SetText(AnyBase(var.snap) and (GetString(SI_FURYSARMORY_ANY_BASE)) or A.BaseText(var.snap))
    row:GetNamedChild("Base"):SetColor((dim and T().MUTED or T().SUB):UnpackRGBA())
    row:GetNamedChild("Saved"):SetText(T().Ago(var.at))
    row:GetNamedChild("Pick"):SetHidden(data.id ~= picked)
    row.data = data
end

local function SetupGroup(row, data)
    A.ThemeRow(row, "FurysArmoryGroup")   -- 2026.12.19: ESO theme
    local name, hint, line = row:GetNamedChild("Name"), row:GetNamedChild("Hint"), row:GetNamedChild("Line")
    name:SetText(data.text)
    hint:SetText(data.hint)
    local color = data.current and T().GOOD or T().BLUE
    name:SetColor(color:UnpackRGBA())
    line:SetColor(color:UnpackRGBA())
    hint:SetColor((data.current and T().GOOD or T().MUTED):UnpackRGBA())
end

-- 2026.12.15.58 (Albert: role pick in the side panel): the picked variation's role, set
-- without loading it. Shown only under a picked variation; the side text makes room for it.
local roleDrop
local ROLE_CHOICES = {
    { id = "none", label = GetString(SI_FURYSARMORY_NONE_SAVED_2) },
    { id = LFG_ROLE_DPS,  label = zo_strformat("<<1>>", GetString("SI_LFGROLE", LFG_ROLE_DPS)) },
    { id = LFG_ROLE_HEAL, label = zo_strformat("<<1>>", GetString("SI_LFGROLE", LFG_ROLE_HEAL)) },
    { id = LFG_ROLE_TANK, label = zo_strformat("<<1>>", GetString("SI_LFGROLE", LFG_ROLE_TANK)) },
}

-- 2026.12.16.15 (AO1): where the picked variation's gear stays when you load another one.
-- Only with Gear storage and its put back on (nothing is put back otherwise).
local keepDrop
local setsBtn   -- 2026.12.18.18: the picked variation's gear sets
local wornBtn   -- 2026.12.18.20: From what I wear, while the variation has no sets
local KEEP_CHOICES = { { id = "bank", label = GetString(SI_LIBFURY_W_BANK) }, { id = "bag", label = GetString(SI_FURYSARMORY_BAG_2) } }

-- 2026.12.21.06 (Albert: "I want a choice to use near matches for each variation"): Use (another
-- enchant, quality, trait or armor weight may stand in) or Exact only; kept on the variation
local nearDrop
local NEAR_CHOICES = { { id = "use", label = GetString(SI_FURYSARMORY_NEAR_USE) }, { id = "exact", label = GetString(SI_FURYSARMORY_NEAR_EXACT) } }

local function ShowNear(var, show)
    nearDrop:SetHidden(not show)
    if not show then return end
    local id = picked
    T().SetDrop(nearDrop, { prefix = GetString(SI_FURYSARMORY_NEAR_PREFIX), choices = NEAR_CHOICES, value = var.snap.noNear and "exact" or "use", min = 150,
        tip = GetString(SI_FURYSARMORY_NEAR_TIP),
        onPick = function(how)
            local v = A.Var(id)
            if not v then return end
            v.snap.noNear = how == "exact" or nil
            A.Msg(zo_strformat(how == "exact" and GetString(SI_FURYSARMORY_NEAR_MSG_EXACT) or GetString(SI_FURYSARMORY_NEAR_MSG_USE), v.name))
            if picked == id then A.SidePicked() end
        end })
end

local function ShowKeep(var, show)
    local on = show and A.StorageOn() and A.Storage().putBack
    keepDrop:SetHidden(not on)
    if not on then return end
    local id = picked
    T().SetDrop(keepDrop, { prefix = GetString(SI_FURYSARMORY_KEEP_IN), choices = KEEP_CHOICES, value = A.KeepBag(id) and "bag" or "bank", min = 140,
        tip = GetString(SI_FURYSARMORY_WHERE_THIS_VARIATION_S_GEAR_STAYS),
        onPick = function(where)
            local v = A.Var(id)
            if not v then return end
            A.SetKeepBag(id, where == "bag")
            A.Msg(((where == "bag") and zo_strformat(GetString(SI_FURYSARMORY_GEAR_STAYS_IN_YOUR_BAG_WHEN_YOU), tostring(v.name)) or zo_strformat(GetString(SI_FURYSARMORY_GEAR_STAYS_IN_YOUR_BANK_WHEN_YOU), tostring(v.name))))
            if picked == id then A.SidePicked() end
        end })
end

local VIEW_CHOICES = { { id = "icons", label = GetString(SI_FURYSARMORY_VIEW_ICONS) }, { id = "text", label = GetString(SI_FURYSARMORY_VIEW_TEXT) } }

local function ShowRole(var)
    local show = var ~= nil and not A.SetsPageOn()
    roleDrop:SetHidden(not show)
    viewDrop:SetHidden(not show)
    -- 2026.12.19.17 (Albert: the drop-down covered Copy backup and ESO-Hub): it now sits inside the
    -- side panel's top right, and the panel's text moves down under it while it shows.
    local scroll, side = win:GetNamedChild("SideScroll"), win:GetNamedChild("Side")
    scroll:ClearAnchors()
    scroll:SetAnchor(TOPLEFT, side, TOPLEFT, 10, show and 44 or 8)
    scroll:SetAnchor(BOTTOMRIGHT, side, BOTTOMRIGHT, -4, -8)
    if show then
        T().SetDrop(viewDrop, { prefix = GetString(SI_FURYSARMORY_VIEW), choices = VIEW_CHOICES, value = A.SideView(), min = 120,
            tip = GetString(SI_FURYSARMORY_VIEW_TIP),
            onPick = function(view)
                A.SetSideView(view)
                A.SidePicked()
            end })
    end
    setsBtn:SetHidden(not show)
    wornBtn:SetHidden(not show or (var.sets ~= nil and #var.sets > 0))
    ShowKeep(var, show)
    ShowNear(var, show)
    local scroll = win:GetNamedChild("SideScroll")
    local side = win:GetNamedChild("Side")
    -- 2026.12.21.20 (Albert: "button overlap when I choose use exact matches"): when Near matches
    -- and View don't fit side by side, Near matches goes on a line of its own under View
    local top = 44
    nearDrop:ClearAnchors()
    if show and nearDrop:GetWidth() + viewDrop:GetWidth() + 24 > side:GetWidth() then
        nearDrop:SetAnchor(TOPRIGHT, side, TOPRIGHT, -8, 41)
        top = 78
    else
        nearDrop:SetAnchor(TOPLEFT, side, TOPLEFT, 8, 7)
    end
    scroll:ClearAnchors()
    -- 2026.12.21.06: the text starts under the top drop-downs (View, Near matches) while they show
    scroll:SetAnchor(TOPLEFT, side, TOPLEFT, 10, show and top or 8)
    scroll:SetAnchor(BOTTOMRIGHT, side, BOTTOMRIGHT, -4, show and -80 or -8)
    if not show then return end
    local id = picked
    T().SetDrop(roleDrop, { prefix = GetString(SI_FURYSARMORY_ROLE), choices = ROLE_CHOICES, value = var.snap.role or "none", min = 160,
        tip = GetString(SI_FURYSARMORY_THE_GROUP_FINDER_ROLE_THIS_VARIATION),
        onPick = function(role)
            local v = A.Var(id)
            if not v then return end
            v.snap.role = role ~= "none" and role or nil
            A.Msg(zo_strformat(GetString(SI_FURYSARMORY_ROLE_8), tostring(v.name), tostring(A.RoleName(v.snap.role))))
            if picked == id then A.SidePicked() end
        end })
end

function A.ShowText(text)
    if not built or not open then
        pendingText = text or ""
        A.ToggleWindow()
        return
    end
    sideLabel:SetText(text or "")
    sideIsPicked = false
    A.ClearSideExtras()
    ShowRole(nil)
    ZO_Scroll_ResetToTop(win:GetNamedChild("SideScroll"))
end

function A.RoleOff() if built then ShowRole(nil) end end

-- Hides the icons, the text under them and the scribed link (the side panel shows plain text).
function A.ClearSideExtras()
    if not built then return end
    A.HideIcons()
    sideRest:ClearAnchors()
    sideRest:SetAnchor(TOPLEFT, sideLabel, BOTTOMLEFT, 0, 0)
    sideRest:SetText("")
    scribedLink:SetHidden(true)
end

-- 2026.12.21.43 (one-product review, C2): your other characters that have every class skill line this
-- build's bars use, from Character Tracker's saved skill lines. "" without that addon or a match.
local function AlsoOn(snap)
    local tracker = rawget(_G, "FurysCharacterTracker")
    if not (tracker and tracker.ClassLineIds) then return "" end
    local need, any = {}, false
    for _, bar in pairs(snap.bars or {}) do
        for _, e in ipairs(bar) do
            local line = e.l and SKILLS_DATA_MANAGER:GetSkillLineDataById(e.l)
            if line and line:GetSkillTypeData():GetSkillType() == SKILL_TYPE_CLASS then need[e.l], any = true, true end
        end
    end
    if not any then return "" end
    local list = tracker.ClassLineIds()   -- 2026.12.21.45: called plainly (no pcall, a code rule)
    if type(list) ~= "table" then return "" end
    local me, names = GetCurrentCharacterId(), {}
    for _, who in ipairs(list) do
        local has = who.id ~= me
        if has then
            for lineId in pairs(need) do
                if not who.lines[lineId] then has = false break end
            end
        end
        if has then names[#names + 1] = who.name end
    end
    if #names == 0 then return "" end
    table.sort(names)
    return zo_strformat(GetString(SI_FURYSARMORY_ALSO_ON), table.concat(names, ", ")) .. "\n"
end

local function ShowPicked()
    local var = A.Var(picked)
    sideIsPicked = true
    ShowRole(var)
    if var then
        -- 2026.12.14.11: picking a variation checks the base you are on
        local warn = ""
        local now = live or A.Capture()
        if not OnItsBase(var.snap, now) then
            warn = zo_strformat(GetString(SI_FURYSARMORY_NOT_YOUR_BASE_NOW_YOU_ARE_ON), tostring(A.BaseText(now)), tostring(A.BaseHint(var.snap)))
        end
        -- 2026.12.15.35: with Gear storage on, each piece says where it is now
        -- 2026.12.16.02: who a shared build is for, and what it was based on
        local head = ""
        if var.snap.anyBase then
            head = zo_strformat(GetString(SI_FURYSARMORY_SHARED_WITH_ALL_CHARACTERS_MADE_ON_4), tostring(A.ClassName(A.VarClass(var))), tostring((var.who and (" (" .. var.who .. ")") or "")))
            local parent = var.parent and A.Var("s" .. var.parent)
            if parent then head = zo_strformat(GetString(SI_FURYSARMORY_BASED_ON_2), tostring(head), tostring(parent.name)) end
            head = head .. "\n"
        end
        if var.fromArmory and var.snap.partial then head = head .. "|c" .. A.Theme.HEX.BAD .. GetString(SI_FURYSARMORY_NO_PASSIVES_TIP) .. "|r\n" end
        -- 2026.12.21.38: an example build still says it isn't kept up to date
        if var.example then head = head .. "|c" .. A.Theme.HEX.ORANGE .. GetString(SI_FURYSARMORY_EX_SIDE) .. "|r\n" end
        -- 2026.12.18.18: the variation's gear sets, then everything with their pieces on top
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
        local top, rest, more = A.Describe(snap, where, icons, allScribed)
        sideLabel:SetText(var.name .. "\n\n" .. head .. warn .. sets .. top)
        sideRest:ClearAnchors()
        if icons then
            local child = win:GetNamedChild("SideScroll"):GetNamedChild("ScrollChild")
            sideRest:SetAnchor(TOPLEFT, A.DrawIcons(child, sideLabel, snap, where), BOTTOMLEFT, 0, 4)
            sideRest:SetText(rest)
        else
            A.HideIcons()
            sideRest:SetAnchor(TOPLEFT, sideLabel, BOTTOMLEFT, 0, 0)
            sideRest:SetText("")
        end
        -- C3: the scribed skills not on the bars, behind a link
        scribedLink:SetHidden(more == 0 and not allScribed)
        scribedLink:SetText(allScribed and GetString(SI_FURYSARMORY_SCRIBED_SHOW_SLOTTED) or zo_strformat(GetString(SI_FURYSARMORY_SCRIBED_SHOW_ALL), more))
    else
        A.ClearSideExtras()
        sideLabel:SetText(GetString(SI_FURYSARMORY_PICK_A_VARIATION_ON_THE_LEFT)
            .. GetString(SI_FURYSARMORY_TO_START_PUT_ON_YOUR_SKILLS)
            .. GetString(SI_FURYSARMORY_DOUBLE_CLICK_A_VARIATION_TO_LOAD))
    end
end

-- Draws the picked variation again (where its gear is may have changed), unless the side panel
-- shows something else.
function A.RefreshPicked()
    if built and open and sideIsPicked then ShowPicked() end
end

-- 2026.12.15.36: what the Gear sets page hides while it shows, and the way back
function A.PageControls()
    local out = { win:GetNamedChild("Heads"), list, nameBox, search, win:GetNamedChild("Footer"), roleDrop, keepDrop, setsBtn, wornBtn, viewDrop, nearDrop }
    for _, b in pairs(buttons) do out[#out + 1] = b end
    return out
end

function A.SidePicked() ShowPicked() end
function A.SideShows(text) return sideLabel:GetText() == text end

local function UpdateButtons()
    local has = A.Var(picked) ~= nil
    for _, name in ipairs({ "Load", "SaveOver", "Rename", "Delete" }) do buttons[name]:SetEnabled(has) end
    buttons.Share:SetEnabled(has)
    -- 2026.12.16.09: on a shared build the same button unshares it
    buttons.Share:SetText(A.IsSharedId(picked) and (GetString(SI_FURYSARMORY_UNSHARE)) or GetString(SI_FURYSARMORY_SHARE))
    buttons.Undo:SetEnabled(A.Char().undo ~= nil)
end

function A.RefreshWindow()
    if not built or not open then return end
    TidyClassSkills()
    live = A.Capture()
    local rows = {}
    local myClass = GetUnitClassId("player")
    for id, var in pairs(Vars()) do
        local same = A.Same(A.VarSnap(var), live)
        rows[#rows + 1] = { id = id, var = var, same = same, sameBase = A.SameBase(var.snap, live),
                            changed = not same and id == A.Char().current }
    end
    local function RowText(r) return r.var.name .. " " .. A.BaseText(r.var.snap) .. " " .. A.ClassName(A.VarClass(r.var)) end
    rows = T().SearchRows(rows, search:GetSearch(), RowText)
    -- 2026.12.16.02 (SB1): shared builds first, each with its variations under it
    local shared = {}
    for id, var in pairs(A.SharedVars()) do
        local same = A.Same(A.VarSnap(var), live)
        shared[#shared + 1] = { id = id, var = var, same = same, sameBase = OnItsBase(var.snap, live), shared = true,
                                otherClass = A.VarClass(var) ~= myClass, changed = not same and id == A.Char().current }
    end
    shared = T().SearchRows(shared, search:GetSearch(), RowText)
    -- 2026.12.15.01 (Albert): grouped by base. Your base first (green, loads in one click), then
    -- Clean, then the other bases A to Z, each heading saying where to get that base.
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
    local data = ZO_ScrollList_GetDataList(list)
    ZO_ScrollList_Clear(list)
    if #shared > 0 then
        data[#data + 1] = ZO_ScrollList_CreateDataEntry(GROUP_TYPE, { text = GetString(SI_FURYSARMORY_SHARED_WITH_ALL_CHARACTERS), hint = GetString(SI_FURYSARMORY_EACH_ON_ITS_OWN_BASE_THE), current = false })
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
            if kids[r.id] then
                SortRows(kids[r.id])
                for _, k in ipairs(kids[r.id]) do data[#data + 1] = ZO_ScrollList_CreateDataEntry(ROW_TYPE, k) end
            end
        end
    end
    for _, g in ipairs(order) do
        local hint = g.current and (GetString(SI_FURYSARMORY_YOUR_BASE_NOW_LOADS_IN_ONE)) or A.BaseShort(g.snap, armory)
        data[#data + 1] = ZO_ScrollList_CreateDataEntry(GROUP_TYPE, { text = g.key, hint = hint, current = g.current })
        SortRows(g.rows)
        for _, r in ipairs(g.rows) do data[#data + 1] = ZO_ScrollList_CreateDataEntry(ROW_TYPE, r) end
    end
    ZO_ScrollList_Commit(list)
    PaintHeads()
    win:GetNamedChild("Base"):SetText(zo_strformat(GetString(SI_FURYSARMORY_YOUR_BASE_NOW_4), tostring(A.BaseText(live))))
    local count = NonContiguousCount(Vars())
    win:GetNamedChild("Footer"):SetText(((count == 1) and zo_strformat(GetString(SI_FURYSARMORY_VARIATION_ON_THIS_CHARACTER_CLICK_A_ROW), count) or zo_strformat(GetString(SI_FURYSARMORY_VARIATIONS_ON_THIS_CHARACTER_CLICK_A_ROW), count)))
    UpdateButtons()
end

------------------------------------------------------------------------------
-- Row mouse
------------------------------------------------------------------------------
function A.RowEnter(row)
    ZO_ScrollList_MouseEnter(list, row)
    local data = row.data
    if not data then return end
    local lines = { zo_strformat(GetString(SI_FURYSARMORY_BASE_4), tostring((AnyBase(data.var.snap) and (GetString(SI_FURYSARMORY_ANY_BASE_IT_GOES_ON_THE)) or A.BaseText(data.var.snap)))), zo_strformat(GetString(SI_FURYSARMORY_SAVED_4), tostring(T().DateTime(data.var.at))) }
    if data.var.fromArmory and data.var.snap.partial then
        table.insert(lines, 1, "|c" .. A.Theme.HEX.BAD .. GetString(SI_FURYSARMORY_NO_PASSIVES_TIP) .. "|r\n")
    end
    if data.shared then lines[#lines + 1] = zo_strformat(GetString(SI_FURYSARMORY_SHARED_WITH_ALL_CHARACTERS_MADE_ON_3), tostring(A.ClassName(A.VarClass(data.var)))) end
    if data.otherClass then lines[#lines + 1] = GetString(SI_FURYSARMORY_ANOTHER_CLASS_IT_STILL_LOADS_CLASS) end
    if data.same then lines[#lines + 1] = GetString(SI_FURYSARMORY_YOU_HAVE_THIS_ON_NOW) end
    if data.changed then lines[#lines + 1] = GetString(SI_FURYSARMORY_LOADED_LAST_AND_YOU_CHANGED_SOMETHING) end
    if not data.sameBase then
        lines[#lines + 1] = zo_strformat(GetString(SI_FURYSARMORY_SAVED_ON_ANOTHER_BASE_LOADING_IT_CHANGES), tostring(A.BaseHint(data.var.snap)))
    end
    lines[#lines + 1] = GetString(SI_FURYSARMORY_DOUBLE_CLICK_TO_LOAD_IT_RIGHT)
    lines[#lines + 1] = data.var.fav and (GetString(SI_FURYSARMORY_FAVORITE_CLICK_THE_STAR_TO_TAKE)) or GetString(SI_FURYSARMORY_CLICK_THE_STAR_IN_FRONT_TO)
    T().ShowTip(row, { title = data.var.name, text = table.concat(lines, "\n") })
end

function A.RowExit(row)
    ZO_ScrollList_MouseExit(list, row)
    T().HideTip()
end

-- 2026.12.17.03: a click on the star (the first 28 pixels of the row) favorites or unfavorites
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
    picked = data.id
    if button == MOUSE_BUTTON_INDEX_RIGHT then nameBox.edit:SetText(data.var.name) end
    ShowPicked()
    ZO_ScrollList_RefreshVisible(list)
    UpdateButtons()
end

function A.RowDoubleClick(row)
    local data = row.data
    if not data or OnStar(row) then return end
    picked = data.id
    A.TryLoad(data.id)
end

function A.HideTip() T().HideTip() end


------------------------------------------------------------------------------
-- Buttons
------------------------------------------------------------------------------
local function TypedName()
    return zo_strtrim(nameBox.edit:GetText() or "")
end

local function FindByName(name)
    local low = zo_strlower(name)
    for id, var in pairs(Vars()) do
        if zo_strlower(var.name) == low then return id end
    end
    for id, var in pairs(A.SharedVars()) do
        if zo_strlower(var.name) == low then return id end
    end
end

local function SaveNew()
    local c = A.Char()
    -- 2026.12.16.02 (SB3): with a shared build picked, a variation of it, saved under it
    if A.IsSharedId(picked) and A.Var(picked) then
        A.SharedSaveNew(picked, TypedName(), function(id)
            picked = id
            nameBox.edit:SetText("")
            ShowPicked()
            A.RefreshWindow()
        end)
        return
    end
    local name = TypedName()
    if name == "" then name = c.lastArmory or zo_strformat(GetString(SI_FURYSARMORY_VARIATION_3), c.nextId) end
    if FindByName(name) then
        A.Msg(zo_strformat(GetString(SI_FURYSARMORY_THERE_IS_ALREADY_A_VARIATION_CALLED_PICK), tostring(name)))
        return
    end
    local id = c.nextId
    c.nextId = id + 1
    c.vars[id] = { name = name, snap = A.Capture(), at = os.time(), keep = "bag" }   -- 2026.12.18.15: Bag unless you pick Bank
    if A.LookOn() then c.vars[id].snap.look = A.LookCapture() end
    if A.QuickOn() then c.vars[id].snap.quick = A.QuickCapture() end
    c.current = id
    picked = id
    nameBox.edit:SetText("")
    A.Msg(zo_strformat(GetString(SI_FURYSARMORY_SAVED_5), tostring(name), tostring(A.BaseText(c.vars[id].snap))))
    A.LockSaved(true)
    A.RefreshMarks()
    ShowPicked()
    A.RefreshWindow()
end

-- Update (2026.12.15.03; was Save over): keeps the small changes you made to a variation (new
-- skill points, a rank, a piece of gear) and lists them first. New skills and passive ranks can
-- go to your other variations too, since they come from points every variation has.
-- 2026.12.15.11 (Albert: "these are class masteries so can only go to pure class builds"): a
-- skill from a class line only goes to variations that have that line on, and a Class Mastery
-- passive only to pure class variations (all class lines your own class).
-- 2026.12.21.36 (ESO Profiler: the first open asked the game for the same skill lines 1,908 times):
-- each skill line is looked up once a session.
local lineData = {}
local function LineData(lineId)
    local line = lineData[lineId]
    if line == nil then
        line = SKILLS_DATA_MANAGER:GetSkillLineDataById(lineId) or false
        lineData[lineId] = line
    end
    return line or nil
end

local function ClassLine(e)
    local line = LineData(e.l)
    if line and line.IsClassSkillLine and line:IsClassSkillLine() then return line end
end

local function IsPure(snap)
    for _, lineId in ipairs(snap.lines or {}) do
        local line = LineData(lineId)
        if line and not (line.IsClassMastery and line:IsClassMastery())
           and line.IsPlayerClassSkillLine and not line:IsPlayerClassSkillLine() then
            return false
        end
    end
    return true
end

local function Fits(e, snap)
    local line = ClassLine(e)
    if not line then return true end
    if line.IsClassMastery and line:IsClassMastery() then return IsPure(snap) end
    for _, lineId in ipairs(snap.lines or {}) do
        if lineId == e.l then return true end
    end
    return false
end

-- Takes out class skills a variation can't use (Class Mastery on a subclassed one, a class line it
-- doesn't have on), once a session: 2026.12.15.10 and before could add them with "Add to all".
local tidied
TidyClassSkills = function()
    if tidied then return end
    tidied = true
    local removed = 0
    for _, var in pairs(Vars()) do
        if not var.snap.partial then
            local keep, list = {}, A.Skills(var.snap)
            for _, e in ipairs(list) do
                if Fits(e, var.snap) then keep[#keep + 1] = e end
            end
            if #keep < #list then
                removed = removed + #list - #keep
                A.SetSkills(var.snap, keep)
            end
        end
    end
    if removed > 0 then A.Msg(zo_strformat(GetString(SI_FURYSARMORY_TOOK_OUT_CLASS_FROM_VARIATIONS_THAT), removed, removed == 1 and (GetString(SI_FURYSARMORY_SKILL)) or GetString(SI_FURYSARMORY_SKILLS_2))) end
end

-- What each other full variation would get: { [otherId] = { entries } }, and per skill how many.
local function PlanOthers(id, added)
    local plan, per, varCount = {}, {}, 0
    for otherId, other in pairs(Vars()) do
        if otherId ~= id and not other.snap.partial then
            local have = {}
            for _, e in ipairs(A.Skills(other.snap)) do have[e.l .. ":" .. e.i] = e end
            local list = {}
            for _, e in ipairs(added) do
                local h = have[e.l .. ":" .. e.i]
                if Fits(e, other.snap) and (not h or (e.p and (h.k or 0) < (e.k or 0))) then
                    list[#list + 1] = e
                    local label = A.SkillLabel(e)
                    per[label] = (per[label] or 0) + 1
                end
            end
            if #list > 0 then plan[otherId], varCount = list, varCount + 1 end
        end
    end
    return plan, per, varCount
end

local function AddToOthers(plan)
    local count = 0
    for otherId, list in pairs(plan) do
        local other = Vars()[otherId]
        if other then
            local have, skills = {}, A.Skills(other.snap)
            for _, e in ipairs(skills) do have[e.l .. ":" .. e.i] = e end
            for _, e in ipairs(list) do
                local h = have[e.l .. ":" .. e.i]
                if not h then
                    table.insert(skills, { l = e.l, i = e.i, k = e.k, p = e.p })
                elseif e.p and (h.k or 0) < (e.k or 0) then
                    h.k = e.k
                end
            end
            A.SetSkills(other.snap, skills)   -- changed: saved as text again when the game saves
            count = count + 1
        end
    end
    return count
end

local function SaveOver()
    local id = picked
    -- 2026.12.16.02 (SB4): a shared build asks first, then changes for every character
    if A.IsSharedId(id) then
        A.SharedUpdate(id, function() ShowPicked() A.RefreshWindow() end)
        return
    end
    local var = id and Vars()[id]
    if not var then return end
    local now = A.Capture()
    -- 2026.12.15.59: the look comes along when Look is on; otherwise the saved one stays
    if A.LookOn() then now.look = A.LookCapture() else now.look = var.snap.look end
    if A.QuickOn() then now.quick = A.QuickCapture() else now.quick = var.snap.quick end
    local changes = A.Changes(var.snap, now)
    if #changes == 0 then A.Msg(zo_strformat(GetString(SI_FURYSARMORY_ALREADY_MATCHES_WHAT_YOU_HAVE_ON_2), tostring(var.name))) return end
    local added = A.NewPoints(var.snap, now)
    local text = zo_strformat(GetString(SI_FURYSARMORY_UPDATE_WITH_WHAT_YOU_HAVE_ON_NOW), tostring(var.name), table.concat(changes, "\n"))
    T().Confirm(GetString(SI_FURYSARMORY_UPDATE_2), text, GetString(SI_FURYSARMORY_UPDATE_2), function()
        now.noNear = var.snap.noNear   -- its Near matches choice stays
        var.snap, var.at = now, os.time()
        A.Char().current = id
        A.Msg(zo_strformat(GetString(SI_FURYSARMORY_UPDATED_3), tostring(var.name), table.concat(changes, "; ")))
        A.LockSaved(true)
        A.RefreshMarks()
        ShowPicked()
        A.RefreshWindow()
        local plan, per, varCount = PlanOthers(id, added)
        if varCount > 0 then
            local lines = {}
            for name, n in pairs(per) do lines[#lines + 1] = zo_strformat("<<1>> (<<2>> <<3>>)", name, n, n == 1 and (GetString(SI_FURYSARMORY_VARIATION)) or GetString(SI_FURYSARMORY_VARIATIONS)) end
            table.sort(lines)
            -- a moment later, so the first pop-up has closed before the second opens
            zo_callLater(function() T().Confirm(GetString(SI_FURYSARMORY_YOUR_OTHER_VARIATIONS), zo_strformat(GetString(SI_FURYSARMORY_ADD_THESE_TO_YOUR_OTHER_VARIATIONS),
                table.concat(lines, "\n")), GetString(SI_FURYSARMORY_ADD_THEM), function()
                local done = AddToOthers(plan)
                A.Msg(((done == 1) and zo_strformat(GetString(SI_FURYSARMORY_ADDED_TO_OTHER_VARIATION), done) or zo_strformat(GetString(SI_FURYSARMORY_ADDED_TO_OTHER_VARIATIONS), done)))
                A.RefreshWindow()
            end) end, 200)
        end
    end)
end

local function Rename()
    local var = A.Var(picked)
    if not var then return end
    local name = TypedName()
    if name == "" then
        A.Msg(GetString(SI_FURYSARMORY_TYPE_THE_NEW_NAME_IN_THE))
        nameBox.edit:TakeFocus()
        return
    end
    local other = FindByName(name)
    if other and other ~= picked then A.Msg(zo_strformat(GetString(SI_FURYSARMORY_THERE_IS_ALREADY_A_VARIATION_CALLED_2), tostring(name))) return end
    A.Msg(zo_strformat(GetString(SI_FURYSARMORY_RENAMED_TO), tostring(var.name), tostring(name)))
    var.name = name
    nameBox.edit:SetText("")
    ShowPicked()
    A.RefreshWindow()
end

local function Delete()
    if A.IsSharedId(picked) then
        A.SharedDelete(picked, function()
            picked = nil
            ShowPicked()
            A.RefreshWindow()
        end)
        return
    end
    local var = picked and Vars()[picked]
    if not var then return end
    local id = picked   -- the one the question names, whatever is picked when you answer
    T().Confirm(GetString(SI_LIBFURY_W_DELETE), zo_strformat(GetString(SI_FURYSARMORY_DELETE_THIS_CANT_BE_UNDONE), tostring(var.name)), GetString(SI_LIBFURY_W_DELETE), function()
        Vars()[id] = nil
        if A.Char().current == id then A.Char().current = nil end
        A.Msg(zo_strformat(GetString(SI_FURYSARMORY_DELETED_2), tostring(var.name)))
        if picked == id then picked = nil end
        ShowPicked()
        A.RefreshWindow()
    end, nil, "danger")
end

local BUTTONS = {
    { key = "Load", text = GetString(SI_FURYSARMORY_LOAD), kind = "main", fn = function() if picked then A.TryLoad(picked) end end,
      tip = GetString(SI_FURYSARMORY_PUTS_THE_PICKED_VARIATION_ON_SKILLS) },
    { key = "SaveNew", text = GetString(SI_FURYSARMORY_SAVE_NEW), fn = SaveNew,
      tip = GetString(SI_FURYSARMORY_SAVES_WHAT_YOU_HAVE_ON_NOW) },
    { key = "SaveOver", text = GetString(SI_FURYSARMORY_UPDATE_2), fn = SaveOver,
      tip = GetString(SI_FURYSARMORY_KEEPS_THE_CHANGES_YOU_MADE_TO) },
    { key = "Share", text = GetString(SI_FURYSARMORY_SHARE), fn = function()
        if picked and A.IsSharedId(picked) then
            A.UnshareVar(picked, function(id) picked = id ShowPicked() A.RefreshWindow() end)
        elseif picked then
            A.ShareVar(picked, function(id) picked = id ShowPicked() A.RefreshWindow() end)
        end
    end,
      tip = function()
          if picked and A.IsSharedId(picked) then
              return GetString(SI_FURYSARMORY_MOVES_THE_PICKED_SHARED_BUILD_BACK)
          end
          return GetString(SI_FURYSARMORY_MOVES_THE_PICKED_VARIATION_TO_SHARED)
      end },
    { key = "Rename", text = GetString(SI_FURYSARMORY_RENAME), fn = Rename,
      tip = GetString(SI_FURYSARMORY_GIVES_THE_PICKED_VARIATION_THE_NAME) },
    { key = "Delete", text = GetString(SI_LIBFURY_W_DELETE), kind = "danger", fn = Delete,
      tip = GetString(SI_FURYSARMORY_DELETES_THE_PICKED_VARIATION) },
    { key = "Bases", text = GetString(SI_FURYSARMORY_BASES), fn = function() A.ShowBases() end,
      tip = GetString(SI_FURYSARMORY_WHICH_BASES_CURSE_AND_MUNDUS_YOUR) },
    { key = "Undo", text = GetString(SI_FURYSARMORY_UNDO), fn = function() A.Undo() end,
      tip = GetString(SI_FURYSARMORY_PUTS_BACK_WHAT_YOU_HAD_ON) },
    { key = "Backup", text = GetString(SI_FURYSARMORY_BACK_UP_ARMORY), top = true, w = 132, fn = function() A.BackupArmory() end,
      tip = GetString(SI_FURYSARMORY_SAVES_A_WRITTEN_COPY_OF_EVERY) },
    { key = "FromArmory", text = GetString(SI_FURYSARMORY_FROM_ARMORY), top = true, w = 108, fn = function() A.ConfirmArmoryToVariations() end,
      tip = GetString(SI_FURYSARMORY_MAKES_ONE_VARIATION_FROM_EACH_ARMORY) },
    { key = "Copy", text = GetString(SI_FURYSARMORY_COPY_BACKUP), top = true, w = 108, fn = function() A.ShowCopy("latest") end,
      tip = GetString(SI_FURYSARMORY_SHOWS_YOUR_LATEST_ARMORY_BACKUP_IN) },
    -- 2026.12.16.01 (EH1): ESO-Hub import and export
    { key = "Hub", text = GetString(SI_FURYSARMORY_ESO_HUB), arrow = true, top = true, w = 108, fn = function(self) A.HubMenu(buttons.Hub, A.Var(picked) or A.Var(A.Char().current)) end,
      tip = GetString(SI_FURYSARMORY_IMPORT_A_BUILD_FROM_ESO_HUB) },
}

-- the variation picked in the list (or nil)
function A.PickedVar() return A.Var(picked) end

------------------------------------------------------------------------------
-- Building the window
------------------------------------------------------------------------------
local function MakeHeads()
    local parent = win:GetNamedChild("Heads")
    for _, col in ipairs(COLUMNS) do
        local b = WINDOW_MANAGER:CreateControlFromVirtual(parent:GetName() .. col.key, parent, "FurysArmoryHead")
        b:SetWidth(col.w)
        b:SetAnchor(LEFT, parent, LEFT, col.x, 0)
        b:SetHorizontalAlignment(col.right and TEXT_ALIGN_RIGHT or TEXT_ALIGN_LEFT)
        b:SetHandler("OnClicked", function()
            local sv = A.SV()
            if sv.sort == col.key or (sv.sort == nil and col.key == "name") then
                sv.sort, sv.sortUp = col.key, sv.sortUp == false
            else
                sv.sort, sv.sortUp = col.key, true
            end
            A.RefreshWindow()
        end)
        b:SetHandler("OnMouseEnter", function(self) T().ShowTip(self, col.tip .. GetString(SI_FURYSARMORY_CLICK_TO_SORT_CLICK_AGAIN_TO)) end)
        heads[col.key] = b
    end
end

local function MakeNameBox()
    local back = WINDOW_MANAGER:CreateControlFromVirtual("FurysArmoryWindowName", win, "ZO_EditBackdrop")
    back:SetDimensions(300, 30)
    back:SetAnchor(TOPLEFT, win, TOPLEFT, 16, 96)
    local edit = WINDOW_MANAGER:CreateControlFromVirtual("FurysArmoryWindowNameEdit", back, "ZO_DefaultEditForBackdrop")
    T().SkinEdit(back, edit, T().VIOLET)
    edit:ClearAnchors()
    edit:SetAnchor(TOPLEFT, back, TOPLEFT, 8, 5)
    edit:SetAnchor(BOTTOMRIGHT, back, BOTTOMRIGHT, -8, -4)
    edit:SetMaxInputChars(40)
    local hint = WINDOW_MANAGER:CreateControl("FurysArmoryWindowNameHint", back, CT_LABEL)
    hint:SetFont(T().FONT_BODY)
    hint:SetColor(T().MUTED:UnpackRGBA())
    hint:SetText(GetString(SI_FURYSARMORY_NAME_FOR_SAVE_NEW_OR_RENAME))
    hint:SetAnchor(LEFT, back, LEFT, 10, 0)
    hint:SetDrawLayer(DL_CONTROLS)
    hint:SetDrawLevel(10)
    edit:SetHandler("OnTextChanged", function(self) hint:SetHidden((self:GetText() or "") ~= "") end)
    edit:SetHandler("OnEnter", function(self) self:LoseFocus() end)
    edit:SetHandler("OnEscape", function(self) self:LoseFocus() end)
    T().Tip(back, GetString(SI_FURYSARMORY_TYPE_A_NAME_THEN_PRESS_SAVE))
    back.edit = edit
    nameBox = back
end

-- Bottom row: the variation buttons. Top right, above the side panel: the armory buttons
-- (2026.12.14.09: nine buttons in one row cut "Back up armory" short).
local function MakeButtons()
    local prev, prevTop
    for _, def in ipairs(BUTTONS) do
        -- 2026.12.16.03: the drop-down arrow is the game's own picture (the book font has no ▼)
        local b = T().Button("FurysArmoryWindowBtn" .. def.key, win, def.text .. (def.arrow and T().ARROW or ""), def.fn, def.tip, def.kind)
        if def.top then
            b:SetDimensions(def.w, 30)
            if prevTop then
                b:SetAnchor(LEFT, prevTop, RIGHT, 4, 0)
            else
                b:SetAnchor(TOPLEFT, win, TOPLEFT, 530, 96)
            end
            prevTop = b
        else
            b:SetDimensions(112, 30)
            if prev then
                b:SetAnchor(LEFT, prev, RIGHT, 8, 0)
            else
                b:SetAnchor(BOTTOMLEFT, win, BOTTOMLEFT, 16, -40)
            end
            prev = b
        end
        buttons[def.key] = b
    end
end

-- 2026.12.15.52 (Albert: "can you just make the main window popup instead of a special new
-- window?"): at the bank, a storage chest or the inventory the window can't open as its own
-- scene (that would close the bank), so it shows on top of that screen instead and closes with
-- it. over = showing that way. It keeps its own place there.
local OVER_SCENES = { "bank", "houseBank", "inventory" }
local over, sideWas = false, false

local function HostScene()
    for _, name in ipairs(OVER_SCENES) do
        if SCENE_MANAGER:IsShowing(name) then return name end
    end
end

local function Place()
    local spot = A.SV()[over and "spotOver" or "spot"]
    win:ClearAnchors()
    if spot then
        win:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, spot.x, spot.y)
    elseif over then
        win:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, 30, 140)
    else
        win:SetAnchor(CENTER, GuiRoot, CENTER, 0, 0)
    end
end

function A.WindowMoved()
    if open then A.SV()[over and "spotOver" or "spot"] = { x = zo_round(win:GetLeft()), y = zo_round(win:GetTop()) } end
end

local function Shown()
    open = true
    Place()
    resize:Fit()
    A.RefreshWindow()
    if pendingText then
        sideLabel:SetText(pendingText)
        sideIsPicked = false
        A.ClearSideExtras()
        pendingText = nil
    elseif not A.SetsPageOn() then
        ShowPicked()
    end
    A.RefreshSets()
end

local function Hidden()
    open = false
    T().HideTip()
    A.HideSetWindows()
end

-- again = true: the small side window comes back if it was showing before.
function A.CloseOver(again)
    if not over then return end
    over = false
    EVENT_MANAGER:UnregisterForUpdate(A.name .. "Over")
    win:SetHidden(true)
    Hidden()
    if again and sideWas then A.SideAgain() end
end

local function OpenOver()
    over = true
    sideWas = A.BankSideShowing()
    A.HideBankSide()
    win:SetHidden(false)
    Shown()
    EVENT_MANAGER:RegisterForUpdate(A.name .. "Over", 250, function()
        if not HostScene() then A.CloseOver() end
    end)
end

-- 2026.12.21.36 (ESO Profiler: the first open took about 0.4 s): the window is built in steps, ahead
-- of time, by LibFury.Prebuild (one step at a time while you stand idle after login). Opening it
-- before that runs the steps left. `built` means every step ran.
local buildSteps = {}
buildSteps[#buildSteps + 1] = function()
    win = FurysArmoryWindow
    T().Window(win)
    T().SetTitle(win, "Fury's Armory Toolset", A.version)
    -- 2026.12.15.31 (Albert: "no start here button?"): the same title-bar Start here as every Fury addon.
    local start = T().StartButton(win, function() A.ShowWalkthrough() end,
        GetString(SI_FURYSARMORY_NEW_HERE_A_SHORT_GUIDE_BASE))
    local close = win:GetNamedChild("Close")
    T().CloseTip(close)
    -- 2026.12.15.32 (Albert: "let's get that uniformity by default"): the settings gear and the other
    -- Fury addons' icons in the title bar, like every Fury window.
    local gear = T().Gear(win, close, function() A.OpenSettings() end,
        GetString(SI_FURYSARMORY_OPENS_SETTINGS_ADDONS_FURY_S_ARMORY))
    T().TitleIcons(win, gear, start)
end
buildSteps[#buildSteps + 1] = function()
    list = win:GetNamedChild("List")
    ZO_ScrollList_AddDataType(list, ROW_TYPE, "FurysArmoryRow", ROW_H, SetupRow)
    ZO_ScrollList_AddDataType(list, GROUP_TYPE, "FurysArmoryGroup", GROUP_H, SetupGroup)
    ZO_ScrollList_EnableHighlight(list, "ZO_ThinListHighlight")

    local scroll = win:GetNamedChild("SideScroll")
    local child = scroll:GetNamedChild("ScrollChild")
    sideLabel = WINDOW_MANAGER:CreateControl("FurysArmoryWindowSideText", child, CT_LABEL)
    sideLabel:SetFont(T().FONT_SMALL)
    sideLabel:SetColor(T().TEXT:UnpackRGBA())
    sideLabel:SetAnchor(TOPLEFT, child, TOPLEFT, 0, 0)
    sideLabel:SetWidth(330)
    sideRest = WINDOW_MANAGER:CreateControl("FurysArmoryWindowSideRest", child, CT_LABEL)
    sideRest:SetFont(T().FONT_SMALL)
    sideRest:SetColor(T().TEXT:UnpackRGBA())
    sideRest:SetAnchor(TOPLEFT, sideLabel, BOTTOMLEFT, 0, 0)
    sideRest:SetWidth(330)
    scribedLink = WINDOW_MANAGER:CreateControl("FurysArmoryWindowScribedLink", child, CT_LABEL)
    scribedLink:SetFont(T().FONT_SMALL)
    scribedLink:SetColor(T().VIOLET:UnpackRGBA())
    scribedLink:SetAnchor(TOPLEFT, sideRest, BOTTOMLEFT, 0, 8)
    scribedLink:SetWidth(330)
    scribedLink:SetDrawLayer(DL_CONTROLS)   -- 2026.12.19.17: above the scroll area, so it takes the mouse
    scribedLink:SetMouseEnabled(true)
    scribedLink:SetHidden(true)
    scribedLink:SetHandler("OnMouseEnter", function(self) self:SetColor(T().TEXT:UnpackRGBA()) end)
    scribedLink:SetHandler("OnMouseExit", function(self) self:SetColor(T().VIOLET:UnpackRGBA()) end)
    scribedLink:SetHandler("OnMouseUp", function(_, button, upInside)
        if upInside and button == MOUSE_BUTTON_INDEX_LEFT then
            allScribed = not allScribed
            ShowPicked()
        end
    end)
end
buildSteps[#buildSteps + 1] = function()
    -- 2026.12.19.14: Icons or Text; 2026.12.19.17: inside the side panel's top right corner
    viewDrop = T().DropDown("FurysArmoryWindowView", win)
    viewDrop:SetHeight(30)
    viewDrop:SetAnchor(TOPRIGHT, win:GetNamedChild("Side"), TOPRIGHT, -8, 7)
    viewDrop:SetHidden(true)
    nearDrop = T().DropDown("FurysArmoryWindowNear", win)   -- 2026.12.21.06: top left, across from View
    nearDrop:SetHeight(30)
    nearDrop:SetAnchor(TOPLEFT, win:GetNamedChild("Side"), TOPLEFT, 8, 7)
    nearDrop:SetHidden(true)
    roleDrop = T().DropDown("FurysArmoryWindowRole", win)
    roleDrop:SetHeight(30)
    roleDrop:SetAnchor(BOTTOMLEFT, win:GetNamedChild("Side"), BOTTOMLEFT, 8, -7)
    roleDrop:SetHidden(true)
    keepDrop = T().DropDown("FurysArmoryWindowKeep", win)
    keepDrop:SetHeight(30)
    keepDrop:SetAnchor(LEFT, roleDrop, RIGHT, 8, 0)
    keepDrop:SetHidden(true)
    setsBtn = T().Button("FurysArmoryWindowVarSets", win, GetString(SI_FURYSARMORY_GEAR_SETS_2), function() A.ShowVarSets(picked) end,
        GetString(SI_FURYSARMORY_THIS_VARIATION_S_GEAR_SETS_SET))
    setsBtn:SetDimensions(130, 30)
    setsBtn:SetAnchor(BOTTOMLEFT, win:GetNamedChild("Side"), BOTTOMLEFT, 8, -43)
    setsBtn:SetHidden(true)
    -- 2026.12.18.20 (Albert: "add the button to the Variation screen too if they don't have sets
    -- assigned"): makes the sets you have on (tagged with your role) and gives them to the variation
    wornBtn = T().Button("FurysArmoryWindowVarWorn", win, GetString(SI_FURYSARMORY_FROM_WHAT_I_WEAR), function()
            local var = A.Var(picked)
            if not var then return end
            local list, made, found = A.SetsFromWorn()
            if #list == 0 then A.Msg(GetString(SI_FURYSARMORY_NONE_OF_THE_GEAR_YOU_HAVE)) return end
            var.sets = list
            A.Msg(zo_strformat(GetString(SI_FURYSARMORY_GEAR_SET_S_FROM_WHAT_YOU), var.name, #list, made, found))
            A.LockSaved(true)
            A.RefreshMarks()
            A.RefreshSets()
            ShowPicked()
        end,
        GetString(SI_FURYSARMORY_MAKES_A_GEAR_SET_FOR_EVERY))
    wornBtn:SetDimensions(160, 30)
    wornBtn:SetAnchor(LEFT, setsBtn, RIGHT, 8, 0)
    wornBtn:SetHidden(true)
end
buildSteps[#buildSteps + 1] = function()
    MakeHeads()
    MakeNameBox()
    search = T().SearchBox("FurysArmoryWindowSearch", win, 192, GetString(SI_LIBFURY_W_SEARCH), function() A.RefreshWindow() end,
        GetString(SI_FURYSARMORY_TYPE_PART_OF_A_VARIATION_S))
    search:SetAnchor(TOPLEFT, win, TOPLEFT, 330, 96)
end
buildSteps[#buildSteps + 1] = function()
    MakeButtons()
end
buildSteps[#buildSteps + 1] = function()
    A.BuildSetsPage(win)   -- 2026.12.15.36: the Gear sets tab
end
buildSteps[#buildSteps + 1] = function()
    T().SkinAll(win)
    -- 2026.12.20.04 (Voracity: "Option to resize full window will be welcomed, because it will be
    -- easier to read build details"): any edge or corner drags it bigger, like the small window.
    -- The lists keep their width and get taller; the side panel (build details) takes the extra
    -- width. Today's size is the smallest. The size is kept.
    ZO_ScrollList_AddCommitOnHeightChange(list)
    resize = T().Resizable(win, {
        minW = 1010, minH = 640,
        get = function() return A.SV().winSize end,
        save = function(w, h) A.SV().winSize = { w = w, h = h } end,
        moved = function() A.WindowMoved() end,
        onSize = function()
            local w = zo_floor(win:GetNamedChild("Side"):GetWidth()) - 36
            if w == sideW then return end
            sideW = w
            sideLabel:SetWidth(w)
            sideRest:SetWidth(w)
            scribedLink:SetWidth(w)
            A.SetIconsWidth(w)
            if open and sideIsPicked and not A.SetsPageOn() then ShowPicked() end
        end,
    })

    fragment = ZO_SimpleSceneFragment:New(win)
    fragment:RegisterCallback("StateChange", function(_, newState)
        if newState == SCENE_FRAGMENT_SHOWING then
            Shown()
        elseif newState == SCENE_FRAGMENT_HIDDEN then
            Hidden()
        end
    end)
    local scene = ZO_Scene:New(A.SCENE, SCENE_MANAGER)
    scene:AddFragmentGroup(FRAGMENT_GROUP.MOUSE_DRIVEN_UI_WINDOW)
    scene:AddFragment(fragment)
end
for _, step in ipairs(A.IconSteps()) do buildSteps[#buildSteps + 1] = step end
-- 2026.12.23.01 (full review B4): the window was put in the made-ahead line while the file
-- loaded, so it was built after every login even with the Armory Toolset turned off. It is
-- queued only while the addon is on (A.Listen), and only made ahead when this character opened
-- it in the last 7 days (LibFury 2026.12.23.03; an older LibFury makes it ahead every time).
local finishBuild
function A.PrebuildWindow()
    if not finishBuild then finishBuild = LibFury.Prebuild(buildSteps, "FurysArmory.window") end
end

local function Build()
    if built then return end
    A.PrebuildWindow()
    finishBuild()
    built = true
end

-- Closes the window, wherever it shows (2026.12.16.03: before the game's own pop-ups).
function A.CloseWindow()
    if not built then return end
    if over then
        A.CloseOver(true)
    elseif SCENE_MANAGER:IsShowing(A.SCENE) then
        SCENE_MANAGER:Hide(A.SCENE)
    end
end

-- 2026.12.19.24 (Albert: "the new clear windows works ... but the mouse is let go, I have to hit
-- '.' to get it back"): closes the main window for a guide or checklist that opens in its place,
-- and keeps the mouse cursor when the main window had it.
function A.CloseWindowKeepMouse()
    if not built then return end
    local had = over or SCENE_MANAGER:IsShowing(A.SCENE)
    A.CloseWindow()
    if had then
        zo_callLater(function()
            if not SCENE_MANAGER:IsInUIMode() then SCENE_MANAGER:SetInUIMode(true) end
        end, 300)
    end
end

function A.ConfirmArmoryToVariations()
    T().Confirm(GetString(SI_FURYSARMORY_FROM_ARMORY), zo_strformat(GetString(SI_FURYSARMORY_MAKE_A_VARIATION_FROM_EACH_OF), GetNumUnlockedArmoryBuilds()),
        GetString(SI_FURYSARMORY_MAKE_THEM), function() A.ArmoryToVariations() end)
end

function A.ToggleWindow()
    Build()
    if over then
        A.CloseOver(true)
    elseif SCENE_MANAGER:IsShowing(A.SCENE) then
        SCENE_MANAGER:Hide(A.SCENE)
    elseif HostScene() then
        OpenOver()
    else
        SCENE_MANAGER:Show(A.SCENE)
    end
    A.OfferSetup()   -- 2026.12.19.16: the first time only, offers Set up my bases
end
