-- An extra page on the utility wheel (hold D-pad up on a console), listing the messages (8 to 24: "slotCount"). It is the page
-- that comes right after Emotes, the last page of the game's own wheel -- or, with the "wheelHead" option, the
-- first page (the client always opens the wheel on page 1, so the wheel then opens on this page, and the game's
-- own pages are one step further on).
--
-- ---------------------------------------------------------------------------------------
-- HOW THE PAGE GETS THERE WITHOUT TOUCHING THE CLIENT'S CODE
-- ---------------------------------------------------------------------------------------
--
-- (The same design as PB's Equipment Changer's wheel page, which is the one that has been on a PS5.)
--
-- Add-on Lua is insecure code. A client closure created while an add-on frame is on the stack is untrusted
-- for good, so wrapping a client function that builds a screen (ZO_PostHook, or replacing a method with a
-- function that calls the original) can poison the callbacks that function creates. The utility wheel's
-- PopulateMenu is exactly such a function: its entries call SetCurrentQuickslot, OnSlotUp and
-- PlayEmoteByIndex. Breaking those would break the player's quickslots.
--
-- So nothing here wraps PopulateMenu, ShowMenu, CycleLeft or CycleRight. Three things are done instead:
--
--   1. Five pure getters on the wheel object are replaced: the page index arithmetic and the lookups of
--      "which hotbar category is this page". They read a field and return a number; they create no closure
--      and call no game function, and the client's own CycleRight, CycleLeft and PopulateMenu keep running
--      in client frames and simply see one page more. The client keeps its list of pages in a local
--      table, so the pages are learned once by asking the original getter.
--
--   2. The extra page is, to the client, a stand-in category (the emote wheel when it exists), so the
--      client builds the page from client frames. SecurePostHook then runs after the client's PopulateMenu
--      and rewrites the entries it just made: plain data in a table the client reads next (name, icon,
--      callback). No wrapper is installed around the client's function. The same is done after
--      SetupEntryControl (to blank the stack count and cooldown the stand-in slot would have drawn) and
--      after RefreshCategories (the names of the neighbouring pages).
--
--   3. More than eight messages: the client builds the page with eight entries, and ZO_RadialMenu lays out as many
--      as the menu's entry list holds when it is shown, after PopulateMenu (ZO_RadialMenuController:ShowMenu is
--      Clear, PopulateMenu, Show), spreading them evenly round the circle. So the hook that rewrites the eight also
--      appends plain entry tables to that list (no client function is called, as with the rewrite itself). With more
--      than eight entries the names beside the icons are made smaller and moved outward (CrowdLabel). The
--      count is read every time the wheel opens, so changing it needs no reload. The client's setup of an entry
--      reads data.slotNum against the stand-in category (GetSlotItemCount, GetSlotCooldownInfo...), so slotNum of
--      the added entries stays a place on the real page, 1 to 8; the message number is data.index.
--
--   4. Choosing a message is the client's own selection: releasing D-pad up calls the entry's callback, which is
--      ours, and which only puts the text into the chat box (Chat.lua).
--
-- If SecurePostHook does not exist, the page is not installed at all. There is deliberately no fallback to
-- a Lua wrapper.
--
-- ---------------------------------------------------------------------------------------
-- WHEN ANOTHER ADD-ON ADDS A PAGE TOO (PB's Equipment Changer does)
-- ---------------------------------------------------------------------------------------
--
-- The pages are learned by asking the getter that is in place, so a page that an earlier add-on added is
-- simply one of "the client's" pages, and this one comes after it. Which one is installed first is decided by
-- the order of the EVENT_PLAYER_ACTIVATED handlers, and the handlers run in the order they were registered:
-- Main.lua registers this add-on's at file load, before any add-on's EVENT_ADD_ON_LOADED has fired (the client
-- runs all the files first), while an add-on that registers inside its own EVENT_ADD_ON_LOADED comes after it.
-- So this page is the one right after Emotes and the other add-on's page follows it.

local A, S = PBS_QUICK_CHAT, PBS_QUICK_CHAT_STRINGS

-- restyled: entry control -> the font it had, for the controls whose name this add-on made smaller (the client
-- reuses the controls for its own pages)
A.wheel = { installed = false, active = false, why = "not installed yet", errors = 0, restyled = {} }

local DEFAULT_ICON = "EsoUI/Art/Icons/icon_missing.dds"
local MAX_HOOK_ERRORS = 3

-- The names beside the icons with more than eight entries. The client's own font (ZoFontGamepad54) with its
-- left-of-icon / right-of-icon placement runs the names into the neighbouring entries, so they get a smaller font
-- and are placed outward along the entry's own spoke. Checked as geometry (radius 250, entry scale 0.75, 24 entries
-- of 13 full-width characters): no name overlaps another name or an icon. Not measured on a PS5.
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

	-- The pages in place now, learned by asking the getter about a stand-in table that holds only the index.
	local getCategory = wheel.GetHotbarCategory
	local cats = {}
	for i = 1, 20 do
		local ok, cat = pcall(getCategory, { currentHotbarCategoryIndex = i })
		if not ok then
			w.why = "asking for the wheel's pages failed: " .. tostring(cat)
			return false
		end
		if cat == nil then
			break
		end
		cats[i] = cat
	end
	local count = #cats
	if count < 1 or count >= 20 then
		w.why = "the wheel has an unexpected number of pages: " .. tostring(count)
		return false
	end
	-- The head of the wheel (the "wheelHead" option) is taken only when nothing else has changed the page list.
	-- Another add-on's page that is already in place keeps the index it was installed with in its own hooks, and
	-- moving every page up by one would put its entries onto the wrong page. So then this page follows it.
	local head = false
	w.positionNote = nil
	if self.sv.wheelHead then
		local taken = false
		for _, name in ipairs({ "GetHotbarCategory", "GetNextHotbarCategoryIndex", "GetPreviousHotbarCategoryIndex", "GetNextHotbarCategory", "GetPreviousHotbarCategory" }) do
			if rawget(wheel, name) ~= nil then
				taken = true
			end
		end
		if taken then
			w.positionNote = S.positionTaken
		else
			head = true
		end
	end
	local ours = head and 1 or count + 1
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
		-- The category the client builds the page at `index` from. With the page at the head, index 1 is the
		-- stand-in and every page of the client's moves up one; once the page is switched off the client's own
		-- list is back as it was.
		local function categoryAt(index)
			if head then
				if not w.active then
					return cats[index]
				end
				if index == 1 then
					return standIn
				end
				return cats[index - 1]
			end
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
			if w.active and type(data) == "table" and data.pbqc then
				Guarded(A.TouchWheelEntry, A, entryControl, data)
			elseif w.restyled[entryControl] then
				-- a control of ours now serves another page (the client's, or another add-on's)
				Guarded(A.RestoreLabel, A, entryControl)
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
	w.pages, w.ours, w.standIn, w.head = count, ours, standIn, head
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

-- The page's entries: what the client built from the stand-in category, rewritten as the messages.
function A:FillWheelPage(wheel)
	local entries = wheel.menu and wheel.menu.entries
	if type(entries) ~= "table" then
		return
	end
	-- If the client's error screen ever follows this and the player reloads, the file still says "wheelUse":
	-- that is a strike against the page, and after two in a row it is not installed (Sanitize, InstallWheel).
	-- StopInteraction clears the mark and the strikes.
	self.sv.pending = "wheelUse"
	local emptyName = ZO_UTILITY_SLOT_EMPTY_STRING or S.wheelEmpty
	local emptyIcon = ZO_UTILITY_SLOT_EMPTY_TEXTURE or DEFAULT_ICON
	-- The client built PAGE_SIZE entries; the messages in use may be more (up to MAX_SLOTS): the rest are added
	-- as plain tables, in the shape ZO_RadialMenu:AddEntry makes, before the menu is shown and laid out.
	local total, limited = self:WheelEntryCount()
	local crowded = total > self.PAGE_SIZE
	local shown = math.max(total, #entries) -- how many entries the menu will lay out
	local built = #entries
	-- Everything that can fail (reading the saved messages) is done first into a plan of our own; only when it is
	-- complete is the client's list written, with plain assignments. An error half way must not leave the client's
	-- layout a half-made entry with no data to lay out.
	local plan = {}
	for index = 1, shown do
		-- data.slotNum stays a place on the page the client built (1 .. PAGE_SIZE): its setup of the entry reads
		-- slot information with it and nothing is known about a number outside the bar
		local slotNum = (index - 1) % self.PAGE_SIZE + 1
		if index <= total and self:HasText(index) then
			local name = self:WheelName(index)
			plan[index] = {
				name = name,
				icon = self.ICON,
				callback = function()
					A:Stage(index, "wheel")
				end,
				data = { slotNum = slotNum, index = index, count = shown, name = name, pbqc = true, crowded = crowded },
			}
		else
			plan[index] = {
				name = emptyName,
				icon = emptyIcon,
				data = { slotNum = slotNum, index = index, count = shown, name = "", pbqc = true, empty = true, crowded = crowded },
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
		entryControl.icon:SetDesaturation(0)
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
		else
			self:RestoreLabel(entryControl)
		end
		label:SetText(data.name or "")
		label:SetHidden(data.empty == true or keysShown)
	end
end

-- Make the name beside an icon small and put it outward along the entry's spoke. The client anchors the name to the
-- left or right of the icon before it calls the entry's setup (zo_radialmenu.lua, PerformLayout), and does so again
-- at every layout, so only the font has to be put back (RestoreLabel).
function A:CrowdLabel(entryControl, data)
	local label, icon = entryControl.label, entryControl.icon
	if not (label and icon) or not data.count then
		return
	end
	local restyled = self.wheel.restyled
	if not restyled[entryControl] then
		restyled[entryControl] = (label.GetFont and label:GetFont()) or CLIENT_FONT
		if restyled[entryControl] == "" then
			restyled[entryControl] = CLIENT_FONT
		end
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

-- Give a control back the font it had.
function A:RestoreLabel(entryControl)
	local font = self.wheel.restyled[entryControl]
	if font and entryControl.label then
		entryControl.label:SetFont(font)
		self.wheel.restyled[entryControl] = nil
	end
end

function A:WheelStatusLines()
	local w = self.wheel
	local lines = {}
	lines[#lines + 1] = string.format("wheel page: %s (%s)", (w.installed and w.active) and "on" or "off", w.why)
	lines[#lines + 1] = string.format("wheel install attempts: %d; strikes against the page: %s (off at %d)", w.attempts or 0, tostring(self.sv.strikes.wheel or 0), self.STRIKES_TO_DISABLE)
	if w.installed then
		lines[#lines + 1] = string.format("wheel pages: %d in place before this one + this one as page %d (%s); stand-in category %s", w.pages, w.ours, w.head and "head of the wheel" or "after the others", tostring(w.standIn))
		if (self.sv.wheelHead == true) ~= (w.head == true) then
			lines[#lines + 1] = "wheel position: the setting says " .. (self.sv.wheelHead and "head" or "after Emotes") .. "; " .. (w.positionNote or S.wheelHeadLater)
		end
	end
	if w.entries then
		lines[#lines + 1] = string.format("wheel entries at the last opening: %d (the client built %d); messages in use: %d%s", w.entries, w.built or 0, self:SlotCount(), w.limited and "; cut to " .. self.TOGGLABLE_LIMIT .. " because toggleable wheels are on" or "")
	end
	if w.errors > 0 then
		lines[#lines + 1] = string.format("wheel errors: %d, last: %s", w.errors, tostring(w.lastError))
	end
	return lines
end
