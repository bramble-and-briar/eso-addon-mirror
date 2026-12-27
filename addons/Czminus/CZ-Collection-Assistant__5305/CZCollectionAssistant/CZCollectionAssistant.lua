-- CZ Collection Assistant — original PC ESO addon.
-- Uses only public game APIs; operates on BAG_BACKPACK, never equips or sells.
local A = {
    name = "CZCollectionAssistant",
    title = "CZ Collection Assistant",
    version = "1.1.0",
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
        confirmManual = true,
        protectTradeWindow = false,
        chat = true,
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

local function log(text, always)
    if always or (A.saved and A.saved.chat) then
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
        local ok, accepted = pcall(CallSecureProtected, name, BAG_BACKPACK, slot)
        if not ok or accepted ~= true then return false, L("游戏拒绝自动操作") end
        return true
    end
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

function A:OnSlotUpdate(_, bag, slot, isNew, _, reason, countChange)
    if not self.saved or not self.saved.autoEnabled or not self.isActive or bag ~= BAG_BACKPACK then return end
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

function A:RefreshButton()
    if not self.button or not self.saved then return end
    local shown = self.saved.showButton and not api("IsInGamepadPreferredMode")
    if SCENE_MANAGER and SCENE_MANAGER.IsShowing then shown = shown and SCENE_MANAGER:IsShowing("inventory") end
    self.button:SetHidden(not shown)
    self.button:ClearAnchors()
    self.button:SetAnchor(TOPRIGHT, ZO_PlayerInventory, TOPLEFT, self.saved.xOffset, self.saved.yOffset)
end

function A:CreateButton()
    if self.button or not WINDOW_MANAGER or not ZO_PlayerInventory then return end
    local b = WINDOW_MANAGER:CreateControlFromVirtual("CZCA_BackpackBindButton", ZO_PlayerInventory, "ZO_DefaultButton")
    b:SetDimensions(152, 32)
    b:SetText(L("一键绑定"))
    b:SetMouseEnabled(true)
    b:SetHandler("OnClicked", function() self:ManualBind(false) end)
    self.button = b
    local scene = SCENE_MANAGER and SCENE_MANAGER:GetScene("inventory")
    if scene then scene:RegisterCallback("StateChange", function() self:RefreshButton() end) end
    if EVENT_GAMEPAD_PREFERRED_MODE_CHANGED then
        EVENT_MANAGER:RegisterForEvent(self.name .. "_Mode", EVENT_GAMEPAD_PREFERRED_MODE_CHANGED, function() self:RefreshButton() end)
    end
    self:RefreshButton()
end

function A:OnActivated()
    self.isActive = true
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
    EVENT_MANAGER:RegisterForEvent(A.name .. "_Activated", EVENT_PLAYER_ACTIVATED, function() A:OnActivated() end)
    if EVENT_PLAYER_DEACTIVATED then
        EVENT_MANAGER:RegisterForEvent(A.name .. "_Deactivated", EVENT_PLAYER_DEACTIVATED, function()
            A.isActive = false; A:ClearQueue()
        end)
    end
    EVENT_MANAGER:RegisterForUpdate(A.name .. "_Queue", 350, function() A:Tick() end)
    A:CreateButton()
    local function slash(args)
        args = (args or ""):match("^%s*(.-)%s*$"):lower()
        if args == "" or args == "settings" then A:OpenSettings()
        elseif args == "bind" then A:ManualBind(false)
        elseif args == "use" then A:ManualUse()
        elseif args == "preview" then A:Preview()
        elseif args == "stop" then A:Stop()
        else log(L("命令：/czbind settings | bind | use | preview | stop"), true) end
    end
    SLASH_COMMANDS["/czbind"] = slash
    SLASH_COMMANDS["/rxbind"] = slash -- legacy alias
end

EVENT_MANAGER:RegisterForEvent(A.name, EVENT_ADD_ON_LOADED, init)
