--[[------------------------------------------------------------------------------------------------
Title:					Static's Recruiter
Author:					Static_Recharge
Version:				4.0.1
Description:		Creates a list of zones to teleport to for the purposes of recruiting.
------------------------------------------------------------------------------------------------]]--


--[[------------------------------------------------------------------------------------------------
Libraries and Aliases
------------------------------------------------------------------------------------------------]]--
local LAM2 = LibAddonMenu2
local CDM = ZO_COLLECTIBLE_DATA_MANAGER
local CS = CHAT_SYSTEM
local EM = EVENT_MANAGER
local LS = LibStatic


--[[------------------------------------------------------------------------------------------------
SR Initialization
------------------------------------------------------------------------------------------------]]--
StaticsRecruiter = {
  addonName = "StaticsRecruiter",
	addonVersion = "4.0.1",
	author = "|CFF0000Static_Recharge|r",
	msgMaxChars = MAX_TEXT_CHAT_INPUT_CHARACTERS,
	varsVersion = 1,
	autoStarted = false,
	waitingForFocus = false,
	zoneIndex = 1,
	destination = nil,
	completed = 0,
	total = 0,
	Zones = {},
	isJumping = false,
	currentJumpTarget = nil,
	failedTargets = {},
  jumpAttemptId = 0,
  combatInterrupted = false,
}
local SR = StaticsRecruiter

local Colors = {
  zone      = "66CCFF", -- Sky Blue
  house     = "F49B42", -- Go Home Orange
  player    = "99FF99", -- Soft Green
  wayshrine = "CC99FF", -- Soft Lavender
}

local function ColorText(hex, text)
  return string.format("|c%s%s%s", hex, tostring(text), "|cFFFFFF")
end

local function FormatZone(zoneID)
  return ColorText(Colors.zone, SR.Zones.GetZoneName(zoneID) or "Unknown Zone")
end

local function FormatHouse(houseID)
  return ColorText(Colors.house, SR.Houses.GetHouseName(houseID) or "Unknown House")
end

local function FormatPlayer(displayName)
  return ColorText(Colors.player, displayName)
end

local function FormatWayshrine()
  return ColorText(Colors.wayshrine, "Wayshrine")
end


--[[------------------------------------------------------------------------------------------------
SR.Initialize()
Inputs:				None
Outputs:			None
Description:	Initializes all of the variables, data managers, slash commands and event callbacks.
------------------------------------------------------------------------------------------------]]--
function SR.Initialize()
	-- Static definitions
	SR.Defaults = {
		Guilds = {},
		payWayshrineFee = false,
		autoFill = false,
		autoFillGuildSelection = nil,
		autoNext = false,
    autoResumeAfterCombat = true,
		chatEnabled = true,
    debugEnabled = false,
		zoneCheckbox = false,
		selectedProfile = 1,
		autoRetry = true,
    settingsChanged = true,
		Profiles = {
			[1] = {
				name = "Default",
				Zones = {
					[382] = true,		-- Reaper's March
					[383] = true,		-- Grahtwood
					[92] = true,		-- Bangkorai
					[19] = true,		-- Stormhaven
					[103] = true,		-- The Rift
					[57] = true,		-- Deshaan
					[888] = true,		-- Craglorn
					[849] = true,		-- Vvardenfell
					[1011] = true,	-- Summerset
					[1086] = true,	-- Northern Elseweyr
					[1160] = true,	-- Western Skyrim
					[1261] = true,	-- Blackwood
					[1381] = true,	-- High Isle
					[1414] = true,	-- Telvanni Peninsula
					[1443] = true,	-- West Weald
					[1502] = true, 	-- Solstice
				},
			},
		}
	}

	-- Saved variables initialization
	SR.SV = ZO_SavedVars:NewAccountWide("StaticsRecruiterAccountWideVars", SR.varsVersion, nil, SR.Defaults, GetWorldName())

  -- Library initialization
  local Options = {
		addonIdentifier = "Static's Recruiter",
    addonShortName = "SR",
		prefixColor = "66CCFF",
		textColor = "FFFFFF",
    useShortName = false,
		chatEnabled = SR.SV.chatEnabled,
		debugEnabled = SR.SV.debugEnabled,
	}
	SR.Chat = LS.ChatNew(Options)

	-- Module initialization
	SR.Houses.Initialize()
	SR.Guilds.Initialize()
	SR.Friends.Initialize()
	SR.Zones.Initialize()
	SR.Settings.Initialize()

	-- Event Registrations
	EM:RegisterForEvent(SR.addonName, EVENT_PLAYER_ACTIVATED, SR.OnPlayerActivated)
	EM:RegisterForEvent(SR.addonName, EVENT_CHAT_MESSAGE_CHANNEL, SR.OnChatMessageChannel)
	EM:RegisterForEvent(SR.addonName, EVENT_GAME_FOCUS_CHANGED, SR.OnGameFocusChanged)
	EM:RegisterForEvent(SR.addonName, EVENT_GUILD_SELF_JOINED_GUILD, SR.OnGuildJoined)
	EM:RegisterForEvent(SR.addonName, EVENT_GUILD_SELF_LEFT_GUILD, SR.OnGuildLeft)
  EM:RegisterForEvent(SR.addonName, EVENT_SOCIAL_ERROR, SR.OnSocialError)
  EM:RegisterForEvent(SR.addonName, EVENT_PLAYER_COMBAT_STATE, SR.OnCombatStateChanged)

	-- Slash commands declarations
	SLASH_COMMANDS["/srnext"] = SR.Travel
	SLASH_COMMANDS["/srmsg"] = SR.CommandParse
	SLASH_COMMANDS["/srreset"] = SR.ResetAutoTravelProgress
	--SLASH_COMMANDS["/srtest"] = SR.Test

	-- Keybindings associations
	ZO_CreateStringId("SI_BINDING_NAME_SR_TRAVEL", "Travel to Next Zone")
	ZO_CreateStringId("SI_BINDING_NAME_SR_MESSAGE_1", "Load Guild 1 Message")
	ZO_CreateStringId("SI_BINDING_NAME_SR_MESSAGE_2", "Load Guild 2 Message")
	ZO_CreateStringId("SI_BINDING_NAME_SR_MESSAGE_3", "Load Guild 3 Message")
	ZO_CreateStringId("SI_BINDING_NAME_SR_MESSAGE_4", "Load Guild 4 Message")
	ZO_CreateStringId("SI_BINDING_NAME_SR_MESSAGE_5", "Load Guild 5 Message")

  -- Hooks
  ZO_PreHook("ZO_Alert", function(category, soundId, message, ...)
		if SR.isJumping and category == UI_ALERT_CATEGORY_ERROR then
			SR.OnJumpAlertError(message)
		end
	end)
	
	SR.initialized = true
end


--[[------------------------------------------------------------------------------------------------
function SR.OnPlayerActivated(eventCode, initial)
Inputs:				eventCode				- Internal ZOS event code, not used here.
              initial					- Indicates if this is the first activation from log-in. From 
                              experience this is actually opposite what it means.
Outputs:			None
Description:	Fired when the player character is available after loading screens such as changing 
              zones, reloadui and logging in. If the system is in auto mode (autoStarted) and the 
              new zone after activation matches the destination then load the recruitment message 
              into the chat box. If the game is not focused then wait until focus.
------------------------------------------------------------------------------------------------]]--
function SR.OnPlayerActivated(eventCode, initial)
  SR.combatInterrupted = false
  SR.isJumping = false
  SR.currentJumpTarget = nil
  SR.failedTargets = {}
  SR.jumpAttemptId = SR.jumpAttemptId + 1
  SR.Chat:Debug("OnPlayerActivated event fired.")
  local id
  if SR.SV.autoFill and initial and SR.autoStarted then -- The input "initial" is actually "not initial"
    if SR.SV.autoFillGuildSelection then
      id = SR.SV.autoFillGuildSelection
      SR.Chat:Debug("autofillGuildSelection = " .. GetGuildName(id))
    else
      SR.Chat:Msg("No Guild selected to recruit for. Please select a guild in the add-on settings.")
      return
    end
    if DoesGameHaveFocus() then
      SR.Chat:Debug("Game has focus.")
      if SR.Zones.DoesPlayerLocationMatch(SR.destination) then
        SR.AutoTravelProgress()
        SR.Chat:Debug("Player location matched destination.")
        local msg = SR.SV.Guilds[id] and SR.SV.Guilds[id].recruitMsg
        if msg and msg ~= "" then
          StartChatInput(msg, CHAT_CHANNEL_ZONE)
        else
          SR.Chat:Msg("No recruitment message set for " .. GetGuildName(id) .. ". Please enter one in the add-on settings.")
        end
      elseif SR.SV.autoRetry then
        SR.Chat:Debug("Player location doesn't match destination. Trying again.")
        SR.Chat:Msg("Zone mismatch, trying again...")
        SR.zoneIndex = SR.zoneIndex - 1
        SR.Travel()
      else
        SR.Chat:Msg("Current zone doesn't match selection. Auto recruit stopping.")
        SR.ResetAutoTravelProgress()
      end
    else
      SR.Chat:Debug("Game does not have focus.")
      SR.waitingForFocus = true
    end
  end
end


--[[------------------------------------------------------------------------------------------------
function SR.OnChatMessageChannel(eventCode, channelType, fromName, text, isCustomerService, fromDisplayName)
Inputs:				eventCode				- Internal ZOS event code, not used here.
              channelType			- Party/Zone/Say/etc.
              fromName				- Character name of person that sent the message.
              text						- Text content of the message sent.
              isCustomerService	- True if the message was sent by a member of customer service.
              fromDisplayName	- The @account name of the person that sent the message.
Outputs:			None
Description:	Fired when a chat message is recieved by the game client. Will initiate traveling to 
              the next zone in the list if the chat message text matches the selected guild 
              recruitment message (autoFillGuildSelection), is from the user, autoNext is true and
              autoStarted is true. If the current zone doesn't match the intended destination then 
              exit automode.
------------------------------------------------------------------------------------------------]]--
function SR.OnChatMessageChannel(eventCode, channelType, fromName, text, isCustomerService, fromDisplayName)
  if not SR.autoStarted or not SR.SV.autoNext then return end
  local id = SR.SV.autoFillGuildSelection
  if not id or not SR.SV.Guilds[id] or not SR.SV.Guilds[id].recruitMsg then return end

  if fromDisplayName == GetDisplayName() then
    local expectedMsg = zo_strtrim(SR.SV.Guilds[id].recruitMsg)
    local sentMsg = zo_strtrim(text):gsub("\\+$", "")

    if expectedMsg ~= "" and sentMsg == expectedMsg then
      SR.Chat:Debug("OnChatMessageChannel event fired with matching display name, text and autoNext enabled.")
      if SR.Zones.DoesPlayerLocationMatch(SR.destination) then
        zo_callLater(function() SR.Travel() end, 100) -- 100ms delay ensures the chat message appears before traveling.
      else
        SR.Chat:Msg("Current zone doesn't match selection. Auto recruit stopping.")
        SR.ResetAutoTravelProgress()
      end
    end
  end
end


--[[------------------------------------------------------------------------------------------------
function SR.OnGameFocusChanged(eventCode, hasFocus)
Inputs:				eventCode				- Internal ZOS event code, not used here.
              hasFocus				- True if the game currently has window focus.
Outputs:			None
Description:	Fired when the window focus of the game changes. This is used in the case of the user
              tabbing out of the game while loading between zones. Once the game has focus and 
              automations have started then the selected recruitment message is loaded into the chat
              input box.
------------------------------------------------------------------------------------------------]]--
function SR.OnGameFocusChanged(eventCode, hasFocus)
  SR.Chat:Debug("OnGameFocusChanged event fired.")
  local id
  if SR.SV.autoFillGuildSelection  then
    id = SR.SV.autoFillGuildSelection
  elseif SR.waitingForFocus and SR.autoStarted then
    SR.Chat:Msg("No Guild selected to recruit for. Please select a guild in the add-on settings.")
    return
  end
  if SR.waitingForFocus and hasFocus then
    if SR.Zones.DoesPlayerLocationMatch(SR.destination) then
      SR.Chat:Debug("Player location matched destination.")
      SR.AutoTravelProgress()
      local msg = SR.SV.Guilds[id] and SR.SV.Guilds[id].recruitMsg
      if msg and msg ~= "" then
        zo_callLater(function() StartChatInput(msg, CHAT_CHANNEL_ZONE) SR.waitingForFocus = false end, 100)
      else
        SR.waitingForFocus = false
        SR.Chat:Msg("No recruitment message set for " .. GetGuildName(id) .. ". Please enter one in the add-on settings.")
      end
    elseif SR.SV.autoRetry then
      SR.Chat:Debug("Player location doesn't match destination. Trying again.")
      SR.Chat:Msg("Zone mismatch, trying again...")
      SR.zoneIndex = SR.zoneIndex - 1
      SR.Travel()
    else
      SR.Chat:Msg("Current zone doesn't match selection. Auto recruit stopping.")
      SR.ResetAutoTravelProgress()
    end
  end
end


--[[------------------------------------------------------------------------------------------------
function SR.OnGuildJoined(eventCode, guildServerId, characterName, guildIndex)
Inputs:				eventCode				- Internal ZOS event code, not used here.
              guildServerId		- The server unique guild ID of the guild that was joined.
              characterName		- The character name of the user that joined the guild (Player)
              guildIndex			- The client index the joined guild was assigned.
Outputs:			None
Description:	Fired when the player joins a guild. Updates the internal guild information and 
              related settings controls in the menu.
** Ditto for the OnGuildLeft function **
------------------------------------------------------------------------------------------------]]--
function SR.OnGuildJoined(eventCode, guildServerId, characterName, guildIndex)
  SR.Chat:Debug("OnGuildJoined event fired.")
  SR.Guilds.Update()
  SR.Settings.Update()
end

function SR.OnGuildLeft(eventCode, guildServerId, characterName, guildIndex)
  SR.Chat:Debug("OnGuildLeft event fired.")
  SR.Guilds.Update()
  SR.Settings.Update()
end


function SR.OnSocialError(eventCode, socialResult)
	if not SR.isJumping or not SR.currentJumpTarget then return end
	SR.HandleFailedJump("EVENT_SOCIAL_ERROR: " .. tostring(socialResult))
end


function SR.OnCombatStateChanged(eventCode, inCombat)
	if inCombat then
		if SR.isJumping then
			SR.Chat:Debug("Entered combat during jump. Cancelling watchdog.")
			SR.isJumping = false
			SR.currentJumpTarget = nil
			SR.jumpAttemptId = SR.jumpAttemptId + 1
			SR.zoneIndex = math.max(1, SR.zoneIndex - 1)

			if SR.SV.autoNext and SR.SV.autoResumeAfterCombat and SR.autoStarted then
				SR.combatInterrupted = true
				SR.Chat:Msg("Travel interrupted by combat. Will resume automatically once combat ends.")
			else
				SR.Chat:Msg("Travel interrupted by combat.")
			end
		end
  else
    if SR.combatInterrupted then
      SR.combatInterrupted = false
      if SR.SV.autoNext and SR.SV.autoResumeAfterCombat and SR.autoStarted then
        SR.Chat:Debug("Combat ended. Resuming travel.")
        if SR.destination then
          SR.Chat:Msg("Combat ended. Resuming travel to " .. FormatZone(SR.destination) .. "...")
        else
          SR.Chat:Msg("Combat ended. Starting auto travel...")
        end
        zo_callLater(function()
          if not IsUnitInCombat("player") then
            SR.Travel(true)
          end
        end, 500)
      end
    end
  end
end


function SR.HandleFailedJump(reason)
	if not SR.isJumping then return end

	SR.Chat:Debug("Jump failed (" .. tostring(reason) .. "). Blacklisting target: " .. tostring(SR.currentJumpTarget))

	-- Invalidate any pending watchdog timer and clear active jump state
	SR.isJumping = false
	SR.jumpAttemptId = SR.jumpAttemptId + 1

	if SR.currentJumpTarget then
		SR.failedTargets[SR.currentJumpTarget] = true
		SR.currentJumpTarget = nil
	end

	SR.Chat:Msg("Travel target unavailable. Looking for another target in " .. FormatZone(SR.destination) .. "...")

	-- Step back one index so SR.Travel() retries the same zone
	SR.zoneIndex = math.max(1, SR.zoneIndex - 1)

	-- Brief delay lets the client finish cancelling the recall animation before initiating a new jump
	zo_callLater(function()
		SR.Travel(true)
	end, 500)
end


function SR.StartJumpWatchdog()
	SR.jumpAttemptId = SR.jumpAttemptId + 1
	local currentAttempt = SR.jumpAttemptId

	zo_callLater(function()
		if SR.isJumping and SR.jumpAttemptId == currentAttempt then
			SR.HandleFailedJump("10s Watchdog Timeout")
		end
	end, 10000)
end


--[[------------------------------------------------------------------------------------------------
function SR.AbleToFastTravel()
Inputs:				None
Outputs:			canTravel				- True if the player can fast travel right now.
Description:	Checks if the player is in a PvP (AvA) zone or in combat and returns true if the 
							player is able to fast travel at this moment.
------------------------------------------------------------------------------------------------]]--
function SR.AbleToFastTravel()
	local canTravel = false
	if not (IsInAvAZone() or IsUnitInCombat("player")) then
		canTravel = true
	end
	return canTravel
end


--[[------------------------------------------------------------------------------------------------
function SR.AutoTravelProgress()
Inputs:				None
Outputs:			None
Description:	Sends info to chat about the auto travel progress in the form of:
							"Auto travel progress: Completed/Total (%done)"
							Everytime the function is called it will update the numbers automatically.
------------------------------------------------------------------------------------------------]]--
function SR.AutoTravelProgress(silent)
	SR.completed = SR.completed + 1
	if SR.total == 0 then
		for i, v in ipairs(SR.Zones.Data) do
			if SR.SV.Profiles[SR.SV.selectedProfile].Zones[v.zoneID] then
				SR.total = SR.total + 1
			end
		end
	end
	if not silent then
		local c = SR.completed
		local t = SR.total
		local d = math.floor((c / t) * 100)
		SR.Chat:Msg(zo_strformat("Auto travel progress: <<1>>/<<2>> (<<3>>%)", c, t, d))
	end
end


--[[------------------------------------------------------------------------------------------------
function SR.ResetAutoTravelProgress()
Inputs:				None
Outputs:			None
Description:	Resets the internal parameters for automatic traveling to recruitment zones.
------------------------------------------------------------------------------------------------]]--
function SR.ResetAutoTravelProgress()
	SR.autoStarted = false
	SR.waitingForFocus = false
	SR.zoneIndex = 1
	SR.completed = 0
	SR.total = 0
	SR.isJumping = false
	SR.currentJumpTarget = nil
	SR.failedTargets = {}
	SR.jumpAttemptId = SR.jumpAttemptId + 1
	SR.combatInterrupted = false
	SR.Chat:Msg("Auto travel progress has been reset to the beginning.")
end


--[[------------------------------------------------------------------------------------------------
function SR.Travel(isRetry)
Inputs:				None
Outputs:			None
Description:	Checks for houses, friends, guild mates and wayshrines using other methods available 
							to travel to the desired zone for recruiting.
------------------------------------------------------------------------------------------------]]--
function SR.Travel(isRetry)
  SR.combatInterrupted = false
  SR.Chat:Debug("Travel function start.")

  -- Guard against starting while in combat
  if IsUnitInCombat("player") then
    if SR.SV.autoNext and SR.SV.autoResumeAfterCombat then
      SR.autoStarted = true
      SR.combatInterrupted = true
      SR.Chat:Msg("Cannot travel while in combat. Will resume automatically once combat ends.")
    else
      SR.Chat:Msg("Cannot travel while in combat.")
    end
    return
  end

  -- Guard against starting while in a PvP (AvA) zone
  if IsInAvAZone() then
    SR.Chat:Msg("Cannot fast travel while in a PvP zone.")
    return
  end

  local target
  SR.isJumping = false
  SR.currentJumpTarget = nil
  if not isRetry then
    SR.failedTargets = {}
  end

	SR.Zones.Update()
	SR.Houses.Update()
	if SR.SV.autoNext then
		if not SR.SV.autoFillGuildSelection then
			SR.Chat:Msg("No guild selected for Auto Travel to Next Zone. Please select a guild in the add-on settings.")
		elseif not SR.autoStarted then
			SR.Chat:Msg("Auto recruiting started. Don't forget to press Enter to send the recruit messages! (Please don't use custom recall animations during auto recruiting.)")
		end
		SR.autoStarted = true
	end

	if SR.SV.autoFill then SR.autoStarted = true end
	SR.Chat:Debug("Finding next zone to travel to.")
	for i = SR.zoneIndex, #SR.Zones.Data do
		local v = SR.Zones.Data[i]
		if SR.SV.Profiles[SR.SV.selectedProfile].Zones[v.zoneID] then 
			SR.destination = SR.Zones.Data[i].zoneID
      -- Check if player is already in the target zone
			if SR.Zones.DoesPlayerLocationMatch(SR.destination) then
				SR.Chat:Msg("Already in " .. FormatZone(SR.destination) .. ".")
				SR.zoneIndex = i + 1
				SR.AutoTravelProgress()
				if SR.SV.autoFill then
					local id = SR.SV.autoFillGuildSelection
					if id and SR.SV.Guilds[id] and SR.SV.Guilds[id].recruitMsg and SR.SV.Guilds[id].recruitMsg ~= "" then
						StartChatInput(SR.SV.Guilds[id].recruitMsg, CHAT_CHANNEL_ZONE)
					else
						SR.Chat:Msg("No Guild selected to recruit for. Please select a guild in the add-on settings.")
					end
				end
				return
			end
			-- Check for house in target zone.
			target = SR.Houses.GetHouseIDFromZoneID(SR.destination)
			if target and CanJumpToHouseFromCurrentLocation() and SR.AbleToFastTravel() then
        SR.Chat:Msg("Fast traveling to " .. FormatHouse(target) .. " in " .. FormatZone(SR.destination) .. ".")
				SR.isJumping = true
  			SR.jumpAttemptId = SR.jumpAttemptId + 1
  			RequestJumpToHouse(target, true)
  			SR.zoneIndex = i + 1
  			return

			else
				-- Check for friend in target zone.
				target = SR.Friends.GetFriendInZone(SR.destination, SR.failedTargets)
				if target and CanJumpToPlayerInZone(SR.destination) and SR.AbleToFastTravel() then
					SR.Chat:Msg("Fast traveling to " .. FormatPlayer(target) .. " in " .. FormatZone(SR.destination) .. ".")
					SR.isJumping = true
  				SR.currentJumpTarget = target
  				JumpToFriend(target)
  				SR.StartJumpWatchdog()
  				SR.zoneIndex = i + 1
  				return
				else
					-- Check for guild member in target zone.
					target = SR.Guilds.GetGuildMemberInZone(SR.destination, SR.failedTargets)
					if target and CanJumpToPlayerInZone(SR.destination) and SR.AbleToFastTravel() then
						SR.Chat:Msg("Fast traveling to " .. FormatPlayer(target) .. " in " .. FormatZone(SR.destination) .. ".")
						SR.isJumping = true
  					SR.currentJumpTarget = target
  					JumpToGuildMember(target)
  					SR.StartJumpWatchdog()
  					SR.zoneIndex = i + 1
  					return
					else
						-- Check for wayshrine in target zone.
						target = SR.Zones.GetWayshrineInZone(SR.destination)
						if target and SR.SV.payWayshrineFee and SR.AbleToFastTravel() then
							SR.Chat:Msg("Fast traveling to " .. FormatZone(SR.destination) .. ". (" .. FormatWayshrine() .. ": " .. zo_strformat(SI_NUMBER_FORMAT, ZO_Currency_FormatKeyboard(CURT_MONEY, GetRecallCost(), ZO_CURRENCY_FORMAT_AMOUNT_ICON)) .. "|cFFFFFF)|r")
							SR.isJumping = true
  						SR.jumpAttemptId = SR.jumpAttemptId + 1
  						FastTravelToNode(target)
  						SR.zoneIndex = i + 1
  						return
						elseif not SR.SV.payWayshrineFee then
              SR.Chat:Msg("Fast traveling to wayshrines is disabled. Turn on \"Pay Wayshrine Fee\" in settings. Unable to travel to " .. FormatZone(SR.destination) .. ", skipping.")
              SR.AutoTravelProgress(true)
            else
              -- No targets found.
              SR.Chat:Msg("No suitable travel location found. Please ensure you have unlocked at least one wayshrine in " .. FormatZone(SR.destination) .. ", skipping.")
              SR.AutoTravelProgress(true)
            end
					end
				end
			end
		end
	end
	-- reset data
	SR.autoStarted = false
	SR.waitingForFocus = false
	SR.zoneIndex = 1
	SR.completed = 0
	SR.total = 0
	SR.failedTargets = {}
	SR.Chat:Msg("End of travel list reached. Press the hotkey or run the /srnext command again to start over.")
end


--[[------------------------------------------------------------------------------------------------
function SR.LoadMessage(index)
Inputs:			  index           - Index of guild recruitment message to load.
Outputs:			None
Description:	Loads the indexed recruitment message into the chat input box. The user still has to
							press enter.
------------------------------------------------------------------------------------------------]]--
function SR.LoadMessage(index)
	if not index then return end
	local id = GetGuildId(index)
	if id == 0 then
		SR.Chat:Msg("No guild in slot " .. tostring(index) .. ".")
		return
	end
	local msg = SR.SV.Guilds[id] and SR.SV.Guilds[id].recruitMsg
	if not msg or msg == "" then
		SR.Chat:Msg("No recruitment message set for " .. GetGuildName(id) .. ".")
		return
	end
	StartChatInput(msg, CHAT_CHANNEL_ZONE)
	SR.Chat:Debug("Recruitment message loaded into chat box.")
end


--[[------------------------------------------------------------------------------------------------
function SR.CommandParse(args)
Inputs:			  args            - arguments from the slash command input.
Outputs:			None
Description:	Parses the command arguments into a table to execute certain functions.
------------------------------------------------------------------------------------------------]]--
function SR.CommandParse(args)
	local Options = {}
	local searchResult = {string.match(args, "^(%S*)%s*(.-)$")}
	for i,v in pairs(searchResult) do
		if (v ~= nil and v~= "") then
			Options[i] = string.lower(v)
		end
	end
	if #Options == 0 then
		SR.Chat:Msg("No message number entered.")
	else
		SR.LoadMessage(tonumber(Options[1]))
	end
end


function SR.OnJumpAlertError(message)
	if not SR.isJumping then return end

	SR.Chat:Debug("ZO_Alert error during jump: " .. tostring(message))

	if SR.currentJumpTarget then
		-- A specific friend/guildie jump was rejected; blacklist them and try another target in this zone
		SR.HandleFailedJump("ZO_Alert: " .. tostring(message))
	else
		-- House/wayshrine jump (or locked zone like Night Market) rejected immediately; skip zone
		SR.isJumping = false
		SR.jumpAttemptId = SR.jumpAttemptId + 1
		SR.Chat:Msg("Unable to travel to " .. FormatZone(SR.destination) .. " right now (" .. tostring(message) .. "), skipping.")
		SR.AutoTravelProgress(true)
		zo_callLater(function()
			SR.Travel()
		end, 200)
	end
end


function SR.Test(arg)
	arg = arg and arg:lower() or ""

	if arg == "social" then
		-- 1. Starts a real port, then attempts a second invalid jump after 2s to force EVENT_SOCIAL_ERROR
		SR.Travel()
		zo_callLater(function()
			SR.Chat:Msg("[TEST] Triggering invalid JumpToFriend...")
			JumpToFriend("@SR_FakeOfflineTarget_99999")
		end, 2000)

	elseif arg == "timeout" then
		-- 2. Starts a real port — tap W or jump during the cast to break it, then wait 10s for the watchdog
		SR.Chat:Msg("[TEST] Port started — tap W/Jump to break cast, then wait 10s for watchdog...")
		SR.Travel()

	elseif arg == "mismatch" then
		-- 3. Does NOT port first; simulates already standing in the wrong zone after a load screen
		SR.Chat:Msg("[TEST] Simulating zone mismatch...")
		SR.autoStarted = true
		SR.zoneIndex = 2
		SR.destination = 999999
		SR.OnPlayerActivated(EVENT_PLAYER_ACTIVATED, true)

	elseif arg == "combat" then
		-- 4. Starts a real port — tap W/Jump to break cast, combat triggers at 3s and ends at 7s
		SR.Chat:Msg("[TEST] Port started — tap W/Jump to break cast before 3s...")
		SR.Travel()
		zo_callLater(function()
			SR.Chat:Msg("[TEST] Simulating entering combat...")
			SR.OnCombatStateChanged(EVENT_PLAYER_COMBAT_STATE, true)
		end, 3000)

		zo_callLater(function()
			SR.Chat:Msg("[TEST] Simulating leaving combat...")
			SR.OnCombatStateChanged(EVENT_PLAYER_COMBAT_STATE, false)
		end, 7000)

	else
		SR.Chat:Msg("Usage: /srtest social | timeout | mismatch | combat")
	end
end


--[[------------------------------------------------------------------------------------------------
Main add-on event registration.
------------------------------------------------------------------------------------------------]]--
EM:RegisterForEvent(SR.addonName, EVENT_ADD_ON_LOADED, function(eventCode, addonName)
	if addonName ~= SR.addonName then return end
	EM:UnregisterForEvent(SR.addonName, EVENT_ADD_ON_LOADED)
	SR.Initialize()
end)