-- QR codes window: shows the last result as QR codes to scan with a phone.
-- The only way to get data out of the game on console, where add-ons can't
-- write files and there's no clipboard.
--
-- The whole result becomes ONE file (CSV or JSON). A small result fits in one
-- code that any camera app reads. A bigger one is compressed (DEFLATE) and,
-- since one QR code holds at most a few KB, carried by several codes;
-- ESQL/tools/qr_receiver.html (open it on the phone) scans them in any order,
-- joins and unpacks them, and saves the single .csv or .json file.

local E = ESQL
local UI = E.UI
local QR = LibESQL.QR
local format, floor, min, max = string.format, math.floor, math.min, math.max

local Q = {}
UI.QRCodes = Q

-- biggest code version per size setting: bigger codes hold more but need a
-- steadier phone. Bytes are for error correction M.
Q.SIZES = {
    { key = "easy", label = "Easy to scan", version = 12 },   -- 65x65 modules, ~287 bytes
    { key = "normal", label = "Normal", version = 20 },       -- 97x97, ~666 bytes
    { key = "dense", label = "Dense", version = 25 },         -- 117x117, ~997 bytes
    { key = "max", label = "Very dense", version = 30 },      -- 137x137, ~1370 bytes
}
Q.FORMATS = {
    { key = "csv", label = "CSV" },
    { key = "json", label = "JSON" },
}
Q.SPEEDS = { 0, 1500, 2500, 4000 }   -- auto-advance, ms (0 = off)
Q.LEVEL = "M"

local function sv()
    E.sv.qr = E.sv.qr or {}
    return E.sv.qr
end

local function find(list, key)
    for i, x in ipairs(list) do if x.key == key then return x, i end end
    return list[1], 1
end

function Q.Format() return find(Q.FORMATS, sv().format or "csv") end
function Q.Size() return find(Q.SIZES, sv().size or "normal") end
function Q.Speed()
    local s = sv().speed
    if s == nil then s = E.isConsole and 2500 or 0 end
    return s
end

-- the text of the file
function Q.BuildText(res, fmt)
    local name = UI.ExportTableName and UI.ExportTableName(res) or "esql_export"
    if fmt == "json" then
        return LibESQL.ToJSON(res, { clean = true, name = name }), name
    end
    return LibESQL.ToCSV(res, { clean = true }), name
end

local function kb(n)
    if n < 1024 then return format("%d bytes", n) end
    return format("%.1f KB", n / 1024)
end

-- Build the file and its codes for the last result, in the background (big
-- results take a moment to compress). onReady() runs when done.
function Q.Prepare(onReady)
    local res = UI.result
    if not res then return false end
    local fmt, size = Q.Format().key, Q.Size()
    Q.parts, Q.codes = nil, {}
    Q.source, Q.sourceFormat, Q.sourceSize = res, fmt, size.key
    Q.preparing = true
    Q.index = 1
    if Q.info then
        Q.info:SetText(format("Preparing %d rows...", #res.rows))
        Q.ClearSquare()
    end
    local function build()
        local text, name = Q.BuildText(res, fmt)
        local parts, info = QR.Split(text, {
            level = Q.LEVEL, maxVersion = size.version, format = fmt, name = name, compress = true,
        })
        return { parts = parts, info = info, name = name }
    end
    local function done(ok, out)
        if Q.source ~= res or Q.sourceFormat ~= fmt or Q.sourceSize ~= size.key then return end -- superseded
        Q.preparing = false
        if not ok or type(out) ~= "table" then
            E.Print("|cFF6666QR:|r %s", tostring(out))
            return
        end
        Q.parts, Q.split, Q.fileName = out.parts, out.info, out.name
        if onReady then onReady() end
    end
    E.RunAsync(build, done, "qr")
    return true
end

function Q.Code(i)
    local c = Q.codes[i]
    if not c then
        local err
        c, err = QR.Encode(Q.parts[i], { level = Q.LEVEL, maxVersion = 40 })
        if not c then E.Print("|cFF6666QR:|r %s", tostring(err)) return nil end
        Q.codes[i] = c
    end
    return c
end

---------------------------------------------------------------------------
-- window

local function H() return UI.H end

local function build()
    UI.Create()   -- sizes and helpers
    local h = H()
    local S = h.S
    local WM = WINDOW_MANAGER
    local w = WM:CreateTopLevelWindow(h.N("QR"))
    local rh = GuiRoot:GetHeight()
    local rw = GuiRoot:GetWidth()
    local side = floor(min(rh * 0.68, rw * 0.6))              -- the white square
    local width = max(side + S.pad * 2, S.buttonFont * 34)
    local height = side + S.pad * 3 + S.buttonH * 3 + S.statusFont * 2 + 24
    w:SetDimensions(width, height)
    w:ClearAnchors()
    if E.isConsole then
        -- the settings panel covers the left of the screen
        w:SetAnchor(RIGHT, GuiRoot, RIGHT, -floor(rw * 0.04), 0)
    else
        w:SetAnchor(CENTER, GuiRoot, CENTER, 0, 0)
    end
    w:SetMovable(true); w:SetMouseEnabled(true); w:SetClampedToScreen(true)
    h.stack(w, "dialog")
    local bg = h.solid(w, "QRBG", 0.03, 0.03, 0.05, 0.97)
    bg:SetAnchorFill(w)

    local title = h.label(w, "QRTitle", S.headFont, true, "QR codes: save the result to your phone")
    title:SetAnchor(TOPLEFT, w, TOPLEFT, S.pad, S.pad * 0.6)
    local close = h.button(w, "QRClose", "Close", S.buttonFont * 5, function() Q.Hide() end)
    close:SetAnchor(TOPRIGHT, w, TOPRIGHT, -S.pad * 0.6, S.pad * 0.6)

    local info = h.label(w, "QRInfo", S.statusFont, false, "")
    info:SetAnchor(TOPLEFT, w, TOPLEFT, S.pad, S.buttonH + S.pad)
    info:SetAnchor(TOPRIGHT, w, TOPRIGHT, -S.pad, S.buttonH + S.pad)
    info:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
    info:SetColor(0.85, 0.9, 0.95, 1)
    Q.info = info

    local top = S.buttonH + S.pad + S.statusFont + 10
    local square = h.solid(w, "QRSquare", 1, 1, 1, 1)
    square:SetDimensions(side, side)
    square:SetAnchor(TOP, w, TOP, 0, top)
    Q.square, Q.side = square, side
    Q.tex = {}

    -- controls
    local y = top + side + 10
    local bw = floor((width - S.pad * 2 - 8 * 4) / 5)
    local function ctl(name, fn)
        return h.button(w, "QR" .. name, "", bw, fn)
    end
    local prev = ctl("Prev", function() Q.Step(-1) end)
    local nextB = ctl("Next", function() Q.Step(1) end)
    local auto = ctl("Auto", function() Q.CycleSpeed() end)
    local fmt = ctl("Format", function() Q.CycleFormat() end)
    local size = ctl("Size", function() Q.CycleSize() end)
    local x = S.pad
    for _, b in ipairs({ prev, nextB, auto, fmt, size }) do
        b:SetAnchor(TOPLEFT, w, TOPLEFT, x, y)
        x = x + bw + 8
    end
    prev.label:SetText("< Prev")
    nextB.label:SetText("Next >")
    Q.autoBtn, Q.formatBtn, Q.sizeBtn = auto, fmt, size

    local hint = h.label(w, "QRHint", S.statusFont, false, "")
    hint:SetAnchor(TOPLEFT, w, TOPLEFT, S.pad, y + S.buttonH + 8)
    hint:SetAnchor(TOPRIGHT, w, TOPRIGHT, -S.pad, y + S.buttonH + 8)
    hint:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
    hint:SetMaxLineCount(2)
    hint:SetColor(0.7, 0.76, 0.82, 1)
    Q.hint = hint

    UI.qrWin = w
    return w
end

function Q.ClearSquare()
    for _, t in ipairs(Q.tex or {}) do t:SetHidden(true) end
end

-- draw one code: white square, dark rectangles, 4-module quiet zone
function Q.Draw(code)
    local square, side = Q.square, Q.side
    local modules = code.size + 8
    -- whole pixels per module, so every module is the same size on screen
    local scale = (GetUIGlobalScale and GetUIGlobalScale()) or 1
    if not scale or scale <= 0 then scale = 1 end
    local px = max(1, floor(side * scale / modules))
    local m = px / scale
    local offset = (side - m * modules) / 2 + 4 * m
    local rects = QR.Rects(code)
    local WM = WINDOW_MANAGER
    for i, r in ipairs(rects) do
        local t = Q.tex[i]
        if not t then
            t = WM:CreateControl(H().N("QRT" .. i), square, CT_TEXTURE)
            t:SetColor(0, 0, 0, 1)
            Q.tex[i] = t
        end
        t:ClearAnchors()
        t:SetAnchor(TOPLEFT, square, TOPLEFT, offset + r.x * m, offset + r.y * m)
        t:SetDimensions(r.w * m, r.h * m)
        t:SetHidden(false)
    end
    for i = #rects + 1, #Q.tex do Q.tex[i]:SetHidden(true) end
end

local function speedText(ms)
    if ms == 0 then return "Auto: off" end
    return format("Auto: %gs", ms / 1000)
end

local function updateButtons()
    if not Q.autoBtn then return end
    Q.autoBtn.label:SetText(speedText(Q.Speed()))
    Q.formatBtn.label:SetText("Format: " .. Q.Format().label)
    Q.sizeBtn.label:SetText(Q.Size().label)
end

-- "abilities.csv (1,204 rows, 210.4 KB)"
function Q.FileText()
    local split = Q.split or {}
    return format("%s.%s (%d rows, %s)", Q.fileName or "esql", Q.sourceFormat or "csv",
        Q.source and #Q.source.rows or 0, kb(split.bytes or 0))
end

function Q.Show(i)
    updateButtons()
    if not Q.parts then return end
    i = ((i or Q.index or 1) - 1) % #Q.parts + 1
    Q.index = i
    local code = Q.Code(i)
    if not code then return end
    Q.Draw(code)
    local total = #Q.parts
    local split = Q.split or {}
    if total == 1 and not split.compressed then
        Q.info:SetText(format("|c4FC3F7One file:|r %s in one code", Q.FileText()))
        Q.hint:SetText("Scan it with your phone's camera app, or with ESQL/tools/qr_receiver.html to save it as a file.")
    else
        Q.info:SetText(format("|c4FC3F7One file:|r %s, packed to %s.  |c4FC3F7Code %d of %d|r",
            Q.FileText(), kb(split.packedBytes or 0), i, total))
        local secs = Q.Speed() > 0 and total > 1 and floor(total * Q.Speed() / 1000 + 0.5) or nil
        Q.hint:SetText(format("Scan with ESQL/tools/qr_receiver.html on your phone: it joins the %d codes, in any order, into one .%s file.%s",
            total, Q.sourceFormat or "csv",
            secs and format(" One pass takes about %d s.", secs) or (total > 1 and " Use Next, or turn on Auto." or "")))
    end
    if E.Console and E.Console.Refresh then E.Console.Refresh() end
end

function Q.Step(d)
    if not Q.parts then return end
    Q.Show((Q.index or 1) + d)
    Q.RestartTimer()   -- a manual step gives the new code a full interval
end

function Q.RestartTimer()
    EVENT_MANAGER:UnregisterForUpdate("ESQL_QR")
    local ms = Q.Speed()
    if ms > 0 and Q.parts and #Q.parts > 1 and UI.qrWin and not UI.qrWin:IsHidden() then
        EVENT_MANAGER:RegisterForUpdate("ESQL_QR", ms, function() Q.Show((Q.index or 1) + 1) end)
    end
end

function Q.SetSpeed(ms)
    sv().speed = ms
    Q.RestartTimer()
    updateButtons()
    if Q.parts and Q.info then Q.Show(Q.index) end
end

function Q.CycleSpeed()
    local cur, nextMs = Q.Speed(), Q.SPEEDS[1]
    for i, s in ipairs(Q.SPEEDS) do
        if s == cur then nextMs = Q.SPEEDS[i % #Q.SPEEDS + 1] end
    end
    Q.SetSpeed(nextMs)
end

local function onReady()
    if UI.qrWin and not UI.qrWin:IsHidden() then
        Q.Show(1)
        Q.RestartTimer()
        if #Q.parts > 1 then
            E.Print("QR export: %s, packed into %d codes. Scan them with ESQL/tools/qr_receiver.html to get one file.",
                Q.FileText(), #Q.parts)
        end
    end
end

local function reprepare()
    updateButtons()
    if UI.qrWin and not UI.qrWin:IsHidden() then
        EVENT_MANAGER:UnregisterForUpdate("ESQL_QR")
        Q.Prepare(onReady)
    end
end

function Q.SetFormat(key) sv().format = key; reprepare() end
function Q.SetSize(key) sv().size = key; reprepare() end

function Q.CycleFormat()
    local _, i = Q.Format()
    Q.SetFormat(Q.FORMATS[i % #Q.FORMATS + 1].key)
end

function Q.CycleSize()
    local _, i = Q.Size()
    Q.SetSize(Q.SIZES[i % #Q.SIZES + 1].key)
end

-- open the window for the last result (rebuilt if the result or settings changed)
function UI.ShowQR()
    if not UI.result then E.Print("Run a query first."); return false end
    if not UI.qrWin then build() end
    UI.H.raise(UI.qrWin)
    updateButtons()
    if Q.source ~= UI.result or Q.sourceFormat ~= Q.Format().key or Q.sourceSize ~= Q.Size().key then
        Q.Prepare(onReady)
    elseif Q.parts then
        Q.Show(Q.index)
        Q.RestartTimer()
    end
    return true
end

function Q.Hide()
    EVENT_MANAGER:UnregisterForUpdate("ESQL_QR")
    if UI.qrWin then UI.qrWin:SetHidden(true) end
    if E.Console and E.Console.Refresh then E.Console.Refresh() end
end
UI.HideQR = Q.Hide

function UI.ToggleQR()
    if UI.qrWin and not UI.qrWin:IsHidden() then Q.Hide() else UI.ShowQR() end
end

function Q.IsShown() return UI.qrWin ~= nil and not UI.qrWin:IsHidden() end

-- text size changed: the window is rebuilt next time
function UI.QRReset()
    if not UI.qrWin then return end
    Q.Hide()
    UI.qrWin, Q.square, Q.tex, Q.info = nil, nil, {}, nil
    Q.autoBtn, Q.formatBtn, Q.sizeBtn = nil, nil, nil
end

-- status line for the console panel
function Q.Status()
    if not Q.IsShown() then return "Shows the last result as one CSV or JSON file, carried by QR codes, to scan with a phone." end
    if Q.preparing or not Q.parts then return "Preparing..." end
    return format("%s: code %d of %d (%s). %s", Q.FileText(), Q.index or 1, #Q.parts, Q.Size().label, speedText(Q.Speed()))
end
