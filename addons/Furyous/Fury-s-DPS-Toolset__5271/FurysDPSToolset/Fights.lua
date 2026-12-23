-- Fury's DPS Toolset - saved fights (the Fights tab of the DPS Toolset window)
-- With "Keep fights" on, a fight's record is kept when it ends: the newest 10. A fight you mark
-- with Keep stays until you delete it (up to 20). The tab shows one fight at a time: its head line,
-- a graph of your damage over the fight, the 6 lines and "What to fix", with buttons to its two
-- sheets. You can name a fight and put a short summary of it in your chat box.
-- No card and no level: those are for the test.

local DT = FurysDPSToolset
local FG = {}
DT.Fights = FG

local NAME = "FurysDPSToolset_Fights"
local MAX_FIGHTS = 10
local MAX_KEPT = 20
local shown = 1
local YES = "|t18:18:/esoui/art/cadwell/check.dds|t"
local NO = "|t18:18:/esoui/art/buttons/decline_up.dds|t"
local NAME_DIALOG = "FurysDPSToolset_NameFight"

-- Drops the oldest fights you did not mark with Keep, until 10 of those are left.
local function Trim(fights)
    local loose = 0
    for _, rec in ipairs(fights) do
        if not rec.kept then loose = loose + 1 end
    end
    for i = #fights, 1, -1 do
        if loose <= MAX_FIGHTS then return end
        if not fights[i].kept then
            table.remove(fights, i)
            loose = loose - 1
        end
    end
end

local function OnFightEnd(rec)
    local sv = DT.SV()
    if not sv.fightsOn or DT.Test.Running() then return end
    if sv.fightsBossOnly and not rec.boss then return end
    if rec.combatMs < sv.fightsMinSeconds * 1000 then return end
    if not DT.RoleOk("fightsDpsOnly") then return end
    table.insert(sv.fights, 1, rec)
    Trim(sv.fights)
    shown = 1
    if sv.fightsOpen then
        -- after the fight, once you are out of menus' way
        zo_callLater(function()
            if not IsUnitInCombat("player") then DT.ShowPage("fights") end
        end, 1500)
    else
        DT.RefreshPage()
    end
end
DT.Fight.OnEnd(OnFightEnd)

function FG.Count() return #DT.SV().fights end
function FG.Shown()
    local fights = DT.SV().fights
    shown = zo_clamp(shown, 1, math.max(#fights, 1))
    return fights[shown], shown
end
function FG.Step(by)
    shown = shown + by
    DT.RefreshPage()
end

-- One fight, every side (LibFury.Roles): the lines of the saved fight in a time window, for
-- another role toolset's Fights tab; and opening that fight here.
function FG.Side(from, to)
    local rec = LibFury.Roles.Pick(DT.SV().fights, from, to, "time")
    if not rec then return nil end
    local lines = { DT.Report.Head(rec) }
    for _, line in ipairs(DT.Report.Lines(rec)) do
        lines[#lines + 1] = (line.ok and YES or NO) .. " " .. line.text
    end
    return lines
end

function FG.Open(from, to)
    local fights = DT.SV().fights
    local rec = LibFury.Roles.Pick(fights, from, to, "time")
    if not rec then return false end
    for index, other in ipairs(fights) do
        if other == rec then shown = index end
    end
    DT.ShowPage("fights")
    return true
end

------------------------------------------------------------------------------
-- Keep, Name, Post, Delete: a row of buttons under the fight's head line
------------------------------------------------------------------------------
local function ToggleKeep()
    local rec = FG.Shown()
    if not rec then return end
    if rec.kept then
        rec.kept = nil
        Trim(DT.SV().fights)
    else
        local kept = 0
        for _, other in ipairs(DT.SV().fights) do
            if other.kept then kept = kept + 1 end
        end
        if kept >= MAX_KEPT then
            DT.Msg(string.format(GetString(SI_FURYSDPSTOOLSET_FIGHT_KEPT_FULL), MAX_KEPT))
            return
        end
        rec.kept = true
    end
    DT.RefreshPage()
end

local function NameFight()
    local rec = FG.Shown()
    if not rec then return end
    if not ESO_Dialogs[NAME_DIALOG] then
        ZO_Dialogs_RegisterCustomDialog(NAME_DIALOG, {
            title = { text = GetString(SI_FURYSDPSTOOLSET_NAME_THIS_FIGHT) },
            mainText = { text = GetString(SI_FURYSDPSTOOLSET_NAME_THIS_FIGHT_TEXT) },
            editBox = { maxInputCharacters = 40 },
            buttons = {
                { text = SI_DIALOG_ACCEPT, callback = function(dialog)
                    local text = ZO_Dialogs_GetEditBoxText(dialog)
                    text = string.gsub(text, "^%s+", "")
                    text = string.gsub(text, "%s+$", "")
                    if text == "" then
                        dialog.data.rec.title = nil
                    else
                        dialog.data.rec.title = text
                    end
                    DT.RefreshPage()
                end },
                { text = SI_DIALOG_CANCEL },
            },
        })
    end
    ZO_Dialogs_ShowDialog(NAME_DIALOG, { rec = rec })
end

-- The line for chat: what you hit, how long, your DPS. Your account name is not in it: chat shows it.
function FG.PostText(rec)
    local T = DT.Theme
    return string.format("%s: %s · %s · %s", DT.title, rec.title or rec.target or rec.zone or "", DT.Clock(rec.ms),
        string.format(GetString(SI_FURYSDPSTOOLSET_N_DPS), T.Num(zo_round(rec.dps))))
end

local function PostFight()
    local rec = FG.Shown()
    if not rec then return end
    -- Puts the line in your chat box; you press Enter to send it.
    if IsUnitGrouped("player") then
        StartChatInput(FG.PostText(rec), CHAT_CHANNEL_PARTY)
    else
        StartChatInput(FG.PostText(rec))
    end
end

local function DeleteFight()
    local rec = FG.Shown()
    if not rec then return end
    DT.Theme.Confirm(GetString(SI_FURYSDPSTOOLSET_DELETE_FIGHT), GetString(SI_FURYSDPSTOOLSET_DELETE_FIGHT_TEXT), GetString(SI_MAIL_READ_DELETE), function()
        local fights = DT.SV().fights
        for index, other in ipairs(fights) do
            if other == rec then
                table.remove(fights, index)
                break
            end
        end
        DT.RefreshPage()
    end)
end

local row, keepButton
local function ButtonRow(win)
    if row then return row end
    local T = DT.Theme
    row = WINDOW_MANAGER:CreateControl(NAME .. "Row", win.child, CT_CONTROL)
    row:SetDimensions(win.lineWidth, 30)
    local previous
    local function Button(suffix, text, onClick, tip)
        local button = T.Button(NAME .. suffix, row, text, onClick, tip)
        button:SetDimensions(120, 28)
        if previous then
            button:SetAnchor(LEFT, previous, RIGHT, 10, 0)
        else
            button:SetAnchor(LEFT, row, LEFT, 0, 0)
        end
        previous = button
        return button
    end
    keepButton = Button("Keep", GetString(SI_FURYSDPSTOOLSET_FIGHT_KEEP), ToggleKeep, GetString(SI_FURYSDPSTOOLSET_FIGHT_KEEP_TIP))
    Button("Name", GetString(SI_FURYSDPSTOOLSET_NAME), NameFight, GetString(SI_FURYSDPSTOOLSET_NAME_TIP))
    Button("Post", GetString(SI_LIBFURY_W_POST), PostFight, GetString(SI_FURYSDPSTOOLSET_POST_TIP))
    Button("Delete", GetString(SI_MAIL_READ_DELETE), DeleteFight, GetString(SI_FURYSDPSTOOLSET_DELETE_FIGHT_TIP))
    return row
end

------------------------------------------------------------------------------
-- The graph: bars = damage per second in each stretch of the fight, line = your DPS so far
------------------------------------------------------------------------------
local GRAPH_H, PAD_L, PAD_B, MAX_BARS = 190, 56, 22, 130
local chart
local drawnFor

local function NiceStep(top)
    local step = 10000
    for _, candidate in ipairs({ 10000, 20000, 25000, 50000, 100000, 200000, 250000, 500000, 1000000 }) do
        step = candidate
        if top / candidate <= 5 then break end
    end
    return step
end

local function Graph(win, rec)
    local T = DT.Theme
    if not chart then
        chart = LibFury.Chart.New(NAME .. "Chart", win.child, T)
        chart.control:SetDimensions(win.lineWidth, GRAPH_H)
    end
    if drawnFor == rec then return chart.control end
    drawnFor = rec
    chart:Clear()
    local series, stretch = rec.series, rec.seriesMs / 1000
    -- More stretches than fit as bars: neighbours are added together.
    local group = math.ceil(#series / MAX_BARS)
    local bars, total, top = {}, 0, 0
    for start = 1, #series, group do
        local sum, count = 0, 0
        for i = start, math.min(start + group - 1, #series) do
            sum = sum + series[i]
            count = count + 1
        end
        total = total + sum
        local seconds = (start - 1 + count) * stretch
        local bar = { dps = sum / (count * stretch), soFar = total / seconds, seconds = seconds }
        bars[#bars + 1] = bar
        top = math.max(top, bar.dps)
    end
    local step = NiceStep(math.max(top, 1))
    local max = math.max(math.ceil(top / step), 1) * step
    local box = { x = PAD_L, y = 8, w = win.lineWidth - PAD_L - 8, h = GRAPH_H - PAD_B - 8 }
    local scale = chart:Grid(box, 0, max, step)
    local width = box.w / #bars
    local points = {}
    for index, bar in ipairs(bars) do
        local x = box.x + (index - 1) * width
        local yTop = scale(bar.dps)
        chart:Rect(x, yTop, math.max(width - 1, 1), box.y + box.h - yTop, T.BLUE, 0.7)
        points[index] = { x + width / 2, scale(bar.soFar) }
    end
    chart:Path(points, T.WARN, 2)
    -- time marks under the graph: start, middle, end
    local seconds = bars[#bars].seconds
    chart:Text(box.x, box.y + box.h + 4, "0:00", { color = T.MUTED })
    chart:Text(box.x + box.w / 2, box.y + box.h + 4, DT.Clock(seconds * 500), { color = T.MUTED, align = "center" })
    chart:Text(box.x + box.w, box.y + box.h + 4, DT.Clock(seconds * 1000), { color = T.MUTED, align = "right" })
    return chart.control
end

function FG.Fill(L)
    local sv = DT.SV()
    local rec, index = FG.Shown()
    if not rec then
        L.Add(GetString(sv.fightsOn and SI_FURYSDPSTOOLSET_NO_FIGHTS_YET or SI_FURYSDPSTOOLSET_FIGHTS_OFF), "sub", 0)
        return
    end
    L.Add(string.format(GetString(SI_FURYSDPSTOOLSET_FIGHT_N_OF), index, #sv.fights), "sub", 0)
    if rec.title then L.Add(rec.title, "title", 6) end
    L.Add(DT.Report.Head(rec), "good")
    if rec.bossDmg then L.Add(GetString(SI_FURYSDPSTOOLSET_BOSS_DMG_NOTE), "sub") end
    if rec.kept then L.Add(GetString(SI_FURYSDPSTOOLSET_FIGHT_KEPT), "sub") end
    if rec.build then L.Add(string.format(GetString(SI_LIBFURY_ARMORY_BUILD), rec.build), "sub") end
    local win = DT.PageWindow()
    L.Control(ButtonRow(win), 10)
    keepButton:SetText(GetString(rec.kept and SI_FURYSDPSTOOLSET_FIGHT_UNKEEP or SI_FURYSDPSTOOLSET_FIGHT_KEEP))
    if rec.series and #rec.series > 1 then
        L.Add(GetString(SI_FURYSDPSTOOLSET_GRAPH_TITLE), "title")
        L.Add(GetString(SI_FURYSDPSTOOLSET_GRAPH_NOTE), "sub")
        L.Control(Graph(win, rec), 8)
    end
    L.Add(GetString(SI_FURYSDPSTOOLSET_THE_LINES), "title")
    for _, line in ipairs(DT.Report.Lines(rec)) do
        L.Add((line.ok and YES or NO) .. " " .. line.text)
    end
    L.Add(GetString(SI_FURYSDPSTOOLSET_WHAT_TO_FIX), "title")
    DT.Sheets.FixLines(L, rec)
    -- What the other role toolsets you have saved about the same fight.
    for _, side in ipairs(LibFury.Roles.Sides("dps", rec.time)) do
        L.Add(side.title, "title")
        for _, text in ipairs(side.lines) do L.Add(text) end
    end
end
