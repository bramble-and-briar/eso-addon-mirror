local W=WritLedger
local A,P,E=CRAFTING_TYPE_ALCHEMY,CRAFTING_TYPE_PROVISIONING,CRAFTING_TYPE_ENCHANTING
local calls={[A]="CraftAlchemyItem",[P]="CraftProvisionerItem",[E]="CraftEnchantingItem"}
local session=0
local gearVisit
local function stop(msg)
    session=session+1
    W.brewing=false
    W.station=nil
    W.inFlight=nil
    gearVisit=nil
    if msg then W.message(msg) end
    W.changed()
end
W.stopBrewing=stop
local function atBench()
    return W.online and W.auto(W.stations[W.station]) and GetCraftingInteractionType()==W.station
        and not IsUnitInCombat("player") and not IsUnitDead("player")
end
-- Never issue the next call until ESO confirms the preceding one. Re-read
-- every slot after a completion, including relocated bank and craft stacks.
local function alchemy(job,s)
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

local function cook(job,s)
    local spec=job.group.spec
    local li,ri=spec.list,spec.recipe
    local known,_,count,_,_,_,skill,id=GetRecipeInfo(li,ri)
    if not known or skill~=P or id~=spec.result or count~=#spec.parts then return end
    if W.productKey(GetRecipeResultItemLink(li,ri,LINK_STYLE_DEFAULT))~=job.group.key then return end
    local limit=GetMaxIterationsPossibleForRecipe(li,ri)
    local n=math.min(job.count,limit or 0)
    for i,part in ipairs(spec.parts) do
        -- Provisioning consumes from shared stock without specifying slots.
        -- Never risk selecting a protected copy of the ingredient.
        if s.excluded[part.id] then return nil,nil,"Move held or stolen recipe ingredients first." end
        if GetItemLinkItemId(GetRecipeIngredientItemLink(li,ri,i,LINK_STYLE_DEFAULT))~=part.id
            or GetRecipeIngredientRequiredQuantity(li,ri,i)~=part.n then return end
        n=math.min(n,math.floor((s.stock[part.id] or 0)/part.n))
    end
    if n<1 then return end
    local qty=GetRecipeResultQuantity(li,ri,n)
    if qty~=n*spec.yield then return end
    return {li,ri,n},qty
end
local function enchant(job,s)
    local args,n={},math.min(job.count,GetNumBagFreeSlots(BAG_BACKPACK))
    for i,part in ipairs(job.group.spec.parts) do
        local loc=s.locations[part.id]
        if not loc or GetItemId(loc.bag,loc.slot)~=part.id then return end
        args[i*2-1],args[i*2]=loc.bag,loc.slot
        n=math.min(n,loc.n)
    end
    local limit=GetMaxIterationsPossibleForEnchantingItem(unpack(args))
    n=math.min(n,limit or 0)
    if n<1 then return end
    if not AreAllEnchantingRunesKnown(unpack(args)) then
        return nil,nil,"Translate these runes first."
    end
    local link=GetEnchantingResultingItemLink(args[1],args[2],args[3],args[4],args[5],args[6],LINK_STYLE_DEFAULT)
    if W.productKey(link)~=job.group.key or
        (job.group.spec.result and GetItemLinkItemId(link)~=job.group.spec.result) then
        return nil,nil,"Glyph tier or quality did not match."
    end
    args[7]=n
    return args,n
end
local prepare={[A]=alchemy,[P]=cook,[E]=enchant}
local function submit(request)
    W.inFlight=request
    W.render()
    zo_callLater(function()
        if W.inFlight==request then stop("No craft confirmation. Check your backpack.") end
    end,12500)
    local call,args=request.call,request.args
    if IsProtectedFunction(call) then
        if not CallSecureProtected(call,unpack(args)) then
            stop("ESO needs you to craft this batch manually.")
        end
    else
        _G[call](unpack(args))
    end
end
local pump
local function schedule(delay,tries)
    local token=session
    zo_callLater(function()
        if token==session and W.brewing and not W.inFlight then pump(tries or 0) end
    end,delay)
end
local function skipSet(action)
    gearVisit.pending=nil
    gearVisit.unavailable[action.set]=true
    gearVisit.reason=gearVisit.reason or ("Could not select "..action.setName..".")
    schedule(150)
end
pump=function(tries)
    if not atBench() then return stop() end
    if not W.indexed or IsAwaitingCraftingProcessResponse() or ZO_CraftingUtils_IsPerformingCraftProcess() then
        if tries>45 then return stop("Station busy. Reopen it to resume.") end
        return schedule(200,tries+1)
    end
    local p,s=W.refresh()
    if not p or p.total==0 then return stop() end
    local skill=W.station
    local k=W.stations[skill]
    if skill==P and W.readingRecipes() then
        if tries>45 then return stop("Reading recipes. Reopen the cooking fire.") end
        return schedule(200,tries+1)
    end
    if not W.crafts[k].gear and p.active and W.writQuest(false,k) then return stop("Finish your active "..W.crafts[k].name.." writ first.") end
    if not p.todo[k] then
        if p.counts[k] then return stop(p.warnings[1] or "No more work here. Check ready writs.") end
        return stop()
    end
    if skill==A and not p.skillOK then return stop("Check Solvent Proficiency and Laboratory Use.") end
    if not W.crafts[k].gear and GetNumBagFreeSlots(BAG_BACKPACK)<1 then return stop("Free a backpack slot, then reopen the station.") end
    if W.crafts[k].gear then
        local pending=gearVisit.pending
        if pending then
            if GetActiveConsolidatedSmithingItemSetId()~=pending.set then
                pending.polls=pending.polls+1
                if pending.polls>=12 then return skipSet(pending) end
                return schedule(250)
            end
            gearVisit.pending=nil
        end
        local action,why=W.prepareGear(p,s,k,gearVisit)
        if not action then return stop(why) end
        if action.wait then return schedule(250) end
        if action.switch then
            action.polls=0
            gearVisit.pending=action
            local call="SetActiveConsolidatedSmithingSetByIndex"
            if IsProtectedFunction(call) then
                if not CallSecureProtected(call,action.switch) then return skipSet(action) end
            else
                SetActiveConsolidatedSmithingSetByIndex(action.switch)
            end
            return schedule(250)
        end
        return submit(action)
    end
    local args,qty,chosen,reason
    for _,job in ipairs(p.jobs) do
        if job.group.craft==k then
            local why
            args,qty,why=prepare[skill](job,s)
            if args then chosen=job break end
            reason=reason or why
        end
    end
    if not args then
        for _,w in ipairs(p.writs) do
            if w.craft==k then reason=reason or w.reason or (w.spec and w.spec.warning) end
        end
        local hint=skill==E and "Check runes and Enchanting passives." or
            (skill==P and "Check ingredients, recipe and passives." or "Check reagents, traits and passives.")
        return stop(reason or hint)
    end
    local request={before=s,key=chosen.group.key,quantity=qty,skill=skill}
    request.call,request.args=calls[skill],args
    submit(request)
end

function W.stationOpened(_,skill,_,mode)
    if not W.auto(W.stations[skill]) or mode==CRAFTING_INTERACTION_MODE_UNIVERSAL_DECONSTRUCTION
        or not W.online or W.brewing or W.inFlight then return end
    session=session+1
    W.station=skill
    gearVisit={skipped={},unavailable={},retries={}}
    W.brewing=true
    W.notice=nil
    schedule(420)
end
function W.stationClosed(_,skill)
    if skill==W.station and W.brewing then
        -- An already-submitted combine may complete just after leaving.
        W.brewing=false
        session=session+1
        W.changed()
    end
end

function W.craftComplete(_,skill)
    if not W.stations[skill] then return end
    local r=W.inFlight
    if r and r.skill~=skill then return end
    if not r then W.changed() return end
    if r.settling then return end
    r.settling=true
    local n=GetNumLastCraftingResultItemsAndPenalty()
    if not r.gear and n and n>0 then
        local key=W.productKey(GetLastCraftingResultItemLink(1,LINK_STYLE_DEFAULT))
        if key and key~=r.key then return stop("Different item crafted. Queue stopped.") end
    end
    local function reconcile(attempt)
        if W.inFlight~=r then return end
        local now=W.scan()
        if r.gear then
            local ok,why=W.confirmGear(r,now)
            if not ok then
                if not why and attempt<10 then
                    zo_callLater(function() reconcile(attempt+1) end,170)
                    return
                end
                return stop(why or "Could not verify equipment. Check your backpack.")
            end
            W.inFlight=nil
            W.refresh()
            if W.brewing then schedule(300) else W.station=nil end
            return
        end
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
        if W.brewing then schedule(260) else W.station=nil end
    end
    zo_callLater(function() reconcile(0) end,120)
end
-- Only explicit, job-specific refusals can safely continue. An interrupt,
-- missing confirmation or uncertain result must still stop the station.
local function rejectedJob(code)
    return code and (code==CRAFTING_RESULT_FAIL_MATERIAL_REQUIREMENTS or code==CRAFTING_RESULT_FAIL_PATTERN_REQUIREMENTS
        or code==CRAFTING_RESULT_INVALID_MATERIAL or code==CRAFTING_RESULT_INVALID_PATTERN
        or code==CRAFTING_RESULT_INVALID_STYLE_MATERIAL or code==CRAFTING_RESULT_INVALID_TRAIT_MATERIAL
        or code==CRAFTING_RESULT_MUST_LEARN_STYLE or code==CRAFTING_RESULT_MUST_LEARN_TRAIT
        or code==CRAFTING_RESULT_NEEDS_SMITHING_MATERIAL or code==CRAFTING_RESULT_NEEDS_STYLE_MATERIAL
        or code==CRAFTING_RESULT_NEEDS_TRAIT_MATERIAL or code==CRAFTING_RESULT_NEED_COMPONENTS_FOR_CRAFT
        or code==CRAFTING_RESULT_NEED_REQUIREMENTS_FOR_CRAFT or code==CRAFTING_RESULT_ITEM_NOT_IMPROVABLE)
end
function W.craftFailed(_,code)
    local r=W.inFlight
    if not r then return end
    if r.gear and not r.settling and W.brewing and gearVisit and rejectedJob(code) then
        local why="Skipped equipment writ ("..tostring(code)..")."
        gearVisit.skipped[r.seal]=why
        gearVisit.reason=gearVisit.reason or why
        W.inFlight=nil
        return schedule(350)
    end
    stop("Craft failed ("..tostring(code).."). Reopen to retry.")
end
