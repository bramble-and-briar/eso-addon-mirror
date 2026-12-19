-- Settings panel. One option list, rendered with LibHarvensAddonSettings
-- (gamepad / console, preferred there) or LibAddonMenu-2.0 (PC). On console there
-- are no slash commands, so the panel also has an "Open Scoreboard Remastered" button.
local SBR = ScoreboardRemastered
local Settings = {}
SBR.Settings = Settings

local function Options()
    local sv = SBR.sv
    local function refresh() SBR.Window:Refresh() end
    local openKeyChoices, openKeyValues = {}, {}
    for _, id in ipairs({ "right_stick", "left_stick", "quaternary" }) do
        openKeyChoices[#openKeyChoices + 1] = SBR.Gamepad.OPEN_KEYS[id].label
        openKeyValues[#openKeyValues + 1] = id
    end
    return {
        { type = "button", name = "Open Scoreboard Remastered", func = function() SBR.Window:Show(true) end },
        { type = "button", name = "Open battleground records", func = function() SBR.MatchBrowser:Open() end },
        { type = "button", name = "Upload latest BG",
          tooltip = "Sends your most recent finished battleground to the ranked website. ESO asks before opening your browser.",
          func = function() SBR.Website:Upload(SBR.Website:LatestMatch()) end },
        { type = "text", text = function() return SBR.Website:LatestText() end },
        { type = "header", name = "Inventory" },
        { type = "checkbox", name = "Battleground records in the inventory",
          tooltip = "A button on the PC inventory window, and an entry on the gamepad inventory's button bar. Takes effect after /reloadui.",
          get = function() return sv.inventoryButton end, set = function(v) sv.inventoryButton = v end },
        { type = "dropdown", name = "Gamepad inventory button",
          choices = openKeyChoices, values = openKeyValues,
          get = function() return sv.inventoryKey end, set = function(v) sv.inventoryKey = v end },
        { type = "header", name = "Display" },
        { type = "checkbox", name = "Open with the native scoreboard (mouse)", pcOnly = true,
          tooltip = "In keyboard mode the panel opens and closes with the battleground scoreboard.",
          get = function() return sv.autoShowWithScoreboard end, set = function(v) sv.autoShowWithScoreboard = v end },
        { type = "dropdown", name = "Gamepad: button to open from the scoreboard",
          tooltip = "Shown on the native battleground scoreboard's button bar in gamepad mode.",
          choices = openKeyChoices, values = openKeyValues,
          get = function() return sv.gamepadOpenKey end,
          set = function(v) sv.gamepadOpenKey = v; SBR.Gamepad:RemoveOpenKeybind() end },
        { type = "checkbox", name = "Replace the native scoreboards",
          tooltip = "The scoreboard key opens Scoreboard Remastered instead of ESO's, and it also opens when the match ends, where Y / Triangle leaves the battleground.",
          get = function() return SBR.Replace:IsEnabled() end, set = function(v) SBR.Replace:SetEnabled(v) end },
        { type = "dropdown", name = "Gamepad: scoreboard layout",
          tooltip = "Table: the same table as on PC, with the selected player's details beside it. List: ESO's gamepad list screen with tabs.",
          choices = { "Table (like PC)", "List" }, values = { "table", "list" },
          get = function() return sv.consoleLayout end,
          set = function(v) sv.consoleLayout = v end },
        { type = "dropdown", name = "Attach position", pcOnly = true,
          tooltip = "Over: centred above the native scoreboard on a dimmed backdrop (the panel is wider than the space beside the board). Right / Left / Below: next to the native board, kept on screen.",
          choices = { "Over the scoreboard", "Right", "Left", "Below", "Free" }, values = { "over", "right", "left", "below", "free" },
          get = function() return sv.attach end,
          set = function(v) sv.attach = v; SBR.Window:ResetPosition() end },
        { type = "button", name = "Reset position", pcOnly = true, func = function() SBR.Window:ResetPosition() end },
        { type = "slider", name = "Scale (mouse UI)", pcOnly = true, min = 60, max = 150, step = 5,
          get = function() return math.floor((sv.scale or 1) * 100) end,
          set = function(v)
              sv.scale = v / 100
              if SBR.Window.control and SBR.Window.mode == "keyboard" then SBR.Window.control:SetScale(sv.scale) end
          end },
        { type = "checkbox", name = "Cute animations",
          tooltip = "Windows spring open, lists fade in, numbers count up, and hearts fall when you win. Turn off for a still screen.",
          get = function() return sv.cuteAnimations ~= false end, set = function(v) sv.cuteAnimations = v end },
        { type = "checkbox", name = "Group rows by team",
          get = function() return sv.groupByTeam end, set = function(v) sv.groupByTeam = v; refresh() end },
        { type = "checkbox", name = "Hide columns that are all zero",
          get = function() return sv.hideEmptyColumns end, set = function(v) sv.hideEmptyColumns = v; refresh() end },
        { type = "checkbox", name = "Show fight columns",
          get = function() return sv.showFightColumns end, set = function(v) sv.showFightColumns = v; refresh() end },
        { type = "checkbox", name = "Show 'you vs them' columns (mouse UI)", pcOnly = true,
          tooltip = "In gamepad mode these are in the details pane.",
          get = function() return sv.showVsColumns end, set = function(v) sv.showVsColumns = v; refresh() end },
        { type = "header", name = "Ranked website" },
        { type = "edit", name = "Website key",
          tooltip = "The key the website shows after you log in. It signs your results and is saved on this computer as plain text. Shared with the Ranked API add-on if you have it.",
          get = function() return SBR.Website:GetCode() or "" end,
          set = function(v) if not SBR.Website:SetCode(v) then SBR.Print("The website key has 16 letters and digits.") end end },
        { type = "checkbox", name = "Offer to upload after each match",
          tooltip = "When you leave a finished battleground, opens your browser to send the result to the ladder. ESO asks first.",
          get = function() return sv.autoUpload end, set = function(v) sv.autoUpload = v end },
        { type = "checkbox", name = "Send the full scoreboard",
          tooltip = "Sends every stat: kills, damage, medals and fight data. It takes a few links, so you press Upload once for each. Off sends only names, teams and scores in one link.",
          get = function() return sv.uploadFull end, set = function(v) sv.uploadFull = v end },
        { type = "button", name = "Open the battleground ladder", func = function() SBR.Website:OpenLadder() end },
        { type = "header", name = "LibFights" },
        { type = "checkbox", name = "Use LibFights",
          tooltip = "Starts LibFights logging for each battleground (unless it's already running) and stops it again afterwards.",
          get = function() return sv.useLibFights end, set = function(v) sv.useLibFights = v end },
        { type = "checkbox", name = "Also save fights in LibFights' SavedVariables",
          get = function() return sv.lfSaveFights end, set = function(v) sv.lfSaveFights = v end },
        { type = "header", name = "Logging" },
        { type = "checkbox", name = "Fight stats for every player (combat ledger)",
          tooltip = "Reads every combat event the client sends during a battleground: full stats for your group, and what enemies did to and took from your team.",
          get = function() return sv.trackCombat end, set = function(v) sv.trackCombat = v end },
        { type = "checkbox", name = "Print match summary to chat",
          get = function() return sv.chatSummary end, set = function(v) sv.chatSummary = v end },
        { type = "slider", name = "Matches kept in history", min = 5, max = SBR.IsConsole() and 25 or 200, step = 5,
          get = function() return sv.maxHistory end, set = function(v) sv.maxHistory = v end },
        { type = "slider", name = "Match database records", min = 50, max = SBR.IsConsole() and 300 or 1000, step = 50,
          tooltip = "Compact summaries for the match database and lifetime stats. Kept far longer than full scoreboards.",
          get = function() return sv.maxRecords end, set = function(v) sv.maxRecords = v end },
        { type = "button", name = "Clear history", dangerous = true, func = function() SBR.MatchLog:ClearHistory() end },
        { type = "button", name = "Clear match database", dangerous = true,
          func = function() ZO_ClearNumericallyIndexedTable(SBR.MatchDB:GetRecords()) end },
        { type = "checkbox", name = "Battle report after each match",
          tooltip = "Open the battle report (overview, timeline, your haul) when you leave a finished battleground.",
          get = function() return sv.autoReport ~= false end, set = function(v) sv.autoReport = v end },
        { type = "checkbox", name = "Records button on screen", pcOnly = true,
          tooltip = "A small draggable button on the HUD that opens Battleground records.",
          get = function() return sv.showLauncher ~= false end, set = function(v) sv.showLauncher = v; SBR.Launcher:Refresh() end },
        { type = "checkbox", name = "Show load timing",
          tooltip = "Print how long loading took after every login and /reloadui (it prints by itself when loading is slow). Helps find what goes over the CPU budget.",
          get = function() return sv.showLoadTiming end, set = function(v) sv.showLoadTiming = v end },
        { type = "checkbox", name = "Debug output",
          get = function() return sv.debug end, set = function(v) sv.debug = v end },
    }
end

local function IndexOf(list, value)
    for i, v in ipairs(list) do if v == value then return i end end
    return 1
end

local function CreateHarvens(LHAS)
    local panel = LHAS:AddAddon("Scoreboard Remastered", { allowDefaults = false, allowRefresh = true })
    if not panel then return false end
    for _, o in ipairs(Options()) do
        if not (o.pcOnly and SBR.IsConsole()) then
            local s
            if o.type == "header" then
                s = { type = LHAS.ST_SECTION, label = o.name }
            elseif o.type == "text" then
                s = { type = LHAS.ST_LABEL, label = o.text }
            elseif o.type == "checkbox" then
                s = { type = LHAS.ST_CHECKBOX, label = o.name, tooltip = o.tooltip,
                      getFunction = o.get, setFunction = o.set }
            elseif o.type == "slider" then
                s = { type = LHAS.ST_SLIDER, label = o.name, tooltip = o.tooltip, min = o.min, max = o.max, step = o.step,
                      format = "%d", getFunction = o.get, setFunction = o.set }
            elseif o.type == "dropdown" then
                local items = {}
                for i, label in ipairs(o.choices) do items[i] = { name = label, data = o.values[i] } end
                s = { type = LHAS.ST_DROPDOWN, label = o.name, tooltip = o.tooltip, items = items,
                      getFunction = function() return o.choices[IndexOf(o.values, o.get())] end,
                      setFunction = function(_, _, item) o.set(item.data) end }
            elseif o.type == "edit" then
                s = { type = LHAS.ST_EDIT, label = o.name, tooltip = o.tooltip, maxChars = 16,
                      textType = TEXT_TYPE_ALL, getFunction = o.get, setFunction = o.set }
            elseif o.type == "button" then
                s = { type = LHAS.ST_BUTTON, label = o.name, tooltip = o.tooltip, buttonText = o.name, clickHandler = o.func }
            end
            if s and s.type ~= nil then SBR.SafeCall(panel.AddSetting, panel, s) end
        end
    end
    return true
end

local function CreateLAM(LAM)
    LAM:RegisterAddonPanel("ScoreboardRemasteredOptions", {
        type = "panel",
        name = "Scoreboard Remastered",
        displayName = SBR.displayName,
        version = SBR.version,
        registerForRefresh = true,
    })
    local controls = {}
    for _, o in ipairs(Options()) do
        local c
        if o.type == "header" then
            c = { type = "header", name = o.name }
        elseif o.type == "text" then
            c = { type = "description", text = o.text }
        elseif o.type == "checkbox" or o.type == "slider" then
            c = { type = o.type, name = o.name, tooltip = o.tooltip, min = o.min, max = o.max, step = o.step,
                  getFunc = o.get, setFunc = o.set }
        elseif o.type == "dropdown" then
            c = { type = "dropdown", name = o.name, tooltip = o.tooltip, choices = o.choices, choicesValues = o.values,
                  getFunc = o.get, setFunc = o.set }
        elseif o.type == "edit" then
            c = { type = "editbox", name = o.name, tooltip = o.tooltip, maxChars = 16, getFunc = o.get, setFunc = o.set }
        elseif o.type == "button" then
            c = { type = "button", name = o.name, tooltip = o.tooltip, func = o.func, isDangerous = o.dangerous,
                  warning = o.dangerous and "Deletes all saved matches." or nil }
        end
        controls[#controls + 1] = c
    end
    LAM:RegisterOptionControls("ScoreboardRemasteredOptions", controls)
    return true
end

function Settings:Create()
    local LHAS = _G.LibHarvensAddonSettings
    local LAM = _G.LibAddonMenu2 or (LibStub and LibStub("LibAddonMenu-2.0", true))
    -- gamepad settings: LibHarvensAddonSettings. The keyboard settings menu always gets
    -- LibAddonMenu's panel too, even when you log in with gamepad mode on.
    if LHAS and (SBR.IsGamepad() or not LAM) then SBR.SafeCall(CreateHarvens, LHAS) end
    if LAM then SBR.SafeCall(CreateLAM, LAM) end
end
ScoreboardRemastered.Mark("UI/Settings.lua")
