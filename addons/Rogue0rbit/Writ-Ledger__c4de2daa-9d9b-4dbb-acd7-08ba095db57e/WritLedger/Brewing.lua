local W=WritLedger
local A=CRAFTING_TYPE_ALCHEMY
local session=0
local function stop(msg)
    session=session+1
    W.brewing=false
    W.inFlight=nil
    if msg then W.message(msg) end
    W.changed()
end
W.stopBrewing=stop
local function atBench()
    return W.online and W.sv.brew and GetCraftingInteractionType()==A
        and not IsUnitInCombat("player") and not IsUnitDead("player")
end
-- Never issue the next call until ESO confirms the preceding one. Re-read
-- every slot after a completion, including relocated bank and craft stacks.
local function prepare(job,s)
    local args,n={},job.count
    for i,id in ipairs(job.ingredients) do
        local loc=s.locations[id]
        if not loc or GetItemId(loc.bag,loc.slot)~=id then return end
        args[i*2-1],args[i*2]=loc.bag,loc.slot
        n=math.min(n,loc.n)
    end
    local _,_,rank=GetItemCraftingInfo(args[1],args[2])
    if rank and rank>GetNonCombatBonus(NON_COMBAT_BONUS_ALCHEMY_LEVEL) then return end
    -- The second return is a TradeskillResult (often 0), never a quantity.
    local limit=GetMaxIterationsPossibleForAlchemyItem(unpack(args))
    n=math.min(n,limit)
    if n<1 then return end
    local preview,quality=GetAlchemyResultingItemLink(args[1],args[2],args[3],args[4],
        args[5],args[6],args[7],args[8],LINK_STYLE_DEFAULT)
    if quality==PROSPECTIVE_ALCHEMY_RESULT_UNCRAFTABLE then return end
    if quality==PROSPECTIVE_ALCHEMY_RESULT_KNOWN then
        if W.productKey(preview)~=job.group.key then return end
    elseif quality==PROSPECTIVE_ALCHEMY_RESULT_UNKNOWN then
        -- An unlearned effect has no reliable full preview. Discover it once.
        n=1
    else
        return
    end
    local expected=GetAlchemyResultQuantity(args[1],args[2],n)
    if not expected or expected~=n*job.group.yield then return end
    args[9]=n
    return args,expected
end

local pump
local function schedule(delay,tries)
    local token=session
    zo_callLater(function()
        if token==session and W.brewing and not W.inFlight then pump(tries or 0) end
    end,delay)
end
pump=function(tries)
    if not atBench() then return stop() end
    if not W.indexed or IsAwaitingCraftingProcessResponse() or ZO_CraftingUtils_IsPerformingCraftProcess() then
        if tries>45 then return stop("Station busy. Reopen it to resume.") end
        return schedule(200,tries+1)
    end
    local p,s=W.refresh()
    if not p or p.total==0 then return stop() end
    if p.active then return stop("Finish your active Alchemy writ first.") end
    if #p.jobs==0 then
        return stop(#p.ready>0 and "Ready. Speak to Rolis Hlaalu." or "No supported writs to brew.")
    end
    if not p.skillOK then return stop("Check Solvent Proficiency and Laboratory Use.") end
    if GetNumBagFreeSlots(BAG_BACKPACK)<1 then return stop("Free a backpack slot, then reopen the station.") end
    local args,qty,chosen
    for _,job in ipairs(p.jobs) do
        args,qty=prepare(job,s)
        if args then chosen=job break end
    end
    if not args then
        return stop(p.missing>0 and "Buy the shortfalls, then reopen the station." or
            "Cannot verify recipe. Check skills and traits.")
    end
    local request={before=s,key=chosen.group.key,quantity=qty}
    W.inFlight=request
    W.render()
    zo_callLater(function()
        if W.inFlight==request then stop("No craft confirmation. Check your backpack.") end
    end,12500)
    if IsProtectedFunction("CraftAlchemyItem") then
        if not CallSecureProtected("CraftAlchemyItem",unpack(args)) then
            stop("ESO needs you to craft this batch manually.")
        end
    else
        CraftAlchemyItem(unpack(args))
    end
end

function W.stationOpened(_,skill,_,mode)
    if skill~=A or mode==CRAFTING_INTERACTION_MODE_UNIVERSAL_DECONSTRUCTION
        or not W.online or not W.sv.brew or W.brewing or W.inFlight then return end
    session=session+1
    W.brewing=true
    W.notice=nil
    schedule(420)
end
function W.stationClosed(_,skill)
    if skill==A and W.brewing then
        -- An already-submitted combine may complete just after leaving.
        W.brewing=false
        session=session+1
        W.changed()
    end
end

function W.craftComplete(_,skill)
    if skill~=A then return end
    local r=W.inFlight
    if not r then W.changed() return end
    if r.settling then return end
    r.settling=true
    local n=GetNumLastCraftingResultItemsAndPenalty()
    if n and n>0 then
        local key=W.productKey(GetLastCraftingResultItemLink(1,LINK_STYLE_DEFAULT))
        if key and key~=r.key then return stop("Different item crafted. Queue stopped.") end
    end
    local function reconcile(attempt)
        if W.inFlight~=r then return end
        local now=W.scan()
        local increase=(now.all[r.key] or 0)-(r.before.all[r.key] or 0)
        if increase<r.quantity and attempt<10 then
            zo_callLater(function() reconcile(attempt+1) end,170)
            return
        end
        if increase~=r.quantity then return stop("Output mismatch. Check your backpack.") end
        W.credit(r.before,now,r.key,increase)
        W.inFlight=nil
        local p,after=W.refresh()
        if not p or (after.products[r.key] or 0)<(r.before.products[r.key] or 0)+increase then
            return stop("Could not verify the crafter. Queue stopped.")
        end
        if W.brewing then schedule(260) end
    end
    zo_callLater(function() reconcile(0) end,120)
end
function W.craftFailed(_,code)
    if W.inFlight then stop("Craft failed ("..tostring(code).."). Reopen to retry.") end
end
