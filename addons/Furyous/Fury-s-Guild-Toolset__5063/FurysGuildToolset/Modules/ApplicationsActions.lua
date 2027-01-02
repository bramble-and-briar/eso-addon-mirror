-- Applications log: accept, decline, accept all, and the game's own page. See Applications.lua.

local GT = FurysGuildToolset
local U = GT.Util
local A = GT.Actions
local Recruit = GT:GetModule("recruit")
local I = Recruit.appInner
local ACCEPT_ALL_GAP_MS = I.ACCEPT_ALL_GAP_MS

-- Actions

-- Where the application is in the game's list now, or nil.
local function IndexOf(guildId, name)
    local wanted = zo_strlower(name)
    for i = 1, GetGuildFinderNumGuildApplications(guildId) do
        local _, _, _, _, account = GetGuildFinderGuildApplicationInfoAt(guildId, i)
        if zo_strlower(U.NormalizeName(account)) == wanted then return i end
    end
end

local function CanManage(guildId) return U.HasPermission(guildId, GUILD_PERMISSION_MANAGE_APPLICATIONS) end

local function GuildFull(guildId)
    local numMembers, _, _, numInvitees = GetGuildInfo(guildId)
    return (numMembers or 0) + (numInvitees or 0) >= MAX_GUILD_MEMBERS
end

-- Accept is one click. Returns true when the game took it.
function Recruit:AppAccept(guildId, name, quiet)
    if not CanManage(guildId) then
        U.Print(GetString(SI_FURYSGUILDTOOLSET_YOUR_RANK_IN_CAN_T_ACCEPT), U.GuildName(guildId))
        return false
    end
    if GuildFull(guildId) then
        U.Print(GetString(SI_FURYSGUILDTOOLSET_IS_FULL), U.GuildName(guildId))
        return false
    end
    local index = IndexOf(guildId, name)
    if not index then
        U.Print(GetString(SI_FURYSGUILDTOOLSET_S_APPLICATION_TO_IS_NO_LONGER), name, U.GuildName(guildId)) self:AppScan(guildId)
        return false
    end
    local result = AcceptGuildApplication(guildId, index)
    if ZO_GuildFinder_Manager.IsFailedApplicationResult(result) then
        if result == GUILD_PROCESS_APP_RESPONSE_APPLICANT_IN_MAX_GUILDS then
            self:AppFiveGuilds(guildId, name)
        else
            U.Print(GetString(SI_FURYSGUILDTOOLSET_COULDN_T_ACCEPT), name, GetString("SI_GUILDPROCESSAPPLICATIONRESPONSE", result))
        end
        return false
    end
    if not quiet then U.Print(GetString(SI_FURYSGUILDTOOLSET_ACCEPTING_INTO), name, U.GuildName(guildId)) end
    return true
end

-- Decline opens the game's own decline window: your saved decline message (you can change
-- it there) and a box to blacklist them too. Nothing happens until you click Confirm.
function Recruit:AppDecline(guildId, name)
    if not CanManage(guildId) then
        U.Print(GetString(SI_FURYSGUILDTOOLSET_YOUR_RANK_IN_CAN_T_DECLINE), U.GuildName(guildId))
        return
    end
    local index = IndexOf(guildId, name)
    if not index then
        U.Print(GetString(SI_FURYSGUILDTOOLSET_S_APPLICATION_TO_IS_NO_LONGER), name, U.GuildName(guildId)) self:AppScan(guildId)
        return
    end
    ZO_Dialogs_ShowPlatformDialog("GUILD_DECLINE_APPLICATION_KEYBOARD", { guildId = guildId, index = index, name = name },
        { mainTextParams = { name } })
end

-- Accept every pending application in the guild shown, one at a time (the game takes one at
-- a time). Asks once first, because it is many people at once.
function Recruit:AcceptAll()
    local guildId, several = self:AppGuildForAll()
    if several then U.Print(GetString(SI_FURYSGUILDTOOLSET_PICK_ONE_GUILD_FIRST_THE_GUILD)) return end
    local names = {}
    for _, r in pairs(self.sv.apps) do
        if r.g == guildId and r.st == "p" then names[#names + 1] = r.n end
    end
    if #names == 0 then
        U.Print(GetString(SI_FURYSGUILDTOOLSET_NO_APPLICATIONS_TO_ACCEPT))
        return
    end
    table.sort(names)
    A.Confirm(GetString(SI_FURYSGUILDTOOLSET_ACCEPT_ALL_PENDING),
        string.format(GetString(#names == 1 and SI_FURYSGUILDTOOLSET_ACCEPT_INTO_1_APPLICATION
                or SI_FURYSGUILDTOOLSET_ACCEPT_INTO_N_APPLICATIONS),
            #names,
        U.GuildName(guildId), table.concat(names, ", ")), function()
        self.acceptQueue = { guildId = guildId, names = names, i = 0, done = 0 }
        self:AcceptNext()
    end)
end

function Recruit:AcceptNext()
    local q = self.acceptQueue
    if not q then return end
    q.i = q.i + 1
    local name = q.names[q.i]
    if not name then
        U.Print(GetString(SI_FURYSGUILDTOOLSET_ACCEPT_ALL_OF_ACCEPTED_INTO), q.done, #q.names, U.GuildName(q.guildId))
        self.acceptQueue = nil
        return
    end
    if self:AppAccept(q.guildId, name, true) then
        q.done = q.done + 1   -- the game's answer (AppResponse) moves on to the next one
    else
        zo_callLater(function() self:AcceptNext() end, ACCEPT_ALL_GAP_MS)
    end
end

-- The one guild "Accept all" works on: the guild filter, or the only guild with pending ones.
-- Second answer true: more than one guild has some, so one has to be picked.
function Recruit:AppGuildForAll()
    local one = GT.Report.OneGuild(self.sv.appGuild)
    if one then return one end
    local found
    for _, r in pairs(self.sv.apps) do
        if r.st == "p" and GT.Report.GuildShown(self.sv.appGuild, r.g) then
            if found and found ~= r.g then return nil, true end
            found = r.g
        end
    end
    return found
end

-- The game's own Applications page for a guild.
-- (The same calls as the Command Center tile.)
function Recruit:OpenGamePage(guildId)
    guildId = guildId or self:GuildId()
    for index = 1, GetNumGuilds() do
        if GetGuildId(index) == guildId then GUILD_SELECTOR:SelectGuildByIndex(index) end
    end
    GUILD_RECRUITMENT_KEYBOARD:ShowApplicationsList()
    MAIN_MENU_KEYBOARD:ShowSceneGroup("guildsSceneGroup", "guildRecruitmentKeyboard")
end

I.CanManage = CanManage
