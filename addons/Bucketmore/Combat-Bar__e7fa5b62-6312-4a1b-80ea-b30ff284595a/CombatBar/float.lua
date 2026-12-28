-- 浮き出る通知: バフ切れ前・スタック・ウルト・ポーション・プロック
local CombatBar = CombatBar
local EM, WM = EVENT_MANAGER, WINDOW_MANAGER
local NAME = "CombatBarFloat"
local SV, RS -- SV=通知設定 / RS=旧READY設定(必要数と音を引き継ぐ)

local DEF = {
    buff = true, stack = true, ult = true, potion = true, combatOnly = true, keep = false,
    lead = 2, size = 32, x = 0, y = -120, dir = "上", distance = 80, duration = 1.5,
    buffColor = { 1, 1, 0.2 }, stackColor = { 0.8, 0.4, 1 },
    ultColor = { 1, 0.8, 0 }, potionColor = { 0.3, 1, 0.3 },
    procColor = { 0.3, 0.9, 1 }, debuffColor = { 1, 0.3, 0.3 }, maxSound = false,
    procEnd = false, procendColor = { 0.6, 0.6, 0.6 },
    lx = -350, ly = 0, ldir = "左", rx = 350, ry = 0, rdir = "右", dealtColor = { 1, 0.55, 0.1 },
}
local RDEF = { grim = 5, merciless = 5, relentless = 4, bound = 4, skillSound = false, set = true, setSound = false }
local KINDS = {
    grim = { 61902, 61907, 122585 }, merciless = { 61919, 61930, 122586 },
    relentless = { 61927, 61932, 122587 }, bound = { 24165, 203447 },
}
local BUFF_KIND = { [122585] = "grim", [122586] = "merciless", [122587] = "relentless", [203447] = "bound" }
local kindOf = {}
for k, ids in pairs(KINDS) do for _, id in ipairs(ids) do kindOf[id] = k end end
local DIRS = { ["上"] = { 0, -1 }, ["下"] = { 0, 1 }, ["左"] = { -1, 0 }, ["右"] = { 1, 0 } }
-- 上=今やる / 左=自分に起きた / 右=敵に与えた
local ZONES = { { id = "top", x = "x", y = "y", dir = "dir" }, { id = "left", x = "lx", y = "ly", dir = "ldir" },
    { id = "right", x = "rx", y = "ry", dir = "rdir" } }
local ZONE_OF = { proc = "left", debuff = "left", procend = "left", dealt = "right" }
local lastHit = {} -- 敵に与えたダメージ名 → 最後に当たった時刻
local BARS = { HOTBAR_CATEGORY_PRIMARY, HOTBAR_CATEGORY_BACKUP }

local win, keepLabel
local pools, running = { top = {}, left = {}, right = {} }, false
local armed, shown, soundOn = {}, {}, {}
local potionEnd, previewNext, previewStep = 0, 0, 0
local seenStacks = {} -- このログイン中に自分に付いたスタック効果(登録候補)

-- プロック候補はバフ=SV.seen / デバフ=SV.seenDebuff に保存する(新しい順・各最大60件)
local lastNotice = {} -- かけ直し通知の連発防止(3秒)
local present = nil -- 前回の走査で付いていた効果名(nil=初回)

local function Now() return GetGameTimeSeconds() end
local function Font(size) return string.format("$(BOLD_FONT)|%d|thick-outline", size) end
local function Clean(name) return zo_strformat("<<1>>", name or "") end

local function Scene()
    local hud = SCENE_MANAGER:IsShowing("hud") or SCENE_MANAGER:IsShowing("hudui")
    return hud, (not hud and not ZO_ActionBar1:IsHidden())
end

local function Draw()
    local now, alive = Now(), false
    local hud, preview = Scene()
    for _, z in ipairs(ZONES) do
        local d = DIRS[SV[z.dir]] or DIRS["上"]
        local live = {}
        for _, p in ipairs(pools[z.id]) do
            if p.start and now - p.start < SV.duration then live[#live + 1] = p
            else p.start = nil p.label:SetHidden(true) end
        end
        table.sort(live, function(a, b) return a.start > b.start end)
        local sign = d[2] < 0 and -1 or 1
        for row, p in ipairs(live) do
            local t = p.start and (now - p.start) / SV.duration
            if t and t < 1 and (hud or preview) then
                alive = true
                p.label:SetFont(Font(SV.size))
                p.label:SetColor(unpack(SV[p.kind .. "Color"]))
                p.label:ClearAnchors()
                p.label:SetAnchor(CENTER, GuiRoot, CENTER, SV[z.x] + d[1] * SV.distance * t,
                    SV[z.y] + d[2] * SV.distance * t + sign * (row - 1) * (SV.size + 10))
                p.label:SetAlpha(t < 0.7 and 1 or (1 - t) / 0.3)
                p.label:SetHidden(false)
            else
                p.start = nil
                p.label:SetHidden(true)
            end
        end
    end
    if not alive and running then
        running = false
        EM:UnregisterForUpdate(NAME .. "Anim")
    end
end

-- 同じ通知は出し直し。空きが無ければ一番古いものを使う
local function Pop(kind, text)
    local pool = pools[ZONE_OF[kind] or "top"]
    local target, oldest
    for _, p in ipairs(pool) do
        if p.start and p.kind == kind and p.text == text then target = p break end
    end
    if not target then
        for _, p in ipairs(pool) do
            if not p.start then target = p break end
            if not oldest or p.start < oldest.start then oldest = p end
        end
    end
    target = target or oldest
    target.kind, target.text, target.start = kind, text, Now()
    target.label:SetText(text)
    if not running then
        running = true
        EM:RegisterForUpdate(NAME .. "Anim", 30, Draw)
    end
    Draw()
end

-- 条件が「満たされた瞬間」に1回だけ通知する
local function Edge(key, on, kind, text, keepList)
    if on and not armed[key] then Pop(kind, text) end
    armed[key] = on
    if on then keepList[#keepList + 1] = text end
end

local function Sound(key, on, enabled, name, soundKey)
    if on and not soundOn[key] and enabled then CombatBar.PlayResourceWarning(name, soundKey) end
    soundOn[key] = on
end

-- 一度でも付いた効果をプロック登録の候補に残す。lengthは効果秒数(0=常時)
local function Remember(list, name, length, id)
    for i = #list, 1, -1 do
        if list[i].name == name then
            length = math.max(length, list[i].len)
            table.remove(list, i)
        end
    end
    table.insert(list, 1, { name = name, len = length, id = id })
    list[61] = nil
end

-- 自分が敵に与えたダメージ。3秒以上途切れてから当たった時を「発動」とする
local function OnDealt(_, result, isError, abilityName, _, _, _, _, _, targetType, _, _, _, _, _, _, abilityId)
    if isError or targetType == COMBAT_UNIT_TYPE_PLAYER then return end
    local name = Clean(abilityName)
    if name == "" then name = Clean(GetAbilityName(abilityId)) end
    if name == "" then return end
    local now = Now()
    local last = lastHit[name]
    lastHit[name] = now
    if last and now - last < 3 then return end
    Remember(SV.seenDealt, name, 0, abilityId)
    if SV.dealtProcs[name] and not IsUnitDead("player") and (not SV.combatOnly or IsUnitInCombat("player")) then
        Pop("dealt", name .. " 発動")
    end
end

local function CheckStacks(visible, keepList)
    local current, now_on = {}, {}
    local now = Now()
    local stacks, custom, gStacks, gName = {}, {}, 0, nil
    for i = 1, GetNumBuffs("player") do
        local name, started, ending, _, count, _, _, effectType, _, _, id = GetUnitBuffInfo("player", i)
        local clean = name and Clean(name) or ""
        if clean ~= "" then
            local debuff = effectType == BUFF_EFFECT_TYPE_DEBUFF
            local length = math.max(0, zo_floor((ending or 0) - (started or 0) + 0.5))
            -- バフとデバフ、常時効果と時間付きの効果は別々に見る
            local key = (debuff and "D" or "B") .. (length > 0 and "T" or "P") .. clean
            local seenNow = current[key]
            local begin = math.max(started or 0, seenNow and seenNow.begin or 0)
            current[key] = { begin = begin, name = clean, debuff = debuff }
            if not (present and present[key]) and not seenNow then
                Remember(debuff and SV.seenDebuff or SV.seen, clean, length, id)
            end
        end
        if (count or 0) > 0 and not BUFF_KIND[id] and not kindOf[id] then seenStacks[id] = Clean(name) end
        custom[id] = count
        if BUFF_KIND[id] then
            stacks[BUFF_KIND[id]] = count
        elseif name and (name:find("流血の盗賊", 1, true) or name:find("Gorethief", 1, true)) then
            gStacks, gName = count, Clean(name)
        end
    end
    -- 通知は付いた瞬間(起動時から付いている効果は出さない)。かけ直しは選んだ効果だけ
    if present then
        for key, e in pairs(current) do
            local reg = (e.debuff and SV.debuffProcs or SV.procs)[e.name]
            local old = present[key]
            local fresh = reg and not old
            local again = reg and old and type(reg) == "table" and reg.again
                and e.begin > old.begin + 0.1 and now - (lastNotice[key] or 0) >= 3
            if visible and (fresh or again) then
                lastNotice[key] = now
                now_on[e.debuff and "debuff" or "proc"] = now_on[e.debuff and "debuff" or "proc"] or {}
                now_on[e.debuff and "debuff" or "proc"][e.name] = true
            end
        end
    end
    if present and SV.procEnd and visible and not IsUnitDead("player") then
        local alive, ended = {}, {}
        for _, e in pairs(current) do alive[(e.debuff and "D" or "B") .. e.name] = true end
        for _, e in pairs(present) do
            local id = (e.debuff and "D" or "B") .. e.name
            if (e.debuff and SV.debuffProcs or SV.procs)[e.name] and not alive[id] then ended[id] = e.name end
        end
        for _, name in pairs(ended) do Pop("procend", name .. " 終了") end
    end
    present = current
    for kind, names in pairs(now_on) do
        for name in pairs(names) do Pop(kind, name .. " 発動") end
    end
    local slotted = {}
    for _, bar in ipairs(BARS) do
        for slot = 3, 7 do
            local id = CombatBar.GetSlotBoundAbilityId(slot, bar)
            if kindOf[id] then slotted[kindOf[id]] = Clean(GetAbilityName(id)) end
        end
    end
    for kind in pairs(KINDS) do
        local on = slotted[kind] ~= nil and (stacks[kind] or 0) >= RS[kind]
        Sound(kind, on and visible and SV.stack, RS.skillSound, RS.skillSoundName, "skillSoundName")
        Edge(kind, on and visible and SV.stack, "stack", slotted[kind] or "", keepList)
    end
    for id, c in pairs(SV.custom) do
        local key = "custom" .. id
        local ready = (custom[id] or 0) >= c.need
        Sound(key, ready and visible and SV.stack, RS.skillSound, RS.skillSoundName, "skillSoundName")
        Edge(key, ready and visible and SV.stack, "stack", c.name, keepList)
    end
    local on = RS.set and gStacks >= 10
    Sound("set", on and visible and SV.stack, RS.setSound, RS.setSoundName, "setSoundName")
    Edge("set", on and visible and SV.stack, "stack", gName or "流血の盗賊", keepList)
end

local function CheckUlt(visible, keepList)
    local current, max = GetUnitPower("player", COMBAT_MECHANIC_FLAGS_ULTIMATE)
    local full = current >= ((max and max > 0) and max or 500)
    local done, slotted = {}, false
    for i, bar in ipairs(BARS) do
        local id = CombatBar.GetSlotBoundAbilityId(8, bar)
        local on = false
        if id and id > 0 then
            slotted = true
            if not done[id] then
                done[id] = true
                local cost = id == 113105 and 70 or GetAbilityCost(id, COMBAT_MECHANIC_FLAGS_ULTIMATE, nil, "player")
                on = cost > 0 and current >= cost
            end
        end
        on = on and visible and SV.ult
        local key, name = "ult" .. i, on and Clean(GetAbilityName(id)) or ""
        -- MAXの時は「MAX」だけ出す(状態は覚えておき、使った直後に出し直さない)
        if on and full then
            armed[key] = true
            keepList[#keepList + 1] = name
        else
            Edge(key, on, "ult", name, keepList)
        end
    end
    local on = full and slotted and visible and SV.ult
    if on and not armed.ultMax then
        Pop("ult", "アルティメット MAX")
        if SV.maxSound then CombatBar.PlayResourceWarning(SV.maxSoundName, "ultMax") end
    end
    armed.ultMax = on
end

-- 残り時間はCombat Barが追っている値を使う
local function CheckBuffs(visible, now)
    local seen = {}
    for bar, offset in ipairs({ 0, 20 }) do
        for slot = 3, 7 do
            local index = slot + offset
            local effectId, abilityId = CombatBar.GetSlottedEffect(index)
            local effect = effectId and effectId ~= 0 and CombatBar.effects[effectId]
            if effect and not effect.isDebuff and not effect.ignore and not kindOf[abilityId]
                and effect.endTime and not seen[abilityId] then
                seen[abilityId] = true
                local left = effect.endTime - now
                if left > SV.lead then
                    shown[abilityId] = true -- 切れ前通知の準備(かけ直しもここに戻る)
                elseif left > 0 and shown[abilityId] then
                    shown[abilityId] = nil
                    local enabled = SV.slot[(bar - 1) * 5 + slot - 2]
                    if visible and SV.buff and enabled then Pop("buff", Clean(GetAbilityName(abilityId))) end
                else
                    shown[abilityId] = nil
                end
            end
        end
    end
end

local function CheckPotion(visible, now)
    local cat = HOTBAR_CATEGORY_QUICKSLOT_WHEEL
    local slot = GetCurrentQuickslot()
    if GetItemLinkItemType(GetSlotItemLink(slot, cat)) ~= ITEMTYPE_POTION then
        -- 別の物に切り替えてもクールダウンの終了予定は残す
    else
        local remain, duration = GetSlotCooldownInfo(slot, cat)
        if duration > 5000 and remain > 0 then potionEnd = now + remain / 1000 end
    end
    if potionEnd > 0 and now >= potionEnd then
        potionEnd = 0
        if visible and SV.potion then
            local name = GetItemLinkItemType(GetSlotItemLink(slot, cat)) == ITEMTYPE_POTION and Clean(GetSlotName(slot, cat))
            Pop("potion", name or "ポーション")
        end
    end
end

local function Preview(now)
    if now < previewNext then return end
    previewNext = now + SV.duration / 2
    local samples = {
        { { "buff", "上：バフ切れ" }, { "stack", "上：スタック" }, { "ult", "上：ウルト" }, { "potion", "上：ポーション" } },
        { { "proc", "左：自分の発動" }, { "debuff", "左：受けたデバフ" }, { "procend", "左：終了" } },
        { { "dealt", "右：敵に与えた" } },
    }
    previewStep = previewStep + 1
    for _, list in ipairs(samples) do
        local s = list[(previewStep - 1) % #list + 1]
        Pop(s[1], s[2])
    end
end

local function Tick()
    local now = Now()
    local hud, preview = Scene()
    local visible = not IsUnitDead("player") and (not SV.combatOnly or IsUnitInCombat("player"))
    local keepList = {}
    CheckStacks(visible, keepList)
    CheckUlt(visible, keepList)
    CheckBuffs(visible, now)
    CheckPotion(visible, now)
    if preview then Preview(now) end
    keepLabel:SetFont(Font(zo_floor(SV.size * 0.6)))
    keepLabel:SetText(preview and "残る表示の見本" or table.concat(keepList, "  "))
    keepLabel:SetHidden(not (SV.keep and (hud or preview)))
end

local function Apply()
    win:ClearAnchors()
    win:SetAnchor(CENTER, GuiRoot, CENTER, SV.x, SV.y)
    keepLabel:ClearAnchors()
    keepLabel:SetAnchor(CENTER, win, CENTER, 0, -SV.size)
end

local function Fill(t, def)
    for k, v in pairs(def) do if t[k] == nil then t[k] = v end end
    return t
end

local function Init(sv)
    sv.float = Fill(sv.float or {}, DEF)
    sv.ready = Fill(sv.ready or {}, RDEF)
    SV, RS = sv.float, sv.ready
    CombatBar.procFirst = SV.reopen == true -- 再読み込み直後だけプロックを一番上に並べる
    SV.slot = SV.slot or {}
    SV.custom = SV.custom or {}
    SV.procs = SV.procs or {}
    SV.seen = SV.seen or {}
    SV.seenDebuff = SV.seenDebuff or {}
    SV.debuffProcs = SV.debuffProcs or {}
    SV.seenDealt = SV.seenDealt or {}
    SV.dealtProcs = SV.dealtProcs or {}
    for i = 1, 10 do if SV.slot[i] == nil then SV.slot[i] = true end end
    local sounds = CombatBar.GetWarnSoundNames()
    RS.skillSoundName = RS.skillSoundName or sounds[1]
    RS.setSoundName = RS.setSoundName or sounds[1]
    SV.maxSoundName = SV.maxSoundName or sounds[1]

    win = WM:CreateTopLevelWindow(NAME)
    win:SetDimensions(10, 10)
    win:SetDrawTier(DT_HIGH)
    for _, z in ipairs(ZONES) do
        for i = 1, (z.id == "top" and 4 or 3) do
            local label = WM:CreateControl(NAME .. z.id .. i, win, CT_LABEL)
            label:SetHidden(true)
            pools[z.id][i] = { label = label }
        end
    end
    keepLabel = WM:CreateControl(NAME .. "Keep", win, CT_LABEL)
    keepLabel:SetHidden(true)
    Apply()
    EM:RegisterForEvent(NAME .. "Reopen", EVENT_PLAYER_ACTIVATED, function()
        EM:UnregisterForEvent(NAME .. "Reopen", EVENT_PLAYER_ACTIVATED)
        if not SV.reopen then return end
        SV.reopen = false
        zo_callLater(function()
            local lam = LibAddonMenu2
            if lam and lam.OpenToPanel and CombatBar.panel then pcall(lam.OpenToPanel, lam, CombatBar.panel) end
        end, 1000)
    end)
    EM:RegisterForUpdate(NAME, 100, Tick)
    for i, result in ipairs({ ACTION_RESULT_DAMAGE, ACTION_RESULT_CRITICAL_DAMAGE, ACTION_RESULT_DOT_TICK,
        ACTION_RESULT_DOT_TICK_CRITICAL, ACTION_RESULT_BLOCKED_DAMAGE, ACTION_RESULT_DAMAGE_SHIELDED }) do
        local key = NAME .. "Dealt" .. i
        EM:RegisterForEvent(key, EVENT_COMBAT_EVENT, OnDealt)
        EM:AddFilterForEvent(key, EVENT_COMBAT_EVENT, REGISTER_FILTER_SOURCE_COMBAT_UNIT_TYPE, COMBAT_UNIT_TYPE_PLAYER,
            REGISTER_FILTER_COMBAT_RESULT, result)
    end
end

local function Opt(t, kind, name, key, extra)
    local c = {
        type = kind, name = name, width = "full",
        getFunc = function() return t[key] end,
        setFunc = function(v) t[key] = v Apply() end,
    }
    for k, v in pairs(extra or {}) do c[k] = v end
    return c
end

local function Slider(t, name, key, min, max, step)
    return Opt(t, "slider", name, key, { min = min, max = max, step = step or 1 })
end

local function Color(name, key)
    return {
        type = "colorpicker", name = name,
        getFunc = function() return unpack(SV[key]) end,
        setFunc = function(r, g, b) SV[key] = { r, g, b } end,
    }
end

local pickName, regName = nil, nil
local pickIds, regIds = {}, {}

local function Names(source, ids, label)
    local list = {}
    for k in pairs(ids) do ids[k] = nil end
    for id, v in pairs(source) do
        local n = label(v)
        if ids[n] then n = n .. " (" .. id .. ")" end
        ids[n] = id
        list[#list + 1] = n
    end
    table.sort(list)
    if #list == 0 then list[1] = "なし" end
    return list
end

local function PickList() return Names(seenStacks, pickIds, function(v) return v end) end
local function RegList() return Names(SV.custom, regIds, function(v) return v.name end) end

local function RefreshLists()
    local p, r = WM:GetControlByName("CombatBarFloatPick"), WM:GetControlByName("CombatBarFloatReg")
    if p then p:UpdateChoices(PickList()) end
    if r then r:UpdateChoices(RegList()) end
end

local function Selected() local id = regIds[regName] return id and SV.custom[id], id end

local function StackControls()
    return {
        { type = "description", title = "[ スタック効果の登録 ]",
          text = "一度自分に付いたスタック効果が候補に出ます。付けたあと「一覧を更新」を押してください。" },
        { type = "button", name = "一覧を更新", func = RefreshLists },
        { type = "dropdown", name = "候補", choices = PickList(), reference = "CombatBarFloatPick", scrollable = 15,
          getFunc = function() return pickName end, setFunc = function(v) pickName = v end },
        { type = "button", name = "追加", func = function()
              local id = pickIds[pickName]
              if id then
                  SV.custom[id] = SV.custom[id] or { name = seenStacks[id], need = 5 }
                  RefreshLists()
              end
          end },
        { type = "dropdown", name = "登録済み", choices = RegList(), reference = "CombatBarFloatReg", scrollable = 15,
          getFunc = function() return regName end, setFunc = function(v) regName = v end },
        { type = "slider", name = "何個で通知するか(登録済みで選んだ効果)", min = 1, max = 20, step = 1,
          getFunc = function() local c = Selected() return c and c.need or 5 end,
          setFunc = function(v) local c = Selected() if c then c.need = v end end },
        { type = "button", name = "選んだ効果を削除", func = function()
              local c, id = Selected()
              if c then
                  SV.custom[id] = nil
                  armed["custom" .. id], soundOn["custom" .. id] = nil, nil
                  regName = nil
                  RefreshLists()
              end
          end },
    }
end

local pickProc, pickDebuff, regProc = nil, nil, nil
local pickDealt, pickIds3 = nil, {}
local pickIds1, pickIds2, regKeys = {}, {}, {} -- 表示名 → 効果

local function PickFrom(list, registered, map)
    local out = {}
    for k in pairs(map) do map[k] = nil end
    for _, v in ipairs(list) do
        if not registered[v.name] then
            local label = v.name .. (v.len > 0 and ("（" .. v.len .. "秒）") or "（常時）")
            if v.id then label = label .. " " .. v.id end
            map[label] = v.name
            out[#out + 1] = label
        end
    end
    if #out == 0 then out[1] = "なし" end
    return out
end
local function BuffPicks() return PickFrom(SV.seen, SV.procs, pickIds1) end
local function DebuffPicks() return PickFrom(SV.seenDebuff, SV.debuffProcs, pickIds2) end

local function DealtPicks()
    local out = {}
    for k in pairs(pickIds3) do pickIds3[k] = nil end
    for _, v in ipairs(SV.seenDealt) do
        if not SV.dealtProcs[v.name] then
            local label = v.name .. (v.id and (" " .. v.id) or "")
            pickIds3[label] = v.name
            out[#out + 1] = label
        end
    end
    if #out == 0 then out[1] = "なし" end
    return out
end

local function ProcRegList()
    local out = {}
    for k in pairs(regKeys) do regKeys[k] = nil end
    for _, set in ipairs({ { SV.procs, "（バフ）" }, { SV.debuffProcs, "（デバフ）" }, { SV.dealtProcs, "（敵）" } }) do
        for name in pairs(set[1]) do
            local label = name .. set[2]
            regKeys[label] = { set[1], name }
            out[#out + 1] = label
        end
    end
    table.sort(out)
    if #out == 0 then out[1] = "なし" end
    return out
end

local function RefreshProcLists()
    for control, fn in pairs({ CombatBarFloatProcPick = BuffPicks, CombatBarFloatDebuffPick = DebuffPicks,
        CombatBarFloatProcReg = ProcRegList, CombatBarFloatDealtPick = DealtPicks }) do
        local c = WM:GetControlByName(control)
        if c then c:UpdateChoices(fn()) end
    end
end

local function Register(set, name)
    if name then
        set[name] = { again = false }
        RefreshProcLists()
    end
end

local function ProcControls()
    return {
        { type = "button", name = "画面を再読み込み（一覧に反映）", func = function() SV.reopen = true ReloadUI("ingame") end },
        { type = "description", text = "効果を発動させたあと、再読み込みすると候補に出ます(バフ・デバフ・敵に与えた攻撃、各60件)。敵に与えた攻撃には通常の攻撃も混ざります。\n候補を選んで「追加」を押し、もう一度再読み込みすると「登録済み」に反映されます。追加した通知は、再読み込みしなくても有効です。\n削除の一覧反映と、追加した効果のかけ直し設定にも再読み込みが必要です。" },
        { type = "checkbox", name = "効果が切れたら「終了」も通知",
          getFunc = function() return SV.procEnd end, setFunc = function(v) SV.procEnd = v end },
        { type = "divider" },
        { type = "dropdown", name = "バフの候補", choices = BuffPicks(), reference = "CombatBarFloatProcPick", scrollable = 15,
          getFunc = function() return pickProc end, setFunc = function(v) pickProc = v end },
        { type = "button", name = "バフを追加", func = function()
              local name = pickIds1[pickProc]
              pickProc = nil
              Register(SV.procs, name)
          end },
        { type = "dropdown", name = "デバフの候補", choices = DebuffPicks(), reference = "CombatBarFloatDebuffPick", scrollable = 15,
          getFunc = function() return pickDebuff end, setFunc = function(v) pickDebuff = v end },
        { type = "button", name = "デバフを追加", func = function()
              local name = pickIds2[pickDebuff]
              pickDebuff = nil
              Register(SV.debuffProcs, name)
          end },
        { type = "dropdown", name = "敵に与えた攻撃の候補", choices = DealtPicks(), reference = "CombatBarFloatDealtPick", scrollable = 15,
          getFunc = function() return pickDealt end, setFunc = function(v) pickDealt = v end },
        { type = "button", name = "敵への効果を追加", func = function()
              local name = pickIds3[pickDealt]
              pickDealt = nil
              Register(SV.dealtProcs, name)
          end },
        { type = "divider" },
        { type = "dropdown", name = "登録済み", choices = ProcRegList(), reference = "CombatBarFloatProcReg", scrollable = 15,
          getFunc = function() return regProc end, setFunc = function(v) regProc = v end },
        { type = "checkbox", name = "かけ直しでも通知(バフ・デバフのみ。敵の通知には使えません)",
          tooltip = "効果が残ったまま発動し直した時も出します(3秒以内の連続は出しません)。",
          getFunc = function()
              local r = regKeys[regProc]
              local v = r and r[1][r[2]]
              return type(v) == "table" and v.again or false
          end,
          setFunc = function(on)
              local r = regKeys[regProc]
              if r and r[1] ~= SV.dealtProcs and r[1][r[2]] then r[1][r[2]] = { again = on } end
          end },
        { type = "button", name = "選んだ効果を削除", func = function()
              local r = regKeys[regProc]
              if r then
                  r[1][r[2]] = nil
                  regProc = nil
                  RefreshProcLists()
              end
          end },
    }
end

local function SlotName(i)
    local bar = i <= 5 and HOTBAR_CATEGORY_PRIMARY or HOTBAR_CATEGORY_BACKUP
    local n = (i - 1) % 5 + 1
    local id = CombatBar.GetSlotBoundAbilityId(n + 2, bar)
    local label = (i <= 5 and "表" or "裏") .. n
    if id and id > 0 then label = label .. "：" .. Clean(GetAbilityName(id)) end
    return label
end

local function ResetFloat()
    for _, k in ipairs({ "x", "y", "size", "dir", "distance", "lx", "ly", "ldir", "rx", "ry", "rdir" }) do
        SV[k] = DEF[k]
    end
    for k, v in pairs(DEF) do
        if type(v) == "table" then SV[k] = { unpack(v) } end -- 色
    end
    Apply()
end

function CombatBar.GetReadyMenus()
    local sounds = CombatBar.GetWarnSoundNames()
    local function Add(list, more) for _, v in ipairs(more) do list[#list + 1] = v end end

    local basic = {
        Opt(SV, "checkbox", "バフ切れ前", "buff"),
        Opt(SV, "checkbox", "スタックが溜まった時", "stack"),
        Opt(SV, "checkbox", "ウルトが溜まった時", "ult"),
        Opt(SV, "checkbox", "ポーションが使える時", "potion"),
        Opt(SV, "checkbox", "戦闘中のみ", "combatOnly"),
        Opt(SV, "checkbox", "使うまで小さく残す(スタック・ウルト)", "keep"),
        Slider(SV, "切れる何秒前に出すか", "lead", 1, 5),
        { type = "divider" },
        { type = "description", text = "バフ切れを知らせるスキル" },
    }
    for i = 1, 10 do basic[#basic + 1] = Opt(SV.slot, "checkbox", SlotName(i), i) end


    local look = {}
    if CombatBar.barToggleOption then
        local toggle = {}
        for k, v in pairs(CombatBar.barToggleOption) do toggle[k] = v end
        toggle.tooltip = "バーを出すと、実際の位置に見本が出ます。この設定画面を開いている間のみ有効です。"
        look[1] = toggle
    end
    Add(look, {
        { type = "description", text = "今やる：バフ切れ・スタック\n　ウルト・ポーション\n自分：プロック・終了・デバフ\n敵：敵に与えた攻撃の発動\n出る場所ごとに、文字が動く\n方向を選べます。" },
        Slider(SV, "今やる：横位置", "x", -900, 900, 5),
        Slider(SV, "今やる：縦位置", "y", -500, 500, 5),
        Slider(SV, "文字の大きさ", "size", 16, 72),
        Opt(SV, "dropdown", "今やる：文字が動く方向", "dir", { choices = { "上", "下", "左", "右" } }),
        Slider(SV, "自分：横位置", "lx", -900, 900, 5),
        Slider(SV, "自分：縦位置", "ly", -500, 500, 5),
        Opt(SV, "dropdown", "自分：文字が動く方向", "ldir", { choices = { "上", "下", "左", "右" } }),
        Slider(SV, "敵：横位置", "rx", -900, 900, 5),
        Slider(SV, "敵：縦位置", "ry", -500, 500, 5),
        Opt(SV, "dropdown", "敵：文字が動く方向", "rdir", { choices = { "上", "下", "左", "右" } }),
        Slider(SV, "動く距離", "distance", 0, 300, 10),
        Opt(SV, "slider", "表示秒数", "duration", { min = 0.5, max = 3, step = 0.1, decimals = 1 }),
        Color("バフ切れの色", "buffColor"),
        Color("スタックの色", "stackColor"),
        Color("ウルトの色", "ultColor"),
        Color("ポーションの色", "potionColor"),
        Color("プロックの色", "procColor"),
        Color("受けたデバフの色", "debuffColor"),
        Color("終了の色", "procendColor"),
        Color("敵に与えた通知の色", "dealtColor"),
        { type = "divider" },
        { type = "button", name = "通知の位置・色などを初期値に戻す", func = ResetFloat },
    })

    local stack = {
        Slider(RS, "暗殺者の集中の必要数", "grim", 1, 10),
        Slider(RS, "無慈悲な決意の必要数", "merciless", 1, 10),
        Slider(RS, "容赦なき集中の必要数", "relentless", 1, 10),
        Slider(RS, "バウンドアーマメントの必要数", "bound", 1, 8),
        Opt(RS, "checkbox", "流血の盗賊を通知", "set"),
        { type = "divider" },
        Opt(RS, "checkbox", "スキルのスタックで音を鳴らす", "skillSound"),
        Opt(RS, "dropdown", "音", "skillSoundName", { choices = sounds }),
        CombatBar.RhythmOption("skillSoundName"),
        { type = "button", name = "音を試聴", func = function() CombatBar.PlayResourceWarning(RS.skillSoundName, "skillSoundName") end },
        Opt(RS, "checkbox", "流血の盗賊で音を鳴らす", "setSound"),
        Opt(RS, "dropdown", "音", "setSoundName", { choices = sounds }),
        CombatBar.RhythmOption("setSoundName"),
        { type = "button", name = "音を試聴", func = function() CombatBar.PlayResourceWarning(RS.setSoundName, "setSoundName") end },
        { type = "divider" },
        Opt(SV, "checkbox", "アルティメットMAXで音を鳴らす", "maxSound"),
        Opt(SV, "dropdown", "MAXの音", "maxSoundName", { choices = sounds }),
        CombatBar.RhythmOption("ultMax"),
        { type = "button", name = "音を試聴", func = function() CombatBar.PlayResourceWarning(SV.maxSoundName, "ultMax") end },
    }
    Add(stack, StackControls())

    local function Sub(name, tooltip, controls)
        return { type = "submenu", name = name, tooltip = tooltip, controls = controls }
    end
    return {
        Sub("通知：基本", "バフが切れる前、スタックやウルトが溜まった時、ポーションが使える時に、文字が浮き出て知らせます。", basic),
        Sub("通知：位置と見た目", "浮き出る文字の位置・大きさ・動き・色を設定します。", look),
        Sub("通知：スタックと音", "スタックの必要数と通知音を設定します。", stack),
        Sub("通知：プロック", "登録したバフ・デバフが付いた時に知らせます。", ProcControls()),
    }
end

-- 更新履歴は1行=1項目(項目名の表示は説明文より大きい)
local HISTORY = {
    { "v3.7.6", "初期化は位置と見た目だけ", "通知OFF中はスタック音なし", "敵のかけ直し説明を追加",
      "再読み込み後プロックを上に", "更新履歴を独立" },
    { "v3.7.5", "通知の重なり対策", "場所の説明と文字色", "再読み込み後に設定を開く" },
    { "v3.7.4", "通知を上・左・右に分割", "敵への攻撃の発動通知" },
    { "v3.7.3", "再読み込みボタン", "「発動／終了」表示" },
    { "v3.7.2", "デバフのプロック登録", "通知設定を4分割", "ウルトMAX音" },
}
function CombatBar.GetHistoryMenu()
    local controls = {}
    for _, v in ipairs(HISTORY) do
        controls[#controls + 1] = { type = "header", name = v[1] }
        for i = 2, #v do
            controls[#controls + 1] = { type = "button", name = v[i], func = function() end }
        end
    end
    return { type = "submenu", name = "更新履歴", controls = controls }
end

-- 項目名と説明文は白、見出しは金。色指定済みと無効化される項目は触らない
local function Paint(text, color)
    if type(text) ~= "string" or text == "" or text:find("|c", 1, true) then return text end
    return "|c" .. color .. text .. "|r"
end
function CombatBar.PaintMenu(list)
    for _, c in ipairs(list) do
        local head = c.type == "submenu" or c.type == "header"
        if not c.disabled then
            c.name = Paint(c.name, head and "ffdf80" or "ffffff")
            if c.type == "description" then
                c.title = Paint(c.title, "ffdf80")
                c.text = Paint(c.text, "ffffff")
            end
        end
        if c.controls then CombatBar.PaintMenu(c.controls) end
    end
end

local build = CombatBar.BuildMenu
CombatBar.BuildMenu = function(sv, ...)
    Init(sv)
    return build(sv, ...)
end
