-- An extra page on the utility wheel (hold D-pad up on a console), listing the registered costumes: the page after the
-- pages that are there when it is installed (the game's own, and those of add-ons that were installed earlier).
--
-- ---------------------------------------------------------------------------------------
-- HOW THE PAGE GETS THERE WITHOUT TOUCHING THE CLIENT'S CODE
-- ---------------------------------------------------------------------------------------
--
-- (The design of PB's Equipment Changer's and PB's Quick Chat's wheel pages.)
--
-- Add-on Lua is insecure code. A client closure created while an add-on frame is on the stack is untrusted for good, so
-- wrapping a client function that builds a screen can poison the callbacks that function creates. The utility wheel's
-- PopulateMenu is exactly such a function: its entries call SetCurrentQuickslot, OnSlotUp and PlayEmoteByIndex. So
-- nothing here wraps PopulateMenu, ShowMenu, CycleLeft or CycleRight. Instead:
--
--   1. Five pure getters on the wheel object are replaced (page index arithmetic and "which hotbar category is this
--      page"). They read a field and return a number; they create no closure and call no game function. The client's
--      list of pages is a local table, so the pages are learned once by asking the getter that is in place.
--   2. The extra page is, to the client, a stand-in category (the emote wheel when it exists), so the client builds it
--      from client frames. SecurePostHook then runs after the client's PopulateMenu and rewrites the entries it just
--      made: plain data in a table the client reads next. The same after SetupEntryControl (to take back what the
--      stand-in slot would have drawn) and after RefreshCategories (the names of the pages).
--   3. More than eight entries: plain tables appended to the same list, before the menu lays it out. The client's
--      set-up of an entry reads data.slotNum against the stand-in category, so slotNum stays a place 1 to 8; the
--      costume's number is data.index. With more than eight, the names beside the icons are smaller and moved outward.
--   4. Choosing a costume is the client's own selection: releasing D-pad up calls the entry's callback, which is ours.
--
-- If SecurePostHook does not exist, the page is not installed at all. There is deliberately no fallback to a wrapper.
--
-- Main.lua registers for EVENT_PLAYER_ACTIVATED at file load, and handlers run in the order they were registered.

local A, S = PBS_COSTUME_CHANGER, PBS_COSTUME_CHANGER_STRINGS

-- restyled: entry controls whose name this add-on made smaller (the client reuses the controls for its own pages)
A.wheel = { installed = false, active = false, why = "not installed yet", errors = 0, restyled = {} }

local MAX_HOOK_ERRORS = 3
local WORN_COLOR = { r = 1, g = 0.84, b = 0.25 } -- the centre name of what is being worn
local WORN_MARKUP, MUTED_MARKUP = "|cFFD640", "|c8A8A8A"

-- The names beside the icons. The client's own font (ZoFontGamepad54, utilitywheel_gamepad.xml) up to eight; with more
-- they get a smaller font and are placed outward along the entry's own spoke (PB's Quick Chat's geometry).
local CLIENT_FONT = "ZoFontGamepad54"
local CROWDED_FONTS = { { 16, "ZoFontGamepad34" }, { 20, "ZoFontGamepad27" }, { math.huge, "ZoFontGamepad22" } }
local LABEL_RADIUS = 44 -- from the icon's centre to the name, in the entry control's units
local TOP_RADIUS = 62 -- the same for the entries straight above and below the centre, whose names are centred

local function Raw(tbl, name)
	return type(tbl) == "table" and type(rawget(tbl, name)) == "function"
end

-- Run a hook body so that an error in it never reaches the client's wheel.
local function Guarded(fn, ...)
	local ok, err = pcall(fn, ...)
	if not ok then
		local w = A.wheel
		w.errors = w.errors + 1
		w.lastError = tostring(err)
		if w.errors >= MAX_HOOK_ERRORS then
			w.active = false
			w.why = "switched off after errors: " .. w.lastError
		end
	end
end

-- How many pages the wheel has, and their categories, asked of the getters in place with a stand-in table that holds only
-- the index. The page count is the length of the cycle GetNextHotbarCategoryIndex walks from page 1 (the client's wraps
-- with % NUM_UTILITY_WHEEL_CATEGORIES + 1): a PS5 after the 12.2 update answered GetHotbarCategory with a category for
-- every index up to 20, so "ask until it says nil" counted 20 pages and the page was refused (measured by PB's Quick Chat,
-- 2026-12-22). Only when the cycle cannot be read is the old way used. What was answered is kept for the status.
local MAX_PAGES = 20

local function LearnPages(wheel, w)
	local getCategory, getNext = wheel.GetHotbarCategory, wheel.GetNextHotbarCategoryIndex
	if type(getCategory) ~= "function" or type(getNext) ~= "function" then
		return nil, "the wheel's page getters are not as expected"
	end
	local function ask(fn, i)
		local ok, value = pcall(fn, { currentHotbarCategoryIndex = i })
		if ok then
			return value
		end
		return nil, value
	end
	local cycle, steps = nil, {}
	local index = 1
	for step = 1, MAX_PAGES do
		local nextIndex = ask(getNext, index)
		steps[#steps + 1] = tostring(nextIndex)
		if nextIndex == 1 then
			cycle = step
			break
		end
		if nextIndex ~= index + 1 then
			break
		end
		index = nextIndex
	end
	local answers = {}
	for i = 1, MAX_PAGES do
		local cat, err = ask(getCategory, i)
		if err then
			w.learned = { cycle = cycle, next = table.concat(steps, ","), categories = table.concat(answers, ",") }
			return nil, "asking for the wheel's pages failed: " .. tostring(err)
		end
		answers[i] = tostring(cat)
		if cat == nil then
			break
		end
	end
	w.learned = { cycle = cycle, next = table.concat(steps, ","), categories = table.concat(answers, ",") }
	local count = cycle
	if not count then
		count = 0
		while count < MAX_PAGES and answers[count + 1] and answers[count + 1] ~= "nil" do
			count = count + 1
		end
		if count < 1 or count >= MAX_PAGES then
			return nil, string.format("the wheel has an unexpected number of pages (next page from 1: %s; categories 1-%d: %s)", w.learned.next, #answers, w.learned.categories)
		end
	end
	local cats = {}
	for i = 1, count do
		local cat = ask(getCategory, i)
		if cat == nil then
			return nil, string.format("page %d of %d has no category (categories: %s)", i, count, w.learned.categories)
		end
		cats[i] = cat
	end
	w.learned.count = count
	return cats
end

function A:InstallWheel()
	local w = self.wheel
	if w.installed then
		return true
	end
	w.attempts = (w.attempts or 0) + 1
	w.retryable = false
	if not self.sv.wheel then
		w.why = "off in the settings"
		return false
	end
	local probe = self.sv.probe
	-- "bad" is written only after STRIKES_TO_DISABLE start-ups in a row that found the wheel's mark left over
	-- (Core.lua, Sanitize); a clean close of the wheel resets the count, the panel's retry button forgets it.
	if probe.wheel == "bad" then
		w.why = S.whyEarlier
		return false
	end

	local wheel, shared, gamepad = UTILITY_WHEEL_GAMEPAD, ZO_UtilityWheel_Shared, ZO_UtilityWheel_Gamepad
	if type(wheel) ~= "table" or type(shared) ~= "table" or type(gamepad) ~= "table" then
		w.why = "the client's utility wheel does not exist"
		w.retryable = true
		return false
	end
	if type(SecurePostHook) ~= "function" then
		w.why = "SecurePostHook does not exist"
		return false
	end
	for _, name in ipairs({ "PopulateMenu", "RefreshCategories", "PrepareForInteraction" }) do
		if not Raw(shared, name) then
			w.why = "ZO_UtilityWheel_Shared." .. name .. " is not as expected"
			return false
		end
	end
	for _, name in ipairs({ "SetupEntryControl", "StopInteraction" }) do
		if not Raw(gamepad, name) then
			w.why = "ZO_UtilityWheel_Gamepad." .. name .. " is not as expected"
			return false
		end
	end
	for _, name in ipairs({ "GetHotbarCategory", "GetNextHotbarCategoryIndex", "GetPreviousHotbarCategoryIndex", "GetNextHotbarCategory", "GetPreviousHotbarCategory" }) do
		if type(wheel[name]) ~= "function" then
			w.why = "the wheel's " .. name .. " is not as expected"
			return false
		end
	end
	if type(wheel.menu) ~= "table" or type(wheel.menu.entries) ~= "table" then
		w.why = "the wheel's radial menu is not as expected"
		w.retryable = true
		return false
	end

	local cats, learnWhy = LearnPages(wheel, w)
	if not cats then
		w.why = learnWhy
		return false
	end
	local count = #cats
	local ours = count + 1
	local standIn = cats[count]
	if type(HOTBAR_CATEGORY_EMOTE_WHEEL) == "number" then
		for _, cat in ipairs(cats) do
			if cat == HOTBAR_CATEGORY_EMOTE_WHEEL then
				standIn = cat
			end
		end
	end

	self.sv.pending = "wheel"
	local ok, err = pcall(function()
		local function pages()
			return w.active and count + 1 or count
		end
		-- The category the client builds the page at `index` from.
		local function categoryAt(index)
			if index == ours then
				return standIn
			end
			return cats[index]
		end

		-- 1. the pure getters
		-- (an index above pages() can only be left over from the moment the page was switched off)
		wheel.GetNextHotbarCategoryIndex = function(self)
			local index = self.currentHotbarCategoryIndex
			if index >= pages() then
				return 1
			end
			return index + 1
		end
		wheel.GetPreviousHotbarCategoryIndex = function(self)
			local index = self.currentHotbarCategoryIndex
			if index <= 1 or index > pages() then
				return pages()
			end
			return index - 1
		end
		wheel.GetHotbarCategory = function(self)
			return categoryAt(self.currentHotbarCategoryIndex)
		end
		wheel.GetNextHotbarCategory = function(self)
			return categoryAt(self:GetNextHotbarCategoryIndex())
		end
		wheel.GetPreviousHotbarCategory = function(self)
			return categoryAt(self:GetPreviousHotbarCategoryIndex())
		end

		local function onOurPage(self)
			return w.active and self == wheel and self.currentHotbarCategoryIndex == ours
		end

		-- 2. data rewritten after the client has built the page
		SecurePostHook(shared, "PopulateMenu", function(self)
			-- every opening and every page: give the pooled controls their font back before anything is set up, so
			-- that another add-on that remembers a control's font never remembers ours
			if self == wheel and next(w.restyled) then
				Guarded(A.RestoreLabels, A)
			end
			if onOurPage(self) then
				Guarded(A.FillWheelPage, A, self)
			end
		end)
		SecurePostHook(shared, "RefreshCategories", function(self)
			if w.active and self == wheel then
				Guarded(A.LabelWheelPages, A, self, ours)
			end
		end)
		SecurePostHook(gamepad, "SetupEntryControl", function(self, entryControl, data)
			if w.active and type(data) == "table" and data.pbcc then
				Guarded(A.TouchWheelEntry, A, entryControl, data)
			end
		end)
		SecurePostHook(shared, "PrepareForInteraction", function(self)
			if w.active and A.sv.wheelFirst and self == wheel then
				self.currentHotbarCategoryIndex = ours
			end
		end)
		-- The wheel closed without the client's error screen: forget the "in use" mark (see FillWheelPage) and
		-- the strikes against the page.
		SecurePostHook(gamepad, "StopInteraction", function(self)
			if A.sv.pending == "wheelUse" then
				A.sv.pending = nil
				A.sv.strikes.wheel = nil
			end
		end)
	end)
	self.sv.pending = nil
	if not ok then
		w.why = "installing failed: " .. tostring(err)
		-- some of it may have been installed; leave the page off
		return false
	end

	w.installed, w.active, w.why = true, true, "installed"
	w.pages, w.ours, w.standIn = count, ours, standIn
	probe.wheel = "ok"
	return true
end

-- After the player asked to forget what was learned, or turned the page on: try to put the page in at once.
function A:RetryWheel()
	local w = self.wheel
	if not w.installed then
		self:InstallWheel()
		self:Print("wheel page: %s (%s)", w.installed and "on" or "off", w.why)
	end
end

-- The client's wheel may not exist yet at the first activation of a login; look again a little later (twice at
-- most per activation) when that is the only thing missing.
local RETRY_DELAYS_MS = { 5000, 20000 }

function A:ScheduleWheelRetry()
	local w = self.wheel
	if w.installed or not w.retryable or type(zo_callLater) ~= "function" then
		return
	end
	w.retryToken = (w.retryToken or 0) + 1
	local token = w.retryToken
	for _, delay in ipairs(RETRY_DELAYS_MS) do
		zo_callLater(function()
			if token == w.retryToken and not w.installed then
				self:InstallWheel()
			end
		end, delay)
	end
end

-- The page's entries: what the client built from the stand-in category, rewritten as the costumes.
function A:FillWheelPage(wheel)
	local entries = wheel.menu and wheel.menu.entries
	if type(entries) ~= "table" then
		return
	end
	-- If the client's error screen ever follows this and the player reloads, the file still says "wheelUse": that is a
	-- strike against the page (Sanitize, InstallWheel). StopInteraction clears the mark and the strikes.
	self.sv.pending = "wheelUse"
	local emptyName = ZO_UTILITY_SLOT_EMPTY_STRING or S.wheelEmpty
	local emptyIcon = ZO_UTILITY_SLOT_EMPTY_TEXTURE or self.DEFAULT_ICON
	local total, limited = self:WheelEntryCount()
	local crowded = total > self.PAGE_SIZE
	local built = #entries
	local shown = math.max(total, built) -- how many entries the menu will lay out
	local items = self:HasItemEntries() and self:CostumeItems() or nil
	-- Everything that can fail is done first into a plan of our own; only when it is complete is the client's list
	-- written, with plain assignments. An error half way must not leave the layout a half-made entry.
	local plan = {}
	for index = 1, shown do
		local slotNum = (index - 1) % self.PAGE_SIZE + 1
		local costume = index <= total and self:Entry(index) or nil
		if costume then
			local name, state = self:EntryName(costume), self:EntryState(costume, items)
			local usable = state == "worn" or state == "changed" or state == "ready"
			local label = A.ShortText(name, A.MAX_LABEL_CHARS)
			if state == "worn" then
				label = WORN_MARKUP .. label .. "|r"
			elseif not usable then
				label = MUTED_MARKUP .. label .. "|r"
			end
			plan[index] = {
				name = state == "worn" and { name, WORN_COLOR } or name,
				icon = self:EntryIcon(costume),
				callback = function()
					A:Wear(index, "wheel")
				end,
				data = { slotNum = slotNum, index = index, count = shown, name = label, pbcc = true, crowded = crowded, muted = not usable },
			}
		else
			plan[index] = {
				name = emptyName,
				icon = emptyIcon,
				data = { slotNum = slotNum, index = index, count = shown, name = "", pbcc = true, empty = true, crowded = crowded },
			}
		end
	end
	for index, item in ipairs(plan) do
		local entry = entries[index]
		if entry == nil then
			entry = {}
			entries[index] = entry
		end
		entry.name = item.name
		entry.inactiveIcon, entry.activeIcon = item.icon, item.icon
		entry.callback = item.callback
		entry.data = item.data
	end
	local w = self.wheel
	w.entries, w.limited, w.built = total, limited, built
end

-- The three names the wheel shows for pages: the current one in the middle, the neighbours at the bottom.
function A:LabelWheelPages(wheel, ours)
	local title = S.wheelTitle
	if wheel.currentHotbarCategoryIndex == ours and wheel.categoryLabel then
		wheel.categoryLabel:SetText(title)
	end
	if wheel:GetNextHotbarCategoryIndex() == ours and wheel.nextCategoryName then
		wheel.nextCategoryName:SetText(title)
	end
	if wheel:GetPreviousHotbarCategoryIndex() == ours and wheel.previousCategoryName then
		wheel.previousCategoryName:SetText(title)
	end
end

-- The client set the entry up for a slot of the stand-in category: take back what that would have drawn.
function A:TouchWheelEntry(entryControl, data)
	if entryControl.count then
		entryControl.count:SetHidden(true)
	end
	if entryControl.icon then
		entryControl.icon:SetDesaturation(data.muted and 1 or 0)
	end
	if entryControl.cooldown then
		entryControl.cooldown:ResetCooldown()
		entryControl.cooldown:SetHidden(true)
	end
	local label = entryControl.label
	if label then
		local keysShown = false
		if ZO_AreTogglableWheelsEnabled then
			local ok, value = pcall(ZO_AreTogglableWheelsEnabled)
			keysShown = ok and value == true
		end
		if data.crowded then
			self:CrowdLabel(entryControl, data)
		end
		label:SetText(data.name or "")
		label:SetHidden(data.empty == true or keysShown)
	end
end

-- Make the name beside an icon small and put it outward along the entry's spoke. The client anchors the name to the
-- left or right of the icon before it calls the entry's setup (zo_radialmenu.lua, PerformLayout), and does so again
-- at every layout, so only the font has to be put back (RestoreLabels).
function A:CrowdLabel(entryControl, data)
	local label, icon = entryControl.label, entryControl.icon
	if not (label and icon) or not data.count then
		return
	end
	self.wheel.restyled[entryControl] = true
	-- PB's Quick Chat restyles the same pooled controls; this one is ours now, so it must not put its font back on it
	local chat = PBS_QUICK_CHAT
	if type(chat) == "table" and type(chat.wheel) == "table" and type(chat.wheel.restyled) == "table" then
		chat.wheel.restyled[entryControl] = nil
	end
	for _, step in ipairs(CROWDED_FONTS) do
		if data.count <= step[1] then
			label:SetFont(step[2])
			break
		end
	end
	-- the client's angle of entry i of n: i * 2pi / n, counted from straight down; x = sin, y = cos (y down)
	local angle = data.index * 2 * math.pi / data.count
	local x, y = math.sin(angle), math.cos(angle)
	label:ClearAnchors()
	if x > 0.01 then
		label:SetAnchor(LEFT, icon, CENTER, x * LABEL_RADIUS, y * LABEL_RADIUS)
	elseif x < -0.01 then
		label:SetAnchor(RIGHT, icon, CENTER, x * LABEL_RADIUS, y * LABEL_RADIUS)
	elseif y > 0 then
		label:SetAnchor(TOP, icon, CENTER, 0, TOP_RADIUS)
	else
		label:SetAnchor(BOTTOM, icon, CENTER, 0, -TOP_RADIUS)
	end
end

-- Give the controls back the client's font.
function A:RestoreLabels()
	local restyled = self.wheel.restyled
	for entryControl in pairs(restyled) do
		restyled[entryControl] = nil
		if entryControl.label then
			entryControl.label:SetFont(CLIENT_FONT)
		end
	end
end

function A:WheelStatusLines()
	local w = self.wheel
	local lines = {}
	lines[#lines + 1] = string.format("wheel page: %s (%s)", (w.installed and w.active) and "on" or "off", w.why)
	lines[#lines + 1] = string.format("wheel install attempts: %d; strikes against the page: %s (off at %d)", w.attempts or 0, tostring(self.sv.strikes.wheel or 0), self.STRIKES_TO_DISABLE)
	if w.installed then
		lines[#lines + 1] = string.format("wheel pages: %d in place before this one + this one as page %d; stand-in category %s", w.pages, w.ours, tostring(w.standIn))
	end
	if w.entries then
		lines[#lines + 1] = string.format("wheel entries at the last opening: %d (the client built %d)%s", w.entries, w.built or 0, w.limited and "; cut because toggleable wheels are on" or "")
	end
	if w.errors > 0 then
		lines[#lines + 1] = string.format("wheel errors: %d, last: %s", w.errors, tostring(w.lastError))
	end
	if w.learned then
		lines[#lines + 1] = string.format("wheel pages as asked: %s pages (cycle %s); next page from 1: %s; categories: %s", tostring(w.learned.count or "?"), tostring(w.learned.cycle or "none"), tostring(w.learned.next), tostring(w.learned.categories))
	end
	return lines
end

A.MARK("Wheel")
