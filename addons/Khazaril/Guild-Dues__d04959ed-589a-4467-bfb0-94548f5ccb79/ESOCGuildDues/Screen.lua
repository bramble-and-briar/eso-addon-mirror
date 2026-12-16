-- Guild Dues: the officer's dues report. LT/RT change tab, LB/RB change page,
-- X makes the next rank change, Y sends this period's bills (or stops sending).

local DU = ESOC_GuildDues
local Screen = {}
DU.Screen = Screen

local SCENE_NAME = "ESOCGuildDuesScreen"
local WIDTH, HEIGHT = 1640, 860
local PADDING = 30
local LINES_PER_PAGE = 16
local CHARS_PER_LINE = 80

local TABS = { "Who paid", "Rank changes", "Track record", "Other deposits", "Log" }

local scene, window, titleLabel, tabsLabel, bodyLabel, pageLabel, keybinds
local tabIndex, pageIndex, pages = 1, 1, { "" }
local report
local loadingText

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

local function paidText(row)
    if row.exempt then return "excused" end
    if row.state.through then return "paid until " .. DU.Rules.EndText(report.period, row.state.through) end
    return "nothing paid"
end

-- One member's line for this period, in plain words.
local function statusText(row)
    local number = DU.Rules.Current(report.period)
    local at = row.state.paidAt and row.state.paidAt[number]
    local bill = row.bill
    if row.exempt then return DU.Colour(DU.GREY, "excused") end
    if row.status == "paid" then
        if at and at > 0 and at > report.dueTime then return DU.Colour(DU.YELLOW, "paid late " .. DU.DayText(at)) end
        if at and at > 0 then return DU.Colour(DU.GREEN, "paid " .. DU.DayText(at)) end
        return DU.Colour(DU.GREEN, paidText(row))
    end
    if row.status == "due" then return "not paid yet, due " .. DU.DayText(report.dueTime) end
    if row.billStatus == "returned" then return DU.Colour(DU.RED, "not paid, sent the bill back") end
    if row.billStatus == "overdue" then return DU.Colour(DU.RED, "not paid, bill was due " .. DU.DayText(DU.Bills.Deadline(report.guild, bill))) end
    if row.billStatus == "sent" then return DU.Colour(DU.YELLOW, "late, billed " .. DU.DayText(bill.sent) .. ", pay by " .. DU.DayText(DU.Bills.Deadline(report.guild, bill))) end
    if row.status == "unpaid" then return DU.Colour(DU.RED, "not paid") end
    return DU.Colour(DU.YELLOW, "late, bill not sent yet")
end

local function build()
    local lines = {}
    if loadingText then return { loadingText } end
    if not report then return { "Pick a guild on the Settings page first." } end
    if report.problem then lines[#lines + 1] = DU.Colour(DU.YELLOW, report.problem) end
    if report.warning then lines[#lines + 1] = DU.Colour(DU.YELLOW, report.warning) end
    if report.amount then
        local extra = {}
        for _, option in ipairs(report.options or {}) do
            if option.periods > 1 then extra[#extra + 1] = DU.Gold(option.amount) .. " for " .. DU.Rules.Length(report.period, option.periods) end
        end
        lines[#lines + 1] = "Dues " .. DU.Rules.Describe(report.amount, report.period)
            .. (#extra > 0 and (" (or " .. table.concat(extra, ", ") .. ")") or "") .. ". This " .. report.period
            .. " ends " .. DU.Rules.EndText(report.period, DU.Rules.Current(report.period)) .. ".   "
            .. "Due " .. DU.DayText(report.dueTime) .. ".   "
            .. DU.Colour(DU.GREEN, report.paid .. " paid") .. "   " .. report.waitingCount .. " not due yet   "
            .. DU.Colour(DU.YELLOW, report.late .. " late") .. "   " .. DU.Colour(DU.RED, report.unpaid .. " not paid")
        lines[#lines + 1] = ""
    end
    local tab = TABS[tabIndex]
    if tab == "Rank changes" then
        if report.rankProblem then lines[#lines + 1] = report.rankProblem end
        if report.waiting then lines[#lines + 1] = DU.Colour(DU.YELLOW, report.waiting) end
        if #report.changes == 0 and not report.rankProblem then lines[#lines + 1] = "Every rank is right." end
        for i, row in ipairs(report.changes) do
            local ranks = DU.Ranks.RankNames(report.guildId)
            local arrow = row.up and DU.Colour(DU.GREEN, "Up") or DU.Colour(DU.RED, "Down")
            lines[#lines + 1] = (i == 1 and "> " or "  ") .. arrow .. "  " .. row.name .. ": " .. row.rankName
                .. " to " .. (ranks[row.target] or "?") .. "  (" .. paidText(row) .. ")"
        end
        if #report.changes > 0 then
            lines[#lines + 1] = ""
            lines[#lines + 1] = DU.Colour(DU.GREY, "X changes the rank marked >. 'Make every rank change' on the Settings page does them all.")
        end
    elseif tab == "Who paid" then
        local order = { unpaid = 1, late = 2, due = 3, paid = 4 }
        local list = {}
        for _, row in ipairs(report.rows) do list[#list + 1] = row end
        table.sort(list, function(a, b)
            local x, y = order[a.status] or 0, order[b.status] or 0
            if x ~= y then return x < y end
            return string.lower(a.name) < string.lower(b.name)
        end)
        local toBill = #DU.Bills.Recipients(report)
        if DU.Bills.Busy() then
            lines[#lines + 1] = DU.Colour(DU.YELLOW, "Sending bills: " .. DU.Bills.Progress())
        elseif toBill > 0 then
            lines[#lines + 1] = DU.Colour(DU.YELLOW, toBill .. " late member" .. (toBill == 1 and "" or "s") .. " still to get a bill. Press Y to send.")
        end
        if (report.guild.collected or 0) > 0 then
            lines[#lines + 1] = "Paid by bill, not yet in the guild bank: " .. DU.Gold(report.guild.collected)
        end
        for _, row in ipairs(list) do
            lines[#lines + 1] = row.name .. "  " .. DU.Colour(DU.GREY, row.rankName) .. "  " .. statusText(row)
        end
    elseif tab == "Other deposits" then
        lines[#lines + 1] = DU.Colour(DU.GREY, "Deposits this " .. report.period .. " that weren't a dues amount (raffles, donations), so they aren't counted as dues. If one was meant as dues, mark that member paid on the Settings page.")
        if #report.others == 0 then lines[#lines + 1] = "None." end
        for _, d in ipairs(report.others) do
            lines[#lines + 1] = d.name .. "  " .. DU.Gold(d.amount) .. " gold  " .. DU.Colour(DU.GREY, DU.DayText(d.t))
        end
    elseif tab == "Track record" then
        lines[#lines + 1] = DU.Colour(DU.GREY, "Last 8 " .. report.period .. "s, newest on the right. P paid on time, L paid late, X not paid, . not due yet, - before they first paid.")
        for _, row in ipairs(report.rows) do
            lines[#lines + 1] = DU.Bills.Record(report, row, 8) .. "   " .. row.name
        end
    else
        if #report.guild.log == 0 then lines[#lines + 1] = "No rank changes made yet." end
        for _, line in ipairs(report.guild.log) do lines[#lines + 1] = line end
    end
    return lines
end

local function tabsText()
    local parts = {}
    for i, name in ipairs(TABS) do
        parts[#parts + 1] = DU.Colour(i == tabIndex and DU.GOLD or DU.GREY, name)
    end
    return table.concat(parts, "   ")
end

local function show()
    if not bodyLabel then return end
    pages = paginate(build())
    pageIndex = math.max(1, math.min(pageIndex, #pages))
    titleLabel:SetText(DU.TITLE .. (report and report.guild.name and (": " .. report.guild.name) or ""))
    tabsLabel:SetText(tabsText())
    bodyLabel:SetText(pages[pageIndex])
    pageLabel:SetText(#pages > 1 and ("Page " .. pageIndex .. " of " .. #pages) or "")
    if keybinds then pcall(function() KEYBIND_STRIP:UpdateKeybindButtonGroup(keybinds) end) end
end

function Screen.Refresh()
    if DU.selectedGuild then report = DU.Ranks.Report(DU.selectedGuild) end
    show()
end

function Screen.IsShowing()
    return scene ~= nil and SCENE_MANAGER:IsShowing(SCENE_NAME)
end

local function changeNext()
    if not report or #report.changes == 0 or DU.Ranks.Busy() then return end
    local row = report.changes[1]
    DU.Ranks.Apply(report.guildId, { row }, function(done)
        DU.Alert(done > 0 and (row.name .. "'s rank changed.") or ("couldn't change " .. row.name .. "'s rank."))
        if Screen.IsShowing() then Screen.Refresh() end
    end)
end

local function sendBills()
    if not report then return end
    if DU.Bills.Busy() then
        DU.Bills.Stop()
        DU.Alert("stopped sending bills.")
        show()
        return
    end
    local started, why = DU.Bills.SendAll(report.guildId, function(sent, failed, reason)
        DU.Alert(sent .. " bill" .. (sent == 1 and "" or "s") .. " sent" .. (failed > 0 and (", " .. failed .. " failed (see Log)") or "")
            .. (reason and (". Stopped: " .. reason) or "") .. ".")
        if Screen.IsShowing() then Screen.Refresh() end
    end)
    if not started then DU.Alert(why or "couldn't send bills.") end
    show()
end

local function createWindow()
    window = WINDOW_MANAGER:CreateTopLevelWindow("ESOCGuildDuesWindow")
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
            name = "Change this rank", keybind = "UI_SHORTCUT_SECONDARY",
            visible = function() return TABS[tabIndex] == "Rank changes" and report ~= nil and #report.changes > 0 and not DU.Ranks.Busy() end,
            callback = changeNext,
        },
        {
            name = function() return DU.Bills.Busy() and "Stop sending bills" or "Send bills" end,
            keybind = "UI_SHORTCUT_TERTIARY",
            visible = function()
                return TABS[tabIndex] == "Who paid" and report ~= nil and report.amount ~= nil
                    and (DU.Bills.Busy() or #DU.Bills.Recipients(report) > 0)
            end,
            callback = sendBills,
        },
        { name = "Previous tab", keybind = "UI_SHORTCUT_LEFT_TRIGGER", callback = function() tabIndex = (tabIndex - 2) % #TABS + 1; pageIndex = 1; show() end },
        { name = "Next tab", keybind = "UI_SHORTCUT_RIGHT_TRIGGER", callback = function() tabIndex = tabIndex % #TABS + 1; pageIndex = 1; show() end },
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

-- Leaves the Settings menu, loads the bank history, then shows the report.
function Screen.Open(tabName)
    for i, name in ipairs(TABS) do
        if name == tabName then tabIndex = i end
    end
    pageIndex = 1
    pcall(function() SCENE_MANAGER:ShowBaseScene() end)
    zo_callLater(function()
        local ok, err = pcall(function()
            if not scene then createScene() end
            SCENE_MANAGER:Show(SCENE_NAME)
        end)
        if not ok then DU.Alert("couldn't open the report: " .. tostring(err)) return end
        local guildId = DU.selectedGuild
        if guildId and DU.History.Counted(guildId) then
            loadingText = "Loading the guild bank's gold history..."
            show()
            DU.History.Load(guildId, function(loaded, message)
                loadingText = nil
                if not loaded then DU.Alert(message or "couldn't load the bank history") end
                if Screen.IsShowing() then Screen.Refresh() end
            end)
        end
    end, 300)
end
