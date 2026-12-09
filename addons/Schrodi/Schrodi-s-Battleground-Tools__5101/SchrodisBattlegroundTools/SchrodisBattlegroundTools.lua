SchrodisBattlegroundTools = {}
local sbt = SchrodisBattlegroundTools
sbt.name = "SchrodisBattlegroundTools"
sbt.title = "Schrodi's Battleground Tools"
sbt.version = "2.3.0"
sbt.queues = {}
sbt.rows = {}
sbt.vars = {}

-- "Auto requeue": deliberately not saved, off after every /reloadui or relog.
sbt.requeueAutomatically = false

-- Better Scoreboard (M0R) and its fork Miracle's Better Scoreboard rebuild the battlegrounds
-- scoreboard themselves. With either one enabled, this addon doesn't touch the scoreboard at
-- all (no hooks installed, its scoreboard settings greyed out) and keeps everything else.
-- Checked once at load: the add-on list's enabled flags are known by then.
local SBT_SCOREBOARD_ADDON_NAMES = { BetterScoreboard = true, MiraclesBetterScoreboard = true }

local function sbt_findScoreboardAddon()
	local manager = GetAddOnManager()
	for i = 1, manager:GetNumAddOns() do
		local name, title, _, _, enabled = manager:GetAddOnInfo(i)
		if enabled and name ~= sbt.name then
			local plainTitle = zo_strgsub(zo_strgsub(title or "", "|c%x%x%x%x%x%x", ""), "|r", "")
			if SBT_SCOREBOARD_ADDON_NAMES[name] or zo_plainstrfind(zo_strlower(plainTitle), "better scoreboard") then
				return plainTitle ~= "" and plainTitle or name
			end
		end
	end
end

sbt.scoreboardAddon = sbt_findScoreboardAddon() -- title of the add-on in charge of the scoreboard, or nil

local SBT_DEFAULTS = {
	selectedQueues = {},
}

-- Account-wide preferences. Colors are 0-1 RGBA tables (LibAddonMenu's colorpicker format).
local defaultAccountSettings = {
	lastSelectedBattlegroundMode = nil,
	saveVanillaBattlegroundMode = true,
	nameDisplayMode = "default",
	showQuickQueueButtons = true,
	replaceBattlegroundsPanel = true,
	queueTimerInTracker = true,
	veterancyScrollToUnclaimed = true,
	bankCurrencyByZone = true,
	showMaxHealth = false,
	statsDisplay = "columns", -- damage / healing / damage taken: "off", "legacy", "legacyStaggered" or "columns"
	showDamageTaken = true,
	competitiveColor = { r = 0xC5 / 255, g = 0x96 / 255, b = 0x15 / 255, a = 1 },
	standardColor = { r = 0x00 / 255, g = 0xAA / 255, b = 0x00 / 255, a = 1 },
	eventColor = { r = 0xA9 / 255, g = 0x70 / 255, b = 0xFF / 255, a = 1 },
	healColor = { r = 1, g = 0.85, b = 0, a = 1 },
	damageColor = { r = 1, g = 1, b = 1, a = 1 },
	damageTakenColor = { r = 1, g = 0.45, b = 0.45, a = 1 },
	maxHealthColor = { r = 0.5, g = 0.9, b = 0.5, a = 1 },
}

-------------------------------------------------------------------------------------------------
--  Scoreboard layout: fit big lobbies  --
-------------------------------------------------------------------------------------------------
-- Height: the base game caps the team list at ZO_BATTLEGROUND_SCOREBOARD_PANEL_CONTAINER_MAX_HEIGHT
-- (3 x 4-player panels), which is too short for 9v9 or 6v6v6 (18 rows at 40px each) and leaves a
-- scrollbar. Instead the cap follows the screen height (never below the base cap), and if the
-- lobby still doesn't fit with the normal row spacing, the gap between rows (and the panel's top
-- padding) shrinks just enough for everyone to fit.

-- Room left for everything around the team list (header 90 + padding 60, the keyboard background's
-- decorative overhang 186, keybind strip): with this, a 1080-high GuiRoot gives exactly the base
-- game's own cap (680), and only taller UIs get a taller window.
local SBT_SCOREBOARD_SCREEN_RESERVE = 400
local SBT_ROUNDS_RESERVE = ZO_BATTLEGROUND_SCOREBOARD_PANEL_CONTAINER_MAX_HEIGHT - ZO_BATTLEGROUND_SCOREBOARD_PANEL_CONTAINER_MAX_HEIGHT_WITH_ROUNDS
local SBT_DEFAULT_TEAM_SIZE = 4 -- base GetPanelHeight uses a fixed 220px panel up to this size
local SBT_MIN_ROW_GAP = 2
local SBT_MIN_INITIAL_OFFSET = 8
local SBT_LIST_PADDING = 5 -- base adds this so the list isn't right against the scroll limits

-- nil = base layout (normal spacing). Otherwise { gap = px between rows, initialOffset = px above
-- the first row }. Recomputed at the start of every scoreboard UpdateAll.
sbt.rowLayout = nil

local function sbt_getRowHeight()
	if IsInGamepadPreferredMode() then
		return ZO_BATTLEGROUND_SCOREBOARD_PLAYER_ROW_HEIGHT_GAMEPAD
	end
	return ZO_BATTLEGROUND_SCOREBOARD_PLAYER_ROW_HEIGHT_KEYBOARD
end

local function sbt_getMaxContainerHeight(hasRounds)
	local baseMax = hasRounds and ZO_BATTLEGROUND_SCOREBOARD_PANEL_CONTAINER_MAX_HEIGHT_WITH_ROUNDS or ZO_BATTLEGROUND_SCOREBOARD_PANEL_CONTAINER_MAX_HEIGHT
	local screenMax = GuiRoot:GetHeight() - SBT_SCOREBOARD_SCREEN_RESERVE - (hasRounds and SBT_ROUNDS_RESERVE or 0)
	return zo_max(baseMax, screenMax)
end

local function sbt_getTotalPanelsHeight(numTeams, panelHeight)
	return panelHeight * numTeams + ZO_BATTLEGROUND_SCOREBOARD_PANEL_OFFSET_Y * (numTeams - 1) + SBT_LIST_PADDING
end

local function sbt_computeRowLayout(fragment)
	sbt.rowLayout = nil

	local battlegroundId = fragment.currentBattlegroundId
	if not battlegroundId or battlegroundId == 0 then return end

	local teamSize = GetBattlegroundTeamSize(battlegroundId)
	local numTeams = GetBattlegroundNumTeams(battlegroundId)
	if teamSize <= SBT_DEFAULT_TEAM_SIZE or numTeams < 1 then return end

	local maxHeight = sbt_getMaxContainerHeight(DoesBattlegroundHaveRounds(battlegroundId))
	local rowHeight = sbt_getRowHeight()
	local gap = ZO_BATTLEGROUND_SCOREBOARD_PLAYER_ROW_OFFSET_Y
	local initialOffset = ZO_BATTLEGROUND_SCOREBOARD_PLAYER_ROW_INITIAL_OFFSET_Y

	local function fits(rowGap, offset)
		return sbt_getTotalPanelsHeight(numTeams, teamSize * (rowHeight + rowGap) + offset) <= maxHeight
	end
	if fits(gap, initialOffset) then return end -- base spacing already fits, nothing to change

	local function largestGap(offset)
		local available = maxHeight - SBT_LIST_PADDING - ZO_BATTLEGROUND_SCOREBOARD_PANEL_OFFSET_Y * (numTeams - 1) - numTeams * offset
		return zo_floor(available / (numTeams * teamSize)) - rowHeight
	end

	local newGap = largestGap(initialOffset)
	if newGap < SBT_MIN_ROW_GAP then
		initialOffset = SBT_MIN_INITIAL_OFFSET
		newGap = largestGap(initialOffset)
	end
	-- Still too tall even with no gap at all: keep it at 0 and let the base scrollbar handle the rest.
	sbt.rowLayout = { gap = zo_clamp(newGap, 0, gap), initialOffset = initialOffset }
end

local function sbt_isCompactRowLayout()
	return sbt.rowLayout ~= nil and sbt.rowLayout.gap < ZO_BATTLEGROUND_SCOREBOARD_PLAYER_ROW_OFFSET_Y
end

-- Team panel height / row anchoring with sbt.rowLayout applied. GetPanelHeight is a plain function
-- (called as ZO_Battleground_Scoreboard_Team_Panel_Object.GetPanelHeight(teamSize) and as
-- self.GetPanelHeight(teamSize)), so it's replaced on the class rather than hooked.
-- None of the scoreboard hooks below are installed when another add-on runs the scoreboard.
if not sbt.scoreboardAddon then
local baseGetPanelHeight = ZO_Battleground_Scoreboard_Team_Panel_Object.GetPanelHeight
ZO_Battleground_Scoreboard_Team_Panel_Object.GetPanelHeight = function(teamSize)
	local layout = sbt.rowLayout
	if not layout or teamSize <= SBT_DEFAULT_TEAM_SIZE then
		return baseGetPanelHeight(teamSize)
	end
	return teamSize * (sbt_getRowHeight() + layout.gap) + layout.initialOffset
end

local baseTeamPanelUpdateAnchors = ZO_Battleground_Scoreboard_Team_Panel_Object.UpdateAnchors
function ZO_Battleground_Scoreboard_Team_Panel_Object:UpdateAnchors()
	local layout = sbt.rowLayout
	if not layout or self.teamSize <= SBT_DEFAULT_TEAM_SIZE then
		return baseTeamPanelUpdateAnchors(self)
	end

	local previousControl
	for _, playerRow in ipairs(self.sortedPlayerRows) do
		local control = playerRow.control
		control:ClearAnchors()
		if previousControl then
			control:SetAnchor(TOPLEFT, previousControl, BOTTOMLEFT, 0, layout.gap)
		else
			control:SetAnchor(TOPLEFT, self.control, TOPLEFT, self.initialPlayerRowOffsetX, layout.initialOffset)
		end
		previousControl = control
	end
end
end

-- Mirrors the container/background sizing at the top of the base UpdateAll, but with
-- sbt_getMaxContainerHeight instead of the base fixed cap (the panel heights themselves already
-- come from the replaced GetPanelHeight above).
local BACKGROUND_DEFAULT_OFFSET_X = 0
local BACKGROUND_DEFAULT_OFFSET_X_GAMEPAD = -10
local BACKGROUND_DEFAULT_OFFSET_Y = -20
local BACKGROUND_ROUNDS_OFFSET_Y_KEYBOARD = -60
local BACKGROUND_ROUNDS_OFFSET_Y_GAMEPAD = -117

local function sbt_applyScoreboardHeight(fragment)
	local battlegroundId = fragment.currentBattlegroundId
	if not battlegroundId or battlegroundId == 0 then return end

	local hasRounds = DoesBattlegroundHaveRounds(battlegroundId)
	local numTeams = GetBattlegroundNumTeams(battlegroundId)
	local teamSize = GetBattlegroundTeamSize(battlegroundId)
	local totalHeight = sbt_getTotalPanelsHeight(numTeams, ZO_Battleground_Scoreboard_Team_Panel_Object.GetPanelHeight(teamSize))
	local maxHeight = sbt_getMaxContainerHeight(hasRounds)
	-- Within the base's own 5px padding of the cap: show it all rather than scroll 5px (4v4v4).
	local containerHeight = (totalHeight <= maxHeight + SBT_LIST_PADDING) and totalHeight or maxHeight
	fragment.panelContainer:SetHeight(containerHeight)

	fragment.backgroundsContainer:SetHeight(containerHeight + ZO_BATTLEGROUND_SCOREBOARD_HEADER_HEIGHT + ZO_BATTLEGROUND_SCOREBOARD_PADDING_HEIGHT * 2)
	fragment.backgroundsContainer:ClearAnchors()
	local isGamepad = IsInGamepadPreferredMode()
	local offsetY = BACKGROUND_DEFAULT_OFFSET_Y
	if hasRounds and containerHeight >= maxHeight then
		offsetY = isGamepad and BACKGROUND_ROUNDS_OFFSET_Y_GAMEPAD or BACKGROUND_ROUNDS_OFFSET_Y_KEYBOARD
	end
	local offsetX = isGamepad and BACKGROUND_DEFAULT_OFFSET_X_GAMEPAD or BACKGROUND_DEFAULT_OFFSET_X
	fragment.backgroundsContainer:SetAnchor(CENTER, nil, CENTER, offsetX, offsetY)
end

if not sbt.scoreboardAddon then
	ZO_PreHook(BATTLEGROUND_SCOREBOARD_FRAGMENT, "UpdateAll", function(self)
		sbt_computeRowLayout(self)
	end)
end

-------------------------------------------------------------------------------------------------
--  Scoreboard rows: class icon, damage, healing, damage taken, one name  --
-------------------------------------------------------------------------------------------------
-- Every player row gets a class icon left of the name, and damage done, healing done and damage
-- taken in the game's own three columns after Assists (since 12.1.5 the game has Damage, Heals
-- and a game-type score: flags captured / flag carry time / damage taken). Damage shields granted
-- would have fit too, but the server leaves that score at 0 in battlegrounds. The class icon is
-- created once per row control (the game pools them) and refreshed whenever the game refreshes the row itself: the scoreboard redraws every
-- row after each update, and each row knows its own scoreboard entry, so nothing has to be
-- matched up by name.

-- Which name the row shows ("Player name display" setting).
local SBT_NAME_FORMATS = {
	default = function(characterName, displayName) return ZO_ShouldPreferUserId() and displayName or characterName end,
	userid = function(characterName, displayName) return displayName end,
	charname = function(characterName, displayName) return characterName end,
	userid_charname = function(characterName, displayName) return zo_strformat("<<1>> (<<2>>)", displayName, characterName) end,
	charname_userid = function(characterName, displayName) return zo_strformat("<<1>> (<<2>>)", characterName, displayName) end,
}

local function sbt_formatPlayerName(data)
	local format = SBT_NAME_FORMATS[sbt.accountVars.nameDisplayMode] or SBT_NAME_FORMATS.default
	return format(zo_strformat(SI_PLAYER_NAME, data.characterName), zo_strformat(SI_PLAYER_NAME, data.displayName))
end

-- 12345 -> "12k": the column is narrow, thousands are precise enough to compare players.
local function sbt_formatThousands(value)
	return zo_floor((value or 0) / 1000) .. "k"
end

-- Max health of a player in the match. The scoreboard doesn't have it, so: your team is your
-- group in a battleground, and the game always knows a group member's health. An enemy's is
-- only known while they're under your reticle; the last value seen then is kept until the next
-- loading screen. Returns the value and whether it's current.
local sbt_enemyMaxHealth = {}

local function sbt_rememberReticleHealth()
	if not (sbt.accountVars.showMaxHealth and IsActiveWorldBattleground() and IsUnitPlayer("reticleover")) then return end
	local _, maxHealth = GetUnitPower("reticleover", COMBAT_MECHANIC_FLAGS_HEALTH)
	local displayName = GetUnitDisplayName("reticleover")
	if displayName and displayName ~= "" and maxHealth and maxHealth > 0 then
		sbt_enemyMaxHealth[displayName] = maxHealth
	end
end

local function sbt_getMaxHealth(displayName)
	local unitTag
	if displayName == GetDisplayName() then
		unitTag = "player"
	else
		for i = 1, GetGroupSize() do
			local groupTag = GetGroupUnitTagByIndex(i)
			if groupTag and GetUnitDisplayName(groupTag) == displayName then
				unitTag = groupTag
				break
			end
		end
	end
	if unitTag then
		local _, maxHealth = GetUnitPower(unitTag, COMBAT_MECHANIC_FLAGS_HEALTH)
		if maxHealth and maxHealth > 0 then return maxHealth, true end
	end
	return sbt_enemyMaxHealth[displayName], false
end

local SBT_STALE_HEALTH_ALPHA = 0.55 -- an enemy's value from the last time they were targeted

-- Damage done, healing done and damage taken for the round the
-- scoreboard is showing, or the whole match when it shows the totals (same choice the game makes
-- for its own score columns).
local function sbt_getStats(entryIndex)
	local scoreboard = BATTLEGROUND_SCOREBOARD_FRAGMENT
	local getScore, roundIndex
	if scoreboard:ShouldShowAggregateScores() then
		getScore, roundIndex = GetBattlegroundCumulativeScoreForScoreboardEntryByType, GetCurrentBattlegroundRoundIndex()
	else
		getScore, roundIndex = GetScoreboardEntryScoreByType, scoreboard.viewedRound
	end
	return getScore(entryIndex, SCORE_TRACKER_TYPE_DAMAGE_DONE, roundIndex), getScore(entryIndex, SCORE_TRACKER_TYPE_HEALING_DONE, roundIndex),
		getScore(entryIndex, SCORE_TRACKER_TYPE_DAMAGE_TAKEN, roundIndex)
end

local function sbt_setColor(control, color)
	control:SetColor(color.r, color.g, color.b, color.a)
end

-- Damage done / healing done / damage taken ("Damage, healing and damage taken" setting, applied
-- after a reload so nothing has to be put back mid-session):
-- - "columns": in the game's own Damage, Heals and game-type columns after Assists (the
--   game-type one shows flags or flag carry time in the game, damage taken here).
-- - "legacy": damage, healing and damage taken stacked, smaller, right of the medal score
--   (where this addon showed damage and healing before 2.2.0). The game's three columns are cut
--   from the window.
-- - "legacyStaggered": damage above healing (as before 2.2.0) and damage taken right of the
--   pair, between their lines.
-- - "off": the game's own three columns, untouched.
-- Either way the numbers are this addon's own labels: the game's cells use the big K/D/A font
-- and reset it themselves, so they're hidden instead. Compact rows (big lobbies, see
-- sbt.rowLayout) use a smaller font.
local SBT_STATS_FONT = "ZoFontGame"
local SBT_STATS_FONT_COMPACT = "ZoFontGameSmall"
local SBT_HIDDEN_BASE_CELLS = { "damageLabel", "healsLabel", "gameTypeScoreLabel" }
-- Legacy layouts per row style (rows are 30 high with 10 between them; compact rows have less,
-- down to none): font, offset from the medal score's right edge (its 80 wide cell centers the
-- number, so a 4-digit score ends about 18 before it), and each number's vertical offset.
-- Stacked: three lines, small. Staggered: the pre-2.2.0 pair, a size smaller and moved left, and
-- damage taken at a fixed spot (takenX from where the pair starts) right of it, so it lines up
-- from row to row; room for 5-character numbers ("1166k") in the pair and before Kills.
local SBT_LEGACY_LAYOUTS = {
	legacy = {
		normal = { font = "ZoFontGameSmall", offsetX = 15, damageY = -11, healY = 1, takenY = 13, pairDamageY = -5, pairHealY = 7 },
		compact = { font = "$(BOLD_FONT)|11|soft-shadow-thin", offsetX = 15, damageY = -8, healY = 1, takenY = 10, pairDamageY = -4, pairHealY = 5 },
	},
	legacyStaggered = {
		normal = { font = "$(MEDIUM_FONT)|16|soft-shadow-thin", offsetX = -9, damageY = -9, healY = 9, takenY = 0, takenX = 38 },
		compact = { font = "ZoFontGameSmall", offsetX = -9, damageY = -8, healY = 8, takenY = 0, takenX = 33 },
	},
}
-- Legacy window: without the game's Damage, Heals and game-type columns (the header got 50
-- wider for each of the last two in 12.1.5; each row loses the columns plus their padding).
local SBT_LEGACY_REMOVED_WINDOW_WIDTH = 150
-- Separate columns: the medal score column is narrower, so Kills isn't so far from the score
-- (the game leaves about 110 between a 4-digit score and K, 60 between K and D). The header
-- loses it on its right; rows give half to the name (it stays centered under the header) and
-- the rest comes off the gap before Kills.
local SBT_COLUMNS_REMOVED_MEDAL_WIDTH = 50
local SBT_LEGACY_REMOVED_ROW_WIDTH = ZO_BATTLEGROUND_SCOREBOARD_HEADER_DAMAGE_WIDTH + ZO_BATTLEGROUND_SCOREBOARD_HEADER_HEALS_WIDTH
	+ ZO_BATTLEGROUND_SCOREBOARD_HEADER_GAME_TYPE_WIDTH + 3 * ZO_BATTLEGROUND_SCOREBOARD_HEADER_DOUBLE_PADDING

-- The mode for this session (see sbt_onLoaded), "columns" until the settings are loaded.
local function sbt_getStatsMode()
	return sbt.statsMode or "columns"
end

local function sbt_isLegacyMode(mode)
	return mode == "legacy" or mode == "legacyStaggered"
end

-- "Show damage taken" for this session (see sbt_onLoaded), on until the settings are loaded.
-- Off: no damage taken anywhere; in the columns layout the game gets its game-type column back
-- (flags), and stacked legacy centers the remaining two lines.
local function sbt_showsDamageTaken()
	return sbt.showDamageTaken ~= false
end

local function sbt_layoutStats(rowObject, stats)
	local mode = sbt_getStatsMode()
	local compact = sbt_isCompactRowLayout()
	local key = mode .. (compact and "/compact" or "")
	if stats.layoutKey == key then return end
	stats.layoutKey = key

	local font = compact and SBT_STATS_FONT_COMPACT or SBT_STATS_FONT
	for _, name in ipairs({ "damage", "heal", "taken", "health" }) do
		stats[name]:SetFont(font)
	end
	local showTaken = sbt_showsDamageTaken()
	for _, name in ipairs({ "damage", "heal", "taken" }) do
		stats[name]:SetHidden(mode == "off" or (name == "taken" and not showTaken))
		stats[name]:ClearAnchors()
		stats[name]:SetTransformOffsetY(0)
	end
	if mode == "columns" then
		-- Narrower medal score column (see SBT_COLUMNS_REMOVED_MEDAL_WIDTH): the medal score is
		-- anchored after the name, Kills after the medal score.
		local half = SBT_COLUMNS_REMOVED_MEDAL_WIDTH / 2
		rowObject.nameLabel:SetWidth(ZO_BATTLEGROUND_SCOREBOARD_PLAYER_ROW_USER_ID_WIDTH - half)
		rowObject.killsLabel:ClearAnchors()
		rowObject.killsLabel:SetAnchor(LEFT, rowObject.medalScoreLabel, RIGHT, ZO_BATTLEGROUND_SCOREBOARD_PLAYER_ROW_MEDALS_OFFSET_X - half, 0)
		-- Same columns as the game's cells: after Assists, each its width, centered.
		local previous = rowObject.assistsLabel
		for _, column in ipairs({
			{ "damage", ZO_BATTLEGROUND_SCOREBOARD_HEADER_DAMAGE_WIDTH },
			{ "heal", ZO_BATTLEGROUND_SCOREBOARD_HEADER_HEALS_WIDTH },
			{ "taken", ZO_BATTLEGROUND_SCOREBOARD_HEADER_GAME_TYPE_WIDTH },
		}) do
			local label = stats[column[1]]
			label:SetWidth(column[2])
			label:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
			label:SetAnchor(LEFT, previous, RIGHT, ZO_BATTLEGROUND_SCOREBOARD_HEADER_DOUBLE_PADDING, 0)
			previous = label
		end
	elseif sbt_isLegacyMode(mode) then
		local style = SBT_LEGACY_LAYOUTS[mode][compact and "compact" or "normal"]
		local offsetsY = { damage = style.damageY, heal = style.healY, taken = style.takenY }
		if not showTaken and style.pairDamageY then
			offsetsY.damage, offsetsY.heal = style.pairDamageY, style.pairHealY
		end
		for name, offsetY in pairs(offsetsY) do
			local label = stats[name]
			label:SetFont(style.font)
			label:SetDimensions(0, 0) -- size to the text
			label:SetHorizontalAlignment(TEXT_ALIGN_LEFT)
			local offsetX = style.offsetX + (name == "taken" and style.takenX or 0)
			label:SetAnchor(LEFT, rowObject.medalScoreLabel, RIGHT, offsetX, 0)
			-- A transform offset, not an anchor offset: the row sizes itself to its children, and
			-- anchor offsets made rows taller.
			label:SetTransformOffsetY(offsetY)
		end
	end
end

local function sbt_refreshRow(rowObject)
	local stats = rowObject.sbtStats
	if not stats then return end

	local mode = sbt_getStatsMode()
	if mode ~= "off" then
		-- The game shows its own cells again on every refresh. Without damage taken, the columns
		-- layout leaves the game its game-type cell.
		local keepGameType = mode == "columns" and not sbt_showsDamageTaken()
		for _, key in ipairs(SBT_HIDDEN_BASE_CELLS) do
			if not (keepGameType and key == "gameTypeScoreLabel") then
				rowObject[key]:SetHidden(true)
			end
		end
	end
	if sbt_isLegacyMode(mode) then
		rowObject.control:SetWidth(ZO_BATTLEGROUND_SCOREBOARD_PLAYER_ROW_WIDTH - SBT_LEGACY_REMOVED_ROW_WIDTH)
	elseif mode == "columns" then
		rowObject.control:SetWidth(ZO_BATTLEGROUND_SCOREBOARD_PLAYER_ROW_WIDTH - SBT_COLUMNS_REMOVED_MEDAL_WIDTH)
	end
	sbt_layoutStats(rowObject, stats)
	local showHealth = sbt.accountVars.showMaxHealth
	stats.health:SetHidden(not showHealth)

	local data = rowObject.data
	if not data or data.isPlaceholderEntry then -- empty slot in a battleground that isn't full yet
		rowObject.nameLabel:SetText("")
		stats.classIcon:SetHidden(true)
		stats.damage:SetText("")
		stats.heal:SetText("")
		stats.taken:SetText("")
		stats.health:SetText("")
		return
	end

	rowObject.nameLabel:SetText(sbt_formatPlayerName(data))

	local classIcon = ZO_GetGamepadClassIcon(GetScoreboardEntryClassId(data.entryIndex))
	stats.classIcon:SetTexture(classIcon or "")
	stats.classIcon:SetHidden(classIcon == nil)

	if mode ~= "off" then
		local damage, healing, taken = sbt_getStats(data.entryIndex)
		stats.damage:SetText(sbt_formatThousands(damage))
		stats.heal:SetText(sbt_formatThousands(healing))
		stats.taken:SetText(sbt_formatThousands(taken))
		-- Colors come from the settings, so they're set on every refresh to follow changes live.
		sbt_setColor(stats.damage, sbt.accountVars.damageColor)
		sbt_setColor(stats.heal, sbt.accountVars.healColor)
		sbt_setColor(stats.taken, sbt.accountVars.damageTakenColor)
	end

	if showHealth then
		local maxHealth, isCurrent = sbt_getMaxHealth(data.displayName)
		stats.health:SetText(maxHealth and sbt_formatThousands(maxHealth) or "")
		local c = sbt.accountVars.maxHealthColor
		stats.health:SetColor(c.r, c.g, c.b, isCurrent and c.a or c.a * SBT_STALE_HEALTH_ALPHA)
	end
end

local SBT_CLASS_ICON_SIZE = 24
local SBT_CLASS_ICON_GAP = 2 -- class icon to name
local SBT_HEALTH_WIDTH = 40
local SBT_HEALTH_GAP = 4 -- max health to class icon

local function sbt_addRowControls(rowObject, control)
	-- The row's own height before anything is added: the extra controls are taller than a compact
	-- row and would otherwise make every row (and a full lobby) taller.
	local rowHeight = control:GetHeight()
	local name = control:GetName()

	-- Placed by sbt_layoutStats, once the stats mode is known.
	local stats = {}
	stats.damage = CreateControl(name .. "SbtDamage", control, CT_LABEL)
	stats.heal = CreateControl(name .. "SbtHealing", control, CT_LABEL)
	stats.taken = CreateControl(name .. "SbtDamageTaken", control, CT_LABEL)
	stats.classIcon = CreateControl(name .. "SbtClass", control, CT_TEXTURE)
	stats.classIcon:SetDimensions(SBT_CLASS_ICON_SIZE, SBT_CLASS_ICON_SIZE)
	stats.classIcon:SetAnchor(RIGHT, rowObject.nameLabel, LEFT, -SBT_CLASS_ICON_GAP, 0)
	stats.classIcon:SetDrawLevel(6)
	-- Max Health sits in the free space left of the class icon, between the team's score and
	-- the player's name, right-aligned against the icon.
	stats.health = CreateControl(name .. "SbtMaxHealth", control, CT_LABEL)
	stats.health:SetWidth(SBT_HEALTH_WIDTH)
	stats.health:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
	stats.health:SetAnchor(RIGHT, stats.classIcon, LEFT, -SBT_HEALTH_GAP, 0)
	rowObject.sbtStats = stats

	-- Exact numbers on hover (the row shows them rounded to thousands).
	local highlight = control:GetNamedChild("Highlight")
	ZO_PostHookHandler(highlight, "OnMouseEnter", function()
		local data = rowObject.data
		if not data or data.isPlaceholderEntry then return end
		local damage, healing, taken = sbt_getStats(data.entryIndex)
		local text = string.format("%s: %s\n%s: %s",
			GetString(SI_BATTLEGROUND_SCOREBOARD_HEADER_DAMAGE_NARRATION), ZO_CommaDelimitNumber(damage or 0),
			GetString(SI_BATTLEGROUND_SCOREBOARD_HEADER_HEALS_NARRATION), ZO_CommaDelimitNumber(healing or 0))
		if sbt_showsDamageTaken() then
			text = string.format("%s\n%s: %s", text,
				GetString(SI_BATTLEGROUND_SCOREBOARD_HEADER_DAMAGE_TAKEN_NARRATION), ZO_CommaDelimitNumber(taken or 0))
		end
		if sbt.accountVars.showMaxHealth then
			local maxHealth, isCurrent = sbt_getMaxHealth(data.displayName)
			text = text .. "\nMax Health: " .. (maxHealth and (ZO_CommaDelimitNumber(maxHealth) .. (isCurrent and "" or " (last seen under your reticle)")) or "not seen yet")
		end
		ZO_Tooltips_ShowTextTooltip(control, RIGHT, text)
	end)
	ZO_PostHookHandler(highlight, "OnMouseExit", ZO_Tooltips_HideTextTooltip)

	if rowHeight and rowHeight > 0 then control:SetHeight(rowHeight) end
end

-- Window width without `removed` (see SBT_LEGACY_REMOVED_* and SBT_COLUMNS_REMOVED_*).
-- Re-applied after every UpdateAll, which the game also runs after a keyboard/gamepad switch,
-- when it re-applies its own widths.
local function sbt_applyWindowWidth(fragment, removed)
	fragment.headers:SetWidth(ZO_BATTLEGROUND_SCOREBOARD_HEADER_WIDTH - removed)
	local divider = fragment.headers:GetNamedChild("Divider")
	if divider then
		divider:SetWidth(ZO_BATTLEGROUND_SCOREBOARD_HEADER_DIVIDER_WIDTH - removed)
	end
	fragment.backgroundsContainer:SetWidth(ZO_BATTLEGROUND_SCOREBOARD_BACKGROUND_WIDTH - removed)
	fragment.keyboardBackground:SetWidth(ZO_BATTLEGROUND_SCOREBOARD_BACKGROUND_WIDTH_KEYBOARD - removed)
	fragment.panelContainer:SetWidth(ZO_BATTLEGROUND_SCOREBOARD_PANEL_CONTAINER_WIDTH - removed)
	local teamBgWidth = IsInGamepadPreferredMode() and ZO_BATTLEGROUND_SCOREBOARD_TEAM_WIDTH_GAMEPAD or ZO_BATTLEGROUND_SCOREBOARD_TEAM_WIDTH_KEYBOARD
	for _, teamPanel in pairs(fragment.teamPanels) do
		teamPanel.control:SetWidth(ZO_BATTLEGROUND_SCOREBOARD_PANEL_WIDTH - removed)
		teamPanel.bgControl:SetWidth(teamBgWidth - removed)
	end
end

-- Column headers. "columns": the game's own Damage/Heals icons (LFG role icons) and the tank's
-- shield over damage taken in place of the game-type icon, tinted like their numbers, a bit
-- smaller than the game's and centered on the K/D/A text line. Legacy: the three headers are
-- hidden and the medal score's tooltip says what the stack next to it is. Every header, K/D/A
-- included, shows its full name on hover (the game's own, translated, strings). "off" leaves the
-- game's three headers alone.
local SBT_HEADER_ICON_TAKEN = "EsoUI/Art/LFG/LFG_tank_down_64.dds"
local SBT_HEALTH_TOOLTIP = "Max Health\n\nThe player's maximum health. Your team's is always current. An enemy's only refreshes "
	.. "while they're under your reticle; until then it shows the value from the last time (dimmed), or nothing."
local SBT_HEADER_ICON_SIZE = 24 -- the game's are 32, a bit much over the smaller numbers
-- Centered on the text line they sat 2px below its baseline (measured on a screenshot); this
-- lines their bottoms up with K/D/A.
local SBT_HEADER_ICON_OFFSET_Y = -2
local SBT_HEADER_TOOLTIPS = {
	{ "Kills", SI_BATTLEGROUND_SCOREBOARD_HEADER_KILLS_NARRATION },
	{ "Deaths", SI_BATTLEGROUND_SCOREBOARD_HEADER_DEATHS_NARRATION },
	{ "Assists", SI_BATTLEGROUND_SCOREBOARD_HEADER_ASSISTS_NARRATION },
}
local SBT_HEADER_TOOLTIPS_BY_MODE = {
	columns = {
		{ "Damage", SI_BATTLEGROUND_SCOREBOARD_HEADER_DAMAGE_NARRATION },
		{ "Heals", SI_BATTLEGROUND_SCOREBOARD_HEADER_HEALS_NARRATION },
		{ "GameTypeScore", SI_BATTLEGROUND_SCOREBOARD_HEADER_DAMAGE_TAKEN_NARRATION },
	},
	legacy = {
		{ "MedalScore", function()
			local function line(stringId, color)
				return ZO_ColorDef:New(color.r, color.g, color.b):Colorize(GetString(stringId))
			end
			local vars = sbt.accountVars
			local showTaken = sbt_showsDamageTaken()
			local lines = {
				(showTaken and sbt_getStatsMode() == "legacyStaggered") and "Next to the medal score, the first two one above the other, the third right of them:"
					or "Next to the medal score, top to bottom:",
				line(SI_BATTLEGROUND_SCOREBOARD_HEADER_DAMAGE_NARRATION, vars.damageColor),
				line(SI_BATTLEGROUND_SCOREBOARD_HEADER_HEALS_NARRATION, vars.healColor),
			}
			if showTaken then
				table.insert(lines, line(SI_BATTLEGROUND_SCOREBOARD_HEADER_DAMAGE_TAKEN_NARRATION, vars.damageTakenColor))
			end
			return table.concat(lines, "\n")
		end },
	},
	off = {},
}
SBT_HEADER_TOOLTIPS_BY_MODE.legacyStaggered = SBT_HEADER_TOOLTIPS_BY_MODE.legacy

-- text: a string, or a function returning one (for colors from the settings).
local function sbt_setHeaderTooltip(control, text)
	control:SetMouseEnabled(true)
	control:SetHandler("OnMouseEnter", function(self)
		ZO_Tooltips_ShowTextTooltip(self, TOP, type(text) == "function" and text() or text)
	end)
	control:SetHandler("OnMouseExit", ZO_Tooltips_HideTextTooltip)
end

local function sbt_initializeHeaderTooltips(headers)
	local entries = {}
	ZO_CombineNumericallyIndexedTables(entries, SBT_HEADER_TOOLTIPS, SBT_HEADER_TOOLTIPS_BY_MODE[sbt_getStatsMode()])
	for _, entry in ipairs(entries) do
		-- Without damage taken the game-type header is the game's again (the game's own tooltip-less one).
		if entry[1] == "GameTypeScore" and not sbt_showsDamageTaken() then break end
		local header = headers:GetNamedChild(entry[1])
		local text = entry[2]
		text = type(text) == "number" and GetString(text) or text
		local icon = header:GetNamedChild("Icon")
		if icon then
			-- Damage/Heals/game-type headers are containers with the icon inside, and the icon
			-- itself didn't get the mouse. An invisible spot over it does: a direct child of the
			-- headers, like K/D/A, created after the game's headers so it's on top, column-wide,
			-- and anchored to the icon, so it follows it wherever the icon is moved to.
			local spot = CreateControl("SBT_HeaderTooltip" .. entry[1], headers, CT_CONTROL)
			spot:SetDimensions(header:GetWidth(), SBT_HEADER_ICON_SIZE)
			spot:SetAnchor(CENTER, icon, CENTER, 0, 0)
			spot:SetDrawLevel(icon:GetDrawLevel() + 1)
			sbt_setHeaderTooltip(spot, text)
		else
			sbt_setHeaderTooltip(header, text)
		end
	end
end

-- The Max Health header: "HP" like K/D/A, over the column left of the names (the header's
-- UserId sits right above the rows' names, so the same offsets line it up).
local function sbt_createHealthHeader(headers)
	local header = CreateControl("SBT_HeaderMaxHealth", headers, CT_LABEL)
	header:SetText("HP")
	header:SetWidth(SBT_HEALTH_WIDTH)
	header:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
	header:SetAnchor(RIGHT, headers:GetNamedChild("UserId"), LEFT, -(SBT_CLASS_ICON_GAP + SBT_CLASS_ICON_SIZE + SBT_HEALTH_GAP), 0)
	sbt_setHeaderTooltip(header, SBT_HEALTH_TOOLTIP)
	sbt.healthHeader = header
end

-- Smaller than the game's, centered on the K/D/A text line (the game pins them to the top).
local function sbt_styleHeaderIcon(headers, icon, color)
	icon:SetDimensions(SBT_HEADER_ICON_SIZE, SBT_HEADER_ICON_SIZE)
	icon:ClearAnchors()
	icon:SetAnchor(CENTER, icon:GetParent(), CENTER, 0, 0, ANCHOR_CONSTRAINS_X)
	icon:SetAnchor(CENTER, headers:GetNamedChild("Assists"), CENTER, 0, SBT_HEADER_ICON_OFFSET_Y, ANCHOR_CONSTRAINS_Y)
	sbt_setColor(icon, color)
end

local function sbt_applyStatHeaders(fragment)
	-- The game can update the scoreboard during login, before this addon has its saved settings
	-- (and the colors); the next update (at the latest when the scoreboard opens) does it.
	if not sbt.accountVars then return end
	local headers = fragment.headers
	if not sbt.headerTooltipsAdded then
		sbt_initializeHeaderTooltips(headers)
		sbt_createHealthHeader(headers)
		sbt.headerTooltipsAdded = true
	end
	sbt.healthHeader:SetHidden(not sbt.accountVars.showMaxHealth)
	-- Same look as K/D/A, which the game sets per keyboard/gamepad style.
	local kills = headers:GetNamedChild("Kills")
	sbt.healthHeader:SetFont(kills:GetFont())
	sbt.healthHeader:SetColor(kills:GetColor())

	local mode = sbt_getStatsMode()
	local damageIcon = headers:GetNamedChild("Damage"):GetNamedChild("Icon")
	local healIcon = headers:GetNamedChild("Heals"):GetNamedChild("Icon")
	local takenIcon = headers:GetNamedChild("GameTypeScore"):GetNamedChild("Icon")
	-- The game sets its own icons and sizes again whenever it re-applies its header templates.
	if mode == "columns" then
		headers:GetNamedChild("MedalScore"):SetWidth(ZO_BATTLEGROUND_SCOREBOARD_HEADER_MEDALS_WIDTH - SBT_COLUMNS_REMOVED_MEDAL_WIDTH)
		sbt_applyWindowWidth(fragment, SBT_COLUMNS_REMOVED_MEDAL_WIDTH)
		sbt_styleHeaderIcon(headers, damageIcon, sbt.accountVars.damageColor)
		sbt_styleHeaderIcon(headers, healIcon, sbt.accountVars.healColor)
		if sbt_showsDamageTaken() then
			takenIcon:SetTexture(SBT_HEADER_ICON_TAKEN)
			sbt_styleHeaderIcon(headers, takenIcon, sbt.accountVars.damageTakenColor)
		end
	elseif sbt_isLegacyMode(mode) then
		headers:GetNamedChild("Damage"):SetHidden(true)
		headers:GetNamedChild("Heals"):SetHidden(true)
		headers:GetNamedChild("GameTypeScore"):SetHidden(true)
		sbt_applyWindowWidth(fragment, SBT_LEGACY_REMOVED_WINDOW_WIDTH)
	end
end

if not sbt.scoreboardAddon then
	ZO_PostHook(ZO_Battleground_Scoreboard_Player_Row_Object, "Initialize", sbt_addRowControls)
	ZO_PostHook(ZO_Battleground_Scoreboard_Player_Row_Object, "UpdateRow", sbt_refreshRow)

	-- Headers and window size: after the game's UpdateAll (which also runs after a
	-- keyboard/gamepad switch, when the game re-applies its own templates). While hidden, UpdateAll
	-- only marks itself dirty.
	ZO_PostHook(BATTLEGROUND_SCOREBOARD_FRAGMENT, "UpdateAll", function(scoreboard)
		sbt_applyStatHeaders(scoreboard)
		if scoreboard:IsShowing() then
			sbt_applyScoreboardHeight(scoreboard)
		end
	end)
end

-------------------------------------------------------------------------------------------------
--  Built-in Battlegrounds screen: remember the selected mode  --
-------------------------------------------------------------------------------------------------
-- For when the built-in Battlegrounds screen is used (panel not replaced): its mode dropdown
-- forgets the choice on every reload. A choice clicked in the dropdown is saved, and put back
-- whenever the screen rebuilds its filters while it's showing. Hooked once the screen exists
-- (EVENT_PLAYER_ACTIVATED); the setting is checked inside the hooks, so it applies right away.
local function sbt_rememberBattlegroundMode()
	local finder = BATTLEGROUND_FINDER_KEYBOARD
	if sbt.modeHooksInstalled or not (finder and finder.filterComboBox) then return end
	sbt.modeHooksInstalled = true
	local modes = finder.filterComboBox

	ZO_PostHook(modes, "SelectItem", function(comboBox, item)
		-- Only the player's own pick: the dropdown is open. Refreshes select with it closed.
		if item and sbt.accountVars.saveVanillaBattlegroundMode and comboBox:IsDropdownVisible() then
			sbt.accountVars.lastSelectedBattlegroundMode = item.name
		end
	end)

	ZO_PostHook(finder, "RefreshFilters", function()
		local wanted = sbt.accountVars.saveVanillaBattlegroundMode and sbt.accountVars.lastSelectedBattlegroundMode
		if not wanted or not finder.fragment:IsShowing() then return end
		local selected = modes:GetSelectedItemData()
		if selected and selected.name == wanted then return end
		for _, item in ipairs(modes.m_sortedItems) do
			if item.name == wanted then
				modes:SelectItem(item)
				return
			end
		end
	end)
end


-------------------------------------------------------------------------------------------------
--  Group & Activity Finder: multi-queue panel  --
-------------------------------------------------------------------------------------------------
-- Lets you queue for several battleground types at once, like the gamepad UI does. Styled to
-- match the game's own activity-finder lists: real checkboxes with a hover highlight, and a
-- Join Queue / View Veterancy button pair at the bottom, both sharing the same content-area
-- anchors as the built-in category panels so everything lines up with them.


-- The battleground queues on offer: the "sets" (e.g. "4v4 Competitive - Solo") of every bracket
-- the character isn't level-locked out of, as long as they're active (event queues come and go).
local SBT_BATTLEGROUND_ACTIVITIES = {
	LFG_ACTIVITY_BATTLE_GROUND_LOW_LEVEL,
	LFG_ACTIVITY_BATTLE_GROUND_NON_CHAMPION,
	LFG_ACTIVITY_BATTLE_GROUND_CHAMPION,
}

function sbt.collectQueues()
	sbt.queues = {}
	for _, activityType in ipairs(SBT_BATTLEGROUND_ACTIVITIES) do
		if not ZO_ActivityFinderTemplate_Shared:GetLevelLockInfoByActivity(activityType) then
			for _, location in ipairs(ZO_ACTIVITY_FINDER_ROOT_MANAGER:GetLocationsData(activityType)) do
				if location:GetEntryType() == ZO_ACTIVITY_FINDER_LOCATION_ENTRY_TYPE.SET and location:IsActive() then
					sbt.queues[#sbt.queues + 1] = location
				end
			end
		end
	end
end


local SBT_ROW_HEIGHT = 30

-- Quick-queue grouping key: the queue's own name with the words "Solo"/"Group" (and whatever
-- separator/brackets they leave behind) taken out, e.g. "4v4 Competitive - Solo" and "4v4
-- Competitive - Group" -> "4v4 Competitive", "Big Team Battles (Solo)" -> "Big Team Battles".
-- Every queue sharing a key goes under one "<key>" button. Purely name-based on purpose: the
-- line-up changes with events (weeklies, holiday queues, new formats like 9v9 without any team
-- size in the name), and the name is the one thing every variant reliably shares. A queue
-- without a Solo/Group word just gets its own button.
local SBT_QUEUE_VARIANT_WORDS = { solo = true, group = true }

local function sbt_getQuickQueueKey(rawName)
	local key = rawName:gsub("%a+", function(word)
		if SBT_QUEUE_VARIANT_WORDS[word:lower()] then return "" end
	end)
	key = key:gsub("%(%s*%)", ""):gsub("%[%s*%]", "")
	key = key:gsub("%s+", " ")
	key = key:gsub("^[%s%-:/|,]+", ""):gsub("[%s%-:/|,]+$", "")
	if key == "" then return rawName end
	return key
end

-- Colors the qualifier part of a queue's display name (all three colors configurable in the
-- settings): "Competitive" gold, "Standard" green, matching how these read in-game. Any other
-- queue is an event one (weekly/weekend formats, holiday queues), whose name has no such word:
-- its name is purple, except a leading team size ("8v8") and the Solo/Group part, which stay in
-- the row label's own color like they do for the other queues.
local function sbt_colorHex(c)
	return string.format("%02X%02X%02X", math.floor(c.r * 255 + 0.5), math.floor(c.g * 255 + 0.5), math.floor(c.b * 255 + 0.5))
end

local function sbt_colorizeLocationName(rawName)
	if rawName:find("Competitive", 1, true) then
		return (rawName:gsub("Competitive", "|c" .. sbt_colorHex(sbt.accountVars.competitiveColor) .. "Competitive|r"))
	end
	if rawName:find("Standard", 1, true) then
		return (rawName:gsub("Standard", "|c" .. sbt_colorHex(sbt.accountVars.standardColor) .. "Standard|r"))
	end
	local eventHex = sbt_colorHex(sbt.accountVars.eventColor)
	local name = sbt_getQuickQueueKey(rawName):gsub("^%d+v%d+[v%d]*%s+", "")
	local first, last = rawName:find(name, 1, true)
	if not first then return "|c" .. eventHex .. rawName .. "|r" end
	return rawName:sub(1, first - 1) .. "|c" .. eventHex .. name .. "|r" .. rawName:sub(last + 1)
end

-- Created on demand, reused across rebuilds (named controls can't be destroyed), so this only
-- grows to the most buttons ever needed in one session.
sbt.quickQueueButtons = {}
local SBT_QUICK_QUEUE_MAX_BUTTONS = 6
local SBT_QUICK_QUEUE_PER_ROW = 2
local SBT_QUICK_QUEUE_MIN_WIDTH = 200 -- same as Join Queue / View Veterancy
local SBT_QUICK_QUEUE_TEXT_PADDING = 40
local SBT_QUICK_QUEUE_GAP_X = 30 -- same gap as Join Queue / View Veterancy
local SBT_QUICK_QUEUE_MIN_GAP_X = 10 -- a wider button may eat into the gap down to this
local SBT_QUICK_QUEUE_GAP_Y = 10
-- Centers of Join Queue / View Veterancy, from the middle of the button row below.
local SBT_QUICK_QUEUE_COLUMN_X = (SBT_QUICK_QUEUE_MIN_WIDTH + SBT_QUICK_QUEUE_GAP_X) / 2

-- Just the enabled/disabled visual state of the checklist checkboxes -- never touches selections,
-- so unlike sbt.refreshVisibleState's full resync, this is safe to call from broad status-change
-- listeners even when our own panel isn't the one currently open (e.g. the player queued from the
-- built-in Battlegrounds tab instead of ours -- same underlying locations/selections, so that
-- fires our callbacks too, and we still want our own checkboxes to reflect it without touching
-- whatever they selected over there).
-- A queue can be picked when the group fits it and the game hasn't locked it (not the group
-- leader, a group member below the level requirement, Group Finder in use, ...). Locked queues
-- can't be selected in the game either, so their checkbox is disabled instead of looking ticked
-- while nothing is actually selected.
local function sbt_isSelectable(location, groupSize)
	return groupSize <= location.maxGroupSize and not location:IsLocked()
end

-- Our ticked checkboxes (sbt.vars.selectedQueues) are what Join Queue queues for. The game keeps
-- its own copy of the selection and clears it on its own now and then (e.g. whenever the Group
-- Menu re-selects the Battlegrounds entry, or a group change refreshes the queue data), so it's
-- written again from ours right before queueing, rather than trusted to still match.
function sbt.applySelections()
	if IsCurrentlySearchingForGroup() then return end
	local groupSize = GetGroupSize()
	ZO_ACTIVITY_FINDER_ROOT_MANAGER:ClearSelections()
	for _, data in ipairs(sbt.rows) do
		local location = data.location
		if sbt.vars.selectedQueues[location.rawName] and sbt_isSelectable(location, groupSize) then
			ZO_ACTIVITY_FINDER_ROOT_MANAGER:SetLocationSelected(location, true)
		end
	end
end

-- Why none of these queues can be picked right now (the game's own lock reason, e.g. "You can't
-- queue while carrying more than 50 Tel Var Stones" in Imperial City), or nil when at least one of
-- them can. Used to grey out the queue buttons with that reason as their tooltip, instead of
-- letting them through to the game's unhelpful "select at least one queue" error.
local function sbt_getLocationLockReason(location, groupSize)
	local lockReason = location:IsLocked() and location:GetLockReasonText() or ""
	-- The game's Tel Var reason says "You cannot queue here while holding ..."; on our buttons
	-- "here" reads as if it were about the button, so it goes (English client only, the other
	-- languages keep the game's text as is).
	lockReason = lockReason:gsub("^You cannot queue here ", "You cannot queue ")
	if lockReason ~= "" then
		return lockReason
	elseif groupSize > location.maxGroupSize then
		return GetString(SI_LFG_LOCK_REASON_GROUP_TOO_LARGE)
	end
end

local function sbt_getUnavailableReason(quickQueueKey)
	local groupSize = GetGroupSize()
	local reason
	for _, data in ipairs(sbt.rows) do
		local location = data.location
		if not quickQueueKey or sbt_getQuickQueueKey(location.rawName) == quickQueueKey then
			if sbt_isSelectable(location, groupSize) then
				return nil
			end
			reason = reason or sbt_getLocationLockReason(location, groupSize)
		end
	end
	return reason or GetString(SI_ACTIVITY_FINDER_ACTIVITY_DISABLED)
end

function sbt.showDisabledReasonTooltip(control)
	local reason = control.sbtDisabledReason
	if reason and reason ~= "" then
		InitializeTooltip(InformationTooltip, control, BOTTOM, 0, -5)
		SetTooltipText(InformationTooltip, reason)
	end
end

-- Queue rows: the lock reason for a queue that can't be picked, like the built-in list shows.
function sbt.showRowTooltip(row)
	local location = row.sbtLocation
	if not location then return end
	local groupSize = GetGroupSize()
	row.sbtDisabledReason = not sbt_isSelectable(location, groupSize) and sbt_getLocationLockReason(location, groupSize) or nil
	sbt.showDisabledReasonTooltip(row)
end

function sbt.hideDisabledReasonTooltip()
	ClearTooltip(InformationTooltip)
end

local function sbt_isAnyQueueTicked()
	local groupSize = GetGroupSize()
	for _, data in ipairs(sbt.rows) do
		local location = data.location
		if sbt.vars.selectedQueues[location.rawName] and sbt_isSelectable(location, groupSize) then
			return true
		end
	end
	return false
end

function sbt.refreshRowEnabledState()
	local groupSize = GetGroupSize()
	-- Matches vanilla's own filter checkboxes (zo_activityfindertemplate_keyboard.lua
	-- InitializeNavigationList/TreeEntrySetup: "control.enabled = not isLocked and not
	-- IsCurrentlySearchingForGroup()") -- locked while actively searching/queued/mid ready check.
	-- Deliberately NOT gated on sbt.queueCooldownEndMs: the decline/timeout cooldown by itself
	-- must leave these clickable, only being actually in queue does not.
	local isSearching = IsCurrentlySearchingForGroup()
	for _, data in ipairs(sbt.rows) do
		local location = data.location
		local checkbox = data.control:GetNamedChild("Check")
		if isSearching or not sbt_isSelectable(location, groupSize) then
			ZO_CheckButton_Disable(checkbox)
		else
			ZO_CheckButton_Enable(checkbox)
		end
	end
end

-- Join Queue is enabled only when at least one queue is ticked, we're not already
-- searching/queued, and the Group Finder isn't in use -- the same conditions the built-in Join
-- Queue button uses (zo_activityfindertemplate_keyboard.lua RefreshButtons:
-- isJoinButtonEnabled), plus our own post-ready-check cooldown on top of that. The quick-queue
-- buttons don't need a queue already ticked (they tick their own), but they're just as unable to
-- do anything during those other conditions, so they grey out right along with Join Queue.
function sbt.refreshQueueButtonState()
	sbt.refreshRowEnabledState()

	local isCooldownActive = sbt.queueCooldownEndMs ~= nil
	local isCurrentlyInQueue = ZO_ACTIVITY_FINDER_ROOT_MANAGER:GetIsCurrentlyInQueue()
	local isGroupFinderInUse = ZO_GroupFinder_IsGroupFinderInUse()

	-- A quick-queue button also greys out when none of its own queues can be picked (e.g. all
	-- locked in Imperial City while carrying Tel Var), with the reason as its tooltip.
	local isQuickQueueEnabled = not (isCooldownActive or isCurrentlyInQueue or isGroupFinderInUse)
	for _, button in ipairs(sbt.quickQueueButtons) do
		local reason = button.quickQueueKey and sbt_getUnavailableReason(button.quickQueueKey)
		button.sbtDisabledReason = reason
		button:SetEnabled(isQuickQueueEnabled and not reason)
	end

	-- Join Queue: a tooltip only when no queue at all can be picked; "nothing ticked" needs no explanation.
	SBT_QueueButton.sbtDisabledReason = sbt_getUnavailableReason(nil)

	if isCooldownActive then
		SBT_QueueButton:SetEnabled(false)
		return
	end

	local isJoinButtonEnabled = sbt_isAnyQueueTicked() and not isCurrentlyInQueue and not isGroupFinderInUse
	SBT_QueueButton:SetEnabled(isJoinButtonEnabled)
end

-- Shows the saved ticks on the checkboxes, writes them to the game's selection and refreshes which
-- checkboxes/buttons are usable. Run when the panel opens and when the queue list changes while
-- it's open.
function sbt.refreshVisibleState()
	for _, data in ipairs(sbt.rows) do
		local checkbox = data.control:GetNamedChild("Check")
		ZO_CheckButton_SetCheckState(checkbox, sbt.vars.selectedQueues[data.location.rawName] and true or false)
	end
	-- While queued the game's selection is what you're queued for: left alone (the game
	-- refuses changes then anyway), checkboxes locked like the built-in list does.
	sbt.applySelections()
	sbt.refreshQueueButtonState()
end

-- Rebuilds the checkbox rows from the current sbt.queues (see sbt.collectQueues -- a live query,
-- not a fixed list). Called once at startup and again whenever the game's own activity finder
-- data changes, so a queue that unlocks, gets added (e.g. a weekly), or disappears mid-session
-- shows up here without needing a /reloadui, the same as the built-in Battlegrounds tab.
-- ZO_ControlPool (not a plain CreateControlFromVirtual loop) is what makes rebuilding safe to
-- call more than once: ReleaseAllObjects() hides and reclaims the previous rows instead of
-- leaking a fresh set of named controls on every refresh.
function sbt.rebuildRows()
	sbt.rowPool:ReleaseAllObjects()
	sbt.rows = {}

	local last = SBT_PanelList

	for i, location in ipairs(sbt.queues) do
		local row = sbt.rowPool:AcquireObject()
		local checkbox = row:GetNamedChild("Check")
		row:GetNamedChild("Name"):SetText(sbt_colorizeLocationName(location.rawName))

		sbt.rows[i] = { control = row, location = location }
		row.sbtLocation = location

		row:SetAnchor(TOPLEFT, last, i == 1 and TOPLEFT or BOTTOMLEFT, 0, 0)
		last = row

		ZO_CheckButton_SetCheckState(checkbox, false)

		local queueName = location.rawName
		ZO_CheckButton_SetToggleFunction(checkbox, function(control, checked)
			-- Through the root manager (not location:SetSelected) so its selection count stays
			-- right for anything else reading it, e.g. the built-in panel.
			ZO_ACTIVITY_FINDER_ROOT_MANAGER:SetLocationSelected(location, checked)
			if checked then
				sbt.vars.selectedQueues[queueName] = true
			else
				sbt.vars.selectedQueues[queueName] = nil
			end
			sbt.refreshQueueButtonState()
		end)
	end

	SBT_PanelList:SetDimensions(360, math.max(#sbt.queues, 1) * SBT_ROW_HEIGHT)

	sbt.rebuildQuickQueueButtons()

	-- The panel might already be open when the queue list changes (e.g. a weekly queue turning
	-- on while you're sitting on this tab) -- re-sync the fresh rows immediately instead of
	-- waiting for the tab to be reopened.
	if not SBT_Panel:IsHidden() then
		sbt.refreshVisibleState()
	end
end

-- Rebuilds the "<name>" shortcut buttons above Join Queue / View Veterancy from the current
-- sbt.queues, same live data sbt.rebuildRows uses -- one button per quick-queue key (see
-- sbt_getQuickQueueKey), in the order the queues are listed, so whatever the game offers right now
-- (e.g. "4v4 Competitive" + "Big Team Battles", plus any event queue) gets a button without a
-- /reloadui. Laid out SBT_QUICK_QUEUE_PER_ROW per row, extra rows stacking upward from Join
-- Queue. Each button is centered over Join Queue or View Veterancy (a lone button in the last
-- row over the middle). A label too long for the usual width (e.g. a long event queue name)
-- makes its button wider on both sides, so it stays centered over its column; only if a row's
-- two buttons would then get too close are both moved apart, by the same amount.
local function sbt_getQuickQueueButton(index)
	local button = sbt.quickQueueButtons[index]
	if not button then
		button = CreateControlFromVirtual("SBT_QuickQueueButton" .. index, SBT_PanelQuickQueueContainer, "SBT_QuickQueueButtonTemplate")
		sbt.quickQueueButtons[index] = button
	end
	return button
end

function sbt.rebuildQuickQueueButtons()
	for _, button in ipairs(sbt.quickQueueButtons) do
		button:SetHidden(true)
		button.quickQueueKey = nil
	end
	if not sbt.accountVars.showQuickQueueButtons then return end

	local keys = {}
	local seen = {}
	for _, location in ipairs(sbt.queues) do
		local key = sbt_getQuickQueueKey(location.rawName)
		if not seen[key] then
			seen[key] = true
			keys[#keys + 1] = key
			if #keys == SBT_QUICK_QUEUE_MAX_BUTTONS then break end
		end
	end
	if #keys == 0 then return end

	-- Label + width first, so every row can be centered on the widest one.
	local buttons = {}
	for i, key in ipairs(keys) do
		local button = sbt_getQuickQueueButton(i)
		button:SetText(key)
		button.quickQueueKey = key
		local label = button:GetLabelControl()
		local textWidth = label and label:GetTextWidth() or 0
		button:SetWidth(zo_max(SBT_QUICK_QUEUE_MIN_WIDTH, textWidth + SBT_QUICK_QUEUE_TEXT_PADDING))
		button:SetHidden(false)
		buttons[i] = button
	end

	local rows = {}
	for i, button in ipairs(buttons) do
		local rowIndex = zo_floor((i - 1) / SBT_QUICK_QUEUE_PER_ROW) + 1
		rows[rowIndex] = rows[rowIndex] or {}
		table.insert(rows[rowIndex], button)
	end

	-- Anchored to the Join Queue / View Veterancy row itself, so the centers line up with it.
	local bottomY = -SBT_QUICK_QUEUE_GAP_Y
	for rowIndex = #rows, 1, -1 do
		local row = rows[rowIndex]
		local rowHeight = 0
		if #row == 1 then
			row[1]:ClearAnchors()
			row[1]:SetAnchor(BOTTOM, SBT_PanelButtonContainer, TOP, 0, bottomY)
			rowHeight = row[1]:GetHeight()
		else
			local left, right = row[1], row[2]
			local columnX = zo_max(SBT_QUICK_QUEUE_COLUMN_X, (left:GetWidth() + right:GetWidth()) / 4 + SBT_QUICK_QUEUE_MIN_GAP_X / 2)
			left:ClearAnchors()
			left:SetAnchor(BOTTOM, SBT_PanelButtonContainer, TOP, -columnX, bottomY)
			right:ClearAnchors()
			right:SetAnchor(BOTTOM, SBT_PanelButtonContainer, TOP, columnX, bottomY)
			rowHeight = zo_max(left:GetHeight(), right:GetHeight())
		end
		bottomY = bottomY - rowHeight - SBT_QUICK_QUEUE_GAP_Y
	end
end

-- Selects every queue location that shares this quick-queue key (Solo and Group variants alike,
-- per the same grouping sbt.rebuildQuickQueueButtons uses), deselecting everything else, then
-- queues immediately -- one click instead of ticking the boxes by hand. sbt.refreshVisibleState
-- still applies the usual real-party-size gating on top of this, so e.g. the Solo variant isn't
-- selected while you're grouped.
function sbt.quickQueue(quickQueueKey)
	if not quickQueueKey then return end
	for _, data in ipairs(sbt.rows) do
		local location = data.location
		local queueName = location.rawName
		if sbt_getQuickQueueKey(queueName) == quickQueueKey then
			sbt.vars.selectedQueues[queueName] = true
		else
			sbt.vars.selectedQueues[queueName] = nil
		end
	end

	sbt.refreshVisibleState()
	sbt.joinQueue()
end

function sbt.createPanel()
	local fragment = ZO_FadeSceneFragment:New(SBT_Panel)

	-- Veterancy rank display (icon + rank + name + XP bar), same object the built-in
	-- Battlegrounds screen uses for its own VeterancyRank control.
	sbt.veterancyRankObject = ZO_VeterancyRank:New(SBT_PanelVeterancyRank)
	ZO_VETERANCY_MANAGER:RegisterCallback("OnVeterancyRankProgressed", function()
		sbt.veterancyRankObject:Refresh()
	end)

	SBT_PanelOpenSettings:SetHidden(sbt.settingsPanel == nil)

	sbt.rowPool = ZO_ControlPool:New("SBT_Row", SBT_PanelList, "SBT_Row")
	sbt.rebuildRows()

	-- Bonus rewards (sbt.refreshBonusInfo), under the queue list. ("Requeue automatically" is
	-- the clickable "Auto requeue: On/Off" line in the Finder's status block, see
	-- sbt_getAutoRequeueLabel.)
	local bonus = CreateControl("SBT_PanelBonus", SBT_Panel, CT_CONTROL)
	bonus:SetAnchor(TOPLEFT, SBT_PanelList, BOTTOMLEFT, 10, 20)
	bonus:SetDimensions(520, 80)
	local function BonusLabel(name, font, anchorTo)
		local label = CreateControl(name, bonus, CT_LABEL)
		label:SetFont(font)
		label:SetColor(ZO_NORMAL_TEXT:UnpackRGBA())
		label:SetWidth(520)
		if anchorTo then
			label:SetAnchor(TOPLEFT, anchorTo, BOTTOMLEFT, 0, 4)
		else
			label:SetAnchor(TOPLEFT, bonus, TOPLEFT, 0, 0)
		end
		return label
	end
	local bonusHeader = BonusLabel("SBT_PanelBonusHeader", "ZoFontWinH4")
	local bonusRewards = BonusLabel("SBT_PanelBonusRewards", "ZoFontGame", bonusHeader)

	-- With Better Scoreboard (or a fork) running the scoreboard, a note on why this addon's
	-- scoreboard features are missing.
	if sbt.scoreboardAddon then
		local notice = BonusLabel("SBT_PanelScoreboardNotice", "ZoFontGameSmall", bonusRewards)
		notice:ClearAnchors()
		notice:SetAnchor(TOPLEFT, bonusRewards, BOTTOMLEFT, 0, 16)
		notice:SetColor(ZO_DISABLED_TEXT:UnpackRGBA())
		notice:SetText(sbt.scoreboardAddon .. " is enabled and runs the battlegrounds scoreboard, so " .. sbt.title .. " leaves the scoreboard to it.")
	end

	fragment:RegisterCallback("StateChange", function(oldState, newState)
		if newState == SCENE_SHOWING then
			SBT_PanelVeterancyRank:SetHidden(not IsVeterancySeasonActive())
			sbt.veterancyRankObject:Refresh()
			sbt.refreshVisibleState()
			sbt.refreshBonusInfo()
		end
	end)

	local queueButton = CreateControlFromVirtual("SBT_QueueButton", SBT_PanelButtonContainer, "SBT_QueueButtonTemplate")
	queueButton:SetAnchor(TOPLEFT)

	local viewVeterancyButton = CreateControlFromVirtual("SBT_ViewVeterancyButton", SBT_PanelButtonContainer, "SBT_ViewVeterancyButtonTemplate")
	-- Same anchor point and 30px gap the built-in Battlegrounds action bar uses between its own
	-- buttons (zo_activityfindertemplate_keyboard.lua RefreshButtons: SetAnchor(TOPLEFT, ..., TOPRIGHT, 30, 0)).
	viewVeterancyButton:SetAnchor(TOPLEFT, queueButton, TOPRIGHT, 30, 0)

	-- Keeps the Join Queue button's enabled state current: selections changing (including from
	-- outside our own panel, e.g. GetIsCurrentlyInQueue/GroupFinder) and entering/leaving the
	-- queue or a ready check both go through these same callbacks in the built-in game.
	ZO_ACTIVITY_FINDER_ROOT_MANAGER:RegisterCallback("OnSelectionsChanged", sbt.refreshQueueButtonState)
	ZO_ACTIVITY_FINDER_ROOT_MANAGER:RegisterCallback("OnActivityFinderStatusUpdate", sbt.refreshQueueButtonState)

	sbt.panelFragment = fragment
	sbt.attachPanel()
end

function sbt.joinQueue()
	if sbt.queueCooldownEndMs then return end -- can't requeue during the post-ready-check-decline/timeout cooldown
	if IsCurrentlySearchingForGroup() then return end
	if not sbt_isAnyQueueTicked() then return end -- e.g. a quick-queue whose queues are all locked

	sbt.applySelections()
	ZO_ACTIVITY_FINDER_ROOT_MANAGER:StartSearch()
end

-- Mirrors the built-in "View Veterancy" button (zo_activityfindertemplate_keyboard.lua).
function sbt.viewVeterancy()
	VETERANCY_KEYBOARD:SetIsFromActivityFinder(true)
	SCENE_MANAGER:Push("VeterancySceneKeyboard")
end

-- Bonus rewards under the queue list. The daily bonus belongs to the activity (all
-- battlegrounds of your level bracket share it), not to one queue, so it's one line for the
-- whole list, worded like the built-in Battlegrounds screen's reward header. Below it, what the
-- reward is (same data the built-in screen lists). The built-in screen's solo bonus (more AP and
-- XP for joining a Group queue alone) isn't shown: it's about Group queues only.
local SBT_BONUS_AVAILABLE_COLOR = "C59615"
local SBT_BONUS_NONE_COLOR = "8F8F8F"

function sbt.refreshBonusInfo()
	local rewardLocation, eligible = nil, false
	for _, location in ipairs(sbt.queues) do
		if location:HasRewardData() then
			if location:IsEligibleForDailyReward() then
				if not eligible then rewardLocation = location end
				eligible = true
			end
			rewardLocation = rewardLocation or location
		end
	end

	if not rewardLocation then
		SBT_PanelBonusHeader:SetText("")
		SBT_PanelBonusRewards:SetText("")
	elseif eligible then
		SBT_PanelBonusHeader:SetText(string.format("|c%s%s|r", SBT_BONUS_AVAILABLE_COLOR, "Daily bonus reward: available"))
	else
		SBT_PanelBonusHeader:SetText(string.format("|c%s%s|r", SBT_BONUS_NONE_COLOR, "Daily bonus reward: already earned today"))
	end

	if rewardLocation then
		local rewardUIDataId, xpReward = rewardLocation:GetRewardData()
		local parts = {}
		if rewardUIDataId and rewardUIDataId ~= 0 then
			for nodeIndex = 1, GetNumLFGActivityRewardUINodes(rewardUIDataId) do
				local displayName, icon = GetLFGActivityRewardUINodeInfo(rewardUIDataId, nodeIndex)
				local text = zo_strformat(SI_ACTIVITY_FINDER_REWARD_NAME_FORMAT, displayName)
				if icon and icon ~= "" then text = zo_iconFormat(icon, 24, 24) .. " " .. text end
				parts[#parts + 1] = text
			end
		end
		if xpReward and xpReward > 0 then
			parts[#parts + 1] = zo_strformat(SI_ACTIVITY_FINDER_REWARD_XP_FORMAT, ZO_CommaDelimitNumber(xpReward))
		end
		local prefix = eligible and "Bonus reward: " or "Standard reward: "
		SBT_PanelBonusRewards:SetText(#parts > 0 and (prefix .. table.concat(parts, ", ")) or "")
	end
end

-- Puts the panel into the Group & Activity Finder: either in place of the built-in
-- Battlegrounds panel (its entry keeps the game's name, icon, position and level lock; only
-- what it opens changes), or as its own "Battleground Queue" entry. Needs both our panel and the
-- built-in Battlegrounds finder, which only exists once the in-game UI is up, so this is tried
-- from both places and only runs once. Switching between the two takes a /reloadui: the menu
-- builds its entries once.
function sbt.attachPanel()
	if sbt.panelAttached or not sbt.panelFragment then return end

	if sbt.accountVars.replaceBattlegroundsPanel then
		local finder = BATTLEGROUND_FINDER_KEYBOARD
		if not (finder and finder.categoryData and finder.fragment) then return end -- not up yet
		local battlegroundsFragment = finder.fragment
		finder.categoryData.categoryFragment = sbt.panelFragment
		-- Anything else in the game that opens the Battlegrounds panel by its fragment lands on
		-- the entry that now shows ours.
		local menu = GROUP_MENU_KEYBOARD
		local getNode = menu.GetTreeNodeByCategoryFragment
		menu.GetTreeNodeByCategoryFragment = function(self, fragment)
			if fragment == battlegroundsFragment then fragment = sbt.panelFragment end
			return getNode(self, fragment)
		end
		menu:RebuildCategories()
	else
		-- Same icons as the game's own Battlegrounds entry.
		local finderData = BATTLEGROUND_FINDER_KEYBOARD.categoryData
		GROUP_MENU_KEYBOARD:AddCategory({
			name = "Battleground Queue",
			categoryFragment = sbt.panelFragment,
			normalIcon = finderData.normalIcon,
			pressedIcon = finderData.pressedIcon,
			mouseoverIcon = finderData.mouseoverIcon,
			-- Right after Battlegrounds, ahead of Tales of Tribute -- see
			-- esoui/ingame/lfg/zo_activityfinderroot_manager.lua for the full priority table.
			priority = ZO_ACTIVITY_FINDER_SORT_PRIORITY.BATTLEGROUNDS + 10,
		})
	end
	sbt.panelAttached = true
end

-------------------------------------------------------------------------------------------------
--  Ready Check decline/timeout cooldown timer  --
-------------------------------------------------------------------------------------------------
-- When a battleground match is found, the base game pops up a ready check (a PLAYER_TO_PLAYER
-- accept/decline prompt) wherever you happen to be -- almost never with the Group & Activity
-- Finder window open, since that's not where the prompt appears. Declining it, or just not
-- responding until it expires, kicks you from the queue and the server briefly blocks you from
-- requeueing, with zero feedback about when you're allowed to queue again. Accepting the ready
-- check must NOT trigger any of this.
--
-- The "Status: Queued" / "Actual:" labels (ZO_SearchingForGroupStatus / ZO_SearchingForGroupAct-
-- ualTime) it replaces only exist inside that Group Menu window -- if that window is closed when
-- this fires, there's nothing to show it in (by design; a floating always-on-screen label was
-- tried and works, but ends up in a spot that doesn't match where you're used to looking).
-- It also disables this addon's own "Join Queue" button for the same duration.
--
-- Two ways this can start:
--  1. Explicit decline: the "Yes" button of the LFG_DECLINE_READY_CHECK_CONFIRMATION dialog
--     calls DeclineLFGReadyCheckNotification() directly (esoui/ingame/globals/ingamedialogs.lua)
--     -- hooked directly below for an immediate, reliable trigger.
--  2. Timing out with no response: there's no dedicated "expired" API call for that, so this
--     tracks the ready check state via EVENT_ACTIVITY_FINDER_STATUS_UPDATE, the same event the
--     base game's own SearchingForGroupManager uses (esoui/ingame/lfg/searchingforgroup.lua /
--     zo_activityfinderroot_manager.lua): status == ACTIVITY_FINDER_STATUS_READY_CHECK marks one
--     active. If it ends without either the decline hook or an explicit accept
--     (AcceptLFGReadyCheckNotification) having fired first, that means it expired.

local SBT_QUEUE_COOLDOWN_SECONDS = 30 -- change this if the real server-side lockout ever changes
local SBT_COOLDOWN_TEXT = "Requeue available in: %ds" -- edit to taste / translate

local SBT_COOLDOWN_UPDATE_NAME = "SBT_QueueCooldown"
local cooldownLabel

local function sbt_getCooldownLabel()
	if not cooldownLabel then
		-- Same spot the base game's own "Actual:" label (ZO_SearchingForGroupActualTime) uses.
		-- Trade-off, by design: this only shows up while the Group & Activity Finder window
		-- happens to be open.
		cooldownLabel = CreateControl("SBT_QueueCooldownLabel", SEARCHING_FOR_GROUP.control, CT_LABEL)
		cooldownLabel:SetFont("ZoFontHeader")
		cooldownLabel:SetColor(GetInterfaceColor(INTERFACE_COLOR_TYPE_TEXT_COLORS, INTERFACE_TEXT_COLOR_NORMAL))
		cooldownLabel:SetAnchor(BOTTOM, SEARCHING_FOR_GROUP.leaveQueueButton, TOP, 0, -5)
		cooldownLabel:SetHidden(true)
	end
	return cooldownLabel
end

local function sbt_setVanillaLabelsHidden(hidden)
	SEARCHING_FOR_GROUP.statusLabel:SetHidden(hidden)
	SEARCHING_FOR_GROUP.actualTimeLabel:SetHidden(hidden)
	SEARCHING_FOR_GROUP.estimatedTimeLabel:SetHidden(hidden)
end

local autoRequeueLabel

local function sbt_getAutoRequeueLabel()
	if not autoRequeueLabel then
		-- One more row stacked above the base game's own "Status: Queued" label (same
		-- ZO_SearchingForGroup_StatusLabel look), so it reads as part of that same block instead
		-- of a bolted-on extra. Unlike the cooldown label above, this one is never hidden by us --
		-- it's meant to stay visible (and current) the whole time you're queued, cooldown or not.
		autoRequeueLabel = CreateControl("SBT_AutoRequeueLabel", SEARCHING_FOR_GROUP.control, CT_LABEL)
		autoRequeueLabel:SetFont("ZoFontHeader")
		autoRequeueLabel:SetColor(GetInterfaceColor(INTERFACE_COLOR_TYPE_TEXT_COLORS, INTERFACE_TEXT_COLOR_NORMAL))
		autoRequeueLabel:SetAnchor(BOTTOM, SEARCHING_FOR_GROUP.statusLabel, TOP, 0, 0)
		-- Clicking it switches "Requeue automatically" (never saved: off after every reload).
		autoRequeueLabel:SetMouseEnabled(true)
		autoRequeueLabel:SetHandler("OnMouseEnter", function(control)
			control:SetColor(GetInterfaceColor(INTERFACE_COLOR_TYPE_TEXT_COLORS, INTERFACE_TEXT_COLOR_HIGHLIGHT))
			InitializeTooltip(InformationTooltip, control, BOTTOM, 0, -5, TOP)
			SetTooltipText(InformationTooltip, "Click to turn on or off.\n\nWhen on, declining a ready check queues you again for the same battlegrounds once the cooldown is over. "
				.. "A ready check that times out, or leaving the queue yourself, never does. Turns off on every reload.")
		end)
		autoRequeueLabel:SetHandler("OnMouseExit", function(control)
			control:SetColor(GetInterfaceColor(INTERFACE_COLOR_TYPE_TEXT_COLORS, INTERFACE_TEXT_COLOR_NORMAL))
			ClearTooltip(InformationTooltip)
		end)
		autoRequeueLabel:SetHandler("OnMouseUp", function(control, button, upInside)
			if button == MOUSE_BUTTON_INDEX_LEFT and upInside then
				sbt.requeueAutomatically = not sbt.requeueAutomatically
				PlaySound(SOUNDS.DEFAULT_CLICK)
				sbt.refreshAutoRequeueLabel()
			end
		end)
	end
	return autoRequeueLabel
end

-- Called whenever sbt.requeueAutomatically changes, and again on every activity finder status
-- update (queueing, a ready check starting/ending, ...) so a toggle that happened before
-- SEARCHING_FOR_GROUP even existed yet still ends up showing the right text once it does.
function sbt.refreshAutoRequeueLabel()
	local label = sbt_getAutoRequeueLabel()
	if label then
		label:SetText("Auto requeue: " .. (sbt.requeueAutomatically and "|c00CC00On|r" or "Off"))
	end
end

-- Snapshot of sbt.vars.selectedQueues taken at the moment of an explicit decline (see
-- sbt_onDeclinedReadyCheck below) -- what "requeue automatically" requeues for once the cooldown
-- ends, regardless of whatever the checklist happens to show by then. Left nil by a timeout (see
-- sbt_onActivityFinderStatusUpdate), which is what keeps a timeout from ever auto-requeueing even
-- though it starts the same cooldown a decline does.
local pendingRequeueSelections = nil

local function sbt_endQueueCooldown()
	EVENT_MANAGER:UnregisterForUpdate(SBT_COOLDOWN_UPDATE_NAME)
	sbt.queueCooldownEndMs = nil

	local label = sbt_getCooldownLabel()
	if label then label:SetHidden(true) end

	sbt_setVanillaLabelsHidden(false)

	sbt.refreshQueueButtonState()

	-- Only ever set by an explicit decline, never by a timeout or a manual leave-queue (neither
	-- of those touches pendingRequeueSelections at all) -- so this only fires in the one case the
	-- checkbox's tooltip promises.
	if sbt.requeueAutomatically and pendingRequeueSelections then
		sbt.vars.selectedQueues = pendingRequeueSelections
		sbt.refreshVisibleState()
		sbt.joinQueue()
	end
	pendingRequeueSelections = nil
end

local function sbt_updateQueueCooldown()
	if not sbt.queueCooldownEndMs then return end

	local remainingMs = sbt.queueCooldownEndMs - GetFrameTimeMilliseconds()
	if remainingMs <= 0 then
		sbt_endQueueCooldown()
		return
	end

	local label = sbt_getCooldownLabel()
	if label then
		label:SetText(string.format(SBT_COOLDOWN_TEXT, math.ceil(remainingMs / 1000)))
	end
end

function sbt.startQueueCooldown()
	sbt.queueCooldownEndMs = GetFrameTimeMilliseconds() + (SBT_QUEUE_COOLDOWN_SECONDS * 1000)

	sbt_setVanillaLabelsHidden(true)

	local label = sbt_getCooldownLabel()
	if label then
		label:SetHidden(false)
	end

	sbt.refreshQueueButtonState()

	sbt_updateQueueCooldown()
	EVENT_MANAGER:RegisterForUpdate(SBT_COOLDOWN_UPDATE_NAME, 200, sbt_updateQueueCooldown)
end

local SBT_READY_CHECK_EVENT_NAME = "SBT_ReadyCheckWatcher"

local wasInReadyCheck = false
local respondedToReadyCheck = false -- set once we've explicitly accepted or declined the current one

local function sbt_onAcceptedReadyCheck()
	respondedToReadyCheck = true
end

local function sbt_onDeclinedReadyCheck()
	respondedToReadyCheck = true
	-- Captured now, not read back from sbt.vars.selectedQueues when the cooldown ends: the
	-- checklist (or the queue list itself) could change during the 30s wait, and "requeue
	-- automatically" is supposed to requeue for the same modes that were queued before the
	-- decline, not whatever's ticked by the time it fires.
	pendingRequeueSelections = ZO_ShallowTableCopy(sbt.vars.selectedQueues)
	sbt.startQueueCooldown()
end

-- EVENT_ACTIVITY_FINDER_STATUS_UPDATE(status) is what the base game's own SearchingForGroupManager
-- (esoui/ingame/lfg/searchingforgroup.lua, see ZO_ACTIVITY_FINDER_ROOT_MANAGER:RegisterCallback
-- ("OnActivityFinderStatusUpdate", ...) / esoui/ingame/lfg/zo_activityfinderroot_manager.lua)
-- listens to for this exact purpose, and it hands the new status directly as an argument -- no
-- need to separately poll GetActivityFinderStatus() and risk reading it before it's updated.
local function sbt_onActivityFinderStatusUpdate(status)
	local isInReadyCheck = (status == ACTIVITY_FINDER_STATUS_READY_CHECK)

	if isInReadyCheck and not wasInReadyCheck then
		-- A new ready check just started; reset tracking for it.
		respondedToReadyCheck = false
	elseif wasInReadyCheck and not isInReadyCheck then
		-- The ready check we were tracking just ended. The decline hook already starts the
		-- cooldown on its own and marks respondedToReadyCheck, so getting here with that still
		-- false means neither Accept nor Decline fired -- it expired on its own.
		if not respondedToReadyCheck then
			-- Expired with no response -- never auto-requeue for this one, only an explicit
			-- decline does (see sbt_onDeclinedReadyCheck).
			pendingRequeueSelections = nil
			sbt.startQueueCooldown()
		end
	end

	wasInReadyCheck = isInReadyCheck

	-- Catches SEARCHING_FOR_GROUP just now coming into existence (e.g. the checkbox got toggled
	-- before the player had ever queued this session, so sbt_getAutoRequeueLabel had nothing to
	-- attach to yet) as well as keeping the label itself in place across status changes.
	sbt.refreshAutoRequeueLabel()
end

EVENT_MANAGER:RegisterForEvent(SBT_READY_CHECK_EVENT_NAME, EVENT_ACTIVITY_FINDER_STATUS_UPDATE, function(eventCode, status)
	sbt_onActivityFinderStatusUpdate(status)
end)

-- SecurePostHook is a native (non-Lua) API, so unlike ZO_PreHook/ZO_PostHook it needs the
-- table argument spelled out explicitly (_G) rather than defaulting it for a bare function name.
SecurePostHook(_G, "AcceptLFGReadyCheckNotification", sbt_onAcceptedReadyCheck)
SecurePostHook(_G, "DeclineLFGReadyCheckNotification", sbt_onDeclinedReadyCheck)

-------------------------------------------------------------------------------------------------
--  HUD activity tracker: time in queue  --
-------------------------------------------------------------------------------------------------
-- The game's activity tracker (the "Battlegrounds / Queued" box on the HUD) gets the time spent in
-- queue, the same "Actual" time the Group & Activity Finder shows: "Queued for 10:45". Updated
-- once a second while queued.
local SBT_TRACKER_TIMER_NAME = "SBT_ActivityTrackerTimer"

local function sbt_refreshTrackerTimer()
	local tracker = ACTIVITY_TRACKER
	if not tracker.activityType then return end
	local status = GetActivityFinderStatus()
	local text = GetString("SI_ACTIVITYFINDERSTATUS", status)
	if status == ACTIVITY_FINDER_STATUS_QUEUED and sbt.accountVars.queueTimerInTracker then
		local searchStartTimeMs = GetLFGSearchTimes()
		if searchStartTimeMs and searchStartTimeMs > 0 then
			local elapsedMs = zo_max(0, GetFrameTimeMilliseconds() - searchStartTimeMs)
			text = string.format("%s for %s", text, ZO_FormatTimeMilliseconds(elapsedMs, TIME_FORMAT_STYLE_COLONS, TIME_FORMAT_PRECISION_TWELVE_HOUR))
		end
	end
	tracker:SetSubLabelText(text)
end

local function sbt_hookActivityTracker()
	local tracker = ACTIVITY_TRACKER
	ZO_PostHook(tracker, "Update", function()
		local queued = GetActivityFinderStatus() == ACTIVITY_FINDER_STATUS_QUEUED and sbt.accountVars.queueTimerInTracker
		EVENT_MANAGER:UnregisterForUpdate(SBT_TRACKER_TIMER_NAME)
		if queued then
			EVENT_MANAGER:RegisterForUpdate(SBT_TRACKER_TIMER_NAME, 1000, sbt_refreshTrackerTimer)
		end
		sbt_refreshTrackerTimer()
	end)
	tracker:Update()
end
sbt.hookActivityTracker = sbt_hookActivityTracker

-------------------------------------------------------------------------------------------------
--  Veterancy: open on the first unclaimed rank  --
-------------------------------------------------------------------------------------------------
-- The game opens the Veterancy screen on its first page (ranks 1-10), or on the page last viewed
-- this session, and the ranks that matter are pages to the right. With the option on, every open
-- lands on the page with the first rank whose rewards aren't claimed yet: a claimable one, or else
-- the next rank to earn. With everything claimed (max rank), the last page.

local function sbt_getVeterancyTargetRank()
	local numRanks = ZO_VETERANCY_MANAGER:GetNumRanks()
	for rankIndex = 1, numRanks do
		if not ZO_VETERANCY_MANAGER:GetRankDataByIndex(rankIndex):IsClaimed() then
			return rankIndex
		end
	end
	return numRanks
end

-- UpdatePageNavigation only runs from the screen's OnShowing, right after it has picked its page.
local function sbt_hookVeterancy()
	SecurePostHook(VETERANCY_KEYBOARD, "UpdatePageNavigation", function(self)
		if not sbt.accountVars.veterancyScrollToUnclaimed then return end
		local numPages = self.GetNumRewardPages()
		if numPages == 0 then return end

		local page = zo_clamp(zo_ceil(sbt_getVeterancyTargetRank() / ZO_VETERANCY_RANKS_PER_PAGE), 1, numPages)
		if page ~= self.pageNavigation:GetCurrentPage() then
			-- Jump the rank list there first, without the slide across every page in between;
			-- the page navigator's own PageChanged then finds it already selected.
			local ALLOW_EVEN_IF_DISABLED = true
			local WITHOUT_ANIMATION = true
			self.scrollList:SetSelectedIndex(1 - page, ALLOW_EVEN_IF_DISABLED, WITHOUT_ANIMATION)
			local SUPPRESS_SOUND = true
			self.pageNavigation:SelectPage(page, SUPPRESS_SOUND)
		end
	end)
end

-------------------------------------------------------------------------------------------------
--  Bank: currency for the zone you're in  --
-------------------------------------------------------------------------------------------------
-- The bank's Withdraw / Deposit Currency dialog (keyboard) opens on the currency picked last, and
-- on gold again after every reload. With the option on it opens on the one that matters where you are: Tel Var Stones in
-- Imperial City (sewers included), Alliance Points in Cyrodiil, gold everywhere else.

local function sbt_getZoneBankCurrency()
	if IsInImperialCity() then return CURT_TELVAR_STONES end
	if IsInCyrodiil() then return CURT_ALLIANCE_POINTS end
	return CURT_MONEY
end

-- Runs after the dialog's own setup has filled its currency dropdown. The entry's own callback
-- switches the dialog the same way picking it by hand does (and does nothing if it's already
-- the current one).
local function sbt_selectZoneBankCurrency()
	if not sbt.accountVars.bankCurrencyByZone then return end
	local comboBox = ZO_ComboBox_ObjectFromContainer(BANKCurrencyTransferDialogContainerAmountsComboBox)
	local wanted = sbt_getZoneBankCurrency()
	for _, item in ipairs(comboBox:GetItems()) do
		if item.currencyType == wanted then
			item.callback(comboBox, item.name, item, true, comboBox:GetSelectedItemData())
			return
		end
	end
end

local function sbt_hookBankCurrencyDialog()
	ZO_PostHook(ESO_Dialogs.BANK_WITHDRAW_GOLD, "setup", sbt_selectZoneBankCurrency)
	ZO_PostHook(ESO_Dialogs.BANK_DEPOSIT_GOLD, "setup", sbt_selectZoneBankCurrency)
end

-------------------------------------------------------------------------------------------------
--  LibAddonMenu-2.0 settings panel  --
-------------------------------------------------------------------------------------------------
-- Optional: without LibAddonMenu-2.0 there is no panel, and every setting keeps whatever's in
-- SavedVariables (or the defaults above).

function sbt.registerSettingsPanel()
	local LAM = LibAddonMenu2
	if not LAM then return end

	local panelData = {
		type = "panel",
		name = sbt.title,
		displayName = sbt.title,
		author = "Schrodi",
		version = sbt.version,
		registerForRefresh = true,
		registerForDefaults = true,
	}

	-- Scoreboard settings are greyed out while Better Scoreboard (or a fork) runs the scoreboard.
	local function sbt_isScoreboardTaken() return sbt.scoreboardAddon ~= nil end
	local scoreboardWarning = sbt.scoreboardAddon and (sbt.scoreboardAddon .. " is enabled and runs the scoreboard, so this addon leaves it alone.") or nil

	local optionsTable = {
		{
			type = "checkbox",
			name = "Replace the Battlegrounds panel",
			tooltip = "The Group & Activity Finder's Battlegrounds entry opens this addon's multi-queue panel instead of the game's own (same name and icon). Off: the game's panel stays, and the multi-queue panel is a separate \"Battleground Queue\" entry.",
			getFunc = function() return sbt.accountVars.replaceBattlegroundsPanel end,
			setFunc = function(value) sbt.accountVars.replaceBattlegroundsPanel = value end,
			default = true,
			requiresReload = true,
			width = "full",
		},
		{
			type = "checkbox",
			name = "Time in queue on the HUD",
			tooltip = "The game's activity tracker on the HUD (\"Battlegrounds / Queued\") shows how long you've been in queue, e.g. \"Queued for 10:45\".",
			getFunc = function() return sbt.accountVars.queueTimerInTracker end,
			setFunc = function(value)
				sbt.accountVars.queueTimerInTracker = value
				ACTIVITY_TRACKER:Update()
			end,
			default = true,
			width = "full",
		},
		{
			type = "checkbox",
			name = "Remember last battleground mode in vanilla finder",
			tooltip = "On the built-in Battlegrounds queue screen (when it isn't replaced by this addon's panel), remember the mode dropdown's last selection and restore it automatically across UI reloads and relogs.",
			getFunc = function() return sbt.accountVars.saveVanillaBattlegroundMode end,
			setFunc = function(value) sbt.accountVars.saveVanillaBattlegroundMode = value end,
			default = true,
			width = "full",
		},
		{
			type = "checkbox",
			name = "Veterancy: open on the first unclaimed reward",
			tooltip = "The Veterancy screen opens on the page with the first rank whose rewards you haven't claimed yet (or the next rank to earn) instead of ranks 1-10. With everything claimed, it opens on the last page.",
			getFunc = function() return sbt.accountVars.veterancyScrollToUnclaimed end,
			setFunc = function(value) sbt.accountVars.veterancyScrollToUnclaimed = value end,
			default = true,
			width = "full",
		},
		{
			type = "checkbox",
			name = "Bank: currency for the zone you're in",
			tooltip = "The bank's Withdraw / Deposit Currency window opens on Tel Var Stones in Imperial City (sewers included), Alliance Points in Cyrodiil and gold everywhere else. Without it, the game remembers the currency you picked last only until the next reload.",
			getFunc = function() return sbt.accountVars.bankCurrencyByZone end,
			setFunc = function(value) sbt.accountVars.bankCurrencyByZone = value end,
			default = true,
			width = "full",
		},
		{
			type = "checkbox",
			name = "Show quick queue buttons",
			tooltip = "Show the \"Queue ...\" shortcut buttons on the multi-queue panel -- one per battleground queue on offer, each queueing its Solo and Group variants together.",
			getFunc = function() return sbt.accountVars.showQuickQueueButtons end,
			setFunc = function(value)
				sbt.accountVars.showQuickQueueButtons = value
				sbt.rebuildQuickQueueButtons()
			end,
			default = true,
			width = "full",
		},
		{
			type = "header",
			name = "Queue colors (Group & Activity Finder)",
		},
		{
			type = "colorpicker",
			name = "Competitive queue color",
			tooltip = "Color used for \"Competitive\" in queue names.",
			getFunc = function()
				local c = sbt.accountVars.competitiveColor
				return c.r, c.g, c.b, c.a
			end,
			setFunc = function(r, g, b, a)
				sbt.accountVars.competitiveColor = { r = r, g = g, b = b, a = a or 1 }
				-- rowPool only exists once sbt.createPanel() has run (first OnUpdateLocationData
				-- callback) -- nothing to recolor yet if the setting's changed before that.
				if sbt.rowPool then sbt.rebuildRows() end
			end,
			default = { r = 0xC5 / 255, g = 0x96 / 255, b = 0x15 / 255, a = 1 },
			width = "half",
		},
		{
			type = "colorpicker",
			name = "Standard queue color",
			tooltip = "Color used for \"Standard\" in queue names.",
			getFunc = function()
				local c = sbt.accountVars.standardColor
				return c.r, c.g, c.b, c.a
			end,
			setFunc = function(r, g, b, a)
				sbt.accountVars.standardColor = { r = r, g = g, b = b, a = a or 1 }
				if sbt.rowPool then sbt.rebuildRows() end
			end,
			default = { r = 0x00 / 255, g = 0xAA / 255, b = 0x00 / 255, a = 1 },
			width = "half",
		},
		{
			type = "colorpicker",
			name = "Event queue color",
			tooltip = "Color used for the names of all other queues (weekly and weekend formats, holiday events).",
			getFunc = function()
				local c = sbt.accountVars.eventColor
				return c.r, c.g, c.b, c.a
			end,
			setFunc = function(r, g, b, a)
				sbt.accountVars.eventColor = { r = r, g = g, b = b, a = a or 1 }
				if sbt.rowPool then sbt.rebuildRows() end
			end,
			default = { r = 0xA9 / 255, g = 0x70 / 255, b = 0xFF / 255, a = 1 },
			width = "half",
		},
		{
			type = "header",
			name = "Scoreboard",
		},
		{
			type = "dropdown",
			name = "Player name display",
			tooltip = "How player names are shown on the battlegrounds scoreboard.",
			choices = {
				"Default (respect game settings)",
				"@UserID",
				"Character Name",
				"@UserID (Character Name)",
				"Character Name (@UserID)",
			},
			choicesValues = { "default", "userid", "charname", "userid_charname", "charname_userid" },
			getFunc = function() return sbt.accountVars.nameDisplayMode end,
			setFunc = function(value) sbt.accountVars.nameDisplayMode = value end,
			disabled = sbt_isScoreboardTaken,
			warning = scoreboardWarning,
			default = "default",
			width = "full",
		},
		{
			type = "dropdown",
			name = "Damage, healing and damage taken",
			tooltip = "Separate columns: damage done, healing done and damage taken in the game's own three columns after Assists.\n\nLegacy: all three in a smaller font right of the medal score (where damage and healing were before 2.2.0), stacked, or staggered: damage above healing and damage taken right of them. The window is narrower.\n\nOff: the game's own columns, as the game shows them.",
			choices = { "Separate columns", "Legacy (stacked next to the score)", "Legacy, staggered", "Off (game's own columns)" },
			choicesValues = { "columns", "legacy", "legacyStaggered", "off" },
			getFunc = function() return sbt.accountVars.statsDisplay end,
			setFunc = function(value) sbt.accountVars.statsDisplay = value end,
			requiresReload = true,
			disabled = sbt_isScoreboardTaken,
			warning = scoreboardWarning,
			default = "columns",
			width = "full",
		},
		{
			type = "checkbox",
			name = "Show damage taken",
			tooltip = "Damage taken next to damage done and healing done. Without it, the separate-columns layout gives the third column back to the game (flags in capture-the-flag modes). Takes effect after a reload.",
			getFunc = function() return sbt.accountVars.showDamageTaken end,
			setFunc = function(value) sbt.accountVars.showDamageTaken = value end,
			requiresReload = true,
			disabled = function() return sbt_isScoreboardTaken() or sbt.accountVars.statsDisplay == "off" end,
			warning = scoreboardWarning,
			default = true,
			width = "full",
		},
		{
			type = "checkbox",
			name = "Max Health column",
			tooltip = "An \"HP\" column left of the player names with each player's maximum health. Your team's is always current; an enemy's only refreshes while they're under your reticle (until then it shows the last value seen, dimmed).",
			getFunc = function() return sbt.accountVars.showMaxHealth end,
			setFunc = function(value)
				sbt.accountVars.showMaxHealth = value
				BATTLEGROUND_SCOREBOARD_FRAGMENT:UpdateAll()
			end,
			disabled = sbt_isScoreboardTaken,
			warning = scoreboardWarning,
			default = false,
			width = "full",
		},
		{
			type = "header",
			name = "Scoreboard colors",
		},
		{
			type = "colorpicker",
			name = "Damage Done color",
			tooltip = "Color of the Damage Done number on the battlegrounds scoreboard.",
			getFunc = function()
				local c = sbt.accountVars.damageColor
				return c.r, c.g, c.b, c.a
			end,
			setFunc = function(r, g, b, a)
				sbt.accountVars.damageColor = { r = r, g = g, b = b, a = a or 1 }
			end,
			disabled = sbt_isScoreboardTaken,
			warning = scoreboardWarning,
			default = { r = 1, g = 1, b = 1, a = 1 },
			width = "half",
		},
		{
			type = "colorpicker",
			name = "Healing Done color",
			tooltip = "Color of the Healing Done number on the battlegrounds scoreboard.",
			getFunc = function()
				local c = sbt.accountVars.healColor
				return c.r, c.g, c.b, c.a
			end,
			setFunc = function(r, g, b, a)
				sbt.accountVars.healColor = { r = r, g = g, b = b, a = a or 1 }
			end,
			disabled = sbt_isScoreboardTaken,
			warning = scoreboardWarning,
			default = { r = 1, g = 0.85, b = 0, a = 1 },
			width = "half",
		},
		{
			type = "colorpicker",
			name = "Damage Taken color",
			tooltip = "Color of the Damage Taken number on the battlegrounds scoreboard.",
			getFunc = function()
				local c = sbt.accountVars.damageTakenColor
				return c.r, c.g, c.b, c.a
			end,
			setFunc = function(r, g, b, a)
				sbt.accountVars.damageTakenColor = { r = r, g = g, b = b, a = a or 1 }
			end,
			disabled = function() return sbt_isScoreboardTaken() or not sbt.accountVars.showDamageTaken end,
			warning = scoreboardWarning,
			default = { r = 1, g = 0.45, b = 0.45, a = 1 },
			width = "half",
		},
		{
			type = "colorpicker",
			name = "Max Health color",
			tooltip = "Color of the Max Health number on the battlegrounds scoreboard (dimmed for an enemy's last seen value).",
			getFunc = function()
				local c = sbt.accountVars.maxHealthColor
				return c.r, c.g, c.b, c.a
			end,
			setFunc = function(r, g, b, a)
				sbt.accountVars.maxHealthColor = { r = r, g = g, b = b, a = a or 1 }
			end,
			disabled = sbt_isScoreboardTaken,
			warning = scoreboardWarning,
			default = { r = 0.5, g = 0.9, b = 0.5, a = 1 },
			width = "half",
		},
	}

	if sbt.scoreboardAddon then
		-- Right under the "Scoreboard" header.
		for index, option in ipairs(optionsTable) do
			if option.type == "header" and option.name == "Scoreboard" then
				table.insert(optionsTable, index + 1, {
					type = "description",
					text = "|cFFAA33" .. scoreboardWarning .. " Disable it to use these settings.|r",
					width = "full",
				})
				break
			end
		end
	end

	sbt.settingsPanel = LAM:RegisterAddonPanel(sbt.name .. "Options", panelData)
	LAM:RegisterOptionControls(sbt.name .. "Options", optionsTable)
end

-------------------------------------------------------------------------------------------------
--  Loading  --
-------------------------------------------------------------------------------------------------

-- One-time setup: builds the fragment, buttons and Group Menu category, which can only ever be
-- created once. After that, the queue list itself keeps refreshing -- see sbt.refreshQueues.
function sbt.onFirstLocationData()
	sbt.collectQueues()
	sbt.createPanel()
	ZO_ACTIVITY_FINDER_ROOT_MANAGER:UnregisterCallback("OnUpdateLocationData", sbt.onFirstLocationData)

	-- From here on the queue list stays live instead of freezing at whatever was active on
	-- login/reload: refreshed on the same triggers the built-in Battlegrounds tab uses for its
	-- own filter list (zo_activityfindertemplate_shared.lua RegisterEvents) -- location data
	-- changing, leveling up, switching campaigns, or a holiday/weekly event starting or ending.
	ZO_ACTIVITY_FINDER_ROOT_MANAGER:RegisterCallback("OnUpdateLocationData", sbt.refreshQueues)
	ZO_ACTIVITY_FINDER_ROOT_MANAGER:RegisterCallback("OnLevelUpdate", sbt.refreshQueues)
	ZO_ACTIVITY_FINDER_ROOT_MANAGER:RegisterCallback("OnCurrentCampaignChanged", sbt.refreshQueues)
	ZO_ACTIVITY_FINDER_ROOT_MANAGER:RegisterCallback("OnHolidaysChanged", sbt.refreshQueues)
end

function sbt.refreshQueues()
	sbt.collectQueues()
	sbt.rebuildRows()
	if not SBT_Panel:IsHidden() then sbt.refreshBonusInfo() end
end

-- /sbt and the panel's "Open settings" button.
function sbt.openSettings()
	if sbt.settingsPanel then
		LibAddonMenu2:OpenToPanel(sbt.settingsPanel)
	else
		CHAT_ROUTER:AddSystemMessage(sbt.title .. ": the settings need LibAddonMenu-2.0.")
	end
end

local function sbt_onLoaded()

	sbt.vars = ZO_SavedVars:NewCharacterIdSettings("SchrodisBattlegroundTools_SV", 1, nil, SBT_DEFAULTS)
	sbt.accountVars = ZO_SavedVars:NewAccountWide("SchrodisBattlegroundTools_SV", 1, "Settings", defaultAccountSettings)
	-- Fixed for the session: changing it takes a reload (see sbt_layoutStats).
	local statsDisplay = sbt.accountVars.statsDisplay
	sbt.statsMode = (statsDisplay == "off" or sbt_isLegacyMode(statsDisplay)) and statsDisplay or "columns"
	sbt.showDamageTaken = sbt.accountVars.showDamageTaken ~= false
	sbt.registerSettingsPanel()
	sbt_hookVeterancy()
	SLASH_COMMANDS["/sbt"] = sbt.openSettings
	ZO_ACTIVITY_FINDER_ROOT_MANAGER:RegisterCallback("OnUpdateLocationData", sbt.onFirstLocationData)

	-- Max Health column: enemies' values as seen under the reticle, forgotten on a loading screen.
	if not sbt.scoreboardAddon then
		local healthEvents = sbt.name .. "MaxHealth"
		EVENT_MANAGER:RegisterForEvent(healthEvents, EVENT_RETICLE_TARGET_CHANGED, sbt_rememberReticleHealth)
		EVENT_MANAGER:RegisterForEvent(healthEvents, EVENT_POWER_UPDATE, sbt_rememberReticleHealth)
		EVENT_MANAGER:AddFilterForEvent(healthEvents, EVENT_POWER_UPDATE, REGISTER_FILTER_UNIT_TAG, "reticleover", REGISTER_FILTER_POWER_TYPE, COMBAT_MECHANIC_FLAGS_HEALTH)
		EVENT_MANAGER:RegisterForEvent(healthEvents, EVENT_PLAYER_ACTIVATED, function() ZO_ClearTable(sbt_enemyMaxHealth) end)
	end

	-- BATTLEGROUND_FINDER_KEYBOARD, ACTIVITY_TRACKER and the Finder's status block only exist once
	-- the in-game UI is up.
	EVENT_MANAGER:RegisterForEvent(sbt.name, EVENT_PLAYER_ACTIVATED, function()
		sbt_rememberBattlegroundMode()
		sbt.attachPanel()
		sbt_hookActivityTracker()
		sbt_hookBankCurrencyDialog()
		sbt.refreshAutoRequeueLabel()
		EVENT_MANAGER:UnregisterForEvent(sbt.name, EVENT_PLAYER_ACTIVATED)
	end)
end

EVENT_MANAGER:RegisterForEvent(sbt.name, EVENT_ADD_ON_LOADED, function(_, addonName)
	if addonName ~= sbt.name then return end
	EVENT_MANAGER:UnregisterForEvent(sbt.name, EVENT_ADD_ON_LOADED)
	sbt_onLoaded()
end)
