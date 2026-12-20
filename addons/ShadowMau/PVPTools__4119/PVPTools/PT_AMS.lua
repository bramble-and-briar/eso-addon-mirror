-- ***** Pawprint's PVP Tools - AMS *****
-- Addon Message System



--------------------------------------------------
-- Initialize our namespace
--------------------------------------------------
if not PVPTools then PVPTools = {} end
if not PVPTools.AMS then PVPTools.AMS = {} end
local PT = PVPTools
local AMS = PVPTools.AMS

AMS.AMSColors = {
	none	= "",
	warning	= "|cFFFF00 ",
	QS	= "|c00ffff[QS] ",
	QOL	= "|c62d27f[QOL] ",
	MP	= "|DEB877[MP] ",
	MB	= "|c62d27f[M&B] ",
	AI	= "|cAF54D1[AI] ",
}

AMS.AMSSounds = {
	["Default"] 		= SOUNDS.ACTIVE_SKILL_MORPH_CHOSEN,
	["Error"]			= SOUNDS.GENERAL_ALERT_ERROR,
	["QuestShare"] 		= SOUNDS.BATTLEGROUND_CAPTURE_AREA_SPAWNED,
	["Mount"]			= SOUNDS.ARMORY_OPEN,
	["Johnny"]			= SOUNDS.DAEDRIC_ARTIFACT_SPAWNED,
	["Warning"]			= SOUNDS.ABILITY_SYNERGY_READY,
	["EmergencyQueue"] 	= SOUNDS.QUEST_STEP_FAILED,
	["TimerFinished"]	= SOUNDS.GROUP_ELECTION_REQUESTED,
}


--------------------------------------------------
-- MESSAGE WINDOW FUNCTIONS
-- Choose a more catchy name in the future when we create the message window system.  For now just have a quick dump to user's chat window
--------------------------------------------------

-- TODO message window


--------------------------------------------------
-- CombineTagAndMessage - add the appropriate module tag to the message and return them
--------------------------------------------------
function AMS.CombineTagAndMessage(tag, message)
	if PT.debug then PT.DebugEntry("PVPTools.AMS.CombineTagAndMessage") end
	
	-- if the tag is "none" there is no tag to be added so just return the original message
	if not tag then tag = "none" end
	
	if tag == "qs" then message = AMS.AMSColors.QS .. message .. "|r" end
	if tag == "qol" then message = AMS.AMSColors.QOL .. message .. "|r" end
	if tag == "mb" then message = AMS.AMSColors.MB .. message .. "|r" end
	if tag == "ai" then message = AMS.AMSColors.AI .. message .. "|r" end
	if tag == "warning" then message = AMS.AMSColors.warning .. message .. "|r|" end
	
	return message
end


--------------------------------------------------
-- DisplayChatMessage - display a message in the chat window
--------------------------------------------------
function AMS.DisplayChatMessage(message)
	if PT.debug then PT.DebugEntry("PVPTools.AMS.DisplayChatMessage") end
	if not message then message = "NO MESSAGE" end
	
	CHAT_ROUTER:AddSystemMessage(message)
end


--------------------------------------------------
-- DisplayAlertMessage - display a message in the right side alert area with audible warning
--------------------------------------------------
function AMS.DisplayAlertMessage(message)
	if PT.debug then PT.DebugEntry("PVPTools.AMS.DisplayAlertMessage") end
	-- ZO_Alert(category, soundId, message, ...)
	ZO_Alert(nil, nil, message)
end


--------------------------------------------------
-- DisplayCenterAnnounce - display a message in the center screen announcement area with associated sound
--------------------------------------------------
function AMS.DisplayCenterAnnounce(message)
	-- Return format is
	--  Category - The alert category to send the alert to
		-- https://wiki.esoui.com/Globals#CenterScreenAnnouncementCategory
	--  SoundId - An optional sound id to play along with the message
	--  Message - The message to alert (either a string or a function that returns a string that will be called every frame)
	--  (Optional) Message2 - For combined text, the secondary text to display (either a string or a function that returns a string that will be called every frame)
	--  (Optional) icon - An icon to be displayed with the announcement
	--  (Optional) expiringCallback - A callback to be called when the announcement has begun fading out
	--  (optional) bar params
	--  (optional) lifespan of the message to be on the screen in milliseconds
	--
	-- NOTE: If a later optional return is used, the previous optional returns must be used as well (even if they return nil)
	-- If Category or Message is nil, then nothing will be shown. Simply not returning anything tells the system to not do anything.
	-- https://github.com/esoui/esoui/blob/2f36d35381b8ce4f5ebdb828ff54b312458e1221/esoui/ingame/centerscreenannounce/centerscreenannounce.lua#L102
	-- sound = sound or PT.soundDefault  Maybe we want the otption to silently display the message??
	if PT.debug then PT.DebugEntry("PVPTools.AMS.DisplayCenterAnnounce") end
	local messageParams = CENTER_SCREEN_ANNOUNCE:CreateMessageParams(CSA_CATEGORY_LARGE_TEXT)
	messageParams:SetText(message)
	messageParams:SetCSAType(CENTER_SCREEN_ANNOUNCE_TYPE_CHAMPION_POINT_GAINED)
	messageParams:MarkSuppressIconFrame()
	messageParams:MarkShowImmediately()
	messageParams:SetLifespanMS(1500)
	-- CENTER_SCREEN_ANNOUNCE:QueueMessage(messageParams)
	CENTER_SCREEN_ANNOUNCE:AddMessageWithParams(messageParams)
end


--------------------------------------------------
-- DisplayMessage - process a message to be displayed
--------------------------------------------------
function AMS.DisplayMessage(message, msgModule)
	if PT.debug then PT.DebugEntry("Message System is to display . . .\n" .. message) end
	-- msgModule is the abbreviation of the module making the request in lowercase letters
	msgModule = msgModule or nil
	
	message = PT.AMS.CombineTagAndMessage(msgModule, message)
	
	if msgModule == "qs" then
		if PT.ASV.settingsQSCenterAnnounce then AMS.DisplayCenterAnnounce(message) end
		if PT.ASV.settingsQSAlert then AMS.DisplayAlertMessage(message) end
	end	
	
	if msgModule == "qol" then
		if PT.ASV.settingsQOLCenterAnnounce then AMS.DisplayCenterAnnounce(message) end
		if PT.ASV.settingsQOLAlert then AMS.DisplayAlertMessage(message) end
	end	
	
	if msgModule == "mb" then
		AMS.DisplayCenterAnnounce(message)
	end
	
	if msgModule == "ai" then
		AMS.DisplayCenterAnnounce(message)
	end
	
	AMS.DisplayChatMessage(message)
	
end


--------------------------------------------------
-- PreparedMessageToChat - Place a quest share prepared message into the chat window so the user can press enter to send.  Used when the player enters a quest share request into the wrong chat channel.  Since it is currently only used as part of the quest share module it might need to be moved.
--------------------------------------------------
function AMS.PreparedMessageToChat(message)
	CHAT_SYSTEM:StartTextEntry(message)
	ZO_ChatWindowTextEntry:SetAlpha(1)
	ZO_ChatWindowTextEntryEditBox:SelectAll()
	ZO_ChatWindowTextEntryEditBox:TakeFocus()
end


--------------------------------------------------
-- SoundError - trigger the error message sound
--------------------------------------------------
function AMS.SoundError()
	PlaySound(PT.soundError)
end


--------------------------------------------------
-- SoundWarning - trigger the warning sound
--------------------------------------------------
function AMS.SoundWarning()
	PlaySound(PT.soundWarning)
end

