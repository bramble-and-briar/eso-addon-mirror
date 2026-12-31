local W,events=WritLedger,EVENT_MANAGER
local defaults={
    alchemy=true,alchemyShop=true,alchemyRolis=true,
    provisioning=true,provisioningShop=false,provisioningRolis=true,cook=false,
    enchanting=true,enchantingShop=false,enchantingRolis=true,enchant=false,
    accept=true,showPrices=true,workpieces={},weaponQuests={},
    show=true,shortOnly=false,rotate=true,x=94,y=24,scale=90,rows=9,
    empty=false,hideCombat=true,chat=true,brew=true,open=true,deliver=true,finishMap=true,receipts={},
    trade=true,flexStacks=true,autoBuy=false,tradeLimit=100000,incoming={},goals={}
}
for key,c in pairs(W.crafts) do
    if c.gear then
        defaults[key],defaults[c.auto],defaults[key.."Rolis"],defaults[key.."Shop"]=true,true,true,false
    end
end
local function listen(id,handler)
    events:RegisterForEvent(W.name,id,handler)
end
local function index()
    if W.buildSlice(2) then W.refresh() else zo_callLater(index,16) end
end
local function activated()
    W.online=true
    W.refresh()
end
local function deactivated()
    W.online=false
    W.stopTrading()
    W.cancelDelivery()
    W.stopBrewing()
    W.current=nil
    W.notice=nil
    W.render()
end
local function inventory(_,bag,slot)
    -- Idle characters need only notice new sealed writs. Full inventory
    -- changes and journal updates still request a complete snapshot.
    if W.current and W.current.total==0 and not W.current.active and not W.inFlight
       and (bag~=BAG_BACKPACK or GetItemType(bag,slot)~=ITEMTYPE_MASTER_WRIT) then return end
    if bag==BAG_BACKPACK or bag==BAG_BANK or bag==BAG_SUBSCRIBER_BANK or bag==BAG_VIRTUAL then
        W.changed()
    end
end
local function combat(_,entered)
    if entered then
        W.stopTrading()
        W.cancelDelivery()
        W.stationClosed(nil,W.station)
    end
    W.render()
end
local function loaded(_,name)
    if name~=W.name then return end
    events:UnregisterForEvent(W.name,EVENT_ADD_ON_LOADED)
    W.sv=ZO_SavedVars:NewCharacterIdSettings("WritLedgerSV",1,nil,defaults)
    if not W.sv.receipts then W.sv.receipts={} end
    if not W.sv.incoming then W.sv.incoming={} end
    if not W.sv.goals then W.sv.goals={} end
    W.sv.workpieces=W.sv.workpieces or {}
    W.sv.weaponQuests=W.sv.weaponQuests or {}
    W.createPanel()
    W.settings(defaults)
    W.traderEvents(listen)
    listen(EVENT_PLAYER_ACTIVATED,activated)
    listen(EVENT_PLAYER_DEACTIVATED,deactivated)
    listen(EVENT_PLAYER_COMBAT_STATE,combat)
    listen(EVENT_SCREEN_RESIZED,W.render)
    listen(EVENT_INVENTORY_SINGLE_SLOT_UPDATE,inventory)
    listen(EVENT_INVENTORY_FULL_UPDATE,W.changed)
    listen(EVENT_NON_COMBAT_BONUS_CHANGED,W.changed)
    listen(EVENT_RECIPE_LEARNED,W.recipeLearned)
    listen(EVENT_SMITHING_TRAIT_RESEARCH_COMPLETED,W.changed)
    listen(EVENT_STYLE_LEARNED,W.changed)
    listen(EVENT_CRAFTING_STATION_INTERACT,W.stationOpened)
    listen(EVENT_END_CRAFTING_STATION_INTERACT,W.stationClosed)
    listen(EVENT_CRAFT_COMPLETED,W.craftComplete)
    listen(EVENT_CRAFT_FAILED,W.craftFailed)
    listen(EVENT_CHATTER_BEGIN,W.chatter)
    listen(EVENT_CHATTER_END,W.chatterEnd)
    listen(EVENT_OPEN_STORE,W.storeOpened)
    listen(EVENT_CONVERSATION_UPDATED,W.updated)
    listen(EVENT_QUEST_OFFERED,W.offered)
    listen(EVENT_QUEST_COMPLETE_DIALOG,W.completeDialog)
    listen(EVENT_QUEST_ADDED,W.questAdded)
    listen(EVENT_QUEST_REMOVED,W.questRemoved)
    listen(EVENT_QUEST_LIST_UPDATED,W.changed)
    events:RegisterForUpdate("WritLedgerPage",10000,function()
        if W.online and W.sv.rotate then W.nextPage() end
    end)
    index()
end
listen(EVENT_ADD_ON_LOADED,loaded)
