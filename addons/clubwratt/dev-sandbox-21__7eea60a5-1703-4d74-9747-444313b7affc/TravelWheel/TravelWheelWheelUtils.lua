-- TravelWheelWheelUtils.lua: Pure helpers for the wheel entries.

local TravelWheelWheelUtils = {}

---LibRadialMenu lists an addon's entries sorted by id, so the ids are
---zero-padded to keep the order they were added in.
---@param number integer
---@return string
function TravelWheelWheelUtils.EntryId(number)
    return string.format("d%04d", number)
end

---The text LibRadialMenu shows when the entry is assigned to a slot.
---@param destination TravelWheelDestination
---@return string
function TravelWheelWheelUtils.Description(destination)
    if destination.kind == "node" then
        return "Pays the recall fee and arrives at this exact spot."
    end
    if destination.kind == "house" then
        if destination.outside then
            return "Travels to the front door of the house. Free."
        end
        if destination.owner then
            return "Travels into this player's house, as House Tours does. Free."
        end
        return "Travels into the house. Free."
    end
    if destination.kind == "campaign" then
        return "Joins the campaign's queue. Leading a group, it asks solo or group first; alone, or in a group someone else leads, you are queued solo. Free."
    end
    if destination.kind == "unstuck" then
        return "Opens the game's Get Me Unstuck prompt, the one in the Help menu: confirm there. Costs what the prompt says."
    end
    if destination.kind == "zone" then
        local where = ({
            current = "the zone you are in",
            quest = "the zone your focused quest goes on in",
            any = "any zone, the quickest way to a wayshrine",
        })[destination.zonePick] or "this zone"
        return "Free trip to " .. where .. ": travels to a group member, friend or guildmate there and lands at the wayshrine nearest them, so which wayshrine is not known."
            .. (destination.zonePick == "any" and "" or " With nobody there, goes to the front door of a house you own in the zone.")
    end
    if destination.kind == "friend" then
        return destination.home and "Travels to this friend's primary residence, when they let you in. Free."
            or "Travels to this friend, wherever they are, as the friends list does. Free."
    end
    if destination.kind == "action" then
        local action = TravelWheel.ActionUtils.Find(destination.action)
        return action and action.description or "An action this version does not know."
    end
    return "Joins the battleground queues ticked for this entry, in one search, as ticking them in the Activity Finder does. Free."
end

TravelWheel.WheelUtils = TravelWheelWheelUtils
