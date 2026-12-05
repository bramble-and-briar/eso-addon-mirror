-- AlchemySurveyRerollerSettings.lua: LibHarvensAddonSettings panel (optional; without it the defaults stand)
--
-- Top level: the switch and ALERT AT. Everything else sits in submenus: on console a section row opens the rows that
-- follow it, up to the next section. The wanted colour sits with the wanted plants, the other dot colours under DOTS.
local Settings = {}
local NodeUtils = AlchemySurveyReroller.NodeUtils

local function S() return AlchemySurveyReroller.state.savedVars.settings end

Settings.panel = nil

---@param onChange fun()|nil
local function Check(LAS, label, key, tooltip, onChange)
    return { type = LAS.ST_CHECKBOX, label = label, tooltip = tooltip, getFunction = function() return S()[key] end,
        setFunction = function(v) S()[key] = v; if onChange then onChange() end end }
end
---@param unit string|nil a plain string: the library takes its length before it would call a function
local function Slider(LAS, label, key, min, max, step, tooltip, unit)
    return { type = LAS.ST_SLIDER, label = label, tooltip = tooltip, min = min, max = max, step = step, format = "%d", unit = unit,
        getFunction = function() return S()[key] end, setFunction = function(v) S()[key] = v end }
end
local function Color(LAS, label, key, tooltip)
    return { type = LAS.ST_COLOR, label = label, tooltip = tooltip,
        getFunction = function() local c = S()[key]; return c.r, c.g, c.b, c.a end,
        setFunction = function(r, g, b, a) local c = S()[key]; c.r, c.g, c.b, c.a = r, g, b, a or c.a end }
end
local function Section(LAS, label, tooltip)
    return { type = LAS.ST_SECTION, label = label, tooltip = tooltip }
end
local function Button(LAS, label, buttonText, tooltip, onClick)
    return { type = LAS.ST_BUTTON, label = label, buttonText = buttonText, tooltip = tooltip, clickHandler = onClick }
end

function Settings.Initialize()
    local LAS = _G["LibHarvensAddonSettings"]
    if not (LAS and LAS.AddAddon) then return end
    local panel = LAS:AddAddon(AlchemySurveyReroller.displayName)
    if not panel then return end
    panel.author, panel.version = "clubwratt", AlchemySurveyReroller.version
    Settings.panel = panel
    local function Add(row) panel:AddSetting(row) end
    local Survey, Value, LogUtils = AlchemySurveyReroller.Survey, AlchemySurveyReroller.Value, AlchemySurveyReroller.LogUtils

    Add(Check(LAS, "SURVEY SITES", "enabled", "At a survey site: a dot on every node, the nodes counted by name under the compass, RESET and SPAWNED as the set is re-rolled, and what it is worth."))
    Add(Slider(LAS, "ALERT AT", "alertAt", 1, 6, 1, "Announce on screen when this many wanted plants stand at the site. RE-ROLL as soon as the set cannot reach this any more."))

    Add(Section(LAS, "WANTED PLANTS", "The plants worth keeping a set for. They are counted for ALERT AT and get the wanted dot color."))
    for _, name in ipairs(NodeUtils.FLOWERS) do
        local key = NodeUtils.Key(name)
        Add({ type = LAS.ST_CHECKBOX, label = name, getFunction = function() return S().wanted[key] == true end,
            setFunction = function(v) S().wanted[key] = v and true or false end })   -- false, not nil: a missing key is filled from the defaults at the next load
    end
    Add(Color(LAS, "Wanted dot color", "wantedColor", "The dot on a wanted plant. Also the color of the text that says enough of them stand there (\"2 COLUMBINE\")."))
    Add(Color(LAS, "Re-roll text color", "rerollColor", "The text that says too few of them stand there (\"ONLY 1: RE-ROLL\")."))

    Add(Section(LAS, "VALUE", "What a set is worth in gold, from TSC Price Fetcher's prices and from how many items your nodes have given."))
    Add(Check(LAS, "Show value", "showValue", "Under the tally: what the set that stands is worth (average, and the least and most its nodes may give), and after harvesting what you looted. Needs the add-on TSC Price Fetcher."))
    Add(Button(LAS, "FORGET YIELDS", "Forget", "Forget how many items your nodes have given so far. Until three nodes are harvested again a plant counts as 6 to 12.", function() Value.ForgetYields(); LogUtils.Log("yields forgotten") end))

    Add(Section(LAS, "SITES", "A site is found by two nodes read with a survey prefix (Lush, Rich, Pristine, Protean) near one another, or by four nodes standing together."))
    Add(Button(LAS, "SITE HERE", "Set", "Put the survey site where you stand, for a site that is not found by itself. Stand in the middle of its nodes.", function() Survey.MarkHere() end))
    Add(Button(LAS, "FORGET SITES", "Forget", "Forget every survey site, in every zone.", function() Survey.Forget() end))
    Add(Check(LAS, "Only with a survey report", "needReport", "Look for a site only while a survey report is in your bag: without one no site has nodes, and the add-on rests."))

    Add(Section(LAS, "DOTS"))
    Add(Slider(LAS, "DOT SIZE", "dotSizeCm", 10, 200, 5, "Apparent size (cm) of a dot 10 m away."))
    Add(Check(LAS, "BLACK OUTLINE", "outline"))
    Add(Color(LAS, "Unread dot color", "unreadColor", "A node whose name is not read yet: sweep the compass over it."))
    Add(Color(LAS, "Other dot color", "otherColor", "A node read as a plant you do not want."))
    Add(Color(LAS, "Empty site dot color", "emptyColor", "The one dot on a site while no node stands there."))

    Add(Section(LAS, "DEBUG"))
    Add(Button(LAS, "LOG NODES NOW", "Log", "Write every node the compass knows of to the log: where it is, what it is called. For a site that is not found: stand in it, press this, then export.", function() Survey.Dump() end))
    Add(Button(LAS, "EXPORT LOG", "Export", "Send the buffered log to the LibConsoleLogger receiver.", function() LogUtils.Export() end))
    Add(Check(LAS, "Event log", "log", "Write what happens at a survey site to LibConsoleLogger (never to chat)."))
    Add(Check(LAS, "Detection log", "debug", "Also write every compass pin, position and name read. Fills the log fast."))
end

AlchemySurveyReroller.Settings = Settings
