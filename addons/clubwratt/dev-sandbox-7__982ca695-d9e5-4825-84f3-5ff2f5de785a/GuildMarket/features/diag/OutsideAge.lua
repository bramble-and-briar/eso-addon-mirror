-- OutsideAge: whether the game's add-on browser tells an add-on when the outside price data it reads (TSC Price
-- Fetcher's) was released, and what it tells. Log only: nothing the player sees changes and no rule reads it.
--
-- The question its lines answer. James, 2026-12-10: "In the game, the date the addon was published is available in
-- the browser ... There is a created date and a version" and "it all hinges on whether you can access the release
-- data in game." The browser's engine functions are private on the console (game/ModBrowser's header), so what an
-- add-on can have is the text the game's own screen wrote, read after the game wrote it.
--
--   capture: outside age: TSC 126 (ready) by the add-on manager, as last seen, first seen 2d ago | the
--            browser: the platform supports it: yes; the game calls count private, title private, updated private,
--            release version private, created private, release note private (none of them read); its search
--            manager: there, state 1, 0 listing objects held; its screen followed: yes
--       once a UI load, as the add-on loads. TSC's version and the time this add-on first saw it are kept in the
--       account's saved root as two numbers, `tscVersion` and `tscSeen` (seconds since 1970): about 45 bytes
--   capture: outside age: the browser showed TSC: its listing's tooltip "Data" | "Version 126" | "Updated December
--            10, 2026" (2026-12-10) | "Installed" | "TSC Price Fetcher" | "Author"; its release notes' entries
--            "Version 126", "Version 125"; the newest release's tooltip "Version 126" | "Created December 9, 2026"
--            (2026-12-09); TSC in effect 126: the listing's texts hold it
--       at most once a UI load: as the release notes of a listing whose tooltip holds "TSC" are laid out, or,
--       where he leaves the browser without opening them, as its screen hides. Read from the game's right tooltip,
--       the release-notes dialog's entries and its left tooltip (game/ModBrowser.Watch); then the hooks fall
--       silent. A date is parsed only from the form the English game writes, "<<1>> <<2>>, <<3>>" with the month by
--       name (en_client.lua SI_DATE_FORMAT_FULL_DATE, time.lua:231): other words are quoted as they are
local GM = GuildMarket
local Clock = GM.Clock
local Log = GM.Log
local Text = GM.Text
local Signal = GM.Signal
local Loop = GM.Loop
local Saved = GM.Saved
local Tsc = GM.Tsc
local ModBrowser = GM.ModBrowser

local OutsideAge = {}

local FUNCTIONS = { "GetNumModListings", "GetModListingTitle", "GetModListingLastUpdatedTime",
  "GetModListingReleaseVersion", "GetModListingReleaseCreationTime", "GetModListingReleaseNote" }
local WORDS = { "count", "title", "updated", "release version", "created", "release note" }
local TEXTS = 6       -- a tooltip's texts quoted: the listing's version, date, state, title (addontooltips.lua:75-92)
local MONTHS = "JanFebMarAprMayJunJulAugSepOctNovDec"
local find, match, sub = string.find, string.match, string.sub

local listing, release, dialog, onTsc, written, undo = nil, nil, nil, false, false, nil
local found, quoted, want, holds = false, "", nil, false

-- A text quoted, with " (2026-12-10)" where it holds a date in the English game's form.
local function Quote(text)
  local month, day, year = match(text, "(%a+) ([0-9][0-9]?), ([0-9][0-9][0-9][0-9])")
  local at = month and find(MONTHS, sub(month, 1, 3), 1, true)
  local date = at and at % 3 == 1 and Text.Format(" (%s-%02.0f-%02.0f)", year, (at + 2) / 3, tonumber(day)) or ""
  quoted = quoted .. (quoted == "" and "\"" or " | \"") .. text .. "\"" .. date
  holds = holds or (want ~= nil and find(text, want, 1, true) ~= nil)
end

local function Quoted(narration)
  quoted = ""
  ModBrowser.Texts(narration, Quote, TEXTS)
  local text = quoted
  quoted = ""
  return text == "" and "nothing read" or text
end

local function HasTsc(text) found = found or find(text, "TSC", 1, true) ~= nil end

local function Write()
  written = true
  undo()
  local version = Tsc.Version()
  want, holds = version and Text.Whole(version), false
  local first, second = ModBrowser.Release(dialog, 1), ModBrowser.Release(dialog, 2)
  Log.Add("capture", "outside age: the browser showed TSC: its listing's tooltip %s; its release notes' entries %s; "
    .. "the newest release's tooltip %s; TSC in effect %s: the listing's texts %s", Quoted(listing), not dialog
    and "not opened" or first and "\"" .. first .. "\"" .. (second and ", \"" .. second .. "\"" or "") or "nothing read",
    release and Quoted(release) or "not opened", want or "none", holds and "hold it" or "do not hold it")
  listing, release, dialog, want = nil, nil, nil, nil
end

local function Heard(kind, narration, shownDialog)
  if written then return end
  if kind == "listing" then
    found = false
    ModBrowser.Texts(narration, HasTsc, TEXTS)
    onTsc, listing = found, found and narration or listing
  elseif kind == "release" and onTsc then
    release, dialog = narration, shownDialog
    Write()
  elseif kind == "hiding" and listing then
    Write()
  end
end

-- TSC's version against the one kept, the kept pair moved where it differs; the words for the line.
local function Stamp(version)
  local root = Saved.Root()
  if not root or not version then return "nothing kept" end
  local last, since = root.tscVersion, root.tscSeen
  if last ~= version then root.tscVersion, root.tscSeen = version, Clock.Seconds() end
  if type(last) ~= "number" then return "none seen before, first seen now" end
  if last ~= version then return "differs from " .. Text.Whole(last) .. " last seen, first seen now" end
  return "as last seen, first seen " .. (type(since) == "number" and Text.Ago(Clock.Seconds() - since) or "at no known time")
end

local function Loaded()
  local version = Tsc.Version()
  local says = ""
  for i = 1, #FUNCTIONS do
    says = says .. (i > 1 and ", " or "") .. WORDS[i] .. " " .. ModBrowser.Says(FUNCTIONS[i])
  end
  local there, state, held = ModBrowser.Search()
  local followed
  followed, undo = ModBrowser.Watch(Heard)
  Log.Add("capture", "outside age: TSC %s (%s) by the add-on manager, %s | the browser: the platform supports it: %s; "
    .. "the game calls %s (none of them read); its search manager: %s; its screen followed: %s",
    version and Text.Whole(version) or "none", Tsc.State(), Stamp(version), ModBrowser.Supported(), says, there
    and Text.Format("there, state %s, %s listing objects held", tostring(state), tostring(held)) or "not there",
    followed and "yes" or "no (the game has no such screen)")
end

Signal.On(Loop.LOADED, Loaded)

GM.OutsideAge = OutsideAge
