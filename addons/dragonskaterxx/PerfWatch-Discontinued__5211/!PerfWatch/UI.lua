--[[
PerfWatch - UI.lua
The window (/perfwatch) and the slash commands.
Supports Simple (beginner-friendly) and Advanced (detailed) display modes.
]]

local PW = PerfWatch
local f0 = function(n) return string.format("%.0f", n or 0) end
local f1 = function(n) return string.format("%.1f", n or 0) end

local ROW_TYPE = 1
local ROW_H = 24
local NUM_COLS = 8
local REFRESH_MS = 3000

-- Tab definitions: each tab has advanced headers and simple headers.
local TABS = {
    [1] = { name = "Top Offenders",
            headers = { "Add-on", "Score", "CPU ms/s", "Garbage KB/s", "Init ms", "Load KB", "Saved KB", "Why it is flagged" },
            simpleHeaders = { "Add-on", "Score", "CPU Use", "Memory Churn", "Startup", "Load Size", "Saved Data", "Issues" },
    },
    [2] = { name = "Load Screens",
            headers = { "Zone", "Seconds", "When", "Type", "Lua MB", "Add-ons", "Post ms", "Busiest add-ons during the load" },
            simpleHeaders = { "Zone", "Seconds", "When", "Type", "Memory MB", "Add-ons", "Post Work", "Busiest during load" },
    },
    [3] = { name = "During Loads",
            headers = { "Add-on", "ms/load", "Total ms", "Calls", "Garbage KB", "Init ms", "Load KB", "" },
            simpleHeaders = { "Add-on", "Per Load", "Total", "Calls", "Memory", "Startup", "Load Size", "" },
    },
    [4] = { name = "All Enabled",
            headers = { "Add-on", "Type", "Events", "Update loops", "CPU ms/s", "Calls/s", "Init ms", "Status" },
            simpleHeaders = { "Add-on", "Type", "Events", "Loops", "CPU Use", "Calls/s", "Startup", "Status" },
    },
}

local SHORT_KIND = {
    ["Login / UI reload"] = "Login/Reload",
    ["Zone change"] = "Zone change",
}

local COLOR_NORMAL = { 0.85, 0.85, 0.85 }
local COLOR_WARN   = { 1.00, 0.85, 0.20 }   -- yellow
local COLOR_BAD    = { 1.00, 0.42, 0.42 }
local COLOR_GOOD   = { 0.55, 0.85, 0.55 }

local function colorFor(e)
    if e.severe >= 2 then return COLOR_BAD elseif e.severe == 1 then return COLOR_WARN end
    return COLOR_NORMAL
end

local function gradeColor(score)
    if score <= 5  then return COLOR_GOOD
    elseif score <= 15 then return { 0.55, 0.85, 0.55 }
    elseif score <= 30 then return COLOR_WARN
    elseif score <= 50 then return { 1.00, 0.60, 0.26 }
    else return COLOR_BAD end
end

local BUTTON_TIPS = {
    Tab1 = "Top Offenders: add-ons ranked by how much performance they cost you. The worst ones are at the top. Start here.",
    Tab2 = "Load Screens: a history of every loading screen with how many seconds it took. Hover the last column to see which add-ons were busiest during that load.",
    Tab3 = "During Loads: how much work each add-on does while a loading screen is happening. Add-ons high on this list are slowing down your zone changes.",
    Tab4 = "All Enabled: every add-on you have turned on, with its event handlers, update loops, and status. Good for a quick checkup.",
    BtnMode = "Switch between Simple view (plain-English labels and a 0-100 score) and Advanced view (raw numbers like ms/s and KB/s).",
    BtnRefresh = "Re-reads your installed add-ons list and updates the window right now. The window also refreshes by itself every few seconds.",
    BtnProfiling = "Turns handler timing on or off. ON measures how much time each add-on's code uses. OFF stops measuring, so PerfWatch adds no overhead at all. Turn it OFF while testing raw performance.",
    BtnScan = "Re-estimates how big each add-on's saved settings are in memory. This can take a moment, so it only runs when you click.",
    BtnClear = "Deletes the saved list of past load screens (the Load Screens tab). The game keeps only the newest 40 anyway, so this is optional. Click twice to confirm.",
    BtnReset = "Clears this session's counters (CPU time, calls, memory churn) so you can measure fresh, for example right after changing zones. Your load screen history is kept.",
}

-- ---------------------------------------------------------------------------
-- Display name helper
-- ---------------------------------------------------------------------------
local function displayName(e)
    if e.displaySelf then return "PerfWatch (self)" end
    if e.name == PW.UNKNOWN then return "Unattributed callbacks" end
    local n = (e.title and e.title ~= "") and e.title or e.name
    if e.isLib then n = n .. " (lib)" end
    return n
end

-- ---------------------------------------------------------------------------
-- Simple-mode helpers for friendly values
-- ---------------------------------------------------------------------------
local function friendlyLevel(val, low, high)
    if not val then return "-" end
    if val <= low then return "Low"
    elseif val <= high then return "Medium"
    else return "High" end
end

local function friendlyInitMs(ms)
    if ms < 100 then return "Fast"
    elseif ms < 400 then return "Normal"
    elseif ms < 1000 then return "Slow"
    else return "Very slow" end
end

local function friendlyKB(kb)
    if kb <= 0 then return "-" end
    if kb < 500 then return "Small"
    elseif kb < 3000 then return "Medium"
    else return string.format("%.1f MB", kb / 1024) end
end

-- ---------------------------------------------------------------------------
-- Row builders: each returns a list of { cells = {8 strings}, color = {r,g,b}, tip = "text" }
-- ---------------------------------------------------------------------------

local function rowsOffenders(rep)
    local rows = {}
    local simple = PW.simpleMode
    for i, e in ipairs(rep.entries) do
        if simple then
            local issues = PW.FriendlyFlags(e.flags)
            rows[#rows + 1] = {
                entry = e.name,
                cells = {
                    displayName(e),
                    f0(e.score),
                    friendlyLevel(e.cpu, 1.0, 3.0),
                    friendlyLevel(e.churn, 50, 150),
                    friendlyInitMs(e.initMs),
                    friendlyKB(e.loadKB),
                    friendlyKB(e.savedKB),
                    issues,
                },
                color = gradeColor(e.score), tip = PW:DescribeEntry(e, rep),
            }
        else
            rows[#rows + 1] = {
                entry = e.name,
                cells = { displayName(e), f0(e.score), e.cpu and f1(e.cpu) or "-", e.churn and f0(e.churn) or "-",
                          f0(e.initMs), f0(e.loadKB), e.savedKB > 0 and f0(e.savedKB) or "-",
                          #e.flags > 0 and table.concat(e.flags, ", ") or "" },
                color = colorFor(e), tip = PW:DescribeEntry(e, rep),
            }
        end
        if i >= 60 then break end
    end
    return rows
end

-- Does this text need two lines in the last column? (rough character estimate;
-- scales with the window width, so it also works after resizing)
function PW.BusiestTip(r)
    local L = { "Busiest add-ons during this load:" }
    for i, t in ipairs(r.top or {}) do
        if i > 3 then break end
        L[#L + 1] = string.format("%d. %s - %s ms of work, %d calls, %s KB memory",
            i, t.name == PW.UNKNOWN and "Unattributed callbacks" or t.name,
            f0(t.ms), t.calls or 0, f0(t.kb or 0))
    end
    L[#L + 1] = ""
    L[#L + 1] = "This is add-on code that ran while the loading screen was up and just after it. A big number here means that add-on is slowing your loads."
    return table.concat(L, "\n")
end

local function rowsLoads()
    local rows = {}
    local h = (PW.sv and PW.sv.history) or {}
    for i = #h, 1, -1 do
        local r = h[i]
        local tops = {}
        for _, t in ipairs(r.top or {}) do tops[#tops + 1] = string.format("%s %sms", t.name, f0(t.ms)) end
        local color = COLOR_NORMAL
        if r.kind ~= "Login / UI reload" then
            if r.ms >= 15000 then color = COLOR_BAD elseif r.ms >= 8000 then color = COLOR_WARN end
        end
        rows[#rows + 1] = {
            cells = { r.zone or "?", (r.approx and "~" or "") .. f1(r.ms / 1000), PW.Stamp(r.ts),
                      SHORT_KIND[r.kind] or "Same zone", f1((r.kbEnd or 0) / 1024), tostring(r.addons or "?"),
                      f0(r.postMs or 0), table.concat(tops, ", ") },
            color = color,
            tip2 = (#tops > 0) and PW.BusiestTip(r) or "No add-on activity was recorded during this load.",
            tip = string.format("%s\n%s%.2f s (%s)\nLua memory %.1f MB -> %.1f MB\n%d add-ons enabled",
                r.zone or "?", r.approx and "~" or "", r.ms / 1000, r.kind, (r.kbStart or 0) / 1024,
                (r.kbEnd or 0) / 1024, r.addons or 0)
                .. (r.kind == "Login / UI reload"
                    and "\nMeasured from PerfWatch's own load until the world was ready (engine start-up before add-ons is not included)."
                    or "\nMeasured from the load screen starting until the world was ready."),
        }
        if #rows >= 80 then break end
    end
    return rows
end

local function rowsDuring(rep)
    local list = {}
    for _, e in ipairs(rep.entries) do list[#list + 1] = e end
    table.sort(list, function(a, b)
        if a.lsMs ~= b.lsMs then return a.lsMs > b.lsMs end
        return a.initMs > b.initMs
    end)
    local rows = {}
    local simple = PW.simpleMode
    for _, e in ipairs(list) do
        local st = e.st
        if st.lMs > 0 or st.lCalls > 0 or e.initMs > 0 then
            local color = COLOR_NORMAL
            if e.lsPer >= PW.T.loadScreenMs then color = COLOR_WARN end
            if e.lsPer >= PW.T.loadScreenMs * 3 then color = COLOR_BAD end
            if simple then
                rows[#rows + 1] = {
                    cells = { displayName(e), f1(e.lsPer) .. " ms", f0(st.lMs) .. " ms", tostring(st.lCalls),
                              friendlyKB(st.lKB), friendlyInitMs(e.initMs), friendlyKB(e.loadKB), "" },
                    color = color, entry = e.name, tip = PW:DescribeEntry(e, rep),
                }
            else
                rows[#rows + 1] = {
                    cells = { displayName(e), f1(e.lsPer), f0(st.lMs), tostring(st.lCalls), f0(st.lKB), f0(e.initMs),
                              f0(e.loadKB), "" },
                    color = color, entry = e.name, tip = PW:DescribeEntry(e, rep),
                }
            end
        end
        if #rows >= 60 then break end
    end
    return rows
end

local function rowsAll(rep)
    local list = {}
    for _, e in ipairs(rep.entries) do list[#list + 1] = e end
    table.sort(list, function(a, b) return displayName(a):lower() < displayName(b):lower() end)
    local rows = {}
    local simple = PW.simpleMode
    for _, e in ipairs(list) do
        local st = e.st
        local status = {}
        if e.badState then status[#status + 1] = "not loaded" end
        if not PW.loaded[e.name] and e.name ~= PW.UNKNOWN and not e.badState and not e.displaySelf then
            status[#status + 1] = "no load event seen"
        end
        if e.displaySelf then status[#status + 1] = "this add-on" end
        local color = COLOR_NORMAL
        if e.badState then color = COLOR_BAD end
        if simple then
            rows[#rows + 1] = {
                cells = { displayName(e), e.isLib and "Library" or "Add-on", tostring(st.nEv), tostring(st.nUpd),
                          friendlyLevel(e.cpu, 1.0, 3.0), e.calls and f0(e.calls) or "-", friendlyInitMs(e.initMs),
                          #status > 0 and table.concat(status, ", ") or "OK" },
                color = color, entry = e.name, tip = PW:DescribeEntry(e, rep),
            }
        else
            rows[#rows + 1] = {
                cells = { displayName(e), e.isLib and "Library" or "Add-on", tostring(st.nEv), tostring(st.nUpd),
                          e.cpu and f1(e.cpu) or "-", e.calls and f0(e.calls) or "-", f0(e.initMs),
                          table.concat(status, ", ") },
                color = color, entry = e.name, tip = PW:DescribeEntry(e, rep),
            }
        end
    end
    return rows
end

local BUILDERS = { rowsOffenders, rowsLoads, rowsDuring, rowsAll }

-- ---------------------------------------------------------------------------
-- Window plumbing
-- ---------------------------------------------------------------------------
local function setupRow(control, data)
    local cells = control.cells
    if not cells then
        cells = {}
        for i = 1, NUM_COLS do cells[i] = control:GetNamedChild("C" .. i) end
        control.cells = cells
        control.hover = control:GetNamedChild("Hover")
    end
    local c = data.color or COLOR_NORMAL
    for i = 1, NUM_COLS do
        cells[i]:SetText(data.cells[i] or "")
        cells[i]:SetColor(c[1], c[2], c[3], 1)
    end
    control.tip = data.tip
    if data.entry and data.tip then control.tip = data.tip .. "\n\nClick for the full report." end
    control.entryName = data.entry
    control:SetHandler("OnMouseUp", function(ctrl, button, upInside)
        if upInside and button == MOUSE_BUTTON_INDEX_LEFT and ctrl.entryName then
            ZO_Tooltips_HideTextTooltip()
            PW:ShowDetail(ctrl.entryName)
        end
    end)
    -- Optional popup for the last column (used by the Load Screens tab)
    local c8 = cells[8]
    c8.tip2 = data.tip2
    c8:SetMouseEnabled(data.tip2 ~= nil)
    if data.tip2 then
        c8:SetHandler("OnMouseEnter", function(ctrl)
            if control.hover then control.hover:SetAlpha(0.08) end
            ZO_Tooltips_ShowTextTooltip(ctrl, TOP, ctrl.tip2)
        end)
        c8:SetHandler("OnMouseExit", function()
            if control.hover then control.hover:SetAlpha(0) end
            ZO_Tooltips_HideTextTooltip()
        end)
    else
        c8:SetHandler("OnMouseEnter", nil)
        c8:SetHandler("OnMouseExit", nil)
    end
    control:SetHandler("OnMouseEnter", function(ctrl)
        if ctrl.hover then ctrl.hover:SetAlpha(0.08) end
        if ctrl.tip and ctrl.tip ~= "" then ZO_Tooltips_ShowTextTooltip(ctrl, TOP, ctrl.tip) end
    end)
    control:SetHandler("OnMouseExit", function(ctrl)
        if ctrl.hover then ctrl.hover:SetAlpha(0) end
        ZO_Tooltips_HideTextTooltip()
    end)
end

function PW:RefreshUI()
    local w = self.window
    if not w or w:IsHidden() then return end
    if self.detail and not self.detail:IsHidden() then return end   -- full report open: leave it alone

    local rep = self:BuildReport()
    self.lastReport = rep

    -- Summary lines: simple or advanced
    local lines
    if self.simpleMode then
        lines = self:SimpleSummaryLines()
    else
        lines = self:SummaryLines()
    end
    self.sum1:SetText(lines[1] or "")
    self.sum2:SetText(lines[2] or "")
    self.sum3:SetText(lines[3] or "")

    -- Pick correct headers for current mode
    local tab = TABS[self.tab]
    local hdrs = self.simpleMode and tab.simpleHeaders or tab.headers
    for i = 1, NUM_COLS do self.headers[i]:SetText(hdrs[i] or "") end

    for i, btn in ipairs(self.tabButtons) do
        btn:SetText((i == self.tab and "> " or "") .. TABS[i].name)
    end
    self.btnProfiling:SetText("Profiling: " .. (self.profiling and "ON" or "OFF"))
    self.btnMode:SetText(self.simpleMode and "Advanced" or "Simple")
    local clearBtn = w:GetNamedChild("BtnClear")
    if clearBtn then clearBtn:SetHidden(self.tab ~= 2) end   -- only on the Load Screens tab

    local list = self.list
    ZO_ScrollList_Clear(list)
    local dataList = ZO_ScrollList_GetDataList(list)
    for _, row in ipairs(BUILDERS[self.tab](rep)) do
        dataList[#dataList + 1] = ZO_ScrollList_CreateDataEntry(ROW_TYPE, row)
    end
    ZO_ScrollList_Commit(list)
end

function PW:SetTab(n)
    self:HideDetail()
    self.tab = n
    self:RefreshUI()
end

function PW:ToggleMode()
    self.simpleMode = not self.simpleMode
    if self.sv then self.sv.simpleMode = self.simpleMode end
    self:RefreshUI()
end

-- ---------------------------------------------------------------------------
-- Full report for one add-on (opens when you click a row)
-- ---------------------------------------------------------------------------
local DETAIL_TYPE = 1
local DETAIL_COLORS = { warn = COLOR_WARN, bad = COLOR_BAD, good = COLOR_GOOD }

local function setupDetailRow(control, data)
    local k, v = control:GetNamedChild("K"), control:GetNamedChild("V")
    if data.head then
        k:SetWidth(1000)
        k:SetText(data.head)
        k:SetFont("ZoFontGameBold")
        k:SetColor(0.77, 0.76, 0.62, 1)
        v:SetText("")
    else
        k:SetWidth(330)
        k:SetFont("ZoFontGame")
        k:SetColor(0.70, 0.70, 0.70, 1)
        local c = DETAIL_COLORS[data.color] or COLOR_NORMAL
        k:SetText(data.k or "")
        v:SetText(data.v or "")
        v:SetColor(c[1], c[2], c[3], 1)
    end
end

function PW:ShowDetail(name)
    if not self.detail then return end
    local d = self:BuildDetail(name)
    if not d then return end
    self.detailName = name
    self.detailTitle:SetText(d.title)
    self.detailSub:SetText(string.format("Full report  |  rank #%d of %d  |  score %s  |  snapshot taken just now (reopen to update)",
        d.rank, d.total, f0(d.e.score)))
    local list = self.detailList
    ZO_ScrollList_Clear(list)
    local dataList = ZO_ScrollList_GetDataList(list)
    for _, row in ipairs(d.rows) do
        dataList[#dataList + 1] = ZO_ScrollList_CreateDataEntry(DETAIL_TYPE, row)
    end
    ZO_ScrollList_Commit(list)
    ZO_ScrollList_ResetToTop(list)
    self:SetTableHidden(true)
    self.detail:SetHidden(false)
end

-- The table underneath is hidden while the full report is open, so nothing shows through
function PW:SetTableHidden(hide)
    if self.list then self.list:SetHidden(hide) end
    for i = 1, NUM_COLS do
        if self.headers[i] then self.headers[i]:SetHidden(hide) end
    end
end

function PW:HideDetail()
    if self.detail and not self.detail:IsHidden() then
        self.detail:SetHidden(true)
        self.detailName = nil
        self:SetTableHidden(false)
        self:RefreshUI()
    end
end

function PW:Show()
    if not self.window then return end
    self.window:SetHidden(false)
    self:RefreshUI()
    self.rawUpdate("PerfWatch_UI", REFRESH_MS, function() PW:RefreshUI() end)
end

function PW:Hide()
    if not self.window then return end
    self:HideDetail()
    self.window:SetHidden(true)
    self.rawUnregisterUpdate("PerfWatch_UI")
    ZO_Tooltips_HideTextTooltip()
end

function PW:Toggle()
    if self.window and self.window:IsHidden() then self:Show() else self:Hide() end
end

function PW:InitUI()
    local w = PerfWatchWindow
    if not w then return end
    self.window = w
    self.tab = 1
    self.sum1, self.sum2, self.sum3 = w:GetNamedChild("Sum1"), w:GetNamedChild("Sum2"), w:GetNamedChild("Sum3")
    self.headers, self.tabButtons = {}, {}
    for i = 1, NUM_COLS do self.headers[i] = w:GetNamedChild("H" .. i) end
    for i = 1, #TABS do
        local btn = w:GetNamedChild("Tab" .. i)
        self.tabButtons[i] = btn
        btn:SetHandler("OnClicked", function() PW:SetTab(i) end)
    end
    self.list = w:GetNamedChild("List")
    ZO_ScrollList_AddDataType(self.list, ROW_TYPE, "PerfWatchRow", ROW_H, setupRow)

    -- Backgrounds set with plain numbers (r, g, b, alpha) so they are solid enough to read
    local bg = w:GetNamedChild("BG")
    if bg then bg:SetCenterColor(0.06, 0.07, 0.09, 0.94); bg:SetEdgeColor(0.30, 0.30, 0.30, 1) end

    -- Detail screen
    self.detail = w:GetNamedChild("Detail")
    local dbg = self.detail:GetNamedChild("BG")
    if dbg then dbg:SetCenterColor(0.04, 0.05, 0.07, 1); dbg:SetEdgeColor(0.48, 0.48, 0.48, 1) end
    self.detailTitle = self.detail:GetNamedChild("Title")
    self.detailSub = self.detail:GetNamedChild("Sub")
    self.detailList = self.detail:GetNamedChild("List")
    ZO_ScrollList_AddDataType(self.detailList, DETAIL_TYPE, "PerfWatchDetailRow", ROW_H, setupDetailRow)
    self.detail:GetNamedChild("Close"):SetHandler("OnClicked", function() PW:HideDetail() end)

    w:GetNamedChild("Close"):SetHandler("OnClicked", function() PW:Hide() end)
    w:GetNamedChild("BtnRefresh"):SetHandler("OnClicked", function() PW:RefreshAddons(); PW:RefreshUI() end)
    self.btnProfiling = w:GetNamedChild("BtnProfiling")
    self.btnProfiling:SetHandler("OnClicked", function()
        PW.profiling = not PW.profiling
        if PW.sv then PW.sv.profiling = PW.profiling end
        PW:RefreshUI()
    end)
    w:GetNamedChild("BtnScan"):SetHandler("OnClicked", function()
        pcall(PW.ScanSavedData, PW)
        PW:RefreshUI()
    end)
    local clearBtn = w:GetNamedChild("BtnClear")
    local armed = false
    clearBtn:SetHandler("OnClicked", function(ctrl)
        if not armed then
            armed = true
            ctrl:SetText("Click again to confirm")
            zo_callLater(function() armed = false; ctrl:SetText("Clear load history") end, 4000)
        else
            armed = false
            ctrl:SetText("Clear load history")
            PW:ClearHistory()
            PW:RefreshUI()
        end
    end)
    w:GetNamedChild("BtnReset"):SetHandler("OnClicked", function() PW:Reset(); PW:RefreshUI() end)

    -- Simple/Advanced mode toggle button
    self.btnMode = w:GetNamedChild("BtnMode")
    if self.btnMode then
        self.btnMode:SetHandler("OnClicked", function() PW:ToggleMode() end)
    end

    -- Button tooltips
    for key, text in pairs(BUTTON_TIPS) do
        local btn = w:GetNamedChild(key)
        if btn then
            local below = key:find("^Tab") or key == "BtnMode"
            btn:SetHandler("OnMouseEnter", function(ctrl)
                ZO_Tooltips_ShowTextTooltip(ctrl, below and BOTTOM or TOP, text)
            end)
            btn:SetHandler("OnMouseExit", function() ZO_Tooltips_HideTextTooltip() end)
        end
    end

    -- Header tooltips: show helpful text when hovering column headers
    for i = 1, NUM_COLS do
        local hdr = self.headers[i]
        if hdr then
            hdr:SetHandler("OnMouseEnter", function(ctrl)
                local tipKey = self.tab
                if self.simpleMode and self.tab == 1 then tipKey = 101 end
                local tips = PW.HEADER_TIPS[tipKey]
                if tips and tips[i] and tips[i] ~= "" then
                    ZO_Tooltips_ShowTextTooltip(ctrl, BOTTOM, tips[i])
                end
            end)
            hdr:SetHandler("OnMouseExit", function()
                ZO_Tooltips_HideTextTooltip()
            end)
        end
    end
end

-- ---------------------------------------------------------------------------
-- Slash commands
-- ---------------------------------------------------------------------------
local HELP = {
    "/perfwatch            - open / close the window",
    "/perfwatch top [n]    - top offenders in chat",
    "/perfwatch loads [n]  - recent load-screen times",
    "/perfwatch addons     - installed vs enabled add-ons, and any not loaded",
    "/perfwatch last       - top offenders from the previous session",
    "/perfwatch scan       - re-estimate saved-variable sizes",
    "/perfwatch mode       - toggle between Simple and Advanced display",
    "/perfwatch profile on|off - turn handler timing on/off (off = zero overhead)",
    "/perfwatch announce on|off - print every load-screen time in chat",
    "/perfwatch reset      - clear this session's counters",
}

function PW:Command(arg)
    local cmd, rest = (arg or ""):match("^%s*(%S*)%s*(.-)%s*$")
    cmd = cmd:lower()
    if cmd == "" or cmd == "show" or cmd == "window" then
        self:Toggle()
    elseif cmd == "top" then
        self:PrintTop(tonumber(rest) or 8)
    elseif cmd == "loads" or cmd == "load" then
        self:PrintLoads(tonumber(rest) or 10)
    elseif cmd == "addons" then
        self:PrintAddons()
    elseif cmd == "last" then
        self:PrintLast(tonumber(rest) or 8)
    elseif cmd == "scan" then
        pcall(self.ScanSavedData, self)
        self:Say("Saved-data estimate refreshed" .. (self.svTruncated and " (some tables were too large to fully count)." or "."))
    elseif cmd == "mode" then
        self:ToggleMode()
        self:Say("Display mode: " .. (self.simpleMode and "Simple (beginner-friendly)" or "Advanced (detailed stats)"))
    elseif cmd == "profile" or cmd == "profiling" then
        if rest == "on" or rest == "off" then
            self.profiling = (rest == "on")
            if self.sv then self.sv.profiling = self.profiling end
        end
        self:Say("Handler profiling is " .. (self.profiling and "ON" or "OFF") .. ".")
    elseif cmd == "announce" then
        if self.sv and (rest == "on" or rest == "off") then self.sv.announce = (rest == "on") end
        self:Say("Load-screen announcements are " .. ((self.sv and self.sv.announce) and "ON" or "OFF") .. ".")
    elseif cmd == "reset" then
        self:Reset()
        self:Say("Session counters cleared.")
    else
        for _, l in ipairs(HELP) do self:Say(l) end
    end
end

function PW:InitCommands()
    SLASH_COMMANDS["/perfwatch"] = function(arg) PW:Command(arg) end
    if not SLASH_COMMANDS["/pw"] then
        SLASH_COMMANDS["/pw"] = function(arg) PW:Command(arg) end
    end
end
