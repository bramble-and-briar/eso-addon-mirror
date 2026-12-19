-- Fury's Armory Toolset: the gear set editor (2026.12.15.36, made over 2026.12.18.18).
--   Step 1, the slots: Armor, Jewelry and Monster tick their slots for you; Custom starts with
--   none. Tick or untick any of the 14 slots (Albert: "some set bonuses go up to 14").
--   Step 2, the pieces: each ticked slot's button opens a list of the pieces you own that fit it.
--   Auto-fill (Albert: "if I pick Turning tide chest, auto fill the other slots with the other
--   turning tide pieces then let me change them if I want"): picking a piece fills the ticked
--   slots you have not picked yourself with pieces of the same set you own.
--   A set holds one mythic at most (the game allows one).
--   Sets are one list for all your characters: a set made here shows on every character.
local A = FurysArmory

local ROW_H, ROWS_Y, MAX_MENU = 32, 196, 30
local win, built
local nameBox, nameHint, kindLabel, filterBox, note
local tagButtons, kindButtons, rows = {}, {}, {}
local st     -- { id, tags, on = { [slot] = true }, pick = { [slot] = { u, link, how, where } }, none = { [slot] = true } }
local pool   -- the pieces you own, read when the editor opens

local TAGS = { { key = "dps", text = "DPS" }, { key = "heal", text = "Heal" }, { key = "tank", text = "Tank" } }
local KIND_ORDER = { "armor", "jewelry", "monster", "custom" }   -- as the buttons show them

local function T() return A.Theme end

local function IsTwoHanded(pick)
    return pick ~= nil and A.PieceInfo(pick.link).et == EQUIP_TYPE_TWO_HAND
end

-- An off-hand slot whose main hand holds a two-handed weapon.
local function Blocked(e)
    local main = A.MAIN_OF[e]
    return main ~= nil and IsTwoHanded(st.pick[main])
end

local function Ticked()
    local out = {}
    for _, e in ipairs(A.SET_SLOTS) do
        if st.on[e] then out[#out + 1] = e end
    end
    return out
end

------------------------------------------------------------------------------
-- Drawing
------------------------------------------------------------------------------
-- A name for the set: the game set most of the pieces belong to. An Armor set or a set of one
-- mythic gets just that name; any other adds its type ("Pearlescent Ward jewelry"), since one game
-- set often makes several gear sets. A name already taken gets a number.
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
    local kind = A.KindOf(Ticked())
    local single = #gear == 1 and A.PieceInfo(gear[1].link).mythic
    local name = (kind == "armor" or single) and best or (best .. " " .. zo_strlower(A.KindName(kind)))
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
    for _, e in ipairs(Ticked()) do
        if st.pick[e] then gear[#gear + 1] = st.pick[e] end
    end
    local name = #gear > 0 and SuggestName(gear) or ""
    if name ~= now then nameBox.edit:SetText(name) end
    st.auto = name ~= "" and name or nil
end

local function Draw()
    local slots = Ticked()
    local kind = A.KindOf(slots)
    for _, k in ipairs(KIND_ORDER) do
        kindButtons[k]:SetText(T().Pick(A.KindName(k), #slots > 0 and kind == k))
    end
    kindLabel:SetText(zo_strformat("<<1>> of 14 slots ticked", #slots))
    for _, tag in ipairs(TAGS) do
        tagButtons[tag.key]:SetText(T().Pick(tag.text, st.tags[tag.key] == true))
    end
    for _, row in ipairs(rows) do
        local e, on = row.e, st.on[row.e] == true
        local taken = st.taken[e]
        row.tick:SetText(taken and ("|c8A86B0" .. A.SlotName(e) .. "|r") or T().Pick(A.SlotName(e), on))
        row.tick:SetEnabled(not taken)
        row.button:SetHidden(not on)
        row.status:SetHidden(not on and not taken)
        if taken then row.status:SetText("|c8A86B0Used by " .. taken .. "|r") end
        if on then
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
    if #slots == 0 then
        note:SetText("|cFFC857Step 1: press Armor, Jewelry or Monster, or tick the slots yourself (Custom: any 1 to 14, for example only Feet for a mythic boot).|r")
    else
        note:SetText("Step 2: pick one piece and the other ticked slots fill in with pieces of the same set you own. Change any of them as you like. \"None owned\": you own no piece of that set for the slot.")
    end
    AutoName()
end

------------------------------------------------------------------------------
-- Picking
------------------------------------------------------------------------------
-- Fills the ticked slots you did not pick yourself with pieces of this set.
local function AutoFill(set, from)
    local used = {}
    for _, pick in pairs(st.pick) do
        if pick.how == "picked" then used[pick.u] = true end
    end
    for _, e in ipairs(Ticked()) do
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
    local info = A.PieceInfo(it.link)
    -- the game allows one mythic, so a set holds one at most
    if info.mythic then
        for slot, pick in pairs(st.pick) do
            if slot ~= e and A.PieceInfo(pick.link).mythic then
                ZO_Alert(UI_ALERT_CATEGORY_ALERT, SOUNDS.NEGATIVE_CLICK, "Only one mythic in a set: " .. A.PieceInfo(pick.link).name .. " is in " .. A.SlotName(slot) .. ".")
                return
            end
        end
    end
    st.pick[e] = { u = it.u, link = it.link, how = "picked", where = it.where }
    -- a two-handed weapon takes both hands
    local off = A.OFF_OF[e]
    if off and info.et == EQUIP_TYPE_TWO_HAND then st.pick[off], st.none[off] = nil, nil end
    if info.set and not info.mythic then AutoFill(info.set, e) end
    Draw()
end

local function ShowPieces(row)
    local e = row.e
    if not st.on[e] then return end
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
    end
    ShowMenu(row.button)
end

-- Ticks exactly these slots; picks in slots that are no longer ticked are dropped.
local function SetTicks(list)
    st.on = {}
    for _, e in ipairs(list) do
        if not st.taken[e] then st.on[e] = true end
    end
    for e in pairs(st.pick) do
        if not st.on[e] then st.pick[e] = nil end
    end
    st.none = {}
end

-- A preset button: ticks its slots. Custom unticks all of them.
function A.SetEditKind(kind)
    if not st then return end
    SetTicks(A.KIND_SLOTS[kind] or {})
    Draw()
end

local function Toggle(e)
    if st.taken[e] then return end
    st.on[e] = not st.on[e] or nil
    if not st.on[e] then st.pick[e], st.none[e] = nil, nil end
    Draw()
end

-- 2026.12.15.54 (Albert: "it should pick the slot based on the name I search for"): while no slot
-- is ticked or no piece is picked yet, Find a piece ticks the slots for what it finds: a mythic
-- its own slot (a ring: Ring 1), anything else the preset that holds most of the slots it fits.
function A.SetEditFound()
    if not st then return end
    local filter = filterBox:GetSearch()
    if not filter or filter == "" or next(st.pick) then return end
    local slots, any, mythic = A.PieceSlotsFor(pool, filter)
    if not any then return end
    for e in pairs(st.on) do
        if slots[e] then return end   -- what you ticked already takes it
    end
    if mythic then
        for _, e in ipairs(A.SET_SLOTS) do
            if slots[e] and not st.taken[e] then SetTicks({ e }) Draw() return end
        end
    end
    local best, bestN = nil, 0
    for _, kind in ipairs(KIND_ORDER) do
        local n = 0
        for _, e in ipairs(A.KIND_SLOTS[kind] or {}) do
            if slots[e] then n = n + 1 end
        end
        if n > bestN then best, bestN = kind, n end
    end
    if best then A.SetEditKind(best) end
end

local function FillFromWorn()
    for _, e in ipairs(Ticked()) do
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
    local slots, gear = Ticked(), {}
    for _, e in ipairs(slots) do
        local pick = st.pick[e]
        if pick and not Blocked(e) then gear[#gear + 1] = { e = e, u = pick.u, link = pick.link } end
    end
    if #gear == 0 then A.Msg("Pick at least one piece first.") return end
    local name = zo_strtrim(nameBox.edit:GetText())
    if name == "" then name = SuggestName(gear) end
    local sets = A.Sets()
    local low = zo_strlower(name)
    for id, other in pairs(sets) do
        if id ~= st.id and zo_strlower(other.name) == low then
            A.Msg("There is already a gear set called " .. name .. ". Type another name.")
            nameBox.edit:TakeFocus()
            return
        end
    end
    local id = st.id or A.NewSetId()
    local kind = A.KindOf(slots)
    sets[id] = { id = id, name = name, kind = kind, slots = slots, gear = gear, at = os.time(),
                 tags = { dps = st.tags.dps == true, heal = st.tags.heal == true, tank = st.tags.tank == true } }
    A.Msg("Saved the gear set " .. name .. " (" .. A.KindName(kind) .. ").")
    local onSaved = st.onSaved
    A.HideSetEdit()
    A.SetSaved(id)
    if onSaved then onSaved(id) end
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
    T().Tip(back, "The set's name, for example \"Pearlescent Ward\". Left empty, it is named after the set most of its pieces belong to.")
    back.edit = edit
    nameBox = back
end

local function MakeRow(i, e)
    local y = ROWS_Y + (i - 1) * ROW_H
    local row = { e = e }
    row.tick = T().Button("FurysArmorySetEditTick" .. i, win, A.SlotName(e), function() Toggle(e) end,
        "Tick to make " .. A.SlotName(e) .. " part of this set, untick to leave it out. A set's slots can't be shared with an earlier set of the same variation or group.")
    row.tick:SetDimensions(200, 28)
    row.tick:SetAnchor(TOPLEFT, win, TOPLEFT, 16, y)
    row.button = T().Button("FurysArmorySetEditPiece" .. i, win, "", function() ShowPieces(row) end, function()
        local pick = st and st.pick[e]
        if pick then return A.PieceText(pick.link) .. "\nWhere it is: " .. (pick.where or "?") .. "\nClick to pick another piece." end
        return "Click to pick a piece for this slot from what you own."
    end)
    row.button:SetDimensions(400, 28)
    row.button:SetAnchor(TOPLEFT, win, TOPLEFT, 224, y)
    row.status = WINDOW_MANAGER:CreateControl("FurysArmorySetEditStatus" .. i, win, CT_LABEL)
    row.status:SetFont(T().FONT_SMALL)
    row.status:SetAnchor(LEFT, row.button, RIGHT, 10, 0)
    rows[i] = row
end

local KIND_TIPS = {
    armor = "Ticks chest, hands, waist, legs and feet.",
    jewelry = "Ticks neck, both rings, the front bar weapons and the back bar weapons. Untick the back bar if this set doesn't go there.",
    monster = "Ticks head and shoulders.",
    custom = "Unticks every slot: tick the ones you want, 1 to 14 (for example only Feet for a mythic boot).",
}

local function Build()
    if built then return end
    built = true
    win = FurysArmorySetEdit
    T().Window(win)
    T().CloseTip(win:GetNamedChild("Close"))
    Caption("FurysArmorySetEditCapName", "Name", 58)
    MakeNameBox()
    Caption("FurysArmorySetEditCapKind", "Slots", 92)
    local prev
    for _, kind in ipairs(KIND_ORDER) do
        local b = T().Button("FurysArmorySetEditKind" .. kind, win, A.KindName(kind), function() A.SetEditKind(kind) end, KIND_TIPS[kind])
        b:SetDimensions(110, 28)
        if prev then b:SetAnchor(LEFT, prev, RIGHT, 6, 0) else b:SetAnchor(TOPLEFT, win, TOPLEFT, 150, 89) end
        prev = b
        kindButtons[kind] = b
    end
    kindLabel = WINDOW_MANAGER:CreateControl("FurysArmorySetEditKindCount", win, CT_LABEL)
    kindLabel:SetFont(T().FONT_SMALL)
    kindLabel:SetColor(T().MUTED:UnpackRGBA())
    kindLabel:SetAnchor(LEFT, prev, RIGHT, 12, 0)
    Caption("FurysArmorySetEditCapTags", "Tags", 126)
    prev = nil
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
        "Type part of a piece's or a set's name. Until you pick a piece, the slots tick for what you find, and the slot buttons list only the pieces with that name.")
    filterBox:SetAnchor(TOPLEFT, win, TOPLEFT, 150, 156)
    for i, e in ipairs(A.SET_SLOTS) do MakeRow(i, e) end
    note = WINDOW_MANAGER:CreateControl("FurysArmorySetEditNote", win, CT_LABEL)
    note:SetFont(T().FONT_SMALL)
    note:SetColor(T().MUTED:UnpackRGBA())
    note:SetWidth(724)
    note:SetAnchor(TOPLEFT, win, TOPLEFT, 18, ROWS_Y + #A.SET_SLOTS * ROW_H + 8)
    win:SetHeight(ROWS_Y + #A.SET_SLOTS * ROW_H + 8 + 44 + 60)

    local worn = T().Button("FurysArmorySetEditWorn", win, "Fill from what I wear", FillFromWorn,
        "Puts the piece you wear now into every ticked slot of this set.")
    worn:SetDimensions(200, 30)
    worn:SetAnchor(BOTTOMLEFT, win, BOTTOMLEFT, 16, -14)
    local cancel = T().Button("FurysArmorySetEditCancel", win, "Cancel", function() A.HideSetEdit() end, "Closes without saving.")
    cancel:SetDimensions(110, 30)
    cancel:SetAnchor(BOTTOMRIGHT, win, BOTTOMRIGHT, -16, -14)
    local save = T().Button("FurysArmorySetEditSave", win, "Save", Save, "Saves the set for all your characters. Nothing is put on: press Wear on the Gear sets page for that.", "main")
    save:SetDimensions(110, 30)
    save:SetAnchor(RIGHT, cancel, LEFT, -8, 0)
    T().SkinAll(win)
end

-- id = the set to change, or nil for a new one. ticks (optional, new set): the slots to start
-- with. onSaved(id) (optional): runs after a save, for the set list that opened the editor.
-- taken (optional): { [slot] = "Set 1: name" }, slots that list already uses (greyed out).
function A.ShowSetEdit(id, ticks, onSaved, taken)
    Build()
    if not onSaved then A.HideGroupEdit() end
    local set = id and A.Sets()[id]
    pool = A.SetPool()
    if set then
        st = { id = id, tags = { dps = set.tags and set.tags.dps, heal = set.tags and set.tags.heal, tank = set.tags and set.tags.tank }, on = {}, pick = {}, none = {} }
        for _, e in ipairs(A.SetSlots(set)) do st.on[e] = true end
        for _, g in ipairs(set.gear or {}) do
            st.pick[g.e] = { u = g.u, link = g.link, how = "picked", where = "saved in this set" }
        end
        nameBox.edit:SetText(set.name)
        win:GetNamedChild("Title"):SetText("Edit gear set")
    else
        st = { tags = {}, on = {}, pick = {}, none = {} }
        for _, e in ipairs(ticks or A.KIND_SLOTS.armor) do st.on[e] = true end
        nameBox.edit:SetText("")
        win:GetNamedChild("Title"):SetText("New gear set")
    end
    st.onSaved = onSaved
    st.taken = taken or {}
    for e in pairs(st.taken) do st.on[e] = nil end
    nameHint:SetHidden(nameBox.edit:GetText() ~= "")
    filterBox.edit:SetText("")
    Draw()
    win:SetHidden(false)
end

function A.HideSetEdit()
    if built then win:SetHidden(true) end
    ClearMenu()
end
