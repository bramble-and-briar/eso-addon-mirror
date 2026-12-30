-- The settings page.

local FIL = FurysInventoryLedger
local I = FIL.inner
local Msg, LEFT_GUILD_DAYS, ScanEverythingReadable = I.Msg, I.LEFT_GUILD_DAYS, I.ScanEverythingReadable

-- Settings page (Settings > Addons > Fury's Inventory Toolset), LibAddonMenu-2.0
local settingsPanel
local window   -- the settings window (LibFury, T.BoxDoor)

function FIL.SetBrowserDock(key, value)
    I.SV.settings.browserDock = I.SV.settings.browserDock or {}
    I.SV.settings.browserDock[key] = value or nil
    FIL.ApplyBrowserDock()
end

-- Every feature sits in its own box that opens and closes. Done by the shared file (LibFury, T.Boxes),
-- which also sorts the boxes A to Z.
local function Boxes(options)
    return FIL.Theme.Boxes(options)
end

local function AddAll(list, more)
    for _, each in ipairs(more) do list[#list + 1] = each end
end

local function StartRows()
    return {
        { type = "description",
          text = GetString(SI_FURYSINVENTORYLEDGER_EVERY_ITEM_YOU_OWN_IN_ONE_LIST_OPENS) },
        { type = "button", name = GetString(SI_FURYSINVENTORYLEDGER_START_HERE), width = "half",
          tooltip = GetString(SI_FURYSINVENTORYLEDGER_A_SHORT_GUIDE_THROUGH_THE_FIRST),
          func = function() FIL.ShowWalkthrough() end },
        { type = "button", name = GetString(SI_FURYSINVENTORYLEDGER_OPEN_THE_SUMMARY), width = "half",
          tooltip = GetString(SI_FURYSINVENTORYLEDGER_OPENS_THE_SUMMARY_WINDOW_FLEDGER_DOES),
          func = function() FIL.OpenSummary() end },
    }
end

local function CopyBox()
    return {
        { type = "header", name = GetString(SI_FURYSINVENTORYLEDGER_COPY_WINDOW),
            tip = GetString(SI_FURYSINVENTORYLEDGER_THE_WHOLE_LIST_AS_TEXT_TO) },
        { type = "dropdown", name = GetString(SI_FURYSINVENTORYLEDGER_SEPARATOR),
          tooltip = GetString(SI_FURYSINVENTORYLEDGER_HOW_COLUMNS_ARE_SEPARATED_IN_THE),
          choices = { GetString(SI_FURYSINVENTORYLEDGER_TAB), GetString(SI_FURYSINVENTORYLEDGER_COMMA) },
              choicesValues = { "tab", "comma" },
          getFunc = function() return I.SV.settings.sep end,
          setFunc = function(value) I.SV.settings.sep = value end },
        { type = "button", name = GetString(SI_FURYSINVENTORYLEDGER_OPEN_THE_COPY_WINDOW),
          tooltip = GetString(SI_FURYSINVENTORYLEDGER_OPENS_THE_WHOLE_LIST_AS_TEXT),
          func = function() FIL.OpenWindow() end },
    }
end

local function TooltipBox()
    return {
        { type = "header", name = GetString(SI_FURYSINVENTORYLEDGER_INVENTORY_TOOLTIPS),
            tip = GetString(SI_FURYSINVENTORYLEDGER_HOW_MANY_OF_AN_ITEM_YOU),
          state = function() return I.SV.settings.tooltip == true end },
        { type = "checkbox", name = GetString(SI_FURYSINVENTORYLEDGER_SHOW_WHAT_I_OWN_ON_ITEM),
          tooltip = GetString(SI_FURYSINVENTORYLEDGER_ADDS_ONE_LINE_TO_ITEM_TOOLTIPS),
          getFunc = function() return I.SV.settings.tooltip end,
          setFunc = function(value) I.SV.settings.tooltip = value; FIL.HookTooltips() end },
        { type = "checkbox", name = GetString(SI_FURYSINVENTORYLEDGER_ONE_LINE_PER_PLACE),
          tooltip = GetString(SI_FURYSINVENTORYLEDGER_INSTEAD_OF_ONE_LINE_THE_TOOLTIP),
          disabled = function() return not I.SV.settings.tooltip end,
          getFunc = function() return I.SV.settings.tooltipLines end,
          setFunc = function(value) I.SV.settings.tooltipLines = value end },
    }
end

local function WindowBox()
    return {
        -- The inventory window (Browser.lua), modeled on Inventory Insight.
        { type = "header", name = GetString(SI_FURYSINVENTORYLEDGER_INVENTORY_WINDOW),
            tip = GetString(SI_FURYSINVENTORYLEDGER_EVERY_ITEM_ON_EVERY_ACCOUNT_BESIDE),
          state = function()
              for _, on in pairs(I.SV.settings.browserDock or {}) do if on then return true end end
              return false
          end },
        { type = "description",
          text = GetString(SI_FURYSINVENTORYLEDGER_A_WINDOW_WITH_EVERY_ITEM_YOU_OWN_FILTER) },
        { type = "checkbox", name = GetString(SI_FURYSINVENTORYLEDGER_SHOW_BESIDE_THE_BAG), furyChip = "bag",
          tooltip = GetString(SI_FURYSINVENTORYLEDGER_THE_WINDOW_OPENS_ON_THE_LEFT),
          getFunc = function() return (I.SV.settings.browserDock or {}).bag end,
          setFunc = function(value) FIL.SetBrowserDock("bag", value) end },
        { type = "checkbox", name = GetString(SI_FURYSINVENTORYLEDGER_SHOW_BESIDE_THE_BANK), furyChip = "bank",
          tooltip = GetString(SI_FURYSINVENTORYLEDGER_THE_WINDOW_OPENS_ON_THE_LEFT_2),
          getFunc = function() return (I.SV.settings.browserDock or {}).bank end,
          setFunc = function(value) FIL.SetBrowserDock("bank", value) end },
        { type = "checkbox", name = GetString(SI_FURYSINVENTORYLEDGER_SHOW_BESIDE_THE_GUILD_BANK), furyChip = "guildBank",
          tooltip = GetString(SI_FURYSINVENTORYLEDGER_THE_WINDOW_OPENS_ON_THE_LEFT_3),
          getFunc = function() return (I.SV.settings.browserDock or {}).guildBank end,
          setFunc = function(value) FIL.SetBrowserDock("guildBank", value) end },
        { type = "checkbox", name = GetString(SI_FURYSINVENTORYLEDGER_SHOW_BESIDE_HOUSE_STORAGE), furyChip = "house",
          tooltip = GetString(SI_FURYSINVENTORYLEDGER_THE_WINDOW_OPENS_ON_THE_LEFT_4),
          getFunc = function() return (I.SV.settings.browserDock or {}).houseBank end,
          setFunc = function(value) FIL.SetBrowserDock("houseBank", value) end },
        { type = "checkbox", name = GetString(SI_FURYSINVENTORYLEDGER_READ_GUILD_BANKS),
          tooltip = GetString(SI_FURYSINVENTORYLEDGER_ADDS_GUILD_BANKS_TO_THE_WINDOW),
          getFunc = function() return I.SV.settings.guildBanks end,
          setFunc = function(value) FIL.SetGuildBanks(value) end },
        { type = "slider", name = GetString(SI_FURYSINVENTORYLEDGER_KEEP_LEFT_GUILD_BANKS),
          tooltip = GetString(SI_FURYSINVENTORYLEDGER_KEEP_LEFT_GUILD_BANKS_TIP),
          min = 1, max = 90, step = 1, default = LEFT_GUILD_DAYS,
          getFunc = function() return FIL.LeftGuildDays() end,
          setFunc = function(value) I.SV.settings.leftGuildDays = value end },
        { type = "button", name = GetString(SI_LIBFURY_W_OPEN_THE_WINDOW),
          tooltip = GetString(SI_FURYSINVENTORYLEDGER_OPENS_THE_WINDOW_ON_ITS_OWN),
          func = function() FIL.ToggleBrowser() end },
        { type = "button", name = GetString(SI_FURYSINVENTORYLEDGER_RESET_PLACE_AND_SIZE),
          tooltip = GetString(SI_FURYSINVENTORYLEDGER_DRAG_THE_WINDOW_BY_ITS_TITLE),
          func = function() FIL.ResetBrowserSpot() end },
    }
end

local function MarketBox(marketNames, marketKeys)
    return {
        -- Market value (Price.lua)
        { type = "header", name = GetString(SI_FURYSINVENTORYLEDGER_MARKET_VALUE),
            tip = GetString(SI_FURYSINVENTORYLEDGER_WHAT_YOUR_ITEMS_WOULD_SELL_FOR),
          state = function() return I.SV.settings.market == true end },
        { type = "description",
          text = GetString(SI_FURYSINVENTORYLEDGER_ADDS_WHAT_YOUR_ITEMS_WOULD_SELL_FOR_TILE) },
        { type = "checkbox", name = GetString(SI_FURYSINVENTORYLEDGER_SHOW_MARKET_VALUE),
          tooltip = GetString(SI_FURYSINVENTORYLEDGER_TURNS_ON_THE_MARKET_VALUE_TILE),
          getFunc = function() return I.SV.settings.market == true end,
          setFunc = function(value)
              I.SV.settings.market = value or nil
              if not value then FIL.Price.Stop() end
              FIL.MarketChanged()
          end },
        { type = "dropdown", name = GetString(SI_FURYSINVENTORYLEDGER_PRICES_FROM),
          tooltip = GetString(SI_FURYSINVENTORYLEDGER_WHICH_PRICE_ADD_ON_THE_PRICES_COME_FROM),
          choices = marketNames, choicesValues = marketKeys,
          disabled = function() return not I.SV.settings.market or marketKeys[1] == "none" end,
          getFunc = function() return FIL.Price.Source() or "none" end,
          setFunc = function(value)
              if value ~= "none" then I.SV.settings.marketSource = value end
              FIL.MarketChanged()
          end },
        { type = "checkbox", name = GetString(SI_FURYSINVENTORYLEDGER_WORTH_COLUMN_IN_THE_INVENTORY_WINDOW),
          tooltip = GetString(SI_FURYSINVENTORYLEDGER_SHOWS_WHAT_EACH_ROW_IS_WORTH),
          disabled = function() return not I.SV.settings.market end,
          getFunc = function() return not I.SV.settings.marketNoColumn end,
          setFunc = function(value)
              I.SV.settings.marketNoColumn = (not value) or nil
              FIL.MarketChanged()
          end },
    }
end

local function ScanBox()
    return {
        { type = "header", name = GetString(SI_FURYSINVENTORYLEDGER_SCANNING),
            tip = GetString(SI_FURYSINVENTORYLEDGER_READING_THIS_CHARACTER_AND_YOUR_STORAGE) },
        { type = "button", name = GetString(SI_FURYSINVENTORYLEDGER_RESCAN_NOW),
          tooltip = GetString(SI_FURYSINVENTORYLEDGER_READS_THIS_CHARACTER_THE_BANK_THE),
          func = function()
              ScanEverythingReadable()
              Msg(GetString(SI_FURYSINVENTORYLEDGER_RESCANNED_THIS_CHARACTER_BANK_CRAFT_BAG))
          end },
        { type = "description",
          text = GetString(SI_FURYSINVENTORYLEDGER_THE_ADDON_READS_THE_CHARACTER_YOU_ARE_ON) },
    }
end

local function BuildSettings()
    local LAM = LibAddonMenu2
    settingsPanel = LAM:RegisterAddonPanel("FurysInventoryLedgerSettings", {
        type = "panel",
        name = FIL.title,
        displayName = "|c" .. FIL.Theme.HEX.VIOLET .. FIL.title .. "|r",
        author = "Furyous",
        version = FIL.version,
        website = "https://www.esoui.com/downloads/info5099.html",
        slashCommand = "/ledgersettings",
        registerForRefresh = true,   -- switches that depend on another one, and box on/off names, update at once
    })
    -- F names for every slash command. The f name is only set when no other addon has it; the old name
    -- keeps working.
    if SLASH_COMMANDS["/fledgersettings"] == nil then SLASH_COMMANDS["/fledgersettings"] = function() LAM:OpenToPanel(settingsPanel) end end
    -- The price add-ons installed, for Market value > Prices from
    local marketNames, marketKeys = FIL.Price.Choices()
    if #marketKeys == 0 then
        marketNames, marketKeys = { GetString(SI_FURYSINVENTORYLEDGER_NONE_INSTALLED) }, { "none" }
    end
    local options = {}
    AddAll(options, StartRows())
    AddAll(options, CopyBox())
    AddAll(options, TooltipBox())
    AddAll(options, WindowBox())
    AddAll(options, MarketBox(marketNames, marketKeys))
    AddAll(options, ScanBox())
    -- The Command Center tiles' settings, when the Command Center is installed (CommandCenter.lua)
    if FurysCommandCenter then FIL.CommandCenterOptions(options) end
    -- The Windows tools box (it was "Export to Excel (Windows)") sits last, after the tiles.
    local windowsTools = {
        { type = "header", name = GetString(SI_LIBFURY_W_WINDOWS_TOOLS), fixed = true,
            tip = GetString(SI_FURYSINVENTORYLEDGER_ONE_SPREADSHEET_FILE_WITH_EVERY_ITEM) },
        { type = "description",
          text = GetString(SI_FURYSINVENTORYLEDGER_FOR_ONE_SPREADSHEET_FILE_WITH_EVERY_ITEM_CLICK) },
        { type = "button", name = GetString(SI_FURYSINVENTORYLEDGER_PREPARE_THE_EXCEL_FILE),
          tooltip = GetString(SI_FURYSINVENTORYLEDGER_BUILDS_THE_FULL_LIST_FOR_THE),
          func = function() FIL.PrepareExport() end },
        { type = "button", name = GetString(SI_FURYSINVENTORYLEDGER_GET_FURYS_TOOLS),
          tooltip = GetString(SI_FURYSINVENTORYLEDGER_OPENS_THE_FURYS_TOOLS_PAGE),
          func = function() RequestOpenUnsafeURL(FIL.toolsUrl) end },
    }
    for _, option in ipairs(windowsTools) do options[#options + 1] = option end
    for _, o in ipairs(FIL.Theme.ChatOptions()) do options[#options + 1] = o end   -- Chat messages
    for _, o in ipairs(FIL.Theme.ThemeOptions()) do options[#options + 1] = o end   -- Theme (Fury's theme / ESO theme)
    options = Boxes(options)   -- each feature in its own box
    FIL.Theme.MoreOptions(options)   -- the other Fury addons, at the very end (open)
    -- The settings window: the same boxes as short rows (LibFury). The big button that opens it comes first.
    window = FIL.Theme.BoxDoor(options, { panel = settingsPanel, title = FIL.title, version = FIL.version,
        start = function() FIL.ShowWalkthrough() end,
        columns = { { key = "bag", title = GetString(SI_FURYSINVENTORYLEDGER_BAG) }, { key = "bank", title = GetString(SI_LIBFURY_W_BANK) },
            { key = "guildBank", title = GetString(SI_LIBFURY_W_GUILD_BANKS) },
            { key = "house", title = GetString(SI_FURYSINVENTORYLEDGER_HOUSE_STORAGE) } } })
    LAM:RegisterOptionControls("FurysInventoryLedgerSettings", options)
    FIL.Theme.StylePanel(settingsPanel)   -- glyph and Prose Antique title
    -- Switches changed elsewhere (Start here, /ledger commands) show right when the page opens
    CALLBACK_MANAGER:RegisterCallback("LAM-PanelOpened", function(opened)
        if opened == settingsPanel then CALLBACK_MANAGER:FireCallbacks("LAM-RefreshPanel", settingsPanel) end
    end)
end

-- The gear on the copy window, /ledger settings and /ledgersettings all land here.
function FIL.OpenSettings()
    window:Show()
end

I.BuildSettings = BuildSettings
