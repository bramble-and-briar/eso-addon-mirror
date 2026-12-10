-- WhichBar: which action bar is active, where you can see it in a fight.
--
-- Two circles, one above the other: an up chevron for the front bar, a down chevron for the
-- back bar. The active bar's circle is filled with its colour and the other is an outline.
-- Everything is drawn from plain coloured rectangles, so the add-on ships no image files.
--
-- Move it from Settings > Add-ons (needs LibHarvensAddonSettings) or in chat:
--   /wb left 40   /wb right   /wb up 10   /wb down   /wb size 48   /wb combat   /wb reset

local NAME = "WhichBar"

local W = {
	-- Where it sits (from the middle of the screen, in UI units) and how wide each circle is.
	DEFAULTS = { x = -150, y = 0, size = 40, combatOnly = false },
	MIN_SIZE = 24,
	MAX_SIZE = 96,
	GAP = 4, -- between the two circles
	FINE = 2, -- rows drawn for each UI unit: 2 is one row a pixel on a 4K screen
	STEP = 20, -- how far "/wb left" moves it without a number
	PREVIEW_MS = 4000,
	COLOURS = {
		front = { 0.45, 0.88, 0.45, 1 }, -- green
		back = { 1, 0.55, 0.15, 1 }, -- orange
		ink = { 0.04, 0.05, 0.04, 1 }, -- the chevron on a lit circle
		dim = { 0.8, 0.8, 0.8, 0.6 }, -- the outline and chevron of the other one
		hollow = { 0, 0, 0, 0.4 },
	},
}
WhichBar = W

local function round(n)
	return math.floor(n + 0.5)
end

local function clamp(n, low, high)
	return math.max(low, math.min(high, n))
end

-- ---- shapes: rows of {x, y, width}, each one unit high, inside a d by d square ----

function W.Disc(d)
	local runs, r = {}, d / 2
	for y = 0, d - 1 do
		local dy = y + 0.5 - r
		local width = math.max(2, 2 * round(math.sqrt(r * r - dy * dy)))
		runs[#runs + 1] = { (d - width) / 2, y, width }
	end
	return runs
end

function W.Chevron(d, up)
	local runs = {}
	local height = round(d * 0.35)
	local thick = round(d * 0.175)
	local top = math.floor((d - height) / 2)
	local middle = d / 2
	for i = 0, height - 1 do
		local y = top + i
		if not up then
			y = d - 1 - y
		end
		local outer, inner = i + 1, i - thick
		if inner <= 0 then
			runs[#runs + 1] = { middle - outer, y, outer * 2 }
		else
			runs[#runs + 1] = { middle - outer, y, outer - inner }
			runs[#runs + 1] = { middle + inner, y, outer - inner }
		end
	end
	return runs
end

-- ---- the game ----

-- "front" or "back". The hotbar is what the buttons cast, so it decides; when some other
-- bar is up (a werewolf's, a siege weapon's), go by the weapons in hand.
function W.Active()
	local hotbar = GetActiveHotbarCategory and GetActiveHotbarCategory()
	if hotbar ~= nil and hotbar == HOTBAR_CATEGORY_BACKUP then
		return "back"
	elseif hotbar ~= nil and hotbar == HOTBAR_CATEGORY_PRIMARY then
		return "front"
	end
	local pair = GetActiveWeaponPairInfo and GetActiveWeaponPairInfo()
	return pair == ACTIVE_WEAPON_PAIR_BACKUP and "back" or "front"
end

-- What was saved, made safe to use: anything missing or broken becomes the usual value.
function W.Sane(saved)
	local out = {}
	saved = type(saved) == "table" and saved or {}
	for key, usual in pairs(W.DEFAULTS) do
		out[key] = type(saved[key]) == type(usual) and saved[key] or usual
	end
	out.size = clamp(round(out.size / 2) * 2, W.MIN_SIZE, W.MAX_SIZE)
	return out
end

-- Where the window goes: the saved place, pulled back so all of it stays on the screen.
function W.Place(saved, screenWidth, screenHeight)
	local halfWide = math.max(0, math.floor(screenWidth / 2 - saved.size / 2))
	local halfHigh = math.max(0, math.floor(screenHeight / 2 - (saved.size * 2 + W.GAP) / 2))
	return clamp(saved.x, -halfWide, halfWide), clamp(saved.y, -halfHigh, halfHigh)
end

-- ---- drawing ----

local pools = {} -- rectangles by name, made once and reused

-- `runs` are in fine rows (W.FINE to a UI unit); `left` and `top` are in UI units.
local function paint(prefix, runs, left, top, colour, level)
	local unit = 1 / W.FINE
	local pool = pools[prefix] or {}
	pools[prefix] = pool
	for i, run in ipairs(runs) do
		local tex = pool[i]
		if not tex then
			tex = WINDOW_MANAGER:CreateControl(NAME .. prefix .. i, W.window, CT_TEXTURE)
			if tex.SetPixelRoundingEnabled then
				tex:SetPixelRoundingEnabled(false) -- a row between two pixels blends into both
			end
			pool[i] = tex
		end
		tex:SetDrawLevel(level)
		tex:ClearAnchors()
		tex:SetAnchor(TOPLEFT, W.window, TOPLEFT, left + run[1] * unit, top + run[2] * unit)
		tex:SetDimensions(run[3] * unit, unit)
		tex:SetColor(colour[1], colour[2], colour[3], colour[4])
		tex:SetHidden(false)
	end
	for i = #runs + 1, #pool do
		pool[i]:SetHidden(true)
	end
end

local function drawCircle(which, top, lit)
	local size = W.saved.size
	local border = math.max(2, round(size / 14))
	local colour = W.COLOURS[which:lower()]
	local fine = W.FINE
	paint(which .. "Ring", W.Disc(size * fine), 0, top, lit and colour or W.COLOURS.dim, 0)
	paint(which .. "Fill", W.Disc((size - border * 2) * fine), border, top + border, lit and colour or W.COLOURS.hollow, 1)
	paint(which .. "Mark", W.Chevron(size * fine, which == "Front"), 0, top, lit and W.COLOURS.ink or W.COLOURS.dim, 2)
end

function W:Draw()
	local size = self.saved.size
	local x, y = W.Place(self.saved, GuiRoot:GetWidth(), GuiRoot:GetHeight())
	self.saved.x, self.saved.y = x, y
	self.window:ClearAnchors()
	self.window:SetAnchor(CENTER, GuiRoot, CENTER, x, y)
	self.window:SetDimensions(size, size * 2 + W.GAP)
	local bar = W.Active()
	self.drawnBar = bar
	drawCircle("Front", 0, bar == "front")
	drawCircle("Back", size + W.GAP, bar == "back")
end

-- Shown with the HUD (and only in a fight, if that is switched on), and for a few seconds
-- after it is moved, so it can be placed from a menu.
function W:Refresh()
	if not self.window then
		return
	end
	local wanted = self.hud and (not self.saved.combatOnly or self.inCombat)
	self.window:SetHidden(not (wanted or self.previewing))
end

function W:OnBar()
	if self.window and W.Active() ~= self.drawnBar then
		self:Draw()
	end
end

function W:Preview()
	self.previewing = true
	EVENT_MANAGER:UnregisterForUpdate(NAME .. "Preview")
	EVENT_MANAGER:RegisterForUpdate(NAME .. "Preview", W.PREVIEW_MS, function()
		EVENT_MANAGER:UnregisterForUpdate(NAME .. "Preview")
		W.previewing = false
		W:Refresh()
	end)
end

-- After any change to the settings: redraw it there and show it for a moment.
function W:Changed()
	self.saved.size = clamp(round(self.saved.size / 2) * 2, W.MIN_SIZE, W.MAX_SIZE)
	self:Draw()
	self:Preview()
	self:Refresh()
end

function W:Reset()
	for key, usual in pairs(W.DEFAULTS) do
		self.saved[key] = usual
	end
	self:Changed()
end

-- ---- chat ----

local HELP = "WhichBar: /wb left, right, up or down (add a number for how far), /wb size 24-96, "
	.. "/wb combat (show only in a fight, on or off), /wb reset"

local function say(text)
	if CHAT_ROUTER and CHAT_ROUTER.AddSystemMessage then
		CHAT_ROUTER:AddSystemMessage(text)
	elseif d then
		d(text)
	end
end

local MOVES = {
	left = { -1, 0 },
	l = { -1, 0 },
	right = { 1, 0 },
	r = { 1, 0 },
	up = { 0, -1 },
	u = { 0, -1 },
	down = { 0, 1 },
	d = { 0, 1 },
}

function W.Command(text)
	local word, number = string.match(string.lower(text or ""), "^%s*(%a+)%s*(%-?%d*)")
	local amount = tonumber(number)
	local saved = W.saved
	if MOVES[word] then
		local step = amount or W.STEP
		saved.x = saved.x + MOVES[word][1] * step
		saved.y = saved.y + MOVES[word][2] * step
		W:Changed()
	elseif (word == "size" or word == "s") and amount then
		saved.size = amount
		W:Changed()
	elseif word == "combat" or word == "c" then
		saved.combatOnly = not saved.combatOnly
		W:Changed()
		say(saved.combatOnly and "WhichBar: shown only in a fight." or "WhichBar: always shown.")
	elseif word == "reset" then
		W:Reset()
	else
		say(HELP)
	end
end

-- ---- the settings menu, when the settings library is installed ----

local function addSettings()
	local lib = LibHarvensAddonSettings
	if not lib then
		return
	end
	local panel = lib:AddAddon(NAME)
	if not panel then
		return
	end
	local halfWide = math.floor(GuiRoot:GetWidth() / 20) * 10
	local halfHigh = math.floor(GuiRoot:GetHeight() / 20) * 10
	local function slider(label, tooltip, key, low, high, step)
		return {
			type = lib.ST_SLIDER,
			label = label,
			tooltip = tooltip,
			min = low,
			max = high,
			step = step,
			format = "%d",
			unit = "",
			default = W.DEFAULTS[key],
			getFunction = function()
				return W.saved[key]
			end,
			setFunction = function(value)
				W.saved[key] = value
				W:Changed()
			end,
		}
	end
	panel:AddSettings({
		slider("Left and right", "0 is the middle of the screen. It shows for a few seconds as you move it.", "x", -halfWide, halfWide, 10),
		slider("Up and down", "0 is the middle of the screen. Lower numbers are higher up.", "y", -halfHigh, halfHigh, 10),
		slider("Size", "How wide each circle is.", "size", W.MIN_SIZE, W.MAX_SIZE, 4),
		{
			type = lib.ST_CHECKBOX,
			label = "Only in combat",
			tooltip = "Hide it when you are not in a fight.",
			default = W.DEFAULTS.combatOnly,
			getFunction = function()
				return W.saved.combatOnly
			end,
			setFunction = function(value)
				W.saved.combatOnly = value and true or false
				W:Changed()
			end,
		},
		{
			type = lib.ST_BUTTON,
			label = "Put it back",
			buttonText = "Put it back",
			tooltip = "Back to where it started, at the size it started.",
			clickHandler = function()
				W:Reset()
			end,
		},
	})
end

-- ---- start ----

local function showing(scene)
	return scene ~= nil and scene:IsShowing()
end

local function watchScene(scene, key)
	if not scene then
		return
	end
	scene:RegisterCallback("StateChange", function(_, newState)
		W.scenes[key] = newState == SCENE_SHOWN or newState == SCENE_SHOWING
		W.hud = W.scenes.hud or W.scenes.hudui or false
		W:Refresh()
	end)
end

local function OnLoaded(_, loadedName)
	if loadedName ~= NAME then
		return
	end
	EVENT_MANAGER:UnregisterForEvent(NAME, EVENT_ADD_ON_LOADED)
	WhichBarSaved = W.Sane(WhichBarSaved)
	W.saved = WhichBarSaved

	local window = WINDOW_MANAGER:CreateTopLevelWindow(NAME .. "Window")
	window:SetDrawTier(DT_HIGH)
	window:SetDrawLayer(DL_OVERLAY)
	window:SetMouseEnabled(false)
	W.window = window

	-- Without the HUD's scenes to follow, it is simply always there.
	W.scenes = { hud = showing(HUD_SCENE), hudui = showing(HUD_UI_SCENE) }
	W.hud = (not HUD_SCENE and not HUD_UI_SCENE) or W.scenes.hud or W.scenes.hudui
	watchScene(HUD_SCENE, "hud")
	watchScene(HUD_UI_SCENE, "hudui")
	W.inCombat = IsUnitInCombat ~= nil and IsUnitInCombat("player") or false

	W:Draw()
	W:Refresh()

	local function onBar()
		W:OnBar()
	end
	EVENT_MANAGER:RegisterForEvent(NAME, EVENT_ACTIVE_WEAPON_PAIR_CHANGED, onBar)
	EVENT_MANAGER:RegisterForEvent(NAME, EVENT_ACTION_SLOTS_ACTIVE_HOTBAR_UPDATED, onBar)
	EVENT_MANAGER:RegisterForEvent(NAME, EVENT_PLAYER_ACTIVATED, function()
		if HUD_SCENE or HUD_UI_SCENE then
			W.scenes = { hud = showing(HUD_SCENE), hudui = showing(HUD_UI_SCENE) }
			W.hud = W.scenes.hud or W.scenes.hudui
		end
		W:Draw()
		W:Refresh()
	end)
	EVENT_MANAGER:RegisterForEvent(NAME, EVENT_PLAYER_COMBAT_STATE, function(_, inCombat)
		W.inCombat = inCombat
		W:Refresh()
	end)

	SLASH_COMMANDS["/whichbar"] = W.Command
	SLASH_COMMANDS["/wb"] = W.Command
	addSettings()
end

EVENT_MANAGER:RegisterForEvent(NAME, EVENT_ADD_ON_LOADED, OnLoaded)
