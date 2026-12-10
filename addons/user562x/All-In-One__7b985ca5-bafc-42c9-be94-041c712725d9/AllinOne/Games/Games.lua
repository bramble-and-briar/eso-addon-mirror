local ME = AllinOne
local Games = {}
ME.Games = Games

--------------------------------------------------
-- Config
--------------------------------------------------
local ICON_GAMES = "EsoUI/Art/MenuBar/Gamepad/gp_playerMenu_icon_collections.dds"
local GAME_ORDER = { "FlappyAlliance", "AllianceChase", "AllianceLeap", "AllianceStack", "AllianceRun" }

--------------------------------------------------
-- Settings
--------------------------------------------------
function Games:GetOptions()
    local options = {}
    for i = 1, #GAME_ORDER do
        local game = ME[GAME_ORDER[i]]
        if game and type(game.SubmenuOption) == "function" then
            options[#options + 1] = game:SubmenuOption()
        end
    end
    if #options == 0 then return {} end
    return {
        {
            type    = "submenu",
            name    = "Games",
            icon    = ICON_GAMES,
            tooltip = "Little games to play while you wait for a queue, a group or a friend.",
            options = options,
        },
    }
end

ME:RegisterFeature(Games)
