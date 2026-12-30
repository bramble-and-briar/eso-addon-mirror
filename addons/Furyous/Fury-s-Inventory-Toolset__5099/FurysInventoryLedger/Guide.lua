-- The slash commands, and Start here, the guide through the first setup.

local FIL = FurysInventoryLedger
local I = FIL.inner
local Msg, Drop, ScanPlacedFurniture, ScanEverythingReadable = I.Msg, I.Drop, I.ScanPlacedFurniture, I.ScanEverythingReadable

-- A line of chat help: no zo_strformat, so "<words>" and "|" style text shows as typed.
local function Help(text)
    FIL.Theme.Chat(text)
end

-- Slash commands
local function ListCharacters()
    local seen = {}
    Msg(GetString(SI_FURYSINVENTORYLEDGER_SCANNED_CHARACTERS_FOR), GetDisplayName())
    for id, ch in pairs(I.acct.chars) do
        seen[id] = true
        Msg("  <<1>> - <<2>>", ch.name, FIL.ShowTime(ch.updated))
    end
    local missing = {}
    -- From the one list every Fury addon reads (LibFury.Chars)
    for _, entry in ipairs(LibFury.Chars.List()) do
        if not seen[entry.id] then missing[#missing + 1] = entry.name end
    end
    if #missing > 0 then
        Msg(GetString(SI_FURYSINVENTORYLEDGER_NOT_SCANNED_YET_LOG_IN_ONCE), table.concat(missing, ", "))
    else
        Msg(GetString(SI_FURYSINVENTORYLEDGER_EVERY_CHARACTER_ON_THIS_ACCOUNT_HAS))
    end
end

local function Forget(name)
    local typed = zo_strtrim(name or "")
    name = typed:lower()
    if name == "" then Msg(GetString(SI_FURYSINVENTORYLEDGER_USAGE_FLEDGER_FORGET_CHARACTER_NAME)) return end
    for id, ch in pairs(I.acct.chars) do
        if ch.name:lower() == name then
            if id == GetCurrentCharacterId() then
                Msg(GetString(SI_FURYSINVENTORYLEDGER_CAN_T_FORGET_THE_CHARACTER_YOU))
                return
            end
            for _, cont in pairs(ch.containers or {}) do Drop(cont) end
            I.acct.chars[id] = nil
            I.dirty = true
            I.exportDirty = true
            Msg(GetString(SI_FURYSINVENTORYLEDGER_FORGOT), ch.name)
            return
        end
    end
    Msg(GetString(SI_FURYSINVENTORYLEDGER_NO_SCANNED_CHARACTER_NAMED_FLEDGER_CHARS), typed)
end

-- Start here: one page on how the ledger works, the same window as every Fury addon.
local START = {
    { title = GetString(SI_FURYSINVENTORYLEDGER_N1_GET_YOUR_THINGS_ON_THE), lines = {
        GetString(SI_FURYSINVENTORYLEDGER_LOG_IN_ON_EACH_CHARACTER_ONCE),
        GetString(SI_FURYSINVENTORYLEDGER_OPEN_AND_CLOSE_EACH_HOUSE_STORAGE),
        GetString(SI_FURYSINVENTORYLEDGER_THE_SUMMARY_S_STILL_TO_READ),
    } },
    { title = GetString(SI_FURYSINVENTORYLEDGER_N2_THE_SUMMARY), lines = {
        GetString(SI_FURYSINVENTORYLEDGER_TOTALS_WITH_THE_CHANGE_SINCE_YESTERDAY),
        GetString(SI_FURYSINVENTORYLEDGER_TYPE_PART_OF_AN_ITEM_OR),
        GetString(SI_FURYSINVENTORYLEDGER_SH_START_TOMORROW),
    } },
    { title = GetString(SI_FURYSINVENTORYLEDGER_N3_THE_INVENTORY_WINDOW), lines = {
        GetString(SI_FURYSINVENTORYLEDGER_A_LIST_OF_EVERYTHING_YOU_OWN),
        GetString(SI_FURYSINVENTORYLEDGER_FILTERS_TAKE_SEVERAL_PICKS_AT_ONCE),
    } },
    { title = GetString(SI_FURYSINVENTORYLEDGER_N4_GET_IT_OUT_OF_THE), lines = {
        GetString(SI_FURYSINVENTORYLEDGER_EXPORT_COPY_OPENS_THE_WHOLE_LIST),
        GetString(SI_FURYSINVENTORYLEDGER_FOR_THE_FULL_FILE_USE_PREPARE),
    } },
    { title = GetString(SI_FURYSINVENTORYLEDGER_N5_SETTINGS), lines = {
        GetString(SI_FURYSINVENTORYLEDGER_THE_GEAR_AT_THE_TOP_RIGHT),
        GetString(SI_FURYSINVENTORYLEDGER_SH_START_EXTRAS),
        GetString(SI_FURYSINVENTORYLEDGER_TYPE_FLEDGER_HELP_ANY_TIME_FOR),
    } },
}

-- This page is now "How the ledger works" (last step of Start here, /ledger guide).
function FIL.ShowStart()
    FIL.Theme.StartPage(FurysInventoryLedger_StartHere,
        zo_strformat(GetString(SI_FURYSINVENTORYLEDGER_ADDON_VERSION_EVERY_ITEM_YOU_OWN), FIL.title, FIL.version), START)
    FurysInventoryLedger_StartHereTitle:SetText(GetString(SI_FURYSINVENTORYLEDGER_HOW_THE_LEDGER_WORKS))
end

-- Start here: a short guide with the real settings in it, in LibFury's guide window. It opens with the
-- summary the first time on a new install; the Start here button on the summary, the settings page and
-- /fledger start bring it back.
local walk
local G   -- LibFury's guide parts; the theme is made after this file ran

-- Lines that carry their own numbers.
local function Steps(...)
    local lines = { ... }
    for i, line in ipairs(lines) do lines[i] = GetString(line) end
    return G.Text(table.concat(lines, "\n"), "TEXT")
end

local function Leave(name, hint, tooltip, Open)
    return { type = "button", name = name, width = "half", hint = hint, tooltip = tooltip and GetString(tooltip),
        func = function()
            walk:Hide()
            Open()
        end }
end

local function StepWelcome()
    return G.Welcome(SI_FURYSINVENTORYLEDGER_WELCOME_TO_FURY_S_INVENTORY_LEDGER, SI_FURYSINVENTORYLEDGER_SH1_IDEA,
        { SI_FURYSINVENTORYLEDGER_SH1_2_1, SI_FURYSINVENTORYLEDGER_SH1_2_2, SI_FURYSINVENTORYLEDGER_SH1_2_3,
          SI_FURYSINVENTORYLEDGER_SH1_2_4 },
        { G.Know(SI_FURYSINVENTORYLEDGER_SH1_3) })
end

local function StepOpen()
    return { title = SI_FURYSINVENTORYLEDGER_SH2_TITLE, idea = SI_FURYSINVENTORYLEDGER_SH2_IDEA, controls = {
        { type = "button", name = SI_FURYSINVENTORYLEDGER_OPEN_THE_SUMMARY, hint = SI_FURYSINVENTORYLEDGER_SH2_1,
          tooltip = GetString(SI_FURYSINVENTORYLEDGER_OPENS_THE_SUMMARY_OF_EVERYTHING_YOU),
          func = function() FIL.OpenSummary() end },
        Steps(SI_FURYSINVENTORYLEDGER_SH_FILL_1, SI_FURYSINVENTORYLEDGER_SH_FILL_2, SI_FURYSINVENTORYLEDGER_SH_FILL_3),
        G.Know(SI_FURYSINVENTORYLEDGER_SH_FILL_DONE),
    } }
end

local function StepFind()
    return { title = SI_FURYSINVENTORYLEDGER_FIND_ANYTHING_YOU_OWN, idea = SI_FURYSINVENTORYLEDGER_SH_FIND_INTRO, controls = {
        Steps(SI_FURYSINVENTORYLEDGER_SH_FIND_1, SI_FURYSINVENTORYLEDGER_SH_FIND_2, SI_FURYSINVENTORYLEDGER_SH_FIND_3),
        { type = "checkbox", name = GetString(SI_FURYSINVENTORYLEDGER_SHOW_WHAT_I_OWN_ON_ITEM), suggested = true,
          tooltip = GetString(SI_FURYSINVENTORYLEDGER_ADDS_ONE_LINE_TO_ITEM_TOOLTIPS_2), hint = SI_FURYSINVENTORYLEDGER_SH3_2,
          getFunc = function() return I.SV.settings.tooltip end,
          setFunc = function(value) I.SV.settings.tooltip = value; FIL.HookTooltips() end },
        { type = "checkbox", name = GetString(SI_FURYSINVENTORYLEDGER_ONE_LINE_PER_PLACE),
          tooltip = GetString(SI_FURYSINVENTORYLEDGER_INSTEAD_OF_ONE_LINE_THE_TOOLTIP_2), hint = SI_FURYSINVENTORYLEDGER_SH3_3,
          disabled = function() return not I.SV.settings.tooltip end,
          getFunc = function() return I.SV.settings.tooltipLines end,
          setFunc = function(value) I.SV.settings.tooltipLines = value end },
        G.Know(SI_FURYSINVENTORYLEDGER_SH_TIP_TRY),
    } }
end

local function Dock(key, name, hint, tip)
    return { type = "checkbox", name = GetString(name), tooltip = GetString(tip), hint = hint,
        getFunc = function() return (I.SV.settings.browserDock or {})[key] end,
        setFunc = function(value) FIL.SetBrowserDock(key, value) end }
end

local function StepWindow()
    return { title = SI_FURYSINVENTORYLEDGER_THE_INVENTORY_WINDOW, idea = SI_FURYSINVENTORYLEDGER_SH4_IDEA, controls = {
        Dock("bag", SI_FURYSINVENTORYLEDGER_SHOW_BESIDE_THE_BAG, SI_FURYSINVENTORYLEDGER_SH4_1,
            SI_FURYSINVENTORYLEDGER_THE_WINDOW_OPENS_ON_THE_LEFT_5),
        Dock("bank", SI_FURYSINVENTORYLEDGER_SHOW_BESIDE_THE_BANK, SI_FURYSINVENTORYLEDGER_SH4_2,
            SI_FURYSINVENTORYLEDGER_THE_WINDOW_OPENS_ON_THE_LEFT_6),
        Dock("guildBank", SI_FURYSINVENTORYLEDGER_SHOW_BESIDE_THE_GUILD_BANK, SI_FURYSINVENTORYLEDGER_SH4_4,
            SI_FURYSINVENTORYLEDGER_THE_WINDOW_OPENS_ON_THE_LEFT_3),
        Dock("houseBank", SI_FURYSINVENTORYLEDGER_SHOW_BESIDE_HOUSE_STORAGE, SI_FURYSINVENTORYLEDGER_SH4_5,
            SI_FURYSINVENTORYLEDGER_THE_WINDOW_OPENS_ON_THE_LEFT_4),
        { type = "checkbox", name = GetString(SI_FURYSINVENTORYLEDGER_READ_GUILD_BANKS),
          tooltip = GetString(SI_FURYSINVENTORYLEDGER_ADDS_GUILD_BANKS_TO_THE_WINDOW), hint = SI_FURYSINVENTORYLEDGER_SH4_6,
          getFunc = function() return I.SV.settings.guildBanks end,
          setFunc = function(value) FIL.SetGuildBanks(value) end },
        { type = "button", name = SI_LIBFURY_W_OPEN_THE_WINDOW, hint = SI_FURYSINVENTORYLEDGER_SH4_3,
          tooltip = GetString(SI_FURYSINVENTORYLEDGER_OPENS_THE_INVENTORY_WINDOW_ON_ITS),
          func = function() FIL.ToggleBrowser() end },
        Steps(SI_FURYSINVENTORYLEDGER_SH_WINDOW_1, SI_FURYSINVENTORYLEDGER_SH_WINDOW_2, SI_FURYSINVENTORYLEDGER_SH_WINDOW_3),
    } }
end

-- No price addon is named here; with none turned on the step says so and the two controls are gray.
local function StepExtras()
    local names, keys = FIL.Price.Choices()
    local controls = {
        { type = "checkbox", name = GetString(SI_FURYSINVENTORYLEDGER_SHOW_MARKET_VALUE),
          tooltip = GetString(SI_FURYSINVENTORYLEDGER_A_MARKET_VALUE_TILE_AND_COLUMN), hint = SI_FURYSINVENTORYLEDGER_SH5_1,
          disabled = function() return #keys == 0 end,
          getFunc = function() return I.SV.settings.market == true end,
          setFunc = function(value)
              I.SV.settings.market = value or nil
              if not value then FIL.Price.Stop() end
              FIL.MarketChanged()
          end },
        { type = "dropdown", name = GetString(SI_FURYSINVENTORYLEDGER_PRICES_FROM),
          tooltip = GetString(SI_FURYSINVENTORYLEDGER_WHICH_PRICE_ADDON_THE_PRICES_COME), hint = SI_FURYSINVENTORYLEDGER_SH5_2,
          choices = names, choicesValues = keys,
          disabled = function() return #keys == 0 or not I.SV.settings.market end,
          getFunc = function() return FIL.Price.Source() or keys[1] end,
          setFunc = function(value)
              I.SV.settings.marketSource = value
              FIL.MarketChanged()
          end },
        { type = "button", name = SI_FURYSINVENTORYLEDGER_OPEN_THE_COPY_WINDOW, hint = SI_FURYSINVENTORYLEDGER_SH5_3,
          tooltip = GetString(SI_FURYSINVENTORYLEDGER_SH_COPY_BUTTON_TIP),
          func = function() FIL.OpenWindow() end },
        { type = "dropdown", name = GetString(SI_FURYSINVENTORYLEDGER_SEPARATOR),
          tooltip = GetString(SI_FURYSINVENTORYLEDGER_HOW_COLUMNS_ARE_SEPARATED_IN_THE_2), hint = SI_FURYSINVENTORYLEDGER_SH5_4,
          choices = { GetString(SI_FURYSINVENTORYLEDGER_TAB), GetString(SI_FURYSINVENTORYLEDGER_COMMA) },
          choicesValues = { "tab", "comma" },
          getFunc = function() return I.SV.settings.sep end,
          setFunc = function(value) I.SV.settings.sep = value end },
    }
    if #keys == 0 then table.insert(controls, 1, G.Text(SI_FURYSINVENTORYLEDGER_SH5_NONE)) end
    return { title = SI_FURYSINVENTORYLEDGER_SH5_TITLE, idea = SI_FURYSINVENTORYLEDGER_SH5_IDEA, controls = controls }
end

local function StepDone(steps)
    return { title = SI_LIBFURY_W_YOURE_SET, idea = SI_LIBFURY_SH_GOOD_WORK, controls = {
        G.Recap(steps),
        G.Remember(SI_FURYSINVENTORYLEDGER_SH6_2_1, SI_FURYSINVENTORYLEDGER_SH6_2_2, SI_LIBFURY_SH_WANT_A_KEY),
        Leave(SI_FURYSINVENTORYLEDGER_OPEN_THE_SUMMARY, SI_FURYSINVENTORYLEDGER_SH6_3, nil, function() FIL.OpenSummary() end),
        Leave(SI_LIBFURY_W_OPEN_SETTINGS, SI_FURYSINVENTORYLEDGER_SH6_4, nil, function() FIL.OpenSettings() end),
        Leave(SI_FURYSINVENTORYLEDGER_HOW_THE_LEDGER_WORKS, SI_FURYSINVENTORYLEDGER_SH6_5,
            SI_FURYSINVENTORYLEDGER_ONE_PAGE_ON_HOW_THE_LEDGER,
            function() FIL.ShowStart() end),
    } }
end

function FIL.ShowWalkthrough()
    I.SV.walkthroughPending = nil
    if not walk then
        G = FIL.Theme.Guide
        local steps = { StepWelcome(), StepOpen(), StepFind(), StepWindow(), StepExtras() }
        steps[#steps + 1] = StepDone(steps)
        walk = FIL.Theme.SettingsWindow(nil, {
            title = GetString(SI_FURYSINVENTORYLEDGER_FURY_S_INVENTORY_LEDGER_START_HERE), version = FIL.version,
            dots = true, video = "https://youtube.com/live/t_zxZSmJ8zw", steps = steps,
        })
    end
    walk:Show(1)
end

-- The first time the summary opens on a new install.
function FIL.WalkthroughIfPending()
    if I.SV.walkthroughPending then zo_callLater(FIL.ShowWalkthrough, 200) end
end

local function Slash(args)
    local cmd, rest = (args or ""):match("^%s*(%S*)%s*(.-)%s*$")
    cmd = (cmd or ""):lower()
    if cmd == "" or cmd == "show" or cmd == "summary" then
        FIL.OpenSummary()
    elseif cmd == "copy" then
        FIL.OpenWindow()
    elseif cmd == "window" or cmd == "inv" then
        FIL.ToggleBrowser()
    elseif cmd == "export" or cmd == "excel" then
        FIL.PrepareExport()
    elseif cmd == "find" then
        FIL.FindToChat(rest)
    elseif cmd == "scan" then
        ScanEverythingReadable()
        I.pending.house = nil   -- read here and now, on the next line
        local ok, house, count = ScanPlacedFurniture()
        Msg(GetString(SI_FURYSINVENTORYLEDGER_RESCANNED_THIS_CHARACTER_BANK_CRAFT_BAG))
        if ok then Msg(GetString(SI_FURYSINVENTORYLEDGER_COUNTED_PLACED_FURNITURE_IN), count, house) end
    elseif cmd == "start" then
        FIL.ShowWalkthrough()
    elseif cmd == "guide" then
        FIL.ShowStart()
    elseif cmd == "settings" then
        FIL.OpenSettings()
    elseif cmd == "tools" then
        RequestOpenUnsafeURL(FIL.toolsUrl)
    elseif cmd == "chars" then
        ListCharacters()
    elseif cmd == "forget" then
        Forget(rest)
    elseif cmd == "sep" then
        if rest == "comma" or rest == "tab" then
            I.SV.settings.sep = rest
            Msg(GetString(SI_FURYSINVENTORYLEDGER_IN_GAME_COPY_WILL_USE_SEPARATORS), rest)
        else
            Msg(GetString(SI_FURYSINVENTORYLEDGER_USAGE_FLEDGER_SEP_TAB_OR_FLEDGER))
        end
    elseif FIL.Theme.SlashWord(cmd) then
        -- The same words after every Fury command (LibFury): move, options
    else
        Help(zo_strformat(GetString(SI_LIBFURY_W_N_VN_COMMANDS), FIL.title, FIL.version))
        Help(GetString(SI_FURYSINVENTORYLEDGER_FLEDGER_OPEN_THE_SUMMARY))
        Help(GetString(SI_FURYSINVENTORYLEDGER_FLEDGER_START_THE_START_HERE_GUIDE))
        Help(GetString(SI_FURYSINVENTORYLEDGER_FLEDGER_GUIDE_HOW_THE_LEDGER_WORKS))
        Help(GetString(SI_FURYSINVENTORYLEDGER_FLEDGER_FIND_WORDS_WHERE_AN_ITEM))
        Help(GetString(SI_FURYSINVENTORYLEDGER_FLEDGER_WINDOW_THE_INVENTORY_WINDOW_EVERY))
        Help(GetString(SI_FURYSINVENTORYLEDGER_FLEDGER_COPY_OPEN_THE_COPY_WINDOW))
        Help(GetString(SI_FURYSINVENTORYLEDGER_FLEDGER_EXPORT_PREPARE_THE_FULL_EXCEL))
        Help(GetString(SI_FURYSINVENTORYLEDGER_FLEDGER_SCAN_RESCAN_EVERYTHING_READABLE_RIGHT))
        Help(GetString(SI_FURYSINVENTORYLEDGER_FLEDGER_CHARS_LIST_SCANNED_CHARACTERS_AND))
        Help(GetString(SI_FURYSINVENTORYLEDGER_FLEDGER_FORGET_NAME_DROP_A_DELETED))
        Help(GetString(SI_FURYSINVENTORYLEDGER_FLEDGER_SEP_TAB_FLEDGER_SEP_COMMA))
        Help(GetString(SI_FURYSINVENTORYLEDGER_FLEDGER_SETTINGS_OPEN_THE_SETTINGS_OR))
        Help(GetString(SI_FURYSINVENTORYLEDGER_FLEDGER_TOOLS_GET_THE_WINDOWS_TOOLS))
        FIL.Theme.SlashHelp("/fledger", "move", "help")
    end
end

I.Slash = Slash
