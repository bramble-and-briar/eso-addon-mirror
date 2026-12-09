-- SettingsLib: the one adapter for LibHarvensAddonSettings, the library whose page in the game's Settings > Add-Ons
-- holds every console add-on's settings. The manifest names it under ConsoleDependsOn, so on a console it has
-- loaded before the add-on's files run. Nothing else of the add-on calls the library.
--
--   SettingsLib.Page(title) -> page, or nil and why
--                   the add-on's page, made once (asked again, the same page). With allowRefresh: after any row
--                   changes, the library reads every other row's value again, so the page shows what is saved
--   SettingsLib.Section(page, label)
--   SettingsLib.Line(page, { label, tooltip })                   a row of words
--   SettingsLib.Switch(page, { label, tooltip, get, set })       get() -> true or false; set(on)
--   SettingsLib.Slider(page, { label, tooltip, min, max, step, unit, get, set })
--                   whole numbers from min to max by step; unit is plain text (on the console the library takes
--                   its length: console-facts, LibHarvensAddonSettings); get() -> number; set(number)
--   SettingsLib.Button(page, { label, text, tooltip, press })   press() as the player presses it
-- A label, a tooltip or a button's text is text, or a function the library calls each time it shows the row.
--
-- Every function handed to the library is called from the library's code as the player moves on the page: each
-- runs guarded (Guard), so a throw is one error line and never reaches the library. A reading that throws gives
-- the row's fallback: a switch off, a slider its least, a text "".
local GM = GuildMarket
local Guard = GM.Guard

local SettingsLib = {}

local AUTHOR = "clubwratt"

local pages = {}

local function Library()
  local lib = rawget(_G, "LibHarvensAddonSettings")
  if type(lib) == "table" and type(lib.AddAddon) == "function" then
    return lib
  end
  return nil
end

-- A reading for the library: value's own where it is not a function; else fn's answer, or `fallback`.
local function Reading(label, value, fallback)
  if type(value) ~= "function" then
    return value
  end
  return function(...)
    local ran, answer = Guard.Call(label, value, ...)
    if ran and answer ~= nil then
      return answer
    end
    return fallback
  end
end

local function Doing(label, fn)
  return Guard.Wrap(label, function(...)
    fn(...)
  end)
end

local function Name(spec)
  return "the settings row " .. tostring(type(spec.label) == "string" and spec.label or "")
end

function SettingsLib.Page(title)
  if pages[title] then
    return pages[title]
  end
  local lib = Library()
  if not lib then
    return nil, "LibHarvensAddonSettings is not loaded"
  end
  local ran, page = Guard.Call("the settings page", lib.AddAddon, lib, title, { allowRefresh = true })
  if not ran or type(page) ~= "table" then
    return nil, "LibHarvensAddonSettings gave no page"
  end
  page.author, page.version = AUTHOR, "v" .. tostring(GM.version)
  pages[title] = page
  return page
end

local function Add(page, params)
  page:AddSetting(params)
end

function SettingsLib.Section(page, label)
  Add(page, { type = Library().ST_SECTION, label = label })
end

function SettingsLib.Line(page, spec)
  local name = Name(spec)
  Add(page, { type = Library().ST_LABEL, label = Reading(name, spec.label, ""),
    tooltip = Reading(name, spec.tooltip, "") })
end

function SettingsLib.Switch(page, spec)
  local name = Name(spec)
  Add(page, { type = Library().ST_CHECKBOX, label = Reading(name, spec.label, ""),
    tooltip = Reading(name, spec.tooltip, ""), getFunction = Reading(name, spec.get, false),
    setFunction = Doing(name, function(on) spec.set(on and true or false) end) })
end

function SettingsLib.Slider(page, spec)
  local name = Name(spec)
  Add(page, { type = Library().ST_SLIDER, label = Reading(name, spec.label, ""),
    tooltip = Reading(name, spec.tooltip, ""), min = spec.min, max = spec.max, step = spec.step,
    unit = tostring(spec.unit or ""), format = "%.0f", getFunction = Reading(name, spec.get, spec.min),
    setFunction = Doing(name, function(value) spec.set(tonumber(value)) end) })
end

function SettingsLib.Button(page, spec)
  local name = Name(spec)
  Add(page, { type = Library().ST_BUTTON, label = Reading(name, spec.label, ""),
    buttonText = Reading(name, spec.text, ""), tooltip = Reading(name, spec.tooltip, ""),
    clickHandler = Doing(name, function() spec.press() end) })
end

GM.SettingsLib = SettingsLib
