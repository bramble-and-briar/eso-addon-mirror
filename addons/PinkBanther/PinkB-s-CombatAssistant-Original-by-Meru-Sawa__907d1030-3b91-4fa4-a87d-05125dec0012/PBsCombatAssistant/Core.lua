-- PB's Combat Assistant
-- Author: PinkBanther
--
-- A two-head-tall mascot, Ember, who appears on the game screen during a fight and tells the player, in a
-- speech bubble and with a little animation, when one of these happens:
--   * Major Resolve, Minor Resolve or Major Brutality is about to run out,
--   * the player's health falls below a set share (and again, more urgently, below a lower one),
--   * the player is crowd controlled (stunned, knocked down, feared ...): a sound in both designs.
-- Besides, a row of tiles shows the cooldowns of the skill slots the player picked (Skills.lua), and while the
-- player is crowd controlled or slowed a blue face with a bar of the time left is on the screen (CcFace.lua), both
-- in both designs; so are rows of crystals that light up with Molten Whip's Seething Fury and Bound Armaments'
-- stacks (Crystals.lua), and a tile that counts down to the explosion of the player's curse (Curse.lua).
--
-- ---------------------------------------------------------------------------------------
-- WHERE THE INFORMATION COMES FROM
-- ---------------------------------------------------------------------------------------
--
-- Buffs: EVENT_EFFECT_CHANGED for the player (the event the game's own buff bar is fed by) says when an effect is
-- gained, refreshed (a new end time) and faded; a scan of GetUnitBuffInfo("player", i) picks up what is already
-- there when a fight starts or the screen loads. Times are in GetFrameTimeSeconds() seconds, the same clock the
-- game's buff bar counts down against. Which effect is "Major Resolve" (or Minor Resolve, or Major Brutality) is decided by NAME (see A.BuffKind):
-- the API documents buff types (BUFF_TYPE_MAJOR_RESOLVE ...) but the effect events carry only a deprecated
-- type string, and no ability id of the Resolve effects is hard-coded here because none has been verified.
-- /pbca buffs lists the player's buffs and how each was recognised, so a language that is not matched yet
-- can be added from one real list.
--
-- Health: EVENT_POWER_UPDATE (player, health) and GetUnitPower("player", COMBAT_MECHANIC_FLAGS_HEALTH).
--
-- Crowd control: EVENT_COMBAT_EVENT with the player as the target and a hard-CC result (ACTION_RESULT_STUNNED,
-- _KNOCKBACK, _FEARED, _DISORIENTED, _LEVITATED, _CHARMED), the same results the client's own gamepad
-- vibration reacts to, filtered in the engine (one registration per result); and EVENT_PLAYER_STUNNED_STATE_CHANGED,
-- whose "false" says the player is free again. Watch.lua, "CROWD CONTROL".
--
-- ---------------------------------------------------------------------------------------
-- WHAT IS NOT KNOWN YET (nothing here has been run on a console)
-- ---------------------------------------------------------------------------------------
--
-- * The Japanese names of the effects on the console ("強固(強)" / "強固(弱)" / "残忍(強)", with half- or full-width
--   brackets): both widths are accepted, and /pbca buffs says what was seen.
-- * Whether SetTextureRotation turns counter-clockwise on a console (the client's own radial menu code and the
--   map's player pin say so). If Ember's head and face come apart, /pbca flip turns the direction round.
-- * Whether a refresh of a buff arrives as EFFECT_RESULT_UPDATED with the new end time (assumed).
--
-- ---------------------------------------------------------------------------------------
-- TEXT
--
-- Names reach the screen untouched. Nothing here runs a Lua character class (%s %c %a ...) or lower()/upper()
-- over them: those ask the C library, which answers by the process's locale, and in a non-"C" locale the bytes
-- inside Japanese UTF-8 can be taken for control characters or blanks. Matching is byte-wise (plain find) and
-- commands are lowered one ASCII letter at a time.
-- ---------------------------------------------------------------------------------------

PBS_COMBAT_ASSISTANT = {
	name = "PBsCombatAssistant",
	baseTitle = "PB’s Combat Assistant",
	chatName = "PB’s Combat Assistant",
	author = "PinkBanther",
	version = "0.11.0",
	slash = "/pbca",
	aliasSlash = "/pbember", -- the command from when the add-on was called PB's Ember
	savedVar = "PBsCombatAssistant_Data",
	LIMITS = {
		majorSeconds = { 1, 15 },
		minorSeconds = { 1, 15 },
		brutalSeconds = { 1, 15 },
		hpWarn = { 30, 90 },
		hpDanger = { 0, 60 },
		size = { 50, 200 },
		posX = { 0, 1600 },
		posY = { 0, 900 },
		hold = { 2, 15 },
		tileSize = { 50, 200 },
		tileX = { -900, 900 },
		tileY = { 0, 1000 },
		tileWarn = { 1, 9 },
		ccSound = { 0, 4 },
		dangerSound = { 0, 5 },
		skillMode = { 1, 2 },
		skillWarn = { 1, 9 },
		skillSize = { 50, 200 },
		skillX = { -900, 900 },
		skillY = { 0, 1000 },
		ccSize = { 50, 200 },
		ccX = { -900, 900 },
		ccY = { -500, 500 },
		furyWarn = { 0, 9 },
		furySize = { 50, 200 },
		furyX = { -900, 900 },
		furyY = { -500, 500 },
		boundWarn = { 0, 9 },
		boundSize = { 50, 200 },
		boundX = { -900, 900 },
		boundY = { -500, 500 },
		curseSize = { 50, 200 },
		curseX = { -900, 900 },
		curseY = { -500, 500 },
	},
	defaults = {
		enabled = true,
		style = 2, -- 1 = Ember Style (the mascot), 2 = Meru-Sawa Style (countdown tiles, the default since 0.4.1)
		major = true, -- Major Resolve about to run out
		brutal = true, -- Major Brutality about to run out
		minor = true, -- Minor Resolve about to run out
		hp = true,
		-- seconds left at which each buff counts as about to run out (named <kind>Seconds, like the switches)
		majorSeconds = 3,
		minorSeconds = 3,
		brutalSeconds = 3,
		hpWarn = 70, -- percent
		hpDanger = 35, -- percent; 0 = no second, more urgent alert
		combatOnly = true,
		side = 1, -- 1 = Ember stands at the left of the screen, 2 = at the right
		size = 100, -- percent
		posX = 40, -- from the screen edge
		posY = 400, -- height above the bottom of the screen (clear of the chat window and the group frames)
		hold = 5, -- seconds she stays for one alert
		bubble = true,
		sound = false, -- not asked for, so off
		preview = true, -- she plays her alerts at the right of the screen while the settings panel is open
		rotFlip = false, -- only if SetTextureRotation turns the other way on the console
		-- Meru-Sawa Style: the row of tiles, anchored by its bottom centre
		tileSize = 100, -- percent
		tileX = 0, -- from the middle of the screen, right is positive
		tileY = 230, -- height above the bottom of the screen (above the health bar)
		tileWarn = 5, -- seconds left under which a tile turns yellow and shows tenths
		tileSound = true, -- a sound when a tile turns yellow
		-- crowd control, both designs
		cc = true, -- tell the player when they are crowd controlled
		ccSound = 1, -- which sound (A.CC_SOUNDS); 0 = none
		ccFace = true, -- the blue face with a bar of the time the CC has left (CcFace.lua)
		ccSlow = true, -- the face for roots and snares (slows) too
		ccSize = 100, -- percent
		ccX = 0, -- from the middle of the screen, right is positive
		ccY = -220, -- from the middle of the screen, down is positive: above the reticle
		danger = true, -- the red face and its sound for four dangerous skills (CcFace.lua), both designs
		dangerSound = 1, -- which sound (A.DANGER_SOUNDS); 0 = none
		-- the skill tiles, both designs: the cooldowns of the slots picked below (none picked = no row)
		skillMode = 1, -- 1 = the longer of the cooldown and the effect timer (keep the effect up), 2 = the effect only
		skillWarn = 5, -- seconds left under which a skill tile turns yellow
		skillSize = 100, -- percent
		skillX = 0, -- from the middle of the screen, right is positive
		skillY = 340, -- height above the bottom of the screen (above the buff tiles)
		-- which slots the skill tiles follow is kept per character (A.csv, A:InitCharacter), not here
		-- Seething Fury (Molten Whip's stacks), both designs: three crystals, one lit a stack (Crystals.lua)
		fury = true,
		furyEmpty = true, -- the unlit crystals in a fight while Molten Whip is on a bar
		furyWarn = 3, -- seconds left under which the lit crystals blink; 0 = never
		furySize = 100, -- percent
		furyX = 0, -- from the middle of the screen, right is positive
		furyY = 150, -- from the middle of the screen, down is positive: below the reticle
		-- Bound Armaments' stacks, both designs: eight crystals in two groups of four (Crystals.lua)
		bound = true,
		boundEmpty = true, -- the unlit crystals in a fight while Bound Armaments is on a bar
		boundWarn = 3,
		boundSize = 100,
		boundX = 0,
		boundY = 215, -- below Seething Fury's row, so both fit (a subclassed character can have both)
		-- the seconds to the explosion of the player's curse, both designs (Curse.lua)
		curse = true,
		curseSize = 100, -- percent
		curseX = 200, -- right of the reticle, clear of the crystals and the crowd-control face
		curseY = 50,
	},
}
local A = PBS_COMBAT_ASSISTANT
local S = PBS_COMBAT_ASSISTANT_STRINGS

-- The slots a skill tile can follow, left to right: the five skills and the ultimate of the front bar, then of
-- the back bar. key = the setting (and the label's string key), n = 1..5 or nil for the ultimate.
A.SKILL_SLOTS = {
	{ key = "skillP1", back = false, n = 1 }, { key = "skillP2", back = false, n = 2 }, { key = "skillP3", back = false, n = 3 },
	{ key = "skillP4", back = false, n = 4 }, { key = "skillP5", back = false, n = 5 }, { key = "skillPU", back = false },
	{ key = "skillB1", back = true, n = 1 }, { key = "skillB2", back = true, n = 2 }, { key = "skillB3", back = true, n = 3 },
	{ key = "skillB4", back = true, n = 4 }, { key = "skillB5", back = true, n = 5 }, { key = "skillBU", back = true },
}
A.SLOT_KEY = {} -- key -> true for the slot switches
A.SLOT_DEFAULTS = {} -- the character's settings file starts with every slot off
for _, slot in ipairs(A.SKILL_SLOTS) do
	A.SLOT_KEY[slot.key] = true
	A.SLOT_DEFAULTS[slot.key] = false
end

-- ---------------------------------------------------------------------------------------
-- The skill slots, per character
--
-- Every character has its own skills, so the slots the skill tiles follow are kept per character, and within a
-- character per skill setup on the bars (csv.setups, Skills.lua)
-- (ZO_SavedVars:NewCharacterIdSettings, in the same saved file under the character's id, which a rename does not
-- change; namespace "skillSlots"). Everything else stays account-wide.
-- Up to 0.6.0 the slots were account-wide (A.sv.skillP1 ...). A character's own table, the first time it is made,
-- takes those picks over, so nobody loses what they had picked; marked by "seeded", a key that is not among the
-- defaults (ZO_SavedVars writes the defaults into the file, see Sanitize). Without a settings file (it failed to
-- load) a plain table is used for the session.
-- ---------------------------------------------------------------------------------------

function A:InitCharacter()
	local csv
	if ZO_SavedVars and ZO_SavedVars.NewCharacterIdSettings then
		csv = ZO_SavedVars:NewCharacterIdSettings(self.savedVar, 1, "skillSlots", self.SLOT_DEFAULTS)
	end
	if not csv then
		csv = {}
		for key, value in pairs(self.SLOT_DEFAULTS) do
			csv[key] = value
		end
	end
	self.csv = csv
	if csv.seeded ~= 1 then
		local sv = self.sv or {}
		for _, slot in ipairs(self.SKILL_SLOTS) do
			csv[slot.key] = sv[slot.key] == true
		end
		csv.seeded = 1
	end
	for _, slot in ipairs(self.SKILL_SLOTS) do
		if type(csv[slot.key]) ~= "boolean" then
			csv[slot.key] = false
		end
	end
	self:SanitizeSetups()
end

-- The picks remembered per skill setup (Skills.lua): broken entries are dropped.
function A:SanitizeSetups()
	local csv = self.csv
	if not csv then
		return
	end
	if type(csv.setups) ~= "table" then
		csv.setups = {}
	end
	for key, entry in pairs(csv.setups) do
		local good = type(key) == "string" and type(entry) == "table" and type(entry.picks) == "string"
			and #entry.picks == #self.SKILL_SLOTS and not entry.picks:find("[^01]")
		if good and type(entry.used) ~= "number" then
			entry.used = 0
		end
		if not good then
			csv.setups[key] = nil
		end
	end
	if type(csv.setupSeq) ~= "number" then
		csv.setupSeq = 0
	end
	if csv.setup ~= nil and (type(csv.setup) ~= "string" or not csv.setups[csv.setup]) then
		csv.setup = nil
	end
end

-- The table a setting lives in: the character's for the slot switches, the account's for the rest.
function A:Store(key)
	if self.SLOT_KEY[key] then
		if not self.csv then
			self:InitCharacter()
		end
		return self.csv
	end
	return self.sv
end

function A:Get(key)
	return self:Store(key)[key]
end

-- The version comes from the manifest, the same way PB's other add-ons read it.
do
	local manager = GetAddOnManager and GetAddOnManager()
	if manager then
		for index = 1, manager:GetNumAddOns() do
			local name, title = manager:GetAddOnInfo(index)
			if name == A.name and title then
				local plain = title:gsub("|c%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("[ \t\r\n]+$", "")
				A.version = plain:match("(%d+[%d%.]*)$") or A.version
				break
			end
		end
	end
end
A.title = A.baseTitle .. " " .. A.version

-- Seconds on the clock the game's buff bar uses.
function A.Now()
	return GetFrameTimeSeconds and GetFrameTimeSeconds() or 0
end

A.errors = 0
A.lastError = nil

-- A handler that cannot raise: an error in an event handler would reach the game as an error screen.
function A.Guard(fn)
	return function(...)
		local ok, err = pcall(fn, ...)
		if not ok then
			A.errors = A.errors + 1
			A.lastError = tostring(err)
		end
	end
end

-- ---------------------------------------------------------------------------------------
-- Commands are the only text that is read
-- ---------------------------------------------------------------------------------------

function A.LowerAscii(text)
	return (tostring(text or ""):gsub("[A-Z]", function(c)
		return string.char(c:byte() + 32)
	end))
end

local function IsAsciiBlank(b)
	return b == 32 or (b >= 9 and b <= 13)
end

function A.SplitWords(input)
	input = tostring(input or "")
	local words, from = {}, nil
	for i = 1, #input + 1 do
		local b = input:byte(i)
		if b == nil or IsAsciiBlank(b) then
			if from then
				words[#words + 1] = input:sub(from, i - 1)
				from = nil
			end
		elseif not from then
			from = i
		end
	end
	return words
end

-- ---------------------------------------------------------------------------------------
-- Saved settings
-- ---------------------------------------------------------------------------------------

local function Clamp(value, limits, default)
	value = tonumber(value)
	if not value or value ~= value then
		return default
	end
	value = math.floor(value + 0.5)
	if value < limits[1] then
		return limits[1]
	elseif value > limits[2] then
		return limits[2]
	end
	return value
end

-- Whatever is in the saved file (an older version, a hand edit) is brought back into range.
function A:Sanitize()
	local sv, defaults = self.sv, self.defaults
	for _, key in ipairs({ "enabled", "major", "minor", "brutal", "hp", "combatOnly", "bubble", "sound", "preview", "rotFlip", "tileSound", "cc", "ccFace", "ccSlow", "danger", "fury", "furyEmpty", "bound", "boundEmpty", "curse" }) do
		if type(sv[key]) ~= "boolean" then
			sv[key] = defaults[key]
		end
	end
	if self.csv then
		for _, slot in ipairs(A.SKILL_SLOTS) do
			if type(self.csv[slot.key]) ~= "boolean" then
				self.csv[slot.key] = false
			end
		end
	end
	self:SanitizeSetups()
	for key, limits in pairs(self.LIMITS) do
		sv[key] = Clamp(sv[key], limits, defaults[key])
	end
	if sv.side ~= 1 and sv.side ~= 2 then
		sv.side = defaults.side
	end
	if sv.style ~= 1 and sv.style ~= 2 then
		sv.style = defaults.style
	end
	-- 0.4.1 made the Meru-Sawa Style the default. A default already sits in the saved file (ZO_SavedVars writes the
	-- defaults into it), so a changed default never reaches an existing player: their design is switched once,
	-- marked by a key that is not among the defaults, and after that it is theirs to choose again.
	if sv.styleSince ~= 2 then
		sv.style = 2
		sv.styleSince = 2
	end
	-- the urgent level must lie below the first one
	if sv.hpDanger >= sv.hpWarn then
		sv.hpDanger = math.max(0, sv.hpWarn - 10)
	end
end

-- ---------------------------------------------------------------------------------------
-- Sounds
-- ---------------------------------------------------------------------------------------

-- The crowd-control sounds to pick from (the ccSound setting is the position; 0 = none). Names from the client's
-- soundids.lua, looked up when played: a name a console does not have plays nothing.
A.CC_SOUNDS = { "DUEL_BOUNDARY_WARNING", "ABILITY_CASTER_STUNNED", "GENERAL_ALERT_ERROR", "COUNTDOWN_WARNING" }

-- Plays a sound by its name in SOUNDS, the form that is proven on a console. Returns whether one was played.
function A.PlayNamed(name)
	local id = name and SOUNDS and SOUNDS[name]
	if id and PlaySound then
		return (pcall(PlaySound, id))
	end
	return false
end

-- The crowd-control sound: the chosen one, or the one given (the settings panel plays a choice when it is picked).
function A:PlayCcSound(choice)
	return A.PlayNamed(A.CC_SOUNDS[choice or self.sv.ccSound])
end

-- The dangerous skills' sounds (the dangerSound setting is the position; 0 = none): not the crowd-control ones,
-- so the two can be told apart.
A.DANGER_SOUNDS = { "BATTLEGROUND_CAPTURE_FLAG_TAKEN_OTHER_TEAM", "BATTLEGROUND_KILL_KILLED_BY_ENEMY_TEAM", "RAID_TRIAL_FAILED",
	"LOCKPICKING_BREAK", "DUEL_BOUNDARY_WARNING" }

function A:PlayDangerSound(choice)
	return A.PlayNamed(A.DANGER_SOUNDS[choice or self.sv.dangerSound])
end

function A:Set(key, value)
	if self.SLOT_KEY[key] then
		self:Store(key)[key] = value and true or false
		if self.SkillsSavePicks then
			self:SkillsSavePicks() -- remembered for the skill setup on the bars (Skills.lua)
		end
		return
	end
	local limits = self.LIMITS[key]
	if limits then
		value = Clamp(value, limits, self.defaults[key])
	end
	self.sv[key] = value
	if key == "hpWarn" and self.sv.hpDanger >= value then
		self.sv.hpDanger = math.max(0, value - 10)
	elseif key == "hpDanger" and value > 0 and value >= self.sv.hpWarn then
		self.sv.hpDanger = math.max(0, self.sv.hpWarn - 10)
	end
end

-- ---------------------------------------------------------------------------------------
-- Which effect is Major / Minor Resolve
-- ---------------------------------------------------------------------------------------

-- By the effect's name, in the game's language. Japanese: the word (強固 = Resolve, 残忍 = Brutality) followed within a
-- few bytes by a 強 (major) or 弱 (minor), in half- or full-width brackets alike. English: "Major Resolve",
-- "Minor Resolve", "Major Brutality". Returns "major" / "minor" (Resolve), "brutal" (Major Brutality) or nil.
-- Minor Brutality is not followed. Byte-wise plain finds only (see TEXT above).
local KANJI_RESOLVE = "強固"
local KANJI_BRUTALITY = "残忍"
local KANJI_STRONG = "強"
local KANJI_WEAK = "弱"
local TAG_REACH = 12 -- bytes after the word within which the 強 / 弱 must come: "(強)", " （強）"

-- "strong", "weak" or nil: which tag stands right after the word.
local function JapaneseTag(rest)
	local head = rest:sub(1, TAG_REACH)
	local strong = head:find(KANJI_STRONG, 1, true)
	local weak = head:find(KANJI_WEAK, 1, true)
	if strong and (not weak or strong < weak) then
		return "strong"
	elseif weak then
		return "weak"
	end
	return nil
end

function A.BuffKind(name)
	if type(name) ~= "string" or name == "" then
		return nil
	end
	local _, last = name:find(KANJI_RESOLVE, 1, true)
	if last then
		local tag = JapaneseTag(name:sub(last + 1))
		if tag == "strong" then
			return "major"
		elseif tag == "weak" then
			return "minor"
		end
		return nil
	end
	_, last = name:find(KANJI_BRUTALITY, 1, true)
	if last then
		return JapaneseTag(name:sub(last + 1)) == "strong" and "brutal" or nil
	end
	local lower = A.LowerAscii(name)
	if lower:find("major resolve", 1, true) then
		return "major"
	elseif lower:find("minor resolve", 1, true) then
		return "minor"
	elseif lower:find("major brutality", 1, true) then
		return "brutal"
	end
	return nil
end

PBS_COMBAT_ASSISTANT_MARK("Core")
