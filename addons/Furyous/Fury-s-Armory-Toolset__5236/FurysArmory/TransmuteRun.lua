-- Fury's Armory Toolset: the run at a transmute station, one piece after the other. See TransmuteWindow.lua.

local A = FurysArmory
local I = A.transmuteInner
local Clean, FindByUid, GlyphListen, EnchantCheck, Picked = I.Clean, I.FindByUid, I.GlyphListen, I.EnchantCheck, I.Picked
local Hint = I.Hint

local EVENT_NAME = A.name .. "Transmute"

-- Running: one piece at a time, each waits for the game's answer
local function BagUids()
    local seen = {}
    for slot = 0, GetBagSize(BAG_BACKPACK) - 1 do
        if GetItemLink(BAG_BACKPACK, slot) ~= "" then
            seen[Id64ToString(GetItemUniqueId(BAG_BACKPACK, slot))] = true
        end
    end
    return seen
end

local function Finish(stopText)
    local r = I.run
    I.run = nil
    EVENT_MANAGER:UnregisterForEvent(EVENT_NAME .. "Run", EVENT_RETRAIT_RESPONSE)
    EVENT_MANAGER:UnregisterForEvent(EVENT_NAME .. "Run", EVENT_RECONSTRUCT_RESPONSE)
    if stopText then
        A.Msg(zo_strformat(GetString(SI_FURYSARMORY_TM_STOPPED), r.list[r.i] and r.list[r.i].row.name or "", stopText))
    end
    A.Msg(zo_strformat(GetString(SI_FURYSARMORY_TM_DONE), r.done, #r.list))
    A.HideTransmute()
    -- the new pieces go on, and the glyphs after them
    local id = A.Char().current
    if r.done > 0 and id then zo_callLater(function() A.LoadGear(id) end, 500) end
    zo_callLater(function() A.GlyphRun() end, 4000)
end

local tokenSeq = 0   -- one count for every run, so an old run's 15 s timer never matches a new run
local Step
local function Next() zo_callLater(function() Step() end, 400) end

local function Timeout(token)
    zo_callLater(function()
        if I.run and I.run.token == token then Finish(GetString(SI_FURYSARMORY_TM_NO_ANSWER)) end
    end, 15000)
end

Step = function()
    if not I.run then return end
    I.run.i = I.run.i + 1
    local job = I.run.list[I.run.i]
    if not job then Finish() return end
    -- names the first piece not made
    if I.run.stop then
        Finish(GetString(SI_FURYSARMORY_TM_STOP_REASON)) return
    end
    tokenSeq = tokenSeq + 1
    I.run.token = tokenSeq
    Hint(zo_strformat(GetString(SI_FURYSARMORY_TM_WORKING), I.run.i, #I.run.list, job.row.name))
    if job.kind == "retrait" then
        local bag, slot = job.row.item.bag, job.row.item.slot
        if Id64ToString(GetItemUniqueId(bag, slot)) ~= job.row.item.u then
            bag, slot = FindByUid(job.row.item.u)
        end
        if not bag then Finish(GetString(SI_FURYSARMORY_TM_MOVED)) return end
        job.bag, job.slot = bag, slot
        RequestItemTraitChange(bag, slot, job.row.d.tr)
    else
        job.before = BagUids()
        RequestItemReconstruction(job.o.piece, job.row.d.tr, job.row.q or job.o.min, job.o.cur)
    end
    Timeout(I.run.token)
end

local function OnRetrait(_, code)
    local job = I.run and I.run.list[I.run.i]
    if not job or job.kind ~= "retrait" then return end
    I.run.token = nil
    if code ~= RETRAIT_RESPONSE_SUCCESS then Finish(Clean(GetString("SI_RETRAITRESPONSE", code))) return end
    I.run.done = I.run.done + 1
    EnchantCheck(job.bag, job.slot, job.row.d)
    Next()
end

local function OnRebuild(_, code)
    local job = I.run and I.run.list[I.run.i]
    if not job or job.kind ~= "rebuild" then return end
    I.run.token = nil
    if code ~= RECONSTRUCT_RESPONSE_SUCCESS then
        Finish(Clean(GetString("SI_RECONSTRUCTRESPONSE", code)))
        return
    end
    I.run.done = I.run.done + 1
    -- the new piece: in the bag now, not there before, right set and slot
    zo_callLater(function()
        for slot = 0, GetBagSize(BAG_BACKPACK) - 1 do
            local link = GetItemLink(BAG_BACKPACK, slot)
            if link ~= "" and not job.before[Id64ToString(GetItemUniqueId(BAG_BACKPACK, slot))]
                and (select(6, GetItemLinkSetInfo(link, false))) == job.row.d.set and A.PieceFits(link, job.row.d.e) then
                EnchantCheck(BAG_BACKPACK, slot, job.row.d)
                break
            end
        end
        if I.run then Step() end
    end, 400)
end

function A.TransmuteGo()
    if I.run or not I.rows then return end
    local list = {}
    for _, row in ipairs(I.rows) do
        local o = Picked(row)
        if o then list[#list + 1] = { row = row, kind = o.kind, o = o } end
    end
    if #list == 0 then return end
    I.run = { list = list, i = 0, done = 0 }
    EVENT_MANAGER:RegisterForEvent(EVENT_NAME .. "Run", EVENT_RETRAIT_RESPONSE, OnRetrait)
    EVENT_MANAGER:RegisterForEvent(EVENT_NAME .. "Run", EVENT_RECONSTRUCT_RESPONSE, OnRebuild)
    I.Draw()
    Step()
end

-- Switches
function A.TransmuteOn() return A.IsOn() and A.SV().transmute == true end

local stationListening = false
local glyphCheckLater = false
function A.TransmuteListen()
    local on = A.TransmuteOn()
    if on ~= stationListening then
        stationListening = on
        if on then
            EVENT_MANAGER:RegisterForEvent(EVENT_NAME, EVENT_RETRAIT_STATION_INTERACT_START, function()
                zo_callLater(function() A.ShowTransmute(true) end, 300)
            end)
        else
            EVENT_MANAGER:UnregisterForEvent(EVENT_NAME, EVENT_RETRAIT_STATION_INTERACT_START)
            A.HideTransmute()
        end
    end
    -- pieces still waiting for a glyph from before a reload At load the character's data is still
    -- packed; it is looked at a few seconds after arriving instead (unpacking it at load was a third
    -- of a second of the freeze)
    if A.IsOn() and A.CharAsleep() then
        if not glyphCheckLater then
            glyphCheckLater = true
            EVENT_MANAGER:RegisterForEvent(EVENT_NAME .. "Later", EVENT_PLAYER_ACTIVATED, function()
                EVENT_MANAGER:UnregisterForEvent(EVENT_NAME .. "Later", EVENT_PLAYER_ACTIVATED)
                zo_callLater(function() A.TransmuteListen() end, 5000)
            end)
        end
        return
    end
    if A.IsOn() and A.Char().glyphs then GlyphListen(true) else GlyphListen(false) end
end
