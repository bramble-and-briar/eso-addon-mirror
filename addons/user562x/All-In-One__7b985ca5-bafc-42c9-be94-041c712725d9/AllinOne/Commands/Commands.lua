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
    if ME.Loot and ME.Loot.LinkUnwanted then ME.Loot:LinkUnwanted() end
end

local function BindAll()
    if ME.Loot and ME.Loot.BindAll then ME.Loot:BindAll() end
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
        Say("You don't have a primary home. Set one in Collections → Housing.")
        return
    end
    if IsUnitInCombat("player") then
        Say("Can't travel home in combat.")
        return
    end
    RequestJumpToHouse(houseId, false)
end

--------------------------------------------------
-- List
--------------------------------------------------
local LIST = {
    {
        group = "General",
        { short = "/ru",  long = "/reloadui",  name = "Reload UI",               run = ReloadNow,
          tip = "Reloads your UI, a short loading screen that restarts your add-ons. Handy when something looks stuck." },
        { short = "/aio", long = "/allinone",  name = "Open All In One",         run = OpenMenu, noButton = true,
          tip = "Opens this menu." },
    },
    {
        group = "Gear",
        { short = "/rg",  long = "/repairgear",      name = "Repair Gear",        run = RepairGear,
          tip = function()
              return "Repairs every piece of gear you're wearing that isn't at 100%, using your " .. ME:GameIcon("repairkit") .. "repair kits.\n\n"
                  .. "Works even if " .. ME:TipName("Auto Repair") .. " is off, and doesn't wait for " .. ME:TipName("Repair Below") .. "."
          end },
        { short = "/rcw", long = "/rechargeweapons", name = "Recharge Weapons",   run = RechargeWeapons,
          tip = function()
              return "Recharges every weapon you're wearing that isn't full, using your " .. ME:GameIcon("soulgem") .. "filled soul gems.\n\n"
                  .. "Works even if " .. ME:TipName("Auto Charge") .. " is off, and doesn't wait for " .. ME:TipName("Charge Below") .. "."
          end },
    },
    {
        group = "Loot",
        { short = "/tuw", long = "/tradeunwanted", name = "Trade Unwanted",       run = TradeUnwanted,
          tip = "Links your tradeable set pieces from this trial or dungeon in group chat, so your group can ask for them. Use it again for more." },
        { short = "/bindall",                      name = "Bind All",             run = BindAll,
          tip = "Binds the set pieces in your bags that you haven't collected yet, so they're added to your Set Collection (sticker book)." },
    },
    {
        group = "Group",
        { short = "/rc",  long = "/readycheck",    name = "Ready Check",          run = ReadyCheck,
          tip = "Starts a ready check for your group." },
        { short = "/lg",  long = "/leavegroup",    name = "Leave Group",          run = LeaveGroup,
          tip = "Leaves your group." },
    },
    {
        group = "Travel",
        { short = "/home",                         name = "Travel Home",          run = TravelHome,
          tip = "Travels to your primary residence, your main house." },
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
        owned[name] = function() run() end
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
            text = text .. "\n\nType " .. table.concat(names, " or ") .. " in chat."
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
                "Loot",
                "Group",
                "Travel",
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
