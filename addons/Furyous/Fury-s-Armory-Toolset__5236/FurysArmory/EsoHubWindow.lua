-- Fury's Armory Toolset: the Import from ESO-Hub window (2026.12.16.01, EH2).
--   Paste an ESO-Hub string; the window reads it at once and lists what the build holds, checked
--   against this character. Nothing is saved until Save as variation; nothing on your character
--   changes until you load that variation, the same as any variation.
local A = FurysArmory
local built, win, paste, nameBox, rows, note, gearText, saveBtn, gearBtn
local classDrop, buildDrop   -- 2026.12.21.38: example builds
local current          -- what the pasted text gave: the build, or nil
local showingGear = false
local ROW_COUNT = 9
local TOP = 322         -- first row of What this build holds (2026.12.21.38: was 234, examples above)

local function T() return A.Theme end
local function Clean(text) return zo_strformat("<<1>>", text or "") end

local function Box(name, parent, w, h)
    local back = WINDOW_MANAGER:CreateControlFromVirtual(name, parent, "ZO_EditBackdrop")
    back:SetDimensions(w, h)
    local edit = WINDOW_MANAGER:CreateControlFromVirtual(name .. "Edit", back, "ZO_DefaultEditForBackdrop")
    T().SkinEdit(back, edit, T().VIOLET)
    edit:ClearAnchors()
    edit:SetAnchor(TOPLEFT, back, TOPLEFT, 8, 5)
    edit:SetAnchor(BOTTOMRIGHT, back, BOTTOMRIGHT, -8, -4)
    edit:SetFont(T().FONT_SMALL)
    edit:SetHandler("OnEnter", function(self) self:LoseFocus() end)
    edit:SetHandler("OnEscape", function(self) self:LoseFocus() end)
    back.edit = edit
    return back
end

local function Label(name, parent, font, color)
    local l = WINDOW_MANAGER:CreateControl(name, parent, CT_LABEL)
    l:SetFont(A.Theme.Font(font))
    l:SetColor(color:UnpackRGBA())
    return l
end

------------------------------------------------------------------------------
-- What the build holds
------------------------------------------------------------------------------
local function Count(n, one, many) return n == 1 and ("1 " .. one) or (LibFury.Num(n) .. " " .. many) end

-- One line per part: { part, value, status, color, tip }
local function Lines(b)
    local s, live = b.snap, A.Capture()
    local out = {}
    local function Add(part, value, status, color, tip) out[#out + 1] = { part, value, status, color or T().GOOD, tip } end
    -- class, race, role
    local gender = GetUnitGender("player")
    local who = {}
    if b.class ~= 0 then who[#who + 1] = Clean(GetClassName(gender, b.class)) end
    if b.race ~= 0 then who[#who + 1] = Clean(GetRaceName(gender, b.race)) end
    if s.role then who[#who + 1] = A.RoleName(s.role) end
    local mine = b.class == GetUnitClassId("player")
    Add(GetString(SI_LIBFURY_W_CLASS), table.concat(who, ", "), mine and (GetString(SI_FURYSARMORY_MATCHES_YOU)) or GetString(SI_FURYSARMORY_NOT_YOUR_CLASS), mine and T().GOOD or T().ORANGE,
        mine and nil or GetString(SI_FURYSARMORY_CLASS_SKILLS_OF_ANOTHER_CLASS_LOAD))
    -- skills
    local actives, passives = 0, 0
    for _, e in ipairs(A.Skills(s)) do if e.p then passives = passives + 1 else actives = actives + 1 end end
    local skipped = #b.skipped
    Add(GetString(SI_CHARACTER_MENU_SKILLS), zo_strformat(GetString(SI_FURYSARMORY_AND_2), tostring(Count(actives, GetString(SI_FURYSARMORY_SKILL), GetString(SI_FURYSARMORY_SKILLS_2))), tostring(Count(passives, GetString(SI_FURYSARMORY_PASSIVE), GetString(SI_FURYSARMORY_PASSIVES)))),
        skipped == 0 and (GetString(SI_FURYSARMORY_ALL_ON_YOUR_LINES)) or (Count(skipped, GetString(SI_FURYSARMORY_LEFT_OUT), GetString(SI_FURYSARMORY_LEFT_OUT))), skipped == 0 and T().GOOD or T().ORANGE,
        skipped > 0 and (zo_strformat(GetString(SI_FURYSARMORY_LEFT_OUT_NEVER_GUESSED_2), table.concat(b.skipped, ", "))) or nil)
    -- bars
    for _, cat in ipairs({ HOTBAR_CATEGORY_PRIMARY, HOTBAR_CATEGORY_BACKUP }) do
        local names = b.barNames[cat] or {}
        local status, color, tip = zo_strformat(GetString(SI_FURYSARMORY_OF_3), #names, A.LAST_SLOT - A.FIRST_SLOT + 1), T().GOOD, nil
        Add(A.BAR_NAMES[cat], #names > 0 and table.concat(names, ", ") or GetString(SI_FURYSARMORY_EMPTY_3), status, color, table.concat(names, "\n"))
    end
    if (b.scriptsDiffer or 0) > 0 then
        out[#out][3] = out[#out][3] .. ", " .. Count(b.scriptsDiffer, GetString(SI_FURYSARMORY_SCRIBED_SKILL_DIFFERS), GetString(SI_FURYSARMORY_SCRIBED_SKILLS_DIFFER))
        out[#out][4] = T().ORANGE
        out[#out][5] = (out[#out][5] or "") .. GetString(SI_FURYSARMORY_A_SCRIBED_SKILL_KEEPS_THE_SCRIPTS)
    end
    -- attributes
    local at = s.attr
    local total = (at[1] or 0) + (at[2] or 0) + (at[3] or 0)
    local have = 0
    for _, attr in ipairs(A.ATTRS) do have = have + GetAttributeSpentPoints(attr) end
    have = have + GetAttributeUnspentPoints()
    Add(GetString(SI_STATS_ATTRIBUTES), zo_strformat(GetString(SI_FURYSARMORY_MAGICKA_STAMINA_HEALTH), at[2] or 0, at[3] or 0, at[1] or 0),
        total <= have and (GetString(SI_FURYSARMORY_FITS)) or zo_strformat(GetString(SI_FURYSARMORY_YOU_HAVE_POINTS), have), total <= have and T().GOOD or T().ORANGE)
    -- champion
    local earned = 0
    if IsChampionSystemUnlocked() then earned = GetPlayerChampionPointsEarned() end
    Add(GetString(SI_FURYSARMORY_CHAMPION), zo_strformat(GetString(SI_FURYSARMORY_POINTS_2), Count(b.slotted, GetString(SI_FURYSARMORY_SLOTTED_STAR), GetString(SI_FURYSARMORY_SLOTTED_STARS)), LibFury.Num(b.need)),
        b.need <= earned and (GetString(SI_FURYSARMORY_FITS)) or (zo_strformat(GetString(SI_FURYSARMORY_YOU_HAVE_4), tostring(LibFury.Num(earned)))), b.need <= earned and T().GOOD or T().ORANGE)
    -- gear
    local _, matches = A.HubMatch(s.hubGear)
    local found, close, missing = 0, 0, 0
    for _, row in ipairs(matches) do
        if not row.item then missing = missing + 1 elseif #row.why > 0 then close = close + 1 else found = found + 1 end
    end
    local gearStatus = zo_strformat(GetString(SI_FURYSARMORY_FOUND), found)
    if close > 0 then gearStatus = gearStatus .. zo_strformat(GetString(SI_FURYSARMORY_CLOSE_2), close) end
    if missing > 0 then gearStatus = gearStatus .. zo_strformat(GetString(SI_FURYSARMORY_MISSING_2), missing) end
    Add(GetString(SI_LIBFURY_W_GEAR), zo_strformat(GetString(SI_FURYSARMORY_MATCHED_BY_DESCRIPTION_2), tostring(Count(#s.hubGear, GetString(SI_FURYSARMORY_PIECE), GetString(SI_FURYSARMORY_PIECES_4)))), gearStatus,
        (close + missing) == 0 and T().GOOD or T().ORANGE, GetString(SI_FURYSARMORY_PRESS_SHOW_GEAR_TO_SEE_EACH))
    -- mundus
    if s.hubMundus then
        local same = A.MundusText(s.hubMundus) == A.MundusText(live.mundus)
        -- 2026.12.21.03: the variation's base is your curse with this mundus
        Add(GetString(SI_STATS_MUNDUS_TITLE), A.MundusText(s.hubMundus), same and (GetString(SI_FURYSARMORY_SAME_AS_YOUR_BASE)) or GetString(SI_FURYSARMORY_HUB_NEW_BASE), same and T().GOOD or T().ORANGE,
            same and nil or (zo_strformat(GetString(SI_FURYSARMORY_HUB_BASE_TIP), tostring(A.BaseText(s)), tostring(A.MundusText(s.hubMundus)))))
    else
        Add(GetString(SI_STATS_MUNDUS_TITLE), GetString(SI_FURYSARMORY_NONE_IN_THE_BUILD), GetString(SI_FURYSARMORY_YOUR_BASE_KEPT), T().MUTED)
    end
    Add(GetString(SI_FURYSARMORY_NOT_USED), GetString(SI_FURYSARMORY_FOOD_POTIONS_CURSE), GetString(SI_FURYSARMORY_LEFT_OUT_2), T().MUTED, GetString(SI_FURYSARMORY_ARMORY_DOESN_T_KEEP_FOOD_OR))
    return out, earned
end

local function ShowGear()
    local _, matches = A.HubMatch(current.snap.hubGear)
    local lines = { GetString(SI_FURYSARMORY_ESO_HUB_NAMES_A_PIECE_NOT), "" }
    for _, row in ipairs(matches) do
        local status
        if not row.item then
            status = GetString(SI_FURYSARMORY_MISSING_3)
        elseif #row.why > 0 then
            status = "|c" .. A.Theme.HEX.ORANGE .. (row.where or GetString(SI_FURYSARMORY_BAG_2)) .. ", " .. table.concat(row.why, ", ") .. "|r"
        else
            status = "|c" .. A.Theme.HEX.GOOD .. (row.where or GetString(SI_FURYSARMORY_BAG_2)) .. "|r"
        end
        lines[#lines + 1] = A.SlotName(row.d.e) .. ": " .. A.HubPieceText(row.d) .. "   " .. status
    end
    if #matches == 0 then lines[#lines + 1] = GetString(SI_FURYSARMORY_NO_GEAR_IN_THIS_BUILD) end
    gearText:SetText(table.concat(lines, "\n"))
end

local function Draw()
    for _, r in ipairs(rows) do r.part:SetText("") r.value:SetText("") r.status:SetText("") r.tip = nil end
    note:SetText("")
    gearText:SetText("")
    local hasBuild = current ~= nil and type(current) == "table"
    saveBtn:SetEnabled(hasBuild)
    gearBtn:SetEnabled(hasBuild)
    gearBtn:SetText(showingGear and (GetString(SI_FURYSARMORY_SHOW_SUMMARY)) or GetString(SI_FURYSARMORY_SHOW_GEAR))
    for _, r in ipairs(rows) do r.part:SetHidden(showingGear) r.value:SetHidden(showingGear) r.status:SetHidden(showingGear) end
    note:SetHidden(showingGear)
    gearText:SetHidden(not showingGear)
    if type(current) == "string" then
        note:SetText("|c" .. A.Theme.HEX.BAD .. current .. "|r")
        return
    end
    if not hasBuild then
        note:SetText(GetString(SI_FURYSARMORY_PASTE_A_BUILD_ABOVE_TO_SEE))
        return
    end
    if showingGear then ShowGear() return end
    local lines, earned = Lines(current)
    for n, line in ipairs(lines) do
        local r = rows[n]
        if r then
            r.part:SetText(line[1])
            r.value:SetText(line[2])
            r.status:SetText(line[3])
            r.status:SetColor(line[4]:UnpackRGBA())
            r.tip = line[5] or line[2]
        end
    end
    local text = GetString(SI_FURYSARMORY_SAVE_ONLY_ADDS_A_VARIATION_NOTHING)
    if current.need > earned and earned > 0 then
        text = zo_strformat(GetString(SI_FURYSARMORY_YOU_ARE_CHAMPION_POINTS_SHORT_THE),
            LibFury.Num(current.need - earned)) .. "\n" .. text
    end
    note:SetText(text)
end

------------------------------------------------------------------------------
-- Example builds (2026.12.21.38, Albert: "a pick list that users can try out but I don't want to
-- upkeep it"): a class and a build; picking fills the paste box as if the code had been pasted.
------------------------------------------------------------------------------
local exClass, exPick       -- the class shown, the example picked (index in A.EXAMPLES) or nil
-- "Tank, pure class": the game's role name, then which kind
local function KindText(e) return zo_strformat(GetString(e.sub and SI_FURYSARMORY_EX_SUB or SI_FURYSARMORY_EX_PURE), A.RoleName(e.r)) end

local function ClassText(c) return Clean(GetClassName(GetUnitGender("player"), c)) end

local function ExampleTip(e)
    local f = {}
    for part in (e.code .. ";"):gmatch("([^;]*);") do f[#f + 1] = part end
    local names = {}
    for id in (f[7] or ""):gmatch("%d+") do
        local name = Clean(GetSkillLineNameById(tonumber(id)))
        if name ~= "" then names[#names + 1] = name end
    end
    local tip = zo_strformat(GetString(SI_FURYSARMORY_EX_TIP_LINES), table.concat(names, ", ")) .. "\n"
        .. zo_strformat(GetString(SI_FURYSARMORY_EX_TIP_UPDATE), e.u)
    return tip
end

-- "Example Dragonknight Tank", made unique
local function ExampleName(e)
    local base = zo_strformat(GetString(e.sub and SI_FURYSARMORY_EX_NAME_SUB or SI_FURYSARMORY_EX_NAME), ClassText(e.c), A.RoleName(e.r))
    local taken = {}
    for _, var in pairs(A.Char().vars) do taken[zo_strlower(var.name)] = true end
    local name, n = base, 1
    while taken[zo_strlower(name)] do
        n = n + 1
        name = base .. " " .. n
    end
    return name
end

local function DrawExamples()
    local mine = GetUnitClassId("player")
    local seen, classes = {}, {}
    for _, e in ipairs(A.EXAMPLES or {}) do
        if not seen[e.c] then
            seen[e.c] = true
            classes[#classes + 1] = { id = e.c, label = ClassText(e.c) }
        end
    end
    -- yours first, then A to Z
    table.sort(classes, function(a, b)
        if (a.id == mine) ~= (b.id == mine) then return a.id == mine end
        return a.label < b.label
    end)
    if not seen[exClass] then exClass = classes[1] and classes[1].id end
    T().SetDrop(classDrop, { prefix = GetString(SI_FURYSARMORY_EX_CLASS_PREFIX), choices = classes, value = exClass, allId = false, min = 200,
        tip = GetString(SI_FURYSARMORY_EX_CLASS_TIP),
        onPick = function(id)
            if id == exClass then return end
            exClass, exPick = id, nil
            DrawExamples()
        end })
    local builds = {}
    for n, e in ipairs(A.EXAMPLES or {}) do
        if e.c == exClass then builds[#builds + 1] = { id = n, label = KindText(e) } end
    end
    table.sort(builds, function(a, b) return a.label < b.label end)
    table.insert(builds, 1, { id = 0, label = GetString(SI_FURYSARMORY_EX_PICK) })
    local e = exPick and A.EXAMPLES[exPick]
    T().SetDrop(buildDrop, { choices = builds, value = exPick or 0, allId = 0, min = 320,
        tip = e and (ExampleTip(e) .. "\n\n" .. GetString(SI_FURYSARMORY_EX_BUILD_TIP)) or GetString(SI_FURYSARMORY_EX_BUILD_TIP),
        onPick = function(id)
            exPick = id ~= 0 and id or nil
            DrawExamples()
            local picked = exPick and A.EXAMPLES[exPick]
            if not picked then return end
            nameBox.edit:SetText(ExampleName(picked))
            paste.edit:SetText(A.ExampleCode(picked))   -- read at once, as a paste is
        end })
end

-- the example the paste box holds now, if it still holds one unchanged
local function PastedExample()
    local e = exPick and A.EXAMPLES[exPick]
    return e and zo_strtrim(paste.edit:GetText() or "") == A.ExampleCode(e) or false
end

local function Read()
    local text = paste.edit:GetText() or ""
    showingGear = false
    if zo_strtrim(text) == "" then
        current = nil
    else
        local b, why = A.HubRead(text)
        current = b or why
        if b and zo_strtrim(nameBox.edit:GetText() or "") == "" then
            -- filled in later, outside the paste box's own change handler
            zo_callLater(function() if current == b then nameBox.edit:SetText(A.HubName(b)) end end, 10)
        end
    end
    Draw()
end

local function Save()
    if type(current) ~= "table" then return end
    local name = zo_strtrim(nameBox.edit:GetText() or "")
    if name == "" then name = A.HubName(current) end
    for _, var in pairs(A.Char().vars) do
        if zo_strlower(var.name) == zo_strlower(name) then
            A.Msg(zo_strformat(GetString(SI_FURYSARMORY_THERE_IS_ALREADY_A_VARIATION_CALLED_TYPE), tostring(name)))
            return
        end
    end
    A.HubSave(current, name, PastedExample())
    A.HideHubImport()
end

local function Build()
    if built then return end
    built = true
    win = FurysArmoryHub
    T().Window(win)
    T().CloseTip(win:GetNamedChild("Close"))
    -- 2026.12.21.38: example builds, with a warning that always shows
    local exHead = Label("FurysArmoryHubExHead", win, T().FONT_BODY, T().BLUE)
    exHead:SetText(GetString(SI_FURYSARMORY_EX_HEAD))
    exHead:SetAnchor(TOPLEFT, win, TOPLEFT, 18, 64)
    classDrop = T().DropDown("FurysArmoryHubExClass", win)
    classDrop:SetHeight(30)
    classDrop:SetAnchor(LEFT, exHead, RIGHT, 12, 0)
    buildDrop = T().DropDown("FurysArmoryHubExBuild", win)
    buildDrop:SetHeight(30)
    buildDrop:SetAnchor(LEFT, classDrop, RIGHT, 10, 0)
    local warn = Label("FurysArmoryHubExWarn", win, T().FONT_SMALL, T().ORANGE)
    warn:SetAnchor(TOPLEFT, win, TOPLEFT, 18, 100)
    warn:SetWidth(744)
    warn:SetText(GetString(SI_FURYSARMORY_EX_WARN))
    local hint = Label("FurysArmoryHubHint", win, T().FONT_BODY, T().SUB)
    hint:SetAnchor(TOPLEFT, win, TOPLEFT, 18, 150)
    hint:SetWidth(744)
    hint:SetText(GetString(SI_FURYSARMORY_ON_ESO_HUB_OPEN_A_BUILD))
    paste = Box("FurysArmoryHubPaste", win, 744, 32)
    paste:SetAnchor(TOPLEFT, win, TOPLEFT, 18, 200)
    paste.edit:SetMaxInputChars(8000)
    paste.edit:SetHandler("OnTextChanged", function() Read() end)
    T().Tip(paste, GetString(SI_FURYSARMORY_PASTE_THE_ESO_HUB_BUILD_HERE))
    local nameLabel = Label("FurysArmoryHubNameLabel", win, T().FONT_BODY, T().TEXT)
    nameLabel:SetText(GetString(SI_FURYSARMORY_NAME))
    nameLabel:SetAnchor(TOPLEFT, win, TOPLEFT, 18, 248)
    nameBox = Box("FurysArmoryHubName", win, 360, 30)
    nameBox:SetAnchor(TOPLEFT, win, TOPLEFT, 80, 244)
    nameBox.edit:SetMaxInputChars(60)
    T().Tip(nameBox, GetString(SI_FURYSARMORY_THE_NEW_VARIATION_S_NAME_FILLED))
    local head = Label("FurysArmoryHubHead", win, T().FONT_HEADER, T().BLUE)
    head:SetText(GetString(SI_FURYSARMORY_WHAT_THIS_BUILD_HOLDS))
    head:SetAnchor(TOPLEFT, win, TOPLEFT, 18, 290)
    local sub = Label("FurysArmoryHubHeadSub", win, T().FONT_SMALL, T().MUTED)
    sub:SetText(GetString(SI_FURYSARMORY_CHECKED_AGAINST_THIS_CHARACTER))
    sub:SetAnchor(BOTTOMLEFT, head, BOTTOMRIGHT, 10, -2)
    rows = {}
    for n = 1, ROW_COUNT do
        local y = TOP + (n - 1) * 30
        local r = {}
        r.part = Label("FurysArmoryHubPart" .. n, win, T().FONT_BODY, T().BLUE)
        r.part:SetAnchor(TOPLEFT, win, TOPLEFT, 18, y)
        r.part:SetDimensions(110, 26)
        r.value = Label("FurysArmoryHubValue" .. n, win, T().FONT_BODY, T().TEXT)
        r.value:SetAnchor(TOPLEFT, win, TOPLEFT, 130, y)
        r.value:SetDimensions(400, 26)
        r.value:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
        r.value:SetMouseEnabled(true)
        r.value:SetHandler("OnMouseEnter", function(self) if r.tip and r.tip ~= "" then T().ShowTip(self, r.tip) end end)
        r.value:SetHandler("OnMouseExit", function() T().HideTip() end)
        r.status = Label("FurysArmoryHubStatus" .. n, win, T().FONT_BODY, T().GOOD)
        r.status:SetAnchor(TOPLEFT, win, TOPLEFT, 540, y)
        r.status:SetDimensions(222, 26)
        r.status:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
        r.status:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
        r.status:SetMouseEnabled(true)
        r.status:SetHandler("OnMouseEnter", function(self) if r.tip and r.tip ~= "" then T().ShowTip(self, r.tip) end end)
        r.status:SetHandler("OnMouseExit", function() T().HideTip() end)
        rows[n] = r
    end
    note = Label("FurysArmoryHubNote", win, T().FONT_SMALL, T().SUB)
    note:SetAnchor(TOPLEFT, win, TOPLEFT, 18, TOP + ROW_COUNT * 30 + 8)
    note:SetWidth(744)
    gearText = Label("FurysArmoryHubGear", win, T().FONT_SMALL, T().TEXT)
    gearText:SetAnchor(TOPLEFT, win, TOPLEFT, 18, TOP)
    gearText:SetWidth(744)
    saveBtn = T().Button("FurysArmoryHubSave", win, GetString(SI_FURYSARMORY_SAVE_AS_VARIATION), Save,
        GetString(SI_FURYSARMORY_SAVES_THE_BUILD_AS_A_NEW), "main")
    saveBtn:SetDimensions(170, 30)
    saveBtn:SetAnchor(BOTTOMLEFT, win, BOTTOMLEFT, 16, -14)
    gearBtn = T().Button("FurysArmoryHubShowGear", win, GetString(SI_FURYSARMORY_SHOW_GEAR), function()
        showingGear = not showingGear
        Draw()
    end, GetString(SI_FURYSARMORY_SHOWS_EACH_PIECE_OF_THE_BUILD))
    gearBtn:SetDimensions(140, 30)
    gearBtn:SetAnchor(LEFT, saveBtn, RIGHT, 8, 0)
    local cancel = T().Button("FurysArmoryHubCancel", win, GetString(SI_CANCEL), function() A.HideHubImport() end, GetString(SI_FURYSARMORY_CLOSES_THIS_WINDOW_NOTHING_IS_SAVED))
    cancel:SetDimensions(110, 30)
    cancel:SetAnchor(LEFT, gearBtn, RIGHT, 8, 0)
    T().SkinAll(win)
end

function A.HideHubImport()
    if win then win:SetHidden(true) end
    T().HideTip()
end

function A.ShowHubImport()
    Build()
    T().SetTitle(win, GetString(SI_FURYSARMORY_IMPORT_FROM_ESO_HUB), A.version)
    current, showingGear, exPick = nil, false, nil
    DrawExamples()
    paste.edit:SetText("")
    nameBox.edit:SetText("")
    Draw()
    win:SetHidden(false)
    paste.edit:TakeFocus()
end
