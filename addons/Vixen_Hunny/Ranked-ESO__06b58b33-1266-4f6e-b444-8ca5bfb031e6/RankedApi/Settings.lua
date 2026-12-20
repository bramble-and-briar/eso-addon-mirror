-- RankedApi - Settings panel (Settings > Add-ons > Ranked API).
-- Uses LibHarvensAddonSettings (works on PC keyboard, gamepad and console), and
-- LibAddonMenu-2.0 for the keyboard settings menu.
-- Optional: if the library isn't installed, slash commands still work.

RankedApi = RankedApi or {}
local R = RankedApi

-- Keyboard: Settings > Addons > Ranked API, when LibAddonMenu is installed.
local function CreateLAM(LAM)
    local B = R.Battlegrounds
    LAM:RegisterAddonPanel("RankedApiOptions", { type = "panel", name = "Ranked API", version = R.version, registerForRefresh = true })
    LAM:RegisterOptionControls("RankedApiOptions", {
        { type = "button", name = "Upload latest BG",
          tooltip = "Sends your most recent finished battleground to the website. ESO asks before opening your browser.",
          func = function() B:Upload(B:LatestMatch()) end, disabled = function() return B:LatestMatch() == nil end },
        { type = "description", text = function() return B:LatestText() end },
        { type = "button", name = "Upload latest Cyro",
          tooltip = "Sends your most recent finished Cyrodiil session to the website. ESO asks before opening your browser.",
          func = function() R.Cyrodiil:Upload(R.Cyrodiil:Latest()) end, disabled = function() return R.Cyrodiil:Latest() == nil end },
        { type = "description", text = function() return R.Cyrodiil:StatusText() end },
        { type = "header", name = "Account" },
        { type = "editbox", name = "Website code", maxChars = 16,
          tooltip = "The code from the website. Signs your duels and battlegrounds. Saved as plain text on this computer while \"Remember code\" is on.",
          getFunc = function() return R.GetCode() or "" end,
          setFunc = function(text)
              if text == "" then R.ClearCode()
              elseif not R.SetCode(text) then d("|cff5555[Ranked API] The code has 5 digits, or 16 letters and digits.|r") end
          end },
        { type = "checkbox", name = "Remember code", getFunc = R.GetRememberCode, setFunc = R.SetRememberCode },
        { type = "header", name = "Duels" },
        { type = "checkbox", name = "Ask to upload after each duel", tooltip = R.DUEL_AUTO_TIP,
          getFunc = function() return R.sv.duelAuto end, setFunc = function(v) R.sv.duelAuto = v end },
        { type = "header", name = "Battlegrounds" },
        { type = "checkbox", name = "Ask to upload after each battleground", tooltip = R.BG_AUTO_TIP,
          getFunc = function() return R.sv.bgAuto end, setFunc = function(v) R.sv.bgAuto = v end },
        { type = "checkbox", name = "Send the full scoreboard", tooltip = R.BG_FULL_TIP,
          getFunc = function() return R.sv.bgFull end, setFunc = function(v) R.sv.bgFull = v end },
        { type = "header", name = "Cyrodiil" },
        { type = "button", name = "Open Cyrodiil screen", tooltip = "Also /cyroui.", func = function() R.Cyrodiil.UI:Open() end },
        { type = "checkbox", name = "Record Cyrodiil sessions", tooltip = R.CYRO_RECORD_TIP,
          getFunc = function() return R.sv.cyroRecord end, setFunc = function(v) R.Cyrodiil:SetRecording(v) end },
        { type = "checkbox", name = "Ask to upload after leaving Cyrodiil", tooltip = R.CYRO_AUTO_TIP,
          getFunc = function() return R.sv.cyroAuto end, setFunc = function(v) R.sv.cyroAuto = v end },
        { type = "header", name = "Website" },
        { type = "button", name = "Duel ladder", func = function() R.OpenLadderWebsite() end },
        { type = "button", name = "Battleground ladder", func = function() B:OpenLadder() end },
        { type = "button", name = "Cyrodiil ladder", func = function() R.Cyrodiil:OpenLadder() end },
    })
end

R.DUEL_AUTO_TIP = "Asks whether to upload the result to the ladder when a duel ends. Off only saves it."
R.BG_AUTO_TIP = "Asks whether to upload each finished battleground to the ladder when you leave it. Off only saves it."
R.CYRO_RECORD_TIP = "Counts your kills, deaths, assists and Alliance Points in Cyrodiil, and your combat stats through LibFights if you have it. Turning it off still finishes the current visit."
R.CYRO_AUTO_TIP = "Asks whether to upload the session to the ladder when you leave Cyrodiil. Off only saves it. Long sessions take several links, one at a time."
R.BG_FULL_TIP = "Sends every stat: kills, damage, medals and fight data. Bigger matches take up to three links, so you upload once for each. Off sends only names, teams and scores in one link."

local function Refresh()
    local LHAS = LibHarvensAddonSettings
    if LHAS and LHAS.RefreshAddonSettings then LHAS:RefreshAddonSettings() end
end

function R.InitializeSettings()
    local LAM = LibAddonMenu2
    if LAM then CreateLAM(LAM) end
    local LHAS = LibHarvensAddonSettings
    if not LHAS then return end

    local settings = LHAS:AddAddon("Ranked API", { allowDefaults = false })
    if not settings then return end

    -- Keep the panel's status labels live when the queue or records change.
    local previousOnChanged = R.OnRecordsChanged
    R.OnRecordsChanged = function()
        if previousOnChanged then previousOnChanged() end
        Refresh()
    end

    local queueItems = {}
    for _, m in ipairs(R.QUEUE_MODES) do
        queueItems[#queueItems + 1] = { name = m.name, data = m.id }
    end

    settings:AddSettings({
        ---------------------------------------------------------------- Account
        {
            type = LHAS.ST_SECTION,
            label = "Account",
        },
        {
            type = LHAS.ST_EDIT,
            label = "Website code",
            tooltip = "The key from the website. Used to sign match results.",
            textType = TEXT_TYPE_ALL,
            maxChars = 16,
            getFunction = function() return R.GetCode() or "" end,
            setFunction = function(text)
                text = text or ""
                if text == "" then
                    R.ClearCode()
                elseif not R.SetCode(text) then
                    d("|cff5555[Ranked API] The code has 5 digits, or 16 letters and digits.|r")
                end
                Refresh()
            end,
        },
        {
            type = LHAS.ST_CHECKBOX,
            label = "Remember code",
            tooltip = "Save the code in SavedVariables so it survives /reloadui and relogging. " ..
                "SavedVariables are plain text on this machine.",
            getFunction = function() return R.GetRememberCode() end,
            setFunction = function(value) R.SetRememberCode(value) end,
        },
        {
            type = LHAS.ST_BUTTON,
            label = "Forget code",
            buttonText = "Forget",
            tooltip = "Clear the code from memory and SavedVariables.",
            disable = function() return not R.HasCode() end,
            clickHandler = function()
                R.ClearCode()
                d("[Ranked API] Code cleared.")
                Refresh()
            end,
        },

        ---------------------------------------------------------------- Duels
        {
            type = LHAS.ST_SECTION,
            label = "Duels",
        },
        {
            type = LHAS.ST_CHECKBOX,
            label = "Ask to upload after each duel",
            tooltip = R.DUEL_AUTO_TIP,
            getFunction = function() return R.sv.duelAuto end,
            setFunction = function(value) R.sv.duelAuto = value end,
        },

        ---------------------------------------------------------------- Battlegrounds
        {
            type = LHAS.ST_SECTION,
            label = "Battlegrounds",
        },
        {
            type = LHAS.ST_LABEL,
            label = function() return R.Battlegrounds:LatestText() end,
        },
        {
            type = LHAS.ST_BUTTON,
            label = "Upload latest BG",
            buttonText = "Upload",
            tooltip = "Sends your most recent finished battleground to the website.",
            disable = function() return R.Battlegrounds:LatestMatch() == nil end,
            clickHandler = function()
                R.Battlegrounds:Upload(R.Battlegrounds:LatestMatch())
                Refresh()
            end,
        },
        {
            type = LHAS.ST_CHECKBOX,
            label = "Ask to upload after each battleground",
            tooltip = R.BG_AUTO_TIP,
            getFunction = function() return R.sv.bgAuto end,
            setFunction = function(value) R.sv.bgAuto = value end,
        },
        {
            type = LHAS.ST_CHECKBOX,
            label = "Send the full scoreboard",
            tooltip = R.BG_FULL_TIP,
            getFunction = function() return R.sv.bgFull end,
            setFunction = function(value) R.sv.bgFull = value end,
        },
        {
            type = LHAS.ST_BUTTON,
            label = "Battleground ladder (website)",
            buttonText = "Open",
            clickHandler = function() R.Battlegrounds:OpenLadder() end,
        },

        ---------------------------------------------------------------- Cyrodiil
        {
            type = LHAS.ST_SECTION,
            label = "Cyrodiil",
        },
        {
            type = LHAS.ST_LABEL,
            label = function() return R.Cyrodiil:StatusText() end,
        },
        {
            type = LHAS.ST_BUTTON,
            label = "Cyrodiil screen",
            buttonText = "Open",
            tooltip = "All your sessions, uploads and the website code. Also /cyroui.",
            clickHandler = function() R.Cyrodiil.UI:Open() end,
        },
        {
            type = LHAS.ST_BUTTON,
            label = "Upload latest Cyro",
            buttonText = "Upload",
            tooltip = "Sends your most recent finished Cyrodiil session to the website.",
            disable = function() return R.Cyrodiil:Latest() == nil end,
            clickHandler = function()
                R.Cyrodiil:Upload(R.Cyrodiil:Latest())
                Refresh()
            end,
        },
        {
            type = LHAS.ST_CHECKBOX,
            label = "Record Cyrodiil sessions",
            tooltip = R.CYRO_RECORD_TIP,
            getFunction = function() return R.sv.cyroRecord end,
            setFunction = function(value) R.Cyrodiil:SetRecording(value) end,
        },
        {
            type = LHAS.ST_CHECKBOX,
            label = "Ask to upload after leaving Cyrodiil",
            tooltip = R.CYRO_AUTO_TIP,
            getFunction = function() return R.sv.cyroAuto end,
            setFunction = function(value) R.sv.cyroAuto = value end,
        },
        {
            type = LHAS.ST_BUTTON,
            label = "Cyrodiil ladder (website)",
            buttonText = "Open",
            clickHandler = function() R.Cyrodiil:OpenLadder() end,
        },

        ---------------------------------------------------------------- Queue
        {
            type = LHAS.ST_SECTION,
            label = "Queue",
        },
        {
            type = LHAS.ST_LABEL,
            label = function()
                local q = R.GetQueue and R.GetQueue()
                if not q then return "Status: Not queued" end
                return string.format("Status: %s - %s", R.GetQueueModeName(q.mode), R.GetQueueStatusText(q))
            end,
        },
        {
            type = LHAS.ST_DROPDOWN,
            label = "Queue mode",
            tooltip = "Which queue Join and /rankedqueue use.",
            items = queueItems,
            getFunction = function() return R.GetQueueModeName(R.GetDefaultQueueMode()) end,
            setFunction = function(_, _, item) R.SetDefaultQueueMode(item.data) end,
        },
        {
            type = LHAS.ST_BUTTON,
            label = "Join queue",
            buttonText = "Join",
            tooltip = "Find or host a ranked listing in the Group Finder. You must not be in a group.",
            disable = function() return R.GetQueue and R.GetQueue() ~= nil end,
            clickHandler = function()
                R.JoinQueue(R.GetDefaultQueueMode())
                Refresh()
            end,
        },
        {
            type = LHAS.ST_BUTTON,
            label = "Leave queue",
            buttonText = "Leave",
            disable = function() return not (R.GetQueue and R.GetQueue()) end,
            clickHandler = function()
                R.LeaveQueue()
                Refresh()
            end,
        },

        ---------------------------------------------------------------- Records
        {
            type = LHAS.ST_SECTION,
            label = "Records",
        },
        {
            type = LHAS.ST_LABEL,
            label = function()
                local wins, losses = R.GetTotals()
                return string.format("Record: %d W / %d L (%d matches saved)", wins, losses, #R.GetRecords())
            end,
        },
        {
            type = LHAS.ST_BUTTON,
            label = "Open records screen",
            buttonText = "Open",
            tooltip = "Gamepad mode only. In keyboard mode, use /ranked.",
            disable = function() return not IsInGamepadPreferredMode() end,
            clickHandler = function() if R.ShowGamepad then R.ShowGamepad() end end,
        },
        {
            type = LHAS.ST_BUTTON,
            label = "Full ladder (website)",
            buttonText = "Open",
            tooltip = "Opens the server-verified ladder in your browser.",
            clickHandler = function() R.OpenLadderWebsite() end,
        },
        {
            type = LHAS.ST_BUTTON,
            label = "Download ladder CSV",
            buttonText = "Download",
            tooltip = "Same as /ladder: opens the ladder CSV in your browser to download.",
            clickHandler = function() R.DownloadLadderCsv() end,
        },
        {
            type = LHAS.ST_BUTTON,
            label = "Clear saved records",
            buttonText = "Clear",
            tooltip = "Deletes all saved match history and resets wins/losses. Cannot be undone.",
            disable = function() return #R.GetRecords() == 0 end,
            clickHandler = function()
                R.ClearRecords()
                d("[Ranked API] Saved records cleared.")
                Refresh()
            end,
        },
    })
end
