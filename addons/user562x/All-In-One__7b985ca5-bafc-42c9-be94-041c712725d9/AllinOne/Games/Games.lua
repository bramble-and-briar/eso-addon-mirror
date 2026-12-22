local ME = AllinOne
local Games = {}
ME.Games = Games

--------------------------------------------------
-- Config
--------------------------------------------------
local ICON_GAMES = "EsoUI/Art/MenuBar/Gamepad/gp_playerMenu_icon_collections.dds"
local SOLO_GAMES  = { "FlappyAlliance", "AllianceChase", "AllianceLeap", "AllianceStack", "AllianceRun" }
local GROUP_GAMES = { "AllianceFour", "AllianceSiege", "AllianceCheckers", "AllianceThree", "AllianceCards", "AllianceBridge" }
local REMOVED_KEYS = { "raceRecords", "raceComputers", "raceGroupComputers", "raceTrack", "raceBest" }

--------------------------------------------------
-- Cleanup
--------------------------------------------------
function Games:Init()
    local sv = ME.savedVariables
    if not sv then return end
    for i = 1, #REMOVED_KEYS do sv[REMOVED_KEYS[i]] = nil end
end

--------------------------------------------------
-- Settings
--------------------------------------------------
local function AddGames(options, list)
    local added = 0
    for i = 1, #list do
        local game = ME[list[i]]
        if game and type(game.SubmenuOption) == "function" then
            options[#options + 1] = game:SubmenuOption()
            added = added + 1
        end
    end
    return added
end

function Games:GetOptions()
    local options = {}
    options[#options + 1] = { type = "header", name = "Single Player" }
    local solo = AddGames(options, SOLO_GAMES)
    options[#options + 1] = { type = "header", name = "Multiplayer" }
    local group = AddGames(options, GROUP_GAMES)
    if solo + group == 0 then return {} end
    return {
        {
            type    = "submenu",
            name    = "Games",
            icon    = ICON_GAMES,
            tooltip = function()
                return "Little games to play while you wait for a queue, a group or a friend.\n"
                    .. ME:Bullets({
                        "Single Player: just for you",
                        "Multiplayer: with someone in your group who has All In One, or solo against the computer",
                    })
            end,
            options = options,
        },
    }
end

ME:RegisterFeature(Games)
