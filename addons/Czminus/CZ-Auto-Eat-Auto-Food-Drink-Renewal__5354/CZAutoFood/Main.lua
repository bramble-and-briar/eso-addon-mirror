-- CZ Auto Food | @CZminus | Original implementation, AI-assisted
local NAME = "CZAutoFood"
local A = {}
local DEFAULTS = {
    enabled = false, target = nil, language = "auto", notify = true,
    switchPolicy = "early", renewalMinutes = 5, switching = false, guard = false,
}
local TEXT = {
 en = {
    start="Consume Automatically", pause="Pause Automatic Consumption",
    resume="Resume Automatic Consumption",
    enabled="Automatic consumption enabled: %s", paused="Automatic consumption paused.",
    renewed="Automatically consumed: %s", missing="Out of selected food/drink: %s. Waiting for restock.",
    unclear="Automatic consumption paused: the food buff could not be confirmed. Check your active effects and resume manually.",
    blocked="Automatic consumption paused: ESO rejected repeated item-use requests. Resume when ready.",
    changed="The selected item changed. Please right-click it again.",
    noTarget="Choose a food or drink in your backpack first.",
    language="Language", langAuto="Game language", langEN="English", langZH="中文",
    chat="Chat notification after automatic consumption", chattip="Print the item name only after a renewed food/drink buff is confirmed.",
    renewal="Normal renewal timing", renewaltip="Select when to renew the current food or drink buff. Combat always defers consumption until it is safe.",
    switch="When switching automatic food/drink", early="Renew when 5 minutes remain",
    expire="Wait until the current buff expires", immediate="Use the new selection immediately",
    switchtip="Only applies when an already-enabled target is replaced. Manually eaten food still has priority. Ordinary renewals follow the separate timing setting.",
    state="Selected food/drink", none="None", active="Active", inactive="Paused",
    control="Automatic consumption", controltip="Select a food/drink with the backpack right-click menu. This toggle pauses or resumes the selected item.",
    help="Right-click a backpack food or drink. Automatically renews at the selected timing, outside combat. /czfood status, pause, resume.",
    status="%s: %s | current food buff: %s", notime="none", minutes="%d min %02d sec",
    error="Automatic consumption paused due to an invalid buff response.",
    wait="A previous food-use request is still being checked. Try again in a few seconds.",
 },
 zh = {
    start="自动食用", pause="暂停自动食用", resume="恢复自动食用",
    enabled="已启用自动食用：%s", paused="已暂停自动食用。",
    renewed="已自动食用：%s", missing="背包中已没有指定食物/饮品：%s，等待补货。",
    unclear="未能确认食物增益已刷新，已暂停自动食用，避免浪费。请检查增益后手动恢复。",
    blocked="游戏多次拒绝物品使用请求，已暂停自动食用。准备好后可恢复。",
    changed="物品已变动，请重新右键选择。",
    noTarget="请先在背包右键选定食物或饮品。",
    language="语言", langAuto="跟随游戏", langEN="English", langZH="中文",
    chat="自动食用后在聊天框提醒", chattip="确认食物/饮品增益刷新后，在聊天框显示物品名称。",
    renewal="普通自动续食时机", renewaltip="选择当前食物或饮品增益何时续食，战斗中会等待脱战及安全条件。",
    switch="切换自动食用目标时", early="当前增益剩余不足5分钟时使用",
    expire="等待当前增益完全结束后使用", immediate="立即使用新选定的食物",
    switchtip="仅用于替换已经启用的自动食用目标。手动吃其他食物仍优先，普通续食遵循单独设置的续食时机。",
    state="当前指定的食物/饮品", none="未选择", active="已启用", inactive="已暂停",
    control="自动食用开关", controltip="在背包右键选定食物或饮品；此开关用于暂停或恢复指定物品。",
    help="右键背包食物或饮品。按选定的续食时机，脱战且满足安全条件时自动续食。/czfood status、pause、resume。",
    status="%s：%s｜当前食物增益：%s", notime="无", minutes="%d分%02d秒",
    error="食物增益读取异常，已暂停自动食用。",
    wait="正在确认上一次食用结果，请稍后再选择。",
 },
}
local UPDATE = NAME .. "_Monitor"
local SWITCH_EARLY, INTERVAL = 300, 1500
local function renewalThreshold() return (A.db.renewalMinutes or 5)*60 end
local function now() return GetFrameTimeSeconds() end
local function epoch() return GetTimeStamp() end
local function lang()
    local v = A.db and A.db.language or "auto"
    if v == "zh" or v == "en" then return v end
    local code = string.lower(GetCVar("language.2") or "")
    return (code == "zh" or code == "zh-cn" or code == "zh-tw" or code == "zhcn" or code == "zhtw") and "zh" or "en"
end
local function tr(k, ...) return string.format(TEXT[lang()][k] or TEXT.en[k] or k, ...) end
local function say(k, ...) d("|cD9BA77CZ Auto Food|r: " .. tr(k, ...)) end
local function shownName()
    if not A.db.target then return tr("none") end
    local link = A.db.target.link
    local name = type(link) == "string" and GetItemLinkName(link)
    if type(name) == "string" and name ~= "" then return zo_strformat(SI_TOOLTIP_ITEM_NAME, name) end
    return A.db.target.name or tr("none")
end
local function itemKey(link)
    if type(link) ~= "string" or link == "" then return nil end
    local id = GetItemLinkItemId(link)
    if not id or id <= 0 then return nil end
    return table.concat({ id, GetItemLinkRequiredLevel(link) or 0,
        GetItemLinkRequiredChampionPoints(link) or 0, GetItemLinkFunctionalQuality(link) or 0 }, ":")
end
local function selected(link) return A.db.target and itemKey(link) == A.db.target.key end
local function eligible(bag, slot, link)
    if bag ~= BAG_BACKPACK or type(slot) ~= "number" or not link or link == "" then return false end
    local kind = GetItemLinkItemType(link)
    if kind ~= ITEMTYPE_FOOD and kind ~= ITEMTYPE_DRINK then return false end
    if not IsItemConsumable(bag, slot) then return false end
    if not A.food:IsConsumableItem(bag, slot, true) then return false end
    -- XP drinks are not stat food. Exclude common English/Chinese descriptions even if
    -- an older library includes the item; any unconfirmed effect pauses after one attempt.
    local _, header, desc = GetItemLinkOnUseAbilityInfo(link)
    local s = string.lower((GetItemLinkName(link) or "") .. " " .. (header or "") .. " " .. (desc or ""))
    if s:find("experience", 1, true) or s:find("经验", 1, true) or s:find("經驗", 1, true)
        or s:find("psijic ambrosia", 1, true) then return false end
    return itemKey(link) ~= nil
end
local function foodBuff()
    local active, left, ability = A.food:IsFoodBuffActiveAndGetTimeLeft("player")
    if type(active) ~= "boolean" then return nil end
    if not active then return false, 0, nil end
    if type(left) ~= "number" or left ~= left or left < 0 then return nil end
    return true, left, ability
end
local function clearSwitch()
    A.db.switching, A.db.switchAbility, A.db.switchEnd = false, nil, nil
end
local function pause(reason)
    A.db.enabled = false
    if reason ~= "paused" then A.db.guard = false; A.pending = nil end
    A.manualCheck=nil; A.manualCheckCombat=nil; A.resumeProbe=nil; A.resumeUrgent=nil
    clearSwitch()
    EVENT_MANAGER:UnregisterForUpdate(UPDATE)
    if reason then say(reason) end
end
local function safe()
    if not A.ready or A.tribute or IsUnitInCombat("player") or IsUnitDeadOrReincarnating("player") then return false end
    local scene = SCENE_MANAGER:GetCurrentScene()
    local n = scene and scene:GetName()
    -- No inventory, bank, crafting, conversations, Tribute, scrying, housing editor etc.
    if n ~= "hud" and n ~= "hudui" then return false end
    if IsMounted() or IsUnitSwimming("player") or IsUnitInAir("player") or IsBlockActive()
       or IsPlayerGroundTargeting() or GetUnitStealthState("player") ~= STEALTH_STATE_NONE then return false end
    if IsPlayerMoving() then return false end
    return true
end
local function findTarget()
    local total, choice = 0, nil
    for slot=0,GetBagSize(BAG_BACKPACK)-1 do
        local link = GetItemLink(BAG_BACKPACK, slot)
        if selected(link) and eligible(BAG_BACKPACK, slot, link) then
            local count = GetSlotStackSize(BAG_BACKPACK, slot)
            if count and count > 0 then
                total = total + count
                local usable, onlyQuick = IsItemUsable(BAG_BACKPACK, slot)
                local remain = GetItemCooldownInfo(BAG_BACKPACK, slot)
                if not choice and usable and not onlyQuick and (remain or 0) <= 0 then choice = slot end
            end
        end
    end
    return choice,total
end
local function becameNewBuff(p, active, left, id)
    if not active or left <= 0 then return false end
    if not p.active then return true end
    local expected = math.max(0,p.left-(now()-p.at))
    return left > expected + 5 or (id and p.id and id ~= p.id)
end
-- Combat is a deferral, not a failure. Suspend the confirmation clock,
-- even if the player entered combat just after a secure item-use request.
local function deferCombat()
    A.combatDeferred=true
    A.safeSince=nil; A.failed=0
    if A.pending then A.pending.combatDeferred=true end
    if A.manualCheck then A.manualCheckCombat=true end
end
local function leaveCombat(t)
    if not A.combatDeferred then return end
    A.combatDeferred=nil
    A.safeSince=nil
    A.waitUntil=(A.resumeProbe or A.resumeUrgent) and not A.pending and not A.db.guard and t or t+3
    if A.pending then A.pending.deadline=t+12; A.pending.combatDeferred=true end
    if A.manualCheck then
        A.manualCheck=t+5; A.manualCheckCombat=true
        A.waitUntil=t+5
    end
end
local function tick()
    if not A.db.enabled or not A.db.target or not A.ready then return end
    local t = now()
    if IsUnitInCombat("player") then deferCombat(); return end
    leaveCombat(t)
    if t < (A.waitUntil or 0) then return end
    local active, left, id = foodBuff()
    if active == nil then
        if IsUnitInCombat("player") then deferCombat(); return end
        pause("error"); return
    end
    if IsUnitInCombat("player") then deferCombat(); return end
    -- An explicit resume immediately reads the currently recognized buff.
    -- Only absence permits the one-shot urgent path; pending attempts and
    -- the persisted anti-waste guard always take precedence.
    if A.resumeProbe then
        A.resumeProbe=nil
        A.resumeUrgent=(not active) and not A.pending and not A.db.guard or nil
    end
    if active then A.resumeUrgent=nil end
    if A.manualCheck then
        if t < A.manualCheck then return end
        local deferred=A.manualCheckCombat
        A.manualCheck=nil; A.manualCheckCombat=nil
        if not active and not deferred then pause("unclear"); return end
    end

    -- On reload after a use attempt, never consume repeatedly on unverified data.
    if A.db.guard and not A.pending then
        if active and left > renewalThreshold() then A.db.guard = false
        else pause("unclear"); return end
    end
    if A.pending then
        local p=A.pending
        local _,count=findTarget()
        if count < p.count and becameNewBuff(p,active,left,id) then
            A.pending, A.db.guard, A.failed, A.missing = nil,false,0,false
            clearSwitch()
            A.waitUntil = t + 4
            if A.db.notify then say("renewed",p.name) end
        elseif t >= p.deadline then
            if p.combatDeferred and count==p.count then
                -- A combat-interrupted request that did not consume anything
                -- should not be treated as a failure. Require unchanged exact
                -- inventory slot as well as unchanged total; uncertain item
                -- movement or depletion retains the anti-waste guard.
                local unchanged=selected(GetItemLink(BAG_BACKPACK,p.slot))
                    and GetSlotStackSize(BAG_BACKPACK,p.slot)==p.slotCount
                if unchanged then
                    A.pending,A.db.guard,A.failed,A.missing=nil,false,0,false
                    A.waitUntil=t+3; A.safeSince=nil
                    -- If a manual meal refreshed the buff, respect its clock.
                    if becameNewBuff(p,active,left,id) then clearSwitch() end
                else pause("unclear") end
            else
                -- Consumption without a confirmed renewal stays protected.
                pause("unclear")
            end
        end
        return
    end

    -- For explicit target replacement only. If the user manually eats another food
    -- after selecting the target, abandon override and respect that new buff's clock.
    local threshold = renewalThreshold()
    if A.db.switching then
        if not active then clearSwitch()
        elseif tostring(id or 0) ~= tostring(A.db.switchAbility or 0)
            or math.abs((epoch()+left)-(A.db.switchEnd or 0)) > 10 then clearSwitch()
        elseif A.db.switchPolicy == "expire" then threshold = 0
        elseif A.db.switchPolicy == "immediate" then threshold = math.huge
        else threshold = SWITCH_EARLY end
    end
    if active and left >= threshold and left > 0 then return end
    if not safe() then A.safeSince=nil; return end
    if not A.resumeUrgent then
        if not A.safeSince then A.safeSince=t; return end
        if t-A.safeSince<2 then return end
    end
    local slot,count=findTarget()
    if count == 0 then
        if not A.missing then A.missing=true; say("missing",shownName()) end
        A.waitUntil=t+15
        return
    end
    A.missing=false
    if slot == nil then A.waitUntil=t+4; return end
    -- Revalidate the exact current item and all safety conditions just before action.
    local link=GetItemLink(BAG_BACKPACK,slot)
    if not selected(link) or not eligible(BAG_BACKPACK,slot,link) or not safe() then return end
    local active2,left2,id2=foodBuff()
    if active2 == nil then
        if IsUnitInCombat("player") then deferCombat(); return end
        pause("error"); return
    end
    if active2 ~= active or id2 ~= id or (active2 and math.abs(left2-left)>2) then
        A.waitUntil=t+3; return
    end
    if active2 and left2>=threshold and left2>0 then return end
    if not safe() then
        if IsUnitInCombat("player") then deferCombat() end
        A.safeSince=nil; return
    end
    A.resumeUrgent=nil
    A.db.guard=true
    A.pending={count=count,slot=slot,slotCount=GetSlotStackSize(BAG_BACKPACK,slot),active=active2,left=left2,id=id2,at=t,deadline=t+12,name=shownName()}
    -- Public, protected API only. The client retains full authority to refuse this call.
    local accepted=CallSecureProtected("UseItem",BAG_BACKPACK,slot)
    if accepted == false then
        local combatInterrupted=IsUnitInCombat("player") or A.combatDeferred or (A.pending and A.pending.combatDeferred)
        A.pending,A.db.guard=nil,false
        if combatInterrupted then
            deferCombat(); A.failed=0
        else
            A.failed=(A.failed or 0)+1
            if A.failed>=3 then pause("blocked") else A.waitUntil=t+30 end
        end
    end
end
local function monitor()
    EVENT_MANAGER:UnregisterForUpdate(UPDATE)
    if A.db.enabled and A.db.target then
        EVENT_MANAGER:RegisterForUpdate(UPDATE,INTERVAL,tick)
    end
end
local function resume()
    if not A.db.target then say("noTarget"); return end
    A.db.enabled=true
    A.failed,A.missing,A.safeSince=0,false,nil
    clearSwitch()
    A.waitUntil=now(); A.safeSince=nil; A.manualCheck=nil; A.manualCheckCombat=nil
    A.resumeProbe=true; A.resumeUrgent=nil
    monitor()
    say("enabled",shownName())
    -- Scan immediately even if invoked from the context menu. In inventory
    -- the normal safety guard defers use until the first eligible HUD tick.
    tick()
end
local function selectFood(key,slot)
    local link=GetItemLink(BAG_BACKPACK,slot)
    if itemKey(link)~=key or not eligible(BAG_BACKPACK,slot,link) then say("changed"); return end
    if selected(link) then
        if A.db.enabled then pause("paused") else resume() end
        return
    end
    if A.pending or A.db.guard then
        if selected(link) then resume() else say("wait") end
        return
    end
    local switching=A.db.enabled and A.db.target and A.db.target.key~=key
    local active,left,id=foodBuff()
    A.db.target={key=key,link=link,name=GetItemLinkName(link)}
    A.db.enabled=true
    -- Any previous in-flight request was handled by the guard above.
    A.pending,A.db.guard,A.failed,A.missing=nil,false,0,false
    clearSwitch()
    if switching and active then
        A.db.switching=true
        A.db.switchAbility=id or 0
        A.db.switchEnd=epoch()+left
    end
    A.waitUntil=now()+3; A.safeSince=nil; A.manualCheck=nil; A.resumeProbe=nil; A.resumeUrgent=nil
    monitor()
    say("enabled",shownName())
end
local function updateStrings()
    ZO_CreateStringId("SI_CZAUTOFOOD_START",tr("start"))
    ZO_CreateStringId("SI_CZAUTOFOOD_PAUSE",tr("pause"))
    ZO_CreateStringId("SI_CZAUTOFOOD_RESUME",tr("resume"))
end
local function contextMenu(inventorySlot, slotActions)
    local bag,slot=ZO_Inventory_GetBagAndIndex(inventorySlot)
    if bag~=BAG_BACKPACK or type(slot)~="number" then return end
    local link=GetItemLink(bag,slot)
    if not eligible(bag,slot,link) then return end
    local key=itemKey(link)
    local same=selected(link)
    local sid= same and (A.db.enabled and SI_CZAUTOFOOD_PAUSE or SI_CZAUTOFOOD_RESUME) or SI_CZAUTOFOOD_START
    slotActions:AddCustomSlotAction(sid,function() selectFood(key,slot) end,"")
end
local function status()
    local active,left=foodBuff()
    local time=active and tr("minutes",math.floor(left/60),math.floor(left%60)) or tr("notime")
    say("status",A.db.enabled and tr("active") or tr("inactive"),shownName(),time)
end
local function settings()
    local lam=LibAddonMenu2
    local panel=lam:RegisterAddonPanel(NAME.."Settings",{
        type="panel",name="CZ Auto Food",displayName="CZ Auto Food / 自动食用",
        author="@CZminus",version="1.0.2",registerForRefresh=true
    })
    local langs={"auto","en","zh"}
    local modes={"early","expire","immediate"}
    lam:RegisterOptionControls(NAME.."Settings",{
        {type="description",text=function() return tr("help") end},
        {type="description",title=function() return tr("state") end,text=function() return shownName() end},
        {type="checkbox",name=function() return tr("control") end,tooltip=function() return tr("controltip") end,
            getFunc=function() return A.db.enabled end,setFunc=function(v) if v then resume() else pause("paused") end end,
            disabled=function() return A.db.target==nil end},
        {type="checkbox",name=function() return tr("chat") end,tooltip=function() return tr("chattip") end,
            getFunc=function() return A.db.notify end,setFunc=function(v) A.db.notify=v end,default=true},
        {type="dropdown",name=function() return tr("switch") end,tooltip=function() return tr("switchtip") end,
            choices={"5 min before / 提前5分钟","After expiry / 完全到期","Immediately / 立即"},choicesValues=modes,
            getFunc=function() return A.db.switchPolicy end,setFunc=function(v) A.db.switchPolicy=v; A.waitUntil=now()+3 end,default="early"},
        {type="dropdown",name=function() return tr("renewal") end,tooltip=function() return tr("renewaltip") end,
            choices={"5 min before / 提前5分钟","10 min before / 提前10分钟","After expiry / 完全到期"},choicesValues={5,10,0},
            getFunc=function() return A.db.renewalMinutes end,setFunc=function(v)
                if v==5 or v==10 or v==0 then A.db.renewalMinutes=v; A.safeSince=nil; A.waitUntil=now()+3 end
            end,default=5},
        {type="dropdown",name=function() return tr("language") end,
            choices={"Game language / 跟随游戏","English","中文"},choicesValues=langs,
            getFunc=function() return A.db.language end,setFunc=function(v)
                A.db.language=v
                A.stringVersion=(A.stringVersion or 1)+1
                SafeAddString(SI_CZAUTOFOOD_START,tr("start"),A.stringVersion)
                SafeAddString(SI_CZAUTOFOOD_PAUSE,tr("pause"),A.stringVersion)
                SafeAddString(SI_CZAUTOFOOD_RESUME,tr("resume"),A.stringVersion)
            end,default="auto"},
    })
end
local function loaded(_, addon)
    if addon~=NAME then return end
    EVENT_MANAGER:UnregisterForEvent(NAME,EVENT_ADD_ON_LOADED)
    A.food=LibFoodDrinkBuff
    A.db=ZO_SavedVars:NewCharacterIdSettings("CZAutoFoodSavedVariables",1,nil,DEFAULTS,GetWorldName())
    if type(A.db.target)~="table" or type(A.db.target.key)~="string" then A.db.target=nil; A.db.enabled=false; A.db.guard=false end
    if A.db.switchPolicy~="early" and A.db.switchPolicy~="expire" and A.db.switchPolicy~="immediate" then A.db.switchPolicy="early" end
    if A.db.renewalMinutes~=5 and A.db.renewalMinutes~=10 and A.db.renewalMinutes~=0 then A.db.renewalMinutes=5 end
    A.ready=false
    updateStrings()
    LibCustomMenu:RegisterContextMenu(contextMenu,LibCustomMenu.CATEGORY_PRIMARY)
    settings()
    SLASH_COMMANDS["/czfood"]=function(args)
        local cmd=string.lower((args or ""):match("^%s*(%S+)") or "status")
        if cmd=="pause" or cmd=="off" then pause("paused")
        elseif cmd=="resume" or cmd=="on" then resume()
        elseif cmd=="status" then status()
        else say("help") end
    end
    EVENT_MANAGER:RegisterForEvent(NAME,EVENT_PLAYER_ACTIVATED,function()
        A.ready=true; A.safeSince=nil; A.waitUntil=A.resumeProbe and now() or now()+4; monitor(); if A.resumeProbe then tick() end
    end)
    EVENT_MANAGER:RegisterForEvent(NAME,EVENT_PLAYER_DEACTIVATED,function()
        A.ready=false; A.safeSince=nil; EVENT_MANAGER:UnregisterForUpdate(UPDATE)
    end)
    -- The combat event also catches very short combat transitions between
    -- monitor ticks. The polling guard remains a fallback.
    if EVENT_PLAYER_COMBAT_STATE then
        EVENT_MANAGER:RegisterForEvent(NAME,EVENT_PLAYER_COMBAT_STATE,function(_,inCombat)
            if inCombat and (A.db.enabled or A.pending) then deferCombat() end
        end)
    end
    EVENT_MANAGER:RegisterForEvent(NAME,EVENT_TRIBUTE_GAME_FLOW_STATE_CHANGE,function(_,state)
        A.tribute=state~=TRIBUTE_GAME_FLOW_STATE_INACTIVE; A.safeSince=nil
    end)
    EVENT_MANAGER:RegisterForEvent(NAME,EVENT_EFFECT_CHANGED,function(_,changeType,_,_,unitTag,_,_,_,_,_,_,_,_,_,_,abilityId)
        if A.db.enabled and not A.pending and unitTag=="player" and type(abilityId)=="number" and A.food:IsAbilityAFoodOrDrinkBuff(abilityId) then
            A.waitUntil=math.max(A.waitUntil or 0,now()+3); A.safeSince=nil
        end
    end)
    EVENT_MANAGER:AddFilterForEvent(NAME,EVENT_EFFECT_CHANGED,REGISTER_FILTER_UNIT_TAG,"player")
    EVENT_MANAGER:RegisterForEvent(NAME,EVENT_INVENTORY_ITEM_USED,function(_,category)
        if not A.db.enabled or A.pending then return end
        if category==ITEM_SOUND_CATEGORY_FOOD or category==ITEM_SOUND_CATEGORY_DRINK or category==ITEM_SOUND_CATEGORY_BREAD
            or category==ITEM_SOUND_CATEGORY_MEAT or category==ITEM_SOUND_CATEGORY_STEW then
            -- A manual meal wins even during a pending "immediately replace" mode.
            clearSwitch()
            A.manualCheck=now()+5
            A.manualCheckCombat=IsUnitInCombat("player") or A.combatDeferred or nil
            A.waitUntil=math.max(A.waitUntil or 0,A.manualCheck)
            A.safeSince=nil
        end
    end)
end
EVENT_MANAGER:RegisterForEvent(NAME,EVENT_ADD_ON_LOADED,loaded)
