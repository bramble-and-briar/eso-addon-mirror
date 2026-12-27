-- KelaPadUI dungeon-finder and pledge enhancements.
-- Extracted from KelaPadUI.lua; this is the retained working Undaunted/pledge functionality.

local KelaPadUI = KelaPadUI

-- The player's pledge quests in the journal, by dungeon zone id: { ready, text }.
-- ready is true once the quest has a tracker override (such as "Ready to turn in"). The quest id
-- names the dungeon, so this works in every language.
local function ScanPledgeQuests()
	local pledgeQuests = {}

	for i = 1, GetNumJournalQuests() do
		local _,_,_,_,activeStepTrackerOverrideText,_,_,_,_,questType = GetJournalQuestInfo(i)
		if questType == QUEST_TYPE_UNDAUNTED_PLEDGE then
			local zoneId = KelaPadUI.GetPledgeZoneId(GetJournalQuestId(i))
			if zoneId then
				pledgeQuests[zoneId] = { ready = activeStepTrackerOverrideText ~= "", text = activeStepTrackerOverrideText }
			end
		end
	end

	return pledgeQuests
end

local function KelaGetGoalPledges()
	local pledgeQuests = {}
	for zoneId, info in pairs(ScanPledgeQuests()) do
		if info.ready then
			pledgeQuests[zoneId] = " [|c66FF66 " .. info.text .. " |r]" -- " [|c66FF66 READY TO TURN IN |r]"
		else
			pledgeQuests[zoneId] = " [|c4DB8FF ACTIVE |r]"
		end
	end
	return pledgeQuests
end

-- The pledge of a dungeon zone, or nil.
local function FindPledge(pledges, zoneId)
	return zoneId and pledges[zoneId] or nil
end

-- Name colors of a dungeon with a pledge in the journal, matching the status colors
-- above: blue while it is active, green when it is ready to turn in. The unselected
-- color is the same hue, darker, so the row still reads as part of the list.
local function PledgeNameColors(ready)
	local hue = ZO_ColorDef:New(ready and "66FF66" or "4DB8FF")
	return hue, hue:Lerp(ZO_ColorDef:New(0, 0, 0, 1), 0.35)
end

-- Colors the dungeon rows that have a pledge in the journal. RefreshView builds and
-- commits the rows, so this runs after it and redraws the visible ones.
local function ColorPledgeRows(finder)
	local list = finder.entryList
	local NAVIGATION_CATEGORIES = 1 -- the same value the singular-panel hook below uses
	if not list or finder.navigationMode == NAVIGATION_CATEGORIES or not finder:IsShowing() then
		return
	end
	local pledges = ScanPledgeQuests()
	if next(pledges) == nil then
		return
	end
	local changed = false
	for index = 1, list:GetNumEntries() do
		local entry = list:GetEntryData(index)
		local location = type(entry) == "table" and entry.data or nil
		if type(location) == "table" and type(location.GetActivityType) == "function" then
			local activityType = location:GetActivityType()
			if activityType == LFG_ACTIVITY_DUNGEON or activityType == LFG_ACTIVITY_MASTER_DUNGEON then
				local pledge = FindPledge(pledges, location.zoneId)
				if pledge then
					entry:SetNameColors(PledgeNameColors(pledge.ready))
					changed = true
				end
			end
		end
	end
	if changed then
		list:RefreshVisible()
	end
end

-- Today's pledge rotation for the dashboard: an ordered list of
-- { giver, dungeon, status } where status is the player's current pledge state
-- string (nil when the pledge is not in the journal).
function KelaPadUI.GetPledgeReport(skipJournalScan)
	-- Each rotation is a list of dungeon zone ids (English name in the comment).
	local DailyPledges={
		[1]={	--Maj
			name = "Maj",
			{zone=283}, -- Fungal Grotto I
			{zone=935}, -- Banished Cells II
			{zone=63}, -- Darkshade Caverns I
			{zone=931}, -- Elden Hollow II
			{zone=146}, -- Wayrest Sewers I
			{zone=936}, -- Spindleclutch II
			{zone=380}, -- Banished Cells I
			{zone=934}, -- Fungal Grotto II
			{zone=144}, -- Spindleclutch I
			{zone=930}, -- Darkshade Caverns II
			{zone=126}, -- Elden Hollow I
			{zone=933}, -- Wayrest Sewers II
			shift=0
		},
		[2]={	--Glirion
			name = "Glirion",
			{zone=31}, -- Selene's Web
			{zone=681}, -- City of Ash II
			{zone=130}, -- Crypt of Hearts I
			{zone=22}, -- Volenfell
			{zone=64}, -- Blessed Crucible I
			{zone=449}, -- Direfrost Keep I
			{zone=11}, -- Vaults of Madness
			{zone=932}, -- Crypt of Hearts II
			{zone=176}, -- City of Ash I
			{zone=131}, -- Tempest Island
			{zone=38}, -- Blackheart Haven
			{zone=148}, -- Arx Corinium
			shift=0
		},
		[3]={	--Urgarlag
			name = "Urgarlag",
			{zone=678}, -- Imperial City Prison
			{zone=843}, -- Ruins of Mazzatun
			{zone=688}, -- White-Gold Tower
			{zone=848}, -- Cradle of Shadows
			{zone=973}, -- Bloodroot Forge
			{zone=974}, -- Falkreath Hold
			{zone=1009}, -- Fang Lair
			{zone=1010}, -- Scalecaller Peak
			{zone=1052}, -- Moon Hunter Keep
			{zone=1055}, -- March of Sacrifices
			{zone=1081}, -- Depths of Malatar
			{zone=1080}, -- Frostvault
			{zone=1122}, -- Moongrave Fane
			{zone=1123}, -- Lair of Maarselok
			{zone=1152}, -- Icereach
			{zone=1153}, -- Unhallowed Grave
			{zone=1197}, -- Stone Garden
			{zone=1201}, -- Castle Thorn
			{zone=1228}, -- Black Drake Villa
			{zone=1229}, -- The Cauldron
			{zone=1267}, -- Red Petal Bastion
			{zone=1268}, -- The Dread Cellar
			{zone=1301}, -- Coral Aerie
			{zone=1302}, -- Shipwright's Regret
			{zone=1360}, -- Earthen Root Enclave
			{zone=1361}, -- Graven Deep
			{zone=1389}, -- Bal Sunnar
			{zone=1390}, -- Scrivener's Hall
			{zone=1470}, -- Oathsworn Pit
			{zone=1471}, -- Bedlam Veil
			{zone=1496}, -- Exiled Redoubt
			{zone=1497}, -- Lep Seclusa
			{zone=1552}, -- Black Gem Foundry
			{zone=1551}, -- Naj-Caldeesh
			shift=0
		},
	}

	-- Set the pledge cycle start day - 204 day rotation with 34 Urgarlag quests.
	-- Day 0 is 2017-11-06 00:00 UTC, counted in whole UTC days.
	local pledgecyclestartday = 1509926400
	-- The dashboard's reset boundary handles a login timer that reads 0, which
	-- would otherwise put the start of today a day early.
	local nextReset = KelaPadUI.GetDailyResetBoundary and KelaPadUI.GetDailyResetBoundary() or (GetTimeStamp() + GetTimeUntilNextDailyLoginRewardClaimS())
	local currentdaystart = nextReset - 86400
	-- Count from the calendar day the reset period starts on, not from its exact
	-- time: an EU reset (3am UTC) and an NA reset (10am UTC) then both pick the
	-- rotation entry for that date. A 10am anchor put EU one day early.
	local currentdaymidnight = currentdaystart - (currentdaystart % 86400)
	local day = math.floor((currentdaymidnight - pledgecyclestartday) / 86400)
	local pledgeQuests = skipJournalScan and {} or KelaGetGoalPledges() -- Get active pledges
	local report = {}

	for npc=1,3 do
		local dp = DailyPledges[npc]
		local zoneId = dp[1 + ((day + dp.shift) % #dp)].zone
		report[npc] = { giver = dp.name, zoneId = zoneId, dungeon = zo_strformat(SI_ZONE_NAME, GetZoneNameById(zoneId)), status = pledgeQuests[zoneId] }
	end

	return report, pledgeQuests
end

-- /pledges chat output, unchanged.
local function show_pledges()
	local report, pledgeQuests = KelaPadUI.GetPledgeReport()
	local todaysPledges = {}

	CHAT_SYSTEM:AddMessage("|cFFD700Today's Daily Pledges|r")
	for _, entry in ipairs(report) do
		todaysPledges[entry.zoneId] = entry.giver
		CHAT_SYSTEM:AddMessage("|cAAAAAA  " .. entry.giver .. ":|r |cFFFFFF" .. entry.dungeon .. "|r" .. (entry.status or ""))
	end

	local printedHeader = false
	for zoneId, value in pairs(pledgeQuests) do
		if not todaysPledges[zoneId] then
			if not printedHeader then
				CHAT_SYSTEM:AddMessage("|c66FF66Active Pledges not from Today|r")
				printedHeader = true
			end
			CHAT_SYSTEM:AddMessage("|cFFFFFF  " .. zo_strformat(SI_ZONE_NAME, GetZoneNameById(zoneId)) .. "|r" .. value)
		end
	end
end


local function Add_Enhanced_DungeonFinder_Info()

	local DUNGEON_ZONES = { -- zone id's of dungeons.
		BC1 =  380, BC2 =  935, EH1 =  126, EH2 =  931, CA1 =  176, CA2 =  681,
		TI  =  131, SW  =   31, SC1 =  144, SC2 =  936, WS1 =  146, WS2 =  933,
		CH1 =  130, CH2 =  932, VF  =   22, BH  =   38, FG1 =  283, FG2 =  934,
		DC1 =   63, DC2 =  930, AC  =  148, DK  =  449, BC  =   64, VM  =   11,
		ICP =  678, WGT =  688, CS  =  848, RM  =  843, BF  =  973, FH  =  974,
		FL  = 1009, SP  = 1010, MHK = 1052, MOS = 1055, DoM = 1081, FV  = 1080,
		LM  = 1123, MF  = 1122, IR  = 1152, UG  = 1153, SG  = 1197, CT  = 1201,
		BDV = 1228, TC  = 1229, RPB = 1267, TDC = 1268, CA  = 1301, SR  = 1302,
		ERE = 1360, GD  = 1361, BS  = 1389, SH =  1390, OP  = 1470, BV  = 1471,
		ER = 1496, LS = 1497, NC = 1551, BGF = 1552
	}
	local DUNGEON_QUESTS = { -- quest id's of dungeons that award skillpoints
		BC1 = 4107,	BC2 = 4597,	EH1 = 4336,	EH2 = 4675,	CA1 = 4778,	CA2 = 5120,
		TI  = 4538,	SW  = 4733,	SC1 = 4054,	SC2 = 4555,	WS1 = 4246,	WS2 = 4813,
		CH1 = 4379,	CH2 = 5113,	VF  = 4432,	BH  = 4589,	FG1 = 3993,	FG2 = 4303,
		DC1 = 4145,	DC2 = 4641,	AC  = 4202,	DK  = 4346,	BC  = 4469,	VM  = 4822,
		ICP = 5136,	WGT = 5342,	CS  = 5702,	RM  = 5403,	BF  = 5889,	FH  = 5891,
		FL  = 6064,	SP  = 6065,	MHK = 6186,	MOS = 6188,	DoM = 6251,	FV  = 6249,
		LM  = 6351,	MF  = 6349,	IR  = 6414,	UG  = 6416,	SG  = 6505,	CT  = 6507,
		BDV = 6576,	TC  = 6578,	RPB = 6683,	TDC = 6685,	CA  = 6740,	SR  = 6742,
		ERE = 6835,	GD  = 6837,	BS  = 6896,	SH  = 7027,	OP  = 7105,	BV  = 7155,
		ER = 7235, LS = 7237, NC = 7320, BGF = 7323
	}
	local DUNGEON_STATUS_BY_ZONE = {}
	for k, v in pairs(DUNGEON_ZONES) do
		DUNGEON_STATUS_BY_ZONE[v] = GetCompletedQuestInfo(DUNGEON_QUESTS[k])-- ~= "" and 1 or 0 --returns something if completed
	end


	SecurePostHook(ZO_ActivityFinderTemplate_Gamepad, "RefreshView", ColorPledgeRows)

	-- The dungeon row the finder is showing, or nil for anything else.
	local function GetShownDungeon(finder)
		local NAVIGATION_CATEGORIES = 1 -- the same value ColorPledgeRows uses
		if finder.navigationMode == NAVIGATION_CATEGORIES then
			return nil
		end
		local currentList = finder:GetCurrentList()
		local targetData = currentList and currentList:GetTargetData()
		local entryData = targetData and targetData.data
		if not entryData or entryData.isRoleSelector or not entryData.zoneId then
			return nil
		end
		if entryData.activityType ~= LFG_ACTIVITY_DUNGEON and entryData.activityType ~= LFG_ACTIVITY_MASTER_DUNGEON then
			return nil
		end
		return entryData
	end

	-- The skill point quest of a dungeon zone: its completed state is fetched once and kept.
	local function GetSkillPointStatus(zoneId)
		if DUNGEON_STATUS_BY_ZONE[zoneId] == nil or DUNGEON_STATUS_BY_ZONE[zoneId] == "" then
			for k, v in pairs(DUNGEON_ZONES) do
				if v == zoneId and (DUNGEON_STATUS_BY_ZONE[v] == "" or DUNGEON_STATUS_BY_ZONE[v] == nil) then
					DUNGEON_STATUS_BY_ZONE[v] = GetCompletedQuestInfo(DUNGEON_QUESTS[k])
				end
			end
		end
		local questName = DUNGEON_STATUS_BY_ZONE[zoneId]
		return { done = questName ~= nil and questName ~= "", questName = questName }
	end

	-- The panel replaces the lines this used to append to the description.
	SecurePostHook(ZO_ActivityFinderTemplate_Gamepad, "RefreshSingularSectionPanel", function(self)
		local entryData = GetShownDungeon(self)
		if not entryData then
			KelaPadUI.DungeonPanel.Hide(self)
			return
		end
		self.descriptionLabel:SetText(entryData.description)
		KelaPadUI.DungeonPanel.Show(self, entryData.zoneId,
		{
			skillPoint = GetSkillPointStatus(entryData.zoneId),
			pledge = FindPledge(ScanPledgeQuests(), entryData.zoneId),
		})
	end)

end


local function KelaShowPledges()
    show_pledges()
end

function KelaPadUI.SetupDungeonFinder()
    Add_Enhanced_DungeonFinder_Info()
end

-- Called from KelaPadUI_OnLoaded. The commands work whatever the dungeon-finder setting is.
function KelaPadUI.RegisterPledgeCommands()
    SLASH_COMMANDS["/pledges"] = KelaShowPledges
    SLASH_COMMANDS["/pledge"] = KelaShowPledges
end
