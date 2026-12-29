-- CZ Collection Assistant — original PC ESO addon.
-- Uses only public game APIs; operates on BAG_BACKPACK, never equips or sells.
local A = {
    name = "CZCollectionAssistant",
    title = "CZ Collection Assistant",
    version = "1.2.4",
    defaults = {
        language = "auto", -- independent per-addon preference
        autoEnabled = false, -- user enables after reading irreversible-action warning
        unknownGear = true,
        knownGear = false,
        companionGear = false,
        motifs = false,
        styles = false,
        furnishingPlans = false,
        furnishingCollectibles = false,
        maps = false,
        writs = false,
        sealedWrits = false, -- optional: open the quest prompt, never auto-accept
        showButton = true,
        showLinkButton = true,
        showCategoryLinks = false,
        showLinkGearCategory = true,
        showLinkMotifCategory = true,
        showLinkStyleCategory = true,
        showLinkRecipeCategory = true,
        showLinkFurnitureCategory = true,
        showLinkCompanionCategory = true,
        showLinkDungeonCategory = false,
        showLinkOtherSetCategory = false,
        showLinkNonSetCategory = false,
        linkNewestFirst = true,
        linkUnlimited = true,
        linkMaxCount = 3,
        linkPagination = true,
        linkDungeonSet = true,
        linkOtherSet = true,
        linkNonSet = true,
        linkCompanion = true,
        linkNoTrait = true,
        linkWhite = true,
        linkGreen = true,
        linkBlue = true,
        linkPurple = true,
        linkGold = true,
        linkPlans = true,
        linkFurnishingPlans = true,
        linkMotifs = true,
        linkStylePages = true,
        linkRecipes = true,
        linkHistoryByCharacter = {},
        confirmManual = true,
        protectTradeWindow = false,
        chatEnabled = true, -- master switch for local chat notices
        chat = true, -- existing preference for successful actions
        xOffset = -10,
        yOffset = 54,
    },
    queue = {},
    pieceAttempts = {},
    knowledgeAttempts = {},
    isActive = false,
    current = nil,
    generation = 0,
}
CZCollectionAssistant = A
local function L(s) return A.L(s) end

-- Independent shortcut visibility settings; all shortcuts keep the shared filters.
A.linkCategories = {
    {id="gear", setting="showLinkGearCategory", title="一键链接装备", short="装备"},
    {id="motif", setting="showLinkMotifCategory", title="一键链接样式图纸", short="样式图纸"},
    {id="style", setting="showLinkStyleCategory", title="一键链接外观样式页", short="外观样式"},
    {id="recipe", setting="showLinkRecipeCategory", title="一键链接食谱", short="食谱"},
    {id="furnishing", setting="showLinkFurnitureCategory", title="一键链接家具图纸", short="家具图纸"},
    {id="companion", setting="showLinkCompanionCategory", title="一键链接伙伴装备", short="伙伴装备"},
    {id="dungeon", setting="showLinkDungeonCategory", title="一键链接副本套装", short="副本套装"},
    {id="otherSet", setting="showLinkOtherSetCategory", title="一键链接其他套装", short="其他套装"},
    {id="nonSet", setting="showLinkNonSetCategory", title="一键链接非套装", short="非套装"},
}
local categoryInfo = {}
for _, definition in ipairs(A.linkCategories) do categoryInfo[definition.id] = definition end

local function api(name, ...)
    local fn = _G[name]
    if type(fn) ~= "function" then return nil end
    return fn(...)
end

local function equals(value, constantName)
    return _G[constantName] ~= nil and value == _G[constantName]
end

local function idText(id)
    if id == nil then return nil end
    local str = api("Id64ToString", id)
    if str == nil and type(id) == "number" then str = tostring(id) end
    if str == nil or str == "" or str == "0" then return nil end
    return str
end

function A:ChatEnabled()
    return not self.saved or self.saved.chatEnabled ~= false
end

local function log(text, always)
    if A:ChatEnabled() and (always or (A.saved and A.saved.chat)) then
        if type(d) == "function" then d(L("|c73D8B1[CZ 图鉴助手]|r ") .. tostring(text)) end
    end
end

local PLAN_TYPES = {
    "SPECIALIZED_ITEMTYPE_RECIPE_ALCHEMY_FORMULA_FURNISHING",
    "SPECIALIZED_ITEMTYPE_RECIPE_BLACKSMITHING_DIAGRAM_FURNISHING",
    "SPECIALIZED_ITEMTYPE_RECIPE_CLOTHIER_PATTERN_FURNISHING",
    "SPECIALIZED_ITEMTYPE_RECIPE_ENCHANTING_SCHEMATIC_FURNISHING",
    "SPECIALIZED_ITEMTYPE_RECIPE_JEWELRYCRAFTING_SKETCH_FURNISHING",
    "SPECIALIZED_ITEMTYPE_RECIPE_PROVISIONING_DESIGN_FURNISHING",
    "SPECIALIZED_ITEMTYPE_RECIPE_WOODWORKING_BLUEPRINT_FURNISHING",
}
local MAP_ID = { [224681] = true }
local WRIT_IDS = {
    [217917] = true, [217918] = true, [217919] = true, [217920] = true,
    [217921] = true, [217922] = true, [217923] = true,
}

local function isFurnishingPlan(specialized)
    for _, name in ipairs(PLAN_TYPES) do
        if equals(specialized, name) then return true end
    end
    return false
end

local function safeBackpack(slot)
    if type(slot) ~= "number" or slot < 0 or slot >= GetBagSize(BAG_BACKPACK) then return false end
    if api("HasItemInSlot", BAG_BACKPACK, slot) == false then return false end
    if IsItemPlayerLocked(BAG_BACKPACK, slot) ~= false then return false end
    if api("IsItemStolen", BAG_BACKPACK, slot) ~= false then return false end
    if api("IsItemJunk", BAG_BACKPACK, slot) == true then return false end
    return true
end

local function snapshot(slot)
    if type(slot) ~= "number" or slot < 0 or slot >= GetBagSize(BAG_BACKPACK) then return nil end
    local count = GetSlotStackSize(BAG_BACKPACK, slot)
    if not count or count <= 0 then return nil end
    local link = GetItemLink(BAG_BACKPACK, slot, LINK_STYLE_DEFAULT)
    if not link or link == "" then return nil end
    return {
        slot = slot, count = count, link = link,
        id = api("GetItemLinkItemId", link),
        uid = idText(api("GetItemUniqueId", BAG_BACKPACK, slot)),
    }
end

local function sameIdentity(before, after)
    if not before or not after or before.slot ~= after.slot or before.link ~= after.link then return false end
    if before.uid or after.uid then return before.uid == after.uid end
    return before.id ~= nil and before.id == after.id
end

local function collection(link)
    if api("IsItemLinkSetCollectionPiece", link) ~= true then return nil end
    local hasSet, _, _, _, _, setId = api("GetItemLinkSetInfo", link, false)
    local slotId = api("GetItemLinkItemSetCollectionSlot", link)
    local slotKey = idText(slotId)
    if hasSet ~= true or type(setId) ~= "number" or setId <= 0 or not slotKey then return nil end
    local unlocked = api("IsItemSetCollectionSlotUnlocked", setId, slotId)
    if type(unlocked) ~= "boolean" then return nil end
    return unlocked, tostring(setId) .. ":" .. slotKey
end

local function bindState(slot)
    return api("IsItemBound", BAG_BACKPACK, slot), api("IsItemBoPAndTradeable", BAG_BACKPACK, slot)
end

local function canBind(slot)
    local bound, tradeable = bindState(slot)
    if type(bound) ~= "boolean" or type(tradeable) ~= "boolean" then return false end
    if bound and not tradeable then return false end
    if tradeable then return not A.saved.protectTradeWindow end
    local bindType = api("GetItemBindType", BAG_BACKPACK, slot)
    return not bound and (equals(bindType, "BIND_TYPE_ON_EQUIP") or
        equals(bindType, "BIND_TYPE_ON_PICKUP") or equals(bindType, "BIND_TYPE_ON_PICKUP_BACKPACK"))
end

local function canUse(slot, learn)
    local usable, actionOnly = api("IsItemUsable", BAG_BACKPACK, slot)
    if usable ~= true or actionOnly == true then return false end
    if api("CanInteractWithItem", BAG_BACKPACK, slot) == false then return false end
    if learn and api("CanItemBeUsedToLearn", BAG_BACKPACK, slot) ~= true then return false end
    return true
end

local function collectible(link)
    local id = api("GetItemLinkContainerCollectibleId", link)
    if (type(id) ~= "number" or id <= 0) and
        equals(api("GetItemLinkItemUseType", link), "ITEM_USE_TYPE_COLLECTIBLE_GRANT") then
        id = api("GetItemLinkItemUseReferenceId", link)
    end
    if type(id) ~= "number" or id <= 0 then return nil end
    local category = api("GetCollectibleCategoryType", id)
    local unlocked = api("IsCollectibleUnlocked", id)
    if category == nil or type(unlocked) ~= "boolean" then return nil end
    return id, category, unlocked
end

local function isLootTable(link)
    -- ID whitelist is mandatory, never treat arbitrary stackable containers as maps/writs.
    if _G.ITEM_USE_TYPE_ROLL_LOOT_TABLE == nil then return true end
    return equals(api("GetItemLinkItemUseType", link), "ITEM_USE_TYPE_ROLL_LOOT_TABLE")
end

local function isGear(itemType)
    return equals(itemType, "ITEMTYPE_ARMOR") or equals(itemType, "ITEMTYPE_WEAPON")
end

-- Classify only explicit known-safe types. Fail closed on missing/ambiguous knowledge.
function A:Classify(s, bindOnly)
    if not s or not self.saved or not safeBackpack(s.slot) then return nil end
    local opts, slot, link = self.saved, s.slot, s.link
    local itemType, specialized = api("GetItemLinkItemType", link)
    if itemType == nil then return nil end
    if isGear(itemType) then
        if not s.uid then return nil end
        if not canBind(slot) then return nil end
        local actor = api("GetItemActorCategory", BAG_BACKPACK, slot)
        if actor == nil or _G.GAMEPLAY_ACTOR_CATEGORY_COMPANION == nil then return nil end
        if equals(actor, "GAMEPLAY_ACTOR_CATEGORY_COMPANION") then
            if opts.companionGear then return "bind", L("同伴装备") end
            return nil
        end
        local unlocked, pieceKey = collection(link)
        if unlocked == false and opts.unknownGear and not self.pieceAttempts[pieceKey] then
            return "bind", L("未收录套装"), pieceKey
        elseif unlocked == true and opts.knownGear then
            return "bind", L("已收录套装")
        end
        return nil
    end
    if bindOnly then return nil end

    if opts.motifs and equals(itemType, "ITEMTYPE_RACIAL_STYLE_MOTIF") then
        if api("IsItemLinkBookKnown", link) == false and canUse(slot, true) then
            local key = s.id and ("motif:" .. s.id)
            if key and not self.knowledgeAttempts[key] then return "learn", L("未学习样式图纸"), nil, key end
        end
        return nil
    end
    if opts.furnishingPlans and equals(itemType, "ITEMTYPE_RECIPE") and isFurnishingPlan(specialized) then
        if api("IsItemLinkRecipeKnown", link) == false and canUse(slot, true) then
            local key = s.id and ("plan:" .. s.id)
            if key and not self.knowledgeAttempts[key] then return "learn", L("未学习家具图纸"), nil, key end
        end
        return nil
    end
    if opts.styles or opts.furnishingCollectibles then
        local stylePage = equals(specialized, "SPECIALIZED_ITEMTYPE_CONTAINER_STYLE_PAGE") or
            equals(specialized, "SPECIALIZED_ITEMTYPE_COLLECTIBLE_STYLE_PAGE")
        -- Only actual collectible-grant items, never normal physical furniture or loot boxes.
        local isGrant = equals(api("GetItemLinkItemUseType", link), "ITEM_USE_TYPE_COLLECTIBLE_GRANT")
        if stylePage or isGrant then
            local cid, category, unlocked = collectible(link)
            if unlocked == false and canUse(slot, false) then
                local key = "collectible:" .. cid
                if not self.knowledgeAttempts[key] then
                    if opts.styles and equals(category, "COLLECTIBLE_CATEGORY_TYPE_OUTFIT_STYLE") then
                        return "learn", L("未解锁外观样式页"), nil, key
                    elseif opts.furnishingCollectibles and equals(category, "COLLECTIBLE_CATEGORY_TYPE_FURNITURE") then
                        return "learn", L("未解锁家具收藏"), nil, key
                    end
                end
            end
        end
    end
    if opts.maps and s.id and MAP_ID[s.id] and isLootTable(link) and canUse(slot, false) then
        return "open", L("未开启藏宝图")
    end
    if opts.writs and s.id and WRIT_IDS[s.id] and isLootTable(link) and canUse(slot, false) then
        return "open", L("未开启大师委托")
    end
    if opts.sealedWrits and equals(itemType, "ITEMTYPE_MASTER_WRIT") and
        api("DoesItemLinkStartQuest", link) == true and canUse(slot, false) then
        return "quest", L("大师委托任务提示")
    end
    return nil
end

local function busy()
    if not A.isActive then return true end
    if api("IsUnitInCombat", "player") == true or api("IsUnitDead", "player") == true then return true end
    if api("IsLooting") == true or api("IsInteracting") == true then return true end
    if api("ZO_Dialogs_IsShowingDialog") == true or
        api("ZO_Dialogs_IsShowing", "CZCA_CONFIRM_BIND") == true or
        api("ZO_Dialogs_IsShowing", "QUEST_ACCEPT") == true then return true end
    return false
end

local function callAction(name, slot)
    if api("IsPrivateFunction", name) == true or type(_G[name]) ~= "function" then
        return false, L("API 不可用")
    end
    if api("IsProtectedFunction", name) == true then
        -- Only the documented secure API. Never bypass game restrictions or retry to force execution.
        if type(CallSecureProtected) ~= "function" then return false, L("受保护 API 不可用") end
        -- An item can become unavailable between the inventory event and dispatch.
        -- Contain a rejection/error from the sanctioned API, never fall back to a
        -- direct protected call or retry to force it.
        local ok, accepted = pcall(CallSecureProtected, name, BAG_BACKPACK, slot)
        if not ok or accepted ~= true then return false, L("游戏拒绝自动操作") end
        return true
    end
    -- These two dynamically selected item actions may be rejected by the game.
    -- A protected call failure never reaches this branch; a normal call error
    -- must release the local in-flight queue rather than stall it.
    local ok, result = pcall(_G[name], BAG_BACKPACK, slot)
    if not ok or result == false then return false, L("游戏拒绝操作") end
    return true
end

local function now()
    return GetFrameTimeMilliseconds()
end

-- Each acquired stack only contributes its positive count, not the entire pre-existing stack.
local function enqueue(s, manual, limit, onlyBind)
    if not s then return false end
    local kind
    if manual then
        kind = A:Classify(s, onlyBind)
        if not kind then return false end
    end
    local queued = A.queue[s.slot]
    if queued and sameIdentity(queued.s, s) then
        if manual then
            queued.manual = true
            queued.onlyBind = onlyBind
            if kind == "bind" then queued.remaining = 1 end
        else
            queued.remaining = math.min(s.count, queued.remaining + limit)
        end
        return true
    end
    A.queue[s.slot] = {
        s = s, manual = manual, onlyBind = onlyBind,
        remaining = manual and (kind == "open" and math.min(s.count, limit) or 1) or math.min(s.count, limit),
        expires = now() + 120000,
    }
    return true
end

function A:ClearQueue()
    self.queue = {}
    self.generation = self.generation + 1
    -- In-flight game command cannot be revoked. Its verification can complete, but no queued work survives.
end

function A:Stop()
    self.saved.autoEnabled = false
    self:ClearQueue()
    log(L("自动操作已暂停，待处理队列已清空。"), true)
end

local function finish(q, before, kind, label, pieceKey, knowledgeKey, generation)
    if not A.isActive then A.current = nil; return end
    local after = snapshot(before.slot)
    local confirmed = false
    if kind == "bind" then
        local bound, tradeable
        if after then bound, tradeable = bindState(before.slot) end
        local same = after and ((before.uid and after.uid == before.uid) or sameIdentity(before, after))
        local unlocked = collection(before.link)
        confirmed = (same and bound == true and tradeable == false) or (pieceKey ~= nil and unlocked == true)
        if confirmed then log(L("已绑定：") .. before.link .. L("（") .. label .. L("）"))
        else log(L("未能确认绑定结果，已跳过：") .. before.link .. L("。可在背包中手动绑定。"), true) end
    elseif kind == "quest" then
        -- Opening a writ may show an accept dialog without consuming it. Never auto-accept and never repeat automatically.
        log(L("已请求打开委托任务提示；请自行确认是否接受：") .. before.link, true)
    else
        -- Source-slot changes are evidence of use, not proof when the user moves an item.
        confirmed = not after or (sameIdentity(before, after) and after.count < before.count)
        if confirmed then log(L("已提交使用，原背包格数量减少或物品消失：") .. before.link .. L("（") .. label .. L("）"))
        else log(L("未能确认使用结果，已跳过：") .. before.link .. L("。请检查背包或手动使用。"), true) end
        -- Continue only with confirmed stack decrease, the same item identity, and the originally acquired amount.
        if confirmed and kind == "open" and generation == A.generation and q.remaining > 1 and
            after and sameIdentity(before, after) and after.count == before.count - 1 and
            (q.manual or A.saved.autoEnabled) and not A.queue[before.slot] then
            A.queue[before.slot] = { s = after, manual = q.manual, onlyBind = q.onlyBind,
                remaining = q.remaining - 1, expires = q.expires }
        end
    end
    A.current = nil
end

function A:Tick()
    if self.current or busy() then return end
    local chosenSlot, chosen, before, kind, label, pieceKey, knowledgeKey
    -- Drain non-candidates in one pass. Execute at most one confirmed candidate per tick.
    while true do
        chosenSlot, chosen = nil, nil
        for slot, q in pairs(self.queue) do
            if now() > q.expires or (not q.manual and not self.saved.autoEnabled) then
                self.queue[slot] = nil
            elseif not chosenSlot or slot < chosenSlot then
                chosenSlot, chosen = slot, q
            end
        end
        if not chosen then return end
        self.queue[chosenSlot] = nil
        before = snapshot(chosenSlot)
        if sameIdentity(chosen.s, before) and before.count >= chosen.s.count then
            kind, label, pieceKey, knowledgeKey = self:Classify(before, chosen.onlyBind)
            if kind then break end
        end
    end
    if kind ~= "bind" and (api("GetItemCooldownInfo", BAG_BACKPACK, chosenSlot) or 0) > 0 then
        return -- do not spam retries for cooldown or unavailable items
    end
    if kind == "open" and api("GetNumBagFreeSlots", BAG_BACKPACK) == 0 then
        log(L("背包已满，未开启：") .. before.link, true)
        return
    end
    local action = kind == "bind" and "BindItem" or "UseItem"
    self.current = before
    local ok, reason = callAction(action, chosenSlot)
    if not ok then
        self.current = nil
        log(reason .. L("，请手动处理：") .. before.link, true)
        return
    end
    -- Prevent duplicates during asynchronous collection/knowledge updates. Unconfirmed attempts are held until reload.
    if pieceKey then self.pieceAttempts[pieceKey] = true end
    if knowledgeKey then self.knowledgeAttempts[knowledgeKey] = true end
    local gen = self.generation
    zo_callLater(function()
        finish(chosen, before, kind, label, pieceKey, knowledgeKey, gen)
    end, 1400)
end

-- Registered with REGISTER_FILTER_BAG_ID = BAG_BACKPACK; the native filter
-- excludes other bags before Lua runs. Preserve stack decreases and moves for
-- link recency bookkeeping; an is-new-only filter would lose those updates.
function A:OnSlotUpdate(_, _bag, slot, isNew, _, reason, countChange)
    if not self.saved or not self.isActive then return end
    self:TrackLinkAcquisition(slot, isNew, reason, countChange)
    if not self.saved.autoEnabled then return end
    -- Only newly added items: exclude removal, binding updates or unrelated inventory refreshes.
    local opts = self.saved
    if not (opts.unknownGear or opts.knownGear or opts.companionGear or opts.motifs or opts.styles or
        opts.furnishingPlans or opts.furnishingCollectibles or opts.maps or opts.writs or opts.sealedWrits) then return end
    local gain = tonumber(countChange) or 0
    if gain <= 0 and not (isNew == true and countChange == nil) then return end
    local s = snapshot(slot)
    if not s then return end
    enqueue(s, false, gain > 0 and gain or 1, false)
end

-- Manual one-click bind only. It never opens maps/consumes plans; respects all three equipment selection rules.
function A:ManualBind(confirmed)
    if not self.isActive then return end
    if not confirmed and busy() then log(L("当前无法安全地处理背包，请结束战斗或交互再试。"), true); return end
    if self.saved.confirmManual and not confirmed then
        if self.dialogReady and type(ZO_Dialogs_ShowDialog) == "function" then
            ZO_Dialogs_ShowDialog("CZCA_CONFIRM_BIND")
        else
            log(L("确认窗口不可用。请在设置检查确认选项，或手动绑定。"), true)
        end
        return
    end
    local list = {}
    for slot = 0, GetBagSize(BAG_BACKPACK)-1 do
        local s = snapshot(slot)
        local kind = self:Classify(s, true)
        if kind == "bind" then list[#list+1] = s end
    end
    local n = 0
    for _, s in ipairs(list) do
        if enqueue(s, true, 1, true) then n = n + 1 end
    end
    if n == 0 then log(L("没有符合绑定设置的装备。"), true)
    else log(L("已将 ") .. n .. L(" 件符合设置的装备加入绑定队列；会逐件复核图鉴状态。"), true) end
end

-- Manual use one recognized item for the occasions when the game disallows event-driven UseItem.
-- No map previews, new sealed-quest auto-accept or arbitrary container opens.
function A:ManualUse()
    if not self.saved or not self.isActive or busy() or self.current then
        log(L("当前正在处理或无法操作，请稍后再试。"), true); return
    end
    for slot = 0, GetBagSize(BAG_BACKPACK)-1 do
        local s = snapshot(slot)
        local kind, label, pieceKey, knowledgeKey = self:Classify(s, false)
        if kind and kind ~= "bind" then
            if kind == "open" and api("GetNumBagFreeSlots", BAG_BACKPACK) == 0 then
                log(L("请先腾出背包空间。"), true); return
            end
            local q = {s=s,manual=true,remaining=1,onlyBind=false,expires=now()+120000}
            self.queue[slot] = nil
            self.current = s
            local ok, reason = callAction("UseItem", slot)
            if not ok then self.current=nil; log(reason .. L("，请在背包右键使用：") .. s.link,true); return end
            if knowledgeKey then self.knowledgeAttempts[knowledgeKey] = true end
            local gen = self.generation
            zo_callLater(function() finish(q,s,kind,label,pieceKey,knowledgeKey,gen) end, 1400)
            return
        end
    end
    log(L("没有符合当前学习或开启设置的物品。"), true)
end

function A:Preview()
    local counts = {}
    local total = 0
    for slot = 0, GetBagSize(BAG_BACKPACK)-1 do
        local kind, label = self:Classify(snapshot(slot), false)
        if kind then counts[label] = (counts[label] or 0) + 1; total = total + 1 end
    end
    local entries = {}
    for label, n in pairs(counts) do entries[#entries+1] = label .. L("：") .. n end
    table.sort(entries)
    log(L("预览（仅检查，不执行）：") .. (total == 0 and L("无符合条件的物品") or table.concat(entries, " | ")), true)
end

-- Linking is read-only and independent of automatic binding/learning.
local function linkCategory(link)
    local itemType, specialized = api("GetItemLinkItemType", link)
    if isGear(itemType) then return "gear" end
    if equals(itemType, "ITEMTYPE_RACIAL_STYLE_MOTIF") then return "motif" end
    if equals(specialized, "SPECIALIZED_ITEMTYPE_CONTAINER_STYLE_PAGE") or
       equals(specialized, "SPECIALIZED_ITEMTYPE_COLLECTIBLE_STYLE_PAGE") then return "style" end
    if equals(api("GetItemLinkItemUseType", link), "ITEM_USE_TYPE_COLLECTIBLE_GRANT") then
        local _, category = collectible(link)
        if equals(category, "COLLECTIBLE_CATEGORY_TYPE_OUTFIT_STYLE") then return "style" end
    end
    if equals(itemType, "ITEMTYPE_RECIPE") then
        return isFurnishingPlan(specialized) and "furnishing" or "recipe"
    end
end

local function itemKey(s)
    return s.uid and ("u:" .. s.uid) or ("s:" .. s.slot .. ":" .. s.link)
end

-- Acquisition sequence is per character and survives reloads; existing items with
-- no observed acquisition event are deliberately left at sequence 0 (unknown).
function A:InitLinkHistory()
    local char = idText(api("GetCurrentCharacterId"))
    if not char then char = api("GetUnitName", "player") or "current" end
    local byChar = self.saved.linkHistoryByCharacter
    if type(byChar) ~= "table" then byChar = {}; self.saved.linkHistoryByCharacter = byChar end
    if type(byChar[char]) ~= "table" then byChar[char] = {nextSeq=0, entries={}} end
    local h = byChar[char]
    if type(h.entries) ~= "table" then h.entries = {} end
    h.nextSeq = tonumber(h.nextSeq) or 0
    self.linkHistory = h
    self:ReconcileLinkHistory()
end

function A:ReconcileLinkHistory()
    local h = self.linkHistory
    if not h then return end
    local present = {}
    for slot = 0, GetBagSize(BAG_BACKPACK)-1 do
        local s = snapshot(slot)
        if s and linkCategory(s.link) then
            local key = itemKey(s)
            local r = h.entries[key]
            if type(r) ~= "table" then r = {seq=0} end
            r.seq = tonumber(r.seq) or 0
            r.count = s.count
            present[key] = r
            h.nextSeq = math.max(h.nextSeq, r.seq)
        end
    end
    h.entries = present
end

function A:TrackLinkAcquisition(slot, isNew, reason, countChange)
    local h = self.linkHistory
    if not h then return end
    local s = snapshot(slot)
    if not s or not linkCategory(s.link) then return end
    local key = itemKey(s)
    local r = h.entries[key]
    local gain = tonumber(countChange) or 0
    local realUpdate = reason == nil or _G.INVENTORY_UPDATE_REASON_DEFAULT == nil or
        equals(reason, "INVENTORY_UPDATE_REASON_DEFAULT")
    -- A moved or refreshed existing unique ID keeps its sequence. A stack gain
    -- updates the stack's recency; a stack is shared as a single item link.
    local acquired = realUpdate and (gain > 0 or (isNew == true and countChange == nil))
    if acquired and (not r or s.count > (tonumber(r.count) or 0)) then
        h.nextSeq = h.nextSeq + 1
        r = {seq=h.nextSeq}
    elseif not r then
        r = {seq=0}
    end
    r.count = s.count
    h.entries[key] = r
end

local QUALITY_FILTERS = {
    {"ITEM_DISPLAY_QUALITY_NORMAL", "ITEM_QUALITY_NORMAL", "linkWhite"},
    {"ITEM_DISPLAY_QUALITY_MAGIC", "ITEM_QUALITY_MAGIC", "linkGreen"},
    {"ITEM_DISPLAY_QUALITY_ARCANE", "ITEM_QUALITY_ARCANE", "linkBlue"},
    {"ITEM_DISPLAY_QUALITY_ARTIFACT", "ITEM_QUALITY_ARTIFACT", "linkPurple"},
    {"ITEM_DISPLAY_QUALITY_LEGENDARY", "ITEM_QUALITY_LEGENDARY", "linkGold"},
}
local function qualityAllowed(slot, link, opts)
    local quality = api("GetItemDisplayQuality", BAG_BACKPACK, slot)
    if quality == nil then quality = api("GetItemLinkDisplayQuality", link) end
    local display = quality ~= nil
    if not display then quality = api("GetItemQuality", BAG_BACKPACK, slot) end
    if quality == nil then return false end
    for _, q in ipairs(QUALITY_FILTERS) do
        if equals(quality, display and q[1] or q[2]) then return opts[q[3]] ~= false end
    end
    return false -- unknown, trash and mythic quality are not white/green/blue/purple/gold
end

local function linkCandidate(slot)
    local bag, opts = BAG_BACKPACK, A.saved
    local s = snapshot(slot)
    if not s or api("IsItemPlayerLocked", bag, slot) ~= false
        or api("IsItemStolen", bag, slot) ~= false then return end
    local category = linkCategory(s.link)
    if not category then return end
    local bound, groupTrade = bindState(slot)
    if type(bound) ~= "boolean" or type(groupTrade) ~= "boolean" then return end

    -- Group-tradable bind-on-pickup drops are eligible while their window lasts,
    -- including clients reporting them as bound. Never share permanently bound items.
    if groupTrade then
        local seconds = api("GetItemBoPTimeRemainingSeconds", bag, slot)
        local eligible = api("GetItemBoPTradeableNumEligibleNames", bag, slot)
        if (seconds and seconds <= 0) or (eligible and eligible <= 0) then return end
    else
        if bound then return end
        local bindType = api("GetItemBindType", bag, slot)
        if bindType == nil or equals(bindType, "BIND_TYPE_ON_PICKUP") or
            equals(bindType, "BIND_TYPE_ON_PICKUP_BACKPACK") then return end
    end

    if category == "gear" then
        local actor = api("GetItemActorCategory", bag, slot)
        if actor == nil then return end
        if equals(actor, "GAMEPLAY_ACTOR_CATEGORY_COMPANION") then
            if not opts.linkCompanion then return end
            category = "companion"
        else
            local hasSet = api("GetItemLinkSetInfo", s.link, false)
            if type(hasSet) ~= "boolean" then return end
            if hasSet then
                if groupTrade and not opts.linkDungeonSet then return end
                if not groupTrade and not opts.linkOtherSet then return end
                category = groupTrade and "dungeon" or "otherSet"
            else
                if not opts.linkNonSet then return end
                category = "nonSet"
            end
        end
        if not qualityAllowed(slot, s.link, opts) then return end
        local trait = api("GetItemTrait", bag, slot)
        if trait == nil then trait = api("GetItemLinkTraitInfo", s.link) end
        if not opts.linkNoTrait and (trait == nil or equals(trait, "ITEM_TRAIT_TYPE_NONE")) then return end
    else
        if category == "furnishing" and (not opts.linkPlans or not opts.linkFurnishingPlans) then return end
        if category == "motif" and (not opts.linkPlans or not opts.linkMotifs) then return end
        if category == "style" and (not opts.linkPlans or not opts.linkStylePages) then return end
        if category == "recipe" and (not opts.linkPlans or not opts.linkRecipes) then return end
    end
    local link = GetItemLink(bag, slot, LINK_STYLE_BRACKETS or LINK_STYLE_DEFAULT)
    if not link or link == "" then return end
    local key = itemKey(s)
    local history = A.linkHistory and A.linkHistory.entries[key]
    return { key=key, link=link, seq=history and history.seq or 0, slot=slot, category=category }
end

local function matchesScope(item, scope)
    if scope == "all" then return true end
    if scope == "gear" then
        return item.category == "dungeon" or item.category == "otherSet" or item.category == "nonSet"
    end
    return item.category == scope
end

local function collectLinks(pending, scope)
    local rows = {}
    for slot = 0, GetBagSize(BAG_BACKPACK)-1 do
        local item = linkCandidate(slot)
        if item and matchesScope(item, scope) and (not pending or pending[item.key]) then rows[#rows+1] = item end
    end
    local newest = A.saved.linkNewestFirst ~= false
    table.sort(rows, function(a,b)
        if a.seq ~= b.seq then
            if newest then return a.seq > b.seq else return a.seq < b.seq end
        end
        return a.slot < b.slot
    end)
    return rows
end

local function chatEdit()
    local chat = api("ZO_GetChatSystem") or CHAT_SYSTEM
    if chat and chat.GetEditControl then
        local edit = chat:GetEditControl()
        if edit then return edit end
    end
    return ZO_ChatWindowTextEntryEditBox
end

local function chatLimit(edit)
    local limit = edit.GetMaxInputChars and edit:GetMaxInputChars()
    local gameLimit = tonumber(MAX_TEXT_CHAT_INPUT_CHARACTERS)
    if not gameLimit or gameLimit <= 0 then gameLimit = nil end
    if type(limit) ~= "number" or limit <= 0 then return gameLimit or 350 end
    return gameLimit and math.min(limit, gameLimit) or limit
end

local function makeDraft(rows, limit, maxCount)
    local links, used = {}, 0
    for i, row in ipairs(rows) do
        if maxCount and i > maxCount then break end
        local n = (api("ZoUTF8StringLength", row.link) or #row.link) + (i > 1 and 1 or 0)
        if used + n > limit then break end
        used = used + n
        links[i] = row.link
    end
    return table.concat(links, " "), #links
end

-- The edit control may resolve localized display labels inside an item link.
-- Compare the complete item data, order and count without accepting a cut-off link.
local function draftMatches(actual, draft)
    if actual == draft then return true end
    if type(actual) ~= "string" or not draft:find("|H", 1, true) then return false end
    local function normalized(text)
        return (text:gsub("|H%d+:(item:[^|]+)|h[^|]*|h", "|H1:%1|h|h"))
    end
    return normalized(actual) == normalized(draft)
end

local function linkState(scope)
    A.linkStates = A.linkStates or {}
    local state = A.linkStates[scope]
    if not state then state = {}; A.linkStates[scope] = state end
    return state
end

function A:RefreshLinkCaption(scope)
    local function update(id, button)
        if not button then return end
        local state = linkState(id)
        local definition = categoryInfo[id]
        local title = definition and L(definition.title) or L("一键链接")
        local caption = state.flash
        if not caption and state.left then
            if definition then
                caption = string.format(L("%s · 剩 %d"), L(definition.short), state.left)
            else
                caption = string.format(L("下一批 · 剩 %d"), state.left)
            end
        end
        button:SetText(caption or title)
    end
    if scope then
        update(scope, scope == "all" and self.linkButton or (self.categoryButtons and self.categoryButtons[scope]))
    else
        update("all", self.linkButton)
        for _, definition in ipairs(self.linkCategories) do
            update(definition.id, self.categoryButtons and self.categoryButtons[definition.id])
        end
    end
end

local function linkStatus(scope, short, message)
    local state = linkState(scope)
    state.flash = short
    state.revision = (state.revision or 0) + 1
    local revision = state.revision
    A:RefreshLinkCaption(scope)
    if short then
        zo_callLater(function()
            if linkState(scope) == state and state.revision == revision then
                state.flash = nil
                A:RefreshLinkCaption(scope)
            end
        end, 2400)
    end
    if message then log(message, true) end
end

function A:ResetLinks(scope)
    self.linkStates = self.linkStates or {}
    if scope then self.linkStates[scope] = {}
    else self.linkStates = {} end
    self:RefreshLinkCaption(scope)
end

function A:LinkGear(restart, scope)
    if not self.isActive or not self.saved then return end
    scope = scope or "all"
    if scope ~= "all" and not categoryInfo[scope] then return end
    if IsInGamepadPreferredMode() or api("IsChatSystemAvailableForCurrentPlatform") == false then
        return linkStatus(scope, L("聊天不可用"), L("请在键鼠模式下打开可用的聊天框再试。"))
    end
    local edit = chatEdit()
    if not edit or not edit.GetText then
        return linkStatus(scope, L("聊天不可用"), L("请在键鼠模式下打开可用的聊天框再试。"))
    end
    -- Do not erase a message, a command, or the previous batch waiting for Enter.
    if edit:GetText() ~= "" then
        return linkStatus(scope, L("已有草稿"), L("聊天框已有内容，请先发送或清空。原草稿和链接进度均已保留。"))
    end
    if restart or not self.saved.linkPagination then self:ResetLinks(scope) end
    if not self.linkHistory then self:InitLinkHistory() else self:ReconcileLinkHistory() end
    local state = linkState(scope)
    local rows = collectLinks(state.pending, scope)
    if #rows == 0 then
        self:ResetLinks(scope)
        return linkStatus(scope, L("无可链接物品"), L("没有符合筛选条件的可交易物品。"))
    end
    local maxCount
    if not self.saved.linkUnlimited then
        maxCount = math.max(1, math.min(250, math.floor(tonumber(self.saved.linkMaxCount) or 3)))
    end
    local draft, n = makeDraft(rows, chatLimit(edit), maxCount)
    if n == 0 then
        return linkStatus(scope, L("链接过长"), L("单件物品的链接超过聊天框长度限制，未填入。"))
    end

    -- No channel override. Read back the draft before advancing the remaining item IDs.
    StartChatInput(draft)
    local actual = edit:GetText()
    if not draftMatches(actual, draft) then
        if type(actual) == "string" and actual ~= "" and draft:sub(1, #actual) == actual and edit.SetText then
            edit:SetText("")
        end
        return linkStatus(scope, L("请检查聊天框"), L("未能完整填入链接，请检查聊天框后重试。本批未跳过。"))
    end
    if self.saved.linkPagination and n < #rows then
        local remaining = {}
        for i = n + 1, #rows do remaining[rows[i].key] = true end
        state.pending, state.left = remaining, #rows - n
        linkStatus(scope, nil, string.format(L("已填入 %d 件，还剩 %d 件。请确认频道，按回车发送后再点“下一批”。"), n, state.left))
    else
        self:ResetLinks(scope)
        local message = L("物品链接已填入聊天框，请确认频道后按回车发送。")
        if n < #rows then
            message = string.format(L("已填入 %d 件（共 %d 件符合筛选）。翻页已关闭，再次点击将重新取同一顺序的第一批。"), n, #rows)
        end
        linkStatus(scope, string.format(L("已填入 %d 件"), n), message)
    end
end

function A:RefreshButton()
    if not self.button or not self.saved then return end
    local shown = not IsInGamepadPreferredMode() and SCENE_MANAGER:IsShowing("inventory")
    local buttons = {}
    local function register(button, enabled)
        if not button then return end
        button:SetHidden(not (shown and enabled))
        button:ClearAnchors()
        if enabled then buttons[#buttons+1] = button end
    end
    register(self.button, self.saved.showButton)
    register(self.linkButton, self.saved.showLinkButton)
    for _, definition in ipairs(self.linkCategories) do
        register(self.categoryButtons and self.categoryButtons[definition.id],
            self.saved.showLinkButton and self.saved.showCategoryLinks and self.saved[definition.setting])
    end
    -- Keep the established inventory-left anchor. Compact consecutive rows;
    -- wrap left when the stack would reach the bottom of the GUI.
    local x, y = self.saved.xOffset, self.saved.yOffset
    local rows = math.max(1, #buttons)
    if self.saved.showCategoryLinks and GuiRoot and GuiRoot.GetBottom and ZO_PlayerInventory.GetTop then
        local available = GuiRoot:GetBottom() - ZO_PlayerInventory:GetTop() - y - 8
        if available < 32 then
            y = math.max(0, y + available - 32)
            available = GuiRoot:GetBottom() - ZO_PlayerInventory:GetTop() - y - 8
        end
        rows = math.max(1, math.min(rows, math.floor((available + 6) / 38)))
    end
    for i, button in ipairs(buttons) do
        local row, col = (i-1) % rows, math.floor((i-1) / rows)
        button:SetAnchor(TOPRIGHT, ZO_PlayerInventory, TOPLEFT, x - col * 180, y + row * 38)
    end
    self:RefreshLinkCaption()
end

function A:CreateButton()
    if self.button or not WINDOW_MANAGER or not ZO_PlayerInventory then return end
    local b = WINDOW_MANAGER:CreateControlFromVirtual("CZCA_BackpackBindButton", ZO_PlayerInventory, "ZO_DefaultButton")
    b:SetDimensions(152, 32)
    b:SetText(L("一键绑定"))
    b:SetMouseEnabled(true)
    b:SetHandler("OnClicked", function() self:ManualBind(false) end)
    self.button = b
    local share = WINDOW_MANAGER:CreateControlFromVirtual("CZCA_BackpackLinkButton", ZO_PlayerInventory, "ZO_DefaultButton")
    share:SetDimensions(152, 32)
    share:SetMouseEnabled(true)
    share:SetHandler("OnClicked", function() self:LinkGear(api("IsShiftKeyDown") == true) end)
    self.linkButton = share
    self.categoryButtons = {}
    for _, definition in ipairs(self.linkCategories) do
        local id = definition.id
        local button = WINDOW_MANAGER:CreateControlFromVirtual("CZCA_BackpackLink_" .. id, ZO_PlayerInventory, "ZO_DefaultButton")
        button:SetDimensions(174, 32)
        button:SetMouseEnabled(true)
        button:SetHidden(true)
        button:SetHandler("OnClicked", function() self:LinkGear(api("IsShiftKeyDown") == true, id) end)
        self.categoryButtons[id] = button
    end
    local scene = SCENE_MANAGER:GetScene("inventory")
    if scene then scene:RegisterCallback("StateChange", function() self:RefreshButton() end) end
    EVENT_MANAGER:RegisterForEvent(self.name .. "_Mode", EVENT_GAMEPAD_PREFERRED_MODE_CHANGED, function() self:RefreshButton() end)
    self:RefreshButton()
end

function A:OnActivated()
    self.isActive = true
    self:InitLinkHistory()
    if not self.button then self:CreateButton() end
    self:RefreshButton()
end

-- Migrate settings from the old RX addon only when no CZ settings exist.
-- For an existing installation, copy SavedVariables/RXCollectionAssistant.lua
-- to SavedVariables/CZCollectionAssistant.lua before starting the game.
local function migrateSavedVariables()
    local old = _G["RXCollectionAssistant_Saved"]
    local current = _G["CZCollectionAssistant_Saved"]
    if type(old) == "table" and next(old) ~= nil and
        (type(current) ~= "table" or next(current) == nil) then
        local function clone(t)
            local out = {}
            for k, v in pairs(t) do
                out[k] = type(v) == "table" and clone(v) or v
            end
            return out
        end
        _G["CZCollectionAssistant_Saved"] = clone(old)
    end
end

local function init(_, addonName)
    if addonName ~= A.name then return end
    EVENT_MANAGER:UnregisterForEvent(A.name, EVENT_ADD_ON_LOADED)
    migrateSavedVariables()
    A.saved = ZO_SavedVars:NewAccountWide("CZCollectionAssistant_Saved", 1, nil, A.defaults, GetWorldName())
    A:InitLocale()
    if type(ZO_Dialogs_RegisterCustomDialog) == "function" and type(ZO_Dialogs_ShowDialog) == "function" then
        ZO_Dialogs_RegisterCustomDialog("CZCA_CONFIRM_BIND", {
            title = { text = L("一键绑定装备") },
            mainText = { text = L("根据当前装备设置绑定背包中的装备。绑定不可撤销，并可能失去交易资格。不会学习图纸、打开藏宝图或委托。确定继续？") },
            buttons = {
                { text = L("确认绑定"), callback = function() A:ManualBind(true) end },
                { text = L("取消") },
            },
        })
        A.dialogReady = true
    end
    if A.RegisterSettings then A:RegisterSettings() end
    EVENT_MANAGER:RegisterForEvent(A.name .. "_Slot", EVENT_INVENTORY_SINGLE_SLOT_UPDATE, function(...) A:OnSlotUpdate(...) end)
    EVENT_MANAGER:AddFilterForEvent(A.name .. "_Slot", EVENT_INVENTORY_SINGLE_SLOT_UPDATE, REGISTER_FILTER_BAG_ID, BAG_BACKPACK)
    EVENT_MANAGER:RegisterForEvent(A.name .. "_Activated", EVENT_PLAYER_ACTIVATED, function() A:OnActivated() end)
    EVENT_MANAGER:RegisterForEvent(A.name .. "_Deactivated", EVENT_PLAYER_DEACTIVATED, function()
        A.isActive = false; A:ClearQueue(); A:ResetLinks()
    end)
    EVENT_MANAGER:RegisterForUpdate(A.name .. "_Queue", 350, function() A:Tick() end)
    A:CreateButton()
    local function slash(args)
        args = (args or ""):match("^%s*(.-)%s*$"):lower()
        if args == "" or args == "settings" then A:OpenSettings()
        elseif args == "bind" then A:ManualBind(false)
        elseif args == "link" then A:LinkGear(false)
        elseif args == "relink" then A:LinkGear(true)
        elseif args == "use" then A:ManualUse()
        elseif args == "preview" then A:Preview()
        elseif args == "stop" then A:Stop()
        else log(L("命令：/czbind settings | bind | link | relink | use | preview | stop"), true) end
    end
    SLASH_COMMANDS["/czbind"] = slash
    SLASH_COMMANDS["/rxbind"] = slash -- legacy alias
end

EVENT_MANAGER:RegisterForEvent(A.name, EVENT_ADD_ON_LOADED, init)
