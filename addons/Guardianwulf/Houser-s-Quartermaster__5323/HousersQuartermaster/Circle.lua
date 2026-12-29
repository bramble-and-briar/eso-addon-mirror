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
local job, out, away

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
local function Wanted(here)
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
    Add(banker)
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
    local angle, radius = slot * 2 * math.pi / job.slots, job.radius + (IsBanker(id) and BANKER_OUT or 0)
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
    if not house or job then return end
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
    local _, x, y, z = GetUnitRawWorldPosition("player")
    job = { house = house, away = isAway, list = list, index = 0, count = 0, failed = 0, noRoom = 0, nextAt = 0,
        x = x, y = y, z = z, slots = slots, radius = slots and math.max(240, slots * 33) }
    Say(HQ.Say(isAway and "circleclearing" or "circlesetting"))
    C.Refresh()
    EVENT_MANAGER:RegisterForUpdate(EV, TICK_MS, Tick)
end

function C.SetOut() Begin(false) end
function C.PutAway() Begin(true) end
function C.IsBusy() return job ~= nil end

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
    if not house or job then
        out:SetHidden(true)
        away:SetHidden(true)
        return
    end
    local here, missing = Standing(), false
    for _, id in ipairs(Wanted(here)) do if not here[id] then missing = true end end
    out:SetHidden(not missing)
    away:SetHidden(#Mine(house, here) == 0)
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
    out = Button("Out", "Set out the stores", "Stand somewhere open and level, away from the entrance. Your vault, a banker and your storage chests are set in a circle around you.",
        C.SetOut, BOTTOMRIGHT, HQ.Homes.icon, TOPRIGHT, 0, -6)
    away = Button("Away", "Put the stores away", "Puts away only what he set out here himself. Everything inside your chests stays safe.",
        C.PutAway, BOTTOMRIGHT, HQ.Homes.icon, TOPRIGHT, 0, -38)
    C.out, C.away = out, away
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
