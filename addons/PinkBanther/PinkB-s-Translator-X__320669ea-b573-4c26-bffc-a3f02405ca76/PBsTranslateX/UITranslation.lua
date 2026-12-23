-- Translate presentation controls after the client or another add-on has populated them.
-- The chat listener, GetString, edit boxes and the controls' event handlers stay independent.
local addon = PBS_TRANSLATE_X
if not addon then return end
local T = addon.engine

-- A bounded cache of short, repeated lines. The same words can be a product,
-- an objective, or a line of dialogue depending on where they appear.
local cache, slots, nextSlot = {}, {}, 1
local function TranslateLine(line, context)
	local key = T.PlayerNames.revision .. context .. "\n" .. line
	if cache[key] then return cache[key] end
	local result = addon.TranslateUILine(line, context)
	if #line <= 512 then
		if slots[nextSlot] then cache[slots[nextSlot]] = nil end
		slots[nextSlot], cache[key] = key, result
		nextSlot = nextSlot % 256 + 1
	end
	return result
end

-- Keep only the controls we actually changed. A pooled row belongs to the game again
-- as soon as it receives fresh text; never restore an earlier occupant over that text.
local applied = setmetatable({}, { __mode = "k" })
-- The lore reader lays out two copies of one text and computes the page count from
-- the first. Reflow both together, leaving the client's source text available on resize.
local function LayoutBook(reader, text)
	local body, title = reader.bodyText, reader.titleText
	local translatedTitle = applied[reader.title]
	if translatedTitle and translatedTitle.source == title then reader.titleText = translatedTitle.display end
	reader.bodyText = text
	local ok, err = pcall(reader.LayoutText, reader)
	reader.bodyText, reader.titleText = body, title
	if not ok then error(err) end
	if reader.pageGrouping > reader.maxPageGroupings then
		reader.pageGrouping = reader.maxPageGroupings
		reader:UpdatePagingButtons()
	end
	local offset = (reader.pageGrouping - 1) * reader.pageHeight * reader.numPagesPerGrouping
	reader.firstPage:SetVerticalScroll(offset)
	if reader.numPagesPerGrouping > 1 then
		reader.secondPage:SetVerticalScroll(offset + reader.secondPageAdditionalOffset)
	end
end

local function SetDisplay(label, text, context)
	if context == "book" then
		LayoutBook(LORE_READER, text)
		return
	end
	label:SetText(text)
	if context == "subtitle" and ZO_SUBTITLE_MANAGER and ZO_SUBTITLE_MANAGER.messageText == label then
		local background = ZO_SUBTITLE_MANAGER.messageBackground
		if background then background:SetWidth(label:GetTextWidth()) end
	end
end

local function Apply(label, source, display, context)
	if source == display or label:GetText() ~= source or addon.IsSecureUI() then return end
	applied[label] = { source = source, display = display, context = context, revision = T.PlayerNames.revision }
	SetDisplay(label, display, context)
end

-- Long pages are processed a few sentences at a time. Keep the original visible
-- until the entire replacement is ready, and discard work when a row is reused.
local jobs = {}
local IsTooltipLabel
local function TranslatePart(job)
	local label, source = job.label, job.source
	if label:IsHidden() or label:GetText() ~= source then return true end
	if job.context == "tooltip" and not IsTooltipLabel(label) then return true end
	local first = job.cursor
	local breakAt, after, joined = addon.UIBreak(source, first, job.context)
	local last = breakAt and breakAt - 1 or #source
	if not joined and last - first > 320 then
		-- Split after a complete sentence, keeping links and colour spans intact.
		local pos = first
		while pos <= last do
			local nextMark = source:find("[|.!?]", pos)
			if not nextMark or nextMark > last then break end
			if source:sub(nextMark, nextMark) == "|" then
				local span = source:match("^|H.-|h.-|h", nextMark) or source:match("^|[cC].-|r", nextMark)
					or source:match("^|[tT][^|]+|[tT]", nextMark)
				if not span then break end
				pos = nextMark + #span
			elseif nextMark - first >= 160 and source:sub(nextMark + 1, nextMark + 1):find("[ \t]") then
				last, breakAt, after = nextMark, nil, nextMark
				break
			else
				pos = nextMark + 1
			end
		end
	end
	local part = joined or source:sub(first, last)
	job.result[#job.result + 1] = TranslateLine(part, job.context)
	if breakAt then job.result[#job.result + 1] = source:sub(breakAt, after) end
	job.cursor = (after or last) + 1
	if job.cursor > #source then
		Apply(label, source, table.concat(job.result), job.context)
		return true
	end
end

local function IdentityValue(label, source)
	-- Unnamed gamepad rows may carry identity data on their parent. Only
	-- exempt the matching field, not inventory text in the same panel.
	local control = label
	for _ = 1, 2 do
		if not control then break end
		local data = control.data
		if type(data)=="table" and (data.displayName==source or data.characterName==source
			or data.playerName==source or data.onlineId==source or data.onlineID==source
			or data.accountName==source or data.gamertag==source) then return true end
		control = control:GetParent()
	end
end

local function UpdateLabel(label, context)
	local source = label:GetText()
	local previous = applied[label]
	if type(source)~="string" then return end
	if IdentityValue(label, source) then applied[label]=nil; return end
	if previous and previous.display == source then
		if IdentityValue(label, previous.source) then
			applied[label] = nil
			SetDisplay(label, previous.source, context)
			return
		end
		if previous.revision == T.PlayerNames.revision then return end
		previous.revision = T.PlayerNames.revision
		-- The game may identify a player after the tooltip was measured.
		-- Only revisit affected rows and never overwrite a recycled label.
		if T.PlayerNames.Mask(previous.source, "ui", function() return "" end) == previous.source then return end
		source = previous.source
		SetDisplay(label, source, context)
	end
	applied[label] = nil
	if #source > 16384 or not source:find("[A-Za-z]") or not T.IsValidUTF8(source) then return end
	if #source > 512 then
		for _, job in ipairs(jobs) do
			if job.label == label and job.source == source then return end
		end
		if #jobs < 12 then
			jobs[#jobs + 1] = { label = label, source = source, context = context, cursor = 1, result = {} }
		end
		return
	end
	-- A tooltip may use a single colour for several paragraphs. Preserve the
	-- outer colour without handing a partial formatting tag to the line parser.
	local open, body, close = source:match("^(|[cC]%x%x%x%x%x%x)([^|]+)(|r)$")
	local role = context
	if context == "tooltip" then
		local name = T.Lower(label:GetName() or "")
		if name:find("equipmentslot",1,true) or name:find("equipslot",1,true) or name:find("armorslot",1,true) then
			role = "equipmentSlot"
		end
	end
	local text, cursor, rows = body or source, 1, {}
	while cursor <= #text do
		local at, after, joined = addon.UIBreak(text, cursor, role)
		local line = joined or text:sub(cursor, at and at-1 or #text)
		if line ~= "" then rows[#rows+1] = TranslateLine(line, role) end
		if not at then break end
		rows[#rows+1] = text:sub(at, after)
		cursor = after+1
	end
	local display = table.concat(rows)
	if open then display = open .. display .. close end
	Apply(label, source, display, context)
end

local function RestoreLabel(label, entry)
	if label:GetText() == entry.display then SetDisplay(label, entry.source, entry.context) end
end

function addon:ClearUITranslations()
	-- Do not restore even a previous label while ESO is protecting the scene.
	if self.IsSecureUI() then
		cache, slots, nextSlot, jobs = {}, {}, 1, {}
		local pending = self.name .. "UIRestore"
		EVENT_MANAGER:UnregisterForUpdate(pending)
		EVENT_MANAGER:RegisterForUpdate(pending, 250, function()
			if self.IsSecureUI() then return end
			EVENT_MANAGER:UnregisterForUpdate(pending)
			self:ClearUITranslations()
		end)
		return
	end
	for label, entry in pairs(applied) do
		pcall(RestoreLabel, label, entry)
		applied[label] = nil
	end
	cache, slots, nextSlot, jobs = {}, {}, 1, {}
end

-- Start at known content panels, never at the whole HUD. In particular,
-- ZO_HUDTrackers also contains non-quest activities, and the right-hand product
-- description is a separate tooltip, not a child of the market grid.
local roots, tooltipRoots = {}, {}
local function AddRoots(context, names)
	for _, name in ipairs(names) do
		roots[#roots + 1] = { name = name, context = context }
		if context == "tooltip" then tooltipRoots[name] = true end
	end
end
AddRoots("crown", {
	"ZO_GamepadMarket", "ZO_GamepadMarket_BundleContents", "ZO_GamepadMarket_ProductListScene",
	"ZO_KeyboardCrownStore_TopLevel",
})
AddRoots("tooltip", {
	"ZO_GamepadTooltipTopLevel", "ZO_GamepadDialogTooltipTopLevel",
	"GameTooltipTopLevel", "ItemTooltipTopLevel", "PopupTooltipTopLevel", "InformationTooltipTopLevel",
	"ComparativeTooltip1TopLevel", "ComparativeTooltip2TopLevel", "NarrowTooltipTopLevel",
	"AbilityTooltipTopLevel", "AbilityIconTooltipTopLevel", "ComparativeAbilityTooltip1TopLevel",
	"SkillTooltipTopLevel", "ChampionSkillTooltipTopLevel", "AchievementTooltipTopLevel",
	"AntiquityTooltipTopLevel", "KeepUpgradeTooltipTopLevel", "ZO_KeepTooltip", "ZO_AchievementTooltip",
	"ZO_MapLocationTooltipTopLevel", "ZO_MapLocationTooltipTopLevel_Gamepad", "ZO_MapQuestDetailsTooltipTopLevel",
	"ZO_ZoneStoryActivityCompletionTooltip", "ZO_ZoneStoryActivityCompletionListTooltip",
	"SmallKeyMarkupInformationTooltipTopLevel", "ZO_TributeFloatingTooltipsTopLevel_Gamepad",
})
AddRoots("subtitle", { "ZO_Subtitles" })
AddRoots("story", { "ZO_InteractWindow", "ZO_InteractWindow_Gamepad", "ZO_LoreReader" })
AddRoots("quest", {
	"ZO_QuestJournal", "ZO_QuestJournal_GamepadTL", "ZO_FocusedQuestTrackerPanel", "ZO_QuestTracker",
	"ZO_WorldMapQuests", "ZO_WorldMapQuests_Gamepad", "ZO_WorldMapZoneStoryTopLevel_Keyboard",
	"ZO_WorldMapZoneStoryTopLevel_Gamepad", "ZO_WorldMapInfoZoneStoryTopLevel_Gamepad",
})
AddRoots("vendor", { "ZO_StoreWindow", "ZO_BuyBack", "ZO_StoreWindow_Gamepad" })

local function SkipBranch(name, kind)
	-- Some marker add-ons put an unnamed label under a named pin.
	if name:find("PlayerMarker", 1, true) or name:find("PlayerPin", 1, true)
		or name:find("GroupPin", 1, true) or name:find("GroupMemberPin", 1, true)
		or name:find("GroupLeaderPin", 1, true) then return true end
	return kind == CT_EDITBOX or kind == CT_TEXTBUFFER or T.PlayerNames.IsField(name)
		or name:match("GuildName$") or name:match("QuestContainerAssisted$")
end

-- Gamepad menus reuse the same tooltip controls for player notes, add-on
-- descriptions and item details. Check the owning screen even for unnamed rows.
local menuNames = {
	"addonmanager", "addonlist", "addonbrowser", "addonmenu", "addonsettings", "addons", "modbrowser",
	"guildroster", "guildmember", "guildfinder", "guildhub", "guildhome", "guildrank", "guildmanagement",
	"friendslist", "ignorelist", "sociallist", "contacts", "grouplist", "groupfinder", "leaderboard",
}
local function IsMenuName(key)
	for _, token in ipairs(menuNames) do
		if key:find(token, 1, true) then return true end
	end
	return false
end

local lastScene, menuScene, mapScene
local function SceneFlags()
	if not SCENE_MANAGER then return false, false end
	local scene = SCENE_MANAGER.GetCurrentScene and SCENE_MANAGER:GetCurrentScene()
	local name = scene and scene:GetName()
	if not name and SCENE_MANAGER.GetCurrentSceneName then name = SCENE_MANAGER:GetCurrentSceneName() end
	name = name or ""
	if name ~= lastScene then
		local key = T.Lower(name):gsub("[^a-z0-9]", ""):gsub("gamepad", ""):gsub("keyboard", "")
		menuScene = IsMenuName(key) or key:find("addon", 1, true) ~= nil or key == "guilds" or key == "friends"
			or key == "social" or key == "settings" or key == "options"
		mapScene = key:find("worldmap", 1, true) ~= nil
		lastScene = name
	end
	return menuScene, mapScene
end

-- Player, group and leader pins all use AppendUnitName. Its anonymous
-- lines share the map tooltip on gamepad and InformationTooltip on keyboard.
-- Inspect the current pins before the text cache or katakana fallback can
-- turn a character name such as "Iron Sword" into an item name.
local mapTooltips = {
	ZO_MapLocationTooltipTopLevel = true, ZO_MapLocationTooltipTopLevel_Gamepad = true,
}
local sharedTooltips = {
	InformationTooltipTopLevel = true, GameTooltipTopLevel = true, ZO_GamepadTooltipTopLevel = true,
}
local skipMap, skipShared = true, false
local function MapTooltipFlags(onMap)
	onMap = onMap or (ZO_WorldMap_IsWorldMapShowing and ZO_WorldMap_IsWorldMapShowing()) or false
	local manager = ZO_WorldMap_GetPinManager and ZO_WorldMap_GetPinManager()
	local pins = manager and manager.GetFoundTooltipMouseOverPins and manager:GetFoundTooltipMouseOverPins()
	-- The gamepad panel can linger after its pin list is cleared. Protect
	-- ambiguous map panels without suppressing dedicated quest tooltips.
	if not pins or not pins[1] then return true, onMap end
	for _, pin in ipairs(pins) do
		local kind = pin.GetPinType and pin:GetPinType()
		if not kind or kind == MAP_PIN_TYPE_PLAYER or kind == MAP_PIN_TYPE_GROUP
			or kind == MAP_PIN_TYPE_GROUP_LEADER or kind == MAP_PIN_TYPE_PING then
			-- A minimap can also display these pins while the HUD is active.
			local visible = ZO_WorldMap and not ZO_WorldMap:IsHidden()
			return true, onMap or visible or false
		end
	end
	return false, false
end

local function SkipTooltipBranch(name, control)
	if skipMap and mapTooltips[name] then return true end
	if skipShared and (sharedTooltips[name] or (GAMEPAD_TOOLTIPS and control == GAMEPAD_TOOLTIPS.control)) then return true end
	if name == "" then return false end
	return name:match("HeaderContainer$") or IsMenuName(T.Lower(name):gsub("[^a-z0-9]", ""))
end

-- FormatLabel is shared outside the tooltip tree, including detached pooled
-- labels. Only pre-translate labels the normal traversal would reach.
function IsTooltipLabel(label)
	local control = label
	while control and control ~= GuiRoot do
		local name = control:GetName() or ""
		if SkipBranch(name, control:GetType()) or SkipTooltipBranch(name, control) then return false end
		if tooltipRoots[name] or (GAMEPAD_TOOLTIPS and control == GAMEPAD_TOOLTIPS.control) then return true end
		control = control:GetParent()
	end
	return false
end

-- Keyboard vendor rows have a Name child. Gamepad rows pair Label with Price.
-- Other labels in the same window include tabs, balances and inventory filters.
local function IsVendorItem(label, name)
	if name:match("StoreEntrySlot%d+Name$") or name:match("VendorItemEntryTemplate%d+Label$") then return true end
	local row = label:GetParent()
	if not row then return false end
	if name:match("Label$") and row:GetNamedChild("Price") then return row:GetNamedChild("Label") == label end
	return name:match("Name$") and row:GetNamedChild("SellPriceText") and row:GetNamedChild("Name") == label
end

local stack, rootIndex, nextPass = {}, 1, 0
local function Visit(control, context)
	if not control or control:IsHidden() then return end
	local kind = control:GetType()
	local name = control:GetName() or ""
	if SkipBranch(name, kind) then return end
	-- The shared top level also holds unrelated gamepad screen headers.
	if context == "tooltip" and SkipTooltipBranch(name, control) then return end
	if kind == CT_LABEL then
		if context == "vendor" then
			if not IsVendorItem(control, name) then return end
			context = "shop"
		elseif context == "story" then
			if name:find("^ZO_InteractWindow") and name:find("Title$") then context = "name" end
			if LORE_READER and LORE_READER.firstPage and LORE_READER.secondPage then
				if control == LORE_READER.secondPage.body then return end
				if control == LORE_READER.firstPage.body and not LORE_READER.useOverrideImage then context = "book" end
			end
		end
		UpdateLabel(control, context)
	elseif kind == CT_BUTTON and context == "crown" then
		local label = control:GetLabelControl()
		if label then UpdateLabel(label, context) end
	end
	local count = control:GetNumChildren()
	if count > 0 then stack[#stack + 1] = { control = control, index = 1, count = count, context = context } end
end

-- Other currencies can reuse the Crown Store grid with a different template.
local function IsCrownGrid()
	local template = ZO_GAMEPAD_MARKET and ZO_GAMEPAD_MARKET.marketTemplate
	return not template or not ZO_GAMEPAD_MARKET_TEMPLATES or template == ZO_GAMEPAD_MARKET_TEMPLATES.CROWN_STORE
end

local skipTooltips = false
local function VisitRoot(root)
	if root.context == "tooltip" and skipTooltips then return end
	if root.context == "crown" and root.name:find("^ZO_GamepadMarket") and not IsCrownGrid() then return end
	local control = _G[root.name]
	if not control then
		if root.name == "ZO_GamepadTooltipTopLevel" and GAMEPAD_TOOLTIPS then control = GAMEPAD_TOOLTIPS.control end
		if root.name == "ZO_GamepadMarket" and ZO_GAMEPAD_MARKET then control = ZO_GAMEPAD_MARKET.control end
	end
	if not control and WINDOW_MANAGER then control = WINDOW_MANAGER:GetControlByName(root.name, "") end
	Visit(control, root.context)
end

local function VisitChild(frame, index)
	Visit(frame.control:GetChild(index), frame.context)
end

local function ProtectedTooltip(label, entry)
	if entry.context ~= "tooltip" then return false end
	if skipTooltips then return true end
	local ok, allowed = pcall(IsTooltipLabel, label)
	return not ok or not allowed
end

local function UpdateTooltipPolicy()
	local ok, blocked, onMap = pcall(SceneFlags)
	if not ok then blocked = true end
	local readable, map, shared = pcall(MapTooltipFlags, onMap)
	if not readable then map, shared = true, onMap or false end
	if skipTooltips ~= blocked or skipMap ~= map or skipShared ~= shared then
		skipTooltips, skipMap, skipShared = blocked, map, shared
		-- A pin can change while the scene stays open. Invalidate the
		-- traversal cursor and work for just the newly protected labels.
		stack, rootIndex, nextPass = {}, 1, 0
		for i = #jobs, 1, -1 do
			if ProtectedTooltip(jobs[i].label, jobs[i]) then table.remove(jobs, i) end
		end
		for label, entry in pairs(applied) do
			if ProtectedTooltip(label, entry) then
				pcall(RestoreLabel, label, entry)
				applied[label] = nil
			end
		end
	end
	return skipTooltips
end

local suspended = false
local function Scan()
	local now = GetGameTimeMilliseconds()
	if addon.IsSecureUI() then
		if not suspended then
			stack, rootIndex, nextPass, jobs = {}, 1, 0, {}
			suspended = true
		end
		pcall(addon.ObserveCrown, now)
		return
	end
	if suspended then
		addon.EndCrownVisit(false)
		suspended = false
	end
	UpdateTooltipPolicy()
	for i = 1, 4 do
		if #jobs == 0 then break end
		local ok, finished = pcall(TranslatePart, jobs[1])
		if not ok or finished then table.remove(jobs, 1) end
		if GetGameTimeMilliseconds() - now >= 2 then return end
	end
	if now < nextPass then return end
	-- Keep a cursor between frames, so wide lists never monopolize an update.
	for i = 1, 160 do
		local frame = stack[#stack]
		if not frame then
			if rootIndex > #roots then rootIndex, nextPass = 1, now + 250; return end
			pcall(VisitRoot, roots[rootIndex])
			rootIndex = rootIndex + 1
		elseif frame.index > frame.count then
			stack[#stack] = nil
		else
			local index = frame.index
			frame.index = index + 1
			-- Console controls can refuse access, or disappear between slices.
			pcall(VisitChild, frame, index)
		end
		if GetGameTimeMilliseconds() - now >= 2 then return end
	end
end

-- Read the actual rendered subtitle on the next frame. ESO may omit the speaker
-- on consecutive lines. An event burst always renders the latest visible text.
local updateName = addon.name .. "UIScan"
local subtitleUpdate = addon.name .. "UISubtitle"
local function OnSubtitle()
	EVENT_MANAGER:UnregisterForUpdate(subtitleUpdate)
	EVENT_MANAGER:RegisterForUpdate(subtitleUpdate, 0, function()
		EVENT_MANAGER:UnregisterForUpdate(subtitleUpdate)
		local label = ZO_SUBTITLE_MANAGER and ZO_SUBTITLE_MANAGER.messageText or ZO_SubtitlesText
		if addon.sv.translateUI and label and not addon.IsSecureUI() then pcall(UpdateLabel, label, "subtitle") end
	end)
end

-- Translate styled tooltip lines before ESO measures them. Older pooled controls
-- can retain a previously copied FormatLabel method and are covered by the scan.
local tooltipHooked = false
local function FormatTooltip(label)
	if not UpdateTooltipPolicy() and IsTooltipLabel(label) then UpdateLabel(label, "tooltip") end
end
local function OnTooltipLabel(_, label)
	if addon.sv.translateUI and label and not addon.IsSecureUI() then pcall(FormatTooltip, label) end
end

-- Gamepad product tiles are pooled. Update their visible title when ESO binds
-- the product. Leave the product data, price and narration text untouched.
local marketHooked = false
local function TranslateProductTitle(product)
	if not IsCrownGrid() then return end
	local tile = product.control
	local name = tile:GetName() or ""
	if name:find("^ZO_GamepadMarketZO_Gamepad_MarketProductTemplate")
		or name:find("^ZO_GamepadMarket_BundleContents") then
		UpdateLabel(tile.title or tile:GetNamedChild("Title"), "crown")
	end
end

local function OnProductTitle(product)
	if addon.sv.translateUI and not addon.IsSecureUI() then pcall(TranslateProductTitle, product) end
end

function addon:SetUITranslation(enabled)
	self.sv.translateUI = enabled == true
	EVENT_MANAGER:UnregisterForUpdate(updateName)
	EVENT_MANAGER:UnregisterForUpdate(subtitleUpdate)
	if EVENT_SHOW_SUBTITLE then EVENT_MANAGER:UnregisterForEvent(updateName, EVENT_SHOW_SUBTITLE) end
	stack, rootIndex, nextPass = {}, 1, 0
	if self.sv.translateUI then
		EVENT_MANAGER:RegisterForUpdate(updateName, 50, Scan)
		if EVENT_SHOW_SUBTITLE then EVENT_MANAGER:RegisterForEvent(updateName, EVENT_SHOW_SUBTITLE, OnSubtitle) end
		-- Some console builds only expose the controls. Named-root scans work
		-- independently of both optional hooks, including for previously built tiles.
		if not marketHooked and SecurePostHook and ZO_LargeSingleMarketProduct_Base then
			marketHooked = pcall(SecurePostHook, ZO_LargeSingleMarketProduct_Base, "SetTitle", OnProductTitle)
		end
		if not tooltipHooked and SecurePostHook and ZO_TooltipStyledObject then
			tooltipHooked = pcall(SecurePostHook, ZO_TooltipStyledObject, "FormatLabel", OnTooltipLabel)
		end
	else
		self.EndCrownVisit(true)
		self:ClearUITranslations()
	end
end
