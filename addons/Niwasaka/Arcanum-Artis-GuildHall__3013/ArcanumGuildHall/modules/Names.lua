local ArcanumGuildHall = _G["ArcanumGuildHall"]

local function updateNameColor(control, data)
    if GUILD_ROSTER_MANAGER.guildId ~= ArcanumGuildHall.guildId or not data.online or not data.rankIndex then
        return
    end

    local rankName = GetGuildRankCustomName(ArcanumGuildHall.guildId, data.rankIndex)
    local rankColor = rankName:match("|c(%x%x%x%x%x%x)")
    if not rankColor then
        return
    end

    control:GetNamedChild("DisplayName"):SetColor(ZO_ColorDef:New(rankColor):UnpackRGB())
end

function ArcanumGuildHall:InitializeNames()
    ZO_PostHook("ZO_SocialList_ColorRow", function(control, data)
        if self.db.colorizeNames then
            updateNameColor(control, data)
        end
    end)
end
