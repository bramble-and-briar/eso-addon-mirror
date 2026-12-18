-- RankedApi - Settings panel (Settings > Add-ons > Ranked API).
-- Uses LibHarvensAddonSettings (works on PC keyboard, gamepad and console).
-- Optional: if the library isn't installed, slash commands still work.

RankedApi = RankedApi or {}
local R = RankedApi

local function Refresh()
    local LHAS = LibHarvensAddonSettings
    if LHAS and LHAS.RefreshAddonSettings then LHAS:RefreshAddonSettings() end
end

function R.InitializeSettings()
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
            tooltip = "The 5-digit code from the website. Used to sign match results.",
            textType = TEXT_TYPE_NUMERIC_UNSIGNED_INT,
            maxChars = 5,
            getFunction = function() return R.GetCode() or "" end,
            setFunction = function(text)
                text = text or ""
                if text == "" then
                    R.ClearCode()
                elseif not R.SetCode(text) then
                    d("|cff5555[Ranked API] The code must be exactly 5 digits.|r")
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
