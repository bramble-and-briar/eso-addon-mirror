-- The inbox (1.0.8): one-off messages from Fury's addons, the things that happened while you
-- weren't looking ("Auto-demoted @Someone in Guild", "Research done on Vexating"). Tiles count
-- what needs you now; the inbox keeps what happened. Starts turned off: until you turn it on in
-- Settings > Addons > Fury's Command Center, messages are not kept at all.
--
--   FurysCommandCenter:Post({ addon, text, level, open })
--     addon  the name the addon registered with (its icon and name show with the message)
--     text   one line, plain words (color codes are taken out)
--     level  "bad", "warn" (default) or "good": the color of the message
--     open   function run when the message is clicked (this session only; after a reload a
--            click opens the addon)
--
-- Messages are kept on this PC (saved with the strip's settings), newest first, at most
-- MAX_KEPT and for KEEP_DAYS days. The same text from the same addon within SAME_GAP seconds is
-- kept once. The unread number shows on the strip's Command Center icon and on the Inbox tab.

local CC = FurysCommandCenter

local MAX_KEPT = 100
local KEEP_DAYS = 14
local SAME_GAP = 600

local opens = {}   -- message id -> its open function, for this session

local function Saved() return CC.saved.inbox end

local function Plain(text)
    text = tostring(text or "")
    text = text:gsub("|c%x%x%x%x%x%x", ""):gsub("|r", "")
    return text
end

-- Drops messages past their days, and the oldest past MAX_KEPT.
local function Prune()
    local box = Saved()
    local cutoff = GetTimeStamp() - KEEP_DAYS * 86400
    for i = #box.list, 1, -1 do
        if box.list[i].at < cutoff then table.remove(box.list, i) end
    end
    while #box.list > MAX_KEPT do table.remove(box.list) end
end
CC.PruneInbox = Prune

function CC.InboxOn()
    return CC.saved ~= nil and CC.saved.inboxOn == true
end

function CC:Post(message)
    if not CC.InboxOn() or type(message) ~= "table" then return end
    local box = Saved()
    local text = Plain(message.text)
    if text == "" then return end
    local now = GetTimeStamp()
    local addon = message.addon or "Fury's addons"
    for _, old in ipairs(box.list) do
        if now - old.at > SAME_GAP then break end
        if old.addon == addon and old.text == text then return end
    end
    box.nextId = box.nextId + 1
    local item = { id = box.nextId, at = now, addon = addon, text = text, level = message.level or "warn",
                   who = GetDisplayName(), unread = true }
    table.insert(box.list, 1, item)
    if message.open then opens[item.id] = message.open end
    Prune()
    if CC.Recount then CC.Recount() end
end

-- 1.0.30: in Stealth mode (LibFury), without the messages of the addons that hide in it.
function CC.InboxList()
    if not CC.saved then return {} end
    if not LibFury:IsStealth() then return Saved().list end
    local list = {}
    for _, item in ipairs(Saved().list) do
        if not CC.Hidden(item.addon) then list[#list + 1] = item end
    end
    return list
end

function CC.UnreadCount()
    if not CC.InboxOn() then return 0 end
    local n = 0
    for _, item in ipairs(CC.InboxList()) do
        if item.unread then n = n + 1 end
    end
    return n
end

function CC.MarkAllRead()
    for _, item in ipairs(Saved().list) do item.unread = nil end
    if CC.Recount then CC.Recount() end
end

function CC.ClearInbox()
    local box = Saved()
    box.list = {}
    opens = {}
    if CC.Recount then CC.Recount() end
end

-- A click on a message: its own open function this session, else its addon's window.
function CC.OpenMessage(item)
    item.unread = nil
    local fn = opens[item.id]
    if fn then
        fn()
        return
    end
    local entry = CC.addons[item.addon]
    if entry and entry.open then entry.open() end
end

-- "3m", "2h", "Tue 8:15 PM"
function CC.WhenText(at)
    local ago = GetTimeStamp() - at
    if ago < 60 then return GetString(SI_FURYSCOMMANDCENTER_NOW) end
    if ago < 3600 then return zo_strformat(GetString(SI_FURYSCOMMANDCENTER_MINUTES_AGO), tostring(math.floor(ago / 60))) end
    if ago < 86400 then return zo_strformat(GetString(SI_FURYSCOMMANDCENTER_HOURS_AGO), tostring(math.floor(ago / 3600))) end
    return CC.Theme.OsDate("%a ", at) .. CC.Theme.Time(at)   -- 1.0.12: 12 or 24 hour clock
end
