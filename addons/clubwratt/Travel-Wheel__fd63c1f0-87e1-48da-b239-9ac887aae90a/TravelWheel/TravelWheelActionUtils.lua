-- TravelWheelActionUtils.lua: Pure: the group and instance actions a wheel
-- entry can hold (travel to the group leader, leave the instance, leave the
-- group, the dungeon's difficulty, reset the dungeon), and the words for why
-- one cannot be done now.

local TravelWheelActionUtils = {}

---@class TravelWheelAction
---@field id string Saved on the destination as `action`
---@field name string
---@field icon string
---@field description string What the wheel entry does, for LibRadialMenu and the info panel

---Every action, in the order the settings list them.
---@type TravelWheelAction[]
TravelWheelActionUtils.ACTIONS = {
    {
        id = "groupLeader",
        name = "Travel to Group Leader",
        icon = "EsoUI/Art/LFG/LFG_leader_icon.dds",
        description = "Travels to your group's leader, wherever they are, as the group menu does. Leading a group of two, travels to the other member. Free.",
    },
    {
        id = "leaveInstance",
        name = "Leave Instance",
        icon = "/esoui/art/guild/gamepad/gp_guild_menuicon_leaveguild.dds",
        description = "Takes you out of the dungeon, trial or other instance you are in at once, as the group menu's Leave Instance does, with no question first. Your group stays; travel to a member still inside to go back.",
    },
    {
        id = "leaveGroup",
        name = "Leave Group",
        icon = "/esoui/art/menubar/gamepad/gp_playermenu_icon_quit.dds",
        description = "Leaves your group at once, with no question first.",
    },
    {
        id = "normal",
        name = "Dungeon Difficulty: Normal",
        icon = "EsoUI/Art/LFG/Gamepad/gp_LFG_menuIcon_normalDungeon.dds",
        description = "Sets the dungeon difficulty to Normal. Outside a dungeon, alone or as the group's leader.",
    },
    {
        id = "veteran",
        name = "Dungeon Difficulty: Veteran",
        icon = "EsoUI/Art/LFG/Gamepad/gp_LFG_menuIcon_veteranDungeon.dds",
        description = "Sets the dungeon difficulty to Veteran. Outside a dungeon, alone or as the group's leader.",
    },
    {
        id = "resetDungeon",
        name = "Reset Dungeon",
        icon = "/esoui/art/icons/mapkey/mapkey_dungeon.dds",
        description = "Resets the dungeon or trial you just left: switches the difficulty over and back, which gives you a fresh instance. Outside it, alone or as the group's leader.",
    },
}

---@param id string
---@return TravelWheelAction|nil
function TravelWheelActionUtils.Find(id)
    for _, action in ipairs(TravelWheelActionUtils.ACTIONS) do
        if action.id == id then
            return action
        end
    end
    return nil
end

---@param action TravelWheelAction
---@return TravelWheelDestination destination Without an id
function TravelWheelActionUtils.Destination(action)
    return { kind = "action", action = action.id, name = action.name, icon = action.icon }
end

---Why the group leader, or the other member of a group of two the player
---leads, cannot be travelled to now, or nil.
---@param facts table { grouped, isLeader = the player leads and has no one other member, who, online }
---@return string|nil
function TravelWheelActionUtils.LeaderBlock(facts)
    if not facts.grouped then
        return "you are not in a group"
    end
    if facts.isLeader then
        return "you are the group leader"
    end
    if not facts.online then
        return facts.who .. " is offline"
    end
    return nil
end

TravelWheel.ActionUtils = TravelWheelActionUtils
