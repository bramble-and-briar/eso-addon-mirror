-- The Fights tab of every role toolset: the fights it kept, what you can do with one, and the parts of a fight
-- each role ticks, also the ones another role's toolset knows. The fields of def: docs/CODE-NOTES.md, "Fights".

local L = LibFury
local Roles, FR = L.Roles, L.Fight

local KEEP_MOST = 50            -- fights marked with Keep
local OPEN_AFTER = 1500         -- ms after a fight before its tab opens by itself
local LIVE_MS = 900             -- a fight that goes on is read again this often
local ROW_H, GAP = 28, 8

local function Marked(rec) return rec.kept == true end

-- "What to fix": { { level = "bad", "warn" or "good", title, detail }, ... }, worst first.
local FIX_ORDER = { bad = 1, warn = 2, good = 3 }
function Roles.SortFixes(fixes)
    for i, fix in ipairs(fixes) do fix.at = fix.at or i end
    table.sort(fixes, function(a, b)
        if a.level ~= b.level then return FIX_ORDER[a.level] < FIX_ORDER[b.level] end
        return a.at < b.at
    end)
    return fixes
end

function Roles.FixLines(lines, fixes)
    if #fixes == 0 then lines.Add(GetString(SI_LIBFURY_NOTHING_TO_FIX), "good") end
    for _, fix in ipairs(fixes) do
        lines.Add(fix.title, fix.level, 10)
        if fix.detail then lines.Add(fix.detail, "sub", 2) end
    end
end

-- What a fight is called: your name for it, the boss, or where it was.
local function NameOf(rec) return rec.title or rec.boss or rec.target or rec.zone or "" end

local function IndexOf(list, rec)
    for index, other in ipairs(list) do
        if other == rec then return index end
    end
end

-- The game's encounter log, on by itself in group dungeons and trials: once for each one you enter, so turning
-- it off inside sticks until you leave. sv.logByUs remembers over a /reloadui that this turned it on.
local function AddLog(A)
    local name = A.name .. "Log"
    local listening, zoneOn
    A.defaults.encounterLog = false

    local function LogOff()
        zoneOn = nil
        if not A.SV().logByUs then return end
        A.SV().logByUs = nil
        if IsEncounterLogEnabled() then
            SetEncounterLogEnabled(false)
            A.Msg(GetString(SI_LIBFURY_LOG_OFF))
        end
    end

    local function OnZone()
        -- A group dungeon (it has a difficulty) or a trial; not delves or public dungeons.
        if GetCurrentZoneDungeonDifficulty() == DUNGEON_DIFFICULTY_NONE and not IsPlayerInRaid() then
            return LogOff()
        end
        local zone = GetZoneId(GetUnitZoneIndex("player"))
        if zone == zoneOn then return end
        zoneOn = zone
        if IsEncounterLogEnabled() then return end
        SetEncounterLogEnabled(true)
        A.SV().logByUs = true
        A.Msg(GetString(SI_LIBFURY_LOG_ON))
    end

    A.OnRefresh(function()
        local on = A.SV().encounterLog
        if on == listening then return end
        listening = on
        if on then
            EVENT_MANAGER:RegisterForEvent(name, EVENT_PLAYER_ACTIVATED, OnZone)
            OnZone()
        else
            EVENT_MANAGER:UnregisterForEvent(name, EVENT_PLAYER_ACTIVATED)
            LogOff()
        end
    end)
end

local function NameDialog(A, rec)
    local dialog = A.name .. "_NameFight"
    if not ESO_Dialogs[dialog] then
        ZO_Dialogs_RegisterCustomDialog(dialog, {
            title = { text = GetString(SI_LIBFURY_NAME_THIS_FIGHT) },
            mainText = { text = GetString(SI_LIBFURY_NAME_THIS_FIGHT_TEXT) },
            editBox = { maxInputCharacters = 40 },
            buttons = {
                { text = SI_DIALOG_ACCEPT, callback = function(shown)
                    local text = zo_strtrim(ZO_Dialogs_GetEditBoxText(shown) or "")
                    shown.data.rec.title = text ~= "" and text or nil
                    A.RefreshPage("fights")
                end },
                { text = SI_DIALOG_CANCEL },
            },
        })
    end
    ZO_Dialogs_ShowDialog(dialog, { rec = rec })
end

function Roles.Fights(A, def)
    local o, FG = A.about, { parts = def.parts }
    local only = "fights" .. o.only
    local at = 1                -- the fight on the tab, 1 = the newest
    local last                  -- the last fight, also when the rules did not keep it
    A.Fights = FG
    AddLog(A)

    local own = {}
    for _, part in ipairs(def.parts) do own[o.key .. "." .. part.key] = true end
    for field, value in pairs({ fightsOn = false, fightsOpen = false, fightsBossOnly = true, fightsMinSeconds = 20, fightsMax = 10,
        [only] = false, fightsLines = own, fights = {} }) do
        A.defaults[field] = value
    end

    -- Which fights are kept
    -- Does another role's tab show one of our parts?
    local function AskedBy(other)
        local sv = other.SV()
        if other == A or not sv.fightsOn or not other.Fights then return false end
        for _, part in ipairs(def.parts) do
            if sv.fightsLines[o.key .. "." .. part.key] then return true end
        end
        return false
    end

    -- Can a fight be kept at all? The toolset reads fights only then.
    function FG.Needed()
        local need = A.SV().fightsOn == true
        Roles.Each(function(other) need = need or AskedBy(other) end)
        return need
    end

    -- The toolset whose rules decide about a fight now: this one, or the one that shows our parts.
    local function Keeper()
        if A.SV().fightsOn and A.RoleOk(only) then return A end
        local keeper
        Roles.Each(function(other)
            if not keeper and AskedBy(other) and other.RoleOk("fights" .. other.about.only) then
                keeper = other
            end
        end)
        return keeper
    end

    -- Would a fight that goes on now be kept?
    function FG.Keeps() return Keeper() ~= nil end

    -- A fight ended. rec = its record, made with LibFury.Fight.Record.
    function FG.Ended(rec)
        last, at = rec, 1
        local keeper = Keeper()
        local rules = keeper and keeper.SV()
        if not rules or A.Test.Running() then return A.RefreshPage("fights") end
        if (rec.boss or not rules.fightsBossOnly) and (rec.combatMs or rec.ms) >= rules.fightsMinSeconds * 1000 then
            FR.Keep(A.SV().fights, rec, rules.fightsMax, Marked)
        end
        A.RefreshPage("fights")
        if keeper ~= A or not rules.fightsOpen then return end
        zo_callLater(function()
            if not IsUnitInCombat("player") and not IsUnitDead("player") then A.ShowPage("fights") end
        end, OPEN_AFTER)
    end

    -- The fight that goes on, for a toolset that can tell about it (def.live).
    local live, liveAt
    local function Live()
        if not def.live or not FR.InFight() then
            live = nil
            return nil
        end
        local now = GetFrameTimeMilliseconds()
        if not live or now - liveAt > LIVE_MS then live, liveAt = def.live(now), now end
        return live
    end

    -- The fights on the tab, newest first: the one that goes on or the last one, then the kept ones.
    local function All()
        local fights = A.SV().fights
        local first = Live() or last
        if not first or IndexOf(fights, first) then return fights end
        return { first, unpack(fights) }
    end
    function FG.Count() return #All() end
    function FG.Shown()
        local list = All()
        at = zo_clamp(at, 1, math.max(#list, 1))
        return list[at]
    end
    function FG.Index()
        FG.Shown()
        return at
    end
    function FG.Step(by) at = at + by end
    -- Does the tab show a fight that goes on? Then it is drawn again every second.
    function FG.Live() return at == 1 and Live() ~= nil end

    -- Our record of the fight that ended about then (a time stamp).
    function FG.At(stamp)
        return stamp and Roles.Pick(All(), stamp - Roles.SAME_FIGHT, stamp + Roles.SAME_FIGHT, "ended")
    end

    -- For LibFury.Roles: our lines about the fight that ended between two time stamps, and opening it here.
    function FG.Side(from, to)
        local rec = Roles.Pick(All(), from, to, "ended")
        if not rec then return nil end
        local texts = {}
        def.brief({ Add = function(text) texts[#texts + 1] = text end }, rec)
        return texts
    end
    function FG.Open(from, to)
        local list = All()
        local rec = Roles.Pick(list, from, to, "ended")
        if not rec then return false end
        at = IndexOf(list, rec)
        A.ShowPage("fights")
        return true
    end

    -- The row of buttons
    local function Redraw() A.RefreshPage("fights") end

    local function ToggleKeep(rec)
        local fights, kept = A.SV().fights, 0
        for _, other in ipairs(fights) do
            if other.kept then kept = kept + 1 end
        end
        if not rec.kept and kept >= KEEP_MOST then
            return A.Msg(string.format(GetString(SI_LIBFURY_FIGHT_KEPT_FULL), KEEP_MOST))
        end
        rec.kept = not rec.kept or nil
        if not IndexOf(fights, rec) then table.insert(fights, 1, rec) end
        FR.Trim(fights, A.SV().fightsMax, Marked)
        Redraw()
    end

    -- Puts the line in your chat box; you press Enter to send it.
    local function Post(rec)
        local text = string.format("%s: %s · %s · %s", o.short, NameOf(rec), L.Clock(rec.ms), def.post(rec))
        StartChatInput(text, IsUnitGrouped("player") and CHAT_CHANNEL_PARTY or nil)
    end
    FG.Post = Post

    local function Delete(rec)
        local title, text = GetString(SI_LIBFURY_DELETE_FIGHT), GetString(SI_LIBFURY_DELETE_FIGHT_TEXT)
        A.Theme.Confirm(title, text, GetString(SI_MAIL_READ_DELETE), function()
            local fights = A.SV().fights
            local index = IndexOf(fights, rec)
            if index then table.remove(fights, index) end
            if last == rec then last = nil end
            Redraw()
        end)
    end

    local function Choices()
        local choices = {}
        for index, rec in ipairs(All()) do
            local when = rec.ended and A.Theme.DateTime(rec.ended) or GetString(SI_LIBFURY_FIGHT_NOW)
            choices[index] = { id = index, label = string.format("%s%s · %s", rec.kept and "* " or "", NameOf(rec), when) }
        end
        return choices
    end

    local row
    local function MakeRow(win)
        local T, name = A.Theme, A.name .. "_Fights"
        row = WINDOW_MANAGER:CreateControl(name .. "Row", win.child, CT_CONTROL)
        row:SetDimensions(win.lineWidth, ROW_H)
        row.pick = T.DropDown(name .. "Pick", row)
        row.pick:SetAnchor(LEFT, row, LEFT, 0, 0)
        local previous = row.pick
        for _, b in ipairs({ { "keep", SI_LIBFURY_CARD_KEEP, SI_LIBFURY_FIGHT_KEEP_TIP, ToggleKeep },
            { "title", SI_LIBFURY_NAME, SI_LIBFURY_FIGHT_NAME_TIP, function(rec) NameDialog(A, rec) end },
            { "post", SI_LIBFURY_W_POST, SI_LIBFURY_POST_TIP, Post },
            { "delete", SI_MAIL_READ_DELETE, SI_LIBFURY_DELETE_FIGHT_TIP, Delete } }) do
            local key, Do = b[1], b[4]
            local button = T.Button(name .. key, row, GetString(b[2]), function() Do(row.rec) end, GetString(b[3]))
            button:SetDimensions(100, ROW_H)
            button:SetAnchor(LEFT, previous, RIGHT, GAP, 0)
            row[key], previous = button, button
        end
    end

    local function AddRow(lines, rec)
        if not row then MakeRow(lines.win) end
        row.rec = rec
        A.Theme.SetDrop(row.pick, { prefix = GetString(SI_LIBFURY_FIGHT_PICK), choices = Choices(), value = FG.Index(),
            min = 260, max = 300, tip = GetString(SI_LIBFURY_FIGHT_PICK_TIP), onPick = function(index)
                at = index
                Redraw()
            end })
        row.keep:SetText(GetString(rec.kept and SI_LIBFURY_CARD_UNKEEP or SI_LIBFURY_CARD_KEEP))
        local done = not FG.Live()
        for _, key in ipairs({ "keep", "title", "delete" }) do row[key]:SetEnabled(done) end
        lines.Control(row, 10)
    end

    -- The tab
    function FG.Head(lines, rec)
        lines.Add(def.head(rec), "sub")
        if rec.kept then
            lines.Add(GetString(SI_LIBFURY_FIGHT_KEPT), "sub")
        elseif rec.ended and not IndexOf(A.SV().fights, rec) then
            lines.Add(GetString(SI_LIBFURY_FIGHT_NOT_KEPT), "sub")
        end
        if rec.build then lines.Add(string.format(GetString(SI_LIBFURY_ARMORY_BUILD), rec.build), "sub") end
    end

    -- The parts of a fight that `shows` ticks. Returns whether there were any.
    function FG.Draw(lines, rec, shows)
        local any = false
        for _, part in ipairs(def.parts) do
            if not shows or shows[o.key .. "." .. part.key] then
                any = true
                part.draw(lines, rec)
            end
        end
        return any
    end

    -- What another role's toolset knows about this fight: the parts you tick, else its short lines.
    local function DrawOther(lines, rec, other)
        local FO, name = other.Fights, Roles.Name(other.about.key)
        local shows, asked = A.SV().fightsLines, false
        for _, part in ipairs(FO and FO.parts or {}) do asked = asked or shows[other.about.key .. "." .. part.key] == true end
        local same = FO and FO.At(rec.ended)
        if not same and not asked then return end
        lines.Add(string.format(GetString(SI_LIBFURY_SAME_FIGHT), name), "title")
        if not same then
            return lines.Add(string.format(GetString(SI_LIBFURY_FIGHT_NO_PART), other.title), "sub")
        end
        if not FO.Draw(lines, same, shows) then FO.Brief(lines, same) end
    end

    FG.Brief = def.brief
    function FG.Newest() return All()[1] end

    function FG.Fill(lines)
        local rec = FG.Shown()
        if not rec then return A.NoFights(lines) end
        lines.Add(NameOf(rec), "title", 0)
        FG.Head(lines, rec)
        AddRow(lines, rec)
        FG.Draw(lines, rec, A.SV().fightsLines)
        if FG.Live() then return end
        A.Trk.AddReport(rec.trk, lines.Add)
        Roles.Each(function(other)
            if other ~= A then DrawOther(lines, rec, other) end
        end)
    end

    -- "Parts of a fight": every part of every installed role, filled once all toolsets are loaded.
    function FG.PartsOption()
        local lines = {}
        local name, tip = GetString(SI_LIBFURY_FIGHT_PARTS), GetString(SI_LIBFURY_FIGHT_PARTS_TIP)
        local option = A.TickList("fightsLines", lines, name, tip, A.Off("fightsOn"))
        function FG.Ready()
            for i = #lines, 1, -1 do lines[i] = nil end
            Roles.Each(function(other, about)
                for _, part in ipairs(other.Fights and other.Fights.parts or {}) do
                    lines[#lines + 1] = { key = about.key .. "." .. part.key, role = about.key, name = part.name }
                end
            end)
            option.Fill()
        end
        return option
    end
end
