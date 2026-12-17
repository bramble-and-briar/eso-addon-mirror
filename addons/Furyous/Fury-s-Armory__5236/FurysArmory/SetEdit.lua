-- Fury's Armory: the gear set editor and the Set locations window (2026.12.15.36).
--   Editor: a name, a set location, the DPS / Heal / Tank tags and one piece per slot of that
--   location. Each slot's button opens a list of the pieces you own that fit it.
--   Auto-fill (Albert: "if I pick Turning tide chest, auto fill the other slots with the other
--   turning tide pieces then let me change them if I want"): picking a piece fills the slots you
--   have not picked yourself with pieces of the same set you own. Only a suggestion: every slot
--   stays yours to change, and nothing is checked or refused here.
--   Set locations: which slots belong to which location. The same on all your characters.
local A = FurysArmory

local ROW_H, ROWS_Y, MAX_MENU = 32, 196, 30
local win, built
local nameBox, nameHint, locDrop, filterBox, note, backButton
local tagButtons, rows = {}, {}
local st     -- what is being edited: { id, loc, tags, slots, pick = { [slot] = { u, link, how, where } }, none = { [slot] = true } }
local pool   -- the pieces you own, read when the editor opens

local TAGS = { { key = "dps", text = "DPS" }, { key = "heal", text = "Heal" }, { key = "tank", text = "Tank" } }

local function T() return A.Theme end

local function IsTwoHanded(pick)
    return pick ~= nil and A.PieceInfo(pick.link).et == EQUIP_TYPE_TWO_HAND
end

-- An off-hand slot whose main hand holds a two-handed weapon.
local function Blocked(e)
    local main = A.MAIN_OF[e]
    return main ~= nil and IsTwoHanded(st.pick[main])
end

-- 2026.12.15.38 (Albert: "I want to be able to change it too, some sets I use only use the back
-- bar like powerful assault, most use both front and back"): a set with weapons says which bars
-- it goes on: the front bar, the back bar or both. st.base = the location's own slots,
-- st.bars = the choice, st.slots = what the editor shows.
local FRONT_SLOTS = { [EQUIP_SLOT_MAIN_HAND] = true, [EQUIP_SLOT_OFF_HAND] = true }
local BACK_SLOTS = { [EQUIP_SLOT_BACKUP_MAIN] = true, [EQUIP_SLOT_BACKUP_OFF] = true }
local BAR_CHOICES = {
    { id = "both",  label = "Both bars" },
    { id = "back",  label = "Back bar" },
    { id = "front", label = "Front bar" },
}

local function Has(slots, e)
    for _, slot in ipairs(slots) do
        if slot == e then return true end
    end
    return false
end

-- The choice is there for a set with a weapon slot.
local function CanBars()
    return Has(st.base, EQUIP_SLOT_MAIN_HAND) or Has(st.base, EQUIP_SLOT_BACKUP_MAIN)
end

-- The bars a list of slots holds weapons for: "front", "back" or "both" (nil: no weapons).
-- A location with only the front bar starts on both bars, since most sets go on both.
local function BarsOf(slots, fresh)
    local front, back = Has(slots, EQUIP_SLOT_MAIN_HAND), Has(slots, EQUIP_SLOT_BACKUP_MAIN)
    if front and (back or fresh) then return "both" end
    if front then return "front" end
    if back then return "back" end
end

local function ApplyBars()
    local weapons = CanBars()
    local show = {}
    for _, e in ipairs(A.SET_SLOTS) do
        local keep
        if FRONT_SLOTS[e] then
            keep = weapons and st.bars ~= "back"
        elseif BACK_SLOTS[e] then
            keep = weapons and st.bars ~= "front"
        else
            keep = Has(st.base, e)
        end
        if keep then show[#show + 1] = e else st.pick[e], st.none[e] = nil, nil end
    end
    st.slots = show
end

------------------------------------------------------------------------------
-- Drawing
------------------------------------------------------------------------------
-- A name for the set: the game set most of the pieces belong to. Body sets get just that name;
-- any other location is added ("Pearlescent Ward jewelry"), since one game set often makes
-- several gear sets. A name already taken gets a number.
local function SuggestName(gear)
    local count, best, bestCount = {}, nil, 0
    for _, g in ipairs(gear) do
        local set = A.PieceInfo(g.link).set
        if set then
            count[set] = (count[set] or 0) + 1
            if count[set] > bestCount then best, bestCount = set, count[set] end
        end
    end
    if not best then best = A.PieceInfo(gear[1].link).name end
    local name = (st.loc == "body" or st.loc == "mythic") and best or (best .. " " .. zo_strlower(A.LocName(st.loc)))
    local taken = {}
    for id, other in pairs(A.Sets()) do
        if id ~= st.id then taken[zo_strlower(other.name)] = true end
    end
    local try, n = name, 1
    while taken[zo_strlower(try)] do
        n = n + 1
        try = name .. " " .. n
    end
    return try
end

-- 2026.12.15.49 (Albert: "auto fill in the name of the set with the set picked ... let the user
-- change it still"): a new set's name fills in from its pieces and follows them while you pick.
-- Once you type a name of your own it is left alone. st.auto = the name that was filled in.
local function AutoName()
    if st.id then return end
    local now = nameBox.edit:GetText()
    if now ~= "" and now ~= st.auto then return end
    local gear = {}
    for _, e in ipairs(st.slots) do
        if st.pick[e] then gear[#gear + 1] = st.pick[e] end
    end
    local name = #gear > 0 and SuggestName(gear) or ""
    if name ~= now then nameBox.edit:SetText(name) end
    st.auto = name ~= "" and name or nil
end

local function Draw()
    backButton:SetHidden(not CanBars())
    T().SetDrop(backButton, { prefix = "Weapons: ", choices = BAR_CHOICES, value = st.bars or "both", min = 190,
        tip = "The bars this set's weapons go on. Both bars: the same set on the front and the back bar. Back bar: only there, for a set you keep on your back bar. Front bar: only there.",
        onPick = function(bars) A.SetEditBars(bars) end })
    T().SetDrop(locDrop, { choices = A.SET_LOCS, value = st.loc, min = 150,
        tip = "The set location this set is for. It decides which slots the set has (see Set locations on the Gear sets page). Find a piece picks it for you; change it here any time.",
        onPick = function(loc) A.SetEditLoc(loc) end })
    for _, tag in ipairs(TAGS) do
        tagButtons[tag.key]:SetText(T().Pick(tag.text, st.tags[tag.key] == true))
    end
    for i, row in ipairs(rows) do
        local e = st.slots[i]
        row.label:SetHidden(e == nil)
        row.button:SetHidden(e == nil)
        row.status:SetHidden(e == nil)
        row.e = e
        if e then
            row.label:SetText(A.SlotName(e))
            local pick = st.pick[e]
            if Blocked(e) then
                row.button:SetText("|c8A86B0(the other hand holds it)|r")
                row.status:SetText("|c8A86B0Two-handed|r")
            elseif pick then
                row.button:SetText(A.PieceText(pick.link))
                row.status:SetText(pick.how == "filled" and "|c5CC2FFFilled in|r" or "|c5EE6A0You picked|r")
            else
                row.button:SetText("|c8A86B0Pick a piece|r")
                row.status:SetText(st.none[e] and "|cFFC857None owned|r" or "")
            end
        end
    end
    local count = #st.slots
    if count == 0 and st.loc == "mythic" then
        note:SetText("|cFFC857You own no mythic item, so there is nothing to pick for a Mythic set.|r")
    elseif count == 0 then
        note:SetText("|cFFC857No slot is marked " .. A.LocName(st.loc) .. " yet. On the Gear sets page press Set locations and give it a slot, then come back.|r")
    else
        note:SetText("Pick one piece and the other slots fill in with pieces of the same set you own. Change any of them as you like. \"None owned\": you own no piece of that set for the slot.")
    end
    note:ClearAnchors()
    note:SetAnchor(TOPLEFT, win, TOPLEFT, 18, ROWS_Y + count * ROW_H + 8)
    win:SetHeight(ROWS_Y + count * ROW_H + 8 + 44 + 60)
    AutoName()
end

------------------------------------------------------------------------------
-- Picking
------------------------------------------------------------------------------
-- Fills the slots you did not pick yourself with pieces of this set.
local function AutoFill(set, from)
    local used = {}
    for _, pick in pairs(st.pick) do
        if pick.how == "picked" then used[pick.u] = true end
    end
    for _, e in ipairs(st.slots) do
        local pick = st.pick[e]
        if e ~= from and not (pick and pick.how == "picked") then
            st.pick[e], st.none[e] = nil, nil
            if not Blocked(e) then
                local it = A.SetPieceFor(pool, set, e, used)
                if it then
                    st.pick[e] = { u = it.u, link = it.link, how = "filled", where = it.where }
                    used[it.u] = true
                else
                    st.none[e] = true
                end
            end
        end
    end
end

local function Pick(e, it)
    st.none[e] = nil
    if not it then
        st.pick[e] = nil
        Draw()
        return
    end
    st.pick[e] = { u = it.u, link = it.link, how = "picked", where = it.where }
    local info = A.PieceInfo(it.link)
    -- a two-handed weapon takes both hands
    local off = A.OFF_OF[e]
    if off and info.et == EQUIP_TYPE_TWO_HAND then st.pick[off], st.none[off] = nil, nil end
    if info.set and not info.mythic then AutoFill(info.set, e) end
    Draw()
end

local function ShowPieces(row)
    local e = row.e
    if not e then return end
    T().HideTip()
    ClearMenu()
    if Blocked(e) then
        AddMenuItem("A two-handed weapon is in the main hand", function() end)
        ShowMenu(row.button)
        return
    end
    local filter = filterBox:GetSearch()
    -- a copy picked for another slot of this set can't go here too
    local used = {}
    for slot, pick in pairs(st.pick) do
        if slot ~= e then used[pick.u] = true end
    end
    local list = A.PieceChoices(pool, e, filter, used)
    AddMenuItem("(empty)", function() Pick(e, nil) end)
    for i = 1, zo_min(#list, MAX_MENU) do
        local it = list[i]
        AddMenuItem(A.PieceText(it.link) .. "  (" .. it.where .. ")", function() Pick(e, it) end)
    end
    if #list > MAX_MENU then
        AddMenuItem(zo_strformat("<<1>> more. Type part of the name in Find a piece.", #list - MAX_MENU), function() filterBox.edit:TakeFocus() end)
    elseif #list == 0 then
        AddMenuItem(filter ~= "" and "Nothing you own fits here with that in its name" or "Nothing you own fits here", function() end)
        -- the pieces with that name sit in another set location: say so, one click switches
        if filter ~= "" then
            for _, o in ipairs(A.PiecesElsewhere(pool, filter, st.loc)) do
                AddMenuItem(zo_strformat("<<1>> with that name <<2>>. Click to switch this set to <<3>>.",
                    o.n == 1 and "1 piece" or (o.n .. " pieces"), o.n == 1 and "is " .. A.LocName(o.loc) or "are " .. A.LocName(o.loc), A.LocName(o.loc)),
                    function() A.SetEditLoc(o.loc) end)
            end
        end
    end
    ShowMenu(row.button)
end

function A.SetEditLoc(loc)
    if not st or st.loc == loc then return end
    st.loc = loc
    st.base = A.BaseSlots(loc, pool)
    st.bars = BarsOf(st.base, true)
    ApplyBars()
    local keep = {}
    for _, e in ipairs(st.slots) do keep[e] = true end
    for e in pairs(st.pick) do
        if not keep[e] then st.pick[e] = nil end
    end
    st.none = {}
    Draw()
end

-- 2026.12.15.54 (Albert: "it should pick the slot based on the name I search for"): Find a piece
-- picks the set location. While no piece is picked yet and nothing with that name fits the
-- location shown, the editor moves to the location most of the matching pieces belong to (a
-- mythic: Mythic). With a piece picked, the location stays; the slot lists offer the switch.
function A.SetEditFound()
    if not st then return end
    local filter = filterBox:GetSearch()
    if not filter or filter == "" or next(st.pick) then return end
    local best
    for _, o in ipairs(A.PiecesElsewhere(pool, filter)) do
        if o.loc == st.loc then return end
        -- the back bar only when nothing else takes the piece
        local n = o.loc == "back" and o.n - 0.5 or o.n
        if not best or n > best.n then best = { loc = o.loc, n = n } end
    end
    if best then A.SetEditLoc(best.loc) end
end

-- The bars were picked: the weapon slots of a bar that joins the set fill in with weapons of the
-- same set as the ones it had (other copies, since each copy is worn once).
function A.SetEditBars(bars)
    if not st or st.bars == bars then return end
    local set
    for e, pick in pairs(st.pick) do
        if FRONT_SLOTS[e] or BACK_SLOTS[e] then set = set or A.PieceInfo(pick.link).set end
    end
    st.bars = bars
    ApplyBars()
    if set then
        local used = {}
        for _, pick in pairs(st.pick) do used[pick.u] = true end
        for _, e in ipairs(st.slots) do
            if (FRONT_SLOTS[e] or BACK_SLOTS[e]) and not st.pick[e] and not Blocked(e) then
                local it = A.SetPieceFor(pool, set, e, used)
                if it then
                    st.pick[e] = { u = it.u, link = it.link, how = "filled", where = it.where }
                    used[it.u] = true
                else
                    st.none[e] = true
                end
            end
        end
    end
    Draw()
end

local function FillFromWorn()
    for _, e in ipairs(st.slots) do
        local link = GetItemLink(BAG_WORN, e)
        st.none[e] = nil
        if link ~= "" then
            st.pick[e] = { u = Id64ToString(GetItemUniqueId(BAG_WORN, e)), link = link, how = "picked", where = "Worn" }
        else
            st.pick[e] = nil
        end
    end
    Draw()
end

------------------------------------------------------------------------------
-- Saving
------------------------------------------------------------------------------
local function Save()
    local gear = {}
    for _, e in ipairs(st.slots) do
        local pick = st.pick[e]
        if pick and not Blocked(e) then gear[#gear + 1] = { e = e, u = pick.u, link = pick.link } end
    end
    if #gear == 0 then A.Msg("Pick at least one piece first.") return end
    local name = zo_strtrim(nameBox.edit:GetText())
    if name == "" then name = SuggestName(gear) end
    local sets, c = A.Sets(), A.Char()
    local low = zo_strlower(name)
    for id, other in pairs(sets) do
        if id ~= st.id and zo_strlower(other.name) == low then
            A.Msg("There is already a gear set called " .. name .. ". Type another name.")
            nameBox.edit:TakeFocus()
            return
        end
    end
    local id = st.id
    if not id then
        id = c.nextSetId
        c.nextSetId = id + 1
    end
    local slots = {}
    for i, e in ipairs(st.slots) do slots[i] = e end
    sets[id] = { id = id, name = name, loc = st.loc, slots = slots, gear = gear, at = os.time(),
                 bars = CanBars() and st.bars or nil,
                 tags = { dps = st.tags.dps == true, heal = st.tags.heal == true, tank = st.tags.tank == true } }
    A.Msg("Saved the gear set " .. name .. " (" .. A.LocName(st.loc) .. ").")
    A.HideSetEdit()
    A.SetSaved(id)
end

------------------------------------------------------------------------------
-- Building the editor
------------------------------------------------------------------------------
local function Caption(name, text, y)
    local label = WINDOW_MANAGER:CreateControl(name, win, CT_LABEL)
    label:SetFont(T().FONT_BODY)
    label:SetColor(T().SUB:UnpackRGBA())
    label:SetText(text)
    label:SetAnchor(TOPLEFT, win, TOPLEFT, 18, y)
    return label
end

local function MakeNameBox()
    local back = WINDOW_MANAGER:CreateControlFromVirtual("FurysArmorySetEditName", win, "ZO_EditBackdrop")
    back:SetDimensions(360, 30)
    back:SetAnchor(TOPLEFT, win, TOPLEFT, 150, 54)
    local edit = WINDOW_MANAGER:CreateControlFromVirtual("FurysArmorySetEditNameEdit", back, "ZO_DefaultEditForBackdrop")
    T().SkinEdit(back, edit, T().VIOLET)
    edit:ClearAnchors()
    edit:SetAnchor(TOPLEFT, back, TOPLEFT, 8, 5)
    edit:SetAnchor(BOTTOMRIGHT, back, BOTTOMRIGHT, -8, -4)
    edit:SetMaxInputChars(50)
    nameHint = WINDOW_MANAGER:CreateControl("FurysArmorySetEditNameHint", back, CT_LABEL)
    nameHint:SetFont(T().FONT_BODY)
    nameHint:SetColor(T().MUTED:UnpackRGBA())
    nameHint:SetText("Fills in when you pick a piece")
    nameHint:SetAnchor(LEFT, back, LEFT, 10, 0)
    nameHint:SetDrawLayer(DL_CONTROLS)
    nameHint:SetDrawLevel(10)
    edit:SetHandler("OnTextChanged", function(self) nameHint:SetHidden(self:GetText() ~= "") end)
    edit:SetHandler("OnEnter", function(self) self:LoseFocus() end)
    edit:SetHandler("OnEscape", function(self) self:LoseFocus() end)
    T().Tip(back, "The set's name, for example \"Pearlescent Ward body\". Left empty, it is named after the set most of its pieces belong to.")
    back.edit = edit
    nameBox = back
end

local function MakeRow(i)
    local y = ROWS_Y + (i - 1) * ROW_H
    local row = {}
    row.label = Caption("FurysArmorySetEditSlot" .. i, "", y + 4)
    row.label:SetColor(T().TEXT:UnpackRGBA())
    row.button = T().Button("FurysArmorySetEditPiece" .. i, win, "", function() ShowPieces(row) end, function()
        local pick = row.e and st and st.pick[row.e]
        if pick then return A.PieceText(pick.link) .. "\nWhere it is: " .. (pick.where or "?") .. "\nClick to pick another piece." end
        return "Click to pick a piece for this slot from what you own."
    end)
    row.button:SetDimensions(420, 28)
    row.button:SetAnchor(TOPLEFT, win, TOPLEFT, 200, y)
    row.status = WINDOW_MANAGER:CreateControl("FurysArmorySetEditStatus" .. i, win, CT_LABEL)
    row.status:SetFont(T().FONT_SMALL)
    row.status:SetAnchor(LEFT, row.button, RIGHT, 10, 0)
    rows[i] = row
end

local function Build()
    if built then return end
    built = true
    win = FurysArmorySetEdit
    T().Window(win)
    T().CloseTip(win:GetNamedChild("Close"))
    Caption("FurysArmorySetEditCapName", "Name", 58)
    MakeNameBox()
    Caption("FurysArmorySetEditCapLoc", "Set location", 92)
    locDrop = T().DropDown("FurysArmorySetEditLoc", win)
    locDrop:SetAnchor(TOPLEFT, win, TOPLEFT, 150, 89)
    backButton = T().DropDown("FurysArmorySetEditBars", win)
    backButton:SetAnchor(LEFT, locDrop, RIGHT, 10, 0)
    Caption("FurysArmorySetEditCapTags", "Tags", 126)
    local prev
    for _, tag in ipairs(TAGS) do
        local b = T().Button("FurysArmorySetEditTag" .. tag.key, win, tag.text, function()
            st.tags[tag.key] = not st.tags[tag.key]
            Draw()
        end, "Lists the set under " .. tag.text .. " on the Gear sets page. Only a tag to keep the list in order: tick any, several or none.")
        b:SetDimensions(100, 28)
        if prev then b:SetAnchor(LEFT, prev, RIGHT, 6, 0) else b:SetAnchor(TOPLEFT, win, TOPLEFT, 150, 123) end
        prev = b
        tagButtons[tag.key] = b
    end
    Caption("FurysArmorySetEditCapFind", "Find a piece", 160)
    filterBox = T().SearchBox("FurysArmorySetEditFind", win, 360, "Part of a piece or set name", function() A.SetEditFound() end,
        "Type part of a piece's or a set's name. The set location follows what you find (until you pick a piece), and the slot buttons list only the pieces with that name.")
    filterBox:SetAnchor(TOPLEFT, win, TOPLEFT, 150, 156)
    for i = 1, #A.SET_SLOTS do MakeRow(i) end
    note = WINDOW_MANAGER:CreateControl("FurysArmorySetEditNote", win, CT_LABEL)
    note:SetFont(T().FONT_SMALL)
    note:SetColor(T().MUTED:UnpackRGBA())
    note:SetWidth(724)

    local worn = T().Button("FurysArmorySetEditWorn", win, "Fill from what I wear", FillFromWorn,
        "Puts the piece you wear now into every slot of this set.")
    worn:SetDimensions(200, 30)
    worn:SetAnchor(BOTTOMLEFT, win, BOTTOMLEFT, 16, -14)
    local cancel = T().Button("FurysArmorySetEditCancel", win, "Cancel", function() A.HideSetEdit() end, "Closes without saving.")
    cancel:SetDimensions(110, 30)
    cancel:SetAnchor(BOTTOMRIGHT, win, BOTTOMRIGHT, -16, -14)
    local save = T().Button("FurysArmorySetEditSave", win, "Save", Save, "Saves the set. Nothing is put on: press Wear on the Gear sets page for that.", "main")
    save:SetDimensions(110, 30)
    save:SetAnchor(RIGHT, cancel, LEFT, -8, 0)
    T().SkinAll(win)
end

-- id = the set to change, or nil for a new one.
function A.ShowSetEdit(id)
    Build()
    A.HideLocations()
    A.HideGroupEdit()
    local set = id and A.Sets()[id]
    pool = A.SetPool()
    if set then
        st = { id = id, loc = set.loc, tags = { dps = set.tags.dps, heal = set.tags.heal, tank = set.tags.tank }, base = {}, pick = {}, none = {} }
        for i, e in ipairs(set.slots or {}) do st.base[i] = e end
        st.bars = set.bars or BarsOf(st.base, false)
        for _, g in ipairs(set.gear or {}) do
            st.pick[g.e] = { u = g.u, link = g.link, how = "picked", where = "saved in this set" }
        end
        nameBox.edit:SetText(set.name)
        win:GetNamedChild("Title"):SetText("Edit gear set")
    else
        st = { loc = "body", tags = {}, base = A.BaseSlots("body", pool), pick = {}, none = {} }
        st.bars = BarsOf(st.base, true)
        nameBox.edit:SetText("")
        win:GetNamedChild("Title"):SetText("New gear set")
    end
    ApplyBars()
    nameHint:SetHidden(nameBox.edit:GetText() ~= "")
    filterBox.edit:SetText("")
    Draw()
    win:SetHidden(false)
end

function A.HideSetEdit()
    if built then win:SetHidden(true) end
    ClearMenu()
end

------------------------------------------------------------------------------
-- Set locations
------------------------------------------------------------------------------
local locWin, locBuilt
local locRows = {}

local function DrawLocations()
    for _, row in ipairs(locRows) do
        T().SetDrop(row.drop, { choices = A.SET_LOCS, value = A.SlotLoc(row.def.slots[1]), min = 170,
            tip = "The set location " .. row.def.name .. " belongs to. Mythic and One off: the slot holds a single piece that is no part of your sets (a One off slot is left out of the set check).",
            onPick = function(loc)
                for _, e in ipairs(row.def.slots) do A.SetSlotLoc(e, loc) end
                DrawLocations()
                A.RefreshSets()
            end })
    end
end

local function BuildLocations()
    if locBuilt then return end
    locBuilt = true
    locWin = FurysArmoryLocations
    T().Window(locWin)
    T().CloseTip(locWin:GetNamedChild("Close"))
    local intro = WINDOW_MANAGER:CreateControl("FurysArmoryLocationsIntro", locWin, CT_LABEL)
    intro:SetFont(T().FONT_SMALL)
    intro:SetColor(T().MUTED:UnpackRGBA())
    intro:SetWidth(384)
    intro:SetAnchor(TOPLEFT, locWin, TOPLEFT, 18, 54)
    intro:SetText("Each slot belongs to one set location. A new gear set gets the slots of its location; sets you already saved keep theirs. The same on all your characters.")
    for i, def in ipairs(A.LOC_ROWS) do
        local y = 120 + (i - 1) * 30
        local label = WINDOW_MANAGER:CreateControl("FurysArmoryLocationsSlot" .. i, locWin, CT_LABEL)
        label:SetFont(T().FONT_BODY)
        label:SetColor(T().TEXT:UnpackRGBA())
        label:SetText(def.name)
        label:SetAnchor(TOPLEFT, locWin, TOPLEFT, 18, y + 3)
        local drop = T().DropDown("FurysArmoryLocationsDrop" .. i, locWin)
        drop:SetAnchor(TOPLEFT, locWin, TOPLEFT, 210, y)
        locRows[i] = { def = def, drop = drop }
    end
    local reset = T().Button("FurysArmoryLocationsReset", locWin, "Reset", function()
        A.ResetSlotLocs()
        DrawLocations()
        A.RefreshSets()
    end, "Back to how it started: Body = chest, hands, waist, legs and feet. Jewelry = neck, both rings and the front bar weapons. Monster = head and shoulders. Back bar = the back bar weapons.")
    reset:SetDimensions(110, 30)
    reset:SetAnchor(BOTTOMLEFT, locWin, BOTTOMLEFT, 16, -14)
    local close = T().Button("FurysArmoryLocationsDone", locWin, "Close", function() A.HideLocations() end, "Closes this window. Changes are kept as you make them.")
    close:SetDimensions(110, 30)
    close:SetAnchor(BOTTOMRIGHT, locWin, BOTTOMRIGHT, -16, -14)
    locWin:SetHeight(120 + #A.LOC_ROWS * 30 + 64)
    T().SkinAll(locWin)
end

function A.ShowLocations()
    BuildLocations()
    A.HideSetEdit()
    A.HideGroupEdit()
    DrawLocations()
    locWin:SetHidden(false)
end

function A.HideLocations()
    if locBuilt then locWin:SetHidden(true) end
    ClearMenu()
end
