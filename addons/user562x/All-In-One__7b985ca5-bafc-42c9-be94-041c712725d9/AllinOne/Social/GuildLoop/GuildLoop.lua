local ME = AllinOne
local Loop = ME.Loop

--------------------------------------------------
-- Config
--------------------------------------------------
local GL = Loop.New({
    key          = "GuildLoop",
    kind         = "Guild",
    prefix       = "guildLoop",
    saveKey      = "guildLoop",
    dataField    = "guildId",
    statsEntry   = "guildEntry",
    modes        = { "cycle" },
    specialNames = {
        cycle = "Cycle Favorite Guild",
    },
    loopDefaults = {
        favorites  = {},
        enabled    = false,
        timerIndex = 4,
        timerUnit  = "minutes",
    },
    refreshAfterSelect = true,
    menu = {
        name    = "Guild Loop",
        about   = "Cycles through your favorite guilds on a timer.",
        list    = "guild list",
        bullets = {
            "Favorite guilds",
            "Set the Timer",
            "Pick Cycle Favorite Guild to start the loop",
        },
    },
})
ME.GuildLoop = GL

--------------------------------------------------
-- Guilds
--------------------------------------------------
function GL:GetGuildNameById(guildId)
    if guildId == nil or type(GetGuildName) ~= "function" then
        return ""
    end

    return tostring(GetGuildName(guildId) or "")
end

function GL:GetItems()
    if type(GetNumGuilds) ~= "function"
        or type(GetGuildId) ~= "function"
    then
        return {}
    end

    local guilds = {}

    for index = 1, GetNumGuilds() do
        local guildId = GetGuildId(index)

        guilds[#guilds + 1] = {
            index = index,
            guildId = guildId,
            name = self:GetGuildNameById(guildId),
        }
    end

    return guilds
end

function GL:DataKey(guildId)
    if guildId == nil then return nil end
    return tostring(guildId)
end

function GL:ListKey(guildInfo)
    return self:DataKey(guildInfo.guildId)
end

function GL:CompareKey(guildInfo)
    return guildInfo.guildId
end

function GL:GetCurrentGuildId()
    if type(GetRepresentedGuildId) ~= "function" then
        return nil
    end

    return GetRepresentedGuildId()
end

function GL:GetCurrentKey()
    local currentGuildId = self:GetCurrentGuildId()
    if currentGuildId == 0 then return nil end
    return currentGuildId
end

function GL:SelectItem(guildInfo)
    if guildInfo.guildId == nil or type(SetRepresentedGuildId) ~= "function" then
        return false
    end

    SetRepresentedGuildId(guildInfo.guildId)
    return true
end

--------------------------------------------------
-- Display
--------------------------------------------------
function GL:GetNativeSelectedText()
    local currentGuildId = self:GetCurrentGuildId()

    if currentGuildId ~= nil and currentGuildId ~= 0 then
        local guildName = self:GetGuildNameById(currentGuildId)

        if guildName ~= "" then
            return guildName
        end
    end

    if type(GetString) == "function" and SI_STATS_NO_GUILD then
        return GetString(SI_STATS_NO_GUILD)
    end

    return "No Guild"
end

function GL:DataDisplayName(guildId)
    local guildName = self:GetGuildNameById(guildId)

    if guildName == "" then
        return ""
    end

    if self:IsFavorite(guildId) then
        guildName = self.favoritePrefix .. guildName
    end

    return guildName
end

ME:RegisterFeature(GL)
