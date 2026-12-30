--[[------------------------------------------------------------------------------------------------
Title:          House Data Manager
Author:         Static_Recharge
Description:    Keeps track of the user's owned houses and which zones they are in.
------------------------------------------------------------------------------------------------]]--


--[[------------------------------------------------------------------------------------------------
Libraries and Aliases
------------------------------------------------------------------------------------------------]]--
local CDM = ZO_COLLECTIBLE_DATA_MANAGER
local SR = StaticsRecruiter


--[[------------------------------------------------------------------------------------------------
Houses Class Initialization
Houses    - Object containing all functions, tables, variables,and constants.
  |-  Data      - Contains the gathered data for each house the player owns. Indexed the same as the 
                game client.
------------------------------------------------------------------------------------------------]]--
local Houses = {}


--[[------------------------------------------------------------------------------------------------
Houses.Initialize()
Inputs:				None
Outputs:			None
Description:	Initializes all of the variables and tables.
------------------------------------------------------------------------------------------------]]--
function Houses.Initialize()
  Houses.Data = {}
  Houses.Update()
end


--[[------------------------------------------------------------------------------------------------
Houses.Update()
Inputs:				None
Outputs:			None
Description:	Updates the internal housing data.
------------------------------------------------------------------------------------------------]]--
function Houses.Update()
  Houses.Data = {}
  local function IsHousingCat(categoryData)
    return categoryData:IsHousingCategory()
  end

  local function IsHouseCollectible(collectibleData)
    return collectibleData:IsCategoryType(COLLECTIBLE_CATEGORY_TYPE_HOUSE)
  end

	for i, categoryData in CDM:CategoryIterator({IsHousingCat}) do
		for j, subCategoryData in categoryData:SubcategoryIterator({IsHousingCat}) do
			for k, subCatCollectibleData in subCategoryData:CollectibleIterator({IsHouseCollectible}) do
				if subCatCollectibleData:IsUnlocked() and not subCatCollectibleData:IsBlocked() then
					local name, _, _, _, _, _, _, _, _ = GetCollectibleInfo(subCatCollectibleData:GetId())
					local houseID = subCatCollectibleData:GetReferenceId()
					local data = {
            name = name,
            houseID = houseID,
            zoneID = GetHouseFoundInZoneId(houseID),
					}
					table.insert(Houses.Data, data)
				end
			end
		end
	end
	--table.sort(Houses.Data, function(k1, k2) return k1.name < k2.name end)
end


--[[------------------------------------------------------------------------------------------------
Houses.GetHouseName(id)
Inputs:				id 					    - The ID of the house to get the name of.  
Outputs:			name            - The name of the house in question.
Description:	Returns the name of the house with the specified ID.
------------------------------------------------------------------------------------------------]]--
function Houses.GetHouseName(id)
  for i,v in ipairs(Houses.Data) do
    if v.houseID == id then
      return v.name
    end
  end
end


--[[------------------------------------------------------------------------------------------------
Houses.GetZoneID(id)
Inputs:				id 					    - The ID of the house to get the zone ID of.  
Outputs:			zoneID          - The zone ID of the house in question.
Description:	Returns the zone ID of the house with the specified ID.
------------------------------------------------------------------------------------------------]]--
function Houses.GetZoneID(id)
  local zoneID
  for i,v in ipairs(Houses.Data) do
    if v.houseID == id then
      return v.zoneID
    end
  end
end


--[[------------------------------------------------------------------------------------------------
Houses.GetHouseIDFromZoneID(id)
Inputs:				id 					    - The ID of the zone to get the house ID of.  
Outputs:			houseID         - The house ID of the zone in question.
Description:	Returns the house ID of the zone with the specified ID.
------------------------------------------------------------------------------------------------]]--
function Houses.GetHouseIDFromZoneID(id)
  local houseID
  for i,v in ipairs(Houses.Data) do
    if v.zoneID == id then
      return v.houseID
    end
  end
end


--[[------------------------------------------------------------------------------------------------
Houses.GetHouseNamesList()
Inputs:				None
Outputs:			Names       		- Table of house names in order of index.
Description:	Returns a table of house names for the purposes of creating drowpdown menus.
------------------------------------------------------------------------------------------------]]--
function Houses.GetHouseNamesList()
  local Names = {}
  for i,v in ipairs(Houses.Data) do
    table.insert(Names, v.name)
  end
  return Names
end


--[[------------------------------------------------------------------------------------------------
Houses.GetHouseIDList()
Inputs:				None
Outputs:			IDs       		  - Table of house IDs in order of index.
Description:	Returns a table of house IDs for the purposes of creating drowpdown menus.
------------------------------------------------------------------------------------------------]]--
function Houses.GetHouseIDList()
  local IDs = {}
  for i,v in ipairs(Houses.Data) do
    table.insert(IDs, v.houseID)
  end
  return IDs
end


--[[------------------------------------------------------------------------------------------------
Template Assignment
------------------------------------------------------------------------------------------------]]--
SR.Houses = Houses