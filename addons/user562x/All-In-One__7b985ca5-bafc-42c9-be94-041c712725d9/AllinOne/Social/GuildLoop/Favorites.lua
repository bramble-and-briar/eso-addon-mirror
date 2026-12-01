local ME = AllinOne
local GL = ME.GuildLoop
local Shared = GL.share

--------------------------------------------------
-- Favorites
--------------------------------------------------
function GL:IsFavorite(guildId)
    if not self.savedVars or guildId == nil then
        return false
    end

    return self.savedVars.favorites[tostring(guildId)] == true
end

function GL:SetFavorite(guildId, isFavorite)
    if not self.savedVars or guildId == nil then
        return false
    end

    if isFavorite then
        self.savedVars.favorites[tostring(guildId)] = true
    else
        self.savedVars.favorites[tostring(guildId)] = nil
    end

    if self:GetFavoriteCount() == 0 then
        self.savedVars.enabled = false
    end

    self:RestartRotationTimer()
    return true
end

function GL:ToggleFavorite(guildId)
    return self:SetFavorite(
        guildId,
        not self:IsFavorite(guildId)
    )
end

--------------------------------------------------
-- Guild List
--------------------------------------------------
function GL:GetGuildNameById(guildId)
    if guildId == nil or type(GetGuildName) ~= "function" then
        return ""
    end

    return tostring(GetGuildName(guildId) or "")
end

function GL:GetGuildList()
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

function GL:GetFavoriteGuilds()
    local result = {}

    if not self.savedVars then
        return result
    end

    local guilds = self:GetGuildList()

    for index = 1, #guilds do
        local guildInfo = guilds[index]

        if self:IsFavorite(guildInfo.guildId) then
            result[#result + 1] = guildInfo
        end
    end

    return result
end

function GL:GetFavoriteCount()
    return #self:GetFavoriteGuilds()
end

function GL:GetCurrentGuildId()
    if type(GetRepresentedGuildId) ~= "function" then
        return nil
    end

    return GetRepresentedGuildId()
end
