local ME = AllinOne

--------------------------------------------------
-- Config
--------------------------------------------------
local ICON_HUD = "EsoUI/Art/Addons/Gamepad/gp_mod_listing_category_uiGraphics.dds"

--------------------------------------------------
-- Menu
--------------------------------------------------
local function AddPages(options, list)
    for j = 1, #list do
        local option = list[j]
        if type(option) == "table" and option.type == "submenu" then option.icon = nil end
        options[#options + 1] = option
    end
end

function ME:HudMenu()
    local options = {}
    if self.Trackers and type(self.Trackers.GetOptions) == "function" then AddPages(options, self.Trackers:GetOptions()) end
    if self.BuffsDebuffs and type(self.BuffsDebuffs.GetOptions) == "function" then AddPages(options, self.BuffsDebuffs:GetOptions()) end
    if self.QuestTracker and self.QualityOfLife then
        local page = self.QuestTracker:SubmenuOption()
        if page then AddPages(options, { self.QualityOfLife:AddCharacterOption(page, "questTracker") }) end
    end
    if self.Performance and type(self.Performance.GetOptions) == "function" then AddPages(options, self.Performance:GetOptions()) end
    if self.Streamer and type(self.Streamer.GetOptions) == "function" then AddPages(options, self.Streamer:GetOptions()) end
    if #options == 0 then return nil end
    return {
        type    = "submenu",
        name    = "HUD",
        icon    = ICON_HUD,
        tooltip = "Things you can add to your HUD, the info on your screen while you play:\n" .. ME:Bullets({
            "Trackers for Crux and Warmask",
            "Buffs and debuffs with timers",
            "Your quest tracker, moved where you want",
            "FPS, ping and add-on memory",
            "A message for your stream viewers",
        }) .. "\n\nEach one has its own page to turn it on.",
        options = options,
    }
end
