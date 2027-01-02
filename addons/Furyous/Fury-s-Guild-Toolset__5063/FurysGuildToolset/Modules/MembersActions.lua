-- Members and Inactive tabs: what the right-click menus do, for one member or all you picked. See Members.lua.

local GT = FurysGuildToolset
local U = GT.Util
local A = GT.Actions
local Members = GT:GetModule("members")
local I = Members.inner
local DAY = I.DAY

-- Invite to group, the way the game's own guild roster does it (TryGroupInviteByName with the
-- character they're on). Online members only, not you, not someone already in your group, and only
-- while the game lets you change your group.
local function InGroup(name)
    local wanted = zo_strlower(name)
    for i = 1, GetGroupSize() do
        if zo_strlower(GetUnitDisplayName(GetGroupUnitTagByIndex(i))) == wanted then return true end
    end
    return false
end

local function CanGroupInvite(guildId, name)
    if name == GetDisplayName() or not IsGroupModificationAvailable() or InGroup(name) then return false end
    local index = GetGuildMemberIndexFromDisplayName(guildId, name)
    if not index then return false end
    local _, _, _, status = GetGuildMemberInfo(guildId, index)
    local hasCharacter = GetGuildMemberCharacterInfo(guildId, index)
    return status ~= PLAYER_STATUS_OFFLINE and hasCharacter
end

local function GroupInvite(guildId, name)
    if not CanGroupInvite(guildId, name) then return false end
    local _, character = GetGuildMemberCharacterInfo(guildId, GetGuildMemberIndexFromDisplayName(guildId, name))
    TryGroupInviteByName(character, false, true)
    return true
end

-- The rest of the game roster's right-click items. Edit note opens the game's own Edit Note box (same
-- guild note the roster shows); Promote/Demote go one rank through the usual Set rank confirm; Tales
-- of Tribute and Add friend work like the roster's.
local function EditNote(guildId, name)
    local index = GetGuildMemberIndexFromDisplayName(guildId, name)
    if not index then
        U.Print(GetString(SI_FURYSGUILDTOOLSET_IS_NO_LONGER_IN), name, U.GuildName(guildId))
        return
    end
    local _, note = GetGuildMemberInfo(guildId, index)
    ZO_Dialogs_ShowDialog("EDIT_NOTE", { displayName = name, note = note or "", changedCallback = function(displayName, newNote)
        local i = GetGuildMemberIndexFromDisplayName(guildId, displayName)   -- again: the roster can change while the box is open
        if not i then
            U.Print(GetString(SI_FURYSGUILDTOOLSET_IS_NO_LONGER_IN_NOTHING_WAS), displayName, U.GuildName(guildId))
            return
        end
        SetGuildMemberNote(guildId, i, newNote)
        zo_callLater(function() GT.Report:RefreshIfShown() end, 1000)
    end })
end

function Members:NoteItem(m)
    if not U.HasPermission(m.guildId, GUILD_PERMISSION_NOTE_EDIT) then return nil end
    return { label = GetString(SI_FURYSGUILDTOOLSET_EDIT_NOTE),
        tip = string.format(GetString(SI_FURYSGUILDTOOLSET_OPENS_THE_GAME_S_EDIT_NOTE_BOX_GUILD_NOTE), m.name, U.GuildName(m.guildId)),
        fn = function() EditNote(m.guildId, m.name) end }
end

-- Promote / Demote one rank, only where your rank allows it (like the game's roster).
local function StepItems(m, done)
    local items = {}
    items[1] = GT.PromotionMail:MenuItem(m)
    local cur = U.GetMemberRank(m.guildId, m.name)
    local mine = U.GetMemberRank(m.guildId, GetDisplayName())
    if not cur or not mine or cur <= mine then return items end
    if cur - 1 > mine and U.HasPermission(m.guildId, GUILD_PERMISSION_PROMOTE) then
        items[#items + 1] = { label = GetString(SI_FURYSGUILDTOOLSET_PROMOTE_ASKS_FIRST),
            tip = string.format(GetString(SI_FURYSGUILDTOOLSET_UP_ONE_RANK_TO_RANK), GetFinalGuildRankName(m.guildId, cur - 1)),
            fn = function() A.SetRank(m.guildId, m.name, cur - 1, done) end }
    end
    if cur < GetNumGuildRanks(m.guildId) and U.HasPermission(m.guildId, GUILD_PERMISSION_DEMOTE) then
        items[#items + 1] = { label = GetString(SI_FURYSGUILDTOOLSET_DEMOTE_ASKS_FIRST),
            tip = string.format(GetString(SI_FURYSGUILDTOOLSET_DOWN_ONE_RANK_TO_RANK), GetFinalGuildRankName(m.guildId, cur + 1)),
            fn = function() A.SetRank(m.guildId, m.name, cur + 1, done) end }
    end
    -- The guild master hands the guild over, as on the game's roster (Promote on someone one rank
    -- below). Asks twice: ours first, then the game's own warning.
    if IsGuildRankGuildMaster(m.guildId, mine) and cur == mine + 1 then
        items[#items + 1] = { label = GetString(SI_FURYSGUILDTOOLSET_MAKE_GUILD_MASTER_ASKS_TWICE),
            tip = string.format(GetString(SI_FURYSGUILDTOOLSET_MAKES_NAME_THE_GUILD_MASTER_OF), m.name, U.GuildName(m.guildId),
                GetFinalGuildRankName(m.guildId, cur)),
            fn = function()
                GT.Theme.Confirm(GetString(SI_FURYSGUILDTOOLSET_MAKE_GUILD_MASTER),
                    string.format(GetString(SI_FURYSGUILDTOOLSET_MAKE_THE_GUILD_MASTER_OF_YOU),
                    m.name, U.GuildName(m.guildId), GetFinalGuildRankName(m.guildId, cur)), GetString(SI_FURYSGUILDTOOLSET_CONTINUE),
                        function()
                    if U.GetMemberRank(m.guildId, m.name) ~= cur then
                        U.Print(GetString(SI_FURYSGUILDTOOLSET_S_RANK_CHANGED_NOTHING_WAS_DONE), m.name)
                        return
                    end
                    local icon = zo_iconFormat(ZO_GetAllianceSymbolIcon(GetGuildAlliance(m.guildId)), 24, 24)
                    ZO_Dialogs_ShowDialog("PROMOTE_TO_GUILDMASTER", { guildId = m.guildId, displayName = m.name },
                        { mainTextParams = { m.name, icon, U.GuildName(m.guildId), GetFinalGuildRankName(m.guildId, cur) } })
                end)
            end }
    end
    return items
end

-- Menu items shared by the Members and Inactive rows. Every change still asks for confirmation.
-- inactive: Inactive tab (they're offline, so no whisper; Kick counts as a kick for inactivity
-- and can send the "welcome back" mail).
function Members:MemberItems(m, inactive)
    local g = self:G(m.guildId)
    local days = tostring(math.floor(m.offlineSecs / DAY))
    local subject = zo_strformat(inactive and g.inactiveSubject or g.contactSubject, m.name, U.GuildName(m.guildId), days, m.limitDays
        or "")
    local text = zo_strformat(inactive and g.inactiveText or g.contactText, m.name, U.GuildName(m.guildId), days, m.limitDays or "")
    local done = function() GT.Report:RefreshIfShown() end
    local items = {}
    local function Add(item) items[#items + 1] = item end
    if inactive then
        Add({ label = GetString(SI_FURYSGUILDTOOLSET_MAIL_THE_WE_MISS_YOU_TEXT),
            fn = function() A.Warn(m.name, subject, text, "mail") end })
        Add({ label = string.format(GetString(SI_FURYSGUILDTOOLSET_MAIL_NAME), m.name),
            fn = function() A.Warn(m.name, "", "", "mail") end })
        Add(GT.Report.CopyItem(m.name))
        Add(GT.Report.TravelItem(m.name))
        Add(GT.Report.HouseItem(m.name))
    else
        for _, item in ipairs(GT.Report.ContactItems(m.name, { noRemove = true, guildId = m.guildId })) do Add(item) end
        if m.online and m.name ~= GetDisplayName() and IsGroupModificationAvailable()
                and not InGroup(m.name) then   -- full check at the click
            Add({ label = GetString(SI_FURYSGUILDTOOLSET_INVITE_TO_GROUP),
                tip = string.format(GetString(SI_FURYSGUILDTOOLSET_SENDS_NAME_A_GROUP_INVITE), m.name),
                fn = function() GroupInvite(m.guildId, m.name) end })
        end
        if m.online and not ZO_IsTributeLocked() then
            Add({ label = GetString(SI_FURYSGUILDTOOLSET_INVITE_TO_TALES_OF_TRIBUTE),
                tip = string.format(GetString(SI_FURYSGUILDTOOLSET_SENDS_NAME_A_TALES_OF_TRIBUTE_INVITE), m.name),
                fn = function() InviteToTributeByDisplayName(m.name) end })
        end
        if not IsFriend(m.name) then
            Add({ label = GetString(SI_FURYSGUILDTOOLSET_ADD_FRIEND),
                tip = string.format(GetString(SI_FURYSGUILDTOOLSET_OPENS_THE_GAME_S_FRIEND_REQUEST_BOX_FOR), m.name),
                fn = function() ZO_Dialogs_ShowDialog("REQUEST_FRIEND", { name = m.name }) end })
        end
        Add({ label = GetString(SI_FURYSGUILDTOOLSET_WHISPER_THE_CONTACT_TEXT),
            fn = function() A.Warn(m.name, subject, text, "whisper") end })
        Add({ label = GetString(SI_FURYSGUILDTOOLSET_MAIL_THE_CONTACT_TEXT), fn = function() A.Warn(m.name, subject, text, "mail") end })
        -- The join welcome again, for when Enter was missed. Only for guilds with welcomes turned on
        -- (Guild Toolset - Recruiting settings > New members).
        local welcome = GT.Recruit:WelcomeFor(m.guildId)
        if welcome and zo_strtrim(welcome.text or "") ~= "" then
            Add({ label = GetString(SI_FURYSGUILDTOOLSET_SAY_WELCOME_IN_GUILD_CHAT),
                tip = string.format(GetString(SI_FURYSGUILDTOOLSET_PUTS_THIS_GUILD_S_WELCOME_FOR_IN_CHAT), m.name, U.GuildName(m.guildId)),
                fn = function() GT.Recruit:WelcomeInChat(m.guildId, m.name, true) end })
        end
        if #GT.Raffle:GiftRaffles() > 0 then
            Add({ label = GetString(SI_FURYSGUILDTOOLSET_GIVE_RAFFLE_TICKETS),
                submenu = function() return GT.Raffle:GiftEntries(m.name) end })
        end
    end
    local note = self:NoteItem(m)
    if note then Add(note) end
    for _, item in ipairs(StepItems(m, done)) do Add(item) end
    local oldRank = m.rankIndex and self:OldRankItem(m)
    if oldRank then Add(oldRank) end
    Add({ label = GetString(SI_FURYSGUILDTOOLSET_SET_RANK), submenu = function() return A.RankEntries(m.guildId, m.name, done) end })
    Add({ label = GetString(SI_FURYSGUILDTOOLSET_KICK_ASKS_FIRST), divider = true, fn = function()
        A.Kick(m.guildId, m.name, false, nil, done, inactive and { days = math.floor(m.offlineSecs / DAY), limitDays = m.limitDays } or nil)
    end })
    Add({ label = GetString(SI_FURYSGUILDTOOLSET_KICK_AND_BLACKLIST_ASKS_FIRST),
        fn = function() A.Kick(m.guildId, m.name, true, g.removeNote, done) end })
    if inactive then
        Add({ label = GetString(SI_FURYSGUILDTOOLSET_DISMISS_UNTIL_THEY_LOG_IN_AND), fn = function() self:Dismiss(m) end })
    end
    return items
end

-- The member items on names in the Events tab too. The Events menu already has Whisper, Invite, Mail,
-- Copy, Set rank and Kick, so these are the rest of the Members tab's items. EventItems: the ones that
-- don't depend on a guild.
local function MemberIn(guildId, name)
    local index = GetGuildMemberIndexFromDisplayName(guildId, name)
    if not index then return nil end
    local _, _, _, status = GetGuildMemberInfo(guildId, index)
    return { guildId = guildId, name = name, online = status ~= PLAYER_STATUS_OFFLINE, offlineSecs = 0 }
end

local function TheirGuilds(name)
    local found = {}
    for _, guildId in ipairs(U.GetGuildIds()) do
        local m = MemberIn(guildId, name)
        if m then found[#found + 1] = m end
    end
    return found
end

function Members:EventItems(name)
    if not name or name == "" or name == GetDisplayName() then return {} end
    local items = {}
    local function Add(item) if item then items[#items + 1] = item end end
    local online = false
    for _, m in ipairs(TheirGuilds(name)) do online = online or m.online end
    if online and not ZO_IsTributeLocked() then
        Add({ label = GetString(SI_FURYSGUILDTOOLSET_INVITE_TO_TALES_OF_TRIBUTE),
            tip = string.format(GetString(SI_FURYSGUILDTOOLSET_SENDS_NAME_A_TALES_OF_TRIBUTE_INVITE), name),
            fn = function() InviteToTributeByDisplayName(name) end })
    end
    if not IsFriend(name) then
        Add({ label = GetString(SI_FURYSGUILDTOOLSET_ADD_FRIEND),
            tip = string.format(GetString(SI_FURYSGUILDTOOLSET_OPENS_THE_GAME_S_FRIEND_REQUEST_BOX_FOR), name),
            fn = function() ZO_Dialogs_ShowDialog("REQUEST_FRIEND", { name = name }) end })
    end
    Add(GT.Report.TravelItem(name))
    Add(GT.Report.HouseItem(name))
    Add(GT.BankReport.MenuItem(name))
    if #GT.Raffle:GiftRaffles() > 0 then
        Add({ label = GetString(SI_FURYSGUILDTOOLSET_GIVE_RAFFLE_TICKETS), submenu = function() return GT.Raffle:GiftEntries(name) end })
    end
    return items
end

function Members:EventGuildItems(name)
    if not name or name == "" or name == GetDisplayName() then return {} end
    local guilds = TheirGuilds(name)
    local items = {}
    local done = function() GT.Report:RefreshIfShown() end
    for _, m in ipairs(guilds) do
        local suffix = #guilds > 1 and (" (" .. U.GuildName(m.guildId) .. ")") or ""
        local function Add(item)
            if not item then return end
            item.label = item.label .. suffix
            items[#items + 1] = item
        end
        local welcome = GT.Recruit:WelcomeFor(m.guildId)
        if welcome and zo_strtrim(welcome.text or "") ~= "" then
            Add({ label = GetString(SI_FURYSGUILDTOOLSET_SAY_WELCOME_IN_GUILD_CHAT),
                tip = string.format(GetString(SI_FURYSGUILDTOOLSET_PUTS_THIS_GUILD_S_WELCOME_FOR_IN_CHAT), name, U.GuildName(m.guildId)),
                fn = function() GT.Recruit:WelcomeInChat(m.guildId, name, true) end })
        end
        Add(self:NoteItem(m))
        for _, item in ipairs(StepItems(m, done)) do Add(item) end
    end
    return items
end

-- What the "N selected" button offers on the Members tab. list = { { name =,
-- guildId = }, ... }. Rank and kick work on one guild at a time, ask first with the names, and
-- then go one member at a time (GT.Report:RunBulk).
function Members:BulkItems(list)
    local items = { GT.Report.CopyNamesItem(list) }
    -- Group invites work across guilds (one per person, 1.5 s apart).
    local invite = {}
    for _, entry in ipairs(list) do
        if CanGroupInvite(entry.guildId, entry.name) then invite[#invite + 1] = entry end
    end
    if #invite > 0 then
        items[#items + 1] = { label = string.format(GetString(SI_FURYSGUILDTOOLSET_INVITE_TO_GROUP_2), #invite),
            tip = GetString(SI_FURYSGUILDTOOLSET_SENDS_A_GROUP_INVITE_TO_EACH),
            fn = function()
                GT.Report:RunBulk(GT.Report:GetTab("members"), GetString(SI_FURYSGUILDTOOLSET_GROUP_INVITES), invite, function(entry)
                    return GroupInvite(entry.guildId, entry.name)
                end)
            end }
    end
    local guildId = list[1] and list[1].guildId
    for _, entry in ipairs(list) do
        if entry.guildId ~= guildId then guildId = nil break end
    end
    if not guildId then
        items[#items + 1] = { label = GetString(SI_FURYSGUILDTOOLSET_SET_RANK_AND_KICK_PICK_ROWS), fn = function()
            U.Print(GetString(SI_FURYSGUILDTOOLSET_SET_RANK_AND_KICK_WORK_ON))
        end }
        return items
    end
    local mine = U.GetMemberRank(guildId, GetDisplayName())
    if not mine then return items end
    if U.HasPermission(guildId, GUILD_PERMISSION_PROMOTE) or U.HasPermission(guildId, GUILD_PERMISSION_DEMOTE) then
        items[#items + 1] = { label = string.format(GetString(SI_FURYSGUILDTOOLSET_SET_RANK_OF), #list), submenu = function()
            local entries = {}
            for rankIndex = mine + 1, GetNumGuildRanks(guildId) do
                local index = rankIndex
                entries[#entries + 1] = { label = string.format(GetString(SI_FURYSGUILDTOOLSET_RANK_ASKS_FIRST),
                    GetFinalGuildRankName(guildId, index)),
                    callback = function() self:BulkSetRank(guildId, list, index) end }
            end
            if #entries == 0 then entries[1] = { label = GetString(SI_FURYSGUILDTOOLSET_NO_RANK_BELOW_YOURS), callback = function() end,
                    disabled = true } end
            return entries
        end }
    end
    if U.HasPermission(guildId, GUILD_PERMISSION_REMOVE) then
        items[#items + 1] = { divider = true,
            label = string.format(GetString(SI_FURYSGUILDTOOLSET_KICK_FROM_ASKS_FIRST), #list, U.GuildName(guildId)),
            fn = function() self:BulkKick(guildId, list) end }
    end
    return items
end

-- The picked members you can act on: still members, below your rank, not yourself.
local function BulkTargets(guildId, list, keep)
    local mine = U.GetMemberRank(guildId, GetDisplayName())
    local targets = {}
    for _, entry in ipairs(list) do
        local theirs = U.GetMemberRank(guildId, entry.name)
        if mine and theirs and theirs > mine and entry.name ~= GetDisplayName() and (not keep or keep(theirs)) then
            targets[#targets + 1] = entry
        end
    end
    return targets
end

function Members:BulkSetRank(guildId, list, rankIndex)
    local canUp = U.HasPermission(guildId, GUILD_PERMISSION_PROMOTE)
    local canDown = U.HasPermission(guildId, GUILD_PERMISSION_DEMOTE)
    local function Allowed(theirs)
        if theirs == rankIndex then return false end
        if rankIndex < theirs then return canUp end
        return canDown
    end
    local targets = BulkTargets(guildId, list, Allowed)
    local rankName = GetFinalGuildRankName(guildId, rankIndex)
    if #targets == 0 then
        U.Print(GetString(SI_FURYSGUILDTOOLSET_NOBODY_YOU_PICKED_CAN_BE_SET), rankName)
        return
    end
    local skipped = #list - #targets
    local promoted = {}
    for _, entry in ipairs(targets) do
        if rankIndex < U.GetMemberRank(guildId, entry.name) then promoted[#promoted + 1] = entry.name end
    end
    local mailLine = GT.PromotionMail:ConfirmLine(guildId, promoted, rankIndex)
    GT.Theme.Confirm(GetString(SI_FURYSGUILDTOOLSET_SET_GUILD_RANK),
        string.format(GetString(SI_FURYSGUILDTOOLSET_SET_MEMBERS_IN_TO_THEY_ARE_DONE),
            string.format(GetString(#targets == 1 and SI_FURYSGUILDTOOLSET_N_MEMBER_ONE or SI_FURYSGUILDTOOLSET_N_MEMBERS_MANY), #targets),
                U.GuildName(guildId), rankName, GT.Report.NameList(targets),
            skipped > 0 and string.format(GetString(SI_FURYSGUILDTOOLSET_LEFT_OUT_ALREADY_THAT_RANK_AT), skipped) or "",
            math.ceil(#targets * GT.Report.BULK_GAP_MS / 1000)) .. (mailLine and ("\n\n" .. mailLine) or ""),
        GetString(SI_FURYSGUILDTOOLSET_SET_RANK), function()
            GT.Report:RunBulk(GT.Report:GetTab("members"), string.format(GetString(SI_FURYSGUILDTOOLSET_SET_RANK_TO_RANK), rankName),
                targets, function(entry)
                local theirs = U.GetMemberRank(guildId, entry.name)
                if not theirs or not Allowed(theirs) then return false end
                if rankIndex < theirs then GT.PromotionMail:Expect(guildId, entry.name, rankIndex) end
                GuildSetRank(guildId, entry.name, rankIndex)
                return true
            end)
        end)
end

function Members:BulkKick(guildId, list)
    local targets = BulkTargets(guildId, list)
    if #targets == 0 then
        U.Print(GetString(SI_FURYSGUILDTOOLSET_NOBODY_YOU_PICKED_CAN_BE_KICKED), U.GuildName(guildId))
        return
    end
    local skipped = #list - #targets
    -- Members with a guild note are listed with it, so nobody on vacation gets kicked by mistake.
    local notes = {}
    for _, entry in ipairs(targets) do
        local note = GT.Actions.MemberNote(guildId, entry.name)
        if note ~= "" then notes[#notes + 1] = entry.name .. ": " .. note end
    end
    if #notes > 8 then
        local more = #notes - 8
        for i = #notes, 9, -1 do notes[i] = nil end
        notes[9] = string.format(GetString(SI_FURYSGUILDTOOLSET_AND_MORE_WITH_A_NOTE), more)
    end
    local noteText = (#notes > 0)
        and string.format(GetString(SI_FURYSGUILDTOOLSET_THESE_HAVE_A_MEMBER_NOTE_READ_NOTES), table.concat(notes, "\n")) or ""
    GT.Theme.Confirm(string.format(GetString(SI_FURYSGUILDTOOLSET_KICK_FROM_GUILD), U.GuildName(guildId)),
        string.format(GetString(SI_FURYSGUILDTOOLSET_KICK_MEMBERS_FROM_NO_MAIL_IS_SENT),
            string.format(GetString(#targets == 1 and SI_FURYSGUILDTOOLSET_N_MEMBER_ONE or SI_FURYSGUILDTOOLSET_N_MEMBERS_MANY), #targets),
                U.GuildName(guildId), GT.Report.NameList(targets),
            skipped > 0 and string.format(GetString(SI_FURYSGUILDTOOLSET_LEFT_OUT_AT_OR_ABOVE_YOUR), skipped) or "", noteText,
            math.ceil(#targets * GT.Report.BULK_GAP_MS / 1000)),
        string.format(GetString(SI_FURYSGUILDTOOLSET_KICK_N), #targets), function()
            GT.Report:RunBulk(GT.Report:GetTab("members"),
                string.format(GetString(SI_FURYSGUILDTOOLSET_KICK_FROM_GUILD), U.GuildName(guildId)), targets, function(entry)
                local theirs = U.GetMemberRank(guildId, entry.name)
                local mine = U.GetMemberRank(guildId, GetDisplayName())
                if not theirs or not mine or theirs <= mine then return false end
                GuildRemove(guildId, entry.name)
                return true
            end)
        end, nil, "danger")
end

-- Promotion mail: congratulations with the bank rules for someone you promote.

local PromotionMail = { waiting = {} }
GT.PromotionMail = PromotionMail

local RANK_EVENT = "FurysGuildToolset_PromotionMail"
local RANK_WAIT_MS = 30000   -- no word from the game about the new rank for this long = not promoted

-- Only for ranks that may take from the bank: the rules mean nothing to the others.
function PromotionMail:IsFor(guildId, rankIndex)
    return GT:IsAlertGuild(guildId) and GT:GetModule("bank"):G(guildId).promoteMail
        and DoesGuildRankHavePermission(guildId, rankIndex, GUILD_PERMISSION_BANK_WITHDRAW)
end

-- A rank's name can hold a color, which would color the rest of the mail too.
local function PlainRankName(guildId, rankIndex)
    return (GetFinalGuildRankName(guildId, rankIndex):gsub("|c%x%x%x%x%x%x", ""):gsub("|r", ""))
end

-- The bank rules, and under them the "warn at" limits as they are set now.
local function RulesWithLimits(guildId)
    local bank = GT:GetModule("bank")
    local g, lines = bank:G(guildId), { bank:GetBankRules(guildId) }
    local function Add(amount)
        lines[#lines + 1] = zo_strformat(GetString(SI_FURYSGUILDTOOLSET_PROMOTION_MAIL_LIMIT), amount, bank:PeriodLabel(guildId))
    end
    if bank.sv.enabled and g.warnAt > 0 then
        Add(zo_strformat(GetString(g.countMode == "withdrawals" and SI_FURYSGUILDTOOLSET_N_STACKS or SI_FURYSGUILDTOOLSET_N_ITEMS),
            g.warnAt))
    end
    if bank.sv.enabled and g.goldWarnAt > 0 then Add(LibFury.Num(g.goldWarnAt) .. "g") end
    return zo_strtrim(table.concat(lines, "\n"))
end

function PromotionMail:Body(guildId, name, rankIndex)
    local g = GT:GetModule("bank"):G(guildId)
    local demoteTo = g.demoteToRank > 0 and g.demoteToRank or GetNumGuildRanks(guildId)
    local values = { name, PlainRankName(guildId, rankIndex), U.GuildName(guildId), PlainRankName(guildId, demoteTo), "",
        RulesWithLimits(guildId) }
    local body = g.promoteText:gsub("<<(%d)>>", function(n) return values[tonumber(n)] or "" end)
    return zo_strtrim((body:gsub("\n\n\n+", "\n\n")))
end

-- The line in the question before a promotion: that a mail goes out, or that it can't because it is too long.
function PromotionMail:ConfirmLine(guildId, names, rankIndex)
    if #names == 0 or not self:IsFor(guildId, rankIndex) then return nil end
    local longest = 0
    for _, name in ipairs(names) do longest = math.max(longest, ZoUTF8StringLength(self:Body(guildId, name, rankIndex))) end
    if longest > MAIL_MAX_BODY_CHARACTERS then
        return string.format(GetString(SI_FURYSGUILDTOOLSET_PROMOTION_MAIL_TOO_LONG), longest, MAIL_MAX_BODY_CHARACTERS)
    end
    return GetString(SI_FURYSGUILDTOOLSET_PROMOTION_MAIL_GOES_OUT)
end

local function WaitKey(guildId, name) return guildId .. ":" .. zo_strlower(name) end

function PromotionMail:Take(key)
    local wait = self.waiting[key]
    self.waiting[key] = nil
    if not next(self.waiting) then
        EVENT_MANAGER:UnregisterForEvent(RANK_EVENT, EVENT_GUILD_MEMBER_RANK_CHANGED)
    end
    return wait
end

-- Called right before the promotion. The mail goes out once the game reports the new rank.
function PromotionMail:Expect(guildId, name, rankIndex)
    if not self:IsFor(guildId, rankIndex) then return end
    if ZoUTF8StringLength(self:Body(guildId, name, rankIndex)) > MAIL_MAX_BODY_CHARACTERS then return end
    if not next(self.waiting) then
        EVENT_MANAGER:RegisterForEvent(RANK_EVENT, EVENT_GUILD_MEMBER_RANK_CHANGED, function(_, inGuild, who, newRank)
            local wait = self.waiting[WaitKey(inGuild, who)]
            if wait and wait.rankIndex == newRank then self:Send(self:Take(WaitKey(inGuild, who))) end
        end)
    end
    local key, wait = WaitKey(guildId, name), { guildId = guildId, name = name, rankIndex = rankIndex }
    self.waiting[key] = wait
    zo_callLater(function()
        if self.waiting[key] ~= wait then return end
        self:Take(key)
        if U.GetMemberRank(guildId, name) == rankIndex then
            self:Send(wait)
        else
            U.Print(GetString(SI_FURYSGUILDTOOLSET_PROMOTION_MAIL_NO_RANK), name)
        end
    end, RANK_WAIT_MS)
end

-- The text is made when the mail leaves. Someone who has another rank again by then gets none.
function PromotionMail:Send(wait)
    local function Build()
        if U.GetMemberRank(wait.guildId, wait.name) ~= wait.rankIndex then return nil end
        return GetString(SI_FURYSGUILDTOOLSET_PROMOTION_MAIL_SUBJECT), self:Body(wait.guildId, wait.name, wait.rankIndex)
    end
    A.SendMailNow(wait.name, "", "", function(ok, why)
        if ok then
            U.Print(GetString(SI_FURYSGUILDTOOLSET_PROMOTION_MAIL_SENT), wait.name, U.GuildName(wait.guildId))
        elseif why ~= "skipped" then
            U.Print(GetString(SI_FURYSGUILDTOOLSET_PROMOTION_MAIL_FAILED), wait.name, why or GetString(SI_FURYSGUILDTOOLSET_UNKNOWN))
        end
    end, Build)
end

-- The same mail by hand, for one that failed or to read it first: it opens filled in, you press Send.
function PromotionMail:MenuItem(m)
    local rankIndex = U.GetMemberRank(m.guildId, m.name)
    if not rankIndex or m.name == GetDisplayName() or not self:IsFor(m.guildId, rankIndex) then return nil end
    return { label = GetString(SI_FURYSGUILDTOOLSET_PROMOTION_MAIL_WRITE), tip = GetString(SI_FURYSGUILDTOOLSET_PROMOTION_MAIL_WRITE_TIP),
        fn = function()
            A.Warn(m.name, GetString(SI_FURYSGUILDTOOLSET_PROMOTION_MAIL_SUBJECT), self:Body(m.guildId, m.name, rankIndex), "mail")
        end }
end
