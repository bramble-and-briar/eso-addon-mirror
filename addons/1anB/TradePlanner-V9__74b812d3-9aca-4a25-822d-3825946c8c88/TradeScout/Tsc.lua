-- Off unless the player turns it on. Reads two lines the Tamriel Savings Co add-on writes on screen, "Item Avg" and
-- "Item Range", for the one listing the player has selected. It reads shown text only: none of that add-on's data or code.
TradeScout = TradeScout or {}
local TS = TradeScout
local Tsc = {}
TS.Tsc = Tsc

local WAIT, TRIES, MOST_CONTROLS, A_TICK = 400, 3, 40000, 1500
local WALK = "TradeScoutTsc"
local turn, shows, misses = 0, 0, 0
local read = {} -- item name -> day it was last kept
local worked = false -- once read, a listing without the lines is only a listing without them
local place = nil -- the control the two lines were last found under

local function Plain(s)
    s = string.gsub(s, "|t.-|t", " ")
    s = string.gsub(s, "|u.-|u", "")
    s = string.gsub(s, "|c%x%x%x%x%x%x", "")
    return (string.gsub(s, "|r", ""))
end

local function Number(digits, mark)
    local n = tonumber((string.gsub(string.gsub(digits, ",", ""), "%.$", "")))
    if not n then return nil end
    mark = string.lower(mark)
    return mark == "k" and n * 1000 or mark == "m" and n * 1000000 or n
end

---Average, low and high from the text on screen; nil for what is not there.
function Tsc.Parse(text)
    text = Plain(text)
    local small = string.lower(text)
    local start, a = string.find(small, "item av%a*")
    local _, r = string.find(small, "item range", 1, true)
    local ONE = "(%d[%d,]*%.?%d*)([kKmM]?)"
    local average, low, high
    if a then
        local part = string.sub(text, a + 1, r and r > a and r - 10 or a + 60)
        local gap, digits, mark = string.match(part, "^(%D*)" .. ONE)
        if digits and #gap <= 40 then average = Number(digits, mark) end
    end
    if r then
        local part = string.sub(text, r + 1, a and a > r and start - 1 or r + 90)
        local gap, d1, m1, mid, d2, m2 = string.match(part, "^(%D*)" .. ONE .. "(%D+)" .. ONE)
        if d1 and #gap <= 40 and #mid <= 24 then low, high = Number(d1, m1), Number(d2, m2) end
    end
    if low and high and low > high then low, high = nil, nil end
    return average, low, high
end

-- Goes through what is visible under a control, a part at a time, and calls done(text, holder).
local function Walk(top, mine, done)
    local stack, seen, found = { top }, 0, nil
    local function Look()
        for _ = 1, A_TICK do
            local c = table.remove(stack)
            if not c or seen >= MOST_CONTROLS then return true end
            seen = seen + 1
            if c == top or not c:IsControlHidden() and string.sub(c:GetName() or "", 1, 10) ~= "TradeScout" then
                if c:GetType() == CT_LABEL then
                    local small = string.lower(c:GetText() or "")
                    if string.find(small, "item av%a*") or string.find(small, "item range", 1, true) then found = c return true end
                end
                for i = c:GetNumChildren(), 1, -1 do stack[#stack + 1] = c:GetChild(i) end
            end
        end
    end
    EVENT_MANAGER:UnregisterForUpdate(WALK)
    EVENT_MANAGER:RegisterForUpdate(WALK, 0, TS.Guard(function()
        if mine ~= turn then return EVENT_MANAGER:UnregisterForUpdate(WALK) end
        local ok, ended = pcall(Look)
        if not ok or ended then
            EVENT_MANAGER:UnregisterForUpdate(WALK)
            if not ok then error(ended, 0) end
            done(found)
        end
    end))
end

local function Texts(c, out)
    if #out > 60 or c:IsControlHidden() then return out end
    if c:GetType() == CT_LABEL then out[#out + 1] = c:GetText() end
    for i = 1, c:GetNumChildren() do Texts(c:GetChild(i), out) end
    return out
end

---The text around the label found: its own, or with its neighbours when the numbers stand in labels beside it.
local function Read(label)
    local holder, text = label, ""
    for _ = 1, 3 do
        text = table.concat(Texts(holder, {}), "\n")
        local average, low, high = Tsc.Parse(text)
        if average and low then return holder, text, average, low, high end
        local up = holder:GetParent()
        if not up or up == GuiRoot then break end
        holder = up
    end
    return holder, text, Tsc.Parse(text)
end

local function Keep(name, stack, average, low, high)
    local now = GetTimeStamp()
    read[name] = math.floor(now / 86400)
    misses, worked = 0, true
    local function N(v) return v and string.format("%.2f", v) or "" end
    TS.Stats.Reported(name, average, low, high)
    TS.Queue(table.concat({ "X", now, name, stack, N(average), N(low), N(high) }, "|"))
    if shows < 3 then
        shows = shows + 1
        TS.Show(string.format("Read from TSC: %s\nAverage %s\nRange %s to %s", name, average and TS.Gold(average) or "not found", low and TS.Gold(low) or "?", high and TS.Gold(high) or "?"), 5)
    end
end

local function Selected(data)
    if not TS.sv.tsc then return end
    turn = turn + 1
    local mine = turn
    if not data or not data.itemLink or data.itemLink == "" then return end
    local name, stack = TS.ItemName(data.itemLink), data.stackCount or 1
    if name == "" or read[name] == math.floor(GetTimeStamp() / 86400) or misses >= TRIES then return end
    -- the other add-on writes its lines after the game has filled the panel; a quick scroll past reads nothing
    zo_callLater(TS.Guard(function()
        if mine ~= turn or GetInteractionType() ~= INTERACTION_TRADINGHOUSE then return end
        local function Miss(text)
            if worked then return end
            misses = misses + 1
            if misses == TRIES then
                TS.Show("Could not read the TSC price lines here.\n" .. (text and ("Text found: " .. string.sub(TS.Clean(Plain(text)), 1, 300)) or "No text saying Item Avg or Item Range is on screen.") .. "\nTake a photo of this for Claude. /scout tsc on tries again.", 20)
            end
        end
        local function Take(label)
            if not label then return Miss() end
            local holder, text, average, low, high = Read(label)
            if not average and not low then return Miss(text) end
            place = holder
            Keep(name, stack, average, low, high)
        end
        if place and place:IsHidden() then place = nil end
        Walk(place or GuiRoot, mine, function(label)
            if label or not place then return Take(label) end
            place = nil
            Walk(GuiRoot, mine, Take)
        end)
    end), WAIT)
end

function Tsc.Set(on)
    TS.sv.tsc = on
    shows, misses, worked, place, read = 0, 0, false, nil, {}
end

function Tsc.Register()
    if GAMEPAD_TRADING_HOUSE_BROWSE_RESULTS then
        SecurePostHook(GAMEPAD_TRADING_HOUSE_BROWSE_RESULTS, "UpdateItemSelectedTooltip", TS.Guard(function(_, data) Selected(data) end))
    end
end
