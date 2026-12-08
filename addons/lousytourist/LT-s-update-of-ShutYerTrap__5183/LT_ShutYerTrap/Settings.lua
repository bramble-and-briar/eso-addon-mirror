local SYT = SYT
local table_remove = table.remove
local table_insert = table.insert
local zo_strformat = zo_strformat

local entry
local entries

local function SetUnmuteNPCChoices() 
	local i = 1
	local npc, first
	local choices = {}
	local choicesValues = {}
	for npc,_ in pairs(SYT.SV.Muted) do 
		if i == 1 then first = npc end
		table_insert(choices, zo_strformat("<<1>> ", npc)) 
		table_insert(choicesValues, npc)
		i = i + 1
	end
	SYT.UnmuteNPC_DropDown.choices = choices
	SYT.UnmuteNPC_DropDown.choicesValues = choicesValues
	if SYT_LAM_UnmuteNPCDropdown then
		SYT_LAM_UnmuteNPCDropdown:UpdateChoices(choices, choicesValues)
	end
	if not SYT.UnmuteNPC_CurrentChoice or not SYT.SV.Muted[SYT.UnmuteNPC_CurrentChoice] then 
		SYT.UnmuteNPC_CurrentChoice = first 
	end
	return SYT.UnmuteNPC_CurrentChoice
end

local function SetUnmuteDialogueChoices() 
	local i = 1
	local diag, first
	local choices = {}
	local choicesValues = {}
	if SYT.UnmuteNPC_CurrentChoice ~= nil and SYT.SV.Muted[SYT.UnmuteNPC_CurrentChoice] ~= nil then 
		for diag,_ in pairs(SYT.SV.Muted[SYT.UnmuteNPC_CurrentChoice]) do 
			if i == 1 then first = diag end
			table_insert(choices, zo_strformat("<<1>> ", diag)) 
			table_insert(choicesValues, diag)
			i = i + 1
		end
	end
	SYT.UnmuteDialogue_DropDown.choices = choices
	SYT.UnmuteDialogue_DropDown.choicesValues = choicesValues
	if SYT_LAM_UnmuteDialogueDropdown then
		SYT_LAM_UnmuteDialogueDropdown:UpdateChoices(choices, choicesValues)
	end
	if not SYT.UnmuteDialogue_CurrentChoice then 
		SYT.UnmuteDialogue_CurrentChoice = first 
	end
	if first == nil and SYT.UnmuteNPC_CurrentChoice ~= nil then 
		SYT.SV.Muted[SYT.UnmuteNPC_CurrentChoice] = nil 
	end
	return SYT.UnmuteDialogue_CurrentChoice
end

function SYT.CreateSettings()
	local LAM = LibAddonMenu2

	local panelName = "LT_ShutYerTrap"

	local panelData = {
		type = "panel",
		name = panelName,
		displayName = "LT Shut Yer Trap",
		author = "remosito, updated by Baertram and Lousy Tourist",
		registerForRefresh = true,
		registerForDefaults = false,
	}
	local panel = LAM:RegisterAddonPanel(panelName, panelData)
	entries = { 
		{ type = "header", name = SYT.S_SETTINGS_HEADER, },
		{ type = "description", text = SYT.S_SETTINGS_DESC, },
		{ type = "divider", },
		{
			type = "slider",
			name = SYT.S_SETTINGS_LEVEL_NAME,
			tooltip = SYT.S_SETTINGS_LEVEL_TOOLTIP,
			getFunc = function() return SYT.SV.backupLevel end,
			setFunc = function(value) SYT.SV.backupLevel = value end,
			min = 0,
			max = 100,
			step = 1,
			decimals = 0,
			width = "full"
		},
		{ type = "divider", },
				{
			type = "slider",
			name = SYT.S_SETTINGS_LEVEL_NAME,
			tooltip = SYT.S_SETTINGS_LEVEL_TOOLTIP,
			getFunc = function() return SYT.SV.backupLevel end,
			setFunc = function(value) SYT.SV.backupLevel = value end,
			min = 0,
			max = 100,
			step = 1,
			decimals = 0,
			width = "full"
		},
		{
			type = "slider",
			name = "Extra Mute Buffer (Seconds)",
			tooltip = "Adds extra seconds to the mute duration so slow NPC dialogue doesn't cut back in early.",
			getFunc = function() return SYT.SV.extraMuteSeconds or 2 end,
			setFunc = function(value) SYT.SV.extraMuteSeconds = value end,
			min = 0,
			max = 15,
			step = 0.5,
			decimals = 1,
			width = "full"
		},
		{ type = "divider", },

	}
	
	SYT.DropDown = { 
		type = "dropdown",  
		name = SYT.S_SETTINGS_DROPDOWN_NAME,  
		tooltip = SYT.S_SETTINGS_DROPDOWN_TOOLTIP,  
		choices = {},  
		choicesValues = {}, 
		getFunc = function() 
			if not SYT.CurrentChoice then SYT.CurrentChoice = 1 end
			if SYT_LAM_Dropdown then
				SYT_LAM_Dropdown:UpdateChoices(SYT.DropDown.choices, SYT.DropDown.choicesValues)
			end
			return SYT.CurrentChoice
		end,  
		setFunc = function(var) 
			SYT.CurrentChoice = var 
		end, 
		reference = "SYT_LAM_Dropdown",
	}	
	table_insert(entries, SYT.DropDown)

	entry = { 
		type = "button", 
		name = SYT.S_SETTINGS_MUTENPC_NAME, 
		tooltip = SYT.S_SETTINGS_MUTENPC_TOOLTIP, 
		func = function()
			if not SYT.SV.Muted[SYT.Chatter[SYT.CurrentChoice][1]] then
				SYT.SV.Muted[SYT.Chatter[SYT.CurrentChoice][1]] = {}
			end
			SYT.SV.Muted[SYT.Chatter[SYT.CurrentChoice][1]]["#@ALL@#"] = true
			table_remove(SYT.Chatter, SYT.CurrentChoice) 
			table_remove(SYT.DropDown.choices, SYT.CurrentChoice) 
			table_remove(SYT.DropDown.choicesValues, SYT.CurrentChoice) 
			SYT.CurrentChoice = 1
		end,  
		disabled = function() return #SYT.Chatter == 0 end,
		width = "half", 
	}
	table_insert(entries, entry)

	entry = { 
		type = "button", 
		name = SYT.S_SETTINGS_MUTEDIALOGUE_NAME, 
		tooltip = SYT.S_SETTINGS_MUTEDIALOGUE_TOOLTIP, 
		func = function() 
			if not SYT.SV.Muted[SYT.Chatter[SYT.CurrentChoice][1]] then 
				SYT.SV.Muted[SYT.Chatter[SYT.CurrentChoice][1]] = {}
			end
			SYT.SV.Muted[SYT.Chatter[SYT.CurrentChoice][1]][SYT.Chatter[SYT.CurrentChoice][2]] = true 
			table_remove(SYT.Chatter, SYT.CurrentChoice) 
			table_remove(SYT.DropDown.choices, SYT.CurrentChoice) 
			table_remove(SYT.DropDown.choicesValues, SYT.CurrentChoice) 
			SYT.CurrentChoice = 1
		end,  
		disabled = function() return #SYT.Chatter == 0 end,
		width = "half", 
	}
	table_insert(entries, entry)

	entry = { type = "header", name = SYT.S_SETTINGS_SAVEDVARS_HEADER, }
	table_insert(entries, entry)
	entry = { type = "description", text = SYT.S_SETTINGS_SAVEDVARS_DESCRIPTION, }
	table_insert(entries, entry)

	SYT.UnmuteNPC_DropDown = { 
		type = "dropdown",  
		name = SYT.S_SETTINGS_UNMUTENPC_DROPDOWN_NAME,  
		tooltip = SYT.S_SETTINGS_UNMUTENPC_DROPDOWN_TOOLTIP,  
		choices = {},  
		choicesValues = {}, 
		getFunc = function() return SetUnmuteNPCChoices() end,  
		setFunc = function(var) 
			SYT.UnmuteNPC_CurrentChoice = var 
			SYT.UnmuteDialogue_CurrentChoice = nil 
			SetUnmuteDialogueChoices() 
		end, 
		reference = "SYT_LAM_UnmuteNPCDropdown",
		width = "half", 
	}	
	table_insert(entries, SYT.UnmuteNPC_DropDown)

	SYT.UnmuteDialogue_DropDown = { 
		type = "dropdown",  
		name = SYT.S_SETTINGS_UNMUTEDIALOGUE_DROPDOWN_NAME,  
		tooltip = SYT.S_SETTINGS_UNMUTEDIALOGUE_DROPDOWN_TOOLTIP,  
		choices = {},  
		choicesValues = {}, 
		getFunc = function() return SetUnmuteDialogueChoices() end,  
		setFunc = function(var) SYT.UnmuteDialogue_CurrentChoice = var end, 
		reference = "SYT_LAM_UnmuteDialogueDropdown",
		width = "half", 
	}	
	table_insert(entries, SYT.UnmuteDialogue_DropDown)

	entry = { 
		type = "button", 
		name = SYT.S_SETTINGS_UNMUTENPC_NAME, 
		tooltip = SYT.S_SETTINGS_UNMUTENPC_TOOLTIP, 
		func = function() 
			SYT.SV.Muted[SYT.UnmuteNPC_CurrentChoice] = nil 
			SYT.UnmuteNPC_CurrentChoice = nil 
			SYT.UnmuteDialogue_CurrentChoice = nil 
			SetUnmuteNPCChoices() 
		end,  
		disabled = function() return SYT.UnmuteNPC_CurrentChoice == nil end,
		width = "half", 
	}
	table_insert(entries, entry)
	
	entry = { 
		type = "button", 
		name = SYT.S_SETTINGS_UNMUTEDIALOGUE_NAME, 
		tooltip = SYT.S_SETTINGS_UNMUTEDIALOGUE_TOOLTIP, 
		func = function() 
			SYT.SV.Muted[SYT.UnmuteNPC_CurrentChoice][SYT.UnmuteDialogue_CurrentChoice] = nil 
			SYT.UnmuteDialogue_CurrentChoice = nil 
			SetUnmuteDialogueChoices() 
		end,  
		disabled = function() return SYT.UnmuteDialogue_CurrentChoice == nil end,
		width = "half", 
	}
	table_insert(entries, entry)
	
	LAM:RegisterOptionControls(panelName, entries)
end
