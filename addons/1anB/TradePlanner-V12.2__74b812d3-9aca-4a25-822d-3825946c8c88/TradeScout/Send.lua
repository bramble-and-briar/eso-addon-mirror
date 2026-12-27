-- Carries the queue to the home server: each chunk is one web address the console's browser opens.
-- The player closes the browser after each one. Lines stay queued until a browser has opened on them.
TradeScout = TradeScout or {}
local TS = TradeScout
local Send = {}
TS.Send = Send

local MAX_URL = 7900 -- about 8,191 opens; leave room
local OPEN_TIMEOUT = 10000
local ALPHABET = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_"
local EVENTS = "TradeScoutBrowser"
local KEEP_SALES = 300
local job = nil

local function Encode(bytes, count)
    local out, n = {}, 0
    for i = 1, count, 3 do
        local a, b, c = bytes[i], i + 1 <= count and bytes[i + 1] or 0, i + 2 <= count and bytes[i + 2] or 0
        local v = a * 65536 + b * 256 + c
        for k = 1, math.min(4, count - i + 2) do
            local at = math.floor(v / 64 ^ (4 - k)) % 64 + 1
            n = n + 1
            out[n] = string.sub(ALPHABET, at, at)
        end
    end
    return table.concat(out)
end
Send.Encode = Encode

function Send.Running() return job ~= nil end

function Send.Base()
    local url = TS.sv.url
    if not string.find(url, "^https?://") then url = "http://" .. url end
    return (string.gsub(url, "/+$", ""))
end

---Lines as web addresses. Returns nil when a line cannot be packed.
function Send.Urls(lines)
    local text = string.format("H|1|%s|%d|%s\n", TS.Clean(GetWorldName()), GetTimeStamp(), TS.version) .. table.concat(lines, "\n") .. "\n"
    local chunks, start = {}, 1
    local prefix = Send.Base() .. "/u?k=" .. TS.sv.key
    local room = math.floor((MAX_URL - #prefix - 16) * 3 / 4)
    while start <= #text do
        local bytes, count, nextStart = TS.Deflate.Pack(text, start, room)
        if not bytes then return nil end
        chunks[#chunks + 1] = Encode(bytes, count)
        start = nextStart
    end
    TS.Deflate.Release()
    local urls = {}
    for i = 1, #chunks do urls[i] = string.format("%s&n=%d.%d&z=%s", prefix, i, #chunks, chunks[i]) end
    return urls
end

local function Newest(list, most)
    local out = {}
    for i = math.max(1, #list - most + 1), #list do out[#out + 1] = list[i] end
    return out
end

---Whether a send is under way and its browser not up yet: the scan button waits for that.
function Send.Busy()
    return Send.preparing or job ~= nil and not job.opened and GetGameTimeMilliseconds() - job.asked < OPEN_TIMEOUT
end

local function Finish(ok, text)
    EVENT_MANAGER:UnregisterForEvent(EVENTS, EVENT_WEB_BROWSER_OPENED)
    EVENT_MANAGER:UnregisterForEvent(EVENTS, EVENT_WEB_BROWSER_CLOSED)
    local done = job
    job = nil
    if ok and not done.again then
        -- lines queued while the browser was up stay for next time
        local rest = {}
        for i = #done.lines + 1, #TS.sv.outbox do rest[#rest + 1] = TS.sv.outbox[i] end
        TS.sv.outbox = rest
        -- the add-on can't see whether the page loaded, so the last lines are kept for /scout resend.
        -- Prices and sales are kept apart, so a pile of sales never pushes out a scan.
        local scans, sold = {}, {}
        for _, list in ipairs({ TS.sv.sent, TS.sv.sentSales, done.lines }) do
            for _, line in ipairs(list) do
                local into = string.find(line, "^[ETD]|") and sold or scans
                into[#into + 1] = line
            end
        end
        TS.sv.sent, TS.sv.sentSales = Newest(scans, TS.MAX_OUTBOX), Newest(sold, KEEP_SALES)
        TS.Sales.MarkSent(done.sales)
    end
    TS.Show(text, 8)
    if done.after then
        if not ok then TS.Say(text) end
        done.after()
    end
end

local function Open()
    local at, mine = job.at, job
    job.opened, job.asked = false, GetGameTimeMilliseconds()
    TS.Show(string.format("Sending %d of %d. Close the browser when it has loaded.", at, #job.urls))
    RequestOpenUnsafeURL(job.urls[at])
    zo_callLater(TS.Guard(function()
        if job == mine and job.at == at and not job.opened then
            Finish(false, "The browser did not open. Nothing was lost; try /scout send.")
        end
    end), OPEN_TIMEOUT)
end

---Send what is queued, or with again also the lines kept from earlier sends. after: what to do once the last page is closed, or none came.
function Send.Start(again, after)
    if Send.preparing then return TS.Say("Still gathering. Give it a moment.") end
    -- asking again while a send is open means its browser never reported back: start over, nothing is lost
    if job then job.after = nil end
    if job then Finish(false, "Starting the send again.") end
    if TS.sv.url == "" or TS.sv.key == "" then return TS.Say("Set your server first: /scout link <address> <key>") end
    if again then return Send.Go(true, {}, after) end
    Send.preparing = true
    TS.Show("Gathering your guilds' sales.")
    TS.Sales.Collect(function(sales)
        Send.preparing = false
        Send.Go(false, sales, after)
    end)
end

function Send.Go(again, sales, after)
    local lines = {}
    if not again then TS.Guard(TS.Leads.Queue)() end
    for _, list in ipairs(again and { TS.sv.sent, TS.sv.sentSales, TS.sv.outbox } or { TS.sv.outbox }) do
        for _, line in ipairs(list) do lines[#lines + 1] = line end
    end
    if #lines == 0 then
        TS.Say("Nothing to send yet. Scan a trader first.")
        return TS.Show("Nothing to send yet. Scan a trader first.", 5)
    end
    local urls = Send.Urls(lines)
    if not urls then
        TS.Say("Could not pack the data.")
        TS.Show("Could not pack the data.", 8)
        return after and after()
    end
    job = { urls = urls, at = 1, lines = lines, again = again, sales = sales, after = after }
    EVENT_MANAGER:RegisterForEvent(EVENTS, EVENT_WEB_BROWSER_OPENED, TS.Guard(function() if job then job.opened = true end end))
    EVENT_MANAGER:RegisterForEvent(EVENTS, EVENT_WEB_BROWSER_CLOSED, TS.Guard(function()
        -- a close right after asking belongs to an earlier page
        if not job or not (job.opened or GetGameTimeMilliseconds() - job.asked > 1000) then return end
        if job.at == #job.urls then return Finish(true, "Sent. If the page did not load, nothing is lost: use /scout resend once it can.") end
        job.at = job.at + 1
        job.opened = false
        local mine = job
        zo_callLater(TS.Guard(function() if job == mine then Open() end end), 700)
    end))
    Open()
end

---Open a small page on the server that says ok: shows whether this console can reach it, and sends nothing.
function Send.Test()
    if TS.sv.url == "" then return TS.Say("Set your server first: /scout link <address> <key>") end
    RequestOpenUnsafeURL(Send.Base() .. "/health")
end
