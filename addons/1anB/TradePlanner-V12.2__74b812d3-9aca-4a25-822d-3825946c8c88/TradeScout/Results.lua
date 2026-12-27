-- What a finished scan found, in pages: every item with something worth knowing, then the bargains.
-- It lies over the trader window and is turned with the scan button. The game uses L1, R1, L2 and R2 there itself.
TradeScout = TradeScout or {}
local TS = TradeScout
local Results = {}
TS.Results = Results

local KEEP_DAYS, SAME_VISIT = 3 * 86400, 1800
local AGAIN = 600000 -- how long the button offers a finished scan again before it offers a new one
-- a colour cannot stand inside another one, so a green piece ends the grey line and starts it again
local DIM = "|cC9B8C6"
local function Good(text) return "|r|c6FE0D6" .. text .. "|r" .. DIM end
local FEES = 0.08 -- what the game takes from a sale
local window, title, body
local pages, page = nil, 1
local turn = 0

---What earlier scans say about an item now seen at a trader: what it cost here before, and the cheapest elsewhere.
---Kept for three days on this console. Then the new price takes its place.
function Results.Remember(name, trader, unit, now)
    local key = TS.Lower(name)
    local seen = TS.sv.seen[key] or {}
    TS.sv.seen[key] = seen
    local was, low, where, others = nil, nil, nil, 0
    for who, e in pairs(seen) do
        if now - e.t > KEEP_DAYS then
            seen[who] = nil
        elseif who == trader then
            if now - e.t > SAME_VISIT then was = e.u / 100 end
        else
            others = others + 1
            if not low or e.u / 100 < low then low, where = e.u / 100, who end
        end
    end
    if unit then seen[trader] = { u = math.floor(unit * 100 + 0.5), t = now } end
    return was, low, where, others
end

---Drop what is too old to compare with, for items no longer scanned too.
function Results.Prune(now)
    for key, seen in pairs(TS.sv.seen) do
        for who, e in pairs(seen) do if now - e.t > KEEP_DAYS then seen[who] = nil end end
        if next(seen) == nil then TS.sv.seen[key] = nil end
    end
end

local function Pct(x) return math.floor(math.abs(x) * 100 + 0.5) .. "%" end

---What stands out about an item, the most telling first. Only the first line needs days of prices.
function Results.Insights(e)
    local out = {}
    if e.usual then
        local off = e.unit / e.usual - 1
        out[1] = off <= -0.05 and Good(Pct(off) .. " under usual") or off >= 0.05 and Pct(off) .. " over usual" or "about usual"
    end
    if e.low then
        if e.unit < e.low then
            out[#out + 1] = Good(string.format("cheapest of %d traders", e.others + 1))
        elseif e.low <= e.unit * 0.95 then
            out[#out + 1] = "cheaper at " .. (#e.where > 18 and string.gsub(string.sub(e.where, 1, 17), "%s+$", "") .. "." or e.where) .. ": " .. TS.Gold(e.low)
        end
    end
    if e.was and math.abs(e.unit / e.was - 1) >= 0.05 then
        out[#out + 1] = (e.unit < e.was and "down " or "up ") .. Pct(e.unit / e.was - 1) .. " since last time"
    end
    if e.near and e.unit <= e.near * 0.85 then out[#out + 1] = Pct(1 - e.unit / e.near) .. " under the next ones" end
    return out
end

---Listings that should pay after fees. sure: held against days of prices. The others are early looks, only cheap beside what others ask now.
function Results.Bargains(r)
    local out, named = {}, {}
    for _, d in ipairs(r.deals) do
        named[d.name] = true
        out[#out + 1] = { sure = true, name = d.name, stack = d.stack, price = d.price, why = string.format("%s under %s %s", Pct(d.off), d.capped and "what others ask," or "the usual", TS.Gold(d.fair)), gain = (d.fair * (1 - FEES)) * d.stack - d.price }
    end
    for _, e in ipairs(r.log) do
        if e.unit and not named[e.name] then
            local fair, why
            if e.low and e.unit <= e.low * 0.75 then
                fair, why = e.low, string.format("%s under the cheapest of %d other trader%s", Pct(1 - e.unit / e.low), e.others, e.others == 1 and "" or "s")
            elseif e.near and e.count >= 4 and e.unit <= e.near * 0.7 then
                fair, why = e.near, Pct(1 - e.unit / e.near) .. " under the next ones here"
            end
            -- something that usually costs this little is no bargain, whatever the others ask
            if fair and e.usual then fair = math.min(fair, e.usual) end
            -- and it has to be cheap beside the other listings here as well as beside the other traders
            if fair then fair = math.min(fair, e.low or fair, e.near or fair) end
            if fair then out[#out + 1] = { name = e.name, stack = e.stack, price = e.price, why = why, gain = fair * (1 - FEES) * e.stack - e.price } end
        end
    end
    -- a gain under a tenth of the price is gone with the first price cut
    for i = #out, 1, -1 do if out[i].gain < math.max(1, out[i].price * 0.1) then table.remove(out, i) end end
    table.sort(out, function(a, b)
        if a.sure ~= b.sure then return a.sure == true end
        return a.gain > b.gain
    end)
    return out
end

local function Build(r, why, cheapFirst)
    local had, out = {}, {}
    for _, e in ipairs(r.log) do if e.unit then had[#had + 1] = { e = e, says = Results.Insights(e) } end end
    -- what stands out comes first, the rest in the order of the watch list
    for i, h in ipairs(had) do h.i, h.off = i, h.e.usual and h.e.unit / h.e.usual or h.e.low and h.e.unit / h.e.low or 1 end
    table.sort(had, function(a, b)
        local x, y = a.off <= 0.95 and a.off or 1, b.off <= 0.95 and b.off or 1
        if x ~= y then return x < y end
        return a.i < b.i
    end)
    local bargains = Results.Bargains(r)
    local wide = #had <= 20
    local most = wide and 10 or 20
    -- shared out evenly, so no page holds a single line
    local size = math.ceil(math.max(1, #had) / math.ceil(math.max(1, #had) / most))
    local head = string.format("%s\n%s%d of %d items had listings%s|r", r.trader, DIM, #had, #r.log, why and ". " .. why or "")
    for from = 1, math.max(1, #had), size do
        local lines = {}
        for i = from, math.min(#had, from + size - 1) do
            local e, says = had[i].e, had[i].says
            local price = string.format("%s   |cFFFFFF%s each|r", e.name, TS.Gold(e.unit))
            local count = e.count == 1 and "only one listed" or e.count .. " listed"
            if wide then
                lines[#lines + 1] = price .. "\n   " .. DIM .. table.concat({ count, says[1], says[2] }, ", ") .. "|r"
            else
                lines[#lines + 1] = price .. "   " .. DIM .. (says[1] or count) .. "|r"
            end
        end
        out[#out + 1] = { name = "items", head = head, lines = lines }
    end
    for _, line in ipairs(TS.Scan.Missing(r.log)) do table.insert(out[#out].lines, DIM .. line .. "|r") end
    -- this console knows only what it scanned itself, which is too little to promise a gain
    local lines = {}
    for i = 1, math.min(9, #bargains) do
        local b = bargains[i]
        lines[i] = string.format("%d %s for |cFFFFFF%s|r   %s%s each\n   %s|r", b.stack, b.name, TS.Gold(b.price), DIM, TS.Gold(b.price / b.stack), b.why)
    end
    local found = #lines > 0
    if #lines == 0 then lines[1] = DIM .. "Nothing clearly cheap here this time.|r" end
    table.insert(out, cheapFirst and found and 1 or #out + 1, { name = "bargains", head = "Bargains to check\n" .. DIM .. "Only leads. The app says which are buys.|r", lines = lines })
    return out
end

local function Label(name, y)
    local l = WINDOW_MANAGER:CreateControl(name, window, CT_LABEL)
    l:SetFont("ZoFontGamepad27")
    l:SetWidth(800)
    l:SetAnchor(TOPLEFT, window, TOPLEFT, 24, y)
    return l
end
local function Draw()
    if not window then
        window = WINDOW_MANAGER:CreateTopLevelWindow("TradeScoutResultsWindow")
        window:SetDimensions(848, 900)
        window:SetAnchor(TOPRIGHT, GuiRoot, TOPRIGHT, -90, 60)
        window:SetDrawTier(DT_HIGH)
        window:SetMouseEnabled(false)
        local back = WINDOW_MANAGER:CreateControl("TradeScoutResultsBack", window, CT_BACKDROP)
        back:SetCenterColor(0.05, 0.02, 0.06, 0.95)
        back:SetEdgeColor(0.42, 0.23, 0.39, 1)
        back:SetEdgeTexture("", 1, 1, 2)
        title, body = Label("TradeScoutResultsTitle", 16), Label("TradeScoutResultsBody", 104)
        back:SetAnchor(TOPLEFT, window, TOPLEFT, 0, 0)
        back:SetAnchor(BOTTOMRIGHT, body, BOTTOMRIGHT, 24, 18)
    end
    local p = pages[page]
    title:SetText((string.gsub(p.head, "\n", function() return string.format("   %s%d/%d|r\n", DIM, page, #pages) end, 1)))
    body:SetText(table.concat(p.lines, "\n"))
    window:SetHidden(false)
end

function Results.Up() return pages ~= nil end

---What the scan button does while the pages are up.
function Results.Words()
    local nextOne = pages[page + 1]
    if not nextOne then return "Close" end
    if pages[page].name == "bargains" then return "Next: all items" end
    return nextOne.name == "bargains" and "Next: bargains" or string.format("Next: more items (%d of %d)", page + 1, #pages)
end

local function Hide()
    pages = nil
    turn = turn + 1
    if window then window:SetHidden(true) end
end

---Out of the way for the player's own search.
function Results.Aside() if pages then Hide() end end

function Results.Next()
    if not pages then return end
    if page >= #pages then return Hide() end
    page = page + 1
    PlaySound(SOUNDS.GAMEPAD_MENU_FORWARD)
    Draw()
end

---Show a run.
function Results.Show(r, why, cheapFirst)
    pages, page = Build(r, why, cheapFirst), 1
    turn = turn + 1
    TS.Show("")
    Draw()
end

---The scan the button can bring back: a whole one, of this trader and this watch list, a few minutes old at most.
function Results.Kept()
    local r = TS.Scan.last
    if not r or not r.ended or TS.Scan.Running() or TS.Scan.Paused() then return nil end
    if GetGameTimeMilliseconds() - r.ended > AGAIN or r.trader ~= TS.Scan.Trader() or #r.items ~= #TS.sv.items then return nil end
    for i, name in ipairs(r.items) do if TS.sv.items[i] ~= name then return nil end end
    return r
end

---The pages again at the trader, what looked cheap first.
function Results.Reopen()
    local r = Results.Kept()
    if r then Results.Show(r, nil, true) end
end

---The newest scan again. Away from a trader there is no button to turn the pages, so they turn by themselves.
function Results.Again()
    local r = TS.Scan.last
    if not r or TS.Scan.Running() or #r.log == 0 then return TS.Say("No finished scan since loading.") end
    Results.Show(r)
    if GetInteractionType() == INTERACTION_TRADINGHOUSE then return end
    local mine = turn
    local function Later()
        zo_callLater(TS.Guard(function()
            if turn ~= mine or not pages then return end
            Results.Next()
            mine = turn
            if pages then Later() end
        end), 9000)
    end
    Later()
end

---The trader closed: the pages go.
function Results.Left() if pages then Hide() end end
