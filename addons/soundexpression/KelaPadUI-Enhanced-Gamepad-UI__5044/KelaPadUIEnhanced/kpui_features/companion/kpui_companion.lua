-- KelaPadUI companion information and rapport notifications.
-- Extracted from KelaPadUI.lua during the refactor; behavior is unchanged.

local KelaPadUI = KelaPadUI

local COMPANION_RAPPORT_EVENT_NAMESPACE = "KelaPadUI_CompanionRapport"

local function Set_Companion_Notifications()
	local maxRapport = GetMaximumRapport()
	local stopNotifyRapportLevel = 4000 -- Stop notifying once both rapport values reach the Companion tier.
	
	EVENT_MANAGER:RegisterForEvent(COMPANION_RAPPORT_EVENT_NAMESPACE, EVENT_COMPANION_RAPPORT_UPDATE, function(_, companionId, previousRapport, currentRapport)
		-- A local system message in your own chat window; never sent to anyone.
		if not KelaPadUI.GetSettingBool(KelaPadUI.Setting.SYSTEM, KelaPadUI.Setting.PANEL_FEATURES_COMPANION_RAPPORT_CHAT) then
			return
		end
		if currentRapport < stopNotifyRapportLevel or previousRapport < stopNotifyRapportLevel then
			CHAT_ROUTER:AddSystemMessage(KelaPadUI.Const.ChatLine(zo_strformat(
				"<<1>> <<2>>: <<3>> <<4>>",
				os.date("[%H:%M:%S]", GetTimeStamp()),
				GetString(SI_COMPANION_OVERVIEW_RAPPORT),
				GetCompanionName(companionId),
				string.format("%+d (%d/%d)", currentRapport - previousRapport, currentRapport, maxRapport)
			)))
		end
	end)
end

-- A cooldown of 20 hours or more is the daily reset, so it reads Daily.
local DAILY_THRESHOLD_SECONDS = 20 * 3600

-- One cooldown as text: a time in the game's own format ("15 minutes", "1 hour"; "2m 30s" when it
-- is not a whole number of minutes), a range, "> 30 minutes", or one of the words None, ?, Daily
-- and Once. Only an unknown cooldown shows "?"; an uncertain time is shown as a plain time.
local function FormatCooldownValue(cooldown)
	local daily = GetString("SI_TIMEDACTIVITYTYPE", TIMED_ACTIVITY_TYPE_DAILY)
	local function Time(seconds)
		if seconds >= DAILY_THRESHOLD_SECONDS then
			return daily
		end
		if seconds % 60 == 0 then
			return ZO_FormatTime(seconds, TIME_FORMAT_STYLE_SHOW_LARGEST_UNIT_DESCRIPTIVE, TIME_FORMAT_PRECISION_SECONDS, TIME_FORMAT_DIRECTION_DESCENDING)
		end
		return ZO_FormatTimeLargestTwo(seconds, TIME_FORMAT_STYLE_DESCRIPTIVE_MINIMAL)
	end
	if cooldown == "none" then
		return GetString(KELA_DASHBOARD_VALUE_NONE)
	elseif cooldown == "unknown" then
		return "?"
	elseif cooldown == "daily" then
		return daily
	elseif cooldown == "once" then
		return GetString(KELA_COMPANION_COOLDOWN_ONCE)
	end
	if type(cooldown) == "number" then
		return Time(cooldown)
	end
	local text
	if cooldown.daily then
		text = daily
	elseif cooldown.over then
		text = cooldown.over >= DAILY_THRESHOLD_SECONDS and daily or ("> " .. Time(cooldown.over))
	elseif cooldown.from then
		local from, to = Time(cooldown.from), Time(cooldown.to)
		text = from == to and from or (from .. " - " .. to)
	else
		text = Time(cooldown.seconds)
	end
	return text
end

-- A row's cooldown text with one value for each amount in the amount column ("+10 / +1" gets two,
-- "+10 / +5 / +1" three), separated by " / ". A row that lists one cooldown gets None for its
-- smaller gains (they have no cooldown of their own), or "?" when the cooldown is unknown.
local function FormatRapportCooldown(cooldown, numAmounts)
	local values
	if cooldown == nil then
		values = { "unknown" }
	elseif type(cooldown) == "table" and cooldown.first then
		values = { cooldown.first, cooldown.second }
	else
		values = { cooldown }
	end
	local fill = values[1] == "unknown" and "unknown" or "none"
	local texts = {}
	for i = 1, zo_max(numAmounts, #values) do
		texts[i] = FormatCooldownValue(values[i] or fill)
	end
	return table.concat(texts, " / ")
end

-- The amount column: no "?" and spaces around the slash between amounts. Returns the text and how
-- many amounts it holds.
local function FormatRapportAmount(amount)
	local text = amount:gsub("%?", "")
	local _, slashes = text:gsub("/", "/")
	return (text:gsub("%s*/%s*", " / ")), slashes + 1
end

-- A header row and one row per rapport source. Each cell is a line with a width in the table
-- section (see kelaRapportTable in kpui_tooltip_styles.lua), so three cells fill a row.
local function BuildRapportSourcesTable(tooltip, sources)
	local colors = KelaPadUI.Const.Colors
	local section = tooltip:AcquireSection(tooltip:GetStyle("kelaRapportTable"))
	local header = tooltip:GetStyle("kelaRapportHeaderCell")
	section:AddLine(GetString(KELA_COMPANION_COLUMN_RAPPORT), tooltip:GetStyle("kelaRapportAmountCell"), header)
	section:AddLine(GetString(KELA_COMPANION_COLUMN_ACTION), tooltip:GetStyle("kelaRapportActionCell"), header)
	section:AddLine(GetString(KELA_COMPANION_COLUMN_COOLDOWN), tooltip:GetStyle("kelaRapportCooldownCell"), header)
	for _, source in ipairs(sources) do
		local amount, numAmounts = FormatRapportAmount(source.amount)
		local color = string.sub(amount, 1, 1) == "-" and colors.COLOR_RED or colors.COLOR_LIGHT_GREEN
		section:AddLine(color:Colorize(amount), tooltip:GetStyle("kelaRapportAmountCell"))
		section:AddLine(GetString("KELA_COMPANION_ACT", source.action), tooltip:GetStyle("kelaRapportActionCell"))
		section:AddLine(FormatRapportCooldown(source.cooldown, numAmounts), tooltip:GetStyle("kelaRapportCooldownCell"))
	end
	return section
end

-- Adds companion rapport numbers to the companion information UI
-- Companion Rapport Levels
-- -5000 to -4000: Disdainful - Companion feels nothing but contempt for you.
-- -3999 to -2500: Irritated - Companion strongly dislikes you.
-- -2499 to 749:   Wary - Companion tolerates you.
--   750 to 999:   Cordial - Companion counts you as a friendly acquaintance.
--  1000 to 1999:  Friendly - Companion respects you as an ally. (5% companion experience bonus) [1st quest]
--  2000 to 2999:  Close - Companion greatly admires you (10% companion experience bonus) [2nd quest, last for Bastion & Mirri]
--  3000 to 3999:  Allied - Companion holds you in high esteem. (15% companion experience bonus) [3rd quest, final]
--  4000 to 5500:  Companion - Companion regards you as their greatest ally and dearest friend. (20% companion experience bonus)
local function Add_Enhanced_Companion_Information()
	local maxRapport = GetMaximumRapport()

	-- Modify companion information UI: Gamepad UI
	SecurePostHook(ZO_Tooltip, "LayoutCompanionOverview", function( self, companionData )
		-- What companion is active
		local activeCompanionID = GetActiveCompanionDefId()
		local activeCompanionName = zo_strformat(SI_COMPANION_NAME_FORMATTER, GetCompanionName(activeCompanionID))
		
		-- Get companion rapport information
		local rapportLevel = GetActiveCompanionRapportLevel()
		local currentRapport = GetActiveCompanionRapport()
		local percentageRapport = zo_floor(currentRapport / maxRapport * 100)
		local rapportDescription2 = string.format("%d: %d / %d (%d%%)", rapportLevel, currentRapport, maxRapport, percentageRapport)

		-- Add New Section containing the companion rapport numbers
		local rapportStatusSection = self:AcquireSection(self:GetStyle("companionOverviewStatValueSection"))
		local rapportStatusPair = rapportStatusSection:AcquireStatValuePair(self:GetStyle("statValuePair"))
		rapportStatusPair:SetStat(GetString(KELA_COMPANION_OVERVIEW_RAPPORT_LEVEL), self:GetStyle("statValuePairStat"))
		rapportStatusPair:SetValue(rapportDescription2, self:GetStyle("statValuePairValue"))
		rapportStatusSection:AddStatValuePair(rapportStatusPair)
		self:AddSection(rapportStatusSection)
		
		-- Add Additional Rapport Information
		local rapportBodySection2 = self:AcquireSection(self:GetStyle("companionOverviewBodySection"))
		rapportBodySection2:AddLine(GetString(KELA_COMPANION_OVERVIEW_RAPPORT_STAGES), self:GetStyle("statValuePairStat"))
		rapportBodySection2:AddLine(GetString(KELA_COMPANION_OVERVIEW_STAGE_FRIENDLY), self:GetStyle("statValuePairValue"))
		rapportBodySection2:AddLine(GetString(KELA_COMPANION_OVERVIEW_STAGE_CLOSE), self:GetStyle("statValuePairValue"))
		rapportBodySection2:AddLine(GetString(KELA_COMPANION_OVERVIEW_STAGE_ALLIED), self:GetStyle("statValuePairValue"))
		rapportBodySection2:AddLine(GetString(KELA_COMPANION_OVERVIEW_STAGE_COMPANION), self:GetStyle("statValuePairValue"))

		-- Add Companion Specific Sources of Rapport
		rapportBodySection2:AddLine(zo_strformat(KELA_COMPANION_OVERVIEW_RAPPORT_SOURCES, activeCompanionName, activeCompanionID), self:GetStyle("statValuePairStat"))
		self:AddSection(rapportBodySection2)

		-- The rapport sources as a table: rapport amount, action, cooldown.
		local sources = KelaPadUI.CompanionData[activeCompanionID]
		if sources then
			self:AddSection(BuildRapportSourcesTable(self, sources))
		elseif KelaPadUI.log then
			KelaPadUI.log:Warn("No rapport data for companion %s (%d)", activeCompanionName, activeCompanionID)
		end

	end)

	Set_Companion_Notifications()

end


function KelaPadUI.SetupCompanionInfo()
    Add_Enhanced_Companion_Information()
end
