-- Tooltips on the rows of Pollox's Daily Quest Tracker. The tracker itself is
-- not changed: its row labels only get mouse handlers.
local DST = DailySetTips
local MIN_ROOM = 440    -- room a tooltip needs beside the window
local TEXT_WIDTH = 384  -- width of the text in the game's tooltips
local zoneOf = {}      -- tracker quest or quest type object -> zone of its section
local groupOf = {}     -- tracker quest -> its quest type

-- Two zones can have a daily with the same name (Halt the Harrowstorms), so
-- find out which zone each section of the tracker is about.
local function ReadSections()
	for _, section in ipairs(DQT.Info.QuestSections) do
		if section.type() == "QuestSection" then
			local votes, best = {}, nil
			for _, questType in ipairs(section:getQuestTypes()) do
				for _, quest in ipairs(questType:getQuests()) do
					local zone = DST.ZoneByQuestName(quest:getName())
					if zone then
						votes[zone] = (votes[zone] or 0) + 1
						if not best or votes[zone] > votes[best] then best = zone end
					end
				end
			end
			for _, questType in ipairs(section:getQuestTypes()) do
				zoneOf[questType] = best
				for _, quest in ipairs(questType:getQuests()) do
					zoneOf[quest], groupOf[quest] = best, questType
				end
			end
		end
	end
end

local function AddGroup(questType, questIds)
	for _, quest in ipairs(questType:getQuests()) do
		DST.AddQuestsByName(quest:getName(), zoneOf[questType], questIds)
	end
end

local function ShowRow(label)
	local node = label:GetParent().node
	local data = node and node.data
	if not data then return end
	local questIds, title = {}, nil
	if data.quest and data.quest.getDisplayName then
		title = data.quest:getDisplayName()
		DST.AddQuestsByName(data.quest:getName(), zoneOf[data.quest], questIds)
		-- A quest can be too new for Quests.lua. The others in the group share the box.
		if #questIds == 0 and groupOf[data.quest] then
			AddGroup(groupOf[data.quest], questIds)
		end
	elseif data.questType then
		title = data.questType:getName()
		AddGroup(data.questType, questIds)
	end
	local source, body = DST.Describe(questIds)
	if not source then return end

	-- Open beside the window, on the side with more room. With many characters
	-- the window fills the screen: then open next to the name.
	local roomLeft, roomRight = DQTWindow:GetLeft(), GuiRoot:GetWidth() - DQTWindow:GetRight()
	if zo_max(roomLeft, roomRight) < MIN_ROOM then
		InitializeTooltip(InformationTooltip, label, LEFT, 10, 0, RIGHT)
	elseif roomLeft > roomRight then
		InitializeTooltip(InformationTooltip, label, RIGHT, DQTWindow:GetLeft() - label:GetLeft() - 10, 0, LEFT)
	else
		InitializeTooltip(InformationTooltip, label, LEFT, DQTWindow:GetRight() - label:GetRight() + 10, 0, RIGHT)
	end
	InformationTooltip:AddLine(title, "ZoFontWinH4", 1, 1, 1)
	InformationTooltip:AddLine(source, "ZoFontGameSmall", 0.6, 0.6, 0.54)
	ZO_Tooltip_AddDivider(InformationTooltip)
	InformationTooltip:AddLine(body, DST.FontFor(body, TEXT_WIDTH), 0.77, 0.76, 0.62, LEFT, MODIFY_TEXT_TYPE_NONE, TEXT_ALIGN_CENTER, true)
end

local function HideRow()
	ClearTooltip(InformationTooltip)
end

-- The label now gets the clicks that used to reach the row below it.
local function PassClick(label, ...)
	local row = label:GetParent()
	local onMouseUp = row:GetWidth() > 0 and row:GetHandler("OnMouseUp")
	if onMouseUp then onMouseUp(row, ...) end
end

local function HookNode(node)
	local data = node.data
	if not (data and (data.quest or data.questType)) then return end
	local label = node:GetControl():GetNamedChild("Name")
	label:SetMouseEnabled(true)
	ZO_PostHookHandler(label, "OnMouseEnter", ShowRow)
	ZO_PostHookHandler(label, "OnMouseExit", HideRow)
	ZO_PostHookHandler(label, "OnMouseUp", PassClick)
end

function DST.StartTracker()
	if not (DQT and DQT.Info and DQT.Info.QuestSections and DQT.Main and DQT.Main.tree and DQTWindow) then return false end
	ReadSections()
	-- The tracker makes all its rows once, while it loads.
	DQT.Main.tree:ExecuteOnSubTree(nil, HookNode)
	ZO_PostHookHandler(DQTWindow, "OnHide", HideRow)
	return true
end
