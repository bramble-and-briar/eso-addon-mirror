-- One HUD for Fury's Tank, Healer and DPS Toolset: every box works in every role, and each role ticks the
-- lines it shows. Hud.Add(piece) makes a box known; Roles.Hud(A, o) gives them all to a toolset.
-- The fields of a piece and of a line are in docs/CODE-NOTES.md.

local L = LibFury
local Roles, RoleBox = L.Roles, L.RoleBox
local Hud = { pieces = {}, byKey = {} }
Roles.Pieces = Hud

local ROLE_KEYS = { "tank", "healer", "dps" }
local HEADS = { tank = SI_LIBFURY_LINES_TANK, healer = SI_LIBFURY_LINES_HEALER, dps = SI_LIBFURY_LINES_DPS, group = SI_LIBFURY_SHARED }
local PAD, ROW_H, TITLE_H, WIDTH, STRIP_GAP = 10, 20, 22, 260, 18

function Hud.Add(piece)
    Hud.pieces[#Hud.pieces + 1] = piece
    Hud.byKey[piece.key] = piece
    piece.lineByKey = {}
    for _, line in ipairs(piece.lines or {}) do piece.lineByKey[line.key] = line end
    return piece
end

-- A name or tip in a piece: a text id, a text, or a function that gives one.
function Hud.Text(text)
    if type(text) == "function" then text = text() end
    if type(text) == "number" then return GetString(text) end
    return text
end

-- The outline: a soft glow around a box in the color of its role, off until the player turns it on. Saved in
-- L.sv.glow = { roles = { tank = true }, tank, healer, dps } (colors as { r, g, b }; on = every role, before 24.07).
local GLOW = { tank = { 0.24, 0.55, 1 }, healer = { 0.21, 0.79, 0.42 }, dps = { 0.94, 0.27, 0.31 } }
local GLOW_OUT, GLOW_ALPHA, GLOW_LINE = 16, 0.5, 2
Hud.GLOW = GLOW
local glowChanges = 0          -- counts them, so a box that is drawn often does nothing until there is one

function Hud.GlowColor(role)
    local saved = L.sv.glow and L.sv.glow[role]
    return unpack(saved or GLOW[role])
end
function Hud.GlowOn(role)
    local saved = L.sv.glow
    if not saved then return false end
    if saved.roles then return saved.roles[role] == true end
    return saved.on == true
end
function Hud.SetGlowOn(role, on)
    local roles = {}
    for _, key in ipairs(ROLE_KEYS) do roles[key] = Hud.GlowOn(key) or nil end
    roles[role] = on or nil
    Hud.SetGlow("roles", roles)
end
-- key: "roles", or a role with its color.
function Hud.SetGlow(key, value)
    L.sv.glow = L.sv.glow or {}
    L.sv.glow[key] = value
    glowChanges = glowChanges + 1
    Roles.Refresh()
end

-- Returns a function that shows it for a role ("tank", "healer", "dps": always the same one) or hides it (nil).
function RoleBox.Glow(T, name, box)
    local pieces, drawn = nil, nil
    -- Each piece: its two anchors on the box with their offsets, and how bright its four corners are.
    local function Build()
        pieces = {}
        local far, line, a = GLOW_OUT, GLOW_LINE, GLOW_ALPHA
        local function Piece(key, from, x1, y1, to, x2, y2, tl, tr, bl, br)
            local piece = T.Rect(name .. "Glow" .. key, box, T.TEXT, DL_BACKGROUND, 0)
            piece:SetAnchor(TOPLEFT, box, from, x1, y1)
            piece:SetAnchor(BOTTOMRIGHT, box, to, x2, y2)
            pieces[#pieces + 1] = { piece, tl, tr, bl, br }
        end
        Piece("Top", TOPLEFT, 0, -far, TOPRIGHT, 0, 0, 0, 0, a, a)
        Piece("Bottom", BOTTOMLEFT, 0, 0, BOTTOMRIGHT, 0, far, a, a, 0, 0)
        Piece("Left", TOPLEFT, -far, 0, BOTTOMLEFT, 0, 0, 0, a, 0, a)
        Piece("Right", TOPRIGHT, 0, 0, BOTTOMRIGHT, far, 0, a, 0, a, 0)
        Piece("TopLeft", TOPLEFT, -far, -far, TOPLEFT, 0, 0, 0, 0, 0, a)
        Piece("TopRight", TOPRIGHT, 0, -far, TOPRIGHT, far, 0, 0, 0, a, 0)
        Piece("BottomLeft", BOTTOMLEFT, -far, 0, BOTTOMLEFT, 0, far, 0, a, 0, 0)
        Piece("BottomRight", BOTTOMRIGHT, 0, 0, BOTTOMRIGHT, far, far, a, 0, 0, 0)
        Piece("LineTop", TOPLEFT, 0, -line, TOPRIGHT, 0, 0, 1, 1, 1, 1)
        Piece("LineBottom", BOTTOMLEFT, 0, 0, BOTTOMRIGHT, 0, line, 1, 1, 1, 1)
        Piece("LineLeft", TOPLEFT, -line, -line, BOTTOMLEFT, 0, line, 1, 1, 1, 1)
        Piece("LineRight", TOPRIGHT, 0, -line, BOTTOMRIGHT, line, line, 1, 1, 1, 1)
    end
    return function(role)
        if drawn == glowChanges or not (role or pieces) then return end
        drawn = glowChanges
        if not pieces then Build() end
        for _, piece in ipairs(pieces) do piece[1]:SetHidden(role == nil) end
        if not role then return end
        local r, g, b = Hud.GlowColor(role)
        for _, piece in ipairs(pieces) do T.Corners(piece[1], ZO_ColorDef:New(r, g, b, 1), unpack(piece, 2)) end
    end
end

-- The bars behind the rows of a box: made with the first share of a row, or ahead when the box had them before.
local function RowBars(T, b, name, rows, width, Top)
    local function Place(i)
        local bar = rows[i].bar
        if not bar then return end
        bar.back:ClearAnchors()
        bar.back:SetAnchor(TOPLEFT, b.box, TOPLEFT, PAD - 4, Top() + (i - 1) * ROW_H + 1)
    end
    local function New(row, i)
        row.bar = RoleBox.Bar(T, name .. "Bar" .. i, b.box, width - 2 * PAD + 8, ROW_H - 3)
        Place(i)
    end
    local Note = RoleBox.Ahead(name .. "Bars", function(i)
        local row = rows[i]
        if not row or row.bar then return end
        New(row, i)
        row.bar.SetHidden(true)
    end)
    return Place, function(row, i, share, color)
        if share and not row.bar then
            New(row, i)
            Note(i)
        end
        if not row.bar then return end
        row.bar.SetHidden(share == nil)
        if share then row.bar.Set(share, color) end
    end
end

-- The tip of a row, with its handlers from the first time it has one.
local function SetTip(T, row, tip)
    if row.tip == tip then return end
    local label = row.name.label
    if tip and not label.libFuryTip then T.Tip(label, function() return Hud.Text(row.tip) end) end
    if (row.tip ~= nil) ~= (tip ~= nil) then label:SetMouseEnabled(tip ~= nil) end
    row.tip = tip
end

-- How the rows of a box are made, placed and hidden.
local function AddRowParts(T, b, name, rows, width, Top, P)
    local PlaceBar
    -- In a column the name ends where the value begins; in a strip the rows stand side by side.
    local function PlaceRow(i)
        PlaceBar(i)
        local row, before = rows[i], rows[i - 1]
        local name, info = row.name.label, row.info.label
        name:ClearAnchors()
        info:ClearAnchors()
        if P.strip then
            if before then
                name:SetAnchor(TOPLEFT, before.info.label, TOPRIGHT, STRIP_GAP, 0)
            else
                name:SetAnchor(TOPLEFT, b.box, TOPLEFT, PAD, PAD)
            end
            return info:SetAnchor(TOPLEFT, name, TOPRIGHT, 6, 0)
        end
        local y = Top() + (i - 1) * ROW_H
        info:SetAnchor(TOPRIGHT, b.box, TOPRIGHT, -PAD, y)
        name:SetAnchor(TOPLEFT, b.box, TOPLEFT, PAD, y)
        name:SetAnchor(TOPRIGHT, info, TOPLEFT, -6, 0)
    end
    local function New(i)
        local row = {}
        for _, part in ipairs({ "name", "info" }) do
            local label = RoleBox.Label(T, name .. part .. i, b.box, 15, T.SUB, part == "info" and TEXT_ALIGN_RIGHT or nil)
            label:SetHeight(ROW_H)
            label:SetMaxLineCount(1)
            label:SetDrawLayer(DL_TEXT)
            row[part] = { label = label }
        end
        rows[i] = row
        PlaceRow(i)
        return row
    end
    local function Set(part, text, color)
        if part.text ~= text then
            part.text = text
            part.label:SetText(text)
        end
        if part.color == color then return end
        part.color = color
        T.Paint(part.label, color)
    end
    local function Hide(row, hidden)
        if row.hidden == hidden then return end
        row.hidden = hidden
        row.name.label:SetHidden(hidden)
        row.info.label:SetHidden(hidden)
        if hidden and row.bar then row.bar.SetHidden(true) end
    end
    local NoteRows = RoleBox.Ahead(name, function(i)
        if not rows[i] then Hide(New(i), true) end
    end)
    PlaceBar, P.SetBar = RowBars(T, b, name, rows, width, Top)

    P.PlaceRow, P.New, P.Set, P.Hide, P.NoteRows = PlaceRow, New, Set, Hide, NoteRows
end

-- Rows: the look every box shares
-- A title, then rows: a dim name, a value on the right, and a bar behind them when a share is known.
-- o: title, width. Only what changed is sent to the game.
function RoleBox.Rows(T, b, name, o)
    local P = {}
    local R, rows, count = {}, {}, 0
    local width = o.width or WIDTH
    P.strip = false
    local title, shownTitle
    if o.title then
        title, shownTitle = RoleBox.Label(T, name .. "Title", b.box, 16, T.BLUE), o.title
        title:SetAnchor(TOPLEFT, b.box, TOPLEFT, PAD, PAD - 3)
        title:SetText(o.title)
    end
    local function Top() return title and not P.strip and PAD + TITLE_H or PAD end
    AddRowParts(T, b, name, rows, width, Top, P)

    function R.Title(text)
        if shownTitle == text then return end
        shownTitle = text
        title:SetText(text)
    end
    function R.Strip(on)
        if P.strip == on then return end
        P.strip = on
        if title then title:SetHidden(on) end
        for i = 1, #rows do P.PlaceRow(i) end
    end
    function R.Begin() count = 0 end
    function R.Count() return count end

    -- look (all optional): color of the value, nameColor, share and barColor of the bar, tip.
    local NONE = {}
    function R.Add(text, info, look)
        look = look or NONE
        count = count + 1
        local row = rows[count] or P.New(count)
        P.NoteRows(count)
        P.Set(row.name, text, look.nameColor or T.SUB)
        P.Set(row.info, info or "", look.color or T.GOOD)
        SetTip(T, row, look.tip)
        P.SetBar(row, count, look.share, look.barColor or T.SELECT)
        P.Hide(row, false)
        return row
    end
    -- A small heading between rows.
    function R.Head(text) return R.Add(text, nil, { nameColor = T.BLUE }) end

    local function Size()
        if not P.strip then return width, Top() + math.max(count, title and 0 or 1) * ROW_H + PAD - 2 end
        local sum = 2 * PAD - STRIP_GAP
        for i = 1, count do
            local name, info = rows[i].name, rows[i].info
            sum = sum + STRIP_GAP + 6 + T.TextWidth(name.label, name.text) + T.TextWidth(info.label, info.text)
        end
        return math.max(math.ceil(sum), 60), 2 * PAD + ROW_H
    end

    -- Hides the rows left over and sizes the box. shown = the box has something to say.
    local lastW, lastH
    function R.Done(shown)
        for i = count + 1, #rows do P.Hide(rows[i], true) end
        local w, h = Size()
        if w ~= lastW or h ~= lastH then
            lastW, lastH = w, h
            if b.Size then b.Size(w, h) else b.win:SetDimensions(w, h) end
        end
        b.Show(shown)
    end
    return R
end

-- The sounds a warning can play: the game's own, only the ones this game version has.
local SOUND_CHOICES = {
    { "DUEL_BOUNDARY_WARNING", SI_LIBFURY_W_DUEL_BOUNDARY_WARNING }, { "GENERAL_ALERT_ERROR", SI_LIBFURY_W_ERROR_ALERT },
    { "ABILITY_ULTIMATE_READY", SI_LIBFURY_W_ULTIMATE_READY }, { "DUEL_START", SI_LIBFURY_W_DUEL_START },
    { "NEW_NOTIFICATION", SI_LIBFURY_W_NEW_NOTIFICATION }, { "NEW_MAIL", SI_LIBFURY_W_NEW_MAIL },
    { "CHAMPION_POINTS_COMMITTED", SI_LIBFURY_W_CHAMPION_POINTS_COMMITTED }, { "LEVEL_UP", SI_LIBFURY_W_LEVEL_UP },
    { "QUEST_COMPLETED", SI_LIBFURY_W_QUEST_COMPLETED }, { "QUEST_ABANDONED", SI_LIBFURY_W_QUEST_ABANDONED },
    { "ACHIEVEMENT_AWARDED", SI_LIBFURY_W_ACHIEVEMENT }, { "BOOK_ACQUIRED", SI_LIBFURY_W_BOOK_FOUND },
    { "SKILL_GAINED", SI_LIBFURY_W_SKILL_GAINED }, { "LOCKPICKING_BREAK", SI_LIBFURY_W_LOCKPICK_BREAKS },
    { "LOCKPICKING_SUCCESS", SI_LIBFURY_W_LOCKPICK_OPENS }, { "JUSTICE_STATE_CHANGED", SI_LIBFURY_W_BOUNTY },
    { "ENLIGHTENED_STATE_GAINED", SI_LIBFURY_W_ENLIGHTENED }, { "RAID_TRIAL_COUNTER_UPDATE", SI_LIBFURY_W_TRIAL_SCORE },
    { "BATTLEGROUND_COUNTDOWN_FINISH", SI_LIBFURY_W_BATTLEGROUND_COUNTDOWN }, { "COUNTDOWN_TICK", SI_LIBFURY_W_COUNTDOWN_TICK },
    { "DEFAULT_CLICK", SI_LIBFURY_W_CLICK },
}
Hud.SOUND = "DUEL_BOUNDARY_WARNING"
Hud.GAME_SOUND, Hud.NO_SOUND = "ACTIVE_COMBAT_TIP_SHOWN", "none"
local AGAIN_MS = 120           -- between two plays of a sound that plays more than once

-- Names and keys for a drop-down. quiet = also "No sound" and the sound of the game's own tips.
function Hud.Sounds(quiet)
    local names, keys = {}, {}
    if quiet then
        names, keys = { GetString(SI_LIBFURY_NO_SOUND), GetString(SI_LIBFURY_TIP_SOUND) }, { Hud.NO_SOUND, Hud.GAME_SOUND }
    end
    for _, choice in ipairs(SOUND_CHOICES) do
        if SOUNDS[choice[1]] then names[#names + 1], keys[#keys + 1] = GetString(choice[2]), choice[1] end
    end
    return names, keys
end

function Hud.Play(key, times)
    if key == Hud.NO_SOUND then return end
    local sound = SOUNDS[key] or SOUNDS[Hud.SOUND]
    for i = 1, times or 1 do
        if i == 1 then PlaySound(sound) else zo_callLater(function() PlaySound(sound) end, (i - 1) * AGAIN_MS) end
    end
end

-- Lines: what a box can show, and the list each role ticks
-- Whose a line is for this role: nil = everyone's. A line can be the own one of two roles (role and also). late =
-- everyone's, but after the role's own.
local LATE = "late"
local function Owner(line, own)
    if line.role == own or line.also == own then return own end
    return line.late and LATE or line.role
end

-- The lines in the order of the list: everyone's, the role's own, everyone's late ones, then the other roles', the
-- group's last.
local function InOrder(lines, own)
    local list, heads = {}, {}
    local function Add(role)
        for _, line in ipairs(lines) do
            if Owner(line, own) == role then
                if #heads == 0 or heads[#heads].role ~= role then
                    heads[#heads + 1] = { role = role, at = #list + 1 }
                end
                list[#list + 1] = line
            end
        end
    end
    Add(nil)
    Add(own)
    Add(LATE)
    for _, role in ipairs(ROLE_KEYS) do
        if role ~= own then Add(role) end
    end
    Add("group")
    return list, heads
end

local function AddLines(A, o)
    local ordered = {}
    -- The piece's lines in the order of this role.
    function A.HudLines(key)
        ordered[key] = ordered[key] or InOrder(Hud.byKey[key].lines, o.key)
        return ordered[key]
    end
    function A.LineOn(key, line) return A.SV()[key .. "Lines"][line] == true end

    -- A list to tick, with a heading over each role's lines. lines = { { key, role, name }, ... }; option.Fill()
    -- after they changed.
    function A.TickList(field, lines, name, tip, disabled)
        local ordered = {}
        local function Ticked(saved)
            local list = {}
            for _, line in ipairs(ordered) do
                if saved[line.key] == true then list[#list + 1] = line.key end
            end
            return list
        end
        local option = A.Option(field, { type = "dropdown", name = name, tooltip = tip, disabled = disabled,
            multiSelect = true, multiSelectNames = true, multiSelectNoSelectionText = GetString(SI_LIBFURY_GEAR_NONE),
            default = function() return Ticked(A.defaults[field]) end,
            getFunc = function() return Ticked(A.SV()[field]) end,
            setFunc = function(list)
                local saved = A.SV()[field]
                for _, line in ipairs(ordered) do saved[line.key] = false end
                for _, line in ipairs(list) do
                    if saved[line] ~= nil then saved[line] = true end
                end
                A.RefreshAll()
            end })
        function option.Fill()
            local heads
            ordered, heads = InOrder(lines, o.key)
            local names, values, headAt = {}, {}, {}
            local many = #heads > 1
            for i, line in ipairs(ordered) do
                if many and heads[1] and heads[1].at == i then
                    local head = table.remove(heads, 1)
                    headAt[#names + 1] = true
                    names[#names + 1], values[#values + 1] = GetString(HEADS[head.role] or SI_LIBFURY_LINES_ALL), "#" .. tostring(head.role)
                end
                names[#names + 1], values[#values + 1] = Hud.Text(line.name), line.key
            end
            option.choices, option.choicesValues, option.choicesHeads = names, values, headAt
        end
        option.Fill()
        return option
    end

    -- "Lines for Tank": what a box shows in this role.
    function A.LinesOption(key, disabled)
        local role = Roles.Name(o.key)
        return A.TickList(key .. "Lines", Hud.byKey[key].lines, string.format(GetString(SI_LIBFURY_LINES_FOR), role),
            string.format(GetString(SI_LIBFURY_LINES_FOR_TIP), role), disabled)
    end

    -- Once every addon is loaded: the lists of the other roles go under this one, so each settings page
    -- has them all.
    function A.OtherLines()
        local fields = { "fightsLines" }
        for _, piece in ipairs(Hud.pieces) do fields[#fields + 1] = piece.lines and piece.key .. "Lines" end
        for _, field in ipairs(fields) do
            local mine = A.WalkOption(field)
            for _, box in ipairs(mine and A.settingsOptions or {}) do
                local at = ZO_IndexOfElementInNumericallyIndexedTable(box.controls or {}, mine)
                if at then Hud.AddOthers(A, box.controls, at, field) end
            end
        end
    end
end

-- "Defaults" on this settings page is about this toolset: the lists of the other roles stay as they are.
function Hud.AddOthers(A, controls, at, field)
    Roles.Each(function(other)
        local option = other ~= A and other.WalkOption(field)
        if not option then return end
        at = at + 1
        option = ZO_ShallowTableCopy(option)
        option.default = option.getFunc
        table.insert(controls, at, option)
    end)
end

-- What a new install ticks: the lines of piece.start for this role.
local function StartLines(piece, role)
    local ticked = {}
    for _, key in ipairs(piece.start and piece.start[role] or {}) do ticked[key] = true end
    return ticked
end

-- Saved settings from before the one HUD, for o.upgrade(sv). The old fields go away once they are moved.
-- moves = { [old field] = new field }.
function Roles.MoveFields(sv, moves)
    for old, new in pairs(moves) do
        if sv[old] ~= nil then sv[new], sv[old] = sv[old], nil end
    end
end
-- Old switches become the ticked lines of a box: moves = { [old field] = line }.
function Roles.FieldsToLines(sv, key, moves)
    local field, lines = key .. "Lines", nil
    for old, line in pairs(moves) do
        if sv[old] ~= nil then
            lines = lines or sv[field] or {}
            lines[line] = lines[line] or sv[old] == true
            sv[old] = nil
        end
    end
    if lines then sv[field] = lines end
end
-- A line that moved to another box, for one that was on. A box that was off comes on with that line alone.
function Roles.LineToBox(sv, from, to, line, only)
    local field = to .. "Lines"
    if not sv[to .. "On"] then
        sv[field] = {}
        for _, ending in ipairs({ "On", "CombatOnly", "Stay", only }) do sv[to .. ending] = sv[from .. ending] end
    end
    sv[field] = sv[field] or {}
    sv[field][line] = true
end

-- The parts of a toolset that can be on, A to Z: { saved field, name }.
function Roles.Parts()
    local parts = { { "fightsOn", GetString(SI_LIBFURY_FIGHTS) } }
    for _, piece in ipairs(Hud.pieces) do parts[#parts + 1] = { piece.key .. "On", GetString(piece.title) } end
    table.sort(parts, function(a, b) return a[2] < b[2] end)
    return parts
end

-- The boxes of one toolset
function Roles.Hud(A, o)
    AddLines(A, o)
    o.boxes = {}
    for _, piece in ipairs(Hud.pieces) do
        o.boxes[#o.boxes + 1] = piece.key
        local key = piece.key
        local start = { [key .. "X"] = piece.first[1], [key .. "Y"] = piece.first[2], [key .. "Corner"] = not piece.middle }
        if piece.lines then start[key .. "Lines"] = StartLines(piece, o.key) end
        for field, value in pairs(piece.defaults or {}) do start[field] = value end
        Roles.BoxDefaults(A, piece.key, start)
    end
    if A.defaults.boxBg == nil then A.defaults.boxBg = true end
end

-- What one box that is on needs: fn(part) for the box itself and for every line that is ticked.
local function EachNeed(piece, ticked, fn)
    for _, part in ipairs(piece.needs or {}) do fn(part) end
    for _, line in ipairs(piece.lines or {}) do
        for _, part in ipairs(ticked[line.key] and line.needs or {}) do fn(part) end
    end
end

-- What the boxes need from the shared fight counter: asked with every change and at every start of a fight.
local function Needs(A, o, Want)
    local sv = A.SV()
    if not sv or (o.quiet and o.quiet()) then return false end
    local any = false
    for _, piece in ipairs(Hud.pieces) do
        local key = piece.key
        local on = sv[key .. "On"] == true
        local now = on and A.RoleOk(key .. o.only)
        local function Need(part)
            any = true
            if now then Want(part, sv.missPercent) end
        end
        if on then EachNeed(piece, sv[key .. "Lines"], Need) end
    end
    return any
end

function Roles.HudParts(A, o)
    Roles.Now.User(function(Want) return Needs(A, o, Want) end)
    A.OnRefresh(Roles.Now.Refresh)

    -- A box of rows. Draw(R, now) adds them and returns true when there is something to show; Also(on, b)
    -- runs with every change of the settings; b is nil until the box is on in your role.
    function A.RowBox(piece, ms, Draw, Also)
        local key = piece.key
        local name = A.name .. "_Hud_" .. key
        local b, R
        A.LiveBox(key, ms, function()
            b = A.MakeBox(name, key)
            R = RoleBox.Rows(A.Theme, b, name, { title = Hud.Text(piece.title), width = piece.width })
            return b
        end, function()
            if not A.BoxShows(key) then return b.Show(false) end
            R.Begin()
            R.Done(Draw(R, GetFrameTimeMilliseconds()) == true)
        end, function(on)
            if Also then Also(on, b) end
        end)
    end

    for _, piece in ipairs(Hud.pieces) do piece.Make(A, piece, o) end
end

-- Settings and Start here
-- The settings box of a piece: its switch, the lists of lines, its own options, when it shows, its look.
function Roles.HudSettings(A, o)
    function A.HudBox(key)
        local piece = Hud.byKey[key]
        local off = A.BoxOff(key)
        local own = piece.Settings and piece.Settings(A, off) or {}
        local shows = { heading = GetString(SI_LIBFURY_WHAT_IT_SHOWS),
            A.Switch(key .. "On", string.format(GetString(SI_LIBFURY_SHOW_BOX), Hud.Text(piece.title)), Hud.Text(piece.tip)) }
        if piece.lines then shows[#shows + 1] = A.LinesOption(key, A.Off(key .. "On")) end
        for _, option in ipairs(own.shows or {}) do shows[#shows + 1] = option end
        local groups = { shows }
        for _, group in ipairs(own.groups or {}) do groups[#groups + 1] = group end
        local when = A.When(key)
        for i, option in ipairs(own.when or {}) do table.insert(when, 1 + i, option) end
        groups[#groups + 1] = when
        local look = A.Look(key)
        for _, option in ipairs(own.look or {}) do look[#look + 1] = option end
        groups[#groups + 1] = look
        return A.OptionBox(Hud.Text(piece.title), Hud.Text(piece.tip), groups, key .. "On")
    end

    -- The look of every box: the outline, its color in each of the given roles, and the background. outline and
    -- background = the options for these two, when it is not about this toolset alone.
    function A.BoxLook(roles, outline, background)
        local group = { heading = GetString(SI_LIBFURY_W_LOOK), outline or A.Option("glow", { type = "checkbox",
            name = GetString(SI_LIBFURY_GLOW), tooltip = GetString(SI_LIBFURY_GLOW_TIP), default = false,
            getFunc = function() return Hud.GlowOn(o.key) end, setFunc = function(on) Hud.SetGlowOn(o.key, on) end }) }
        for _, key in ipairs(roles) do
            local role = Roles.Name(key)
            -- "Defaults" on this page is about this toolset: the colors of the other roles stay.
            local function First()
                if key == o.key then return ZO_ColorDef:New(unpack(GLOW[key])) end
                return ZO_ColorDef:New(Hud.GlowColor(key))
            end
            group[#group + 1] = { type = "colorpicker", name = string.format(GetString(SI_LIBFURY_GLOW_COLOR), role),
                tooltip = string.format(GetString(SI_LIBFURY_GLOW_COLOR_TIP), role), disabled = function() return not Hud.GlowOn(key) end,
                default = First, getFunc = function() return Hud.GlowColor(key) end,
                setFunc = function(r, g, b) Hud.SetGlow(key, { r, g, b }) end }
        end
        group[#group + 1] = background
            or A.Switch("boxBg", GetString(SI_LIBFURY_DARK_BACKGROUND), GetString(SI_LIBFURY_BOX_BG_TIP))
        return group
    end

    -- Every box, for A.SettingsPage().
    function A.HudBoxes()
        local list = {}
        for _, piece in ipairs(Hud.pieces) do list[#list + 1] = A.HudBox(piece.key) end
        return list
    end

    -- A step of Start here about one box: its switch, its lines and its main options.
    function A.HudStep(key)
        local piece = Hud.byKey[key]
        local fields = { unpack(piece.walk or {}) }
        if piece.lines then table.insert(fields, 1, key .. "Lines") end
        return function() return A.Walk.Step(piece.title, piece.tip, A.Walk.Box(key, unpack(fields))) end
    end
    -- All steps of Start here: `first`, one for each box in keys, one with the switches of the other boxes, `last`.
    function A.Walk.Steps(first, keys, last)
        local steps, own = {}, {}
        for _, Step in ipairs(first) do steps[#steps + 1] = Step end
        for _, key in ipairs(keys) do
            steps[#steps + 1], own[key] = A.HudStep(key), true
        end
        steps[#steps + 1] = function()
            local controls = {}
            for _, piece in ipairs(Hud.pieces) do
                if not own[piece.key] then controls[#controls + 1] = A.Walk.Option(piece.key .. "On") end
            end
            return A.Walk.Step(SI_LIBFURY_MORE_BOXES, SI_LIBFURY_MORE_BOXES_TIP, controls)
        end
        for _, Step in ipairs(last) do steps[#steps + 1] = Step end
        return steps
    end
end
