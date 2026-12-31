FlobotsBlameGame = FlobotsBlameGame or {}
local this = FlobotsBlameGame

----------------------------------
--       Blame Generation       --
----------------------------------

-- Core function to pick a blame target and reason
function this.GenerateBlame()
    local targetName = ""
    local reason = ""
    local groupSize = GetGroupSize()

    -- 70% chance to pick a group member if in a group
    if math.random() <= this.constants.PLAYER_BLAME_CHANCE then --and groupSize > 0 then
        local candidates = {			
		}
        for i = 1, groupSize do
            local unitTag = GetGroupUnitTagByIndex(i)
            if DoesUnitExist(unitTag) then
                local rawName = GetUnitName(unitTag)
                table.insert(candidates, zo_strformat(SI_UNIT_NAME, rawName))
            end
        end

		--testing - add a phantom player if there are none generated
		if #candidates == 0 then table.insert(candidates, zo_strformat(SI_UNIT_NAME, "a shadowy figure")) end
		
        if #candidates > 0 then
            targetName = candidates[math.random(#candidates)]
            reason = this.playerReasons[math.random(#this.playerReasons)]
        end
    end

    -- Fallback to external factor (30% roll or solo play)
    if targetName == "" then
        local factor = this.externalFactors[math.random(#this.externalFactors)]
        targetName = factor.name
        reason = factor.reasons[math.random(#factor.reasons)]
    end

    return targetName, reason
end

-- Formats and announces the blame string via Utils.UserError
function this.AnnounceBlame(eventText)
    -- Default event text if none is passed in
    if not eventText or eventText == "" then
        eventText = "That happened"
    end

    local target, reason = this.GenerateBlame()
    
    -- Format: "That happened because [Target] — [Reason]"
    local chatMsg = string.format("%s because of %s - %s.", eventText, target, reason)
    local alertMsg = string.format("%s because of %s - %s", eventText, target, reason)

    -- Outputs both to chat console and small center screen announcement
    this.Utils.UserError(chatMsg, alertMsg)
end

-- Whether a death reported for this unit tag gets a message of its own.
-- In a group the local player has two tags, "player" and a group tag, and the game may report the same
-- death for both. Only "player" counts, as it also exists outside a group. The "group" prefix also
-- matches the companions of group members, whose deaths get no message.
function this.IsAnnouncedUnit(unitTag)
    if unitTag == "player" then return true end
    return not IsGroupCompanionUnitTag(unitTag) and not AreUnitsEqual(unitTag, "player")
end

-- Death event callback
local function OnUnitDied(eventCode, unitTag, isDead)
    -- isDead is true on death, false on respawn/revive
    if not isDead or not this.IsAnnouncedUnit(unitTag) then return end
	--d("OnUnitDied unitTag " .. unitTag)
    -- Get character name formatted without gender tags (^Mx)
    local rawName = GetUnitName(unitTag)
    --local victimName = --tostring(rawName) -- ZO_StrFormat(SI_UNIT_NAME, rawName)
	local victimName = zo_strformat(SI_UNIT_NAME, rawName)
    -- Trigger the blame announcement!
    this.AnnounceBlame(tostring(victimName) .. " died")
end

----------------------------------
--           Keybinds           --
----------------------------------

-- Called by keybinds, slash commands, or debugging
function this.TriggerBlameKey()
    this.AnnounceBlame("That happened")
end

local function InitializeDiagnostics()
    local diagnostics = FlobotsBlameGame_Diagnostics
    if diagnostics == nil then
        diagnostics = {}
        FlobotsBlameGame_Diagnostics = diagnostics
    elseif type(diagnostics) ~= "table" then
        error("FlobotsBlameGame_Diagnostics must be a table")
    end

    local releaseSuite = diagnostics.releaseSuite
    if releaseSuite == nil then
        releaseSuite = {}
        diagnostics.releaseSuite = releaseSuite
    elseif type(releaseSuite) ~= "table" then
        error("FlobotsBlameGame_Diagnostics.releaseSuite must be a table")
    end

    if releaseSuite.testReports ~= nil and type(releaseSuite.testReports) ~= "string" then
        d("FlobotsBlameGame diagnostics releaseSuite.testReports is malformed; the next suite run will replace it.")
    end

    this.Diagnostics = diagnostics
end

local function Initialize()
    InitializeDiagnostics()

	--CreateSettingsPanel()
    ZO_CreateStringId("SI_BINDING_NAME_FlobotsBlameGame_Debug_Key", "Debug Key")
	ZO_CreateStringId("SI_BINDING_NAME_FlobotsBlameGame_Blame_Key", "Blame")
	
	-- Set up initial state 
	--e.g. GetState()
	
	--any event registrations
	-- One registration each for the player and the group, as a registration can't match either of two tag filters
	EVENT_MANAGER:RegisterForEvent(this.Name .. "PlayerDeath", EVENT_UNIT_DEATH_STATE_CHANGED, OnUnitDied)
	EVENT_MANAGER:AddFilterForEvent(this.Name .. "PlayerDeath", EVENT_UNIT_DEATH_STATE_CHANGED, REGISTER_FILTER_UNIT_TAG, "player")

	EVENT_MANAGER:RegisterForEvent(this.Name .. "GroupDeath", EVENT_UNIT_DEATH_STATE_CHANGED, OnUnitDied)
	EVENT_MANAGER:AddFilterForEvent(this.Name .. "GroupDeath", EVENT_UNIT_DEATH_STATE_CHANGED, REGISTER_FILTER_UNIT_TAG_PREFIX, "group")
end

local function OnAddOnLoaded(event, addonName)
    if addonName == this.Name then
        EVENT_MANAGER:UnregisterForEvent(this.Name, EVENT_ADD_ON_LOADED)
        Initialize()
    end
end

EVENT_MANAGER:RegisterForEvent(this.Name, EVENT_ADD_ON_LOADED, OnAddOnLoaded)

--	Hotkeys
function this.BlameKey()
	this.AnnounceBlame("That happened")
end
----------------------------------
--	Debug
----------------------------------
function this.RunReleaseUnitTests()
    local releaseSuite = this.Diagnostics.releaseSuite
    local version = this.Version
    releaseSuite.testReports = GetTimeStamp() .. " | " .. version .. " | IN PROGRESS"

    local passed, total = this.UnitTests.ReleaseSuite()
    if type(passed) ~= "number" or type(total) ~= "number"
        or passed % 1 ~= 0 or total % 1 ~= 0
        or passed < 0 or total <= 0 or passed > total then
        error("FlobotsBlameGame release suite returned invalid test counts")
    end

    releaseSuite.testReports = GetTimeStamp() .. " | " .. version .. " | " .. passed .. "/" .. total .. " tests passed"
    d("FlobotsBlameGame release suite: " .. passed .. "/" .. total .. " tests passed")
end

function this.Debug()
    this.RunReleaseUnitTests()
end
