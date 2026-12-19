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
local heads, buttons = {}, {}
local picked          -- the id of the picked variation
local pendingText     -- text for the side panel, waiting for the window to open
local sideIsPicked    -- the side panel shows the picked variation (not a backup or other text)
local live            -- what you have on, read when the list is drawn
local TidyClassSkills -- below, with Update

local COLUMNS = {
    { key = "name",  text = "Variation", x = 6,   w = 214, tip = "The variation's name. The star in front: click it to make the variation a favorite (gold, at the top of its group). The worn-gear mark: you have it on now. Shared builds sit at the top, with their variations under them." },
    { key = "class", text = "Class",     x = 224, w = 100, tip = "The class it was made on. Dimmed: another class (it still loads; class skills you can't use are left off)." },
    { key = "base",  text = "Base",      x = 328, w = 168, tip = "The curse and mundus it was saved on. The list is grouped by base: yours first, then Clean, then the rest A to Z. Dimmed: not the base you are on now. Shared builds load on the base they were made on; the load checklist can skip it." },
    { key = "saved", text = "Saved",     x = 500, w = 84,  tip = "When it was saved.", right = true },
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
    local var = data.var
    local nameLabel = row:GetNamedChild("Name")
    -- 2026.12.14.09: a game icon, not "●" (the font has no such letter: it showed as a box)
    -- 2026.12.16.02 (SB1, SB3): shared builds carry a violet Shared mark, their variations sit indented under them
    -- (indented, no line-drawing letter: the game's book font may not have one)
    nameLabel:SetText((data.kid and "      " or "")
        .. (data.same and "|t18:18:EsoUI/Art/Inventory/inventory_icon_equipped.dds|t " or "") .. var.name
        .. (data.shared and not data.kid and " |cA08CFF(Shared)|r" or "")
        .. (data.changed and " |cFFC857(changed)|r" or ""))
    local dim = not data.sameBase or data.otherClass
    local fav = var.fav == true
    nameLabel:SetColor((fav and FAV or (dim and T().MUTED or T().TEXT)):UnpackRGBA())
    local star = row:GetNamedChild("Star")
    if fav then star:SetColor(1, 1, 1, 1) else star:SetColor(T().MUTED:UnpackRGBA()) end   -- the game's star is gold already
    star:SetAlpha(fav and 1 or 0.35)
    row:GetNamedChild("Fav"):SetHidden(not fav)
    row:GetNamedChild("Class"):SetText(A.ClassName(A.VarClass(var)))
    row:GetNamedChild("Class"):SetColor((dim and T().MUTED or T().SUB):UnpackRGBA())
    row:GetNamedChild("Base"):SetText(AnyBase(var.snap) and "any base" or A.BaseText(var.snap))
    row:GetNamedChild("Base"):SetColor((dim and T().MUTED or T().SUB):UnpackRGBA())
    row:GetNamedChild("Saved"):SetText(T().Ago(var.at))
    row:GetNamedChild("Pick"):SetHidden(data.id ~= picked)
    row.data = data
end

local function SetupGroup(row, data)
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
    { id = "none", label = "None saved" },
    { id = LFG_ROLE_DPS,  label = zo_strformat("<<1>>", GetString("SI_LFGROLE", LFG_ROLE_DPS)) },
    { id = LFG_ROLE_HEAL, label = zo_strformat("<<1>>", GetString("SI_LFGROLE", LFG_ROLE_HEAL)) },
    { id = LFG_ROLE_TANK, label = zo_strformat("<<1>>", GetString("SI_LFGROLE", LFG_ROLE_TANK)) },
}

-- 2026.12.16.15 (AO1): where the picked variation's gear stays when you load another one.
-- Only with Gear storage and its put back on (nothing is put back otherwise).
local keepDrop
local setsBtn   -- 2026.12.18.18: the picked variation's gear sets
local wornBtn   -- 2026.12.18.20: From what I wear, while the variation has no sets
local KEEP_CHOICES = { { id = "bank", label = "Bank" }, { id = "bag", label = "Bag" } }

local function ShowKeep(var, show)
    local on = show and A.StorageOn() and A.Storage().putBack
    keepDrop:SetHidden(not on)
    if not on then return end
    local id = picked
    T().SetDrop(keepDrop, { prefix = "Keep in: ", choices = KEEP_CHOICES, value = A.KeepBag(id) and "bag" or "bank", min = 140,
        tip = "Where this variation's gear stays when you load another variation.\n\nBank: it goes back into your bank (now, or the next time you open it).\nBag: it stays in your bag for fast swaps.\n\nA piece another variation set to Bag also uses stays in your bag.",
        onPick = function(where)
            local v = A.Var(id)
            if not v then return end
            A.SetKeepBag(id, where == "bag")
            A.Msg(v.name .. ": gear stays in your " .. (where == "bag" and "bag" or "bank") .. " when you load another variation.")
            if picked == id then A.SidePicked() end
        end })
end

local function ShowRole(var)
    local show = var ~= nil and not A.SetsPageOn()
    roleDrop:SetHidden(not show)
    setsBtn:SetHidden(not show)
    wornBtn:SetHidden(not show or (var.sets ~= nil and #var.sets > 0))
    ShowKeep(var, show)
    local scroll = win:GetNamedChild("SideScroll")
    local side = win:GetNamedChild("Side")
    scroll:ClearAnchors()
    scroll:SetAnchor(TOPLEFT, side, TOPLEFT, 10, 8)
    scroll:SetAnchor(BOTTOMRIGHT, side, BOTTOMRIGHT, -4, show and -80 or -8)
    if not show then return end
    local id = picked
    T().SetDrop(roleDrop, { prefix = "Role: ", choices = ROLE_CHOICES, value = var.snap.role or "none", min = 160,
        tip = "The group finder role this variation sets when it loads. Pick it here without loading the variation. Save new and Update take the role you have selected.",
        onPick = function(role)
            local v = A.Var(id)
            if not v then return end
            v.snap.role = role ~= "none" and role or nil
            A.Msg(v.name .. ": role " .. A.RoleName(v.snap.role) .. ".")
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
    ShowRole(nil)
    ZO_Scroll_ResetToTop(win:GetNamedChild("SideScroll"))
end

function A.RoleOff() if built then ShowRole(nil) end end

local function ShowPicked()
    local var = A.Var(picked)
    sideIsPicked = true
    ShowRole(var)
    if var then
        -- 2026.12.14.11: picking a variation checks the base you are on
        local warn = ""
        local now = live or A.Capture()
        if not OnItsBase(var.snap, now) then
            warn = "|cFFC857Not your base now: you are on " .. A.BaseText(now) .. ". " .. A.BaseHint(var.snap) .. "|r\n\n"
        end
        -- 2026.12.15.35: with Gear storage on, each piece says where it is now
        -- 2026.12.16.02: who a shared build is for, and what it was based on
        local head = ""
        if var.snap.anyBase then
            head = "|cA08CFFShared with all characters. Made on " .. A.ClassName(A.VarClass(var)) .. (var.who and (" (" .. var.who .. ")") or "") .. ".|r\n"
            local parent = var.parent and A.Var("s" .. var.parent)
            if parent then head = head .. "Based on " .. parent.name .. ".\n" end
            head = head .. "\n"
        end
        -- 2026.12.18.18: the variation's gear sets, then everything with their pieces on top
        local sets = ""
        local all = A.Sets()
        for i, setId in ipairs(var.sets or {}) do
            local set = all[setId]
            sets = sets .. (set and zo_strformat("|c5CC2FFSet <<1>>: <<2>> (<<3>>)|r\n", i, set.name, A.KindName(set.kind))
                                or zo_strformat("|c5CC2FFSet <<1>>:|r |cFF6B86set deleted|r\n", i))
        end
        if sets ~= "" then sets = "Gear sets:\n" .. sets .. "\n" end
        local snap = A.VarSnap(var)
        sideLabel:SetText(var.name .. "\n\n" .. head .. warn .. sets .. A.Describe(snap, A.StorageOn() and A.GearWhere(snap) or nil))
    else
        sideLabel:SetText("Pick a variation on the left to see what it holds.\n\n"
            .. "To start: put on your skills, bars, attributes, gear and champion bar the way you want them, type a name in the box above the list and press Save new.\n\n"
            .. "Double-click a variation to load it. Undo puts back what you had on before the last load.")
    end
end

-- Draws the picked variation again (where its gear is may have changed), unless the side panel
-- shows something else.
function A.RefreshPicked()
    if built and open and sideIsPicked then ShowPicked() end
end

-- 2026.12.15.36: what the Gear sets page hides while it shows, and the way back
function A.PageControls()
    local out = { win:GetNamedChild("Heads"), list, nameBox, search, win:GetNamedChild("Footer"), roleDrop, keepDrop, setsBtn, wornBtn }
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
    buttons.Share:SetText(A.IsSharedId(picked) and "Unshare" or "Share")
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
        data[#data + 1] = ZO_ScrollList_CreateDataEntry(GROUP_TYPE, { text = "Shared with all characters", hint = "each on its own base; the checklist can skip it", current = false })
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
        local hint = g.current and "your base now: loads in one click" or A.BaseShort(g.snap, armory)
        data[#data + 1] = ZO_ScrollList_CreateDataEntry(GROUP_TYPE, { text = g.key, hint = hint, current = g.current })
        SortRows(g.rows)
        for _, r in ipairs(g.rows) do data[#data + 1] = ZO_ScrollList_CreateDataEntry(ROW_TYPE, r) end
    end
    ZO_ScrollList_Commit(list)
    PaintHeads()
    win:GetNamedChild("Base"):SetText("Your base now: " .. A.BaseText(live))
    local count = NonContiguousCount(Vars())
    win:GetNamedChild("Footer"):SetText(zo_strformat("<<1>> <<2>> on this character.  Click a row to see it, double-click to load it.",
        count, count == 1 and "variation" or "variations"))
    UpdateButtons()
end

------------------------------------------------------------------------------
-- Row mouse
------------------------------------------------------------------------------
function A.RowEnter(row)
    ZO_ScrollList_MouseEnter(list, row)
    local data = row.data
    if not data then return end
    local lines = { "Base: " .. (AnyBase(data.var.snap) and "any base (it goes on the base you are on)" or A.BaseText(data.var.snap)), "Saved: " .. T().DateTime(data.var.at) }
    if data.shared then lines[#lines + 1] = "Shared with all characters. Made on " .. A.ClassName(A.VarClass(data.var)) .. "." end
    if data.otherClass then lines[#lines + 1] = "Another class: it still loads; class skills you can't use are left off." end
    if data.same then lines[#lines + 1] = "You have this on now." end
    if data.changed then lines[#lines + 1] = "Loaded last, and you changed something since. Update keeps the changes." end
    if not data.sameBase then
        lines[#lines + 1] = "Saved on another base. Loading it changes everything else. " .. A.BaseHint(data.var.snap)
    end
    lines[#lines + 1] = "Double-click to load it. Right-click puts its name in the name box."
    lines[#lines + 1] = data.var.fav and "Favorite: click the star to take it off." or "Click the star in front to make it a favorite (gold, at the top of its group)."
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
    if name == "" then name = c.lastArmory or zo_strformat("Variation <<1>>", c.nextId) end
    if FindByName(name) then
        A.Msg("There is already a variation called " .. name .. ". Pick it and press Update, or type another name.")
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
    A.Msg("Saved " .. name .. " (" .. A.BaseText(c.vars[id].snap) .. ").")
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
local function ClassLine(e)
    local line = SKILLS_DATA_MANAGER:GetSkillLineDataById(e.l)
    if line and line.IsClassSkillLine and line:IsClassSkillLine() then return line end
end

local function IsPure(snap)
    for _, lineId in ipairs(snap.lines or {}) do
        local line = SKILLS_DATA_MANAGER:GetSkillLineDataById(lineId)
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
    if removed > 0 then A.Msg(zo_strformat("Took out <<1>> class <<2>> from variations that can't use them (Class Mastery goes to pure class builds only).", removed, removed == 1 and "skill" or "skills")) end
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
    if #changes == 0 then A.Msg(var.name .. " already matches what you have on.") return end
    local added = A.NewPoints(var.snap, now)
    local text = "Update " .. var.name .. " with what you have on now?\n\n" .. table.concat(changes, "\n")
    T().Confirm("Update", text, "Update", function()
        var.snap, var.at = now, os.time()
        A.Char().current = id
        A.Msg("Updated " .. var.name .. ": " .. table.concat(changes, "; ") .. ".")
        A.LockSaved(true)
        A.RefreshMarks()
        ShowPicked()
        A.RefreshWindow()
        local plan, per, varCount = PlanOthers(id, added)
        if varCount > 0 then
            local lines = {}
            for name, n in pairs(per) do lines[#lines + 1] = zo_strformat("<<1>> (<<2>> <<3>>)", name, n, n == 1 and "variation" or "variations") end
            table.sort(lines)
            -- a moment later, so the first pop-up has closed before the second opens
            zo_callLater(function() T().Confirm("Your other variations", zo_strformat("Add these to your other variations that can use them?\n\n<<1>>\n\nClass skills only go to variations with that class line on, Class Mastery only to pure class ones. Their bars, morphs and everything else stay as they are.",
                table.concat(lines, "\n")), "Add them", function()
                local done = AddToOthers(plan)
                A.Msg(zo_strformat("Added to <<1>> other <<2>>.", done, done == 1 and "variation" or "variations"))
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
        A.Msg("Type the new name in the box above the list first (right-click a row to start from its name).")
        nameBox.edit:TakeFocus()
        return
    end
    local other = FindByName(name)
    if other and other ~= picked then A.Msg("There is already a variation called " .. name .. ".") return end
    A.Msg("Renamed " .. var.name .. " to " .. name .. ".")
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
    T().Confirm("Delete", "Delete " .. var.name .. "? This can't be undone.", "Delete", function()
        Vars()[picked] = nil
        if A.Char().current == picked then A.Char().current = nil end
        A.Msg("Deleted " .. var.name .. ".")
        picked = nil
        ShowPicked()
        A.RefreshWindow()
    end, nil, "danger")
end

local BUTTONS = {
    { key = "Load", text = "Load", kind = "main", fn = function() if picked then A.TryLoad(picked) end end,
      tip = "Puts the picked variation on: skills and morphs, both bars, attributes, champion bar and gear from your bag. Uses the game's free respec when skills differ. Your curse and mundus stay as they are." },
    { key = "SaveNew", text = "Save new", fn = SaveNew,
      tip = "Saves what you have on now as a new variation, under the name in the box. With the box empty it takes the name of the armory build you loaded last." },
    { key = "SaveOver", text = "Update", fn = SaveOver,
      tip = "Keeps the changes you made to the picked variation (new skill points, a rank, attributes, champion bar, a piece of gear). Shows what changed first. New skills and passive ranks can go to your other variations too." },
    { key = "Share", text = "Share", fn = function()
        if picked and A.IsSharedId(picked) then
            A.UnshareVar(picked, function(id) picked = id ShowPicked() A.RefreshWindow() end)
        elseif picked then
            A.ShareVar(picked, function(id) picked = id ShowPicked() A.RefreshWindow() end)
        end
    end,
      tip = function()
          if picked and A.IsSharedId(picked) then
              return "Moves the picked shared build into the list of the character you are on. Your other characters stop seeing it. Variations saved under it stay shared. Asks first."
          end
          return "Moves the picked variation to \"Shared with all characters\": every character on every account on this PC can load it, on the base it was made on (the load checklist can skip that). Its gear is found by description, so each character uses its own copies. Asks first."
      end },
    { key = "Rename", text = "Rename", fn = Rename,
      tip = "Gives the picked variation the name in the box. Right-click a row to put its name in the box." },
    { key = "Delete", text = "Delete", kind = "danger", fn = Delete,
      tip = "Deletes the picked variation." },
    { key = "Bases", text = "Bases", fn = function() A.ShowBases() end,
      tip = "Which bases (curse and mundus) your variations need, which your armory already has, which to add, and the champion stars each still needs, in a window you can copy from. Clean needs no slot." },
    { key = "Undo", text = "Undo", fn = function() A.Undo() end,
      tip = "Puts back what you had on before the last load." },
    { key = "Backup", text = "Back up armory", top = true, w = 132, fn = function() A.BackupArmory() end,
      tip = "Saves a written copy of every armory build (name, curse, mundus, bars, champion bar, attributes, points, outfit, gear) and shows it on the right. Your first copy is always kept: /farmory first." },
    { key = "FromArmory", text = "From armory", top = true, w = 108, fn = function() A.ConfirmArmoryToVariations() end,
      tip = "Makes one variation from each armory build: both bars with morphs, attributes, champion bar, gear and base. The armory doesn't tell which passives a build bought, so those stay as you have them when you load one. For a full copy, load the slot at the armory and press Save new." },
    { key = "Copy", text = "Copy backup", top = true, w = 108, fn = function() A.ShowCopy("latest") end,
      tip = "Shows your latest armory backup in a window you can copy from (Select all, then Ctrl+C). It pastes into a spreadsheet. /farmory copyfirst shows your first copy." },
    -- 2026.12.16.01 (EH1): ESO-Hub import and export
    { key = "Hub", text = "ESO-Hub", arrow = true, top = true, w = 108, fn = function(self) A.HubMenu(buttons.Hub, A.Var(picked) or A.Var(A.Char().current)) end,
      tip = "Import a build from ESO-Hub as a new variation, or send the picked variation (or, with none picked, the one you have on) to ESO-Hub: open it in ESO-Hub's build editor, or copy its build string." },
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
        b:SetHandler("OnMouseEnter", function(self) T().ShowTip(self, col.tip .. " Click to sort; click again to turn the order around.") end)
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
    hint:SetText("Name for Save new or Rename")
    hint:SetAnchor(LEFT, back, LEFT, 10, 0)
    hint:SetDrawLayer(DL_CONTROLS)
    hint:SetDrawLevel(10)
    edit:SetHandler("OnTextChanged", function(self) hint:SetHidden((self:GetText() or "") ~= "") end)
    edit:SetHandler("OnEnter", function(self) self:LoseFocus() end)
    edit:SetHandler("OnEscape", function(self) self:LoseFocus() end)
    T().Tip(back, "Type a name, then press Save new (or Rename for the picked variation).")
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
    A.RefreshWindow()
    if pendingText then
        sideLabel:SetText(pendingText)
        sideIsPicked = false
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

local function Build()
    if built then return end
    built = true
    win = FurysArmoryWindow
    T().Window(win)
    T().SetTitle(win, "Fury's Armory Toolset", A.version)
    -- 2026.12.15.31 (Albert: "no start here button?"): the same title-bar Start here as every Fury addon.
    local start = T().StartButton(win, function() A.ShowWalkthrough() end,
        "New here? A short guide: base and variations, the simple path for your armory slots, your first variations and switching.\n(also /farmory start)")
    local close = win:GetNamedChild("Close")
    T().CloseTip(close)
    -- 2026.12.15.32 (Albert: "let's get that uniformity by default"): the settings gear and the other
    -- Fury addons' icons in the title bar, like every Fury window.
    local gear = T().Gear(win, close, function() A.OpenSettings() end,
        "Opens Settings > Addons > Fury's Armory Toolset.")
    T().TitleIcons(win, gear, start)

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
    roleDrop = T().DropDown("FurysArmoryWindowRole", win)
    roleDrop:SetHeight(30)
    roleDrop:SetAnchor(BOTTOMLEFT, win:GetNamedChild("Side"), BOTTOMLEFT, 8, -7)
    roleDrop:SetHidden(true)
    keepDrop = T().DropDown("FurysArmoryWindowKeep", win)
    keepDrop:SetHeight(30)
    keepDrop:SetAnchor(LEFT, roleDrop, RIGHT, 8, 0)
    keepDrop:SetHidden(true)
    setsBtn = T().Button("FurysArmoryWindowVarSets", win, "Gear sets", function() A.ShowVarSets(picked) end,
        "This variation's gear sets: Set 1, Set 2 and so on, from the one list all your characters share. Their pieces go on over the gear the variation saved. Add a set, make a new one, or make them from what you wear.")
    setsBtn:SetDimensions(130, 30)
    setsBtn:SetAnchor(BOTTOMLEFT, win:GetNamedChild("Side"), BOTTOMLEFT, 8, -43)
    setsBtn:SetHidden(true)
    -- 2026.12.18.20 (Albert: "add the button to the Variation screen too if they don't have sets
    -- assigned"): makes the sets you have on (tagged with your role) and gives them to the variation
    wornBtn = T().Button("FurysArmoryWindowVarWorn", win, "From what I wear", function()
            local var = A.Var(picked)
            if not var then return end
            local list, made, found = A.SetsFromWorn()
            if #list == 0 then A.Msg("None of the gear you have on belongs to a set.") return end
            var.sets = list
            A.Msg(zo_strformat("<<1>>: <<2>> gear set(s) from what you wear (<<3>> made new, <<4>> already saved).", var.name, #list, made, found))
            A.LockSaved(true)
            A.RefreshMarks()
            A.RefreshSets()
            ShowPicked()
        end,
        "Makes a gear set for every set you have on (skipping the ones already saved), tags new ones with the role you have picked now, and gives them to this variation as Set 1, Set 2 and so on. Shown while the variation has no gear sets.")
    wornBtn:SetDimensions(160, 30)
    wornBtn:SetAnchor(LEFT, setsBtn, RIGHT, 8, 0)
    wornBtn:SetHidden(true)

    MakeHeads()
    MakeNameBox()
    search = T().SearchBox("FurysArmoryWindowSearch", win, 192, "Search", function() A.RefreshWindow() end,
        "Type part of a variation's name or base to show only those.")
    search:SetAnchor(TOPLEFT, win, TOPLEFT, 330, 96)
    MakeButtons()
    A.BuildSetsPage(win)   -- 2026.12.15.36: the Gear sets tab
    T().SkinAll(win)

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

-- Closes the window, wherever it shows (2026.12.16.03: before the game's own pop-ups).
function A.CloseWindow()
    if not built then return end
    if over then
        A.CloseOver(true)
    elseif SCENE_MANAGER:IsShowing(A.SCENE) then
        SCENE_MANAGER:Hide(A.SCENE)
    end
end

function A.ConfirmArmoryToVariations()
    T().Confirm("From armory", zo_strformat("Make a variation from each of your <<1>> armory builds? Ones made before from the same build are updated; nothing else changes.", GetNumUnlockedArmoryBuilds()),
        "Make them", function() A.ArmoryToVariations() end)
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
end
