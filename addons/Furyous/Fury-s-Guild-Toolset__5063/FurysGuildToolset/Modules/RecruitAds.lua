-- Recruiting, zone ads. Each guild has up to five saved ads. Ad 1 is the one ad of earlier versions
-- (sv.ads), so an older version still finds it. One of them is "in use": that one goes in the chat box.

local GT = FurysGuildToolset
local U = GT.Util
local A = GT.Actions
local Recruit = GT.Recruit
local MAX_CHAT, MAX_ADS, Fill = Recruit.MAX_CHAT, Recruit.MAX_ADS, Recruit.Fill

function Recruit:SavedAd(guildId, n)
    if n == 1 then return self.sv.ads[guildId] or "" end
    local more = self.sv.moreAds[guildId]
    return more and more[n] or ""
end

function Recruit:SetSavedAd(guildId, n, text)
    if n == 1 then
        self.sv.ads[guildId] = text
        return
    end
    self.sv.moreAds[guildId] = self.sv.moreAds[guildId] or {}
    self.sv.moreAds[guildId][n] = text
end

function Recruit:HasAd(guildId, n)
    return zo_strtrim(self:SavedAd(guildId, n)) ~= ""
end

-- The number of the ad in use: the one you picked, or the first saved ad when that one is empty.
function Recruit:AdInUse(guildId)
    guildId = guildId or self:GuildId()
    local n = self.sv.adInUse[guildId] or 1
    if self:HasAd(guildId, n) then return n end
    for i = 1, MAX_ADS do
        if self:HasAd(guildId, i) then return i end
    end
    return 1
end

-- The saved ad after the one in use, skipping empty ones (back to the first after the last).
function Recruit:NextAdNumber()
    local guildId = self:GuildId()
    local current = self:AdInUse(guildId)
    for step = 1, MAX_ADS do
        local n = (current + step - 1) % MAX_ADS + 1
        if self:HasAd(guildId, n) then return n end
    end
    return current
end

function Recruit:CountAds(guildId)
    local count = 0
    for n = 1, MAX_ADS do
        if self:HasAd(guildId, n) then count = count + 1 end
    end
    return count
end

-- First words of an ad, for chat lines and lists.
local function Short(text, size)
    size = size or 60
    text = zo_strtrim((tostring(text or ""):gsub("|H[^|]*|h(.-)|h", "%1"):gsub("|c%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("%s+", " ")))
    return LibFury.Cut(text, size, "...")
end

function Recruit:UseAd(n, quiet)
    local guildId = self:GuildId()
    if not self:HasAd(guildId, n) then
        U.Print(GetString(SI_FURYSGUILDTOOLSET_SAVED_AD_IS_EMPTY_WRITE_IT), n)
        return
    end
    self.sv.adInUse[guildId] = n
    if not quiet then
        U.Print(GetString(SI_FURYSGUILDTOOLSET_ZONE_AD_IS_NOW_IN_USE), n, Short(self:AdText(n)))
    end
    if self.barText then self:RefreshBar() end
    GT.Report:RefreshIfShown()
end

-- Keybind and footer: the next saved ad goes in use.
function Recruit:SwitchAd()
    local guildId = self:GuildId()
    if self:CountAds(guildId) < 2 then
        U.Print(GetString(SI_FURYSGUILDTOOLSET_YOU_HAVE_SAVED_AD_FOR_SAVE), self:CountAds(guildId), U.GuildName(guildId))
        return
    end
    self:UseAd(self:NextAdNumber())
end

-- Status bar: "Ad N" is its own label, so a click on it switches ads and a drag anywhere else still
-- moves the bar. With one saved ad the click does nothing.
function Recruit:AdBarClick(button)
    if button ~= MOUSE_BUTTON_INDEX_LEFT or self:CountAds(self:GuildId()) < 2 then return end
    self:UseAd(self:NextAdNumber())
end

function Recruit:AdBarTip()
    local guildId = self:GuildId()
    if self:CountAds(guildId) < 2 then
        return GetString(SI_FURYSGUILDTOOLSET_ONLY_ONE_SAVED_AD_SO_THERE)
    end
    -- Preview of the ad in use and the next one.
    local now, nextAd = self:AdInUse(guildId), self:NextAdNumber()
    return string.format(GetString(SI_FURYSGUILDTOOLSET_AD_IS_IN_USE_CLICK_TO), now, Short(self:AdText(now), 400), nextAd,
        Short(self:AdText(nextAd), 400))
end

-- n: a saved ad's number; the ad in use when left out.
function Recruit:AdText(n)
    local guildId = self:GuildId()
    return Fill(zo_strtrim(self:SavedAd(guildId, n or self:AdInUse(guildId))), guildId)
end

-- How long after the ad goes in the chat box your first post in that zone still counts as the ad.
local PASTE_WINDOW_SECONDS = 300

-- Puts the ad in the zone chat box. Asks first if you posted in this zone too recently.
function Recruit:PasteAd(skipCheck)
    if not self.sv.enabled then
        U.Print(GetString(SI_FURYSGUILDTOOLSET_ZONE_ADS_ARE_TURNED_OFF_TURN))
        return
    end
    local ad = self:AdText()
    if ad == "" then
        U.Print(GetString(SI_FURYSGUILDTOOLSET_YOU_HAVEN_T_WRITTEN_A_ZONE), U.GuildName(self:GuildId()))
        return
    end
    local place = self:NotTourZone()
    if place then
        U.Print(GetString(SI_FURYSGUILDTOOLSET_YOU_RE_IN_ZONE_CHAT_THERE), place)
        return
    end
    local zoneId = self:CurrentZoneId()
    local left = self:CooldownLeft(zoneId)
    if left > 0 and not skipCheck then
        A.Confirm(GetString(SI_FURYSGUILDTOOLSET_ZONE_AD), zo_strformat(GetString(SI_FURYSGUILDTOOLSET_YOU_POSTED_YOUR_AD_IN_ITS),
            self:ZoneName(zoneId), U.FormatAgo(self.sv.posted[zoneId]), U.FormatDuration(left)), function() self:PasteAd(true) end)
        return
    end
    if #ad > MAX_CHAT then
        U.Print(GetString(SI_FURYSGUILDTOOLSET_YOUR_AD_IS_CHARACTERS_ESO_CUTS), #ad, MAX_CHAT)
    end
    -- pasted.zoneId and pasted.at are read from outside this file: keep those names.
    self.pasted = { zoneId = zoneId, at = GetTimeStamp(), ad = self:AdInUse() }
    self:PutInChatBox(ad)
end

-- The ad goes into the chat box's text first (zone channel), then the box opens. If the game window
-- isn't in front (alt-tabbed during the load screen), opening can't take the keyboard, and the box can
-- sit "open" without it, so Enter never reaches it.
local AD_WATCH_MS = 1000
function Recruit:PutInChatBox(ad)
    local textEntry = CHAT_SYSTEM.textEntry
    CHAT_SYSTEM:SetChannel(CHAT_CHANNEL_ZONE)
    textEntry:SetText(ad)
    GT.Theme.ChatThenGame(ad, CHAT_CHANNEL_ZONE)   -- cursor away once sent or dropped
    local pasted = self.pasted
    EVENT_MANAGER:UnregisterForUpdate("FurysGuildToolset_RecruitAdBox")
    EVENT_MANAGER:RegisterForUpdate("FurysGuildToolset_RecruitAdBox", AD_WATCH_MS, function()
        if self.pasted ~= pasted or GetTimeStamp() - pasted.at > PASTE_WINDOW_SECONDS then
            EVENT_MANAGER:UnregisterForUpdate("FurysGuildToolset_RecruitAdBox")
        elseif CHAT_SYSTEM:IsTextEntryOpen() and not textEntry:GetEditControl():HasFocus() then
            local KEEP_TEXT = true
            CHAT_SYSTEM:CloseTextEntry(KEEP_TEXT)
        end
    end)
end

-- Your own zone message that matches the ad starts that zone's cooldown, and moves the tour on.
local function Plain(text)
    text = tostring(text or ""):gsub("|H[^|]*|h(.-)|h", "%1"):gsub("|c%x%x%x%x%x%x", ""):gsub("|r", "")
    return zo_strlower(zo_strtrim((text:gsub("%s+", " "))))
end

-- A zone post counts as your ad when it reads the same as the ad, or when it's the first
-- thing you post in that zone within a few minutes of the addon putting the ad in your chat box.

-- Any saved ad counts, not only the one in use. Returns true and the ad's number.
function Recruit:IsAdPost(text, zoneId)
    local plain = Plain(text)
    local guildId = self:GuildId()
    for n = 1, MAX_ADS do
        if self:HasAd(guildId, n) and plain == Plain(self:AdText(n)) then return true, n end
    end
    local pasted = self.pasted
    if pasted ~= nil and pasted.zoneId == zoneId and GetTimeStamp() - pasted.at <= PASTE_WINDOW_SECONDS then
        return true, pasted.ad or self:AdInUse(guildId)
    end
    return false
end

function Recruit:OnChat(channel, text, fromDisplayName)
    local me = GetDisplayName()
    if channel == CHAT_CHANNEL_ZONE and fromDisplayName == me then
        if not self.sv.enabled then return end
        local zoneId = self:CurrentZoneId()
        if zoneId == 0 then return end   -- not out in a zone: the post doesn't count
        local isAd, adNumber = self:IsAdPost(text, zoneId)
        if not isAd then return end
        self.pasted = nil
        self.sv.posted[zoneId] = GetTimeStamp()
        self:RecordPost(zoneId, adNumber)
        U.Tell("recruit", "minor", GetString(SI_FURYSGUILDTOOLSET_AD_POSTED_IN_IT_S_ON), self:ZoneName(zoneId), self.sv.cooldownMinutes)
        if self.sv.adRotate == "post" and self:CountAds(self:GuildId()) > 1 then
            self:UseAd(self:NextAdNumber(), true)
            U.Tell("recruit", "minor", GetString(SI_FURYSGUILDTOOLSET_NEXT_POST_USES_AD), self:AdInUse())
        end
        self:RefreshBar()
        GT.Report:RefreshIfShown()
        -- Travel a moment later, once the chat box has closed.
        if self.touring then
            zo_callLater(function() if self.touring and not self.trip then self:TravelNext() end end, 1000)
        end
    elseif channel == CHAT_CHANNEL_WHISPER and fromDisplayName ~= me and self.sv.leads then
        self:CheckLead(fromDisplayName, text or "")
    end
end

-- For the other recruiting files.
Recruit.Short, Recruit.Plain = Short, Plain
