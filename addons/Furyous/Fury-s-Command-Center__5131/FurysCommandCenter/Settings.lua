-- Fury's Command Center - settings page (Settings > Addons > Fury's Command Center), 1.0.9.
-- The only place for the Command Center's settings since 1.0.10 (the window's own Settings tab is
-- gone), where you find every other addon's. Each part sits in its own box that opens and closes.
-- Needs LibAddonMenu-2.0 (required since 1.0.10).

local CC = FurysCommandCenter
local T = CC.Theme

local PANEL = "FurysCommandCenter_Settings"
local panel

-- One check box bound to a strip option.
local function Option(field, name, tooltip)
    return {
        type = "checkbox", name = name, tooltip = tooltip,
        getFunc = function() return CC.saved[field] == true end,
        setFunc = function(on)
            if field == "shown" then
                CC.SetStripShown(on)
            else
                CC.saved[field] = on
                CC.Rebuild()
            end
        end,
        default = CC.DEFAULTS[field],
    }
end

local function TileBox(tile)
    local tip = CC.TileTip(tile)
    return {
        type = "checkbox", name = "Tile: " .. tile.name,
        tooltip = ((tip and tip ~= "") and (tip .. "\n") or "") .. (tile.essential and "On from the start." or "Starts turned off."),
        getFunc = function() return CC.TileOn(tile) end,
        setFunc = function(on) CC.SetTileOn(tile, on) end,
        default = tile.essential == true,
    }
end

local function Options()
    local options = {
        { type = "description",
          text = "One place for all of Fury's addons: a small strip where each addon's tiles count what needs you, and a window " ..
                 "with a card per addon (/fury). The strip and its most useful tiles are on from the start; every other tile and " ..
                 "the inbox start turned off." },
        { type = "button", name = "Open the Command Center", width = "half",
          tooltip = "Opens the Command Center window (/fury): a card for each of your Fury addons, what needs you, and the inbox.",
          func = function() CC.OpenView("addons") end },
        { type = "button", name = "Open the inbox", width = "half",
          tooltip = "Opens the Inbox tab of the Command Center window (/fury inbox).",
          func = function() CC.OpenView("inbox") end },

        { type = "submenu", name = "The strip", fixed = true,
          tooltip = "Click to show or hide the settings of the strip.",
          controls = {
            { type = "header", name = "What it shows", tooltip = "The strip itself and what sits on it." },
            Option("shown", "Show the strip", "The small bar with your Fury addons and their tiles. /fury strip and its key do the same as this box."),
            Option("launchers", "A button for addons with no tile showing", "A Fury addon with a tile on the strip is opened from its tiles (left-click opens it at what the tile counts, right-click opens its settings). With this on, an addon with no tile on the strip gets a plain button instead, which works the same. Turn single ones off in each addon's box below."),
            Option("grouped", "One icon per addon", "With this on, the strip shows one icon for each Fury addon, with the number of its lines that need you, in place of one icon per tile. An addon with something urgent gets a ring and a \"!\". Hover an icon for its lines, each with its button. It counts the same lines as the Bridge tab, whether or not their tile is turned on below. Starts turned off."),
            Option("stripWords", "Name the top item in words", "With \"One icon per addon\" on and the strip as a row, the most urgent line is written out at the end of the strip. Starts turned off."),
            Option("quiet", "Hide tiles with nothing to show", "With this on, a tile whose number is 0 leaves the strip until it has something. Off: it stays, dimmed."),
            { type = "header", name = "When it shows", tooltip = "When the strip is on screen." },
            Option("always", "Show the strip without the cursor too", "With this on, the strip stays on screen while you play. Off: it shows only while your cursor is out, which is when you can click it."),
            Option("combat", "Hide the strip in combat", "With this on, the strip is hidden while you are in combat and comes back afterwards."),
            { type = "header", name = "Look", tooltip = "How the strip looks and where it sits." },
            Option("across", "A row of icons (off: a column)", "With this on, the icons sit side by side. Off: they are stacked."),
            Option("big", "Bigger icons", "With this on, the strip's icons are bigger."),
            Option("locked", "Lock the strip in place", "With this on, the strip can't be dragged. Off: drag its violet line to move it."),
            { type = "button", name = "Reset place", width = "half",
              tooltip = "Puts the strip back at the top of the screen, in the middle.",
              func = CC.ResetStripPlace },
          } },

        { type = "submenu", name = "Dates and times", fixed = true,
          tooltip = "Click to show or hide how every Fury addon writes a time.",
          controls = {
            { type = "description",
              text = "One setting for all of Fury's addons: how they write a time of day in their windows, lists and chat lines." },
            { type = "checkbox", name = "24-hour clock",
              tooltip = "With this on, every Fury addon writes times as 15:05. Off: 3:05 PM. Open windows show it the next time they redraw. Exports keep their own form. Starts turned off.",
              getFunc = function() return CC.saved.clock24 == true end,
              setFunc = function(on) CC.saved.clock24 = on; CC.Rebuild() end,
              default = false },
          } },

        { type = "submenu", name = "Inbox", fixed = true,
          tooltip = "Click to show or hide the settings of the inbox.",
          controls = {
            { type = "description",
              text = "Tiles count what needs you now; the inbox keeps what happened while you weren't looking: an automatic demotion, " ..
                     "a watched player joining, research done. The Command Center's icon on the strip shows how many are unread. " ..
                     "Kept for 14 days, at most 100." },
            { type = "checkbox", name = "Keep messages from your Fury addons",
              tooltip = "With this on, your Fury addons leave a line in the Inbox tab when something happens. Off: nothing is kept. Starts turned off.",
              getFunc = function() return CC.saved.inboxOn == true end,
              setFunc = function(on) CC.saved.inboxOn = on; CC.Rebuild() end,
              default = false },
          } },

        -- 1.0.30: Stealth mode (kept by LibFury, for every Fury addon)
        { type = "submenu", name = "Stealth mode", fixed = true,
          tooltip = "Click to show or hide the settings of Stealth mode: one switch that hides private things in every Fury addon while you teach a class, stream or share your screen.",
          controls = {
            { type = "description",
              text = "For classes, streams and screen sharing. One switch hides your private things in every Fury addon at once, and a small \"Stealth on\" badge shows on screen while it is on. Starts turned off." },
            { type = "header", name = "What it hides", tooltip = "What reads differently while Stealth mode is on." },
            { type = "checkbox", name = "Stealth mode",
              tooltip = "Hide everything below right now. Its key (Controls > Keybindings > Fury's Addons), /fury stealth and /furystealth do the same.",
              getFunc = function() return LibFury:IsStealth() end,
              setFunc = function(on) LibFury:SetStealth(on) end,
              default = false },
            { type = "editbox", name = "Hidden accounts and characters", isMultiline = true, isExtraWide = true,
              tooltip = "One per line: an @account, or a character's name. While Stealth mode is on, Fury's addons write them as \"Hidden\" or leave them out of their lists. Kept only on this PC, in your saved settings. Press Enter for a new line; the list is saved when you click outside the box.",
              getFunc = function() return LibFury:GetHiddenText() end,
              setFunc = function(text) LibFury:SetHiddenText(text) end,
              default = "" },
            { type = "checkbox", name = "Hide gold amounts",
              tooltip = "With this on, Fury's addons write gold as \"•••\" while Stealth mode is on: the Bridge, trader bids and costs, bank gold, sales. Off: gold shows as usual. Starts turned on.",
              getFunc = function() return not LibFury:ShowsGold() end,
              setFunc = function(on) LibFury:SetShowGold(not on) end,
              default = true },
            { type = "header", name = "How you switch it", tooltip = "Where the switch is, besides its key and /fury stealth." },
            { type = "checkbox", name = "Stealth button on the strip",
              tooltip = "A button right after the Command Center's icon on the strip: left-click turns Stealth mode on or off. While it is on, the button has a violet ring and the word \"on\". Starts turned off.",
              getFunc = function() return CC.saved.stealthButton == true end,
              setFunc = function(on) CC.saved.stealthButton = on; CC.Rebuild() end,
              default = false },
            { type = "header", name = "What it can't hide", tooltip = "Check these yourself before you share your screen." },
            { type = "description",
              text = "The game's own screens (guild roster, friends list, mail, character select, Settings > Addons and the keybindings list), other authors' addons, your chat, and programs outside the game." },
          } },
    }

    for _, entry in ipairs(CC.AddonList()) do
        local controls = {}
        if entry.builtin then
            controls[#controls + 1] = { type = "description",
                text = "Useful with no other addon. Each one you turn on shows on the strip and on the Command Center's own card. " ..
                       "Bag space is left out while Fury's Inventory Ledger is installed, riding and skill points while Fury's Character Tracker is, so nothing shows twice." }
        else
            controls[#controls + 1] = { type = "checkbox", name = "Its button when no tile shows",
                tooltip = "Shows a plain button for " .. entry.name .. " on the strip while none of its tiles is on it (when \"A button for addons with no tile showing\" is on in The strip). Its tiles open it too.",
                getFunc = function() return CC.saved.hiddenAddons[entry.name] ~= true end,
                setFunc = function(on) CC.SetLauncherOn(entry, on) end,
                default = true }
        end
        for _, tile in ipairs(CC.TileList(entry.name)) do controls[#controls + 1] = TileBox(tile) end
        local name = entry.builtin and "Built-in tiles (no other addon needed)" or entry.name
        options[#options + 1] = { type = "submenu", name = name, controls = controls,
            tooltip = "Click to show or hide the buttons and tiles of " .. (entry.builtin and "the Command Center itself" or entry.name) .. "." }
    end

    -- 1.0.12: the addons' boxes are sorted A to Z. The Command Center's own three boxes stay on
    -- top, in their order.
    options = T.Boxes(options)
    T.MoreOptions(options)
    return options
end

-- Built once every addon has loaded (at the first PLAYER_ACTIVATED), so every Fury addon and its
-- tiles are in the list.
function CC.InitSettings()
    if panel then return end
    local LAM = LibAddonMenu2
    panel = LAM:RegisterAddonPanel(PANEL, {
        type = "panel",
        name = CC.title,
        displayName = "|cA08CFF" .. CC.title .. "|r",
        author = "Furyous",
        version = CC.version,
        registerForRefresh = true,
        registerForDefaults = true,
    })
    LAM:RegisterOptionControls(PANEL, Options())
    T.StylePanel(panel)   -- 1.0.12: glyph and Prose Antique title
    -- the strip's menu (lock, column...) may have changed something since: show it as it is now
    CALLBACK_MANAGER:RegisterCallback("LAM-PanelOpened", function(opened)
        if opened == panel then CALLBACK_MANAGER:FireCallbacks("LAM-RefreshPanel", panel) end
    end)
end

-- Opens Settings > Addons > Fury's Command Center.
function CC.OpenSettings()
    CC.HideView()
    LibAddonMenu2:OpenToPanel(panel)
end
