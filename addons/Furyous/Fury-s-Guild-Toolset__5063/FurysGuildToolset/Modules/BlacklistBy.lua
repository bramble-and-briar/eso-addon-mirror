-- Blacklisted by (2026.12.13.12, Albert): who put each person on a guild's blacklist, and when.
-- The game's blacklist only gives the name and the note. The guild history (Roster) says who
-- added them ("X added Y to the Blacklist"). This module reads that history through its own
-- reader ("blby"), the first time everything LibHistoire has saved, and keeps the newest add
-- or remove per guild and person for good (a few bytes each), so the name stays after the
-- History log has dropped the line. Anyone blacklisted before the saved history starts stays
-- unknown: nothing in the game can tell.

local GT = FurysGuildToolset

local BlacklistBy = GT:RegisterModule("blacklistby", {})
BlacklistBy.historyReader = "blby"
BlacklistBy.historyReadAll = true

BlacklistBy.defaults = {
    byGuild = {},   -- [guildId] = { [lowercase @name] = { who =, ts =, off = true once taken off again } }
}

function BlacklistBy:Initialize(sv)
    self.sv = sv
end

-- 2026.12.13.15: the History log (Modules/EventLog.lua, last 90 days) already holds the recent
-- blacklistings, so those show at once, while the reader above still works through everything
-- LibHistoire has saved (that can take a few minutes the first time).
function BlacklistBy:OnPlayerActivated()
    local log = GT.EventLog
    -- 2026.12.22.13: once the History log has been read (it is read in pieces after the load).
    log:WhenReady(function()
        for _, e in ipairs(log.entries) do
            if e.t == "bl_add" then
                self:Note(e.g, e.target, e.who, e.ts)
            elseif e.t == "bl_remove" then
                self:Note(e.g, e.target, e.who, e.ts, true)
            end
        end
    end)
end

function BlacklistBy:GetHistoryCategories()
    return { GUILD_HISTORY_EVENT_CATEGORY_ROSTER }
end

-- History can arrive out of order (LibHistoire fills gaps later): the newest add or remove wins.
function BlacklistBy:Note(guildId, target, who, ts, off)
    if not target or target == "" or not ts then return end
    local list = self.sv.byGuild[guildId]
    if not list then
        list = {}
        self.sv.byGuild[guildId] = list
    end
    local key = zo_strlower(target)
    local old = list[key]
    if old and old.ts > ts then return end
    list[key] = { who = who or "", ts = ts, off = off or nil }
end

function BlacklistBy:OnHistoryEvent(guildId, category, info, isLive)
    local t = info.eventType
    if t == GUILD_HISTORY_ROSTER_EVENT_ADDED_TO_BLACKLIST then
        self:Note(guildId, info.targetDisplayName, info.actingDisplayName, info.timestampS)
    elseif t == GUILD_HISTORY_ROSTER_EVENT_REMOVED_FROM_BLACKLIST then
        self:Note(guildId, info.targetDisplayName, info.actingDisplayName, info.timestampS, true)
    else
        return
    end
    if isLive then GT.Report:RefreshIfShown() end
end

function BlacklistBy:OnHistoryCaughtUp()
    GT.Report:RefreshIfShown()
end

-- You blacklisted someone with this addon: shown at once, before the history line comes in.
function BlacklistBy:NoteOwn(guildId, displayName)
    self:Note(guildId, displayName, GetDisplayName(), GetTimeStamp())
end

-- { who =, ts = } for someone on that guild's blacklist, or nil when the saved history doesn't say.
function BlacklistBy:Get(guildId, displayName)
    local list = self.sv and self.sv.byGuild[guildId]
    local rec = list and list[zo_strlower(displayName)]
    if rec and not rec.off and rec.who ~= "" then return rec end
    return nil
end
