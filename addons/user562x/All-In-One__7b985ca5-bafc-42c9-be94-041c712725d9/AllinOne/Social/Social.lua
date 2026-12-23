local ME = AllinOne

--------------------------------------------------
-- Config
--------------------------------------------------
local ICON_SOCIAL  = "EsoUI/Art/MenuBar/Gamepad/gp_playerMenu_icon_contacts.dds"
local SOCIAL_ORDER = { "FriendsStatus", "ChatTravel", "TitleLoop", "GuildLoop" }

--------------------------------------------------
-- Menu
--------------------------------------------------
function ME:SocialMenu()
    local options = {}
    for i = 1, #SOCIAL_ORDER do
        local feature = self[SOCIAL_ORDER[i]]
        if feature and type(feature.GetOptions) == "function" then
            local featureOptions = feature:GetOptions()
            for j = 1, #featureOptions do
                local option = featureOptions[j]
                if type(option) == "table" and option.type == "submenu" then option.icon = nil end
                options[#options + 1] = option
            end
        end
    end
    if #options == 0 then return nil end
    return {
        type    = "submenu",
        name    = "Social",
        icon    = ICON_SOCIAL,
        tooltip = "Friends, guilds and titles:\n" .. ME:Bullets({
            "Tells you when friends log on or off",
            "Travel to people straight from chat",
            "Swaps your title and guild on a timer",
        }) .. "\n\nEach one has its own page to turn it on.",
        options = options,
    }
end
