--[[------------------------------------------------------------------------------------------------
Title:          Guild Data Manager
Author:         Static_Recharge
Description:    Keeps track of the user's guild information.
------------------------------------------------------------------------------------------------]]--


--[[------------------------------------------------------------------------------------------------
Libraries and Aliases
------------------------------------------------------------------------------------------------]]--
local SR = StaticsRecruiter


--[[------------------------------------------------------------------------------------------------
Guilds Class Initialization
Guilds    - Object containing all functions, tables, variables,and constants.
  |-  Data      - Contains the gathered data for each guild. Indexed the same as the game client.
------------------------------------------------------------------------------------------------]]--
local Guilds = {}


--[[------------------------------------------------------------------------------------------------
Guilds.Initialize()
Inputs:				None
Outputs:			None
Description:	Initializes all of the variables and tables.
------------------------------------------------------------------------------------------------]]--
function Guilds.Initialize()
  Guilds.PlayerOfflineStatus = PLAYER_STATUS_OFFLINE
  Guilds.Data = {}
	Guilds.Update()
end


--[[------------------------------------------------------------------------------------------------
Guilds.Update()
Inputs:				None
Outputs:			None
Description:	Updates the internal guild data.
------------------------------------------------------------------------------------------------]]--
function Guilds.Update()
	Guilds.Data = {}
	for i = 1, 5 do
		local id = GetGuildId(i)
		if id ~= 0 then
			Guilds.Data[i] = {
				guildID = id,
				name = GetGuildName(id),
			}
			-- Create new savedvar entry if none exists.
			if not SR.SV.Guilds[id] then
				SR.SV.Guilds[id] = {}
			end
		end
	end
end


--[[------------------------------------------------------------------------------------------------
Guilds.GetGuildMemberInZone(zoneID)
Inputs:				zoneID            - The zone ID to look for a guild member in.  
Outputs:			displayName       - The display name of the guild member found (nillable).
Description:	Returns the name of a guild member in the zone in question or nil if none found.
------------------------------------------------------------------------------------------------]]--
function Guilds.GetGuildMemberInZone(zoneID, excludedTargets)
  for i,v in ipairs(Guilds.Data) do
		for memberIndex=1, GetNumGuildMembers(v.guildID) do
			local displayName, _, _, status, _ = GetGuildMemberInfo(v.guildID, memberIndex)
			local _, _, _, _, _, _, _, zoneId, _ = GetGuildMemberCharacterInfo(v.guildID, memberIndex)
			if status ~= Guilds.PlayerOfflineStatus and not (excludedTargets and excludedTargets[displayName]) then
				if zoneId == zoneID and displayName ~= GetDisplayName() then
					return displayName
				end
			end
		end
	end
	return nil
end


--[[------------------------------------------------------------------------------------------------
Guilds.GetGuildNamesList()
Inputs:				None
Outputs:			Names       		- Table of guild names in order of index.
Description:	Returns a table of guild names for the purposes of creating drowpdown menus.
------------------------------------------------------------------------------------------------]]--
function Guilds.GetGuildNamesList()
	local Names = {}
	for i,v in ipairs(Guilds.Data) do
		table.insert(Names, v.name)
	end
	return Names
end


--[[------------------------------------------------------------------------------------------------
Guilds.GetGuildIDList()
Inputs:				None
Outputs:			IDs       			- Table of guild IDs in order of index.
Description:	Returns a table of guild IDs for the purposes of creating drowpdown menus.
------------------------------------------------------------------------------------------------]]--
function Guilds.GetGuildIDList()
	local IDs = {}
	for i,v in ipairs(Guilds.Data) do
		table.insert(IDs, v.guildID)
	end
	return IDs
end

function Guilds.GetGuildCrestMarkup(guildID)
	local _, _, _, _, crestCategoryIndex, crestStyleIndex = GetGuildHeraldryAttribute(guildID)
	if not crestCategoryIndex or crestCategoryIndex == 0 or not crestStyleIndex or crestStyleIndex == 0 then
		return ""
	end

	local _, crestTexture = GetHeraldryCrestStyleInfo(crestCategoryIndex, crestStyleIndex)
	if not crestTexture or crestTexture == "" then
		return ""
	end

	return zo_iconFormat(crestTexture, 28, 28) .. " "
end


--[[------------------------------------------------------------------------------------------------
Template Assignment
------------------------------------------------------------------------------------------------]]--
SR.Guilds = Guilds