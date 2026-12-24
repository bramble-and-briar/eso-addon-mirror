-- Bank Capacity: alerts when a guild bank gets close to full.
--
-- API limit: the game only lets an addon read guild bank slots while that bank is open.
-- So the count is taken with GetNumBagUsedSlots when the bank's items are ready
-- (EVENT_GUILD_BANK_ITEMS_READY) and refreshed on every deposit/withdrawal while it is open.
-- Between visits the last count is shown with how long ago it was taken; nothing is guessed
-- from bank history.

local GT = FurysGuildToolset
local U = GT.Util

local BankCapacity = GT:RegisterModule("capacity", {})

local REARM_BELOW_POINTS = 5   -- alert again only after dropping 5 points below the threshold

BankCapacity.defaults = {
    enabled = false,   -- every feature starts turned off on a new install (Albert, 1.3.0)
    alertAtPercent = 90,
    snapshots = {},   -- [guildId] = { used, size, ts }
    alerted = {},     -- [guildId] = true while over the threshold and already alerted
}

-- Settings each guild has its own copy of (see GT:GuildSettings).
BankCapacity.guildKeys = { "alertAtPercent" }

function BankCapacity:AlertAt(guildId)
    return GT:GuildSettings(self, guildId).alertAtPercent
end

function BankCapacity:Initialize(sv)
    self.sv = sv
    sv.deltas = nil   -- 0.4.1 and older kept history-based estimates here
    self:Listen()
end

-- 1.34.67: the guild bank is counted only while Bank space is turned on.
function BankCapacity:Listen()
    local name = "FurysGuildToolset_Capacity"
    if self.sv.enabled then
        EVENT_MANAGER:RegisterForEvent(name, EVENT_GUILD_BANK_ITEMS_READY, function() self:TakeSnapshot() end)
        EVENT_MANAGER:RegisterForEvent(name, EVENT_GUILD_BANK_ITEM_ADDED, function() self:TakeSnapshot() end)
        EVENT_MANAGER:RegisterForEvent(name, EVENT_GUILD_BANK_ITEM_REMOVED, function() self:TakeSnapshot() end)
    else
        EVENT_MANAGER:UnregisterForEvent(name, EVENT_GUILD_BANK_ITEMS_READY)
        EVENT_MANAGER:UnregisterForEvent(name, EVENT_GUILD_BANK_ITEM_ADDED)
        EVENT_MANAGER:UnregisterForEvent(name, EVENT_GUILD_BANK_ITEM_REMOVED)
    end
end

-- Real count, only possible while the guild bank window is open.
function BankCapacity:TakeSnapshot()
    local guildId = GetSelectedGuildBankId()
    if not guildId or guildId == 0 then return end
    local size = GetBagSize(BAG_GUILDBANK)
    if not size or size == 0 then return end
    self.sv.snapshots[guildId] = { used = GetNumBagUsedSlots(BAG_GUILDBANK), size = size, ts = GetTimeStamp() }
    self:Check(guildId)
    GT.Report:RefreshIfShown()
end

-- Returns used, size, countedTs; nil if this bank was never opened.
function BankCapacity:GetCount(guildId)
    local snap = self.sv.snapshots[guildId]
    if not snap then return nil end
    return snap.used, snap.size, snap.ts
end

function BankCapacity:Check(guildId)
    if not self.sv.enabled or not GT:IsAlertGuild(guildId) then return end
    local used, size = self:GetCount(guildId)
    if not used then return end
    local percent = math.floor(used * 100 / size)
    local alertAt = self:AlertAt(guildId)
    if percent >= alertAt then
        if not self.sv.alerted[guildId] then
            self.sv.alerted[guildId] = true
            U.Alert(zo_strformat(GetString(SI_FURYSGUILDTOOLSET_GUILD_BANK_IS_FULL_SLOTS), U.GuildName(guildId), percent,
                used, size), { tab = "bank", level = "warn" }, "space")
        end
    elseif percent < alertAt - REARM_BELOW_POINTS then
        self.sv.alerted[guildId] = nil
    end
end

function BankCapacity:DescribeGuild(guildId)
    local used, size, ts = self:GetCount(guildId)
    if not used then return GetString(SI_FURYSGUILDTOOLSET_UNKNOWN_OPEN_THIS_GUILD_BANK_ONCE) end
    local percent = math.floor(used * 100 / size)
    local color = percent >= self:AlertAt(guildId) and "FF6666" or "FFFFFF"
    return string.format(GetString(SI_FURYSGUILDTOOLSET_C_SLOTS_COUNTED), color, percent, used, size, U.FormatAgo(ts))
end

-- 2026.12.11.03 (Albert: a whole tab for one or two lines was a waste): no Bank space tab any
-- more. Each guild's count is on its line at the top of the Bank tab (BankWatch:TabSummary).
-- nil while Bank space is off.
function BankCapacity:SpaceText(guildId)
    if not self.sv.enabled then return nil end
    local used, size, ts = self:GetCount(guildId)
    if not used then return GetString(SI_FURYSGUILDTOOLSET_SPACE_NOT_COUNTED_YET_OPEN_ITS) end
    local percent = math.floor(used * 100 / size)
    local full = percent >= self:AlertAt(guildId)
    return string.format(GetString(SI_FURYSGUILDTOOLSET_OF_COUNTED),
        full and string.format(GetString(SI_FURYSGUILDTOOLSET_FULL_NEARLY_FULL), percent) or string.format(GetString(SI_FURYSGUILDTOOLSET_PERCENT_FULL), percent), used, size, U.FormatAgo(ts))
end

function BankCapacity:PrintStatus()
    U.Print(GetString(SI_FURYSGUILDTOOLSET_GUILD_BANK_SPACE))
    for _, guildId in ipairs(U.GetGuildIds()) do
        if GT:IsAlertGuild(guildId) then
            U.Print(GetString(SI_FURYSGUILDTOOLSET_ALERT_AT), U.GuildName(guildId), self:AlertAt(guildId), self:DescribeGuild(guildId))
        else
            U.Print("  %s: %s", U.GuildName(guildId), self:DescribeGuild(guildId))
        end
    end
end

function BankCapacity:BuildSettings(options)
    local sv, defaults = self.sv, self.defaults
    options[#options + 1] = { type = "submenu", name = GetString(SI_FURYSGUILDTOOLSET_BANK_SPACE), state = function() return sv.enabled end, controls = {
        { type = "checkbox", name = GetString(SI_FURYSGUILDTOOLSET_ALERT_WHEN_A_GUILD_BANK_IS), getFunc = function() return sv.enabled end,
          setFunc = function(v) sv.enabled = v; self:Listen() end, default = defaults.enabled },
        { type = "description", text = GetString(SI_FURYSGUILDTOOLSET_THE_GAME_ONLY_SHOWS_GUILD_BANK) },
        GT.Settings:RulesButton(GetString(SI_FURYSGUILDTOOLSET_OPENS_THE_GUILD_RULES_PAGE_WHERE_2)),
    } }
end

-- One guild's bank space alert level, inside that guild's Rules submenu.
function BankCapacity:BuildGuildSettings(controls, guildId)
    local sv, defaults = self.sv, self.defaults
    local g = GT:GuildSettings(self, guildId)
    controls[#controls + 1] = { type = "header", name = "Bank space" }
    controls[#controls + 1] = { type = "slider", name = GetString(SI_FURYSGUILDTOOLSET_ALERT_WHEN_THE_BANK_IS_THIS), min = 50, max = 100, step = 1,
        getFunc = function() return g.alertAtPercent end,
        setFunc = function(v) g.alertAtPercent = v; sv.alerted[guildId] = nil end, default = defaults.alertAtPercent,
        disabled = function() return not sv.enabled end }
end
