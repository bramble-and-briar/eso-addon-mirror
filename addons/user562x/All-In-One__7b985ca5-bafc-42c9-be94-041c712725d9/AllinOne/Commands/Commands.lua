local ME = AllinOne
local Commands = {}
ME.Commands = Commands

--------------------------------------------------
-- Config
--------------------------------------------------
local SUBMENU_ICON = "EsoUI/Art/MenuBar/Gamepad/gp_playerMenu_icon_textChat.dds"
local FEATURE      = "Commands"

local owned = {}
local taken = {}

--------------------------------------------------
-- Helpers
--------------------------------------------------
local function Say(text)
    ME:Chat(ME:ChatPrefix(FEATURE) .. text)
end

local function InGroup()
    return IsUnitGrouped("player")
end

--------------------------------------------------
-- Actions
--------------------------------------------------
local function ReloadNow()
    ReloadUI("ingame")
end

local function OpenMenu()
    local panel = ME.settingsPanel
    if panel and panel.Open then
        panel:Open()
    else
        Say("Can't open the All In One menu right now.")
    end
end

local function RepairGear()
    if ME.Gear and ME.Gear.RepairNow then ME.Gear:RepairNow() end
end

local function RechargeWeapons()
    if ME.Gear and ME.Gear.RechargeNow then ME.Gear:RechargeNow() end
end

local function TradeUnwanted()
    if ME.Trade then ME.Trade:LinkUnwanted() end
end

local function BindAll()
    if ME.BindAll then ME:BindAll() end
end

local function ReadyCheck()
    if not InGroup() then
        Say("You're not in a group.")
        return
    end
    ZO_SendReadyCheck()
end

local function LeaveGroup()
    if not InGroup() then
        Say("You're not in a group.")
        return
    end
    GroupLeave()
end

local function TravelHome()
    local houseId = GetHousingPrimaryHouse()
    if not houseId or houseId == 0 then
        Say("You don't have a primary home. Set one in Collections > Housing.")
        return
    end
    if IsUnitInCombat("player") then
        Say("Can't travel home in combat.")
        return
    end
    RequestJumpToHouse(houseId, false)
end

local function LoadBuild(text, command)
    if ME.Builds and ME.Builds.LoadByName then ME.Builds:LoadByName(text, command) end
end

local function WheelAction(id)
    return function()
        if ME.Wheel and ME.Wheel.RunAction then ME.Wheel:RunAction(id, FEATURE) end
    end
end

--------------------------------------------------
-- List
--------------------------------------------------
local LIST = {
    {
        group = "General",
        { short = "/ru",  long = "/reloadui",  name = "Reload UI",               run = ReloadNow,
          tip = "Reloads your UI." },
        { short = "/aio", long = "/allinone",  name = "Open All In One",         run = OpenMenu, noButton = true,
          tip = "Opens this menu." },
        { short = "/home",                     name = "Travel Home",             run = TravelHome,
          tip = "Travels to your primary residence." },
        { short = "/pets", long = "/despawnpets", name = "Despawn Pets",         run = WheelAction("pets"),
          tip = "Despawns your combat pets." },
    },
    {
        group = "Gear",
        { short = "/rg",  long = "/repairgear",      name = "Repair Gear",        run = RepairGear,
          tip = function()
              return "Repairs all the gear you're wearing, using your " .. ME:GameIcon("repairkit") .. "repair kits."
          end },
        { short = "/rcw", long = "/rechargeweapons", name = "Recharge Weapons",   run = RechargeWeapons,
          tip = function()
              return "Recharges the weapons you're wearing, using your " .. ME:GameIcon("soulgem") .. "filled soul gems."
          end },
    },
    {
        group = "Builds",
        { short = "/build", long = "/loadbuild",   name = "Load a Build",         run = LoadBuild, noButton = true, after = "a build's name",
          tip = function()
              return "Loads one of your saved builds, like " .. ME:TipName("/build Trial DPS") .. ". Capital letters don't matter.\n\n"
                  .. "Without a name, it lists your builds in chat."
          end },
    },
    {
        group = "Loot",
        { short = "/tuw", long = "/tradeunwanted", name = "Trade Unwanted",       run = TradeUnwanted,
          tip = "Links your tradeable set pieces from this trial or dungeon in group chat. Use it again for more." },
        { short = "/bindall",                      name = "Bind All",             run = BindAll,
          tip = "Binds the set pieces in your bags that you haven't collected yet." },
    },
    {
        group = "Group",
        { short = "/rc",  long = "/readycheck",    name = "Ready Check",          run = ReadyCheck,
          tip = "Starts a ready check for your group." },
        { short = "/lg",  long = "/leavegroup",    name = "Leave Group",          run = LeaveGroup,
          tip = "Leaves your group." },
        { short = "/reform", long = "/reformgroup", name = "Reform Group",        run = WheelAction("reform"),
          tip = "Breaks up your group and invites everyone back. Asks first.\n\nOnly works if you're the group leader." },
        { short = "/leader", long = "/traveltoleader", name = "Travel to Group Leader", run = WheelAction("leader"),
          tip = "Travels to your group leader." },
        { short = "/li",  long = "/leaveinstance", name = "Leave Instance",       run = WheelAction("leaveInstance"),
          tip = "Takes you out of the dungeon, trial or arena you're in." },
        { short = "/ri",  long = "/resetinstance", name = "Reset Instance",       run = WheelAction("resetInstance"),
          tip = function()
              return "Resets the dungeon so it starts over next time you go in.\n\n"
                  .. ME:TipWarn("You need to be outside the dungeon, and be the group leader if you're in a group.")
          end },
        { short = "/normal", long = "/dungeonnormal", name = "Dungeon Mode: Normal", run = WheelAction("normal"),
          tip = "Sets your dungeon mode to Normal." },
        { short = "/vet", long = "/dungeonvet",    name = "Dungeon Mode: Vet",    run = WheelAction("veteran"),
          tip = "Sets your dungeon mode to Veteran." },
    },
}

--------------------------------------------------
-- Register
--------------------------------------------------
local function Claim(name, run)
    if not name then return end
    local current = SLASH_COMMANDS[name]
    if current ~= nil and current == owned[name] then return end
    if current == nil then
        owned[name] = function(text) run(text, name) end
        SLASH_COMMANDS[name] = owned[name]
        taken[name] = nil
    else
        taken[name] = true
    end
end

local function RegisterAll()
    if not SLASH_COMMANDS then return end
    for i = 1, #LIST do
        for j = 1, #LIST[i] do
            local entry = LIST[i][j]
            Claim(entry.short, entry.run)
            Claim(entry.long, entry.run)
        end
    end
end

local function Works(name)
    return name ~= nil and SLASH_COMMANDS ~= nil and SLASH_COMMANDS[name] ~= nil and not taken[name]
end

local function Typed(entry)
    local names = {}
    if Works(entry.short) then names[#names + 1] = ME:TipName(entry.short) end
    if entry.long and SLASH_COMMANDS and SLASH_COMMANDS[entry.long] then names[#names + 1] = ME:TipName(entry.long) end
    return names
end

--------------------------------------------------
-- Menu
--------------------------------------------------
local function Tooltip(entry)
    return function()
        local text = type(entry.tip) == "function" and entry.tip() or entry.tip
        local names = Typed(entry)
        if #names > 0 then
            local after = entry.after and (", then " .. entry.after .. ",") or ""
            text = text .. "\n\nType " .. table.concat(names, " or ") .. after .. " in chat."
        end
        if taken[entry.short] then
            text = text .. "\n\n" .. ME:TipWarn(entry.short .. " is already used by another add-on, so use the longer one.")
        end
        if not entry.noButton then
            text = text .. "\n\nOr press " .. ME:ActionButton("UI_SHORTCUT_PRIMARY", "A") .. " Run here."
        end
        return text
    end
end

local function RowName(entry)
    return function()
        local label = entry.short
        if taken[entry.short] and entry.long then label = entry.long end
        return ME:Accent(label) .. "   " .. entry.name
    end
end

function Commands:GetOptions()
    local options = {}
    for i = 1, #LIST do
        local section = LIST[i]
        options[#options + 1] = { type = "header", name = section.group }
        for j = 1, #section do
            local entry = section[j]
            local option = {
                type    = "button",
                name    = RowName(entry),
                tooltip = Tooltip(entry),
            }
            if not entry.noButton then
                option.buttonText = "Run"
                option.func = function() entry.run() end
            end
            options[#options + 1] = option
        end
    end
    return {
        {
            type    = "submenu",
            name    = "Commands",
            icon    = SUBMENU_ICON,
            tooltip = "Chat commands you can type in text chat, like /ru to reload your UI:\n" .. ME:Bullets({
                "General",
                "Gear",
                "Builds",
                "Loot",
                "Group",
            }) .. "\n\nYou can also run each one from here.",
            options = options,
        },
    }
end

--------------------------------------------------
-- Lifecycle
--------------------------------------------------
function Commands:Init()
    RegisterAll()
end

function Commands:OnPlayerActivated()
    RegisterAll()
end

ME:RegisterFeature(Commands)
