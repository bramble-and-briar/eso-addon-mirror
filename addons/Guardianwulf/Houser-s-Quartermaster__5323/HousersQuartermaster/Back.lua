-- Houser's Quartermaster: "Put it back". Before he picks up a piece in a storehouse he writes down where it stood,
-- how it was turned, and whether it was lit. One press sets everything that is still in your pack down again, exactly there.
-- Works in any home of your own that he has picked something up in, also when you have unticked or locked it since:
-- that is the first thing one does after a mistake. He puts back only what he picked up himself, and only when told to.

local HQ = HousersQuartermaster
local B = {}
HQ.Back = B

local EV = "HousersQuartermasterBack"
local TICK_MS, GAP_MS, TIMEOUT_MS = 100, 350, 4000
local KEEP_DAYS, KEEP_MOST = 7, 1500
local job, button

-- sv.back[house id] = { { key, name, x, y, z, pitch, yaw, roll, state, time, got } }, oldest first.
-- got: he saw it arrive in your pack. Without it the game may have closed halfway, so he looks before he believes it.

local function Say(line) d("|cC5A45A[Quartermaster]|r " .. line) end
local function Pieces(n) return HQ.Plural(n, "furnishing", "furnishings") end
local function Base(key) return key and (key:gsub("[bu]$", "")) end      -- the game may swap bound and unbound copies

local function Home()
    local house = GetCurrentZoneHouseId()
    if house and house ~= 0 and IsOwnerOfCurrentHouse() then return house end
end

-- ---------------------------------------------------------------- the notes

local function Notes(house)
    HQ.sv.back = HQ.sv.back or {}
    return HQ.sv.back[house] or {}
end

local function Drop(house, note)
    local list = Notes(house)
    for i = #list, 1, -1 do
        if list[i] == note then table.remove(list, i) break end
    end
    if #list == 0 then HQ.sv.back[house] = nil end
end
B.Drop = Drop

-- called just before a piece is picked up
function B.Note(house, id, key)
    local x, y, z = HousingEditorGetFurnitureWorldPosition(id)
    if not x then return nil end
    local pitch, yaw, roll = HousingEditorGetFurnitureOrientation(id)
    local note = { key = key, name = zo_strformat("<<1>>", (GetPlacedHousingFurnitureInfo(id))), x = x, y = y, z = z,
        pitch = pitch or 0, yaw = yaw or 0, roll = roll or 0, time = GetTimeStamp(),
        state = GetPlacedHousingFurnitureCurrentObjectStateIndex and GetPlacedHousingFurnitureCurrentObjectStateIndex(id) or nil }
    local list = Notes(house)
    HQ.sv.back[house] = list
    -- an earlier try at this very piece that came to nothing: one note is enough
    for i = #list, 1, -1 do
        local n = list[i]
        if not n.got and n.x == x and n.y == y and n.z == z and Base(n.key) == Base(key) then table.remove(list, i) end
    end
    list[#list + 1] = note
    while #list > KEEP_MOST do table.remove(list, 1) end
    return note
end

local function Tidy()
    local old = GetTimeStamp() - KEEP_DAYS * 86400
    for house, list in pairs(HQ.sv.back or {}) do
        for i = #list, 1, -1 do if list[i].time < old then table.remove(list, i) end end
        if #list == 0 then HQ.sv.back[house] = nil end
    end
end

-- ---------------------------------------------------------------- what can go back

local function EachCarried(visit)
    for slot = 0, GetBagSize(BAG_BACKPACK) - 1 do
        local stack = GetSlotStackSize(BAG_BACKPACK, slot)
        if stack > 0 and IsItemPlaceableFurniture(BAG_BACKPACK, slot) and not IsItemPlayerLocked(BAG_BACKPACK, slot)
            and not IsItemStolen(BAG_BACKPACK, slot) then visit(slot, HQ.Yard.SlotKey(BAG_BACKPACK, slot), stack) end
    end
end

local function Carried(base)
    local n = 0
    EachCarried(function(_, key, stack) if Base(key) == base then n = n + stack end end)
    return n
end

-- the same copy if you have it, else its bound or unbound twin
local function Slot(want)
    local same, twin
    EachCarried(function(slot, key)
        if key == want then same = same or slot elseif Base(key) == Base(want) then twin = twin or slot end
    end)
    return same or twin
end

-- a note he never saw finished: if the piece still stands there, it was never picked up
local function Unfinished(house)
    local doubt, spots = {}, {}
    for _, note in ipairs(Notes(house)) do if not note.got then doubt[#doubt + 1] = note end end
    if #doubt == 0 then return end
    for _, p in ipairs(HQ.Yard.Loose()) do
        local x, y, z = HousingEditorGetFurnitureWorldPosition(p.id)
        spots[Base(p.key) .. ":" .. tostring(x) .. ":" .. tostring(y) .. ":" .. tostring(z)] = true
    end
    for _, n in ipairs(doubt) do
        if spots[Base(n.key) .. ":" .. tostring(n.x) .. ":" .. tostring(n.y) .. ":" .. tostring(n.z)] then Drop(house, n) else n.got = true end
    end
end

-- the last one picked up goes back first. Returns what can go back, and what is no longer in your pack.
local function Plan(house)
    local have, list, gone = {}, {}, {}
    EachCarried(function(_, key, stack) have[Base(key)] = (have[Base(key)] or 0) + stack end)
    local notes = Notes(house)
    for i = #notes, 1, -1 do
        local base = Base(notes[i].key)
        if (have[base] or 0) > 0 then
            have[base] = have[base] - 1
            list[#list + 1] = notes[i]
        else
            gone[#gone + 1] = notes[i]
        end
    end
    return list, gone
end

local function Names(notes, most)
    local n, order = {}, {}
    for _, note in ipairs(notes) do
        if not n[note.name] then n[note.name] = 0; order[#order + 1] = note.name end
        n[note.name] = n[note.name] + 1
    end
    table.sort(order, function(a, b) if n[a] ~= n[b] then return n[a] > n[b] end return a < b end)
    local parts = {}
    for i = 1, math.min(most, #order) do parts[i] = order[i] .. " (" .. n[order[i]] .. ")" end
    return table.concat(parts, ", ") .. (#order > most and " and " .. HQ.Plural(#order - most, "more kind", "more kinds") or "")
end

-- ---------------------------------------------------------------- the work, one piece at a time

local function Finish(why)
    EVENT_MANAGER:UnregisterForUpdate(EV)
    local done = job
    job = nil
    if not done then return end
    if HQ.Yard.Here() == done.house then HQ.Yard.Count() end      -- fresh notes of what stands here
    HQ.Toons.Note()
    local line = HQ.Say(why or "backdone", { n = Pieces(done.placed) })
    local left = #done.list - done.placed
    if left > 0 and Home() == done.house then
        line = line .. " " .. HQ.Say(done.full and "backfull" or "backleft", { n = Pieces(left) })
        if done.why then line = line .. " " .. HQ.Say("pilewhy", { why = done.why }) end
    end
    Say(line)
    HQ.Yard.Show(line, "Very good", HQ.Yard.Hide)
    HQ.Circle.Refresh()
end

local function Progress()
    HQ.Yard.Show(HQ.Say("backbusy", { n = job.placed, all = Pieces(#job.list) }), "Stop", function() Finish("backstopped") end)
end

local function Placed(id)
    local note = job.waiting.note
    job.waiting, job.tries = nil, 0
    job.placed, job.index = job.placed + 1, job.index + 1
    Drop(job.house, note)
    -- lit, open, playing: as it was
    if id and note.state and HousingEditorRequestChangeState and GetPlacedHousingFurnitureCurrentObjectStateIndex(id) ~= note.state then
        HousingEditorRequestChangeState(id, note.state)
        job.nextAt = GetFrameTimeMilliseconds() + GAP_MS
    end
    Progress()
end

local function Failed(result)
    if not job or not job.waiting then return end
    job.waiting = nil
    if result == HOUSING_REQUEST_RESULT_LOW_IMPACT_ITEM_PLACE_LIMIT or result == HOUSING_REQUEST_RESULT_HIGH_IMPACT_ITEM_PLACE_LIMIT then
        job.full = true
        return Finish()
    end
    local busy = result ~= nil and result == HOUSING_REQUEST_RESULT_REQUEST_IN_PROGRESS
    job.tries = job.tries + 1
    if job.tries <= (busy and 8 or 2) then
        job.nextAt = GetFrameTimeMilliseconds() + 1200
        return
    end
    -- this one stays in your pack, and in his notes, for another try
    local why = result and GetString("SI_HOUSINGREQUESTRESULT", result) or ""
    if why ~= "" then job.why = why end
    job.tries, job.index, job.failed = 0, job.index + 1, job.failed + 1
    if job.failed >= 5 then return Finish("backstuck") end
end

local function Tick()
    if not job then return EVENT_MANAGER:UnregisterForUpdate(EV) end
    if Home() ~= job.house then return Finish("backstopped") end
    local now, w = GetFrameTimeMilliseconds(), job.waiting
    if w then
        if now - w.since > TIMEOUT_MS then       -- no word from the game: look in your pack
            if Carried(Base(w.note.key)) < w.before then Placed() else Failed() end
        end
        return
    end
    if now < job.nextAt or GetHousingEditorMode() ~= HOUSING_EDITOR_MODE_DISABLED then return end
    local note = job.list[job.index]
    if not note then return Finish() end
    local slot = Slot(note.key)
    if not slot then job.index = job.index + 1 return end          -- it left your pack in the meantime
    job.waiting = { note = note, before = Carried(Base(note.key)), since = now }
    job.nextAt = now + GAP_MS
    local result = HousingEditorRequestItemPlacement(BAG_BACKPACK, slot, note.x, note.y, note.z, note.pitch, note.yaw, note.roll)
    if result ~= nil and result ~= HOUSING_REQUEST_RESULT_SUCCESS then Failed(result) end
end

local function Begin()
    HQ.Yard.Hide()
    local house = Home()
    if not house or job then return end
    if HQ.job or HQ.sort or HQ.Yard.IsBusy() or HQ.Circle.IsBusy() then return HQ.Yard.Show(HQ.Say("yardlater"), "Very good", HQ.Yard.Hide) end
    local list = Plan(house)
    if #list == 0 then return end
    job = { house = house, list = list, index = 1, placed = 0, failed = 0, tries = 0, nextAt = 0 }
    HQ.Circle.Refresh()
    Progress()
    EVENT_MANAGER:RegisterForUpdate(EV, TICK_MS, Tick)
end

function B.Ask()
    local house = Home()
    if not house or HQ.Yard.IsBusy() or HQ.Circle.IsBusy() then return end
    HQ.PickUp.Hide()
    if not HQ.Setup.IsDone() then return HQ.Setup.Ask(B.Ask) end
    Unfinished(house)
    local list, gone = Plan(house)
    if #list == 0 then return HQ.Circle.Refresh() end
    local line = HQ.Say("backask", { n = Pieces(#list) })
    if #gone > 0 then line = line .. "\n\n" .. HQ.Say("backgone", { n = Pieces(#gone), list = Names(gone, 6) }) end
    HQ.Yard.Show(line, "Put it back", Begin, "Not now", HQ.Yard.Hide, "Forget where it stood", function()
        HQ.sv.back[house] = nil
        local said = HQ.Say("backforget")
        Say(said)
        HQ.Yard.Show(said, "Very good", HQ.Yard.Hide)
        HQ.Circle.Refresh()
    end)
end

function B.IsBusy() return job ~= nil end

-- is this the piece he is waiting for? A late word about the one before it, of the same kind, must not count twice
local function AtSpot(id, note)
    local x, y, z = HousingEditorGetFurnitureWorldPosition(id)
    return not x or zo_abs(x - note.x) + zo_abs(y - note.y) + zo_abs(z - note.z) < 10
end

-- ---------------------------------------------------------------- a button above his icon

function B.Refresh(visible)
    if not button then return end
    local house = visible and not HQ.Yard.IsBusy() and Home()
    button:SetHidden(not (house and #Notes(house) > 0 and #(Plan(house)) > 0))
end

function B.Start()
    HQ.sv.back = HQ.sv.back or {}
    Tidy()
    button = CreateControlFromVirtual(EV .. "Button", HQ.Homes.icon, "ZO_DefaultButton")
    B.button = button
    button:SetDimensions(210, 28)
    button:ClearAnchors()
    button:SetAnchor(BOTTOMRIGHT, HQ.Homes.icon, TOPRIGHT, 0, -134)
    button:SetText("Put it back")
    button:SetHidden(true)
    button:SetHandler("OnClicked", B.Ask)
    button:SetHandler("OnMouseEnter", function(self)
        InitializeTooltip(InformationTooltip, self, BOTTOM, 0, -8)
        SetTooltipText(InformationTooltip, "Sets what he picked up here back where it stood, turned the same way, as long as it is in your pack. He remembers for " .. KEEP_DAYS .. " days. He asks first.")
    end)
    button:SetHandler("OnMouseExit", function() ClearTooltip(InformationTooltip) end)
    EVENT_MANAGER:RegisterForEvent(EV, EVENT_HOUSING_FURNITURE_PLACED, function(_, id, collectible)
        local w = job and job.waiting
        if w and (collectible == nil or collectible == 0) and Base(HQ.Yard.PieceKey(id)) == Base(w.note.key) and AtSpot(id, w.note) then Placed(id) end
    end)
    EVENT_MANAGER:RegisterForEvent(EV, EVENT_HOUSING_EDITOR_REQUEST_RESULT, function(_, result)
        if job and result ~= HOUSING_REQUEST_RESULT_SUCCESS then Failed(result) end
    end)
end
