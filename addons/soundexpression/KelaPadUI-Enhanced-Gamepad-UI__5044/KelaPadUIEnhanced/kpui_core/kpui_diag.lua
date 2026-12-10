-- Diagnostics: writes a structured snapshot through LibDebugLogger so it can be
-- read from SavedVariables/LibDebugLogger.lua on the gamepad UI. Every section
-- is pcall-wrapped: one missing API or bad quest must not abort the whole dump.

local KelaPadUI = KelaPadUI

local function KelaRunDiagnostics()
	local L = KelaPadUI.log
	if not L and LibDebugLogger then
		L = LibDebugLogger:Create(KelaPadUI.name)
		KelaPadUI.log = L
	end
	if not L then
		d("KelaPadUI: LibDebugLogger is not loaded; /keladiag cannot write its log.")
		return
	end

	local function log(fmt, ...)
		L:Info(string.format(fmt, ...))
	end

	local function section(name, fn)
		log("=== %s ===", name)
		local ok, err = pcall(fn)
		if not ok then
			L:Error("%s failed: %s", name, tostring(err))
		end
	end

	-- Formats an absolute reset boundary, and logs the stored vs freshly
	-- computed boundary so a jitter or source-disagreement wipe can be spotted.
	local function formatBoundary(seconds)
		if type(seconds) ~= "number" or seconds <= 0 then
			return tostring(seconds)
		end
		-- os.date raises for a time outside its range (year 2100 here), so check it first.
		if seconds >= 4102444800 then
			return tostring(seconds)
		end
		return os.date("!%Y-%m-%d %H:%M UTC", seconds)
	end

	local function LogDailyResetBounds(savedKey, state)
		local now = GetTimeStamp and GetTimeStamp() or 0
		local timedReset = nil
		if GetTimedActivityTypeResetTimeS and TIMED_ACTIVITY_TYPE_DAILY then
			timedReset = GetTimedActivityTypeResetTimeS(TIMED_ACTIVITY_TYPE_DAILY)
		end
		local remaining = GetTimeUntilNextDailyLoginRewardClaimS and GetTimeUntilNextDailyLoginRewardClaimS() or nil

		local learned = KelaPadUI.GetServerSaved().dailyResetOffset
		local learnedText = type(learned) == "number"
			and string.format("yes(%02d:%02d UTC)", math.floor(learned / 3600), math.floor((learned % 3600) / 60))
			or "no"

		local boundary = nil
		if remaining and remaining > 0 then
			boundary = math.floor((now + remaining) / 300 + 0.5) * 300
		elseif type(learned) == "number" then
			boundary = (math.floor((now - learned) / 86400) + 1) * 86400 + learned
		elseif type(timedReset) == "number" and timedReset > now then
			boundary = math.floor(timedReset / 300 + 0.5) * 300
		else
			boundary = (math.floor((now - 36000) / 86400) + 1) * 86400 + 36000
		end

		local stored = state and state.resetAt
		local delta = (type(stored) == "number" and type(boundary) == "number") and (boundary - stored) or nil
		local samePeriod = type(stored) == "number" and stored > now and stored <= now + 172800

		log("[%s] now=%s | storedResetAt=%s (%s) | freshBoundary=%s (%s) | delta=%s | samePeriod=%s",
			savedKey, tostring(now), tostring(stored), formatBoundary(stored),
			tostring(boundary), formatBoundary(boundary), tostring(delta), tostring(samePeriod))
		log("[%s] rawTimer=%s | timedActivityReset=%s | learnedOffset=%s",
			savedKey, tostring(remaining), tostring(timedReset), learnedText)
	end

	log("KelaPadUI diagnostics start | diag=2 | time=%s | gamepad=%s | api=%s",
		tostring(GetTimeString and GetTimeString() or "?"),
		tostring(IsInGamepadPreferredMode and IsInGamepadPreferredMode()),
		tostring(GetAPIVersion and GetAPIVersion()))

	section("environment", function()
		log("player=%s | level=%s | account=%s",
			tostring(GetUnitName and GetUnitName("player")),
			tostring(GetUnitLevel and GetUnitLevel("player")),
			tostring(GetDisplayName and GetDisplayName()))
		log("libDebugLogger=%s | libDebugLoggerApi=%s | addon=%s",
			tostring(LibDebugLogger ~= nil),
			tostring(LibDebugLogger and LibDebugLogger.GetAPIVersion and LibDebugLogger:GetAPIVersion()),
			tostring(KelaPadUI and KelaPadUI.name))
	end)

	section("feature settings", function()
		local features = {
			{ "dashboard", KelaPadUI.Setting.PANEL_FEATURES_MAIN_MENU_DASHBOARD },
			{ "shortcuts", KelaPadUI.Setting.PANEL_FEATURES_MAIN_MENU_SHORTCUTS },
			{ "dungeonFinder", KelaPadUI.Setting.PANEL_FEATURES_DUNGEON_FINDER },
			{ "companion", KelaPadUI.Setting.PANEL_FEATURES_COMPANION },
			{ "chatTools", KelaPadUI.Setting.PANEL_FEATURES_CHAT_TOOLS },
			{ "mapRally", KelaPadUI.Setting.PANEL_FEATURES_MAP_RALLY },
			{ "gamepadFilters", KelaPadUI.Setting.PANEL_FEATURES_GAMEPAD_FILTERS },
			{ "antiquityLeads", KelaPadUI.Setting.PANEL_FEATURES_ANTIQUITY_LEADS },
			{ "paJunk", KelaPadUI.Setting.PANEL_FEATURES_PA_JUNK },
		}
		local parts = {}
		for _, feature in ipairs(features) do
			local name, settingId = feature[1], feature[2]
			local enabled = KelaPadUI.GetSettingBool(KelaPadUI.Setting.SYSTEM, settingId)
			parts[#parts + 1] = string.format("%s=%s", name, tostring(enabled))
		end
		table.sort(parts)
		log("%s", table.concat(parts, " | "))
	end)

	section("dashboard state", function()
		local dashboard = Kela_MainMenuDashboard
		log("control=%s | hidden=%s | children=%s | mainMenu=%s | sceneShowing=%s",
			tostring(dashboard ~= nil),
			tostring(dashboard and dashboard:IsHidden()),
			tostring(dashboard and dashboard:GetNumChildren()),
			tostring(MAIN_MENU_GAMEPAD ~= nil),
			tostring(MAIN_MENU_GAMEPAD_SCENE and MAIN_MENU_GAMEPAD_SCENE:IsShowing()))
		log("setupFunction=%s | pledgeReportFunction=%s",
			tostring(type(KelaPadUI.SetupMainMenuDashboard) == "function"),
			tostring(type(KelaPadUI.GetPledgeReport) == "function"))

		if type(KelaPadUI.GetPledgeReport) == "function" then
			local ok, report = pcall(KelaPadUI.GetPledgeReport)
			if ok and type(report) == "table" then
				for i = 1, 3 do
					local pledge = report[i]
					if pledge then
						log("pledge%d|giver=%s|dungeon=%s|status=%s", i,
							tostring(pledge.giver), tostring(pledge.dungeon), tostring(pledge.status))
					end
				end
			else
				log("pledgeReport failed: %s", tostring(report))
			end
		end

		local function cooldown(cooldownType)
			if type(GetLFGCooldownTimeRemainingSeconds) ~= "function" or not cooldownType then
				return "n/a"
			end
			return tostring(GetLFGCooldownTimeRemainingSeconds(cooldownType))
		end
		log("lfgCooldownApi=%s | dungeon=%s | battleground=%s",
			tostring(type(GetLFGCooldownTimeRemainingSeconds) == "function"),
			cooldown(LFG_COOLDOWN_DUNGEON_REWARD_GRANTED),
			cooldown(LFG_COOLDOWN_BATTLEGROUND_REWARD_GRANTED))
		log("promotionalEventManager=%s | tamrielTomesManager=%s | eventAnnouncementsApi=%s",
			tostring(PROMOTIONAL_EVENT_MANAGER ~= nil),
			tostring(TAMRIEL_TOMES_MANAGER ~= nil),
			-- A probe: only the game's internal UI defines it, so read it by name.
			tostring(type(_G["GetNumEventAnnouncements"]) == "function"))
	end)

	section("dashboard rows", function()
		local dashboard = Kela_MainMenuDashboard
		if not dashboard then
			log("Kela_MainMenuDashboard is nil")
			return
		end
		local title = dashboard:GetNamedChild("Title")
		log("title=%s", tostring(title and title:GetText()))
		local found = 0
		local function walk(control)
			if not control then
				return
			end
			local name = control:GetName()
			if name and string.find(name, "^KelaDashboardRow%d+$") then
				local label = control:GetNamedChild("Label")
				local value = control:GetNamedChild("Value")
				log("row|%s|label=%s|value=%s|hidden=%s",
					tostring(name),
					tostring(label and label:GetText()),
					tostring(value and value:GetText()),
					tostring(control:IsHidden()))
				found = found + 1
			end
			local count = control:GetNumChildren()
			for i = 1, count do
				walk(control:GetChild(i))
			end
		end
		walk(dashboard)
		log("rowsFound=%d", found)
	end)

	section("journal", function()
		local count = type(GetNumJournalQuests) == "function" and GetNumJournalQuests() or 0
		log("journalCount=%d", count)
		if count > 0 then
			log("journalInfoReturns=%s", tostring(select("#", GetJournalQuestInfo(1))))
		end
		for i = 1, count do
			local ok, err = pcall(function()
				local name, _, stepText, stepType, override, completed, tracked, level, _, questType = GetJournalQuestInfo(i)
				local id = GetJournalQuestId(i)
				log("J%d|name=%s|id=%s|jt=%s|jr=%s|completed=%s|apiComplete=%s|ending=%s|override=%s|stepType=%s|tracked=%s|level=%s|qt=%s|qr=%s|zoneStory=%s|zone=%s|has=%s",
					i,
					tostring(name),
					tostring(id),
					tostring(GetJournalQuestType(i)),
					tostring(GetJournalQuestRepeatType(i)),
					tostring(completed),
					tostring(GetJournalQuestIsComplete(i)),
					tostring(IsJournalQuestStepEnding(i, 1)),
					tostring(override),
					tostring(stepType),
					tostring(tracked),
					tostring(level),
					tostring(GetQuestType(id)),
					tostring(GetQuestRepeatableType(id)),
					tostring(GetJournalQuestZoneStoryZoneId(i)),
					tostring(GetQuestZoneId(id)),
					tostring(HasCompletedQuest(id)))
			end)
			if not ok then
				log("J%d failed: %s", i, tostring(err))
			end
		end
	end)

	section("journal conditions", function()
		local count = type(GetNumJournalQuests) == "function" and GetNumJournalQuests() or 0
		for i = 1, count do
			local ok, err = pcall(function()
				local name, _, stepText, stepType, override = GetJournalQuestInfo(i)
				local repeatType = GetJournalQuestRepeatType(i)
				local questType = GetJournalQuestType(i)
				local zoneStory = GetJournalQuestZoneStoryZoneId(i)
				if repeatType == QUEST_REPEAT_DAILY
					or questType == QUEST_TYPE_UNDAUNTED_PLEDGE
					or questType == QUEST_TYPE_CRAFTING
					or zoneStory == 1436 then
					log("C%d|name=%s|step=%s|stepType=%s|override=%s|ending=%s",
						i, tostring(name), tostring(stepText), tostring(stepType),
						tostring(override), tostring(IsJournalQuestStepEnding(i, 1)))
					local numConditions = GetJournalQuestNumConditions(i, 1) or 0
					for j = 1, numConditions do
						local text, current, max, isFail, isComplete, isShared, isVisible, conditionType = GetJournalQuestConditionInfo(i, 1, j)
						log("  c%d|text=%s|cur=%s|max=%s|fail=%s|complete=%s|shared=%s|visible=%s|type=%s",
							j, tostring(text), tostring(current), tostring(max), tostring(isFail),
							tostring(isComplete), tostring(isShared), tostring(isVisible), tostring(conditionType))
					end
				end
			end)
			if not ok then
				log("C%d failed: %s", i, tostring(err))
			end
		end
	end)

	section("completed daily archive", function()
		local questId = 0
		local total = 0
		local logged = 0
		local firstId
		while true do
			questId = GetNextCompletedQuestId(questId)
			if not questId or questId == 0 then
				break
			end
			if GetQuestRepeatableType(questId) == QUEST_REPEAT_DAILY then
				total = total + 1
				if not firstId then
					firstId = questId
				end
				if logged < 50 then
					logged = logged + 1
					local name, questType = GetCompletedQuestInfo(questId)
					log("DONE|id=%s|name=%s|type=%s|zone=%s|has=%s",
						tostring(questId), tostring(name), tostring(questType),
						tostring(GetQuestZoneId(questId)), tostring(HasCompletedQuest(questId)))
				end
			end
		end
		log("completedDailyCount=%d | logged=%d", total, logged)
		if firstId then
			log("completedInfoReturns=%s", tostring(select("#", GetCompletedQuestInfo(firstId))))
		end
	end)

	section("daily writ tracking", function()
		local all = type(KelaPadUIEnhanced_SV) == "table" and KelaPadUIEnhanced_SV.dailyWrits or nil
		local characterId = (GetCurrentCharacterId and GetCurrentCharacterId()) or "?"
		local state = type(all) == "table" and all[characterId] or nil

		LogDailyResetBounds("dailyWrits", state)
		log("savedTable=%s | character=%s | savedResetAt=%s",
			tostring(all ~= nil), tostring(characterId), tostring(state and state.resetAt))

		local done = {}
		if state and type(state.ids) == "table" then
			for id in pairs(state.ids) do
				done[#done + 1] = tostring(id)
			end
		end
		table.sort(done)
		log("doneToday=%d | ids=%s", #done, table.concat(done, ","))

		local ready = {}
		local count = type(GetNumJournalQuests) == "function" and GetNumJournalQuests() or 0
		for i = 1, count do
			if GetJournalQuestIsComplete(i)
				and GetJournalQuestType(i) == QUEST_TYPE_CRAFTING
				and GetJournalQuestRepeatType(i) == QUEST_REPEAT_DAILY then
				ready[#ready + 1] = tostring(GetJournalQuestId and GetJournalQuestId(i))
			end
		end
		table.sort(ready)
		log("readyInJournal=%d | ids=%s", #ready, table.concat(ready, ","))
		log("timeStamp=%s | secondsUntilDailyReset=%s",
			tostring(GetTimeStamp and GetTimeStamp()),
			tostring(GetTimeUntilNextDailyLoginRewardClaimS and GetTimeUntilNextDailyLoginRewardClaimS()))
	end)

	section("daily archive tracking", function()
		local all = type(KelaPadUIEnhanced_SV) == "table" and KelaPadUIEnhanced_SV.dailyArchive or nil
		local characterId = (GetCurrentCharacterId and GetCurrentCharacterId()) or "?"
		local state = type(all) == "table" and all[characterId] or nil

		LogDailyResetBounds("dailyArchive", state)

		local done = {}
		if state and type(state.ids) == "table" then
			for id in pairs(state.ids) do
				done[#done + 1] = tostring(id)
			end
		end
		table.sort(done)
		log("savedTable=%s | character=%s | doneToday=%d | ids=%s",
			tostring(all ~= nil), tostring(characterId), #done, table.concat(done, ","))

		local ready = {}
		local count = type(GetNumJournalQuests) == "function" and GetNumJournalQuests() or 0
		for i = 1, count do
			local _, _, _, _, _, completed, _, _, _, questType = GetJournalQuestInfo(i)
			if completed and questType ~= QUEST_TYPE_UNDAUNTED_PLEDGE
				and GetJournalQuestRepeatType(i) == QUEST_REPEAT_DAILY
				and GetJournalQuestZoneStoryZoneId(i) == 1436 then
				ready[#ready + 1] = tostring(GetJournalQuestId and GetJournalQuestId(i))
			end
		end
		table.sort(ready)
		log("readyInJournal=%d | ids=%s", #ready, table.concat(ready, ","))
	end)

	section("daily pledge tracking", function()
		local all = type(KelaPadUIEnhanced_SV) == "table" and KelaPadUIEnhanced_SV.dailyPledges or nil
		local characterId = (GetCurrentCharacterId and GetCurrentCharacterId()) or "?"
		local state = type(all) == "table" and all[characterId] or nil

		LogDailyResetBounds("dailyPledges", state)

		local done = {}
		if state and type(state.ids) == "table" then
			for dungeon in pairs(state.ids) do
				done[#done + 1] = tostring(dungeon)
			end
		end
		table.sort(done)
		log("savedTable=%s | character=%s | completeToday=%d | dungeons=%s",
			tostring(all ~= nil), tostring(characterId), #done, table.concat(done, ","))

		local report = KelaPadUI.GetPledgeReport and KelaPadUI.GetPledgeReport(true) or {}
		for _, entry in ipairs(report) do
			local saved = state and type(state.ids) == "table" and state.ids[entry.dungeon]
			log("pledge=%s | giver=%s | complete=%s", tostring(entry.dungeon), tostring(entry.giver), tostring(saved ~= nil))
		end

		local count = type(GetNumJournalQuests) == "function" and GetNumJournalQuests() or 0
		for i = 1, count do
			local name, _, _, _, override, completed, _, _, _, questType = GetJournalQuestInfo(i)
			if questType == QUEST_TYPE_UNDAUNTED_PLEDGE then
				log("journalPledge=%s | completed=%s | override=%s",
					tostring(name), tostring(completed), tostring(override))
			end
		end
	end)

	-- Every finder dungeon with what the dungeon finder panel will show: the monster set and its
	-- head and shoulder pieces, the mask and shoulder style collectibles found by name, the other
	-- armor sets, and the achievements. Read it to check the style matches by eye.
	section("dungeon finder data", function()
		local info = KelaPadUI.DungeonInfo
		if not info or not LibSets or not LibSets.GetAllDungeonZoneIdData then
			log("DungeonInfo or LibSets is missing")
			return
		end
		local headCategory = GetOutfitSlotDataCollectibleCategoryId(OUTFIT_SLOT_HEAD)
		local shoulderCategory = GetOutfitSlotDataCollectibleCategoryId(OUTFIT_SLOT_SHOULDERS)
		local headCount, shoulderCount = info.CountStyles()
		log("headCategory=%s (%s) styles=%d | shoulderCategory=%s (%s) styles=%d",
			tostring(headCategory), tostring(GetCollectibleCategoryNameByCategoryId(headCategory)), headCount,
			tostring(shoulderCategory), tostring(GetCollectibleCategoryNameByCategoryId(shoulderCategory)), shoulderCount)

		local zones = {}
		for zoneId, data in pairs(LibSets.GetAllDungeonZoneIdData()) do
			if type(data) == "table" and not data.isTrial and data.dungeonFinderId then
				zones[#zones + 1] = zoneId
			end
		end
		table.sort(zones)
		local function mark(state)
			if not state then
				return "none"
			end
			return string.format("%s=%s", tostring(state.name or "icon"), state.unlocked and "yes" or "no")
		end
		for _, zoneId in ipairs(zones) do
			local ok, err = pcall(function()
				local dungeon = info.Get(zoneId)
				local monster = dungeon.monster
				log("Z%d|%s|monster=%s", zoneId, tostring(LibSets.GetZoneName(zoneId)),
					monster and string.format("%s %d/%d pieces=%d", tostring(monster.name),
						monster.unlocked, monster.total, #monster.pieces) or "none")
				if dungeon.stylePages then
					log("  styles|mask=%s|shoulders=%s", mark(dungeon.stylePages.mask), mark(dungeon.stylePages.shoulders))
					-- A missing style: list the styles that hold the longest word of the set's name.
					for _, slot in ipairs({ "head", "shoulders" }) do
						local state = (slot == "head") and dungeon.stylePages.mask or dungeon.stylePages.shoulders
						if not state and monster then
							local word = ""
							for part in string.gmatch(monster.name, "%a+") do
								if #part > #word then
									word = part
								end
							end
							local found = info.SearchStyles(slot, word)
							log("  noStyle|%s|word=%s|candidates=%s", slot, word,
								#found > 0 and table.concat(found, "; ", 1, math.min(#found, 8)) or "none")
						end
					end
				end
				local sets = {}
				for _, set in ipairs(dungeon.sets) do
					sets[#sets + 1] = string.format("%s %d/%d", tostring(set.name), set.unlocked, set.total)
				end
				log("  sets|%s", #sets > 0 and table.concat(sets, "; ") or "none")
				local main = {}
				for _, ach in ipairs(dungeon.achievements.main) do
					main[#main + 1] = string.format("%s:%s=%s", tostring(ach.key), tostring(ach.id), ach.done and "yes" or "no")
				end
				log("  achievements|main %s", #main > 0 and table.concat(main, " ") or "none")
				for _, ach in ipairs(dungeon.achievements.extra) do
					log("  extra|%s|%s|%s", tostring(ach.id), tostring(ach.name), ach.done and "yes" or "no")
				end
			end)
			if not ok then
				log("Z%d failed: %s", zoneId, tostring(err))
			end
		end
	end)

	section("recent warnings and errors", function()
		local entries = LibDebugLogger and LibDebugLogger:GetLog()
		if not entries then
			log("LibDebugLogger log unavailable")
			return
		end
		local found = 0
		for i = #entries, 1, -1 do
			local entry = entries[i]
			local level = entry and entry[LibDebugLogger.ENTRY_LEVEL_INDEX]
			if level == LibDebugLogger.LOG_LEVEL_WARNING or level == LibDebugLogger.LOG_LEVEL_ERROR then
				log("%s|%s|%s",
					tostring(entry[LibDebugLogger.ENTRY_FORMATTED_TIME_INDEX]),
					tostring(entry[LibDebugLogger.ENTRY_TAG_INDEX]),
					tostring(entry[LibDebugLogger.ENTRY_MESSAGE_INDEX]))
				found = found + 1
				if found >= 20 then
					break
				end
			end
		end
		if found == 0 then
			log("none")
		end
	end)

	section("api checks", function()
		local apis = {
			"GetNumJournalQuests", "GetJournalQuestInfo", "GetJournalQuestId",
			"GetJournalQuestIsComplete", "GetJournalQuestRepeatType", "GetJournalQuestType",
			"GetJournalQuestZoneStoryZoneId", "GetJournalQuestNumConditions",
			"GetJournalQuestConditionInfo", "IsJournalQuestStepEnding",
			"GetNextCompletedQuestId", "GetCompletedQuestInfo", "GetQuestRepeatableType",
			"GetQuestType", "GetQuestZoneId", "HasCompletedQuest",
			"GetCurrentCharacterId", "GetTimeStamp", "GetTimeUntilNextDailyLoginRewardClaimS",
			"GetTimedActivityTypeResetTimeS",
			"GetLFGCooldownTimeRemainingSeconds",
			"GetNumEventAnnouncements", "GetEventAnnouncementNameByIndex",
		}
		local missing = {}
		for _, name in ipairs(apis) do
			if type(_G[name]) ~= "function" then
				missing[#missing + 1] = name
			end
		end
		if type(KelaPadUI.GetPledgeReport) ~= "function" then
			missing[#missing + 1] = "KelaPadUI.GetPledgeReport"
		end
		log("missing=%s", #missing > 0 and table.concat(missing, ",") or "none")
	end)

	log("KelaPadUI diagnostics end")
	d("KelaPadUI diagnostics written to LibDebugLogger.")
end

-- Called from KelaPadUI_OnLoaded. Only exists when this file is enabled in the manifest.
function KelaPadUI.RegisterDiagnosticsCommand()
	SLASH_COMMANDS["/keladiag"] = KelaRunDiagnostics
end
