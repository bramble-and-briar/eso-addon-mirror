-- Houser's Quartermaster: the stores, set out around you. Only in a home you have ticked as a storehouse,
-- never in any other. He sets out what is missing (the vault, a banker, your storage chests), remembers
-- what he brought, and puts away only that. A chest can stand in many homes at once, so nothing is
-- taken from another home, and nothing inside a chest moves.

local HQ = HousersQuartermaster
local C = {}
HQ.Circle = C

local EV = "HousersQuartermasterCircle"
local TICK_MS, GAP_MS, TIMEOUT_MS = 100, 500, 4000
local GAP_SLOTS = 3           -- left open, so you can walk out of the circle
local BANKER_OUT = 500        -- the banker stands this much farther out, beyond the gap: his "Talk" reaches
                              -- several steps, and beside a chest it gets in the way of opening it
local SMALL = 0.85            -- in a small room the circle is drawn in a little, and the banker comes only when called: his
                              -- "Talk" reaches about 4 m, and in there no chest would be out of it
local STEP, NEAREST = 30, 220   -- "Bring them closer": this far at a time, and never nearer to the middle than this
local job, out, away, closer, caller, pull
local asked = {}              -- [house] = true: he has asked about the room since the stores were last put away

local function Say(line) d("|cC5A45A[Quartermaster]|r " .. line) end
local function Tell(key, values)
    local line = HQ.Say(key, values)
    Say(line)
    HQ.Yard.Note(line)
end

-- the storehouse you are standing in; a home on Home Tours is a finished home, whatever the tick says
local function Here()
    local house = HQ.Yard.Here()
    return house and not IsHouseListed(house) and house or nil
end

-- ---------------------------------------------------------------- what belongs in the circle

-- Bankers, by the game's own furniture category, so new ones are known too. The numbers are a safety net.
local BANKERS = { [267] = true, [6376] = true, [8994] = true, [9743] = true, [11097] = true, [12413] = true }
local function Shelf(id)
    local data = GetCollectibleFurnitureDataId(id)
    if data and data ~= 0 then return (select(2, GetFurnitureDataInfo(data))) end
end
local function IsBanker(id)
    if GetCollectibleCategoryType(id) ~= COLLECTIBLE_CATEGORY_TYPE_ASSISTANT then return false end
    local shelf = Shelf(267)
    return BANKERS[id] or shelf ~= nil and Shelf(id) == shelf
end

-- the collectibles standing here: [collectible] = furniture id
local function Standing()
    local here, id = {}, GetNextPlacedHousingFurnitureId(nil)
    while id do
        local c = GetCollectibleIdFromFurnitureId(id)
        if c and c ~= 0 then here[c] = id end
        id = GetNextPlacedHousingFurnitureId(id)
    end
    return here
end

-- everything he would like to see here, always in the same order, so each has its own place in the circle
local function IsSmall(house) return HQ.sv.smallroom ~= nil and HQ.sv.smallroom[house] == true end
local function Wanted(here, withBanker)
    local list = {}
    local function Add(id)
        if id and id ~= 0 and IsCollectibleUnlocked(id) then list[#list + 1] = id end
    end
    Add(GetCollectibleForBag(BAG_FURNITURE_VAULT))
    local banker
    for id in pairs(here) do if IsBanker(id) then banker = id end end
    for i = 1, GetTotalCollectiblesByCategoryType(COLLECTIBLE_CATEGORY_TYPE_ASSISTANT) do
        local id = GetCollectibleIdFromType(COLLECTIBLE_CATEGORY_TYPE_ASSISTANT, i)
        if not banker and id and id ~= 0 and IsCollectibleUnlocked(id) and IsBanker(id) then banker = id end
    end
    if withBanker or not IsSmall(Here()) then Add(banker) end
    for _, bag in ipairs(HQ.HOUSE_BAGS) do
        local set = HQ.sv.chests[bag]
        if not (set and set.alone) then Add(GetCollectibleForBag(bag)) end      -- "leave those alone" counts here too
    end
    return list
end

-- what he brought to this house himself, and still stands
local function Mine(house, here)
    local list = {}
    for id in pairs((HQ.sv.setout or {})[house] or {}) do
        if here[id] then list[#list + 1] = id end
    end
    return list
end

local function HasRoom(house, id)
    local kind = GetCollectibleFurnishingLimitType(id)
    return GetNumHouseFurnishingsPlaced(kind) < GetHouseFurnishingPlacementLimit(house, kind)
end

-- ---------------------------------------------------------------- the work, one piece at a time

local function Finish(key)
    EVENT_MANAGER:UnregisterForUpdate(EV)
    local done = job
    job = nil
    C.Refresh()
    if not done then return end
    if key then return Tell(key, { n = done.count }) end
    if done.banker then return Tell(done.count == 0 and "bankerstuck" or done.away and "bankerout" or "bankerin") end
    if done.away then return Tell(done.failed > 0 and "circlestuck" or "circleaway", { n = done.failed }) end
    if done.count == 0 and done.noRoom > 0 then return Tell("circlefull") end
    if done.count == 0 then return Tell("circlerefused") end
    local missing = done.noRoom + done.failed
    Tell(missing > 0 and "circlepart" or "circledone", { n = missing })
end

local function Done(id)
    local mine = HQ.sv.setout[job.house]
    mine[id] = not job.away and true or nil
    job.waiting = nil
    job.count = job.count + 1
end

local function Failed(result)
    if not job or not job.waiting then return end
    if result == HOUSING_REQUEST_RESULT_IN_SAFE_ZONE then return Finish("circledoor") end
    job.waiting = nil
    if result == HOUSING_REQUEST_RESULT_LOW_IMPACT_COLLECTIBLE_PLACE_LIMIT or result == HOUSING_REQUEST_RESULT_HIGH_IMPACT_COLLECTIBLE_PLACE_LIMIT then
        job.noRoom = job.noRoom + 1
    else
        job.failed = job.failed + 1
    end
end

local function Place(id, slot)
    local angle, radius = slot * 2 * math.pi / job.slots, job.radius + (IsBanker(id) and not job.small and BANKER_OUT or 0)
    -- a piece faces +z when it is not turned; half a turn more, and it faces you
    return HousingEditorRequestCollectiblePlacement(id, zo_round(job.x + radius * math.sin(angle)), job.y,
        zo_round(job.z + radius * math.cos(angle)), 0, angle + math.pi, 0)
end

local function Tick()
    if not job then return EVENT_MANAGER:UnregisterForUpdate(EV) end
    if Here() ~= job.house then return Finish("circlestopped") end
    local now, w = GetFrameTimeMilliseconds(), job.waiting
    if w then
        if now - w.since > TIMEOUT_MS then       -- no word from the game: look for ourselves
            if (Standing()[w.id] ~= nil) ~= job.away then Done(w.id) else Failed() end
        end
        return
    end
    if now < job.nextAt or GetHousingEditorMode() ~= HOUSING_EDITOR_MODE_DISABLED then return end
    job.index = job.index + 1
    local item = job.list[job.index]
    if not item then return Finish() end
    local here = Standing()
    if (here[item.id] ~= nil) ~= job.away then return end                          -- done already, by you
    if not job.away and not HasRoom(job.house, item.id) then job.noRoom = job.noRoom + 1 return end
    job.waiting, job.nextAt = { id = item.id, since = now }, now + GAP_MS
    local result
    if job.away then result = HousingEditorRequestRemoveFurniture(here[item.id]) else result = Place(item.id, item.slot) end
    if result ~= nil and result ~= HOUSING_REQUEST_RESULT_SUCCESS then Failed(result) end
end

local function Begin(isAway)
    local house = Here()
    if not house or job or pull then return end
    if not HQ.Setup.IsDone() then return HQ.Setup.Ask(function() Begin(isAway) end) end
    if HQ.job or HQ.sort or HQ.Yard.IsBusy() then return Tell("yardlater") end
    if GetHousingEditorMode() ~= HOUSING_EDITOR_MODE_DISABLED then return Tell("circleeditor") end
    local here, list = Standing(), {}
    HQ.sv.setout = HQ.sv.setout or {}
    HQ.sv.setout[house] = HQ.sv.setout[house] or {}
    local slots
    if isAway then
        for _, id in ipairs(Mine(house, here)) do list[#list + 1] = { id = id } end
    else
        local wanted, ring = Wanted(here), 0
        for _, id in ipairs(wanted) do if not IsBanker(id) then ring = ring + 1 end end
        slots = ring + GAP_SLOTS
        local i = 0
        for _, id in ipairs(wanted) do
            local banker = IsBanker(id)
            if not banker then i = i + 1 end
            if not here[id] then
                list[#list + 1] = { id = id, slot = banker and ring + (GAP_SLOTS + 1) / 2 or i }
                HQ.sv.setout[house][id] = nil       -- an old note: it left some other way
            end
        end
    end
    if #list == 0 then C.Refresh() return Tell(isAway and "circlenone" or "circleall") end
    local small = not isAway and HQ.sv.smallroom and HQ.sv.smallroom[house] == true
    if isAway then asked[house] = nil end
    local _, x, y, z = GetUnitRawWorldPosition("player")
    job = { house = house, away = isAway, list = list, index = 0, count = 0, failed = 0, noRoom = 0, nextAt = 0,
        x = x, y = y, z = z, slots = slots, small = small, radius = slots and math.max(240, slots * 33) * (small and SMALL or 1) }
    HQ.sv.setoutAt = HQ.sv.setoutAt or {}
    if not isAway and #Mine(house, here) == 0 then HQ.sv.setoutAt[house] = { x = x, z = z } end       -- the middle, for "Bring them closer"
    Say(HQ.Say(isAway and "circleclearing" or "circlesetting"))
    C.Refresh()
    EVENT_MANAGER:RegisterForUpdate(EV, TICK_MS, Tick)
end

-- He can't see walls. So he asks what sort of room it is, once for each home, and again after the stores were put away.
-- The banker of a small room: called into the gap of the circle, and sent out again.
local function BankerHere(here)
    for id in pairs(here) do if IsBanker(id) then return id end end
end
function C.Banker()
    local house = Here()
    if not house or job or pull then return end
    if HQ.job or HQ.Yard.IsBusy() then return Tell("yardlater") end
    if GetHousingEditorMode() ~= HOUSING_EDITOR_MODE_DISABLED then return Tell("circleeditor") end
    local here = Standing()
    local id, ring = BankerHere(here), 0
    local isAway = id ~= nil
    for _, w in ipairs(Wanted(here, true)) do
        if not IsBanker(w) then ring = ring + 1 elseif not id then id = w end
    end
    if not id then return Tell("bankernone") end
    HQ.sv.setout = HQ.sv.setout or {}
    HQ.sv.setout[house] = HQ.sv.setout[house] or {}
    local slots, at = ring + GAP_SLOTS, (HQ.sv.setoutAt or {})[house]
    local _, x, y, z = GetUnitRawWorldPosition("player")
    job = { house = house, away = isAway, banker = true, small = true, list = { { id = id, slot = ring + (GAP_SLOTS + 1) / 2 } }, index = 0, count = 0,
        failed = 0, noRoom = 0, nextAt = 0, x = at and at.x or x, y = y, z = at and at.z or z, slots = slots, radius = math.max(240, slots * 33) * SMALL }
    C.Refresh()
    EVENT_MANAGER:RegisterForUpdate(EV, TICK_MS, Tick)
end

-- in a small room, with his stores set out and no banker in sight?
function C.BankerWaits()
    local house = Here()
    if not house or not IsSmall(house) then return false end
    local here = Standing()
    return #Mine(house, here) > 0 and BankerHere(here) == nil
end

-- A chest that stands half in a wall or a fireplace can't be opened, and he can't see either. So one press brings the
-- vault and the chests he set out a step closer to the middle. The banker stays where he is.
local function PullDone(key)
    EVENT_MANAGER:UnregisterForUpdate(EV .. "Closer")
    pull = nil
    C.Refresh()
    if key then Tell(key) end
end
local function PullTick()
    if not pull then return EVENT_MANAGER:UnregisterForUpdate(EV .. "Closer") end
    if Here() ~= pull.house then return PullDone() end
    if GetHousingEditorMode() ~= HOUSING_EDITOR_MODE_DISABLED then return end
    local m = pull.list[pull.index]
    if not m then return PullDone(pull.moved > 0 and "circlecloser" or "circlenear") end
    local x, y, z = HousingEditorGetFurnitureWorldPosition(m.id)
    if not x or m.x and math.abs(x - m.x) + math.abs(z - m.z) < 3 or m.tries >= 4 then      -- there, gone, or stuck
        if x and m.x and m.tries < 4 then pull.moved = pull.moved + 1 end
        pull.index = pull.index + 1
        return
    end
    if not m.x then
        local dx, dz = x - pull.x, z - pull.z
        local far = math.sqrt(dx * dx + dz * dz)
        if far <= NEAREST + 2 then pull.index = pull.index + 1 return end
        local keep = math.max(NEAREST, far - STEP) / far
        m.x, m.z = zo_round(pull.x + dx * keep), zo_round(pull.z + dz * keep)
    end
    m.tries = m.tries + 1
    local pitch, yaw, roll = HousingEditorGetFurnitureOrientation(m.id)
    HousingEditorRequestChangePositionAndOrientation(m.id, m.x, y, m.z, pitch, yaw, roll)
end
function C.Closer()
    local house = Here()
    if not house or job or pull then return end
    if HQ.job or HQ.sort or HQ.Yard.IsBusy() then return Tell("yardlater") end
    if GetHousingEditorMode() ~= HOUSING_EDITOR_MODE_DISABLED then return Tell("circleeditor") end
    local here, list = Standing(), {}
    for _, id in ipairs(Mine(house, here)) do
        if not IsBanker(id) then list[#list + 1] = { id = here[id], tries = 0 } end
    end
    if #list == 0 then return end
    local at = (HQ.sv.setoutAt or {})[house]
    local _, x, _, z = GetUnitRawWorldPosition("player")
    pull = { house = house, list = list, index = 1, moved = 0, x = at and at.x or x, z = at and at.z or z }
    C.Refresh()
    EVENT_MANAGER:RegisterForUpdate(EV .. "Closer", 450, PullTick)
end

function C.SetOut()
    local house = Here()
    if not house or job or HQ.job or HQ.sort or HQ.Yard.IsBusy() or not HQ.Setup.IsDone() then return Begin(false) end
    HQ.sv.smallroom = HQ.sv.smallroom or {}
    if HQ.sv.smallroom[house] ~= nil and (asked[house] or #Mine(house, Standing()) > 0) then return Begin(false) end
    local function Go(small)
        HQ.Yard.Hide()
        if Here() ~= house then return end
        asked[house] = true
        HQ.sv.smallroom[house] = small
        Begin(false)
    end
    HQ.Yard.Show(HQ.Say("circleroom"), "Plenty of room", function() Go(false) end, "A small room", function() Go(true) end, "Not now", HQ.Yard.Hide)
end
function C.PutAway() Begin(true) end
function C.IsBusy() return job ~= nil or pull ~= nil end

-- does any chest, or the vault, stand in this home? and if not, may he set them out?
function C.AnyStore()
    local here = Standing()
    if here[GetCollectibleForBag(BAG_FURNITURE_VAULT)] then return true end
    for _, bag in ipairs(HQ.HOUSE_BAGS) do if here[GetCollectibleForBag(bag)] then return true end end
    return false
end
function C.CanSetOut() return Here() ~= nil and not job and not C.AnyStore() end

-- the house is no longer a storehouse: what stands there is yours now, and he forgets that he brought it
function C.Forget(house) if HQ.sv.setout then HQ.sv.setout[house] = nil end end

-- ---------------------------------------------------------------- two buttons above his icon

function C.Refresh()
    if not out then return end
    local house = HQ.Homes.icon and not HQ.Homes.icon:IsHidden() and Here()
    HQ.Piles.Refresh(house and not job)
    HQ.PickUp.Button(house and not job)
    HQ.Back.Refresh(HQ.Homes.icon and not HQ.Homes.icon:IsHidden() and not job)      -- in any home of yours, ticked or not
    if not house or job or pull then
        closer:SetHidden(true)
        caller:SetHidden(true)
        out:SetHidden(true)
        away:SetHidden(true)
        return
    end
    local here, missing = Standing(), false
    for _, id in ipairs(Wanted(here)) do if not here[id] then missing = true end end
    out:SetHidden(not missing)
    away:SetHidden(#Mine(house, here) == 0)
    -- only a banker he brought himself is his to send out
    local banker = BankerHere(here)
    caller:SetHidden(not IsSmall(house) or #Mine(house, here) == 0 or banker ~= nil and not ((HQ.sv.setout or {})[house] or {})[banker])
    caller:SetText(banker and "Send the banker out" or "Call the banker")
    closer:SetHidden(missing or #Mine(house, here) == 0)      -- it takes the place of "Set out the stores"
end

local function Button(name, text, tip, run, ...)
    local b = CreateControlFromVirtual(EV .. name, HQ.Homes.icon, "ZO_DefaultButton")
    b:SetDimensions(210, 28)
    b:ClearAnchors()
    b:SetAnchor(...)
    b:SetText(text)
    b:SetHidden(true)
    b:SetHandler("OnClicked", run)
    b:SetHandler("OnMouseEnter", function(self)
        InitializeTooltip(InformationTooltip, self, BOTTOM, 0, -8)
        SetTooltipText(InformationTooltip, tip)
    end)
    b:SetHandler("OnMouseExit", function() ClearTooltip(InformationTooltip) end)
    return b
end

function C.Start()
    out = Button("Out", "Set out the stores", "Stand somewhere open and level, away from the entrance; indoors, in the middle of the room. Your vault, a banker and your storage chests are set in a circle around you. He asks first how much room there is.",
        C.SetOut, BOTTOMRIGHT, HQ.Homes.icon, TOPRIGHT, 0, -6)
    away = Button("Away", "Put the stores away", "Puts away only what he set out here himself. Everything inside your chests stays safe.",
        C.PutAway, BOTTOMRIGHT, HQ.Homes.icon, TOPRIGHT, 0, -38)
    closer = Button("CloserButton", "Bring them closer", "Won't a chest open? Then it stands too far into a wall or a fireplace. Each press brings the vault and the chests he set out a small step closer to the middle.",
        C.Closer, BOTTOMRIGHT, HQ.Homes.icon, TOPRIGHT, 0, -6)
    caller = Button("Caller", "Call the banker", "In a small room the banker waits outside, or his Talk would get in the way of every chest. Call him when it is his turn, and send him out again afterwards.",
        C.Banker, BOTTOMRIGHT, HQ.Homes.icon, TOPRIGHT, 0, -166)
    C.out, C.away, C.closer, C.caller = out, away, closer, caller
    EVENT_MANAGER:RegisterForEvent(EV, EVENT_HOUSING_FURNITURE_PLACED, function(_, _, id)
        if job and not job.away and job.waiting and job.waiting.id == id then Done(id) end
    end)
    EVENT_MANAGER:RegisterForEvent(EV, EVENT_HOUSING_FURNITURE_REMOVED, function(_, _, id)
        if job and job.away and job.waiting and job.waiting.id == id then Done(id) end
    end)
    EVENT_MANAGER:RegisterForEvent(EV, EVENT_HOUSING_EDITOR_REQUEST_RESULT, function(_, result)
        if result ~= HOUSING_REQUEST_RESULT_SUCCESS then Failed(result) end
    end)
end
