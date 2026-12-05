-- PB's FurniturePreview: shared state, output, safe calls to the game, byte-safe text.
--
-- WHAT THIS ADD-ON DOES: when the game previews a furnishing -- the guild trader, the housing furniture browser, the
-- the Inventory, a merchant -- a life-size person and a 2 m stick are drawn beside it in 3D (Figure.lua),
-- so its size can be judged. Nothing is previewed by this add-on and no client code is called; the game's preview object
-- and the camera are only read (Watch.lua).
--
-- The trader's, housing browser's and Crown Store's furniture previews are "empty world" ones: the engine puts the
-- furnishing alone on a stage 1000 m above the player (PS5-measured, FINDINGS 17), without the player's character, and
-- no call puts the character there. The Crown Store enables secure rendering, which suppresses add-on controls.
local A, S = PBS_FURNITURE_PREVIEW, PBS_FURNITURE_PREVIEW_STRINGS

A.version = "1.0.11"
-- "PB’s" with U+2019, like the series: the console LibHarvensAddonSettings splits a panel name at an ASCII "'s " and
-- lists only what follows ("FurniturePreview"), showing the rest as the author.
A.baseTitle = "PB’s FurniturePreview"
A.title = A.baseTitle .. " " .. A.version
A.chatName = A.baseTitle
A.author = "PinkBanther"

A.defaults = {
	figure = true,
	inWorld = true, -- also in previews that keep the world (the Inventory's), where the game draws the character itself
	caption = true,
	figureHeight = 200, -- centimetres (180 before 1.0.3; existing players moved by Main.lua Migrate)
	figureSide = 0, -- extra centimetres to the right (negative: to the left)
	figureGap = 40, -- centimetres between the furnishing's edge and the person
	figureForward = 0, -- centimetres away from the camera (negative: nearer)
	figureDepth = true, -- hidden behind the furnishing where it stands in front
	housingScreenGuides = false, -- saved under the original key for both housing and NPC furniture vendors
	figureOpacity = 85,
	ruler = true,
	diagnose = false, -- optional yellow numbers below the furnishing name
}


-- ---------------------------------------------------------------------------------------
-- Output
--
-- A message printed at EVENT_ADD_ON_LOADED is thrown away because chat is not up yet, so anything user-facing is either
-- a command response or comes after EVENT_PLAYER_ACTIVATED. A console hides the chat window while a menu is open, so
-- every message is also kept in a short log that the settings panel shows.
-- ---------------------------------------------------------------------------------------

local PREFIX = "|cFF69B4" .. A.chatName .. "|r: "
local LOG_LINES = 6

A.log = {}

function A.Format(text, ...)
	if select("#", ...) > 0 then
		local ok, formatted = pcall(string.format, text, ...)
		return ok and formatted or text
	end
	return text
end

function A:Note(text, ...)
	local log = self.log
	log[#log + 1] = A.Format(text, ...)
	while #log > LOG_LINES do
		table.remove(log, 1)
	end
	if self.RefreshPanel then
		self:RefreshPanel()
	end
end

function A:Print(text, ...)
	text = A.Format(text, ...)
	self:Note("%s", text)
	self:Say(PREFIX .. text)
end

function A:Alert(text)
	if ZO_Alert and UI_ALERT_CATEGORY_ALERT then
		pcall(ZO_Alert, UI_ALERT_CATEGORY_ALERT, SOUNDS and SOUNDS.NONE or nil, text)
	end
end

function A:Tell(text, ...)
	text = A.Format(text, ...)
	self:Note("%s", text)
	self:Alert(text)
end

function A:LogText()
	if #self.log == 0 then
		return S.logEmpty
	end
	return table.concat(self.log, "\n")
end

function A:Set(key, value)
	self.sv[key] = value
end

-- ---------------------------------------------------------------------------------------
-- Calling the game
--
-- Every game function is looked up by name once and asked whether it is private or protected before the first call: a
-- private function called from an add-on raises the client's own error dialog, which pcall does not hide. A function
-- that is missing or private is never called; the answer is kept and shown in /pbfp status.
-- ---------------------------------------------------------------------------------------

A.fnState = {}

function A:Judge(name)
	local state = { usable = false }
	local fn = _G[name]
	if type(fn) ~= "function" then
		state.why = "missing"
	elseif type(IsPrivateFunction) == "function" and select(2, pcall(IsPrivateFunction, name)) == true then
		state.why = "private"
	elseif type(IsProtectedFunction) == "function" and select(2, pcall(IsProtectedFunction, name)) == true then
		state.why = "protected"
	else
		state.usable, state.fn = true, fn
	end
	self.fnState[name] = state
	return state
end

-- The function itself when it may be called, for hot loops that are already inside one pcall (no table per call).
function A:Fn(name)
	local state = self.fnState[name] or self:Judge(name)
	return state.usable and state.fn or nil
end

local function Pass(state, ok, ...)
	if not ok then
		state.errors = (state.errors or 0) + 1
		state.lastError = tostring((...))
		return
	end
	return ...
end

-- Returns what the game function returned, or nothing when it cannot be called (the reason is kept in fnState).
function A:Call(name, ...)
	local state = self.fnState[name] or self:Judge(name)
	if not state.usable then
		return
	end
	return Pass(state, pcall(state.fn, ...))
end

-- ---------------------------------------------------------------------------------------
-- Text, byte by byte
--
-- Never a %s/%c/%a class or lower/upper on Japanese text: on a console they may follow a locale that cuts UTF-8 in the
-- middle of a character (PB's Translate). Only ASCII letters are folded, by byte value.
-- ---------------------------------------------------------------------------------------

local function UpperToLower(c)
	return string.char(c:byte() + 32)
end

function A.Fold(text)
	return (tostring(text or ""):gsub("[A-Z]", UpperToLower))
end

-- Leading and trailing ASCII spaces, tabs and the ideographic space (E3 80 80) taken off.
function A.Trim(text)
	text = tostring(text or "")
	local first, last = 1, #text
	while true do
		local b = text:byte(first)
		if b == 32 or b == 9 then
			first = first + 1
		elseif b == 0xE3 and text:byte(first + 1) == 0x80 and text:byte(first + 2) == 0x80 then
			first = first + 3
		else
			break
		end
	end
	while last >= first do
		local b = text:byte(last)
		if b == 32 or b == 9 then
			last = last - 1
		elseif last - 2 >= first and b == 0x80 and text:byte(last - 1) == 0x80 and text:byte(last - 2) == 0xE3 then
			last = last - 3
		else
			break
		end
	end
	return text:sub(first, last)
end

-- At most `count` characters (UTF-8 lead bytes counted), with "..." when cut.
function A.Short(text, count)
	text = tostring(text or "")
	local chars, i = 0, 1
	while i <= #text do
		local b = text:byte(i)
		local size = b >= 0xF0 and 4 or b >= 0xE0 and 3 or b >= 0xC0 and 2 or 1
		chars = chars + 1
		if chars > count then
			return text:sub(1, i - 1) .. "..."
		end
		i = i + size
	end
	return text
end

-- ---------------------------------------------------------------------------------------
-- Furnishings
-- ---------------------------------------------------------------------------------------

-- The display name ("^n" and the like taken away by the game's own formatter).
function A:NameOfLink(link)
	return A.CleanName(self:Call("GetItemLinkName", link))
end

function A:DataIdOfLink(link)
	local id = self:Call("GetItemLinkFurnitureDataId", link)
	return type(id) == "number" and id or 0
end

-- A name as the game shows it ("^n" and the like taken away).
function A.CleanName(raw)
	if type(raw) ~= "string" or raw == "" then
		return nil
	end
	if type(zo_strformat) == "function" and SI_TOOLTIP_ITEM_NAME then
		local ok, name = pcall(zo_strformat, SI_TOOLTIP_ITEM_NAME, raw)
		if ok and type(name) == "string" and name ~= "" then
			return name
		end
	end
	return raw
end

A.MARK("Core")
