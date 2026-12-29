-- Trader week, congratulations: the mail to a seller, and shout-outs and the top ten for guild chat.

local GT = FurysGuildToolset
local U = GT.Util
local TraderWeek = GT:GetModule("trader")
local RankSellers = TraderWeek.RankSellers

local function Ordinal(n)
    if LibFury.LANG ~= "en" then return string.format(GetString(SI_FURYSGUILDTOOLSET_OUT_ORDINAL), n) end
    local tens = n % 100
    if tens >= 11 and tens <= 13 then return n .. "th" end
    local last = n % 10
    if last == 1 then return n .. "st" end
    if last == 2 then return n .. "nd" end
    if last == 3 then return n .. "rd" end
    return n .. "th"
end

-- "this week", "last week", "the week of Nov 10" or "of all time".
function TraderWeek:SelectedPeriodText()
    local offset = self.sv.memberFilter.weekOffset
    if offset < 0 then return GetString(SI_FURYSGUILDTOOLSET_OUT_PERIOD_ALL) end
    if offset == 0 then return GetString(SI_FURYSGUILDTOOLSET_OUT_PERIOD_THIS) end
    if offset == 1 then return GetString(SI_FURYSGUILDTOOLSET_OUT_PERIOD_LAST) end
    -- os.date only knows English month names: other languages get a number date.
    local day = LibFury.LANG == "en" and os.date("%b %d", self:SelectedWeekStart()) or os.date("%Y-%m-%d", self:SelectedWeekStart())
    return string.format(GetString(SI_FURYSGUILDTOOLSET_OUT_PERIOD_WEEK_OF), day)
end

-- e: a Member sales entry with rank (by Sold for, within its guild) and sellers (how many sold).
-- The mail is only filled in; nothing is sent until you press Send.
function TraderWeek:CongratsMail(e)
    local m, rank, guild = e.m, e.rank, U.GuildName(e.g)
    local period = self:SelectedPeriodText()
    local subject = rank == 1 and string.format(GetString(SI_FURYSGUILDTOOLSET_OUT_SUBJ_1), period)
        or string.format(GetString(SI_FURYSGUILDTOOLSET_OUT_SUBJ_N), rank, period)
    local where = (rank == 1 and string.format(GetString(SI_FURYSGUILDTOOLSET_OUT_WHERE_1), period, guild)
        or string.format(GetString(SI_FURYSGUILDTOOLSET_OUT_WHERE_N), Ordinal(rank), period, guild))
        .. (e.sellers > 1 and string.format(GetString(SI_FURYSGUILDTOOLSET_OUT_OUT_OF), e.sellers) or "")
    local opener
    if rank == 1 then
        opener = string.format(GetString(SI_FURYSGUILDTOOLSET_OUT_OPEN_1), where)
    elseif rank <= 3 then
        opener = string.format(GetString(SI_FURYSGUILDTOOLSET_OUT_OPEN_3), where)
    elseif rank <= 10 then
        opener = string.format(GetString(SI_FURYSGUILDTOOLSET_OUT_OPEN_10), where)
    else
        opener = string.format(GetString(SI_FURYSGUILDTOOLSET_OUT_OPEN_ELSE), where)
    end
    local listings = string.format(m.s == 1 and GetString(SI_FURYSGUILDTOOLSET_OUT_LISTINGS_1)
        or GetString(SI_FURYSGUILDTOOLSET_OUT_LISTINGS_N), LibFury.Num(m.s))
    local body = string.format(GetString(SI_FURYSGUILDTOOLSET_OUT_CONGRATS_BODY),
        e.name, opener, listings, U.FormatGold(m.v), U.FormatGold(m.x),
        guild, GetDisplayName())
    return subject, body
end

-- Guild chat shout-outs. The addon can't send chat itself: it puts the text in the guild chat box
-- and you press Enter. A long top ten is split into parts.

local MAX_CHAT = 350
local CHAT_EVENT_NAME = "FurysGuildToolset_TraderWeekChat"

local function GuildChannel(guildId)
    for i = 1, GetNumGuilds() do
        if GetGuildId(i) == guildId then return _G["CHAT_CHANNEL_GUILD_" .. i] end
    end
end

function TraderWeek:NextChatPart()
    local post = self.chatPost
    local text = table.remove(post.parts, 1)
    if #post.parts == 0 then
        self.chatPost = nil
        EVENT_MANAGER:UnregisterForEvent(CHAT_EVENT_NAME, EVENT_CHAT_MESSAGE_CHANNEL)
    end
    StartChatInput(text, post.channel)
    if post.total > 1 then
        U.Print(GetString(SI_FURYSGUILDTOOLSET_PART_OF_IS_IN_THE_GUILD), post.total - #post.parts, post.total,
            #post.parts > 0 and (GetString(SI_FURYSGUILDTOOLSET_AND_THE_NEXT_PART_FOLLOWS)) or "")
    else
        U.Print(GetString(SI_FURYSGUILDTOOLSET_YOUR_POST_IS_IN_THE_GUILD))
    end
end

function TraderWeek:PostToGuild(guildId, parts)
    if CHAT_SYSTEM:IsTextEntryOpen() then
        U.Print(GetString(SI_FURYSGUILDTOOLSET_YOU_RE_TYPING_IN_CHAT_SEND))
        return
    end
    self.chatPost = { channel = GuildChannel(guildId), parts = parts, total = #parts }
    EVENT_MANAGER:UnregisterForEvent(CHAT_EVENT_NAME, EVENT_CHAT_MESSAGE_CHANNEL)
    if #parts > 1 then
        local me = GetDisplayName()
        EVENT_MANAGER:RegisterForEvent(CHAT_EVENT_NAME, EVENT_CHAT_MESSAGE_CHANNEL,
            function(_, channelType, _, _, _, fromDisplayName)
                local post = self.chatPost
                if post and channelType == post.channel and fromDisplayName == me then
                    zo_callLater(function()
                        if self.chatPost == post and not CHAT_SYSTEM:IsTextEntryOpen() then
                            self:NextChatPart()
                        end
                    end, 300)
                end
            end)
    end
    self:NextChatPart()
end

function TraderWeek:ShoutOutText(e)
    local m = e.m
    local period = self:SelectedPeriodText()
    local sales = string.format(m.s == 1 and GetString(SI_FURYSGUILDTOOLSET_OUT_SALES_1) or GetString(SI_FURYSGUILDTOOLSET_OUT_SALES_N),
        LibFury.Num(m.s))
    if e.rank == 1 then
        return string.format(GetString(SI_FURYSGUILDTOOLSET_OUT_SHOUT_1), e.name, period, sales, U.FormatGold(m.v), U.FormatGold(m.x))
    end
    return string.format(GetString(SI_FURYSGUILDTOOLSET_OUT_SHOUT_N), e.name, e.rank, period, sales, U.FormatGold(m.v), U.FormatGold(m.x))
end

-- Top ten sellers of one guild for the selected week (or all weeks), split into chat-sized parts.
function TraderWeek:TopTenParts(guildId)
    local list = self:GetMemberList()
    RankSellers(list)
    local top = {}
    for _, e in ipairs(list) do
        if e.g == guildId and e.rank and e.rank <= 10 then top[#top + 1] = e end
    end
    if #top == 0 then return nil end
    table.sort(top, function(a, b) return a.m.v > b.m.v end)
    local entries = {}
    for _, e in ipairs(top) do
        entries[#entries + 1] = string.format("#%d %s %s", e.rank, e.name, U.FormatGold(e.m.v))
    end
    local header = string.format(GetString(SI_FURYSGUILDTOOLSET_OUT_TOP_HEADER), self:SelectedPeriodText()) .. " "
    local closing = " " .. GetString(SI_FURYSGUILDTOOLSET_OUT_TOP_CLOSING)
    local parts, line = {}, header
    for _, entry in ipairs(entries) do
        local sep = (line == header or line == "") and "" or ", "
        if #line + #sep + #entry > MAX_CHAT then
            parts[#parts + 1] = line .. ","
            line, sep = "", ""
        end
        line = line .. sep .. entry
    end
    if #line + #closing <= MAX_CHAT then
        parts[#parts + 1] = line .. "." .. closing
    else
        parts[#parts + 1] = line .. "."
        parts[#parts + 1] = zo_strtrim(closing)
    end
    return parts
end

function TraderWeek:PostTopTen(guildId)
    local parts = self:TopTenParts(guildId)
    if not parts then
        U.Print(GetString(SI_FURYSGUILDTOOLSET_NOBODY_IN_SOLD_ANYTHING), U.GuildName(guildId), self:SelectedPeriodText())
        return
    end
    self:PostToGuild(guildId, parts)
end

-- Right-click menu on a member: start a whisper or a mail to them. A member who sold gets
-- a congratulations mail filled in. Nothing is sent until you press Enter or Send.
function TraderWeek:ContactMenu(control, e)
    ClearMenu()
    AddCustomMenuItem(string.format(GetString(SI_FURYSGUILDTOOLSET_WHISPER_NAME), e.name),
        function() GT.Actions.Warn(e.name, "", "", "whisper") end)
    AddCustomMenuItem(string.format(GetString(SI_FURYSGUILDTOOLSET_MAIL_NAME), e.name), function()
        if e.rank then
            local subject, body = self:CongratsMail(e)
            GT.Actions.Warn(e.name, subject, body, "mail")
        else
            GT.Actions.Warn(e.name, "", "", "mail")
        end
    end)
    AddCustomMenuItem(string.format(GetString(SI_FURYSGUILDTOOLSET_COPY_TEXT), e.name), function() GT.Report:ShowCopy(e.name) end)
    for _, item in ipairs({ GT.Report.TravelItem(e.name), GT.Report.HouseItem(e.name) }) do
        AddCustomMenuItem(item.label, function() GT.Report.HideTip(); item.fn() end, nil, nil, nil, nil, nil, nil, nil,
            function(itemControl) GT.Report.ShowMenuTip(itemControl, item.tip) end, GT.Report.HideTip)
    end
    if e.rank then
        AddCustomMenuItem(string.format(GetString(SI_FURYSGUILDTOOLSET_SHOUT_OUT_NAME_IN_GUILD_CHAT), e.name), function()
            self:PostToGuild(e.g, { self:ShoutOutText(e) })
        end)
    end
    -- Kick and Kick and blacklist, as on member names in every other tab. Under a line, apart from the
    -- everyday items.
    local removeItems = GT.Report.RemoveItems(e.name, { guildId = e.g })
    if #removeItems > 0 then AddCustomMenuItem("-") end
    for _, item in ipairs(removeItems) do
        AddCustomMenuItem(item.label, function() GT.Report.HideTip(); item.fn() end, nil, nil, nil, nil, nil, nil, nil,
            function(itemControl) GT.Report.ShowMenuTip(itemControl, item.tip) end, GT.Report.HideTip)
    end
    ShowMenu(control)
end
