--[[------------------------------------------------------------------------------------------------
Title:          Friend Data Manager
Author:         Static_Recharge
Description:    Provides functions for searching the user's friends list for required zones.
------------------------------------------------------------------------------------------------]]--


--[[------------------------------------------------------------------------------------------------
Libraries and Aliases
------------------------------------------------------------------------------------------------]]--
local SR = StaticsRecruiter


--[[------------------------------------------------------------------------------------------------
Friends Class Initialization
Friends    - Object containing all functions, tables, variables,and constants.
------------------------------------------------------------------------------------------------]]--
local Friends = {}


--[[------------------------------------------------------------------------------------------------
Friends.Initialize()
Inputs:				None  
Outputs:			None
Description:	Initializes all of the variables and tables.
------------------------------------------------------------------------------------------------]]--
function Friends.Initialize()
  Friends.PlayerOfflineStatus = PLAYER_STATUS_OFFLINE
end


--[[------------------------------------------------------------------------------------------------
Friends.GetFriendInZone(zoneID)
Inputs:				zoneID            - The zone ID to look for a friend in.  
Outputs:			displayName       - The display name of the friend found (nillable).
Description:	Returns the name of a friend in the zone in question or nil if none found.
------------------------------------------------------------------------------------------------]]--
function Friends.GetFriendInZone(zoneID, excludedTargets)
  for friendIndex = 1, GetNumFriends() do
    local displayName, _, status, _ = GetFriendInfo(friendIndex)
    local _, _, _, _, _, _, _, zoneId, _ = GetFriendCharacterInfo(friendIndex)
    if status ~= Friends.PlayerOfflineStatus and not (excludedTargets and excludedTargets[displayName]) then
      if zoneId == zoneID then
        return displayName
      end
    end
  end
  return nil
end


--[[------------------------------------------------------------------------------------------------
Template Assignment
------------------------------------------------------------------------------------------------]]--
SR.Friends = Friends