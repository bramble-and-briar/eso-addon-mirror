local ME = AllinOne

--------------------------------------------------
-- Page Icons
--------------------------------------------------
local ART = {
    abilityBar   = "EsoUI/Art/Addons/Gamepad/gp_mod_listing_category_abilityBar.dds",
    dye          = "EsoUI/Art/Dye/dyes_tabIcon_dye_up.dds",
    timer        = "EsoUI/Art/Miscellaneous/Gamepad/gp_icon_timer32.dds",
    alarm        = "EsoUI/Art/Miscellaneous/timer_64.dds",
    buffs        = "EsoUI/Art/Addons/Gamepad/gp_mod_listing_category_buffsAndDebuffs.dds",
    quests       = "EsoUI/Art/MenuBar/Gamepad/gp_playerMenu_icon_quests.dds",
    performance  = "EsoUI/Art/Addons/Gamepad/gp_mod_listing_category_infoAndPluginBars.dds",
    streamer     = "EsoUI/Art/MenuBar/Gamepad/gp_playerMenu_icon_communications.dds",
    equipped     = "EsoUI/Art/Inventory/Gamepad/gp_inventory_icon_equipped.dds",
    repair       = "EsoUI/Art/Inventory/inventory_tabIcon_repair_over.dds",
    player       = "/esoui/art/dye/dyes_tabicon_player_over.dds",
    build        = "EsoUI/Art/Armory/buildItem_icon.dds",
    missing      = "EsoUI/Art/Inventory/Gamepad/gp_inventory_icon_locked_set_piece.dds",
    loot         = "EsoUI/Art/Inventory/newItem_icon.dds",
    bank         = "EsoUI/Art/Addons/Gamepad/gp_mod_listing_category_bankAndInventory.dds",
    learn        = "EsoUI/Art/Inventory/Gamepad/gp_inventory_icon_can_learn.dds",
    groupFinder  = "EsoUI/Art/LFG/Gamepad/LFG_menuIcon_groupFinder.dds",
    dungeon      = "/esoui/art/lfg/gamepad/lfg_activityicon_normaldungeon.dds",
    accept       = "EsoUI/Art/HUD/Gamepad/gp_radialIcon_accept_down.dds",
    groups       = "EsoUI/Art/MenuBar/Gamepad/gp_playerMenu_icon_groups.dds",
    currentGroup = "EsoUI/Art/LFG/Gamepad/LFG_menuIcon_currentGroup.dds",
    crown        = "EsoUI/Art/UnitFrames/Gamepad/gp_Group_Leader.dds",
    combat       = "EsoUI/Art/Addons/Gamepad/gp_mod_listing_category_combat.dds",
    trial        = "EsoUI/Art/Trials/trialPoints_normal.dds",
    check        = "EsoUI/Art/Miscellaneous/check_icon_64.dds",
    riding       = "EsoUI/Art/Mounts/ridingSkill_ready.dds",
    golden       = "EsoUI/Art/LFG/Gamepad/LFG_menuIcon_PromotionalEvents.dds",
    settings     = "EsoUI/Art/MenuBar/Gamepad/gp_playerMenu_icon_settings.dds",
    alert        = "EsoUI/Art/AnnounceWindow/gamepad/gp_announcement_Icon.dds",
    contacts     = "EsoUI/Art/MenuBar/Gamepad/gp_playerMenu_icon_contacts.dds",
    textChat     = "EsoUI/Art/MenuBar/Gamepad/gp_playerMenu_icon_textChat.dds",
    titles       = "EsoUI/Art/MenuBar/Gamepad/gp_playerMenu_icon_achievements.dds",
    scryable     = "EsoUI/Art/TreeIcons/gamepad/GP_antiquities_indexIcon_scryable.dds",
}

local BADGES = {
    [ALLIANCE_ALDMERI_DOMINION or 1]    = "EsoUI/Art/Stats/allianceBadge_aldmeri.dds",
    [ALLIANCE_EBONHEART_PACT or 2]      = "EsoUI/Art/Stats/allianceBadge_ebonheart.dds",
    [ALLIANCE_DAGGERFALL_COVENANT or 3] = "EsoUI/Art/Stats/allianceBadge_daggerfall.dds",
}

local function Game(kind)
    return function() return ME:GameTexture(kind) end
end

local function LureIcon()
    if type(GetNumFishingLures) ~= "function" or type(GetFishingLureInfo) ~= "function" then return nil end
    local first
    for lureIndex = 1, GetNumFishingLures() do
        local _, icon, stack = GetFishingLureInfo(lureIndex)
        if type(icon) == "string" and icon ~= "" then
            if (tonumber(stack) or 0) > 0 then return icon end
            first = first or icon
        end
    end
    return first
end

local function BadgeIcon()
    return BADGES[GetUnitAlliance("player")]
end

local BY_PAGE = {
    ["Action Bar/Layout"]        = ART.abilityBar,
    ["Ult & Potion"]             = Game("ultimate"),
    ["Appearance"]               = ART.dye,
    ["Trackers"]                 = ART.timer,
    ["Buffs & Debuffs"]          = ART.buffs,
    ["Buffs"]                    = ART.buffs,
    ["Debuffs"]                  = ART.buffs,
    ["Quest Tracker"]            = ART.quests,
    ["Performance"]              = ART.performance,
    ["Streamer"]                 = ART.streamer,
    ["Equipped Sets"]            = ART.equipped,
    ["Maintenance"]              = ART.repair,
    ["Equipped Items"]           = ART.player,
    ["Other Characters"]         = ART.build,
    ["Missing Items"]            = ART.missing,
    ["Loot"]                     = ART.loot,
    ["Knowledge & Do Not Learn"] = ART.learn,
    ["Character Knowledge"]      = ART.learn,
    ["Do Not Learn"]             = ART.learn,
    ["Junk & Bank"]              = ART.bank,
    ["Group Finder"]             = ART.groupFinder,
    ["Alarm"]                    = ART.alarm,
    ["Dungeon Finder"]           = ART.dungeon,
    ["Auto Ready Check"]         = ART.accept,
    ["Group Frames"]             = ART.groups,
    ["Group Frames/Layout"]      = ART.groups,
    ["Raid Layout"]              = ART.currentGroup,
    ["Crown"]                    = ART.crown,
    ["Ult Ready Effects"]        = Game("ultimate"),
    ["Hide Players"]             = ART.player,
    ["Trial & Archive Timer"]    = ART.trial,
    ["DPS / HPS Meter"]          = ART.combat,
    ["Confirmations"]            = ART.check,
    ["Mounts"]                   = ART.riding,
    ["Fishing"]                  = LureIcon,
    ["Auto Claim"]               = ART.golden,
    ["AutoConsume"]              = Game("food"),
    ["Food and Drink"]           = Game("food"),
    ["XP Boost"]                 = Game("xp"),
    ["AP Boost"]                 = Game("ap"),
    ["Account Settings"]         = ART.settings,
    ["Lua Errors"]               = ART.alert,
    ["Friends' Status"]          = ART.contacts,
    ["Chat Travel"]              = ART.textChat,
    ["Title & Guild Loop"]       = ART.titles,
    ["Lead Reminder"]            = Game("lead"),
    ["Antiquarian's Eye"]        = Game("eye"),
    ["Lead Marks"]               = ART.scryable,
}

local BY_PARENT = {
    ["Games"] = BadgeIcon,
}

local function PlainName(name)
    if type(name) ~= "string" then return nil end
    return (name:gsub("|c%x%x%x%x%x%x", ""):gsub("|r", ""))
end

local wrapped = setmetatable({}, { __mode = "k" })
local Walk

local function WalkChildren(option, parentName)
    local children = option.options
    if type(children) == "table" then
        Walk(children, parentName)
    elseif type(children) == "function" and not wrapped[children] then
        local original = children
        local wrapper = function(...)
            local result = original(...)
            Walk(result, parentName)
            return result
        end
        wrapped[wrapper] = true
        option.options = wrapper
    end
end

Walk = function(options, parentName)
    if type(options) ~= "table" then return end
    for i = 1, #options do
        local option = options[i]
        if type(option) == "table" and option.type == "submenu" then
            local name = PlainName(option.name)
            if name then
                local icon = BY_PAGE[(parentName or "") .. "/" .. name] or BY_PAGE[name] or BY_PARENT[parentName or ""]
                if icon then option.icon = icon end
            end
            WalkChildren(option, name or parentName)
        end
    end
end

function ME:ApplyPageIcons(options)
    if type(options) ~= "table" then return end
    for i = 1, #options do
        local category = options[i]
        if type(category) == "table" and category.type == "submenu" then
            WalkChildren(category, PlainName(category.name))
        end
    end
end
