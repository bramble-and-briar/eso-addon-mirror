-- Fury's Armory Toolset: the Import from ESO-Hub window (2026.12.16.01, EH2).
--   Paste an ESO-Hub string; the window reads it at once and lists what the build holds, checked
--   against this character. Nothing is saved until Save as variation; nothing on your character
--   changes until you load that variation, the same as any variation.
local A = FurysArmory
local built, win, paste, nameBox, rows, note, gearText, saveBtn, gearBtn
local current          -- what the pasted text gave: the build, or nil
local showingGear = false
local ROW_COUNT = 9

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
    l:SetFont(font)
    l:SetColor(color:UnpackRGBA())
    return l
end

------------------------------------------------------------------------------
-- What the build holds
------------------------------------------------------------------------------
local function Count(n, one, many) return n == 1 and ("1 " .. one) or (ZO_CommaDelimitNumber(n) .. " " .. many) end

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
    Add("Class", table.concat(who, ", "), mine and "Matches you" or "Not your class", mine and T().GOOD or T().ORANGE,
        mine and nil or "Class skills of another class load only on skill lines you can switch to (subclassing). The others are listed and left out.")
    -- skills
    local actives, passives = 0, 0
    for _, e in ipairs(A.Skills(s)) do if e.p then passives = passives + 1 else actives = actives + 1 end end
    local skipped = #b.skipped
    Add("Skills", Count(actives, "skill", "skills") .. " and " .. Count(passives, "passive", "passives"),
        skipped == 0 and "All on your lines" or (Count(skipped, "left out", "left out")), skipped == 0 and T().GOOD or T().ORANGE,
        skipped > 0 and ("Left out (never guessed): " .. table.concat(b.skipped, ", ") .. ".") or nil)
    -- bars
    for _, cat in ipairs({ HOTBAR_CATEGORY_PRIMARY, HOTBAR_CATEGORY_BACKUP }) do
        local names = b.barNames[cat] or {}
        local status, color, tip = zo_strformat("<<1>> of <<2>>", #names, A.LAST_SLOT - A.FIRST_SLOT + 1), T().GOOD, nil
        Add(A.BAR_NAMES[cat], #names > 0 and table.concat(names, ", ") or "empty", status, color, table.concat(names, "\n"))
    end
    if (b.scriptsDiffer or 0) > 0 then
        out[#out][3] = out[#out][3] .. ", " .. Count(b.scriptsDiffer, "scribed skill differs", "scribed skills differ")
        out[#out][4] = T().ORANGE
        out[#out][5] = (out[#out][5] or "") .. "\n\nA scribed skill keeps the scripts you scribed on it. Change them at a scribing altar to match ESO-Hub."
    end
    -- attributes
    local at = s.attr
    local total = (at[1] or 0) + (at[2] or 0) + (at[3] or 0)
    local have = 0
    for _, attr in ipairs(A.ATTRS) do have = have + GetAttributeSpentPoints(attr) end
    have = have + GetAttributeUnspentPoints()
    Add("Attributes", zo_strformat("<<1>> Magicka, <<2>> Stamina, <<3>> Health", at[2] or 0, at[3] or 0, at[1] or 0),
        total <= have and "Fits" or zo_strformat("You have <<1>> points", have), total <= have and T().GOOD or T().ORANGE)
    -- champion
    local earned = 0
    if IsChampionSystemUnlocked() then earned = GetPlayerChampionPointsEarned() end
    Add("Champion", zo_strformat("<<1>>, <<2>> points", Count(b.slotted, "slotted star", "slotted stars"), ZO_CommaDelimitNumber(b.need)),
        b.need <= earned and "Fits" or ("You have " .. ZO_CommaDelimitNumber(earned)), b.need <= earned and T().GOOD or T().ORANGE)
    -- gear
    local _, matches = A.HubMatch(s.hubGear)
    local found, close, missing = 0, 0, 0
    for _, row in ipairs(matches) do
        if not row.item then missing = missing + 1 elseif #row.why > 0 then close = close + 1 else found = found + 1 end
    end
    local gearStatus = zo_strformat("<<1>> found", found)
    if close > 0 then gearStatus = gearStatus .. zo_strformat(", <<1>> close", close) end
    if missing > 0 then gearStatus = gearStatus .. zo_strformat(", <<1>> missing", missing) end
    Add("Gear", Count(#s.hubGear, "piece", "pieces") .. ", matched by description", gearStatus,
        (close + missing) == 0 and T().GOOD or T().ORANGE, "Press Show gear to see each piece and where a match is.")
    -- mundus
    if s.hubMundus then
        local same = A.MundusText(s.hubMundus) == A.MundusText(live.mundus)
        Add("Mundus", A.MundusText(s.hubMundus), same and "Same as your base" or "Not your base", same and T().GOOD or T().ORANGE,
            same and nil or ("The variation is saved on the base you are on now (" .. A.BaseText(live) .. "). Loading it reminds you to visit " .. A.MundusText(s.hubMundus) .. "."))
    else
        Add("Mundus", "none in the build", "Your base kept", T().MUTED)
    end
    Add("Not used", "Food, potions, curse", "Left out", T().MUTED, "Armory doesn't keep food or potions, and the curse stays with your base.")
    return out, earned
end

local function ShowGear()
    local _, matches = A.HubMatch(current.snap.hubGear)
    local lines = { "|cB4B0D8ESO-Hub names a piece, not an item: slot, weight or weapon, set, trait and enchant. Armory looks for any piece of yours that matches, best quality and level first. Orange: a close match (same set and slot). Bank pieces are found with Gear storage on.|r", "" }
    for _, row in ipairs(matches) do
        local status
        if not row.item then
            status = "|cFF6B86Missing|r"
        elseif #row.why > 0 then
            status = "|cFFA45C" .. (row.where or "Bag") .. ", " .. table.concat(row.why, ", ") .. "|r"
        else
            status = "|c5EE6A0" .. (row.where or "Bag") .. "|r"
        end
        lines[#lines + 1] = A.SlotName(row.d.e) .. ": " .. A.HubPieceText(row.d) .. "   " .. status
    end
    if #matches == 0 then lines[#lines + 1] = "No gear in this build." end
    gearText:SetText(table.concat(lines, "\n"))
end

local function Draw()
    for _, r in ipairs(rows) do r.part:SetText("") r.value:SetText("") r.status:SetText("") r.tip = nil end
    note:SetText("")
    gearText:SetText("")
    local hasBuild = current ~= nil and type(current) == "table"
    saveBtn:SetEnabled(hasBuild)
    gearBtn:SetEnabled(hasBuild)
    gearBtn:SetText(showingGear and "Show summary" or "Show gear")
    for _, r in ipairs(rows) do r.part:SetHidden(showingGear) r.value:SetHidden(showingGear) r.status:SetHidden(showingGear) end
    note:SetHidden(showingGear)
    gearText:SetHidden(not showingGear)
    if type(current) == "string" then
        note:SetText("|cFF6B86" .. current .. "|r")
        return
    end
    if not hasBuild then
        note:SetText("|c8A86B0Paste a build above to see what it holds.|r")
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
    local text = "Save only adds a variation. Nothing on your character changes until you load it."
    if current.need > earned and earned > 0 then
        text = zo_strformat("You are <<1>> champion points short. The slotted stars go in first, then the rest in ESO-Hub's order until your points run out. The load says what is still missing.",
            ZO_CommaDelimitNumber(current.need - earned)) .. "\n" .. text
    end
    note:SetText(text)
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
            A.Msg("There is already a variation called " .. name .. ". Type another name.")
            return
        end
    end
    A.HubSave(current, name)
    A.HideHubImport()
end

local function Build()
    if built then return end
    built = true
    win = FurysArmoryHub
    T().Window(win)
    T().CloseTip(win:GetNamedChild("Close"))
    local hint = Label("FurysArmoryHubHint", win, T().FONT_BODY, T().SUB)
    hint:SetAnchor(TOPLEFT, win, TOPLEFT, 18, 62)
    hint:SetWidth(744)
    hint:SetText("On ESO-Hub, open a build, press Copy to Clipboard under Addon Export, then click the box below and press Ctrl+V.")
    paste = Box("FurysArmoryHubPaste", win, 744, 32)
    paste:SetAnchor(TOPLEFT, win, TOPLEFT, 18, 112)
    paste.edit:SetMaxInputChars(8000)
    paste.edit:SetHandler("OnTextChanged", function() Read() end)
    T().Tip(paste, "Paste the ESO-Hub build here (Ctrl+V). A full eso-hub.com build editor link works too.")
    local nameLabel = Label("FurysArmoryHubNameLabel", win, T().FONT_BODY, T().TEXT)
    nameLabel:SetText("Name")
    nameLabel:SetAnchor(TOPLEFT, win, TOPLEFT, 18, 160)
    nameBox = Box("FurysArmoryHubName", win, 360, 30)
    nameBox:SetAnchor(TOPLEFT, win, TOPLEFT, 80, 156)
    nameBox.edit:SetMaxInputChars(40)
    T().Tip(nameBox, "The new variation's name. Filled in for you; change it if you like.")
    local head = Label("FurysArmoryHubHead", win, T().FONT_HEADER, T().BLUE)
    head:SetText("What this build holds")
    head:SetAnchor(TOPLEFT, win, TOPLEFT, 18, 202)
    local sub = Label("FurysArmoryHubHeadSub", win, T().FONT_SMALL, T().MUTED)
    sub:SetText("checked against this character")
    sub:SetAnchor(BOTTOMLEFT, head, BOTTOMRIGHT, 10, -2)
    rows = {}
    for n = 1, ROW_COUNT do
        local y = 234 + (n - 1) * 30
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
    note:SetAnchor(TOPLEFT, win, TOPLEFT, 18, 234 + ROW_COUNT * 30 + 8)
    note:SetWidth(744)
    gearText = Label("FurysArmoryHubGear", win, T().FONT_SMALL, T().TEXT)
    gearText:SetAnchor(TOPLEFT, win, TOPLEFT, 18, 234)
    gearText:SetWidth(744)
    saveBtn = T().Button("FurysArmoryHubSave", win, "Save as variation", Save,
        "Saves the build as a new variation on the base you are on now. Nothing on your character changes until you load it.", "main")
    saveBtn:SetDimensions(170, 30)
    saveBtn:SetAnchor(BOTTOMLEFT, win, BOTTOMLEFT, 16, -14)
    gearBtn = T().Button("FurysArmoryHubShowGear", win, "Show gear", function()
        showingGear = not showingGear
        Draw()
    end, "Shows each piece of the build by description, and which piece of yours matches it.")
    gearBtn:SetDimensions(140, 30)
    gearBtn:SetAnchor(LEFT, saveBtn, RIGHT, 8, 0)
    local cancel = T().Button("FurysArmoryHubCancel", win, "Cancel", function() A.HideHubImport() end, "Closes this window. Nothing is saved.")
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
    T().SetTitle(win, "Import from ESO-Hub", A.version)
    current, showingGear = nil, false
    paste.edit:SetText("")
    nameBox.edit:SetText("")
    Draw()
    win:SetHidden(false)
    paste.edit:TakeFocus()
end
