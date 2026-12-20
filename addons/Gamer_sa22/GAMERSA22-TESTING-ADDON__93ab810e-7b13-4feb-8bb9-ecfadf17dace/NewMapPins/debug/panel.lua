local PANEL = GLOBAL_MP_PerfPanel
local TEXT = PANEL:GetNamedChild('Text')

local UPDATE_INTERVAL = 500
local UPDATE_NAME = 'GLOBAL_MP_PERF_PANEL_UPDATE'
local updateActive = false

local function formatDuration(ms)
    if ms < 0.1 then
        return ('%.1f us'):format(ms * 1000)
    end
    return ('%.3f ms'):format(ms)
end

local THRESHOLD_MS = 0.1
function GLOBAL_MP_Perf.UpdatePanel()
    local stats = GLOBAL_MP_Perf.GetStats()
    local lines = {}

    if #stats == 0 then
        lines[#lines + 1] = 'No samples yet'
    else
        for i = 1, #stats do
            local stat = stats[i]
            if stat.avgMs >= THRESHOLD_MS then
                lines[#lines + 1] = ('%s: avg %s, last %s (avg of %d, %d/%d stored)'):format(
                    stat.tag,
                    formatDuration(stat.avgMs),
                    formatDuration(stat.lastMs),
                    stat.averageSampleCount,
                    stat.storedSampleCount,
                    stat.bufferLimit
                )
            end
        end
    end

    table.sort(lines)

    table.insert(lines, 1, 'NewMapPins perf (avg last 5)')
    lines[#lines + 1] = '/mpperf reset to clear'

    TEXT:SetText(table.concat(lines, '\n'))
end

function GLOBAL_MP_Perf.ShowPanel()
    PANEL:SetHidden(false)
    GLOBAL_MP_Perf.UpdatePanel()

    if not updateActive then
        updateActive = true
        EVENT_MANAGER:RegisterForUpdate(UPDATE_NAME, UPDATE_INTERVAL, GLOBAL_MP_Perf.UpdatePanel)
    end
end

function GLOBAL_MP_Perf.HidePanel()
    PANEL:SetHidden(true)

    if updateActive then
        updateActive = false
        EVENT_MANAGER:UnregisterForUpdate(UPDATE_NAME)
    end
end

function GLOBAL_MP_Perf.TogglePanel()
    if PANEL:IsHidden() then
        GLOBAL_MP_Perf.ShowPanel()
    else
        GLOBAL_MP_Perf.HidePanel()
    end
end

SLASH_COMMANDS['/mpperf'] = function(args)
    local command = args and args:match('^%s*(.-)%s*$'):lower() or ''

    if command == 'reset' then
        GLOBAL_MP_Perf.Reset()
        if not PANEL:IsHidden() then
            GLOBAL_MP_Perf.UpdatePanel()
        end
    else
        GLOBAL_MP_Perf.TogglePanel()
    end
end
