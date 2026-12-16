-- Guild Manager: the officer's screen. LT/RT change tab, LB/RB change page.
-- Raffle tab: X draws (press twice) or sends the next prize, Y updates the Message of the Day,
-- A opens guild chat with the raffle news typed in.
-- Inactive tab: A moves the marker, X warns or removes the marked member, Y does everyone ready
-- (press twice to remove everyone).

local GM = ESOC_GuildManager
local Screen = {}
GM.Screen = Screen

local SCENE_NAME = "ESOCGuildManagerScreen"
local WIDTH, HEIGHT = 1640, 860
local PADDING = 30
local LINES_PER_PAGE = 16
local CHARS_PER_LINE = 80
local ARM_MS = 5000

local TABS = { "Raffle", "Tickets", "Inactive", "Log" }

local scene, window, titleLabel, tabsLabel, bodyLabel, pageLabel, keybinds
local tabIndex, pageIndex, pages = 1, 1, { "" }
local inactiveReport
local marker = 1
local loadingText
local armed -- { what, at }

local function guildId() return GM.selectedGuild end

local function paginate(lines)
    local result, current, used = {}, {}, 0
    for _, line in ipairs(lines) do
        local plain = string.gsub(string.gsub(line, "|c%x%x%x%x%x%x", ""), "|r", "")
        local need = math.max(1, math.ceil(#plain / CHARS_PER_LINE))
        if used > 0 and used + need > LINES_PER_PAGE then
            result[#result + 1] = table.concat(current, "\n")
            current, used = {}, 0
        end
        current[#current + 1] = line
        used = used + need
    end
    if #current > 0 then result[#result + 1] = table.concat(current, "\n") end
    if #result == 0 then result[1] = "" end
    return result
end

local function isArmed(what)
    return armed and armed.what == what and GetFrameTimeMilliseconds() - armed.at < ARM_MS
end

local function arm(what)
    armed = { what = what, at = GetFrameTimeMilliseconds() }
end

local function actionable()
    local list = {}
    if not inactiveReport then return list end
    for _, row in ipairs(inactiveReport.rows) do
        if row.state == "warn" or row.state == "remove" then list[#list + 1] = row end
    end
    return list
end

local function raffleLines(guild)
    local lines = {}
    local raffle = guild.raffle
    local id = guildId()
    if not GM.History.CanRead(id) then
        lines[#lines + 1] = GM.Colour(GM.RED, "Your rank can't see the guild bank's gold history, so tickets can't be counted.")
    end
    if not raffle or raffle.cancelled then
        lines[#lines + 1] = "No raffle running. Set the ticket price and prizes on the Settings page, then start one there."
        return lines
    end
    local tickets = GM.Raffle.Tickets(id, raffle)
    lines[#lines + 1] = "Raffle " .. raffle.number .. ": " .. GM.Gold(raffle.price) .. " gold a ticket. Started "
        .. GM.DayText(raffle.start) .. ", draw " .. GM.TimeText(raffle.drawAt) .. "."
    lines[#lines + 1] = GM.Plural(tickets.total, "ticket") .. " from " .. GM.Plural((function()
        local n = 0 for _ in pairs(tickets.holders) do n = n + 1 end return n end)(), "member")
        .. ". Pot " .. GM.Gold(tickets.pot) .. " gold."
    lines[#lines + 1] = ""
    if raffle.drawn then
        lines[#lines + 1] = GM.Colour(GM.GOLD, "Winners (drawn " .. GM.TimeText(raffle.drawn) .. " from " .. GM.Plural(raffle.total or 0, "ticket") .. ")")
        for i, w in ipairs(raffle.winners) do
            lines[#lines + 1] = "Prize " .. i .. ": " .. w.name .. ", ticket " .. w.ticket .. ", "
                .. GM.Raffle.WinnerPrize(raffle, w) .. "  "
                .. (w.paid and GM.Colour(GM.GREEN, "sent") or GM.Colour(GM.YELLOW, "not sent yet"))
        end
        if #raffle.winners < #raffle.prizes then
            lines[#lines + 1] = GM.Colour(GM.GREY, "Not enough different ticket holders for every prize.")
        end
        local nextWinner = GM.Raffle.NextUnpaid(guild)
        lines[#lines + 1] = ""
        lines[#lines + 1] = GM.Colour(GM.GREY, nextWinner and ("X mails " .. nextWinner.name .. "'s prize. ") or "Every prize is sent. ")
            .. GM.Colour(GM.GREY, "Y puts the winners in the Message of the Day, A posts them in guild chat.")
    else
        lines[#lines + 1] = "Prizes:"
        for i, prize in ipairs(raffle.prizes) do
            lines[#lines + 1] = "  " .. i .. ". " .. GM.Raffle.PrizeText(prize, tickets.pot)
        end
        lines[#lines + 1] = ""
        if GM.Now() < raffle.drawAt then
            lines[#lines + 1] = GM.Colour(GM.GREY, "Tickets bought until the draw time count. X draws now (press twice).")
        else
            lines[#lines + 1] = GM.Colour(GM.YELLOW, "Draw time has passed. Press X twice to draw.")
        end
        lines[#lines + 1] = GM.Colour(GM.GREY, "Y puts the raffle in the Message of the Day, A posts it in guild chat.")
    end
    return lines
end

local function ticketLines(guild)
    local lines = {}
    local raffle = guild.raffle
    if not raffle then return { "No raffle yet." } end
    local tickets = GM.Raffle.Tickets(guildId(), raffle)
    if #tickets.entries == 0 then lines[#lines + 1] = "No tickets yet." end
    for _, d in ipairs(tickets.entries) do
        local numbers = d.first == d.last and ("ticket " .. d.first) or ("tickets " .. d.first .. "-" .. d.last)
        lines[#lines + 1] = d.name .. "  " .. GM.Colour(GM.GOLD, numbers) .. "  " .. GM.Colour(GM.GREY, GM.Gold(d.amount) .. " gold, " .. GM.DayText(d.t))
    end
    if #tickets.skipped > 0 then
        lines[#lines + 1] = ""
        lines[#lines + 1] = GM.Colour(GM.GREY, "Deposits that aren't tickets:")
        for _, d in ipairs(tickets.skipped) do
            lines[#lines + 1] = GM.Colour(GM.GREY, d.name .. "  " .. GM.Gold(d.amount) .. " gold, " .. GM.DayText(d.t) .. ": " .. d.why)
        end
    end
    return lines
end

local function inactiveLines(guild)
    local lines = {}
    local r = inactiveReport
    if not r then return lines end
    local settings = guild.inactive
    lines[#lines + 1] = "Not logged in for " .. settings.days .. " days or more: " .. #r.rows .. " of " .. r.members .. " members."
        .. (r.away > 0 and ("  " .. r.away .. " more marked away.") or "")
    if not r.canRemove then lines[#lines + 1] = GM.Colour(GM.YELLOW, "Your rank can't remove members; you can still send warnings.") end
    if GM.Inactive.Busy() then lines[#lines + 1] = GM.Colour(GM.YELLOW, "Working: " .. GM.Inactive.Progress() .. ". Y stops.") end
    lines[#lines + 1] = ""
    local list = actionable()
    local marked = list[math.min(marker, #list)]
    if #r.rows == 0 then lines[#lines + 1] = "Nobody. Everyone has logged in recently." end
    for _, row in ipairs(r.rows) do
        local state
        if row.state == "warn" then state = GM.Colour(GM.YELLOW, "send a warning")
        elseif row.state == "warned" then state = "warned " .. GM.DayText(row.warnedAt) .. ", can be removed from " .. GM.DayText(row.removeFrom)
        else state = GM.Colour(GM.RED, "ready to remove") end
        lines[#lines + 1] = (row == marked and "> " or "  ") .. row.name .. "  " .. GM.Colour(GM.GREY, row.rankName) .. "  "
            .. row.days .. " days  " .. state
    end
    if #list > 0 then
        lines[#lines + 1] = ""
        lines[#lines + 1] = GM.Colour(GM.GREY, "A moves the >, X does it for that member, Y does everyone (warnings first). Mark someone away on the Settings page to skip them.")
    end
    return lines
end

local function build()
    local id = guildId()
    if not id then return { "Guild Manager only works for officers in approved guilds." } end
    local guild = GM.Guild(id)
    local tab = TABS[tabIndex]
    if tab == "Raffle" or tab == "Tickets" then
        local lines = tab == "Raffle" and raffleLines(guild) or ticketLines(guild)
        if loadingText then table.insert(lines, 1, GM.Colour(GM.YELLOW, loadingText)) table.insert(lines, 2, "") end
        return lines
    end
    if tab == "Inactive" then return inactiveLines(guild) end
    if #guild.log == 0 then return { "Nothing done yet." } end
    local lines = {}
    for _, line in ipairs(guild.log) do lines[#lines + 1] = line end
    return lines
end

local function tabsText()
    local parts = {}
    for i, name in ipairs(TABS) do parts[#parts + 1] = GM.Colour(i == tabIndex and GM.GOLD or GM.GREY, name) end
    return table.concat(parts, "   ")
end

local function show()
    if not bodyLabel then return end
    pages = paginate(build())
    pageIndex = math.max(1, math.min(pageIndex, #pages))
    local id = guildId()
    titleLabel:SetText(GM.TITLE .. (id and (": " .. (GM.Safe(GetGuildName, id) or "")) or ""))
    tabsLabel:SetText(tabsText())
    bodyLabel:SetText(pages[pageIndex])
    pageLabel:SetText(#pages > 1 and ("Page " .. pageIndex .. " of " .. #pages) or "")
    if keybinds then pcall(function() KEYBIND_STRIP:UpdateKeybindButtonGroup(keybinds) end) end
end

function Screen.Refresh()
    local id = guildId()
    inactiveReport = id and GM.Inactive.Report(id) or nil
    local count = #actionable()
    if marker > count then marker = math.max(1, count) end
    show()
end

function Screen.IsShowing()
    return scene ~= nil and SCENE_MANAGER:IsShowing(SCENE_NAME)
end

local function refreshLater()
    if Screen.IsShowing() then Screen.Refresh() end
end

local function tab() return TABS[tabIndex] end

-- X
local function primaryAction()
    local id = guildId()
    if not id then return end
    local guild = GM.Guild(id)
    if tab() == "Raffle" then
        if GM.Raffle.Running(guild) then
            if not isArmed("draw") then
                arm("draw")
                GM.Alert("press X again to draw the raffle.")
                return
            end
            armed = nil
            local _, message = GM.Raffle.Draw(id)
            GM.Alert(message)
            Screen.Refresh()
        elseif GM.Raffle.NextUnpaid(guild) then
            GM.Raffle.SendNext(id, function(_, message)
                GM.Alert(message)
                refreshLater()
            end)
        end
    elseif tab() == "Inactive" then
        local row = actionable()[marker]
        if not row then return end
        local ok, message = GM.Inactive.Run(id, row.state, { row }, function(done)
            GM.Alert(done > 0 and ((row.state == "warn" and "warning sent to " or "removed ") .. row.name .. ".")
                or ("couldn't " .. row.state .. " " .. row.name .. ". See the Log."))
            refreshLater()
        end)
        if not ok then GM.Alert(message) end
        show()
    end
end

-- Y
local function secondaryAction()
    local id = guildId()
    if not id then return end
    if tab() == "Raffle" then
        local line = GM.Raffle.Line(id)
        if not line then GM.Alert("there's no raffle to announce.") return end
        local _, message = GM.Announce.SetMotdLine(id, GM.Raffle.LABEL, line)
        GM.Alert(message)
    elseif tab() == "Inactive" then
        if GM.Inactive.Busy() then
            GM.Inactive.Stop()
            GM.Alert("stopped.")
            Screen.Refresh()
            return
        end
        local kind = #GM.Inactive.Ready(inactiveReport, "warn") > 0 and "warn" or "remove"
        if kind == "remove" and not isArmed("removeAll") then
            arm("removeAll")
            GM.Alert("press Y again to remove " .. GM.Plural(#GM.Inactive.Ready(inactiveReport, "remove"), "member") .. ".")
            return
        end
        armed = nil
        local ok, message = GM.Inactive.RunAll(id, kind, function(done, failed, stopped)
            GM.Alert((kind == "warn" and "warnings sent: " or "removed: ") .. done
                .. (failed > 0 and (", " .. failed .. " failed (see Log)") or "") .. (stopped and ", stopped" or "") .. ".")
            refreshLater()
        end)
        if not ok then GM.Alert(message) end
        show()
    end
end

-- A
local function thirdAction()
    local id = guildId()
    if not id then return end
    if tab() == "Raffle" then
        local line = GM.Raffle.Line(id)
        if not line then GM.Alert("there's no raffle to announce.") return end
        local ok, message = GM.Announce.Chat(id, line)
        if not ok then GM.Alert(message) end
    elseif tab() == "Inactive" then
        local count = #actionable()
        if count > 0 then marker = marker % count + 1 end
        show()
    end
end

local function createWindow()
    window = WINDOW_MANAGER:CreateTopLevelWindow("ESOCGuildManagerWindow")
    window:SetDimensions(WIDTH, HEIGHT)
    window:SetAnchor(TOP, GuiRoot, TOP, 0, 50)
    window:SetHidden(true)
    local background = WINDOW_MANAGER:CreateControl(nil, window, CT_TEXTURE)
    background:SetAnchorFill(window)
    background:SetColor(0, 0, 0, 0.88)
    titleLabel = WINDOW_MANAGER:CreateControl(nil, window, CT_LABEL)
    titleLabel:SetFont("ZoFontGamepad42")
    titleLabel:SetColor(0.95, 0.8, 0.4, 1)
    titleLabel:SetAnchor(TOPLEFT, window, TOPLEFT, PADDING, 16)
    pageLabel = WINDOW_MANAGER:CreateControl(nil, window, CT_LABEL)
    pageLabel:SetFont("ZoFontGamepad34")
    pageLabel:SetColor(0.8, 0.8, 0.8, 1)
    pageLabel:SetAnchor(TOPRIGHT, window, TOPRIGHT, -PADDING, 22)
    tabsLabel = WINDOW_MANAGER:CreateControl(nil, window, CT_LABEL)
    tabsLabel:SetFont("ZoFontGamepad27")
    tabsLabel:SetAnchor(TOPLEFT, window, TOPLEFT, PADDING, 74)
    bodyLabel = WINDOW_MANAGER:CreateControl(nil, window, CT_LABEL)
    bodyLabel:SetFont("ZoFontGamepad34")
    bodyLabel:SetColor(0.96, 0.94, 0.86, 1)
    bodyLabel:SetAnchor(TOPLEFT, window, TOPLEFT, PADDING, 124)
    bodyLabel:SetWidth(WIDTH - PADDING * 2)
end

local function primaryName()
    if tab() == "Raffle" then
        local guild = guildId() and GM.Guild(guildId())
        if guild and GM.Raffle.Running(guild) then return "Draw" end
        return "Send next prize"
    end
    local row = actionable()[marker]
    return row and (row.state == "warn" and ("Warn " .. row.name) or ("Remove " .. row.name)) or "Warn"
end

local function primaryVisible()
    local id = guildId()
    if not id then return false end
    local guild = GM.Guild(id)
    if tab() == "Raffle" then return GM.Raffle.Running(guild) or GM.Raffle.NextUnpaid(guild) ~= nil end
    if tab() == "Inactive" then return not GM.Inactive.Busy() and #actionable() > 0 end
    return false
end

local function createScene()
    createWindow()
    scene = ZO_Scene:New(SCENE_NAME, SCENE_MANAGER)
    if IsInGamepadPreferredMode() then
        scene:AddFragmentGroup(FRAGMENT_GROUP.GAMEPAD_DRIVEN_UI_WINDOW)
    else
        scene:AddFragmentGroup(FRAGMENT_GROUP.MOUSE_DRIVEN_UI_WINDOW)
    end
    scene:AddFragment(ZO_SimpleSceneFragment:New(window))
    keybinds = {
        alignment = KEYBIND_STRIP_ALIGN_LEFT,
        KEYBIND_STRIP:GetDefaultGamepadBackButtonDescriptor(),
        {
            name = function() return tab() == "Raffle" and "Post in guild chat" or "Next member" end,
            keybind = "UI_SHORTCUT_PRIMARY",
            visible = function()
                if tab() == "Raffle" then return guildId() ~= nil and GM.Raffle.Line(guildId()) ~= nil end
                return tab() == "Inactive" and #actionable() > 1
            end,
            callback = thirdAction,
        },
        { name = primaryName, keybind = "UI_SHORTCUT_SECONDARY", visible = primaryVisible, callback = primaryAction },
        {
            name = function()
                if tab() == "Raffle" then return "Update Message of the Day" end
                if GM.Inactive.Busy() then return "Stop" end
                return inactiveReport and #GM.Inactive.Ready(inactiveReport, "warn") > 0 and "Warn everyone" or "Remove everyone ready"
            end,
            keybind = "UI_SHORTCUT_TERTIARY",
            visible = function()
                if tab() == "Raffle" then return guildId() ~= nil and GM.Raffle.Line(guildId()) ~= nil end
                if tab() ~= "Inactive" or not inactiveReport then return false end
                return GM.Inactive.Busy() or #actionable() > 0
            end,
            callback = secondaryAction,
        },
        { name = "Previous tab", keybind = "UI_SHORTCUT_LEFT_TRIGGER", callback = function() tabIndex = (tabIndex - 2) % #TABS + 1; pageIndex = 1; armed = nil; show() end },
        { name = "Next tab", keybind = "UI_SHORTCUT_RIGHT_TRIGGER", callback = function() tabIndex = tabIndex % #TABS + 1; pageIndex = 1; armed = nil; show() end },
        {
            name = "Previous page", keybind = "UI_SHORTCUT_LEFT_SHOULDER",
            visible = function() return pageIndex > 1 end,
            callback = function() pageIndex = pageIndex - 1; show() end,
        },
        {
            name = "Next page", keybind = "UI_SHORTCUT_RIGHT_SHOULDER",
            visible = function() return pageIndex < #pages end,
            callback = function() pageIndex = pageIndex + 1; show() end,
        },
    }
    scene:RegisterCallback("StateChange", function(_, newState)
        if newState == SCENE_SHOWING then
            KEYBIND_STRIP:AddKeybindButtonGroup(keybinds)
            Screen.Refresh()
        elseif newState == SCENE_HIDDEN then
            KEYBIND_STRIP:RemoveKeybindButtonGroup(keybinds)
        end
    end)
end

-- Leaves the Settings menu, loads the bank history, then shows the screen on the named tab.
function Screen.Open(tabName)
    for i, name in ipairs(TABS) do
        if name == tabName then tabIndex = i end
    end
    pageIndex, marker, armed = 1, 1, nil
    pcall(function() SCENE_MANAGER:ShowBaseScene() end)
    zo_callLater(function()
        local ok, err = pcall(function()
            if not scene then createScene() end
            SCENE_MANAGER:Show(SCENE_NAME)
        end)
        if not ok then GM.Alert("couldn't open the screen: " .. tostring(err)) return end
        local id = guildId()
        if id and GM.History.CanRead(id) then
            local guild = GM.Guild(id)
            loadingText = "Still loading the guild bank's gold history; tickets will appear as it comes in."
            show()
            GM.History.Load(id, guild.raffle and guild.raffle.start or GM.Now() - 7 * 86400, function(loaded, message)
                loadingText = nil
                if message then GM.Alert(message) end
                refreshLater()
            end, refreshLater)
        end
    end, 300)
end
