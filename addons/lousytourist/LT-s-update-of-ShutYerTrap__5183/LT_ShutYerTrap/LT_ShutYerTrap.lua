local SYT = SYT
local thisAddonName = SYT.name

local SM = SCENE_MANAGER
local EM = EVENT_MANAGER
local tos = tostring
local string_format = string.format
local math_floor = math.floor
local table_remove = table.remove
local table_insert = table.insert
local NonContiguousCount = NonContiguousCount
local zo_strformat = zo_strformat
local SetSetting = SetSetting
local GetSetting = GetSetting

local chatChannelsEventNamesToMonitor = {
	[EVENT_CHAT_MESSAGE_CHANNEL] = true,
}
local chatChannelsOfNPCMessagesMonitored = {
	[CHAT_CHANNEL_MONSTER_SAY] = true,
	[CHAT_CHANNEL_MONSTER_YELL] = true,
}
local dropdownChoicesEntryPattern = "<<1>> : <<2>>"
local sytEventHandlerNameUnmute = "SYT_UnMute"

local function pDebug(dmsg)
	if SYT.Debug then d("SYT: "..dmsg) end
end

local function UnMute()
	EM:UnregisterForUpdate(sytEventHandlerNameUnmute)
	SetSetting(SETTING_TYPE_AUDIO, AUDIO_SETTING_VO_VOLUME, SYT.Volume)
	if SYT.Debug then pDebug(string_format("End Shut Yer Trap %s", SYT.Volume)) end
end

local function UnMuteLater(text)
	EM:UnregisterForUpdate(sytEventHandlerNameUnmute)
	local timeout = 3000 + ( #text * 0.15 ) * 1000
	if SYT.Debug then pDebug("UnMuteLater - timeout: " .. tos(timeout)) end
	EM:RegisterForUpdate(sytEventHandlerNameUnmute, timeout, UnMute)
end



local function shutIt(who, what)
	if SYT.SV.Muted[who] and ( SYT.SV.Muted[who]["#@ALL@#"] or SYT.SV.Muted[who][what] ) then
		return true
	else
		return false
	end
end

local function OnChatMsg(self, eventName, msgType, fromName, text)
	if not eventName or not chatChannelsEventNamesToMonitor[eventName] then return false end
	local sytDebug = SYT.Debug
	if sytDebug then pDebug(string_format("OCM %d : %s said %s", msgType, fromName, text)) end
	if not SM:IsShowing("gameMenuInGame") then
		if chatChannelsOfNPCMessagesMonitored[msgType] then
			if shutIt(fromName, text) then
				if sytDebug then pDebug("Shut Yer Trap") end
				if tonumber(GetSetting(SETTING_TYPE_AUDIO, AUDIO_SETTING_VO_VOLUME)) > 0 then --if next shutup happens before previous one is done. current volume is 0. we dont want to store that one...or VO volume will be set to 0 constantly....
					SYT.Volume = GetSetting(SETTING_TYPE_AUDIO, AUDIO_SETTING_VO_VOLUME)
				end
				if sytDebug then pDebug(SYT.Volume) end
				SetSetting(SETTING_TYPE_AUDIO, AUDIO_SETTING_VO_VOLUME, 0)
				UnMuteLater(text)
				return true
			else
				--Add to LAM settings dropdown
				local alreadythere = false
				for i,l in ipairs(SYT.Chatter) do
					if l[1] == fromName and l[2] == text then
						alreadythere = true
						break
					end
				end
				if not alreadythere then
					table_insert(SYT.Chatter, 1, { fromName, text })
					table_insert(SYT.DropDown.choices, 1, zo_strformat(dropdownChoicesEntryPattern, fromName, text))
					if NonContiguousCount(SYT.Chatter) > 20 then
						table_remove(SYT.Chatter, #SYT.Chatter)
						table_remove(SYT.DropDown.choices, #SYT.DropDown.choices)
					else
						table_insert(SYT.DropDown.choicesValues, #SYT.DropDown.choices)
					end
				end
			end
		end
	end
end


local function HookSubtitles()
	local origCallback = ZO_SubtitleManager.OnShowSubtitle
	ZO_SubtitleManager.OnShowSubtitle = function(control, messageType, speaker, message)
		if SYT.Debug then pDebug(string_format("%s : %s %s", messageType,speaker, message)) end
		if shutIt(speaker, message) then --blocking chat message here!
			return
		else
			origCallback(control, messageType, speaker, message)
		end
	end
end
 
local function OnZoneChanged()
	if math_floor(GetSetting(SETTING_TYPE_AUDIO, AUDIO_SETTING_VO_VOLUME)) == 0 and SYT.SV.backupLevel ~= 0 then
		SetSetting(SETTING_TYPE_AUDIO, AUDIO_SETTING_VO_VOLUME, SYT.SV.backupLevel)
	end
end

local chatRouterHooked = false
local function OnPlayerActivated(_, initial)
	--Leave at PlayerActivated event so pChat did it's init already properly!
	if not chatRouterHooked then
		ZO_PreHook(CHAT_ROUTER, "FormatAndAddChatMessage", OnChatMsg)
		chatRouterHooked = true
	end
	OnZoneChanged()
end


local function OnAddOnLoaded(event, addonName)
    if addonName ~= thisAddonName then return end
	SYT.SV = ZO_SavedVars:NewAccountWide("LT_SYTVars", 1, nil, nil, GetWorldName(), nil)
	SYT.SV.Muted = SYT.SV.Muted or {}
	if not SYT.SV.backupLevel then SYT.SV.backupLevel = GetSetting(SETTING_TYPE_AUDIO, AUDIO_SETTING_VO_VOLUME) end
	SYT.CreateSettings()
--	EM:RegisterForEvent("ShutYerTrap", EVENT_CHAT_MESSAGE_CHANNEL, OnChatMsg)
	HookSubtitles()
	EM:RegisterForEvent(thisAddonName .. "_EVENT_PLAYER_ACTIVATED", EVENT_PLAYER_ACTIVATED, OnPlayerActivated)
end

--Events
EM:RegisterForEvent(thisAddonName, EVENT_ADD_ON_LOADED, OnAddOnLoaded)

