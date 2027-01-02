-- Classify source from the player's actual interaction, not material names.
-- The loot window may outlive the harvest/fishing animation, so retain context
-- across the short transition into an object loot window. Remote receipts
-- lack interaction context; recognize known catch items without using our own state.
local F=FarmForecast
local A={}; F.Activity=A
local function clock() return GetFrameTimeMilliseconds()/1000 end
function A.Clear() A.kind=nil; A.last=nil; A.target=nil; A.window=false; A.active=false end
local function grace() return A.kind=="fishing" and 5 or 1.5 end
local function normalized(name)
    if type(name)~="string" then return nil end
    return name:gsub("%^%a+$",""):match("^%s*(.-)%s*$"):lower()
end
local function current()
    local t=GetInteractionType and GetInteractionType()
    if INTERACTION_HARVEST and t==INTERACTION_HARVEST then return "farming",t end
    if INTERACTION_FISH and t==INTERACTION_FISH then return "fishing",t end
    return nil,t
end
local function lootTarget()
    if not GetLootTargetInfo then return nil,nil end
    local name,kind=GetLootTargetInfo()
    return name,kind
end
function A.Sample()
    local kind,t=current()
    if kind then
        if A.kind~=kind or not A.active then A.target=nil end
        A.kind=kind; A.last=clock(); A.window=false; A.active=true
        if GetGameCameraInteractableActionInfo then
            local _,name,_,_,info=GetGameCameraInteractableActionInfo()
            -- The camera can turn away during a cast. Keep its original
            -- target, and prefer the actual fishing-node camera metadata.
            if name and name~="" and (kind=="farming" or not A.target or (kind=="fishing" and ADDITIONAL_INTERACT_INFO_FISHING_NODE~=nil and info==ADDITIONAL_INTERACT_INFO_FISHING_NODE)) then
                A.target=normalized(name)
            end
        end
    else
        A.active=false
        if t and t~=INTERACTION_NONE and t~=INTERACTION_LOOT then A.Clear()
        elseif A.kind and not A.window and clock()-(A.last or 0)>grace() then A.Clear() end
    end
end
local function matchingFishingNode(name,targetType)
    if not GetGameCameraInteractableActionInfo or ADDITIONAL_INTERACT_INFO_FISHING_NODE==nil or INTERACT_TARGET_TYPE_OBJECT==nil or targetType~=INTERACT_TARGET_TYPE_OBJECT then return false end
    local _,cameraName,_,_,info=GetGameCameraInteractableActionInfo()
    return info==ADDITIONAL_INTERACT_INFO_FISHING_NODE and name and name~="" and normalized(cameraName)==normalized(name)
end
function A.LootWindow()
    A.Sample()
    local name,kind=lootTarget()
    -- The fishing interaction can finish before the loot window is created.
    -- A matching native fishing-node target is independent confirmation.
    if not A.kind and matchingFishingNode(name,kind) then
        A.kind="fishing"; A.target=normalized(name); A.last=clock()
    end
    if not A.kind then return end
    if kind and (kind==INTERACT_TARGET_TYPE_AOE_LOOT or kind==INTERACT_TARGET_TYPE_CLIENT_CHARACTER or kind==INTERACT_TARGET_TYPE_ITEM) then A.Clear(); return end
    if A.target and name and name~="" and normalized(name)~=A.target then A.Clear(); return end
    A.window=true
end
function A.Closed()
    -- Some auto-loot receipts arrive immediately after the window closes.
    A.window=false; if A.kind then A.last=clock() end
end
function A.Source(isPickpocket,isStolen)
    if isPickpocket or isStolen then return nil,true end
    A.Sample()
    local kind,t=current()
    if kind then return kind end
    if t and t~=INTERACTION_NONE and t~=INTERACTION_LOOT then return nil,true end
    local name,targetType=lootTarget()
    if targetType and (targetType==INTERACT_TARGET_TYPE_AOE_LOOT or targetType==INTERACT_TARGET_TYPE_CLIENT_CHARACTER or targetType==INTERACT_TARGET_TYPE_ITEM) then A.Clear(); return nil,t==INTERACTION_LOOT end
    if matchingFishingNode(name,targetType) and (not A.kind or A.kind=="fishing") then return "fishing" end
    if A.target and name and name~="" and normalized(name)~=A.target then A.Clear(); return nil,t==INTERACTION_LOOT end
    if A.kind and (A.window or clock()-(A.last or 0)<=grace()) then return A.kind end
    return nil
end

-- Native group loot identifies the item and recipient, not their interaction.
-- Use stable fishing-reward IDs (including bait's complete native names)
-- and exact catch names. Never classify all lures/containers/furnishings as
-- fishing. Source-tagged reports remain authoritative.
-- IDs verified against the ESO item database (see README).
local nonFishCatchIds={
    [43757]=true, -- Wet Gunny Sack
    [42873]=true,[42874]=true,[42875]=true,[42876]=true,[42878]=true, -- caught and used bait
    [139011]=true, -- Waterlogged Psijic Satchel
    [140443]=true, -- Pyandonean Bottle
    [197853]=true, -- Abyss-Drenched Folio Volume
    [217654]=true, -- Algae-Laden Sunport Pack
}
local rareNames={
    ["shadowfen creeping leech"]=true,["black marsh cucumber"]=true,["histmuck blobfin"]=true,
}
local catchNames={
    ["wet gunny sack"]=true,["fish roe"]=true,["chub"]=true,["minnow"]=true,["shad"]=true,["used bait"]=true,
    ["fish roe, foul bait"]=true,["chub, saltwater bait"]=true,["minnow, lake bait"]=true,["shad, river bait"]=true,
    ["waterlogged psijic satchel"]=true,["pyandonean bottle"]=true,["abyss-drenched folio volume"]=true,["algae-laden sunport pack"]=true,
    -- Aquatic furnishings documented as fishing drops. Exact-name inference
    -- is conservative but not proof of a source for a non-addon peer.
    ["coral formation, bulwark"]=true,["coral formation, fan cluster"]=true,
    ["coral, crown"]=true,["coral, sun"]=true,["fish, bass"]=true,["fish, black marsh"]=true,
    ["fish, large"]=true,["fish, medium"]=true,["fish, salmon"]=true,["fish, small"]=true,["fish, trout"]=true,
    ["kelp, green pile"]=true,["kelp, lush pile"]=true,["kelp, small pile"]=true,["sea sponge"]=true,
    ["seashell, noble starfish"]=true,["seashell, pink scallop"]=true,["seashell, sandcake"]=true,
    ["seashell, starfish"]=true,["seashell, white scallop"]=true,
}
local types={}
-- Some native events report just ID/name. A generic item-ID link is used
-- ONLY for category lookup. It must never become TTC or rarity evidence.
function A.ItemType(id,link)
    if type(id)~="number" or id<1 or id>2147483647 or id~=math.floor(id) or not GetItemLinkItemType then return nil,nil end
    local cached=types[id]
    if cached then return cached.kind,cached.special end
    if type(link)~="string" or tonumber(link:match("|H%d*:item:(%d+):"))~=id then
        link=string.format("|H1:item:%d:1:1:0:0:0:0:0:0:0:0:0:0:0:0:0:0:0:0:0:0|h|h",id)
    end
    local ok,kind,special=pcall(GetItemLinkItemType,link)
    if not ok then return nil,nil end
    if kind~=nil and kind~=ITEMTYPE_NONE then types[id]={kind=kind,special=special} end
    return kind,special
end
function A.IsActualFish(id,link)
    if nonFishCatchIds[id] then return false end
    local kind,special=A.ItemType(id,link)
    return (ITEMTYPE_FISH~=nil and kind==ITEMTYPE_FISH)
        or (SPECIALIZED_ITEMTYPE_COLLECTIBLE_RARE_FISH~=nil and special==SPECIALIZED_ITEMTYPE_COLLECTIBLE_RARE_FISH)
        or (SPECIALIZED_ITEMTYPE_TROPHY_RARE_FISH~=nil and special==SPECIALIZED_ITEMTYPE_TROPHY_RARE_FISH)
end
function A.InferRemote(id,link,name)
    if nonFishCatchIds[id] or A.IsActualFish(id,link) then return "fishing" end
    local n=normalized(name)
    if rareNames[n] or catchNames[n] then return "fishing" end
    return "nonfishing"
end

-- Actual local interaction wins. For delayed auto-loot with no remaining
-- interaction, recognize distinctive catches rather than misplacing them in
-- farming. Never use the local interaction to classify another player's loot.
function A.LocalSource(isPickpocket,isStolen,id,link,name)
    local activity,blocked=A.Source(isPickpocket,isStolen)
    if activity or blocked then return activity end
    if A.InferRemote(id,link,name)=="fishing" then return "fishing" end
    return nil
end
