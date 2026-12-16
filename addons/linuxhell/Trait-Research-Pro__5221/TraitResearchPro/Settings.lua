local TRP = TraitResearchPro

local COLOR_HEADER = "|cC5A572"
local COLOR_DIM    = "|c8A8A8A"

local function LineName(craftType, line)
    local name = GetSmithingResearchLineInfo(craftType, line)
    return zo_strformat("<<1>>", name or ("Line " .. line))
end

local function Rescan()
    TRP.ScheduleScan(300)
end

-- Builds the controls of one item category submenu.
local function CategoryControls(cat)
    local traitList = TRP.TRAITS[cat.traits]
    local function cs() return TRP.GetCategorySettings(cat.id) end
    local function disabled() return not cs().enabled end

    local controls = {
        {
            type = "checkbox",
            name = "Enable this category",
            tooltip = "When off, nothing in " .. cat.name .. " is auto-marked.",
            getFunc = function() return cs().enabled end,
            setFunc = function(v) cs().enabled = v; Rescan() end,
            default = true,
        },

        -- Item types --------------------------------------------------------
        { type = "header", name = COLOR_HEADER .. "Item types|r" },
    }

    if cat.first ~= cat.last then
        controls[#controls + 1] = {
            type = "button", name = "All types", width = "half", disabled = disabled,
            func = function()
                for line = cat.first, cat.last do cs().disabledLines[line] = nil end
                Rescan()
            end,
        }
        controls[#controls + 1] = {
            type = "button", name = "No types", width = "half", disabled = disabled,
            func = function()
                for line = cat.first, cat.last do cs().disabledLines[line] = true end
                Rescan()
            end,
        }
    end

    for line = cat.first, cat.last do
        controls[#controls + 1] = {
            type = "checkbox",
            name = LineName(cat.craftType, line),
            width = "half",
            disabled = disabled,
            getFunc = function() return not cs().disabledLines[line] end,
            setFunc = function(v) cs().disabledLines[line] = (not v) or nil; Rescan() end,
            default = true,
        }
    end

    -- Traits ------------------------------------------------------------------
    controls[#controls + 1] = { type = "header", name = COLOR_HEADER .. "Traits to research|r" }
    controls[#controls + 1] = {
        type = "button", name = "All traits", width = "half", disabled = disabled,
        func = function()
            for _, t in ipairs(traitList) do cs().traits[t] = true end
            Rescan()
        end,
    }
    controls[#controls + 1] = {
        type = "button", name = "No traits", width = "half", disabled = disabled,
        func = function()
            for _, t in ipairs(traitList) do cs().traits[t] = nil end
            Rescan()
        end,
    }

    for _, traitType in ipairs(traitList) do
        controls[#controls + 1] = {
            type = "checkbox",
            name = TRP.TraitName(traitType),
            tooltip = zo_strformat("<<1>>", GetString("SI_ITEMTRAITTYPE", traitType)),
            width = "half",
            disabled = disabled,
            getFunc = function() return cs().traits[traitType] == true end,
            setFunc = function(v) cs().traits[traitType] = v or nil; Rescan() end,
            default = false,
        }
    end

    return controls
end

local function Option(key, name, tooltip, rescan, extra)
    local control = {
        type = "checkbox", name = name, tooltip = tooltip,
        getFunc = function() return TRP.sv[key] end,
        setFunc = function(v)
            TRP.sv[key] = v
            if rescan then Rescan() end
        end,
        default = TRP.defaults[key],
    }
    if extra then for k, v in pairs(extra) do control[k] = v end end
    return control
end

local QUALITY_CHOICES, QUALITY_VALUES = {}, {}
for q = (ITEM_FUNCTIONAL_QUALITY_NORMAL or 1), (ITEM_FUNCTIONAL_QUALITY_LEGENDARY or 5) do
    local color = GetItemQualityColor(q)
    QUALITY_CHOICES[#QUALITY_CHOICES + 1] = color:Colorize(zo_strformat("<<1>>", GetString("SI_ITEMQUALITY", q)))
    QUALITY_VALUES[#QUALITY_VALUES + 1] = q
end

function TRP.CreateSettings()
    local LAM = LibAddonMenu2
    if not LAM then return end

    TRP.panel = LAM:RegisterAddonPanel("TraitResearchProPanel", {
        type = "panel",
        name = TRP.displayName,
        displayName = "|c3FA9F5Trait Research Pro|r",
        author = "Trait Research Pro",
        version = TRP.version,
        slashCommand = "/trpsettings",
        registerForRefresh = true,
        registerForDefaults = true,
    })

    local options = {
        {
            type = "description",
            text = "Pick, for each item category, which item types and which traits you want to research. "
                .. "Matching items get FCO ItemSaver's |cFFFFFFresearch icon|r. Marks on traits you already know "
                .. "or are researching right now are removed automatically and reported in chat.\n"
                .. COLOR_DIM .. "Commands: /trp scan, /trp check, /trp research, /trp status|r",
        },

        { type = "header", name = COLOR_HEADER .. "Marking|r" },
        Option("autoMark", "Auto-mark items", "Mark items that match your categories automatically.", true),
        Option("onePerTrait", "Only one item per trait", "Mark a single item for each item type + trait. Extra copies stay unmarked.", true),
        Option("preferLowQuality", "Prefer lowest quality copy", "When several items qualify for the same trait, mark the one with the lowest quality.", true),
        Option("scanBank", "Include bank", "Also mark items stored in your bank.", true),

        { type = "header", name = COLOR_HEADER .. "Protection filters|r" },
        Option("ignoreSets", "Skip set items", "Never auto-mark items that belong to a set.", true),
        Option("ignoreCrafted", "Skip crafted items", "Never auto-mark items made by a player.", true),
        Option("ignoreLocked", "Skip locked items", "Never auto-mark items locked with the game's own lock.", true),
        Option("ignoreOtherMarks", "Skip items with other FCOIS marks", "Never auto-mark items that already carry another FCO ItemSaver icon (gear, sell, deconstruct...).", true),
        {
            type = "dropdown",
            name = "Highest quality to mark",
            tooltip = "Items above this quality are never auto-marked.",
            choices = QUALITY_CHOICES,
            choicesValues = QUALITY_VALUES,
            getFunc = function() return TRP.sv.maxQuality end,
            setFunc = function(v) TRP.sv.maxQuality = v; Rescan() end,
            default = TRP.defaults.maxQuality,
        },

        { type = "header", name = COLOR_HEADER .. "Crafting stations|r" },
        Option("autoResearch", "Auto-research at stations", "Research marked items as soon as you open a Blacksmithing, Clothing, Woodworking or Jewelry Crafting station."),
        {
            type = "dropdown",
            name = "Research order",
            tooltip = "Which item types get the free research slots first.",
            choices = { "Fastest research first", "Slowest research first" },
            choicesValues = { "fastest", "slowest" },
            getFunc = function() return TRP.sv.researchOrder end,
            setFunc = function(v) TRP.sv.researchOrder = v end,
            disabled = function() return not TRP.sv.autoResearch end,
            default = TRP.defaults.researchOrder,
        },

        { type = "header", name = COLOR_HEADER .. "Chat|r" },
        Option("chatOnMark", "Announce new marks", "Write to chat whenever an item gets marked."),
        Option("chatOnResearch", "Announce auto-research", "Write to chat whenever the addon starts a research."),
        Option("chatOnSkip", "Explain skipped items", "When an item has a trait you selected but a filter blocks it (set item, crafted, locked, quality...), tell in chat why it was not marked."),

        { type = "header", name = COLOR_HEADER .. "Alerts|r" },
        Option("alertColorize", "Colored messages", "Show alert messages (unmarked, skipped, research started) in a highlight color."),
        {
            type = "colorpicker",
            name = "Message color",
            getFunc = function() local c = TRP.sv.alertColor return c.r, c.g, c.b end,
            setFunc = function(r, g, b) TRP.sv.alertColor = { r = r, g = g, b = b } end,
            disabled = function() return not TRP.sv.alertColorize end,
            default = { r = 1, g = 0.25, b = 0.25 },
        },
        Option("alertPopChat", "Pop up the chat", "Open the chat window when an alert arrives, like an incoming whisper, so you don't have to press Enter."),
        Option("alertSound", "Play a sound", "Play a notification sound when an alert arrives."),
        Option("alertOnScreen", "On-screen announcement", "Also show the alert in the middle of the screen. Many alerts at once are grouped into one."),
        {
            type = "button", name = "Test alert", width = "half",
            func = function() TRP.Alert("This is a test alert from Trait Research Pro.", "Trait Research Pro test alert") end,
        },

        { type = "header", name = COLOR_HEADER .. "Item categories|r" },
        {
            type = "button", name = "Enable all traits everywhere", width = "half",
            func = function()
                for _, cat in ipairs(TRP.CATEGORIES) do
                    local c = TRP.GetCategorySettings(cat.id)
                    c.enabled = true
                    for _, t in ipairs(TRP.TRAITS[cat.traits]) do c.traits[t] = true end
                end
                Rescan()
            end,
        },
        {
            type = "button", name = "Clear all traits", width = "half",
            isDangerous = true, warning = "Removes every trait selection in all categories.",
            func = function()
                for _, cat in ipairs(TRP.CATEGORIES) do
                    TRP.GetCategorySettings(cat.id).traits = {}
                end
                Rescan()
            end,
        },
    }

    for _, cat in ipairs(TRP.CATEGORIES) do
        options[#options + 1] = {
            type = "submenu",
            name = cat.name,
            icon = cat.icon,
            controls = CategoryControls(cat),
        }
    end

    options[#options + 1] = { type = "divider" }
    options[#options + 1] = {
        type = "button", name = "Scan now", width = "half",
        func = function() TRP.Scan(); TRP.Msg("Inventory scanned.") end,
    }
    options[#options + 1] = {
        type = "button", name = "Show status", width = "half",
        func = function() TRP.PrintStatus() end,
    }

    LAM:RegisterOptionControls("TraitResearchProPanel", options)
end
