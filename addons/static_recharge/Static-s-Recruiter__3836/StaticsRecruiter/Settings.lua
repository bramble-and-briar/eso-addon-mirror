--[[------------------------------------------------------------------------------------------------
Title:          House Data Manager
Author:         Static_Recharge
Description:    Creates and controls the settings menu and related saved variables.
------------------------------------------------------------------------------------------------]]--


--[[------------------------------------------------------------------------------------------------
Libraries and Aliases
------------------------------------------------------------------------------------------------]]--
local LAM2 = LibAddonMenu2
local CM = CALLBACK_MANAGER
local WM = WINDOW_MANAGER
local SR = StaticsRecruiter
local EM = EVENT_MANAGER


--[[------------------------------------------------------------------------------------------------
Settings Class Initialization
Settings    - Object containing all functions, tables, variables,and constants.
------------------------------------------------------------------------------------------------]]--
local Settings = {}


--[[------------------------------------------------------------------------------------------------
Settings.Initialize()
Inputs:				None  
Outputs:			None
Description:	Initializes all of the variables and tables.
------------------------------------------------------------------------------------------------]]--
function Settings.Initialize()
  Settings.eventSpace = "SRSettings"

  Settings.LoadProfile(SR.SV.selectedProfile)
	Settings.CreateSettingsPanel()

	-- Event Registrations
	EM:RegisterForEvent(Settings.eventSpace, EVENT_PLAYER_ACTIVATED, Settings.Changed)

	Settings.initialized = true
end


--[[------------------------------------------------------------------------------------------------
Settings.CreateSettingsPanel()
Inputs:				None  
Outputs:			None
Description:	Creates and registers the settings panel with LibAddonMenu.
------------------------------------------------------------------------------------------------]]--
function Settings.CreateSettingsPanel()
	local panelData = {
		type = "panel",
		name = "Static's Recruiter",
		displayName = "|c66CCFFStatic's Recruiter|r",
		author = SR.author,
		website = "https://www.esoui.com/downloads/info3836-StaticsRecruiter.html",
		feedback = "https://www.esoui.com/portal.php?&uid=6533",
		slashCommand = "/srmenu",
		registerForRefresh = true,
		registerForDefaults = true,
		version = SR.addonVersion,
	}

  local optionsData = {}
	local i = 1

	optionsData[i] = {
		type = "header",
		name = "Guild Settings",
	}

	-- Auto fill guild information. Enters empty guilds as placeholders for people with fewer than MAX_GUILDS.
	i = i + 1
		for k = 1, MAX_GUILDS do
		if SR.Guilds.Data[k] then
			local v = SR.Guilds.Data[k]
			local crest = SR.Guilds.GetGuildCrestMarkup(v.guildID)
			optionsData[i] = {
				type = "submenu",
				name = crest .. v.name .. " [" .. k .. "]",
				reference = "StaticsRecruiter_GuildRecruitmentSubmenu_" .. k,
				disabled = false,
				controls = {
					[1] = {
						type = "editbox",
						name = "Recruitment Message",
						getFunc = function() return SR.SV.Guilds[v.guildID].recruitMsg end,
						setFunc = function(text) SR.SV.Guilds[v.guildID].recruitMsg = text end,
						isMultiline = true,
						isExtraWide = true,
						maxChars = SR.msgMaxChars,
						textType = TEXT_TYPE_ALL,
						width = "full",
						reference = "StaticsRecruiter_GuildRecruitmentMessageEditBox_" .. k,
						disabled = false,
						default = "",
					}
				}
			}
		else
			optionsData[i] = {
				type = "submenu",
				name = "Empty Guild Slot [" .. k .. "]",
				reference = "StaticsRecruiter_GuildRecruitmentSubmenu_" .. k,
				disabled = true,
				controls = {
					[1] = {
						type = "editbox",
						name = "Recruitment Message",
						getFunc = function() return nil end,
						setFunc = function(text) end,
						isMultiline = true,
						isExtraWide = true,
						maxChars = SR.msgMaxChars,
						textType = TEXT_TYPE_ALL,
						width = "full",
						reference = "StaticsRecruiter_GuildRecruitmentMessageEditBox_" .. k,
						disabled = true,
						default = "",
					}
				}
			}
		end
		i = i + 1
	end

	optionsData[i] = {
		type = "header",
		name = "Auto Travel Settings",
	}

	i = i + 1
	optionsData[i] = {
		type = "checkbox",
    name = "Pay Wayshrine Fee",
    getFunc = function() return SR.SV.payWayshrineFee end,
    setFunc = function(value) SR.SV.payWayshrineFee = value end,
    tooltip = "If there are no friends or guild members online at the location you want to travel to the addon will fast travel you to the wayshrine there for the standard travel fee.",
    width = "full",
		default = SR.Defaults.payWayshrineFee,
	}

	i = i + 1
	optionsData[i] = {
		type = "checkbox",
    name = "Auto Fill Chat After Traveling",
    getFunc = function() return SR.SV.autoFill end,
    setFunc = function(value) SR.SV.autoFill = value end,
    tooltip = "Automatically fill the chatbox with guild recruit messages after traveling to the destination. You will still have to press Enter to actually post the recruitment message.",
    width = "full",
		default = SR.Defaults.autoFill,
	}

	i = i + 1
	optionsData[i] = {
		type = "dropdown",
    name = "Auto Fill Recruit Message",
		choices = SR.Guilds.GetGuildNamesList(),
    choicesValues = SR.Guilds.GetGuildIDList(),
    getFunc = function() return SR.SV.autoFillGuildSelection end,
    setFunc = function(value) SR.SV.autoFillGuildSelection = value end,
    tooltip = "Automatically fill the chatbox with guild recruit messages after traveling to the destination. You will still have to press Enter to actually post the recruitment message.",
    width = "full",
		disabled = function() return not SR.SV.autoFill end,
		reference = "StaticsRecruiter_GuildRecruitmentDropdownSelectionBox",
		default = nil,
	}

	i = i + 1
	optionsData[i] = {
		type = "checkbox",
    name = "Auto Travel to Next Zone After Posting",
    getFunc = function() return SR.SV.autoNext end,
    setFunc = function(value) SR.SV.autoNext = value end,
    tooltip = "If there are no friends or guild members online at the location you want to travel to the addon will fast travel you to the wayshrine there for the standard travel fee. Ensure you have the Wanderer champion point passive unlocked if applicable.",
    width = "full",
		default = SR.Defaults.autoNext,
	}

  i = i + 1
	optionsData[i] = {
		type = "checkbox",
    name = "Auto Resume After Combat",
    getFunc = function() return SR.SV.autoResumeAfterCombat end,
    setFunc = function(value) SR.SV.autoResumeAfterCombat = value end,
    tooltip = "If a jump is interrupted by combat while Auto Travel to Next Zone is enabled, automatically resume traveling once combat ends.",
    width = "full",
		disabled = function() return not SR.SV.autoNext end,
		default = SR.Defaults.autoResumeAfterCombat,
	}

	i = i + 1
	optionsData[i] = {
		type = "checkbox",
    name = "Auto Retry on Zone Mismatch",
    getFunc = function() return SR.SV.autoRetry end,
    setFunc = function(value) SR.SV.autoRetry = value end,
    tooltip = "If the current zone doesn't match the intended destination the add-on will try again to port to the desired zone.",
    width = "full",
		default = SR.Defaults.autoRetry,
	}

	i = i + 1
	optionsData[i] = {
    type = "button",
    name = "Reset Auto Travel", 
    func = function() SR.ResetAutoTravelProgress() end,
    tooltip = "Reset auto travel progress to start from the beginning.",
    width = "full",
	}

	i = i + 1
	optionsData[i] = {
		type = "header",
		name = "Profile Management",
	}

	i = i + 1
	optionsData[i] = {
		type = "description",
    text = "The zone information from below is automatically saved to the selected profile. Profile management is disabled during auto recruiting.",
    width = "full",
	}

  i = i + 1
	optionsData[i] = {
		type = "dropdown",
    name = "Selected Profile",
		choices = Settings.GetProfileNamesList(),
    choicesValues = Settings.GetProfilesList(),
    getFunc = function() return SR.SV.selectedProfile end,
    setFunc = function(value) Settings.LoadProfile(value) SR.SV.selectedProfile = value end,
    width = "half",
		disabled = function() return SR.autoStarted end,
		reference = "StaticsRecruiter_SelectedProfileDropdownSelectionBox",
	}

	i = i + 1
	optionsData[i] = {
    type = "editbox",
    name = "Rename Selected Profile", -- or string id or function returning a string
    getFunc = function() return SR.SV.Profiles[SR.SV.selectedProfile].name end,
    setFunc = function(text) SR.SV.Profiles[SR.SV.selectedProfile].name = text Settings.Update() end,
    isMultiline = false, -- boolean (optional)
    isExtraWide = false, -- boolean (optional)
    maxChars = 100, -- number (optional)
    textType = TEXT_TYPE_ALL, -- number (optional) or function returning a number. Valid TextType numbers: TEXT_TYPE_ALL, TEXT_TYPE_ALPHABETIC, TEXT_TYPE_ALPHABETIC_NO_FULLWIDTH_LATIN, TEXT_TYPE_NUMERIC, TEXT_TYPE_NUMERIC_UNSIGNED_INT, TEXT_TYPE_PASSWORD
    width = "half", -- or "half" (optional)
    reference = "StaticsRecruiter_RenameSelectedProfileEditBox", -- unique global reference to control (optional)
		disabled = function() return SR.autoStarted end,
	}

	i = i + 1
	optionsData[i] = {
    type = "button",
    name = "Create New Profile", 
    func = function() Settings.CreateProfile() end,
    width = "half",
		disabled = function() return SR.autoStarted end,
		tooltip = "Creates a blank zone profile.",
	}

	i = i + 1
	optionsData[i] = {
    type = "button",
    name = "Delete", 
    func = function() Settings.DeleteProfile(SR.SV.selectedProfile) end,
    width = "half",
		tooltip = "Deletes the selected zone profile.",
		disabled = function() return SR.autoStarted end,
	}

	i = i + 1
	optionsData[i] = {
		type = "header",
		name = "Zones",
	}

	i = i + 1
	optionsData[i] = {
		type = "description",
    text = "Select the zones you want to travel to. The addon will check if you have houses/friends/guild mates in that zone before attempting to travel directly to a wayshrine. Zone toggling is disabled during auto recruiting.",
    width = "full",
	}

	i = i + 1
	optionsData[i] = {
    type = "dropdown",
    name = "Toggle All", -- or string id or function returning a string
    choices = {"-", "On", "Off"},
    choicesValues = {0, true, false}, -- if specified, these values will get passed to setFunc instead (optional)
    getFunc = function() return 0 end, -- if multiSelect is true the getFunc must return a table
    setFunc = function(var)
      if var ~= 0 then
        for index, value in pairs(SR.Zones.Data) do
          SR.SV.Profiles[SR.SV.selectedProfile].Zones[value.zoneID] = var
        end
        Settings.Update()
      end
    end,
    tooltip = "Force all of the below options to either on or off. Select '-' to do nothing.", -- or string id or function returning a string (optional)
    width = "full", -- or "half" (optional)
    scrollable = false, -- boolean or number, if set the dropdown will feature a scroll bar if there are a large amount of choices and limit the visible lines to the specified number or 10 if true is used (optional)
    multiSelect = false, -- boolean or function returning a boolean. If set to true you can select multiple entries at the list (optional)
		disabled = function() return SR.autoStarted end, -- or boolean (optional)
	}

	i = i + 1
	for k = 1, #SR.Zones.Data do
		local v = SR.Zones.Data[k]
		optionsData[i] = {
			type = "checkbox",
			name = v.name,
			getFunc = function() return SR.SV.Profiles[SR.SV.selectedProfile].Zones[v.zoneID] end,
			setFunc = function(var) SR.SV.Profiles[SR.SV.selectedProfile].Zones[v.zoneID] = var end,
			width = "half",
			default = SR.Defaults.zoneCheckbox,
			disabled = function() return SR.autoStarted end, -- or boolean (optional)
		}
		i = i + 1
	end

	optionsData[i] = {
		type = "header",
		name = "Misc.",
	}

	i = i + 1
	optionsData[i] = {
		type = "checkbox",
    name = "Chat Messages Enabled",
    getFunc = function() return SR.SV.chatEnabled end,
    setFunc = function(value) SR.SV.chatEnabled = value SR.Chat:SetChatEnabled(value) end,
    tooltip = "Disables ALL chat messages from this add-on.",
    width = "half",
		default = SR.Defaults.chatEnabled,
	}

	i = i + 1
	optionsData[i] = {
		type = "checkbox",
    name = "Debugging Mode",
    getFunc = function() return SR.SV.debugEnabled end,
    setFunc = function(value) SR.SV.debugEnabled = value SR.Chat:SetDebugEnabled(value) end,
    tooltip = "Turns on extra messages for the purposes of debugging. Not intended for normal use.",
    width = "half",
		default = SR.Defaults.debugEnabled,
	}

	local function LAMPanelCreated(panel)
		if panel ~= SR.LAMSettingsPanel then return end
		SR.LAMReady = true
		SR.Controls = {
			GuildSelectionDropdown = WM:GetControlByName("StaticsRecruiter_GuildRecruitmentDropdownSelectionBox"),
			GuildSubMenu = {},
			GuildEditBox = {},
			CreateNewProfileEditBox = WM:GetControlByName("StaticsRecruiter_CreateNewProfileEditBox"),
			SelectedProfileDropdown = WM:GetControlByName("StaticsRecruiter_SelectedProfileDropdownSelectionBox"),
		}
		for i = 1, 5 do
			table.insert(SR.Controls.GuildSubMenu, WM:GetControlByName("StaticsRecruiter_GuildRecruitmentSubmenu_" .. i))
			table.insert(SR.Controls.GuildEditBox, WM:GetControlByName("StaticsRecruiter_GuildRecruitmentMessageEditBox_" .. i))
		end

		SR.Guilds.Update()
		Settings.Update()
	end

	local function LAMPanelOpened(panel)
		if panel ~= SR.LAMSettingsPanel then return end
		SR.Guilds.Update()
		Settings.Update()
	end

	SR.LAMSettingsPanel = LAM2:RegisterAddonPanel(SR.addonName .. "_LAM", panelData)
	CM:RegisterCallback("LAM-PanelControlsCreated", LAMPanelCreated)
	CM:RegisterCallback("LAM-PanelOpened", LAMPanelOpened)
	LAM2:RegisterOptionControls(SR.addonName .. "_LAM", optionsData)
end


--[[------------------------------------------------------------------------------------------------
Settings.Update()
Inputs:				None
Outputs:			None
Description:	Updates the settings panel in LibAddonMenu.
------------------------------------------------------------------------------------------------]]--
function Settings.Update()
	if not SR.LAMReady then return end
	-- Update guild dropdown
	local control = SR.Controls.GuildSelectionDropdown
	control:UpdateChoices(SR.Guilds.GetGuildNamesList(), SR.Guilds.GetGuildIDList())
	control:UpdateValue(false, nil)
	-- Update guild recruitment info
	for i=1, 5 do
		local data = SR.Guilds.Data[i]
		if data then
			local id = data.guildID
			local var = SR.SV.Guilds[id]
			local crest = SR.Guilds.GetGuildCrestMarkup(id)
			control = SR.Controls.GuildSubMenu[i]
			control.data.name = crest .. data.name .. " [" .. i .. "]"
			control:UpdateValue()
			control.data.disabled = false
			control:UpdateDisabled()
			control = SR.Controls.GuildEditBox[i]
			control.data.getFunc = function() return var.recruitMsg end
			control.data.setFunc = function(value) var.recruitMsg = value end
			control:UpdateValue(false, nil)
			control.data.disabled = false
			control:UpdateDisabled()
		else
			control = SR.Controls.GuildSubMenu[i]
			control.data.name = "Empty Guild Slot [" .. i .. "]"
			control:UpdateValue()
			control.data.disabled = true
			control:UpdateDisabled()
			control = SR.Controls.GuildEditBox[i]
			control.data.getFunc = function() return nil end
			control.data.setFunc = function(value) end
			control:UpdateValue(false, nil)
			control.data.disabled = true
			control:UpdateDisabled()
		end
	end
	control = SR.Controls.SelectedProfileDropdown
	control:UpdateChoices(Settings.GetProfileNamesList(), Settings.GetProfilesList())
	control:UpdateValue(false, nil)
end


--[[------------------------------------------------------------------------------------------------
Settings.GetProfileNamesList()
Inputs:				None
Outputs:			Names       	- Table of names in order of index.
Description:	Returns a table of names for the purposes of creating drowpdown menus.
------------------------------------------------------------------------------------------------]]--
function Settings.GetProfileNamesList()
	local Names = {}
	for i,v in ipairs(SR.SV.Profiles) do
		table.insert(Names, v.name)
	end
	return Names
end


--[[------------------------------------------------------------------------------------------------
Settings.GetProfilesList()
Inputs:				None
Outputs:			Profiles       	- Table of profiles in order of index.
Description:	Returns a table of profiles for the purposes of creating drowpdown menus.
------------------------------------------------------------------------------------------------]]--
function Settings.GetProfilesList()
	local Profiles = {}
	for i,v in ipairs(SR.SV.Profiles) do
		table.insert(Profiles, i)
	end
	return Profiles
end


--[[------------------------------------------------------------------------------------------------
Settings.LoadProfile(profile)
Inputs:				profile 				- The profile to load.
Outputs:			None
Description:	Loads the selected profile.
------------------------------------------------------------------------------------------------]]--
function Settings.LoadProfile(profile)
	for i,v in pairs(SR.Zones.Data) do
		SR.Zones[v.zoneID] = SR.SV.Profiles[profile].Zones[v.zoneID]
	end
end


--[[------------------------------------------------------------------------------------------------
Settings.CreateProfile()
Inputs:				None
Outputs:			None
Description:	Creates the new profile and selects it.
------------------------------------------------------------------------------------------------]]--
function Settings.CreateProfile()
  local nextFreeIndex = #SR.SV.Profiles + 1
  local name = zo_strformat("Profile <<1>>", nextFreeIndex)
	local new = {
    name = name,
    Zones = {}
  }
	table.insert(SR.SV.Profiles, new)
	SR.SV.selectedProfile = #SR.SV.Profiles
	Settings.LoadProfile(SR.SV.selectedProfile)
	Settings.Update()
end


--[[------------------------------------------------------------------------------------------------
Settings.DeleteProfile(profile)
Inputs:				name 						- The profile to delete.
Outputs:			None
Description:	Deletes the selected profile. There must always be at least one profile.
------------------------------------------------------------------------------------------------]]--
function Settings.DeleteProfile(profile)
	if #SR.SV.Profiles == 1 then SR.Chat:Msg("Cannot delete last profile. Create another profile first.") return end
	table.remove(SR.SV.Profiles, profile)
	SR.SV.selectedProfile = 1
	Settings.LoadProfile(SR.SV.selectedProfile)
	Settings.Update()
end


--[[------------------------------------------------------------------------------------------------
Settings.Changed()
Inputs: None
Outputs: None
Description: Sends a message that the settings have been reset.
------------------------------------------------------------------------------------------------]]--
function Settings.Changed()
	if not SR.SV.settingsChanged then return end
	SR.SV.settingsChanged = false
	SR.Chat:Msg("Settings have been reset, please ensure they are to your preference.")
end


--[[------------------------------------------------------------------------------------------------
Template Assignment
------------------------------------------------------------------------------------------------]]--
SR.Settings = Settings