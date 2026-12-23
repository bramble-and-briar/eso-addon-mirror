local ME = AllinOne
local Items = {}
ME.Items = Items

--------------------------------------------------
-- Config
--------------------------------------------------
local SUBMENU_ICON = "EsoUI/Art/MenuBar/Gamepad/gp_playerMenu_icon_inventory.dds"

--------------------------------------------------
-- Learning Page
--------------------------------------------------
local function LearningPage(knowledge, doNotLearn)
    local options = { { type = "header", name = "Character Knowledge" } }
    for i = 1, #knowledge.options do options[#options + 1] = knowledge.options[i] end
    options[#options + 1] = { type = "header", name = "Do Not Learn" }
    for i = 1, #doNotLearn.options do options[#options + 1] = doNotLearn.options[i] end
    return {
        type    = "submenu",
        name    = "Knowledge & Do Not Learn",
        tooltip = function()
            return "Shows in item tooltips which of your characters know it, and stops you from learning things by accident.\n\n"
                .. ME:Bullets({
                    ME:TipName("Character Knowledge") .. ": " .. ME.QualityOfLife:SavedTip("knowledge"),
                    ME:TipName("Do Not Learn") .. ": " .. ME.QualityOfLife:SavedTip("doNotLearn"),
                })
        end,
        options = options,
    }
end

--------------------------------------------------
-- Menu
--------------------------------------------------
function Items:GetOptions()
    local options = {}
    local QoL = ME.QualityOfLife
    local function Add(submenu, group)
        if not submenu then return end
        if group and QoL then QoL:AddCharacterOption(submenu, group) end
        options[#options + 1] = submenu
    end
    if ME.Loot and ME.Loot.PageOption then options[#options + 1] = ME.Loot:PageOption() end
    if ME.JunkBank then options[#options + 1] = ME.JunkBank:PageOption() end
    if ME.MissingItems then Add(ME.MissingItems:SubmenuOption(), "missingItems") end
    local knowledge = ME.Knowledge and QoL and QoL:AddCharacterOption(ME.Knowledge:SubmenuOption(), "knowledge")
    local doNotLearn = ME.DoNotLearn and QoL and QoL:AddCharacterOption(ME.DoNotLearn:SubmenuOption(), "doNotLearn")
    if knowledge and doNotLearn then
        options[#options + 1] = LearningPage(knowledge, doNotLearn)
    else
        if knowledge then options[#options + 1] = knowledge end
        if doNotLearn then options[#options + 1] = doNotLearn end
    end
    if #options == 0 then return {} end
    return {
        {
            type    = "submenu",
            name    = "Items",
            icon    = SUBMENU_ICON,
            tooltip = "Your items and loot:\n" .. AllinOne:Bullets({
                "Puts your loot in chat",
                "Sells your junk and deposits your gold",
                "Marks items you're missing",
                "Shows what your characters know",
                "Stops you from learning things by accident",
            }),
            options = options,
        },
    }
end

ME:RegisterFeature(Items)
