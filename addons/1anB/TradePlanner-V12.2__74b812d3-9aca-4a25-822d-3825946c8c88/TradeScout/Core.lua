-- Shared state, the message line on screen, and the guard every callback runs in.
TradeScout = TradeScout or {}
local TS = TradeScout

TS.name = "TradeScout"
TS.version = "0.12.2"
TS.MAX_LINE = 1800       -- the console saves no string of 2,000 bytes or more
TS.MAX_OUTBOX = 600      -- lines waiting to be sent
TS.HISTORY_DAYS = 14

TS.defaults = {
    url = "", key = "", scanOnOpen = false, autoSend = true, askSales = true, quiet = false, tsc = false, leads = false,
    outbox = {}, sent = {}, sentSales = {}, days = {}, soldSent = {}, salesSince = {}, best = {}, maps = {}, spots = {}, seen = {}, scanned = {}, book = {}, sold = {}, said = {},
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

-- Everything that asks the game's server for something goes through here. The game drops a player who sends too much
-- (error 318, "message rate limit") and publishes no number, so this stays far under what a player does by hand:
-- one request at a time across the whole add-on, a gap after each, and ten minutes of silence if the game warns.
local GAP, HUSH, MINUTE = 1500, 600000, 60000
local asks, lastAsk, hushed = {}, nil, nil
TS.net = { all = 0, most = 0, warned = 0 }

---Whether a request may go out now.
function TS.MayAsk()
    local now = GetGameTimeMilliseconds()
    if TS.sv.quiet or hushed and now - hushed < HUSH then return false end
    return not lastAsk or now - lastAsk >= GAP
end

function TS.Hushed() return TS.sv.quiet or hushed ~= nil and GetGameTimeMilliseconds() - hushed < HUSH end

---Note that a request went out.
function TS.Asked(what)
    local now = GetGameTimeMilliseconds()
    lastAsk = now
    local kept = {}
    for _, t in ipairs(asks) do if now - t < MINUTE then kept[#kept + 1] = t end end
    kept[#kept + 1] = now
    asks = kept
    TS.net.all, TS.net.last, TS.net.most = TS.net.all + 1, what, math.max(TS.net.most, #asks)
end

---The game says too much is being sent, by whatever: stop all of ours.
function TS.OnSpamWarning()
    hushed = GetGameTimeMilliseconds()
    TS.net.warned = TS.net.warned + 1
    if TS.Scan.Running() then TS.Scan.Pause("The game warned about too many messages") end
    TS.Say(string.format("The game warned about too many messages. Trade Scout is silent for ten minutes. It had sent %d requests since loading, at most %d in a minute, the last for %s.", TS.net.all, TS.net.most, tostring(TS.net.last)))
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
