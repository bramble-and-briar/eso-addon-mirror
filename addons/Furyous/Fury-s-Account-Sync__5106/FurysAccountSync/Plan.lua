-- Fury's Account Sync - the plan: what would change on this account when it takes the snapshot.

local AS = FurysAccountSync
local I = AS.inner
local Captureable, ForEachAction = I.Captureable, I.ForEachAction

-- Keybinds
local function Combo(key, m1, m2, m3, m4)
    return key .. ":" .. (m1 or 0) .. ":" .. (m2 or 0) .. ":" .. (m3 or 0) .. ":" .. (m4 or 0)
end

-- Every slot the snapshot knows about as { actionName, slot, key, m1, m2, m3, m4 }, key 0 = unbound.
-- Snapshots from 0.1.0 and 0.1.1 already stored that list as "keybinds".
local function SnapshotSlots(snap)
    if snap.keybinds then return snap.keybinds end
    local held = {}
    for _, k in ipairs(snap.binds or {}) do held[k[1] .. "#" .. k[2]] = k end
    local list = {}
    for _, actionName in ipairs(snap.actions or {}) do
        for binding = 1, GetMaxBindingsPerAction() do
            list[#list + 1] = held[actionName .. "#" .. binding] or { actionName, binding, 0, 0, 0, 0, 0 }
        end
    end
    return list
end

-- What would change on this account, as a plan table. Its fields are listed in docs/CODE-NOTES.md.
-- One saved key slot: noted in plan.bind or plan.unbind when this account has something else there.
local function PlanSlot(plan, changing, k)
    local layer, category, action = GetActionIndicesFromName(k[1])
    if not (layer and category and action) then
        plan.keysMissing = plan.keysMissing + 1
        return
    end
    local key, m1, m2, m3, m4 = GetActionBindingInfo(layer, category, action, k[2])
    local same = key == k[3] and m1 == (k[4] or 0) and m2 == (k[5] or 0) and m3 == (k[6] or 0) and m4 == (k[7] or 0)
    if same then return end
    local entry = { layer, category, action, k[2], k[3], k[4] or 0, k[5] or 0, k[6] or 0, k[7] or 0, k[1], had = key }
    changing[layer .. ":" .. category .. ":" .. action .. ":" .. k[2]] = true
    local list = (k[3] == 0 or k[3] == nil) and plan.unbind or plan.bind
    list[#list + 1] = entry
end

-- Every key held on this account right now, by layer and key combination.
local function HeldKeys()
    local held = {}
    ForEachAction(function(layer, category, action, actionName)
        for binding = 1, GetMaxBindingsPerAction() do
            local key, m1, m2, m3, m4 = GetActionBindingInfo(layer, category, action, binding)
            if key ~= 0 then
                held[layer .. "|" .. Combo(key, m1, m2, m3, m4)] = { layer, category, action, binding, 0, 0, 0, 0, 0, actionName,
                    had = key }
            end
        end
    end)
    return held
end

local function PlanKeys(plan, snap)
    local slots = SnapshotSlots(snap)
    local wanted = {}        -- what the main has in each slot
    for _, k in ipairs(slots) do wanted[k[1] .. "#" .. k[2]] = Combo(k[3], k[4], k[5], k[6], k[7]) end
    local changing = {}      -- slots this plan already clears or rebinds
    for _, k in ipairs(slots) do PlanSlot(plan, changing, k) end
    -- A key the main uses can be held here by something the snapshot doesn't cover, for example
    -- an addon the main doesn't run. That slot has to be cleared first or the key can't move.
    if #plan.bind == 0 then return end
    local held = HeldKeys()
    for _, e in ipairs(plan.bind) do
        local combo = Combo(e[5], e[6], e[7], e[8], e[9])
        local holder = held[e[1] .. "|" .. combo]
        if holder then
            local slotKey = holder[1] .. ":" .. holder[2] .. ":" .. holder[3] .. ":" .. holder[4]
            local sameSlot = (holder[2] == e[2] and holder[3] == e[3] and holder[4] == e[4])
            -- left alone when the main really has this key on both actions
            if not sameSlot and not changing[slotKey] and wanted[holder[10] .. "#" .. holder[4]] ~= combo then
                changing[slotKey] = true
                holder.takenBy = e[10]
                plan.steal[#plan.steal + 1] = holder
            end
        end
    end
end

-- The settings of one page that differ here from a saved list.
local function PlanSettings(plan, list, pageName)
    for _, e in ipairs(list or {}) do
        local cur = GetSetting(e.s, e.i)
        if Captureable(cur) and tostring(cur) ~= tostring(e.v) then
            plan.settings[#plan.settings + 1] = { s = e.s, i = e.i, v = e.v, t = e.t, old = cur, page = pageName }
        end
    end
end

local function PlanChat(plan, chat)
    local differs = (chat.fontSize ~= KEYBOARD_CHAT_SYSTEM:GetFontSizeFromSetting())
                 or (math.abs((chat.minAlpha
                     or 0) - KEYBOARD_CHAT_SYSTEM:GetMinAlpha()) > 0.002)   -- saved numbers come back with fewer digits
    for category, rgb in pairs(chat.colors or {}) do
        local r, g, b = GetChatCategoryColor(category)
        if r and (math.abs(r - rgb[1]) > 0.002 or math.abs(g - rgb[2]) > 0.002 or math.abs(b - rgb[3]) > 0.002) then
            differs = true
        end
    end
    plan.chat = differs
    plan.chatData = chat
end

local function NewPlan()
    return { settings = {}, unbind = {}, bind = {}, steal = {}, keysMissing = 0, chat = false, addons = {}, layout = {} }
end

function AS.Plan(gameOnly, skipAddons, keysOnly, settingsOnly)
    local snap = AS.SV().snapshot
    local plan = NewPlan()
    if not snap then return plan end
    local what = AS.SV().what
    if keysOnly then
        gameOnly = true
        what = { keybinds = true, chat = false, panels = {} }
    elseif settingsOnly then
        gameOnly = true
        what = { keybinds = false, chat = AS.SV().what.chat, panels = AS.SV().what.panels }
    end
    if not gameOnly then
        if what.addons and not skipAddons then plan.addons = AS.AddonPlan() end
        if what.layout then plan.layout = AS.LayoutPlan() end
    end
    for _, p in ipairs(AS.PANELS) do
        if what.panels[p.key] then PlanSettings(plan, snap.settings[p.key], p.name) end
    end
    if what.keybinds then PlanKeys(plan, snap) end
    if what.chat and snap.chat then PlanChat(plan, snap.chat) end
    return plan
end

local function KeyCount(plan)
    return #plan.unbind + #plan.bind + #plan.steal
end

-- Addon settings and window layout: the parts that need a UI reload to show.
local function ReloadCount(plan)
    return #plan.addons + #plan.layout
end

function AS.PlanCount(plan)
    return #plan.settings + #plan.unbind + #plan.bind + #plan.steal + (plan.chat and 1 or 0) + ReloadCount(plan)
end

I.KeyCount, I.ReloadCount = KeyCount, ReloadCount
I.NewPlan, I.PlanSettings, I.PlanKeys, I.PlanChat = NewPlan, PlanSettings, PlanKeys, PlanChat
