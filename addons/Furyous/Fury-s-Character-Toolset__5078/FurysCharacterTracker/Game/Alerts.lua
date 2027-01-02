-- Alerts while you play: a chat line when research or a riding lesson becomes ready on any
-- character (any account or megaserver saved on this PC), checked once a minute, and one line at
-- login naming what finished while you were away. Switched on the Start here page, the settings
-- page, or with /fct alerts on|off.
local CT = FurysCharacterTracker
local U = CT.Util
local Alerts = {}
CT.Alerts = Alerts

local CHECK_MS = 60000

-- Each alert while you play also leaves a line in Fury's Command Center's inbox (an optional addon;
-- its inbox starts turned off). A click on the line opens the board on `view`.
local function Inbox(text, view)
    local CC = FurysCommandCenter
    if not (CC and CC.Post) then return end
    CC:Post({ addon = CT.Theme.MENU_NAME, text = text, level = "good", open = function() CT.Window:Show(view) end })
end

local function AlertAccounts()
    local list = {}
    for _, entry in ipairs(CT.Accounts()) do
        if CT.InAlerts(entry.account) then list[#list + 1] = entry end
    end
    return list
end

-- Calls fn(entry, suffix) for every character of every account ticked for the alerts. `suffix` names
-- the account when it is not the one you are on: " (@Other · EU)".
local function EachCharacter(fn)
    for _, account in ipairs(AlertAccounts()) do
        local previous = CT.view
        CT.view = account
        local data = CT.Data()
        CT.view = previous
        local suffix = account == CT.home and "" or string.format(" (%s)", CT.ViewLabel(account))
        for _, entry in ipairs(CT.Roster:List(nil, nil, data)) do fn(entry, suffix) end
    end
end

-- Everything that became ready after `since` and by `now`, oldest first.
local function Due(since, now)
    local due, sv = {}, CT.sv
    EachCharacter(function(entry, suffix)
        local c = entry.c
        for _, craft in ipairs(sv.alertResearch ~= false and c.researchCrafts or {}) do
            for _, timer in ipairs(craft.timers or {}) do
                if timer.endsAt > since and timer.endsAt <= now then
                    due[#due + 1] = { at = timer.endsAt, view = "traits", who = entry.name .. suffix,
                        text = string.format(GetString(SI_FURYSCHARACTERTRACKER_RESEARCH_DONE), entry.name, suffix,
                                      timer.item, timer.trait, U.CraftName(craft.craft)) }
                end
            end
        end
        if sv.alertRiding ~= false and c.ridingReadyAt and c.ridingReadyAt > since and c.ridingReadyAt <= now then
            due[#due + 1] = { at = c.ridingReadyAt, view = "collections", who = entry.name .. suffix,
                text = string.format(GetString(SI_FURYSCHARACTERTRACKER_RIDING_LESSON_READY_2), entry.name, suffix) }
        end
    end)
    table.sort(due, function(a, b) return a.at < b.at end)
    return due
end

-- One line per kind and check. A single finish keeps its full line; several become "Research done on 4
-- characters: A, B, C, D", so a long play day can't fill the Command Center's inbox (it keeps 100
-- lines) and push older lines out.
local function Batch(items, many, view)
    if #items == 0 then return end
    if #items == 1 then
        U.Tell("alerts", "imp", items[1].text)
        Inbox(items[1].text, view)
        return
    end
    local names, seen = {}, {}
    for _, item in ipairs(items) do
        if not seen[item.who] then seen[item.who] = true names[#names + 1] = item.who end
    end
    local text = zo_strformat(GetString(many), #names, table.concat(names, ", "))
    U.Tell("alerts", "imp", text)
    Inbox(text, view)
end

function Alerts:Check()
    local now = GetTimeStamp()
    local research, riding = {}, {}
    for _, item in ipairs(Due(self.since or now, now)) do
        local list = item.view == "traits" and research or riding
        list[#list + 1] = item
    end
    Batch(research, SI_FURYSCHARACTERTRACKER_RESEARCH_DONE_BATCH, "traits")
    Batch(riding, SI_FURYSCHARACTERTRACKER_RIDING_READY_BATCH, "collections")
    self.since = now
    CT.Timers:RefreshIfShown()
end

function Alerts:Start()
    -- Anything that finished before this login is covered by the login line, so start from now.
    self.since = GetTimeStamp()
    if CT.sv.alertResearch == false and CT.sv.alertRiding == false then return end
    EVENT_MANAGER:RegisterForUpdate(CT.name .. "Alerts", CHECK_MS, function() self:Check() end)
end

function Alerts:Restart()
    EVENT_MANAGER:UnregisterForUpdate(CT.name .. "Alerts")
    self:Start()
end

function Alerts:Set(on)
    CT.sv.alertResearch, CT.sv.alertRiding = on, on
    self:Restart()
    U.Print(GetString(on and SI_FURYSCHARACTERTRACKER_ALERTS_ON_A_CHAT_LINE_WHEN_RESEARCH
        or SI_FURYSCHARACTERTRACKER_ALERTS_OFF_A_CHAT_LINE_WHEN_RESEARCH))
end

-- At login: name the characters, on every account and megaserver, whose research has finished
-- or whose riding lesson is ready.
function Alerts:LoginNotice()
    local now, done, riding = GetTimeStamp(), {}, {}
    EachCharacter(function(entry, suffix)
        local _, _, _, finished = CT.Research.Summary(entry.c, now)
        if finished > 0 then done[#done + 1] = entry.name .. suffix end
        if entry.c.ridingReadyAt and entry.c.ridingReadyAt <= now then
            riding[#riding + 1] = entry.name .. suffix
        end
    end)
    if #done > 0 then
        U.Tell("alerts", "imp", GetString(SI_FURYSCHARACTERTRACKER_RESEARCH_FINISHED_ON_FCT_RESEARCH_FOR), table.concat(done, ", "))
    end
    if #riding > 0 then
        U.Tell("alerts", "imp", GetString(SI_FURYSCHARACTERTRACKER_RIDING_LESSON_READY_ON), table.concat(riding, ", "))
    end
end
