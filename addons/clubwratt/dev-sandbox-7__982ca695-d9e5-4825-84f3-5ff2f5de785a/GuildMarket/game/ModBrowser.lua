-- ModBrowser: the game's add-on browser, as far as an add-on may read it. On the console every engine function of
-- the browser is private (James's log: 'SetModBrowserSearchType', 'RequestModsSearch' and, on 2026-12-08,
-- 'GetModListingInstallState' raised "Attempt to access a private function ... from insecure code"), and reading
-- such a function's global off _G raises as well. So this file names none of them as a global: it asks the game by
-- the name as a string, and otherwise reads only what the game's own Lua code has already put in its own tables. It
-- calls no method of the game's, writes no field of the game's and builds nothing the game keeps.
--
--   ModBrowser.Says(name) -> "private", "protected", "neither" or "unasked"
--                         what IsPrivateFunction and IsProtectedFunction answer for the name (a string); "unasked"
--                         where the game gives no answer. Whatever the answer, the function itself is not read
--   ModBrowser.Supported() -> "yes", "no" or "unasked"   DoesPlatformSupportModBrowser, a public function
--   ModBrowser.Search() -> there, state, held
--                         the game's search manager (MOD_BROWSER_SEARCH_MANAGER, modbrowser_manager.lua:73-173):
--                         whether it is there, its searchState (ZO_MOD_BROWSER_SEARCH_STATES, :1-7: 1 none,
--                         2 waiting, 3 complete, 4 failed) and how many listing objects its searchResultsData holds. Each such object keeps only a
--                         listing's index (modbrowserdata.lua:7-9): every other value of it is a method that reaches
--                         a private function, so none is read
--   ModBrowser.Watch(heard) -> placed, undo
--                         heard(kind, narration, dialog) after the browser's screen (ZO_ModBrowser_Gamepad,
--                         modbrowser_gamepad.lua) has done its own work, through SecurePostHook (Events.Hook):
--                         "listing" after it laid its right tooltip out for the selected listing (UpdateTooltip,
--                         :1062; the tooltip's lines: addontooltips.lua:73-92), "release" after the release-notes
--                         dialog laid its left tooltip out for the selected release (RefreshReleaseNoteDialogTooltip,
--                         :1197; addontooltips.lua:175-185; `dialog` the game's dialog), "hiding" as the screen hides
--                         (OnHiding, :1370). `narration` is that tooltip's narrationText: the texts the game wrote on
--                         it, in rows of texts or of a section's rows (zo_tooltip.lua:578, :806-826). False where
--                         the game has no such screen. The undo silences the hooks (the game cannot take one away).
--                         The hook runs after the game's own method has done all its work, on the game's call, and
--                         builds, wraps or keeps nothing of the game's: it reads plain fields and returns
--   ModBrowser.Texts(narration, visit, most) -> count
--                         visit(text) for each text of a narration, in order, at most `most`. Makes nothing
--   ModBrowser.Release(dialog, i) -> text or nil
--                         the release-notes dialog's i-th entry as the game built it from that release's version
--                         ("Version <<1>>", modbrowser_gamepad.lua:733): its templateData.text
local GM = GuildMarket
local Events = GM.Events

local ModBrowser = {}

-- The screen's methods followed, each with the kind heard and the tooltip it lays out.
local KINDS = { UpdateTooltip = "listing", RefreshReleaseNoteDialogTooltip = "release", OnHiding = "hiding" }
local TIPS = { listing = "GAMEPAD_RIGHT_TOOLTIP", release = "GAMEPAD_LEFT_DIALOG_TOOLTIP" }

-- Plain fields the game's code filled, each path read in one guarded go (a control's fields go through the
-- engine's userdata): the manager's results, a tooltip's narrationText by the fields
-- GAMEPAD_TOOLTIPS:GetTooltipContainer reads (zo_tooltip_gamepad.lua:320, 362; GetTooltip would set the tooltip up,
-- :324-336), a release-notes entry's text.
local function Held(manager) return #manager.searchResultsData end
local function Tip(kind) return GAMEPAD_TOOLTIPS.tooltips[_G[kind]].control.container.tip.tooltip.narrationText end
local function Entry(dialog, i) return dialog.info.parametricList[i].templateData.text end

local function Ask(question, name)
  local ok, answer = pcall(rawget(_G, question), name)
  if ok then return answer == true end
end

function ModBrowser.Says(name)
  local private, protected = Ask("IsPrivateFunction", name), Ask("IsProtectedFunction", name)
  if private == nil or protected == nil then return "unasked" end
  return private and "private" or protected and "protected" or "neither"
end

function ModBrowser.Supported()
  local answer = Ask("DoesPlatformSupportModBrowser")
  return answer == nil and "unasked" or answer and "yes" or "no"
end

function ModBrowser.Search()
  local manager = rawget(_G, "MOD_BROWSER_SEARCH_MANAGER")
  local ok, held = pcall(Held, manager)
  return manager ~= nil, type(manager) == "table" and manager.searchState or nil, ok and held or nil
end

local function Narration(kind)
  local ok, narration = pcall(Tip, kind)
  return ok and type(narration) == "table" and narration or nil
end

function ModBrowser.Watch(heard)
  local screen = rawget(_G, "ZO_ModBrowser_Gamepad")
  for method in pairs(KINDS) do
    if type(screen) ~= "table" or type(rawget(screen, method)) ~= "function" then return false end
  end
  local live = true
  for method, kind in pairs(KINDS) do
    Events.Hook(screen, method, "browser " .. kind, function(_, dialog)
      if live then heard(kind, TIPS[kind] and Narration(TIPS[kind]), dialog) end
    end)
  end
  return true, function() live = false end
end

local count, most, visitor = 0, 0, nil

local function Walk(t)
  for i = 1, #t do
    local value = t[i]
    if type(value) == "table" then Walk(value) elseif type(value) == "string" and count < most then
      count = count + 1
      visitor(value)
    end
  end
end

function ModBrowser.Texts(narration, visit, limit)
  count, most, visitor = 0, limit, visit
  if type(narration) == "table" then pcall(Walk, narration) end
  visitor = nil
  return count
end

function ModBrowser.Release(dialog, i)
  local ok, text = pcall(Entry, dialog, i)
  return ok and type(text) == "string" and text or nil
end

GM.ModBrowser = ModBrowser
