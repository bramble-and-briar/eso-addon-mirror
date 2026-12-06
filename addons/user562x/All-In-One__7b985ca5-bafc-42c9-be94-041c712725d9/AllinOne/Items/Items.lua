local ME = AllinOne
local Items = {}
ME.Items = Items

--------------------------------------------------
-- Config
--------------------------------------------------
local SUBMENU_ICON = "EsoUI/Art/MenuBar/Gamepad/gp_playerMenu_icon_inventory.dds"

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
    if ME.MissingItems then Add(ME.MissingItems:SubmenuOption(), "missingItems") end
    if ME.Loot and ME.Loot.PageOption then options[#options + 1] = ME.Loot:PageOption() end
    if ME.Knowledge then Add(ME.Knowledge:SubmenuOption(), "knowledge") end
    if ME.DoNotLearn then Add(ME.DoNotLearn:SubmenuOption(), "doNotLearn") end
    if #options == 0 then return {} end
    return {
        {
            type    = "submenu",
            name    = "Items",
            icon    = SUBMENU_ICON,
            tooltip = AllinOne:Bullets({
                "Marks items you're missing",
                "Puts your loot in chat",
                "Shows what your characters know",
                "Stops you from learning things by accident",
            }),
            options = options,
        },
    }
end

ME:RegisterFeature(Items)
