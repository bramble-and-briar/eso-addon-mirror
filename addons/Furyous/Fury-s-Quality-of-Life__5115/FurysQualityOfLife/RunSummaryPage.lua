-- Run Scorecard: its window, what each line says, and the text to copy. The numbers come from RunSummary.lua.

local QOL = FurysQualityOfLife
local I = QOL.runInner
local NAME, MyKey, KeyOf, InInstance, ListenFight, ListenRun = I.NAME, I.MyKey, I.KeyOf, I.InInstance, I.ListenFight, I.ListenRun
local OnTrialComplete, OnActivityComplete, OnActivated = I.OnTrialComplete, I.OnActivityComplete, I.OnActivated

local SCENE = "FurysQualityOfLifeRunSummary"
local W, H = 900, 680
local win
local shownIndex = 1
local copyMode = false

-- The score card: rows of cells, shown with " · " between cells and copied with tabs
local function Hex(key) return "|c" .. QOL.Theme.HEX[key] end
local function Paint(key, text) return Hex(key) .. text .. "|r" end

local function Clock(ms) return ZO_FormatTimeMilliseconds(ms or 0, TIME_FORMAT_STYLE_COLONS, TIME_FORMAT_PRECISION_SECONDS) end
local function Pct(n) return tostring(zo_round(n)) .. "%" end
-- Shared damage and healing: other players' meters send whole thousands, so show k with one decimal
local function K(n)
    n = n or 0
    if n < 1000 then return tostring(zo_round(n)) end
    local k = zo_round(n / 100) / 10
    if k >= 1000 then return QOL.Theme.Short(n) end
    return (k == zo_floor(k) and tostring(zo_floor(k)) or tostring(k)) .. "k"
end

local function Who(key)
    local T = QOL.Theme
    if string.sub(key, 1, 1) == "@" then return T.Account(key) end
    return key
end

local function RunTitle(r)
    local parts = {}
    if r.diff and r.diff ~= DUNGEON_DIFFICULTY_NONE then
        parts[#parts + 1] = GetString("SI_DUNGEONDIFFICULTY", r.diff)
    end
    parts[#parts + 1] = r.zone or ""
    return table.concat(parts, " ") .. " · " .. QOL.Theme.DateTime(r.started)
end

-- The people with a damage average, highest first, and the total of their averages.
local function Ranked(r, field, msField)
    local list, total = {}, 0
    for key, p in pairs(r.people) do
        if p[msField] > 0 then
            local avg = p[field] / p[msField]
            list[#list + 1] = { key = key, value = avg }
            total = total + avg
        end
    end
    table.sort(list, function(a, b) return a.value > b.value end)
    return list, total
end

local function SortedKeys(t)
    local keys = {}
    for key in pairs(t) do keys[#keys + 1] = key end
    table.sort(keys, function(a, b) return (t[a] or 0) > (t[b] or 0) end)
    return keys
end

-- Kills, then deaths.
local function AddKills(r, left, Add, Blank, S_)
    -- kills
    local kills, killTotal = SortedKeys(r.kills), 0
    for _, key in ipairs(kills) do killTotal = killTotal + r.kills[key] end
    Add(left, { zo_strformat(S_(SI_FURYSQUALITYOFLIFE_RUN_KILLS), killTotal) })
    for _, key in ipairs(kills) do Add(left, { Who(key), tostring(r.kills[key]) }, "sub") end
    Blank(left)

    -- deaths
    local deaths, deathTotal = SortedKeys(r.deaths), 0
    for _, key in ipairs(deaths) do deathTotal = deathTotal + r.deaths[key] end
    if deathTotal == 0 then
        Add(left, { S_(SI_FURYSQUALITYOFLIFE_RUN_FLAWLESS) }, "good")
    else
        Add(left, { zo_strformat(S_(SI_FURYSQUALITYOFLIFE_RUN_DEATHS), deathTotal) })
        for _, key in ipairs(deaths) do
            local where = {}
            for place, n in pairs(r.deathAt[key] or {}) do
                where[#where + 1] = (place == "" and S_(SI_FURYSQUALITYOFLIFE_RUN_BETWEEN_BOSSES) or place) .. " " .. n
            end
            table.sort(where)
            Add(left, { Who(key), tostring(r.deaths[key]), table.concat(where, ", ") }, "sub")
        end
    end
    Blank(left)
end

-- Damage and healing, each person with their share of the people who share.
local function AddGroupNumbers(r, left, Add, Blank, S_)
    -- damage and healing, each person with their share of the people who share
    local dps, dpsTotal = Ranked(r, "dpsW", "ms")
    if dps[1] then
        Add(left, { S_(SI_FURYSQUALITYOFLIFE_RUN_GROUP_DAMAGE) })
        for _, e in ipairs(dps) do
            Add(left, { Who(e.key), zo_strformat(S_(SI_FURYSQUALITYOFLIFE_RUN_DPS), K(e.value)),
                        dpsTotal > 0 and Pct(e.value * 100 / dpsTotal) or "" }, "sub")
        end
        for key in pairs(r.members or {}) do
            if not r.people[key] or r.people[key].ms == 0 then
                Add(left, { Who(key), S_(SI_FURYSQUALITYOFLIFE_RUN_NOT_SHARING) }, "sub")
            end
        end
        if #dps > 1 then Add(left, { S_(SI_FURYSQUALITYOFLIFE_RUN_SHARE_NOTE) }, "note") end
        Blank(left)
    end
    local hps, hpsTotal = Ranked(r, "hpsW", "hpsMs")
    if hps[1] then
        Add(left, { S_(SI_FURYSQUALITYOFLIFE_RUN_GROUP_HEALING) })
        for _, e in ipairs(hps) do
            Add(left, { Who(e.key), zo_strformat(S_(SI_FURYSQUALITYOFLIFE_RUN_HPS), K(e.value)),
                        hpsTotal > 0 and Pct(e.value * 100 / hpsTotal) or "" }, "sub")
        end
        Blank(left)
    end
end

-- Your own numbers.
local function AddOwnNumbers(r, left, Add, S_)
    -- your own numbers
    local me = r.me
    Add(left, { S_(SI_FURYSQUALITYOFLIFE_RUN_YOUR_NUMBERS) })
    Add(left, { zo_strformat(S_(SI_FURYSQUALITYOFLIFE_RUN_DAMAGE_DONE), QOL.Theme.Short(me.dmg)) }, "sub")
    if me.big > 0 then
        Add(left,
            { zo_strformat(S_(SI_FURYSQUALITYOFLIFE_RUN_BIGGEST_HIT), QOL.Theme.Num(me.big), zo_strformat(SI_ABILITY_NAME, me.bigName)) },
            "sub")
    end
    if me.hits > 0 then
        Add(left, { zo_strformat(S_(SI_FURYSQUALITYOFLIFE_RUN_CRITS), Pct(me.crits * 100 / me.hits)) }, "sub")
    end
    Add(left, { zo_strformat(S_(SI_FURYSQUALITYOFLIFE_RUN_TAKEN), QOL.Theme.Short(me.taken),
                me.takenHits > 0 and Pct(me.blocked * 100 / me.takenHits) or Pct(0)) }, "sub")
    Add(left, { zo_strformat(S_(SI_FURYSQUALITYOFLIFE_RUN_TIME_DEAD), Clock(me.deadMs)) }, "sub")
    if r.xp > 0 then
        Add(left, { zo_strformat(S_(SI_FURYSQUALITYOFLIFE_RUN_XP), QOL.Theme.Num(r.xp)) }, "sub")
    end
    if r.cp > 0 then Add(left, { zo_strformat(S_(SI_FURYSQUALITYOFLIFE_RUN_CP), r.cp) }, "sub") end
end

-- rows: { head = true } section heading, { cells = {...}, sub = true } indented line
local function Build(r)
    local left, right = {}, {}
    local function Add(list, cells, kind) list[#list + 1] = { cells = cells, kind = kind } end
    local function Blank(list) list[#list + 1] = { cells = {}, kind = "blank" } end
    local function S_(id) return GetString(id) end
    AddKills(r, left, Add, Blank, S_)
    AddGroupNumbers(r, left, Add, Blank, S_)
    AddOwnNumbers(r, left, Add, S_)

    -- boss fights
    if not r.bosses[1] then Add(right, { S_(SI_FURYSQUALITYOFLIFE_RUN_NO_BOSSES) }, "note") end
    for _, b in ipairs(r.bosses) do
        local head = { b.name }
        local tries = 0
        for _, other in ipairs(r.bosses) do   -- lean-ok: counts the tries at this boss, searches for nothing
            if other.name == b.name then tries = tries + 1 end
        end
        if tries > 1 then head[#head + 1] = zo_strformat(S_(SI_FURYSQUALITYOFLIFE_RUN_ATTEMPT), b.attempt) end
        -- a wipe only when everyone was dead at once. The kill message can be missed: a boss that got
        -- to 0% without a wipe is shown as a kill. Only shown: b.killed stays as saved, so a boss that
        -- vanishes for a phase still carries on as the same attempt.
        local killed = b.killed or (not b.wiped and b.left == 0)
        if b.wiped then head[#head + 1] = S_(SI_FURYSQUALITYOFLIFE_RUN_WIPE) end
        head[#head + 1] = Clock(b.ms)
        Add(right, head, "boss")
        -- With Fury's Tank, Healer or DPS Toolset installed, a button to their report of this fight
        if b.at and LibFury.Roles and LibFury.Roles.OpenFight
            and (rawget(_G, "FurysTankTools") or rawget(_G, "FurysHealerToolset") or rawget(_G, "FurysDPSToolset")) then
            right[#right + 1] = { cells = { S_(SI_FURYSQUALITYOFLIFE_RUN_OPEN_FIGHT) }, kind = "link",
                                  at = b.at, seconds = zo_round(b.ms / 1000) }
        end
        -- no share here: each player's DPS counts only their own time on the boss, so it is no share of the damage
        local keys = {}
        for key in pairs(b.people) do keys[#keys + 1] = key end
        table.sort(keys, function(a, c) return b.people[a] > b.people[c] end)
        for _, key in ipairs(keys) do
            Add(right, { Who(key), zo_strformat(S_(SI_FURYSQUALITYOFLIFE_RUN_DPS), K(b.people[key])) }, "sub")
        end
        if killed and b.share then
            Add(right, { zo_strformat(S_(SI_FURYSQUALITYOFLIFE_RUN_BOSS_SHARE), Pct(b.share)) }, "sub")
        elseif not killed then
            Add(right, { zo_strformat(S_(SI_FURYSQUALITYOFLIFE_RUN_BOSS_LEFT), Pct(b.left)) }, "sub")
        end
        local dead = {}
        for key, n in pairs(b.deaths) do dead[#dead + 1] = Who(key) .. " " .. n end
        table.sort(dead)
        if dead[1] then
            Add(right, { zo_strformat(S_(SI_FURYSQUALITYOFLIFE_RUN_DEATHS), table.concat(dead, ", ")) })
        else
            Add(right, { S_(SI_FURYSQUALITYOFLIFE_RUN_FLAWLESS) }, "good")
        end
        Blank(right)
    end
    if r.bosses[1] then Add(right, { S_(SI_FURYSQUALITYOFLIFE_RUN_BOSS_NOTE) }, "note") end
    return left, right
end

local function Strip(r)
    local shared, members = 0, 0
    for _ in pairs(r.sharing) do shared = shared + 1 end
    for _ in pairs(r.members or {}) do members = members + 1 end
    members = zo_max(members, shared)
    local deaths = 0
    for _, n in pairs(r.deaths) do deaths = deaths + n end
    local cells = {
        zo_strformat(GetString(SI_FURYSQUALITYOFLIFE_RUN_COMPLETION_TIME), Clock(r.durMs)),
        zo_strformat(GetString(SI_FURYSQUALITYOFLIFE_RUN_FIGHT_TIME), Clock(r.fightMs)),
        zo_strformat(GetString(SI_FURYSQUALITYOFLIFE_RUN_DEATHS), deaths),
    }
    if members > 1 then
        cells[#cells + 1] = zo_strformat(GetString(SI_FURYSQUALITYOFLIFE_RUN_SHARING), shared, members)
    end
    if r.score then
        cells[#cells + 1] = zo_strformat(GetString(SI_FURYSQUALITYOFLIFE_RUN_SCORE), QOL.Theme.Num(r.score))
    end
    if r.vitalityMax and r.vitalityMax > 0 then
        cells[#cells + 1] = zo_strformat(GetString(SI_FURYSQUALITYOFLIFE_RUN_VITALITY), r.vitality or 0, r.vitalityMax)
    end
    return cells
end

local KIND_COLOR = { sub = "SUB", note = "MUTED", good = "GOOD", boss = "TEXT" }

local function Show(rows)
    local out = {}
    for _, row in ipairs(rows) do
        if row.kind == "blank" then
            out[#out + 1] = ""
        else
            local text = table.concat(row.cells, " · ")
            if row.kind == "sub" then
                text = "      " .. Paint("SUB", text)
            else
                text = Paint(KIND_COLOR[row.kind] or "TEXT", text)
            end
            out[#out + 1] = text
        end
    end
    return table.concat(out, "\n")
end

local function CopyText(r, left, right)
    local out = { RunTitle(r), table.concat(Strip(r), "\t"), "", GetString(SI_FURYSQUALITYOFLIFE_RUN_WHOLE_RUN) }
    local function Rows(rows)
        for _, row in ipairs(rows) do
            if row.kind ~= "blank" and row.kind ~= "link" then
                out[#out + 1] = (row.kind == "sub" and "\t" or "") .. table.concat(row.cells, "\t")
            end
        end
    end
    Rows(left)
    out[#out + 1] = ""
    out[#out + 1] = GetString(SI_FURYSQUALITYOFLIFE_RUN_BOSS_FIGHTS)
    Rows(right)
    return table.concat(out, "\n")
end

-- The window
local function Label(name, parent, font, color)
    local label = WINDOW_MANAGER:CreateControl(name, parent, CT_LABEL)
    label:SetFont(QOL.Theme.Font(font))
    label:SetColor(color:UnpackRGBA())
    return label
end

local Fill

local MIN_W, MIN_H, MAX_W, MAX_H = 640, 420, 2400, 1600

-- The two columns share the window's width without the scroll bar (each label wraps to its column).
local function LayoutColumns()
    local colW = zo_floor((win.top:GetWidth() - 32 - 40 - ZO_SCROLL_BAR_WIDTH) / 2)
    win.left:SetWidth(colW)
    for _, label in ipairs(win.right) do label:SetWidth(colW) end
    win.rightHead:ClearAnchors()
    win.rightHead:SetAnchor(TOPLEFT, win.scroll:GetNamedChild("ScrollChild"), TOPLEFT, colW + 36, 0)
end

local function SavePlace()
    local top = win.top
    I.S.runWinW, I.S.runWinH = zo_round(top:GetWidth()), zo_round(top:GetHeight())
    I.S.runWinX, I.S.runWinY = zo_round(top:GetLeft()), zo_round(top:GetTop())
end

local function OpenReport(button)
    local row = button.furyFight
    if not LibFury.Roles.OpenFight(row.at, row.seconds) then
        QOL.Theme.Chat(GetString(SI_FURYSQUALITYOFLIFE_RUN_NO_FIGHT))
    end
end

-- "Open this fight's report" is a button, so the boss column is pieces of text with a button between
-- them. Pieces and buttons are made when first needed and used again.
local BUTTON_IN, BUTTON_GAP = 24, 4
local function FillRight(rows)
    local T = QOL.Theme
    local child = win.scroll:GetNamedChild("ScrollChild")
    local width = win.left:GetWidth()
    local count, piece = 0, {}
    local function EndPiece()
        count = count + 1
        local label = win.right[count]
        if not label then
            label = Label(NAME .. "Right" .. count, child, T.FONT_BODY, T.TEXT)
            if count == 1 then
                label:SetAnchor(TOPLEFT, win.rightHead, BOTTOMLEFT, 0, 8)
            else
                label:SetAnchor(TOPLEFT, win.open[count - 1], BOTTOMLEFT, -BUTTON_IN, BUTTON_GAP)
            end
            win.right[count] = label
        end
        label:SetWidth(width)
        label:SetText(Show(piece))
        label:SetHidden(false)
        piece = {}
    end
    for _, row in ipairs(rows) do
        if row.kind == "link" then
            EndPiece()
            local button = win.open[count]
            if not button then
                button = T.Button(NAME .. "Open" .. count, child, row.cells[1], OpenReport,
                    GetString(SI_FURYSQUALITYOFLIFE_RUN_OPEN_FIGHT_TIP))
                T.FitButton(button)
                button:SetAnchor(TOPLEFT, win.right[count], BOTTOMLEFT, BUTTON_IN, BUTTON_GAP)
                win.open[count] = button
            end
            button.furyFight = row
            button:SetHidden(false)
        else
            piece[#piece + 1] = row
        end
    end
    EndPiece()
    -- left over from a run with more boss fights: emptied too, so they add nothing to the scroll height
    for i = count + 1, #win.right do
        win.right[i]:SetText("")
        win.right[i]:SetHidden(true)
    end
    for i = count, #win.open do win.open[i]:SetHidden(true) end
end

local function SetCopyMode(on)
    copyMode = on
    win.scroll:SetHidden(on)
    win.boxBg:SetHidden(not on)
    win.copy:SetText(on and GetString(SI_FURYSQUALITYOFLIFE_RUN_BACK) or GetString(SI_LIBFURY_W_COPY))
    QOL.Theme.FitButton(win.copy)
    if on then
        win.box:TakeFocus()
        win.box:SelectAll()
    else
        win.box:LoseFocus()
    end
end

-- The other Fury addons' icons in the title bar, like every Fury window: only as many as leave room for the version
-- when the window is at its smallest.
local function AddIcons(top, close)
    local version = top.furyTitle.versionLabel:GetTextWidth()
    QOL.Theme.TitleIcons(top, close, nil, top:GetWidth() - MIN_W + version)
end

local function Make()
    if win then return end
    local T = QOL.Theme
    win = {}
    local top = WINDOW_MANAGER:CreateTopLevelWindow(NAME)
    win.top = top
    -- Resizable: drag any edge or corner; size and place are remembered.
    top:SetDimensionConstraints(MIN_W, MIN_H, MAX_W, MAX_H)
    top:SetDimensions(I.S.runWinW or W, I.S.runWinH or H)
    if I.S.runWinX then
        top:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, I.S.runWinX, I.S.runWinY)
    else
        top:SetAnchor(CENTER, GuiRoot, CENTER, 0, 0)
    end
    top:SetMouseEnabled(true)
    top:SetMovable(true)
    top:SetClampedToScreen(true)
    top:SetResizeHandleSize(8)
    top:SetHandler("OnMoveStop", SavePlace)
    top:SetHandler("OnResizeStop", function()
        SavePlace()
        LayoutColumns()
    end)
    top:SetHidden(true)
    WINDOW_MANAGER:CreateControl(NAME .. "Bg", top, CT_BACKDROP):SetAnchorFill(top)
    local title = Label(NAME .. "Title", top, T.FONT_TITLE, T.TEXT)
    title:SetAnchor(TOPLEFT, top, TOPLEFT, 20, 12)
    local close = WINDOW_MANAGER:CreateControlFromVirtual(NAME .. "Close", top, "ZO_CloseButton")
    close:SetAnchor(TOPRIGHT, top, TOPRIGHT, -12, 12)
    close:SetHandler("OnClicked", function() SCENE_MANAGER:Hide(SCENE) end)
    T.CloseTip(close)
    T.Window(top)
    T.SetTitle(top, GetString(SI_FURYSQUALITYOFLIFE_RUN_SUMMARY_TITLE), QOL.version)
    T.NotMain(top)   -- a side window, not a main window (One window at a time)
    AddIcons(top, close)

    win.drop = T.DropDown(NAME .. "Run", top)
    win.drop:SetAnchor(TOPLEFT, top, TOPLEFT, 16, 62)
    win.kept = Label(NAME .. "Kept", top, T.FONT_SMALL, T.MUTED)
    win.kept:SetAnchor(LEFT, win.drop, RIGHT, 12, 0)
    win.copy = T.Button(NAME .. "Copy", top, GetString(SI_LIBFURY_W_COPY), function() SetCopyMode(not copyMode) end,
        function() return copyMode and GetString(SI_FURYSQUALITYOFLIFE_RUN_BACK_TIP) or GetString(SI_FURYSQUALITYOFLIFE_RUN_COPY_TIP) end)
    win.copy:SetAnchor(TOPRIGHT, top, TOPRIGHT, -16, 62)

    win.strip = Label(NAME .. "Strip", top, T.FONT_BODY, T.TEXT)
    win.strip:SetAnchor(TOPLEFT, top, TOPLEFT, 20, 104)
    win.strip:SetAnchor(TOPRIGHT, top, TOPRIGHT, -20, 104)

    local scroll = WINDOW_MANAGER:CreateControlFromVirtual(NAME .. "Scroll", top, "ZO_ScrollContainer")
    scroll:SetAnchor(TOPLEFT, win.strip, BOTTOMLEFT, -4, 12)   -- the strip can take two lines or more
    scroll:SetAnchor(BOTTOMRIGHT, top, BOTTOMRIGHT, -16, -16)
    win.scroll = scroll
    local child = scroll:GetNamedChild("ScrollChild")
    win.leftHead = Label(NAME .. "LeftHead", child, T.FONT_SECTION, T.BLUE)
    win.leftHead:SetAnchor(TOPLEFT, child, TOPLEFT, 4, 0)
    win.leftHead:SetText(GetString(SI_FURYSQUALITYOFLIFE_RUN_WHOLE_RUN))
    win.left = Label(NAME .. "Left", child, T.FONT_BODY, T.TEXT)
    win.left:SetAnchor(TOPLEFT, win.leftHead, BOTTOMLEFT, 0, 8)
    win.rightHead = Label(NAME .. "RightHead", child, T.FONT_SECTION, T.BLUE)
    win.rightHead:SetText(GetString(SI_FURYSQUALITYOFLIFE_RUN_BOSS_FIGHTS))
    win.right, win.open = {}, {}   -- the boss column's text pieces and the report buttons between them (FillRight)
    LayoutColumns()

    local boxBg = WINDOW_MANAGER:CreateControlFromVirtual(NAME .. "BoxBg", top, "ZO_MultiLineEditBackdrop_Keyboard")
    boxBg:SetAnchor(TOPLEFT, win.strip, BOTTOMLEFT, -4, 12)
    boxBg:SetAnchor(BOTTOMRIGHT, top, BOTTOMRIGHT, -16, -16)
    boxBg:SetHidden(true)
    local box = WINDOW_MANAGER:CreateControlFromVirtual(NAME .. "Box", boxBg, "ZO_DefaultEditMultiLineForBackdrop")
    box:SetFont(T.Font(T.FONT_SMALL))
    box:SetMultiLine(true)
    box:SetNewLineEnabled(true)
    box:SetMaxInputChars(20000)
    T.SkinEdit(boxBg, box)
    win.boxBg, win.box = boxBg, box

    local fragment = ZO_SimpleSceneFragment:New(top)
    fragment:RegisterCallback("StateChange", function(_, newState)
        if newState == SCENE_FRAGMENT_HIDDEN then
            if copyMode then SetCopyMode(false) end
            T.HideTip()
        end
    end)
    local scene = ZO_Scene:New(SCENE, SCENE_MANAGER)
    scene:AddFragmentGroup(FRAGMENT_GROUP.MOUSE_DRIVEN_UI_WINDOW)
    scene:AddFragment(fragment)
end

Fill = function()
    local T = QOL.Theme
    local r = I.S.runs[shownIndex]
    if not r then return end
    local choices = {}
    for i, each in ipairs(I.S.runs) do choices[i] = { id = i, label = RunTitle(each) } end
    T.SetDrop(win.drop, { prefix = GetString(SI_FURYSQUALITYOFLIFE_RUN_RUN_PREFIX), choices = choices, value = shownIndex, allId = false,
        tip = GetString(SI_FURYSQUALITYOFLIFE_RUN_PICK_TIP),
        onPick = function(id)
            shownIndex = id
            if copyMode then SetCopyMode(false) end
            Fill()
        end })
    win.kept:SetText(zo_strformat(GetString(SI_FURYSQUALITYOFLIFE_RUN_KEPT), #I.S.runs, I.S.runKeep))
    win.strip:SetText(table.concat(Strip(r), "      "))
    local left, right = Build(r)
    win.left:SetText(Show(left))
    FillRight(right)
    win.box:SetText(CopyText(r, left, right))
    ZO_Scroll_ResetToTop(win.scroll)
end

function I.ShowRun(index)
    if not I.S.runs[index] then
        QOL.Msg(GetString(SI_FURYSQUALITYOFLIFE_RUN_NONE))
        return
    end
    if IsUnitInCombat("player") then
        -- never mid-fight: it opens when this fight is over
        EVENT_MANAGER:RegisterForEvent(NAME .. "Wait", EVENT_PLAYER_COMBAT_STATE, function(_, inCombat)
            if inCombat then return end
            EVENT_MANAGER:UnregisterForEvent(NAME .. "Wait", EVENT_PLAYER_COMBAT_STATE)
            I.ShowRun(index)
        end)
        return
    end
    Make()
    shownIndex = index
    if copyMode then SetCopyMode(false) end
    Fill()
    SCENE_MANAGER:Show(SCENE)
end

-- Commands, key, settings
function QOL.ToggleRunSummary()
    if not I.S.runSummary then
        QOL.Msg(GetString(SI_FURYSQUALITYOFLIFE_RUN_OFF))
        return
    end
    if win and SCENE_MANAGER:IsShowing(SCENE) then
        SCENE_MANAGER:Hide(SCENE)
        return
    end
    I.ShowRun(1)
end

-- Settings slider: drops the oldest kept runs past the new limit.
function QOL.TrimRuns()
    I.S = QOL.SV()
    I.S.runs = I.S.runs or {}
    while #I.S.runs > I.S.runKeep do table.remove(I.S.runs) end
    if win and not win.top:IsHidden() then
        shownIndex = zo_min(shownIndex, zo_max(#I.S.runs, 1))
        Fill()
    end
end

-- Who is in the group: kept on the run so "not sharing" can name them.
local function NoteMembers()
    if not I.run then return end
    I.run.members = I.run.members or {}
    if IsUnitGrouped("player") then
        for i = 1, GetGroupSize() do
            local tag = GetGroupUnitTagByIndex(i)
            if tag and DoesUnitExist(tag) then I.run.members[KeyOf(tag)] = true end
        end
    else
        I.run.members[MyKey()] = true
    end
end

function QOL.RefreshRunSummary()
    I.S = QOL.SV()
    I.S.runs = I.S.runs or {}
    EVENT_MANAGER:UnregisterForEvent(NAME .. "Zone", EVENT_PLAYER_ACTIVATED)
    EVENT_MANAGER:UnregisterForEvent(NAME .. "Zone", EVENT_RAID_TRIAL_COMPLETE)
    EVENT_MANAGER:UnregisterForEvent(NAME .. "Zone", EVENT_ACTIVITY_FINDER_ACTIVITY_COMPLETE)
    EVENT_MANAGER:UnregisterForEvent(NAME .. "Zone", EVENT_GROUP_MEMBER_JOINED)
    while #I.S.runs > I.S.runKeep do table.remove(I.S.runs) end
    if not I.S.runSummary then
        -- turned off: the run in progress is dropped, nothing pops up
        EVENT_MANAGER:UnregisterForUpdate(NAME .. "Settle")
        EVENT_MANAGER:UnregisterForUpdate(NAME .. "End")
        I.fight, I.run = nil, nil
        I.S.runNow = nil
        ListenFight(false)
        ListenRun(false)
        return
    end
    EVENT_MANAGER:RegisterForEvent(NAME .. "Zone", EVENT_PLAYER_ACTIVATED, function()
        OnActivated()
        NoteMembers()
    end)
    EVENT_MANAGER:RegisterForEvent(NAME .. "Zone", EVENT_RAID_TRIAL_COMPLETE, OnTrialComplete)
    EVENT_MANAGER:RegisterForEvent(NAME .. "Zone", EVENT_ACTIVITY_FINDER_ACTIVITY_COMPLETE, OnActivityComplete)
    EVENT_MANAGER:RegisterForEvent(NAME .. "Zone", EVENT_GROUP_MEMBER_JOINED, NoteMembers)
    OnActivated()
    NoteMembers()
end

function QOL.InitRunSummary()
    I.S = QOL.SV()
    if I.S.runSummary then QOL.RefreshRunSummary() end
end

-- /fqol rundebug: what the run in progress has so far.
function QOL.RunSummaryDebug()
    if not I.run then
        QOL.Msg("Run Scorecard: no run in progress (inside an instance: " .. tostring(InInstance()) .. ").")
        return
    end
    local people, bosses = 0, #I.run.bosses
    for _ in pairs(I.run.people) do people = people + 1 end
    QOL.Msg(string.format("Run Scorecard: %s, fight %d s, %d people with damage, %d boss fights, my damage %d, LibGroupCombatStats " ..
        "%s, in fight %s.",
        I.run.zone, zo_floor(I.run.fightMs / 1000), people, bosses, I.run.me.dmg, tostring(I.lgcs ~= nil), tostring(I.fight ~= nil)))
end
