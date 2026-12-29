-- Recruiting, scoreboard. Every ad you post is noted (when, which zone, which wording).

local GT = FurysGuildToolset
local U = GT.Util
local A = GT.Actions
local Recruit = GT.Recruit
local MAX_ADS, SCORE_KEEP_SECONDS, Short = Recruit.MAX_ADS, Recruit.SCORE_KEEP_SECONDS, Recruit.Short
local Plain = Recruit.Plain

local function AdKey(text)
    local plain = Plain(text)
    local h = 5381
    for i = 1, #plain do h = (h * 33 + plain:byte(i)) % 4294967296 end
    return string.format("%08x", h)
end

local function SplitPost(line)
    local ts, zoneId, key = line:match("^(%d+):(%d+):(%w*)$")
    return tonumber(ts), tonumber(zoneId), key
end

local function SplitJoin(line)
    local ts, zoneId, key, how, name = line:match("^(%d+):(%d+):(%w*):(%a+):(.*)$")
    return tonumber(ts), tonumber(zoneId), key, how, name
end

-- The zone as the tour counts it (a delve or city counts as the zone it is in).
function Recruit:TourZoneId(zoneId)
    self:Zones()
    if self.zoneIds and self.zoneIds[zoneId] then return zoneId end
    return GetParentZoneId(zoneId)
end

function Recruit:RecordPost(zoneId, adNumber)
    if not self.sv.score then return end
    local text = self:AdText(adNumber)
    local key = AdKey(text)
    self.sv.adNames[key] = Short(text, 120)
    self.sv.adPosts[#self.sv.adPosts + 1] = string.format("%d:%d:%s", GetTimeStamp(), zoneId, key)
end

-- Was this person invited by you, or did you accept their application just now? (Doesn't
-- clear anything: the welcome asks the same question right after.)
function Recruit:BroughtInByYou(guildId, name)
    if self.sv.invited[guildId .. ":" .. name] then return true end
    local at = self.acceptedAt[guildId]
    return at ~= nil and GetTimeStamp() - at <= 60
end

-- When they first reached you (keyword whisper or your invite), kept for the scoreboard. The first
-- contact counts: a second whisper doesn't move it.
function Recruit:NoteContact(guildId, name)
    local key = guildId .. ":" .. name
    if not self.sv.contactAt[key] then self.sv.contactAt[key] = GetTimeStamp() end
end

-- Newest post at or before a moment, no older than the window. With zoneId, only posts there.
function Recruit:PostBefore(moment, zoneId)
    local window = self.sv.scoreMinutes * 60
    local posts = self.sv.adPosts
    for i = #posts, 1, -1 do
        local ts, postZone = SplitPost(posts[i])
        if ts and ts <= moment then
            if moment - ts > window then return nil end
            if not zoneId or postZone == zoneId then return posts[i] end
        end
    end
end

function Recruit:CountJoin(guildId, name)
    local index = GetGuildMemberIndexFromDisplayName(guildId, name)
    if not index then return end
    local now = GetTimeStamp()
    local _, _, _, _, _, _, _, theirZone = GetGuildMemberCharacterInfo(guildId, index)
    if theirZone and theirZone ~= 0 then theirZone = self:TourZoneId(theirZone) else theirZone = nil end
    local key = guildId .. ":" .. name
    local found, how
    -- Zone match: your ad in the zone they are in, within the window before the join.
    if theirZone then
        found = self:PostBefore(now, theirZone)
        if found then how = "zone" end
    end
    -- By time: you brought them in, so your last post before they first whispered you or you invited
    -- them gets the join, even if they accept hours later. For an accepted application the game gives
    -- no arrival time, so the accept counts as the contact.
    if not found and self:BroughtInByYou(guildId, name) then
        local contact = self.sv.contactAt[key] or self.sv.invited[key] or now
        found = self:PostBefore(contact)
        if found then how = "time" end
    end
    self.sv.contactAt[key] = nil
    local line
    if found then
        local _, zoneId, adKey = SplitPost(found)
        line = string.format("%d:%d:%s:%s:%s", now, zoneId, adKey, how, name)
        U.Tell("recruit", "minor", GetString(SI_FURYSGUILDTOOLSET_SCOREBOARD_S_JOIN_COUNTS_FOR_YOUR), name, self:ZoneName(zoneId),
            how == "zone" and (GetString(SI_FURYSGUILDTOOLSET_ZONE_MATCH)) or GetString(SI_FURYSGUILDTOOLSET_BY_TIME))
    else
        line = string.format("%d:%d::other:%s", now, theirZone or 0, name)
    end
    self.sv.adJoins[#self.sv.adJoins + 1] = line
    GT.Report:RefreshIfShown()
end

function Recruit:PruneScore(now)
    local sv = self.sv
    local function Keep(list, split)
        local kept = {}
        for _, line in ipairs(list) do
            local ts = split(line)
            if ts and now - ts <= SCORE_KEEP_SECONDS then kept[#kept + 1] = line end
        end
        return kept
    end
    sv.adPosts = Keep(sv.adPosts, SplitPost)
    sv.adJoins = Keep(sv.adJoins, SplitJoin)
    -- Wordings no post refers to any more.
    local used = {}
    for _, line in ipairs(sv.adPosts) do
        local _, _, key = SplitPost(line)
        used[key] = true
    end
    for key in pairs(sv.adNames) do
        if not used[key] then sv.adNames[key] = nil end
    end
end

-- Totals over the last scoreDays: by zone, by ad wording, and joins not from an ad.
function Recruit:Score()
    return GT.Report:Cached("recruit:score", function()
        local since = GetTimeStamp() - self.sv.scoreDays * 86400
        local zones, ads = {}, {}
        local function Zone(zoneId)
            zones[zoneId] = zones[zoneId] or { id = zoneId, posts = 0, joins = 0, zone = 0, time = 0, list = {} }
            return zones[zoneId]
        end
        local function Ad(key)
            ads[key] = ads[key] or { key = key, posts = 0, joins = 0, last = 0, zone = 0, time = 0, list = {} }
            return ads[key]
        end
        local total = { posts = 0, joins = 0, other = 0 }
        for _, line in ipairs(self.sv.adPosts) do
            local ts, zoneId, key = SplitPost(line)
            if ts and ts >= since then
                Zone(zoneId).posts = Zone(zoneId).posts + 1
                local ad = Ad(key)
                ad.posts = ad.posts + 1
                if ts > ad.last then ad.last = ts end
                total.posts = total.posts + 1
            end
        end
        for _, line in ipairs(self.sv.adJoins) do
            local ts, zoneId, key, how, name = SplitJoin(line)
            local counted = ts and ts >= since
            local credited = counted and how ~= "other"
            if counted and how == "other" then total.other = total.other + 1 end
            -- How each join was credited ("invite" in older lines = by time).
            local kind = how == "zone" and "zone" or "time"
            local join = { ts = ts, name = name, kind = kind }
            for _, s in ipairs(credited and { Zone(zoneId), Ad(key) } or {}) do
                s.joins = s.joins + 1
                s[kind] = s[kind] + 1
                s.list[#s.list + 1] = join
            end
            if credited then total.joins = total.joins + 1 end
        end
        return { zones = zones, ads = ads, total = total }
    end)
end

-- "4.0" posts for each join, or "-" with no joins yet.
local function PerJoin(posts, joins)
    if joins == 0 or posts == 0 then return "-" end
    return GT.Theme.Fmt("%.1f", posts / joins)
end

-- "3 zone match, 1 by time", or "-" with no joins yet.
local function HowCredited(s)
    local parts = {}
    if s.zone > 0 then
        parts[#parts + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_N_ZONE_MATCH), s.zone)
    end
    if s.time > 0 then
        parts[#parts + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_N_BY_TIME), s.time)
    end
    return #parts > 0 and table.concat(parts, ", ") or "-"
end

-- The joins behind a row, newest first, for its hover tip.
local function JoinList(s)
    if #s.list == 0 then return "" end
    table.sort(s.list, function(a, b) return a.ts > b.ts end)
    local lines = { GetString(SI_FURYSGUILDTOOLSET_JOINS) }
    for i, j in ipairs(s.list) do
        if i > 15 then
            lines[#lines + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_AND_MORE), #s.list - 15)
            break
        end
        lines[#lines + 1] = string.format("%s, %s, %s", j.name, j.kind == "zone" and (GetString(SI_FURYSGUILDTOOLSET_ZONE_MATCH))
            or GetString(SI_FURYSGUILDTOOLSET_BY_TIME), U.FormatAgo(j.ts))
    end
    return table.concat(lines, "\n")
end

local HOW_TIP = GetString(SI_FURYSGUILDTOOLSET_ZONE_MATCH_YOU_POSTED_THE_AD)

-- Best first: more joins, then fewer posts for them, then more posts.
local function Better(a, b)
    if a.joins ~= b.joins then return a.joins > b.joins end
    local ra, rb = a.joins / math.max(a.posts, 1), b.joins / math.max(b.posts, 1)
    if ra ~= rb then return ra > rb end
    return a.posts > b.posts
end

function Recruit:ScoreSummary()
    local t = self:Score().total
    local function Count(n, one, many) return string.format(GetString(n == 1 and one or many), n) end
    return string.format(GetString(SI_FURYSGUILDTOOLSET_SCOREBOARD_LAST_DAYS), self.sv.scoreDays,
        Count(t.posts, SI_FURYSGUILDTOOLSET_N_AD_POST_ONE, SI_FURYSGUILDTOOLSET_N_AD_POSTS_MANY),
        Count(t.joins, SI_FURYSGUILDTOOLSET_N_JOIN_ONE, SI_FURYSGUILDTOOLSET_N_JOINS_MANY),
        Count(t.other, SI_FURYSGUILDTOOLSET_N_OTHER_JOIN_ONE, SI_FURYSGUILDTOOLSET_N_OTHER_JOINS_MANY))
end

function Recruit:ScoreRows()
    local rows = {}
    local score = self:Score()
    local guildId = self:GuildId()
    -- Saved ads first (even unposted ones), then older wordings that were posted.
    local inUse = self:AdInUse(guildId)
    local list, seen = {}, {}
    for n = 1, MAX_ADS do
        if self:HasAd(guildId, n) then
            local key = AdKey(self:AdText(n))
            seen[key] = true
            local s = score.ads[key] or { posts = 0, joins = 0, last = 0, zone = 0, time = 0, list = {} }
            list[#list + 1] = { n = n, key = key, posts = s.posts, joins = s.joins, last = s.last, text = self:AdText(n), s = s }
        end
    end
    for key, s in pairs(score.ads) do
        if not seen[key] then
            list[#list + 1] = { key = key, posts = s.posts, joins = s.joins, last = s.last, text = self.sv.adNames[key] or "?", s = s }
        end
    end
    table.sort(list, Better)
    for _, ad in ipairs(list) do
        -- One row of columns.
        local label = ad.n and string.format(GetString(SI_FURYSGUILDTOOLSET_AD_2), ad.n) or GetString(SI_FURYSGUILDTOOLSET_OLD_WORDING)
        local state = ad.n == inUse and (GetString(SI_FURYSGUILDTOOLSET_IN_USE))
            or (ad.n and (GetString(SI_FURYSGUILDTOOLSET_SAVED)) or GetString(SI_FURYSGUILDTOOLSET_NOT_SAVED_ANY_MORE))
        local joins = JoinList(ad.s)
        local row = { cells = { label, "\"" .. Short(ad.text, 60) .. "\"", tostring(ad.posts), tostring(ad.joins), HowCredited(ad.s),
            PerJoin(ad.posts, ad.joins),
                ad.last > 0 and U.FormatAgo(ad.last) or GetString(SI_FURYSGUILDTOOLSET_NEVER), state },
            sortKeys = { [6] = ad.joins > 0 and ad.posts / ad.joins or math.huge, [7] = ad.last > 0 and -ad.last or math.huge },
            tooltip = ad.text .. (ad.n and "" or GetString(SI_FURYSGUILDTOOLSET_THIS_WORDING_ISN_T_SAVED_ANY))
                .. (joins ~= "" and "\n\n" .. joins or "") }
        if ad.n then
            rows[#rows + 1] = GT.Report.AddMenu(row, {
                { label = ad.n == inUse and (GetString(SI_FURYSGUILDTOOLSET_IN_USE_2)) or GetString(SI_FURYSGUILDTOOLSET_USE_THIS_AD),
                    fn = function() self:UseAd(ad.n) end },
                { label = GetString(SI_FURYSGUILDTOOLSET_EDIT_SAVED_ADS), fn = function() self:OpenSettings() end },
            })
        else
            rows[#rows + 1] = row
        end
    end
    -- Zones with posts or joins.
    local zones = {}
    for _, z in pairs(score.zones) do zones[#zones + 1] = z end
    table.sort(zones, Better)
    for _, z in ipairs(zones) do
        local zoneId = z.id
        local joins = JoinList(z)
        local row = { cells = { GetString(SI_LIBFURY_W_ZONE), zoneId ~= 0 and self:ZoneName(zoneId)
            or GetString(SI_FURYSGUILDTOOLSET_UNKNOWN_ZONE), tostring(z.posts), tostring(z.joins),
                HowCredited(z), PerJoin(z.posts, z.joins), "-", self.sv.skipZones[zoneId]
                    and (GetString(SI_FURYSGUILDTOOLSET_SKIPPED_IN_THE_TOUR)) or GetString(SI_FURYSGUILDTOOLSET_IN_THE_TOUR) },
            sortKeys = { [6] = z.joins > 0 and z.posts / z.joins or math.huge },
            tooltip = joins ~= "" and joins or nil }
        local items = {}
        if zoneId ~= 0 then
            items[#items + 1] = { label = GetString(SI_FURYSGUILDTOOLSET_TRAVEL_HERE), fn = function() self:TravelToZone(zoneId) end }
            if self.sv.skipZones[zoneId] then
                items[#items + 1] = { label = GetString(SI_FURYSGUILDTOOLSET_INCLUDE_IN_THE_TOUR),
                    fn = function() self.sv.skipZones[zoneId] = nil; GT.Report:RefreshIfShown() end }
            else
                items[#items + 1] = { label = GetString(SI_FURYSGUILDTOOLSET_SKIP_IN_THE_TOUR),
                    fn = function() self.sv.skipZones[zoneId] = true; GT.Report:RefreshIfShown() end }
            end
        end
        rows[#rows + 1] = #items > 0 and GT.Report.AddMenu(row, items) or row
    end
    return rows
end

function Recruit:ScoreExportLines()
    local lines = { "Type\tName\tPosts\tJoins\tZone match\tBy time" }
    local score = self:Score()
    for key, s in pairs(score.ads) do
        lines[#lines + 1] = table.concat({ "Ad", self.sv.adNames[key] or key, s.posts, s.joins, s.zone, s.time }, "\t")
    end
    for zoneId, z in pairs(score.zones) do
        lines[#lines + 1] = table.concat({ "Zone", zoneId ~= 0 and self:ZoneName(zoneId) or "Unknown zone", z.posts, z.joins, z.zone,
                z.time },
            "\t")
    end
    lines[#lines + 1] = table.concat({ "Other joins", "", "", score.total.other, "", "" }, "\t")
    return lines
end

function Recruit:ConfirmClearScore()
    A.Confirm(GetString(SI_FURYSGUILDTOOLSET_CLEAR_THE_SCOREBOARD),
        GetString(SI_FURYSGUILDTOOLSET_FORGET_EVERY_AD_POST_AND_JOIN), function()
        self.sv.adPosts, self.sv.adJoins, self.sv.adNames = {}, {}, {}
        U.Print(GetString(SI_FURYSGUILDTOOLSET_SCOREBOARD_CLEARED))
        GT.Report:RefreshIfShown()
    end)
end

-- Number of the zone's joins over the scoreboard days, for the zone rows.
function Recruit:ZoneJoins(zoneId)
    local z = self:Score().zones[zoneId]
    return z and z.joins or 0
end

-- For the other recruiting files.
Recruit.HOW_TIP = HOW_TIP
