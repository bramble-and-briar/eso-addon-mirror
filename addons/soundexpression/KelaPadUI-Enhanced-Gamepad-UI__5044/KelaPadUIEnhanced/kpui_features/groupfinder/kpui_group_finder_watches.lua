-- What the Group Finder notifications watch for: one saved set of filters per Find Group category,
-- how often to look, and how the player is told. Saved per server, as campaigns differ.
--
-- The game gives a filter choice (a dungeon, a difficulty, a campaign) no id, only its place in the
-- list and its name. Both are saved with the client language: the name finds the choice again when a
-- game update moves the list, and the place is used after a language change.

local KelaPadUI = KelaPadUI

local Search = KelaPadUI.GroupFinderSearch

KelaPadUI.GroupFinderWatches = {}
local Watches = KelaPadUI.GroupFinderWatches

-- The times between two searches of a category that the player can choose, in seconds. The game
-- itself allows one search every 3 seconds, so many categories at the shortest time take longer.
Watches.INTERVALS = { 10, 15, 20, 30, 45, 60, 90, 120, 180, 240, 300 }
Watches.MIN_SECONDS = Watches.INTERVALS[1]
Watches.MAX_SECONDS = Watches.INTERVALS[#Watches.INTERVALS]
local DEFAULT_SECONDS = 30

-- Set by the alerts: called with the category when its watch was saved, or nil for the other choices.
local onChanged = nil

function Watches.SetChangedCallback(callback)
	onChanged = callback
end

local function NotifyChanged(category)
	if onChanged then
		onChanged(category)
	end
end

-- The categories whose one-choice filter is the difficulty, which can both be watched in turn.
Watches.HAS_DIFFICULTY =
{
	[GROUP_FINDER_CATEGORY_DUNGEON] = true,
	[GROUP_FINDER_CATEGORY_ARENA] = true,
	[GROUP_FINDER_CATEGORY_TRIAL] = true,
}

-- The categories the game has "All Dungeon Groups" and "3 Dungeons" texts for.
local HAS_CHOICE_TEXT =
{
	[GROUP_FINDER_CATEGORY_DUNGEON] = true,
	[GROUP_FINDER_CATEGORY_ARENA] = true,
	[GROUP_FINDER_CATEGORY_TRIAL] = true,
	[GROUP_FINDER_CATEGORY_ZONE] = true,
}

local function GetSaved()
	return KelaPadUI.GetServerSavedTable("groupFinder")
end

local function GetWatchTable()
	local saved = GetSaved()
	if type(saved.watches) ~= "table" then
		saved.watches = {}
	end
	return saved.watches
end

function Watches.IsChatOn()
	return GetSaved().chat ~= false
end

function Watches.SetChatOn(isOn)
	GetSaved().chat = isOn == true
	NotifyChanged()
end

function Watches.IsScreenOn()
	return GetSaved().screen ~= false
end

function Watches.SetScreenOn(isOn)
	GetSaved().screen = isOn == true
	NotifyChanged()
end

-- Off by default: a player in a group is usually not looking for one.
function Watches.IsGroupedOn()
	return GetSaved().whileGrouped == true
end

function Watches.SetGroupedOn(isOn)
	GetSaved().whileGrouped = isOn == true
	NotifyChanged()
end

function Watches.GetSeconds()
	local seconds = tonumber(GetSaved().seconds) or DEFAULT_SECONDS
	return zo_clamp(seconds, Watches.MIN_SECONDS, Watches.MAX_SECONDS)
end

function Watches.SetSeconds(seconds)
	GetSaved().seconds = zo_clamp(seconds, Watches.MIN_SECONDS, Watches.MAX_SECONDS)
	NotifyChanged()
end

-- The saved watch of a category, or nil when it was never set up.
function Watches.Get(category)
	local watch = GetWatchTable()[category]
	return type(watch) == "table" and type(watch.filters) == "table" and watch or nil
end

function Watches.IsWatched(category)
	local watch = Watches.Get(category)
	return watch ~= nil and watch.on == true
end

function Watches.WatchesBothDifficulties(category)
	local watch = Watches.Get(category)
	return watch ~= nil and watch.bothDifficulties == true
end

local function CaptureChoices(count, getOption)
	local choices = {}
	for index = 1, count do
		local name, isSet = getOption(index)
		if isSet then
			choices[#choices + 1] = { index = index, name = name }
		end
	end
	return choices
end

-- Saves the game's current filters as the watch of `category`.
function Watches.SaveCurrentFilters(category, isOn, bothDifficulties)
	local filters = Search.ReadFilters()
	filters.category = category
	filters.primary = CaptureChoices(GetGroupFinderFilterNumPrimaryOptions(), GetGroupFinderFilterPrimaryOptionByIndex)
	filters.secondary = CaptureChoices(GetGroupFinderFilterNumSecondaryOptions(), GetGroupFinderFilterSecondaryOptionByIndex)
	GetWatchTable()[category] =
	{
		on = isOn == true,
		bothDifficulties = Watches.HAS_DIFFICULTY[category] and bothDifficulties == true or nil,
		language = GetCVar("language.2"),
		filters = filters,
	}
	NotifyChanged(category)
end

-- A test that says whether a choice of the live list is one of the saved ones.
local function BuildChoiceTest(choices, byName)
	local wanted = {}
	for _, choice in ipairs(type(choices) == "table" and choices or {}) do
		local key = byName and choice.name or choice.index
		if key ~= nil then
			wanted[key] = true
		end
	end
	return function(index, name)
		if byName then
			return wanted[name] == true
		end
		return wanted[index] == true
	end
end

-- The filters of a category as GroupFinderSearch takes them; the game's defaults when never set up.
function Watches.GetFilters(category)
	local watch = Watches.Get(category)
	if not watch then
		return { category = category }
	end
	local byName = watch.language == GetCVar("language.2")
	local filters = ZO_ShallowTableCopy(watch.filters)
	filters.category = category
	filters.primary = BuildChoiceTest(watch.filters.primary, byName)
	filters.secondary = BuildChoiceTest(watch.filters.secondary, byName)
	return filters
end

-- One line that says what a category watches for: "Off", or "Veteran, 3 Dungeons".
function Watches.GetSummary(category)
	local watch = Watches.Get(category)
	if not watch or not watch.on then
		return GetString(SI_CHECK_BUTTON_OFF)
	end
	local parts = {}
	local sameLanguage = watch.language == GetCVar("language.2")
	local primary = type(watch.filters.primary) == "table" and watch.filters.primary or {}
	local secondary = type(watch.filters.secondary) == "table" and watch.filters.secondary or {}
	if watch.bothDifficulties then
		parts[#parts + 1] = GetString(SI_GROUP_FINDER_FILTERS_DIFFICULTY_DEFAULT_TEXT)
	elseif sameLanguage and #primary == 1 and category ~= GROUP_FINDER_CATEGORY_ENDLESS_DUNGEON then
		parts[#parts + 1] = primary[1].name
	elseif #primary > 1 then
		parts[#parts + 1] = zo_strformat(SI_GROUP_FINDER_FILTERS_ACTIVITY_DROPDOWN_TEXT, #primary)
	end
	if sameLanguage and #secondary == 1 and category ~= GROUP_FINDER_CATEGORY_ENDLESS_DUNGEON then
		parts[#parts + 1] = secondary[1].name
	elseif HAS_CHOICE_TEXT[category] then
		if #secondary == 0 then
			parts[#parts + 1] = GetString("SI_GROUPFINDERCATEGORY_MULTISELECTDEFAULT", category)
		else
			parts[#parts + 1] = zo_strformat(GetString("SI_GROUPFINDERCATEGORY_MULTISELECTSELECTIONS", category), #secondary)
		end
	end
	local title = watch.filters.title
	if type(title) == "string" and title ~= "" then
		parts[#parts + 1] = "\"" .. title .. "\""
	end
	if #parts == 0 then
		return GetString(SI_CHECK_BUTTON_ON)
	end
	return table.concat(parts, ", ")
end
