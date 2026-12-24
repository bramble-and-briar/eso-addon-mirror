-- Shared state, the message line on screen, and the guard every callback runs in.
TradeScout = TradeScout or {}
local TS = TradeScout

TS.name = "TradeScout"
TS.version = "0.5.0"
TS.MAX_LINE = 1800       -- the console saves no string of 2,000 bytes or more
TS.MAX_OUTBOX = 600      -- lines waiting to be sent
TS.HISTORY_DAYS = 14

TS.defaults = {
    url = "", key = "", scanOnOpen = false, autoSend = true, askSales = true, tsc = false,
    outbox = {}, sent = {}, sentSales = {}, days = {}, soldSent = {}, salesSince = {}, best = {}, maps = {}, spots = {},
}

---Run fn; a fault in it is shown and goes no further into the game's own code.
function TS.Guard(fn)
    return function(...)
        local ok, err = pcall(fn, ...)
        if not ok then
            TS.lastError = tostring(err)
            pcall(TS.Show, "Error: " .. string.sub(TS.lastError, 1, 160))
        end
    end
end

---Text safe to put in a line of the wire format.
function TS.Clean(s)
    return (string.gsub(tostring(s or ""), "[|;%c]", " "))
end

function TS.Say(text)
    if CHAT_ROUTER then CHAT_ROUTER:AddSystemMessage("[Trade Scout] " .. text) end
end

---Show text at the top of the screen; it leaves by itself after some seconds when seconds is given.
function TS.Show(text, seconds)
    if not TS.label then
        local window = WINDOW_MANAGER:CreateTopLevelWindow("TradeScoutWindow")
        window:SetDimensions(760, 420)
        window:SetAnchor(TOPRIGHT, GuiRoot, TOPRIGHT, -90, 70)
        window:SetDrawTier(DT_HIGH)
        window:SetMouseEnabled(false)
        local back = WINDOW_MANAGER:CreateControl("TradeScoutWindowBack", window, CT_BACKDROP)
        back:SetCenterColor(0.05, 0.02, 0.06, 0.88)
        back:SetEdgeColor(0.42, 0.23, 0.39, 1)
        back:SetEdgeTexture("", 1, 1, 2)
        local label = WINDOW_MANAGER:CreateControl("TradeScoutWindowLabel", window, CT_LABEL)
        label:SetFont("ZoFontGamepad27")
        label:SetWidth(720)
        label:SetAnchor(TOPLEFT, window, TOPLEFT, 20, 14)
        back:SetAnchor(TOPLEFT, label, TOPLEFT, -20, -14)
        back:SetAnchor(BOTTOMRIGHT, label, BOTTOMRIGHT, 20, 14)
        TS.window, TS.label = window, label
    end
    TS.label:SetText(text)
    TS.window:SetHidden(text == "")
    TS.shown = (TS.shown or 0) + 1
    local mine = TS.shown
    if seconds then
        zo_callLater(function() if TS.shown == mine then TS.window:SetHidden(true) end end, seconds * 1000)
    end
end

---Queue one line for the server. The oldest lines go when the queue is full.
function TS.Queue(line)
    local box = TS.sv.outbox
    if #line > TS.MAX_LINE then line = string.sub(line, 1, TS.MAX_LINE) end
    box[#box + 1] = line
    while #box > TS.MAX_OUTBOX do table.remove(box, 1) end
end

---The name a player sees, without the game's grammar marks.
function TS.ItemName(link)
    return TS.Clean(zo_strformat("<<t:1>>", GetItemLinkName(link)))
end

function TS.Lower(s) return string.lower(s) end

function TS.Gold(n)
    n = math.floor(n + 0.5)
    local s = tostring(n)
    if n >= 10000000 then return string.format("%.1fM", n / 1000000) end
    while true do
        local k
        s, k = string.gsub(s, "^(%d+)(%d%d%d)", "%1,%2")
        if k == 0 then return s end
    end
end

---The middle value of a list of numbers.
function TS.Median(list)
    local t = {}
    for i = 1, #list do t[i] = list[i] end
    table.sort(t)
    local n = #t
    if n == 0 then return nil end
    if n % 2 == 1 then return t[(n + 1) / 2] end
    return (t[n / 2] + t[n / 2 + 1]) / 2
end
