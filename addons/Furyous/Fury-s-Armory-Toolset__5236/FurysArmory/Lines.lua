-- Fury's Armory Toolset: class skill lines for a build from another class (2026.12.16.08, Albert's go on
-- the pick class lines mockup, AH1-AH8 and AI1-AI3).
--   The game's subclassing rules (its own Skills window says so): a character keeps at least one
--   line of its own class, and carries at most one line from each other class. So a build with
--   three lines from other classes brings two of them, and a pure build of another class brings
--   one. Before such a build loads, a pop-up warns and lets you pick which lines come along; your
--   own class lines fill the other slots. Class mastery only works with all three of your own
--   class lines, so it is lost whenever a line of another class is on.
--   Only builds from ESO-Hub or shared from another character get here (snap.hub or
--   snap.anyBase): your own variations hold lines that already fit your character.
local A = FurysArmory

local function T() return A.Theme end
local function Clean(text) return zo_strformat("<<1>>", text or "") end
local function Line(id) return id and id ~= 0 and SKILLS_DATA_MANAGER:GetSkillLineDataById(id) or nil end
-- ESO's own note: a line can sit under Class without a class of its own; those don't count.
local function IsClassLine(line)
    return line ~= nil and line.IsClassSkillLine ~= nil and line:IsClassSkillLine() and line.HasClassId ~= nil and line:HasClassId()
end
local function IsMastery(line) return line ~= nil and line.IsClassMastery ~= nil and line:IsClassMastery() end

-- Can this character use the line? AH8: the game's own "can switch to" check answers no outside
-- a respec, so for class lines this asks what that check asks: trained (Mastery or in training)
-- or your own class, and not locked.
function A.LineTrained(lineId)
    local line = Line(lineId)
    if not line then return false, nil end
    if not IsClassLine(line) then return line:IsAvailable(), line end
    if line:IsActive() then return true, line end
    if line.IsContentLocked and line:IsContentLocked() then return false, line end
    local ok = (line.HasMastery and line:HasMastery()) or (line.IsInTraining and line:IsInTraining())
        or (line.IsPlayerClassSkillLine and line:IsPlayerClassSkillLine())
    return ok == true, line
end

-- Class line slots (three today, without the class mastery line; never fewer than three, as a
-- respec may have taken one off for a moment).
local function Slots()
    local n = SKILLS_DATA_MANAGER:GetNumActiveClassSkillLines()
    if not n or n < 3 then n = 3 end
    return n
end

-- Your own class lines, mastery left out, in the game's order.
local function OwnLines()
    local list = {}
    local typeData = SKILLS_DATA_MANAGER:GetSkillTypeData(SKILL_TYPE_CLASS)
    if not typeData then return list end
    local my = GetUnitClassId("player")
    for _, line in typeData:SkillLineIterator() do
        if IsClassLine(line) and not IsMastery(line) and line:GetClassId() == my then list[#list + 1] = line end
    end
    return list
end

-- What the build asks of your class lines:
--   foreign = lines of other classes (mastery included, never pickable), own = your class's lines,
--   each { id, name, class, bars, skills, ok, mastery }; allowed = how many of the foreign lines
--   can come along; need = true when you have to pick.
function A.LineFacts(snap)
    local my = GetUnitClassId("player")
    local bars, skills, onBar = {}, {}, {}
    for _, cat in ipairs({ HOTBAR_CATEGORY_PRIMARY, HOTBAR_CATEGORY_BACKUP }) do
        for _, e in ipairs((snap.bars or {})[cat] or {}) do
            if e.l and e.i and not onBar[e.l .. ":" .. e.i] then
                onBar[e.l .. ":" .. e.i] = true
                bars[e.l] = (bars[e.l] or 0) + 1
            end
        end
    end
    local ids, seen = {}, {}
    local function Add(id) if id and not seen[id] then seen[id] = true ids[#ids + 1] = id end end
    for _, id in ipairs(snap.lines or {}) do Add(id) end
    for _, e in ipairs(A.Skills(snap)) do
        skills[e.l] = (skills[e.l] or 0) + 1
        if IsClassLine(Line(e.l)) then Add(e.l) end
    end
    local f = { foreign = {}, own = {}, slots = Slots() }
    local classes = {}
    for _, id in ipairs(ids) do
        local line = Line(id)
        if IsClassLine(line) and line:GetClassId() ~= my then
            local ok = A.LineTrained(id)
            local row = { id = id, name = Clean(line:GetName()), class = line:GetClassId(), bars = bars[id] or 0,
                skills = skills[id] or 0, ok = ok and not IsMastery(line), mastery = IsMastery(line) }
            f.foreign[#f.foreign + 1] = row
            if row.ok then classes[row.class] = true end
        end
    end
    table.sort(f.foreign, function(a, b)
        if a.mastery ~= b.mastery then return b.mastery end
        if a.bars ~= b.bars then return a.bars > b.bars end
        if a.skills ~= b.skills then return a.skills > b.skills end
        return a.name < b.name
    end)
    local nClasses, allClasses = 0, {}
    for _ in pairs(classes) do nClasses = nClasses + 1 end
    local nForeign = 0
    for _, row in ipairs(f.foreign) do
        if not row.mastery then nForeign = nForeign + 1 allClasses[row.class] = true end
    end
    local anyClasses = 0
    for _ in pairs(allClasses) do anyClasses = anyClasses + 1 end
    f.allowed = zo_min(f.slots - 1, nClasses)
    f.need = nForeign > zo_min(f.slots - 1, anyClasses)
    f.classCount = anyClasses
    for _, line in ipairs(OwnLines()) do
        local id = line:GetId()
        f.own[#f.own + 1] = { id = id, name = Clean(line:GetName()), class = my, bars = bars[id] or 0, skills = skills[id] or 0,
            ok = A.LineTrained(id), active = line:IsActive(), inBuild = seen[id] == true }
    end
    return f
end

-- The picks the pop-up starts with: the build's lines with the most bar skills (one per class),
-- then your own lines, the build's first, then the ones you have on.
function A.DefaultPicks(f)
    local picks = { foreign = {}, own = {}, order = { foreign = {}, own = {} } }
    local taken, count = {}, 0
    for _, row in ipairs(f.foreign) do
        if row.ok and count < f.allowed and not taken[row.class] then
            taken[row.class], count = true, count + 1
            picks.foreign[row.id] = true
            table.insert(picks.order.foreign, row.id)
        end
    end
    local room = f.slots - count
    local function Take(test)
        for _, row in ipairs(f.own) do
            if #picks.order.own < room and row.ok and not picks.own[row.id] and test(row) then
                picks.own[row.id] = true
                table.insert(picks.order.own, row.id)
            end
        end
    end
    Take(function(row) return row.inBuild end)
    Take(function(row) return row.active end)
    Take(function() return true end)
    return picks
end

-- The class lines a build from ESO-Hub or another character loads with (used by the load).
function A.LineWant(snap, picks)
    local f = A.LineFacts(snap)
    picks = picks or A.DefaultPicks(f)
    local want, foreign, own = {}, 0, 0
    for id in pairs(picks.foreign) do want[id], foreign = true, foreign + 1 end
    for id in pairs(picks.own) do want[id], own = true, own + 1 end
    -- lines under Class without a class of their own stay as they are
    local all = SKILLS_DATA_MANAGER:GetSkillTypeData(SKILL_TYPE_CLASS)
    if all then
        for _, line in all:SkillLineIterator() do
            if line:IsActive() and line.IsClassSkillLine and line:IsClassSkillLine() and not IsClassLine(line) then want[line:GetId()] = true end
        end
    end
    -- with only your own lines, your class mastery stays (when it is on now or in the build)
    if foreign == 0 and own >= #f.own then
        local typeData = SKILLS_DATA_MANAGER:GetSkillTypeData(SKILL_TYPE_CLASS)
        local inBuild = {}
        for _, id in ipairs(snap.lines or {}) do inBuild[id] = true end
        if typeData then
            for _, line in typeData:SkillLineIterator() do
                if IsMastery(line) and line:GetClassId() == GetUnitClassId("player") and (line:IsActive() or inBuild[line:GetId()]) then
                    want[line:GetId()] = true
                end
            end
        end
    end
    return want
end

-- What comes along with these picks: lines left off (names), skills left off, bar skills that go on.
function A.LineSummary(snap, want)
    local leftLines, leftNames, leftSkills = {}, {}, 0
    local function Off(lineId)
        local line = Line(lineId)
        if not line then return true end
        if IsClassLine(line) then return not want[lineId] end
        return not line:IsAvailable()
    end
    for _, e in ipairs(A.Skills(snap)) do
        if Off(e.l) then
            leftSkills = leftSkills + 1
            local line = Line(e.l)
            local name = line and Clean(line:GetName()) or "?"
            if not leftLines[name] then leftLines[name] = true leftNames[#leftNames + 1] = name end
        end
    end
    table.sort(leftNames)
    local onBars, total = 0, 0
    for _, cat in ipairs({ HOTBAR_CATEGORY_PRIMARY, HOTBAR_CATEGORY_BACKUP }) do
        for _, e in ipairs((snap.bars or {})[cat] or {}) do
            if e.l then
                total = total + 1
                if not Off(e.l) then onBars = onBars + 1 end
            end
        end
    end
    return { lines = leftNames, skills = leftSkills, onBars = onBars, total = total }
end

-- The summary lines both pop-ups show.
function A.LineReport(snap, want)
    local sum = A.LineSummary(snap, want)
    local out = {}
    if sum.skills > 0 then
        out[#out + 1] = zo_strformat("Skills: <<1>> left off (<<2>>).", sum.skills, table.concat(sum.lines, ", "))
    else
        out[#out + 1] = "Skills: all of them come along."
    end
    out[#out + 1] = zo_strformat("Bars: <<1>> of <<2>> skills go on.", sum.onBars, sum.total)
    if snap.hubGear and #snap.hubGear > 0 then
        local _, rows = A.HubMatch(snap.hubGear)
        local found, missing = 0, 0
        for _, row in ipairs(rows) do
            if row.item then found = found + 1 else missing = missing + 1 end
        end
        out[#out + 1] = zo_strformat("Gear, matched by description: <<1>> found, <<2>> missing.", found, missing)
    end
    if snap.hubMundus then
        local same = A.MundusText(snap.hubMundus) == A.MundusText(A.LiveMundus())
        out[#out + 1] = "Mundus: " .. A.MundusText(snap.hubMundus) .. (same and " (you have it)." or ", yours stays as it is. Visit that stone if you want it.")
    end
    return out
end

------------------------------------------------------------------------------
-- The pop-up (AH1-AH7, AI1-AI3)
------------------------------------------------------------------------------
local built, win, warning, foreignHead, foreignCount, ownHead, ownCount, summary, tipText, loadBtn
local foreignRows, ownRows = {}, {}
local st                 -- { id, var, facts, picks, go }
local ROWS = 4
local ROW_H = 30

local function Label(name, font, color)
    local l = WINDOW_MANAGER:CreateControl(name, win, CT_LABEL)
    l:SetFont(font)
    l:SetColor(color:UnpackRGBA())
    return l
end

local function NeedForeign(f)
    -- one per class, as many as are allowed and usable
    local classes, n = {}, 0
    for _, row in ipairs(f.foreign) do
        if row.ok and not classes[row.class] then classes[row.class], n = true, n + 1 end
    end
    return zo_min(f.allowed, n)
end

local function CountOf(set) local n = 0 for _ in pairs(set) do n = n + 1 end return n end

local function Toggle(kind, row)
    local picks = st.picks
    local set, order = picks[kind], picks.order[kind]
    local function Drop(id)
        set[id] = nil
        for i = #order, 1, -1 do if order[i] == id then table.remove(order, i) end end
    end
    if set[row.id] then
        Drop(row.id)
    else
        local limit = kind == "foreign" and NeedForeign(st.facts) or (st.facts.slots - NeedForeign(st.facts))
        if kind == "foreign" then
            -- the game allows one line from each other class: a second one takes its place
            for _, other in ipairs(st.facts.foreign) do
                if other.class == row.class and set[other.id] then Drop(other.id) end
            end
        end
        if CountOf(set) >= limit and order[1] then Drop(order[1]) end   -- AH4: the oldest tick gives way
        set[row.id] = true
        order[#order + 1] = row.id
    end
    A.LinesDraw()
end

local function RowText(row)
    local parts = {}
    if row.bars > 0 then parts[#parts + 1] = row.bars == 1 and "1 bar skill" or (row.bars .. " bar skills") end
    local other = row.skills - row.bars
    if other > 0 then parts[#parts + 1] = other == 1 and "1 other skill" or (other .. " other skills") end
    if #parts == 0 then return "no skills in the build" end
    return table.concat(parts, ", ")
end

local function DrawRows(rows, list, kind, y)
    for i, r in ipairs(rows) do
        local row = list[i]
        r.button:SetHidden(row == nil)
        r.info:SetHidden(row == nil)
        r.row = row
        if row then
            r.button:ClearAnchors()
            r.button:SetAnchor(TOPLEFT, win, TOPLEFT, 18, y)
            r.info:ClearAnchors()
            r.info:SetAnchor(TOPRIGHT, win, TOPRIGHT, -18, y + 4)
            local label = row.name
            if kind == "foreign" then label = label .. "  |c8A86B0(" .. A.ClassName(row.class) .. ")|r" end
            r.button:SetText(T().Pick(label, st.picks[kind][row.id] == true))
            r.button:SetEnabled(row.ok)
            if row.mastery then
                r.info:SetText("|cFF6B86pure " .. A.ClassName(row.class) .. " only|r")
                r.tip = "Class mastery works only on a pure " .. A.ClassName(row.class) .. " with all three of its own lines. It doesn't come along."
            elseif not row.ok then
                r.info:SetText("|cFF6B86not trained on this character|r")
                r.tip = "Train this line on this character first."
            else
                r.info:SetText(RowText(row))
                r.tip = kind == "foreign" and "Tick to bring this line. The game allows one line from each other class."
                    or "Tick to keep this line of your own class."
            end
            y = y + ROW_H
        end
    end
    return y
end

function A.LinesDraw()
    if not st then return end
    local f = st.facts
    local my = A.ClassName(GetUnitClassId("player"))
    local needF = NeedForeign(f)
    local needO = f.slots - needF
    local y = 60
    local text
    if f.classCount <= 1 and f.foreign[1] then
        local other = A.ClassName(f.foreign[1].class)
        text = zo_strformat("This build uses a class your character isn't part of. The game allows only one <<1>> line on a <<2>>, so we can only load one of the class lines, and you will lose any class mastery it may have. Pick the one to bring. Your <<2>> lines fill the other slots.", other, my)
    else
        text = zo_strformat("This build uses <<1>> classes your character isn't part of. We can only load <<2>> of the class lines, and you will lose any class mastery it may have. Pick the <<2>> to bring. Your <<3>> lines fill the other slots.",
            f.classCount, needF, my)
    end
    warning:SetText(text)
    warning:ClearAnchors()
    warning:SetAnchor(TOPLEFT, win, TOPLEFT, 18, y)
    y = y + warning:GetTextHeight() + 14
    local nF = CountOf(st.picks.foreign)
    foreignHead:SetText(needF == 1 and "Build lines (pick one)" or zo_strformat("Build lines (pick <<1>>)", needF))
    foreignHead:ClearAnchors()
    foreignHead:SetAnchor(TOPLEFT, win, TOPLEFT, 18, y)
    foreignCount:SetText(zo_strformat("<<1>> of <<2>> picked", nF, needF))
    foreignCount:SetColor((nF == needF and T().MUTED or T().WARN):UnpackRGBA())
    foreignCount:ClearAnchors()
    foreignCount:SetAnchor(TOPRIGHT, win, TOPRIGHT, -18, y + 4)
    y = DrawRows(foreignRows, f.foreign, "foreign", y + 32)
    local nO = CountOf(st.picks.own)
    ownHead:SetText(zo_strformat("Your <<1>> lines (pick <<2>>)", my, needO))
    ownHead:ClearAnchors()
    ownHead:SetAnchor(TOPLEFT, win, TOPLEFT, 18, y + 8)
    ownCount:SetText(zo_strformat("<<1>> of <<2>> picked", nO, needO))
    ownCount:SetColor((nO == needO and T().MUTED or T().WARN):UnpackRGBA())
    ownCount:ClearAnchors()
    ownCount:SetAnchor(TOPRIGHT, win, TOPRIGHT, -18, y + 12)
    y = DrawRows(ownRows, f.own, "own", y + 40)
    local want = {}
    for id in pairs(st.picks.foreign) do want[id] = true end
    for id in pairs(st.picks.own) do want[id] = true end
    summary:SetText(table.concat(A.LineReport(st.var.snap, want), "\n"))
    summary:ClearAnchors()
    summary:SetAnchor(TOPLEFT, win, TOPLEFT, 18, y + 12)
    y = y + 12 + summary:GetTextHeight() + 10
    tipText:SetText(zo_strformat("Tip: fill the empty bar slots with your own <<1>> skills, then press Save new. It saves as \"<<2>> - <<1>>\" under <<2>>, and loads without this question next time.", my, st.var.name))
    tipText:SetHidden(not A.IsSharedId(st.id))
    tipText:ClearAnchors()
    tipText:SetAnchor(TOPLEFT, win, TOPLEFT, 18, y)
    if not tipText:IsHidden() then y = y + tipText:GetTextHeight() + 10 end
    loadBtn:SetEnabled(nF == needF and nO == needO)
    win:SetHeight(y + 60)
end

local function Close()
    if win then win:SetHidden(true) end
    T().HideTip()
    st = nil
end

local function Build()
    if built then return end
    built = true
    win = FurysArmoryLines
    T().Window(win)
    win:SetDrawTier(DT_MEDIUM)
    T().CloseTip(win:GetNamedChild("Close"))
    warning = Label("FurysArmoryLinesWarning", T().FONT_BODY, T().WARN)
    warning:SetWidth(584)
    foreignHead = Label("FurysArmoryLinesForeignHead", T().FONT_HEADER, T().BLUE)
    foreignCount = Label("FurysArmoryLinesForeignCount", T().FONT_SMALL, T().MUTED)
    ownHead = Label("FurysArmoryLinesOwnHead", T().FONT_HEADER, T().BLUE)
    ownCount = Label("FurysArmoryLinesOwnCount", T().FONT_SMALL, T().MUTED)
    local function MakeRows(rows, kind, prefix)
        for i = 1, ROWS do
            local r = {}
            r.button = T().Button("FurysArmoryLines" .. prefix .. i, win, "", function() if r.row then Toggle(kind, r.row) end end,
                function() return r.tip end)
            r.button:SetDimensions(340, 28)
            r.info = Label("FurysArmoryLines" .. prefix .. "Info" .. i, T().FONT_SMALL, T().SUB)
            r.info:SetDimensions(236, 24)
            r.info:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
            r.info:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
            rows[i] = r
        end
    end
    MakeRows(foreignRows, "foreign", "Foreign")
    MakeRows(ownRows, "own", "Own")
    summary = Label("FurysArmoryLinesSummary", T().FONT_BODY, T().TEXT)
    summary:SetWidth(584)
    tipText = Label("FurysArmoryLinesTip", T().FONT_SMALL, T().MUTED)
    tipText:SetWidth(584)
    loadBtn = T().Button("FurysArmoryLinesLoad", win, "Load", function()
        if not st then return end
        local id, picks, go = st.id, st.picks, st.go
        A.linePicks = A.linePicks or {}
        A.linePicks[id] = picks
        Close()
        go()
    end, "Loads the build with the lines you picked.", "main")
    loadBtn:SetDimensions(120, 30)
    loadBtn:SetAnchor(BOTTOMLEFT, win, BOTTOMLEFT, 16, -14)
    local cancel = T().Button("FurysArmoryLinesCancel", win, "Cancel", Close, "Closes this window. Nothing changes.")
    cancel:SetDimensions(110, 30)
    cancel:SetAnchor(LEFT, loadBtn, RIGHT, 8, 0)
    T().SkinAll(win)
end

function A.HideLines() Close() end

-- Opens the pop-up for a build that needs a pick. go() runs the load once you press Load.
function A.ShowLines(id, var, facts, go)
    Build()
    st = { id = id, var = var, facts = facts, picks = A.DefaultPicks(facts), go = go }
    T().SetTitle(win, "Load " .. var.name, A.version)
    A.LinesDraw()
    win:SetHidden(false)
end
