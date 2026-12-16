-- VerticalCooldown: the global cooldown as a slim upright bar beside the reticle.
--
-- A framed bar with round ends. After a skill is cast it fills from the bottom over the
-- cooldown (or drains, if you prefer) and is full when the next skill can be cast. A notch
-- marks when to press a light attack so that it lands just before the next skill; the fill
-- above the notch is brighter. A long channelled skill fills over the whole channel instead.
-- Drawn from plain coloured rectangles, so the add-on ships no image files.
--
-- Change it from Settings > Add-ons (needs LibHarvensAddonSettings) or in chat:
--   /vc left 40   /vc right   /vc up 10   /vc down   /vc height 100   /vc width 12
--   /vc drain   /vc follow   /vc fore ff8800   /vc back 00000080
--   /vc weave 250   /vc ping   /vc combat   /vc ready   /vc reset

local NAME = "VerticalCooldown"

local V = {
	DEFAULTS = {
		x = 150, -- from the middle of the screen, in UI units
		y = 0,
		height = 84,
		width = 10,
		drain = false, -- start full and empty, instead of filling
		follow = true, -- fill in the active bar's colour: green in front, orange at the back
		fore = { 0.45, 0.88, 0.45, 1 },
		back = { 0, 0, 0, 0.45 },
		weave = 250, -- the light attack marker, in ms before the cooldown ends; 0 for none
		ping = false, -- move the marker earlier by your ping
		combatOnly = true,
		hideReady = false, -- show it only while the cooldown runs, not full and waiting
	},
	MIN_HEIGHT = 40,
	MAX_HEIGHT = 200,
	MIN_WIDTH = 6,
	MAX_WIDTH = 30,
	MAX_WEAVE = 500,
	FRAME = 1, -- how thick the frame is
	FINE = 2, -- rows drawn for each UI unit: 2 is one row a pixel on a 4K screen
	STEP = 20, -- how far "/vc left" moves it without a number
	PREVIEW_MS = 4000,
	PREVIEW_AT = 0.6, -- how full it is drawn while a setting is being changed
	LINGER_MS = 400, -- with "hide when ready": how long it stays once full, so a rotation does not blink
	GLOBAL_MS = 1000, -- the global cooldown, when the game doesn't say
	COLOURS = {
		front = { 0.45, 0.88, 0.45, 1 }, -- as WhichBar: green
		back = { 1, 0.55, 0.15, 1 }, -- orange
		frame = { 0.8, 0.8, 0.8, 0.7 },
	},
}
VerticalCooldown = V

local function round(n)
	return math.floor(n + 0.5)
end

local function clamp(n, low, high)
	return math.max(low, math.min(high, n))
end

local function even(n, low, high)
	return clamp(round(n / 2) * 2, low, high)
end

local function copy(colour)
	return { colour[1], colour[2], colour[3], colour[4] }
end

-- ---- the shape: rows of {x, y, width}, each one unit high, in a w by h box ----

function V.Capsule(w, h)
	local runs, r = {}, w / 2
	for y = 0, h - 1 do
		local centre, dy = y + 0.5, 0
		if centre < r then
			dy = r - centre
		elseif centre > h - r then
			dy = centre - (h - r)
		end
		local width = clamp(2 * round(math.sqrt(math.max(0, r * r - dy * dy))), 2, w)
		runs[#runs + 1] = { (w - width) / 2, y, width }
	end
	return runs
end

-- ---- what each row of the track shows ----

-- n rows from the top down, each "back", "fore", "lit" (fill past the weave point) or
-- "notch" (the weave marker). `progress` runs 0 (just cast) to 1 (ready); `weaveAt` is the
-- progress at which to press a light attack, or nil for no marker.
function V.Rows(n, progress, weaveAt, drain)
	local rows = {}
	for i = 1, n do
		local height = (n - i + 0.5) / n -- 0 at the bottom, 1 at the top
		local stands = drain and (1 - height) or height -- the progress this row stands for
		local filled
		if drain then
			filled = stands > progress
		else
			filled = stands < progress
		end
		if weaveAt and math.abs(stands - weaveAt) < 1 / n then
			rows[i] = "notch"
		elseif filled then
			rows[i] = (weaveAt and stands >= weaveAt) and "lit" or "fore"
		else
			rows[i] = "back"
		end
	end
	return rows
end

-- Where on the bar to press a light attack, as progress: so many ms before the end,
-- earlier still by the ping if that is switched on.
function V.WeavePoint(duration, saved, latency)
	if not saved.weave or saved.weave <= 0 or duration <= 0 then
		return nil
	end
	local lead = saved.weave + (saved.ping and (latency or 0) or 0)
	return math.max(0.1, 1 - lead / duration)
end

-- A brighter version of a colour, for the fill past the weave point.
function V.Lit(colour)
	return { (colour[1] + 1) / 2, (colour[2] + 1) / 2, (colour[3] + 1) / 2, colour[4] }
end

-- "ff8800" or "ff880080" (the last pair is how solid it is) as a colour, or nil.
function V.Hex(text)
	local hex = string.match(text or "", "^#?(%x+)$")
	if not hex or (#hex ~= 6 and #hex ~= 8) then
		return nil
	end
	local function part(i)
		return tonumber(string.sub(hex, i, i + 1), 16) / 255
	end
	return { part(1), part(3), part(5), #hex == 8 and part(7) or 1 }
end

-- ---- the game ----

local function now()
	return (GetGameTimeMilliseconds or GetFrameTimeMilliseconds)()
end

local FIRST_SLOT, LAST_SLOT = 3, 8 -- the five skills and the ultimate
local LIGHT_ATTACK_SLOT, HEAVY_ATTACK_SLOT = 1, 2

-- "front" or "back", as WhichBar works it out.
function V.Active()
	local hotbar = GetActiveHotbarCategory and GetActiveHotbarCategory()
	if hotbar ~= nil and hotbar == HOTBAR_CATEGORY_BACKUP then
		return "back"
	elseif hotbar ~= nil and hotbar == HOTBAR_CATEGORY_PRIMARY then
		return "front"
	end
	local pair = GetActiveWeaponPairInfo and GetActiveWeaponPairInfo()
	return pair == ACTIVE_WEAPON_PAIR_BACKUP and "back" or "front"
end

-- A channel that is broken off (by an attack, a block or a bar swap) is no longer being cast, so
-- its timer stops; the game's own cooldown, if one is still running, takes over.
function V.EndChannel()
	if V.cast and V.cast.channel then
		V.cast = nil
	end
end

-- A skill was pressed: remember when, and for how long if it is a long channel. The game's
-- own cooldown is used when it reports one; this covers channels and a game that doesn't.
function V.Used(slot)
	if slot == LIGHT_ATTACK_SLOT or slot == HEAVY_ATTACK_SLOT then
		V.EndChannel() -- an attack means the channel is over
		return false
	end
	if slot < FIRST_SLOT or slot > LAST_SLOT then
		return false
	end
	local duration, channel = V.GLOBAL_MS, false
	if GetAbilityCastInfo and GetSlotBoundId then
		local channelled, castTime = GetAbilityCastInfo(GetSlotBoundId(slot))
		if channelled and (castTime or 0) > V.GLOBAL_MS then
			duration, channel = castTime, true
		end
	end
	V.cast = { start = now(), duration = duration, channel = channel }
	return true
end

-- Where the cooldown is: progress 0 (just cast) to 1 (ready), how long it is in all, and
-- whether a light attack can be woven before the next skill (not during a channel).
function V.Read()
	if V.cast and V.cast.channel and IsBlockActive and IsBlockActive() then
		V.EndChannel()
	end
	local cast = V.cast
	local elapsed = cast and (now() - cast.start)
	if cast and elapsed >= cast.duration then
		V.cast, cast = nil, nil
	end
	if cast and cast.channel then
		return { progress = elapsed / cast.duration, duration = cast.duration, weave = false }
	end
	local longest, total = 0, 0
	for slot = FIRST_SLOT, LAST_SLOT do
		local remain, duration, global = GetSlotCooldownInfo(slot)
		if global and duration > 0 and remain > longest then
			longest, total = remain, duration
		end
	end
	if total > 0 then
		return { progress = clamp(1 - longest / total, 0, 1), duration = total, weave = true }
	end
	if cast then
		return { progress = elapsed / cast.duration, duration = cast.duration, weave = true }
	end
	return { progress = 1, duration = V.GLOBAL_MS, weave = true }
end

-- ---- settings kept between sessions ----

local function isColour(value)
	if type(value) ~= "table" then
		return false
	end
	for i = 1, 4 do
		if type(value[i]) ~= "number" or value[i] < 0 or value[i] > 1 then
			return false
		end
	end
	return true
end

-- What was saved, made safe to use: anything missing or broken becomes the usual value.
function V.Sane(saved)
	local out = {}
	saved = type(saved) == "table" and saved or {}
	for key, usual in pairs(V.DEFAULTS) do
		if type(usual) == "table" then
			out[key] = copy(isColour(saved[key]) and saved[key] or usual)
		elseif type(saved[key]) == type(usual) then
			out[key] = saved[key]
		else
			out[key] = usual
		end
	end
	return V.Limit(out)
end

function V.Limit(saved)
	saved.height = even(saved.height, V.MIN_HEIGHT, V.MAX_HEIGHT)
	saved.width = even(saved.width, V.MIN_WIDTH, V.MAX_WIDTH)
	saved.weave = clamp(round(saved.weave), 0, V.MAX_WEAVE)
	return saved
end

-- Where the window goes: the saved place, pulled back so all of it stays on the screen.
function V.Place(saved, screenWidth, screenHeight)
	local halfWide = math.max(0, math.floor(screenWidth / 2 - saved.width / 2))
	local halfHigh = math.max(0, math.floor(screenHeight / 2 - saved.height / 2))
	return clamp(saved.x, -halfWide, halfWide), clamp(saved.y, -halfHigh, halfHigh)
end

-- ---- drawing ----

local pools = {} -- rectangles by name, made once and reused

-- Lays `runs` out as rectangles (fine rows, V.FINE to a UI unit) and returns them.
local function lay(prefix, runs, inset, level)
	local unit = 1 / V.FINE
	local pool = pools[prefix] or {}
	pools[prefix] = pool
	for i, run in ipairs(runs) do
		local tex = pool[i]
		if not tex then
			tex = WINDOW_MANAGER:CreateControl(NAME .. prefix .. i, V.window, CT_TEXTURE)
			if tex.SetPixelRoundingEnabled then
				tex:SetPixelRoundingEnabled(false) -- a row between two pixels blends into both
			end
			pool[i] = tex
		end
		tex:SetDrawLevel(level)
		tex:ClearAnchors()
		tex:SetAnchor(TOPLEFT, V.window, TOPLEFT, inset + run[1] * unit, inset + run[2] * unit)
		tex:SetDimensions(run[3] * unit, unit)
		tex:SetHidden(false)
	end
	for i = #runs + 1, #pool do
		pool[i]:SetHidden(true)
	end
	return pool
end

-- Puts the window in its place and builds the frame and the track at the saved size.
function V:Layout()
	local saved, fine = self.saved, V.FINE
	local x, y = V.Place(saved, GuiRoot:GetWidth(), GuiRoot:GetHeight())
	saved.x, saved.y = x, y
	self.window:ClearAnchors()
	self.window:SetAnchor(CENTER, GuiRoot, CENTER, x, y)
	self.window:SetDimensions(saved.width, saved.height)
	local frame = V.Capsule(saved.width * fine, saved.height * fine)
	local colour = V.COLOURS.frame
	for i, tex in ipairs(lay("Frame", frame, 0, 0)) do
		if i <= #frame then
			tex:SetColor(colour[1], colour[2], colour[3], colour[4])
		end
	end
	local track = V.Capsule((saved.width - V.FRAME * 2) * fine, (saved.height - V.FRAME * 2) * fine)
	self.track = lay("Track", track, V.FRAME, 1)
	self.trackRows = #track
	self.painted = {} -- what each track row shows now
end

-- What to draw this frame: the cooldown, or a part-filled bar while a setting is changed.
function V:Showing()
	local reading = V.Read()
	if self.previewing and reading.progress >= 1 then
		reading.progress = V.PREVIEW_AT
	end
	return reading
end

-- Colours the track for a reading. Only rows whose state changed are touched.
function V:Paint(reading)
	local saved = self.saved
	local weaveAt = reading.weave and V.WeavePoint(reading.duration, saved, GetLatency and GetLatency() or 0) or nil
	local fore = saved.follow and V.COLOURS[V.Active()] or saved.fore
	local colours = { back = saved.back, fore = fore, lit = V.Lit(fore), notch = V.COLOURS.frame }
	local rows = V.Rows(self.trackRows, clamp(reading.progress, 0, 1), weaveAt, saved.drain)
	local notches = 0
	for i, state in ipairs(rows) do
		if state == "notch" then
			notches = notches + 1
		end
		if self.painted[i] ~= state then
			local c = colours[state]
			self.track[i]:SetColor(c[1], c[2], c[3], c[4])
			self.painted[i] = state
		end
	end
	self.drawn = { notches = notches }
end

-- Draws everything afresh: after a move, a resize, a colour change or a bar swap.
function V:Redraw()
	self:Layout()
	self:Paint(self:Showing())
end

-- A cooldown is running, or one ended a moment ago.
function V:Busy()
	if V.Read().progress < 1 then
		return true
	end
	return self.endsAt ~= nil and now() - self.endsAt < V.LINGER_MS
end

-- One frame of a running cooldown. Stops itself when the cooldown is over; with "hide when
-- ready" it watches a moment longer, then hides the bar.
function V:Tick()
	local reading = self:Showing()
	self:Paint(reading)
	local real = V.Read()
	local ready = real.progress >= 1
	if not ready then
		self.endsAt = now() + (1 - real.progress) * real.duration
	elseif self.endsAt and self.endsAt > now() then
		self.endsAt = now() -- it ended sooner than it was going to: a channel was broken off
	end
	if ready and not (self.saved.hideReady and self:Busy()) then
		self.window:SetHandler("OnUpdate", nil)
		self.running = false
	end
	if self.saved.hideReady then
		self:Refresh()
	end
end

function V:Start()
	if not self.running then
		self.running = true
		self.window:SetHandler("OnUpdate", function()
			V:Tick()
		end)
	end
	self:Tick()
end

-- Shown with the HUD and, unless that is switched off, only in a fight; with "hide when ready",
-- only while a cooldown runs and for a moment after. And always for a few seconds after a
-- setting changes, so it can be placed and coloured from a menu.
function V:Refresh()
	if not self.window then
		return
	end
	local wanted = self.hud
		and (not self.saved.combatOnly or self.inCombat)
		and (not self.saved.hideReady or self:Busy())
	self.window:SetHidden(not (wanted or self.previewing))
end

function V:Preview()
	self.previewing = true
	EVENT_MANAGER:UnregisterForUpdate(NAME .. "Preview")
	EVENT_MANAGER:RegisterForUpdate(NAME .. "Preview", V.PREVIEW_MS, function()
		EVENT_MANAGER:UnregisterForUpdate(NAME .. "Preview")
		V.previewing = false
		V:Paint(V:Showing())
		V:Refresh()
	end)
end

-- After any change to the settings: redraw it and show it for a moment.
function V:Changed()
	V.Limit(self.saved)
	self:Preview()
	self:Redraw()
	self:Refresh()
end

function V:Reset()
	for key, usual in pairs(V.DEFAULTS) do
		self.saved[key] = type(usual) == "table" and copy(usual) or usual
	end
	self:Changed()
end

function V:SetColour(key, colour)
	self.saved[key] = colour
	if key == "fore" then
		self.saved.follow = false -- a colour of your own replaces the bar's
	end
	self:Changed()
end

-- ---- chat ----

local HELP = "VerticalCooldown: /vc left, right, up or down (add a number for how far); /vc height 40-200; "
	.. "/vc width 6-30; /vc drain; /vc follow (the active bar's colour); /vc fore ff8800; /vc back 00000080; "
	.. "/vc weave 0-500 (the light attack marker, in ms; 0 for none); /vc ping; /vc combat; /vc ready (hide it when nothing is cooling down); /vc reset"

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
local NUMBERS = { height = "height", h = "height", width = "width", w = "width", weave = "weave" }
local SWITCHES = { drain = "drain", follow = "follow", ping = "ping", combat = "combatOnly", ready = "hideReady" }
local COLOUR_KEYS = { fore = "fore", back = "back" }

function V.Command(text)
	local word, rest = string.match(string.lower(text or ""), "^%s*(%a+)%s*(%S*)")
	local amount = tonumber(rest)
	local saved = V.saved
	if MOVES[word] then
		local step = amount or V.STEP
		saved.x = saved.x + MOVES[word][1] * step
		saved.y = saved.y + MOVES[word][2] * step
		V:Changed()
	elseif NUMBERS[word] and amount then
		saved[NUMBERS[word]] = amount
		V:Changed()
	elseif SWITCHES[word] then
		saved[SWITCHES[word]] = not saved[SWITCHES[word]]
		V:Changed()
	elseif COLOUR_KEYS[word] then
		local colour = V.Hex(rest)
		if colour then
			V:SetColour(COLOUR_KEYS[word], colour)
		else
			say("VerticalCooldown: a colour is six figures such as ff8800, or eight to make it see-through (00000080).")
		end
	elseif word == "reset" then
		V:Reset()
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
	local function slider(label, tooltip, key, low, high, step, unit)
		return {
			type = lib.ST_SLIDER,
			label = label,
			tooltip = tooltip,
			min = low,
			max = high,
			step = step,
			format = "%d",
			unit = unit or "",
			default = V.DEFAULTS[key],
			getFunction = function()
				return V.saved[key]
			end,
			setFunction = function(value)
				V.saved[key] = value
				V:Changed()
			end,
		}
	end
	local function switch(label, tooltip, key)
		return {
			type = lib.ST_CHECKBOX,
			label = label,
			tooltip = tooltip,
			default = V.DEFAULTS[key],
			getFunction = function()
				return V.saved[key]
			end,
			setFunction = function(value)
				V.saved[key] = value and true or false
				V:Changed()
			end,
		}
	end
	local function colour(label, tooltip, key)
		return {
			type = lib.ST_COLOR,
			label = label,
			tooltip = tooltip,
			default = copy(V.DEFAULTS[key]),
			getFunction = function()
				local c = V.saved[key]
				return c[1], c[2], c[3], c[4]
			end,
			setFunction = function(r, g, b, a)
				V:SetColour(key, { r, g, b, a or 1 })
			end,
		}
	end
	panel:AddSettings({
		slider("Left and right", "0 is the middle of the screen. The bar shows for a few seconds as you change it.", "x", -halfWide, halfWide, 10),
		slider("Up and down", "0 is the middle of the screen. Lower numbers are higher up.", "y", -halfHigh, halfHigh, 10),
		slider("Height", "How tall the bar is. 84 matches WhichBar.", "height", V.MIN_HEIGHT, V.MAX_HEIGHT, 4),
		slider("Width", "How wide the bar is.", "width", V.MIN_WIDTH, V.MAX_WIDTH, 2),
		switch("Drain instead of fill", "Off: the bar fills up and is full when you can cast. On: it starts full and empties.", "drain"),
		switch("Colour follows the active bar", "Green on the front bar and orange on the back bar, as WhichBar. Off: your own fill colour.", "follow"),
		colour("Fill colour", "Your own colour for the fill. Choosing one switches off following the active bar.", "fore"),
		colour("Back colour", "The colour of the empty part of the bar.", "back"),
		slider("Weave marker", "A notch this long before the cooldown ends: press a light attack as the fill reaches it. 0 for no marker.", "weave", 0, V.MAX_WEAVE, 25, " ms"),
		switch("Marker follows your ping", "Moves the marker earlier by your ping, so a slow connection gets more notice.", "ping"),
		switch("Only in combat", "Hide the bar when you are not in a fight.", "combatOnly"),
		switch("Hide when ready", "Off: in a fight the bar stays, full, while you can cast. On: it shows only while the cooldown runs and goes a moment after it is full.", "hideReady"),
		{
			type = lib.ST_BUTTON,
			label = "Put it back",
			buttonText = "Put it back",
			tooltip = "Back to where it started, at the size and in the colours it started.",
			clickHandler = function()
				V:Reset()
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
		V.scenes[key] = newState == SCENE_SHOWN or newState == SCENE_SHOWING
		V.hud = V.scenes.hud or V.scenes.hudui or false
		V:Refresh()
	end)
end

local function OnLoaded(_, loadedName)
	if loadedName ~= NAME then
		return
	end
	EVENT_MANAGER:UnregisterForEvent(NAME, EVENT_ADD_ON_LOADED)
	VerticalCooldownSaved = V.Sane(VerticalCooldownSaved)
	V.saved = VerticalCooldownSaved

	local window = WINDOW_MANAGER:CreateTopLevelWindow(NAME .. "Window")
	window:SetDrawTier(DT_HIGH)
	window:SetDrawLayer(DL_OVERLAY)
	window:SetMouseEnabled(false)
	V.window = window

	-- Without the HUD's scenes to follow, it is simply there whenever combat allows.
	V.scenes = { hud = showing(HUD_SCENE), hudui = showing(HUD_UI_SCENE) }
	V.hud = (not HUD_SCENE and not HUD_UI_SCENE) or V.scenes.hud or V.scenes.hudui
	watchScene(HUD_SCENE, "hud")
	watchScene(HUD_UI_SCENE, "hudui")
	V.inCombat = IsUnitInCombat ~= nil and IsUnitInCombat("player") or false
	V.bar = V.Active()

	V:Redraw()
	V:Refresh()

	EVENT_MANAGER:RegisterForEvent(NAME, EVENT_ACTION_SLOT_ABILITY_USED, function(_, slot)
		if V.Used(slot) then
			V:Start()
		end
	end)
	EVENT_MANAGER:RegisterForEvent(NAME, EVENT_ACTION_UPDATE_COOLDOWNS, function()
		V:Start()
	end)
	local function onBar()
		local bar = V.Active()
		if bar ~= V.bar then
			V.bar = bar
			V.EndChannel() -- a bar swap breaks off a channel
			V.painted = {}
			V:Paint(V:Showing())
		end
	end
	EVENT_MANAGER:RegisterForEvent(NAME, EVENT_ACTIVE_WEAPON_PAIR_CHANGED, onBar)
	EVENT_MANAGER:RegisterForEvent(NAME, EVENT_ACTION_SLOTS_ACTIVE_HOTBAR_UPDATED, onBar)
	EVENT_MANAGER:RegisterForEvent(NAME, EVENT_PLAYER_ACTIVATED, function()
		if HUD_SCENE or HUD_UI_SCENE then
			V.scenes = { hud = showing(HUD_SCENE), hudui = showing(HUD_UI_SCENE) }
			V.hud = V.scenes.hud or V.scenes.hudui
		end
		V.bar = V.Active()
		V:Redraw()
		V:Refresh()
	end)
	EVENT_MANAGER:RegisterForEvent(NAME, EVENT_PLAYER_COMBAT_STATE, function(_, inCombat)
		V.inCombat = inCombat
		V:Refresh()
	end)

	SLASH_COMMANDS["/verticalcooldown"] = V.Command
	SLASH_COMMANDS["/vc"] = V.Command
	addSettings()
end

EVENT_MANAGER:RegisterForEvent(NAME, EVENT_ADD_ON_LOADED, OnLoaded)
