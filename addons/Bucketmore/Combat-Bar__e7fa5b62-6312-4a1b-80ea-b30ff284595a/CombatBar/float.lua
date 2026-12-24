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
    procColor = { 0.3, 0.9, 1 },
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
local BARS = { HOTBAR_CATEGORY_PRIMARY, HOTBAR_CATEGORY_BACKUP }

local win, keepLabel
local pool, running = {}, false
local armed, shown, soundOn = {}, {}, {}
local potionEnd, previewNext, previewStep = 0, 0, 0
local seenStacks = {} -- このログイン中に自分に付いたスタック効果(登録候補)

-- プロック登録の候補は SV.seen に保存する(新しい順・最大60件)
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
    local d = DIRS[SV.dir] or DIRS["上"]
    for row, p in ipairs(pool) do
        local t = p.start and (now - p.start) / SV.duration
        if t and t < 1 and (hud or preview) then
            alive = true
            p.label:SetFont(Font(SV.size))
            p.label:SetColor(unpack(SV[p.kind .. "Color"]))
            p.label:ClearAnchors()
            p.label:SetAnchor(CENTER, win, CENTER, d[1] * SV.distance * t,
                d[2] * SV.distance * t + (row - 1) * (SV.size + 6))
            p.label:SetAlpha(t < 0.7 and 1 or (1 - t) / 0.3)
            p.label:SetHidden(false)
        else
            p.start = nil
            p.label:SetHidden(true)
        end
    end
    if not alive and running then
        running = false
        EM:UnregisterForUpdate(NAME .. "Anim")
    end
end

-- 同じ通知は出し直し。空きが無ければ一番古いものを使う
local function Pop(kind, text)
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

-- 一度でも付いたバフをプロック登録の候補に残す。lengthは効果秒数(0=常時)
local function Remember(name, length)
    local list = SV.seen
    for i = #list, 1, -1 do
        if list[i].name == name then
            length = math.max(length, list[i].len)
            table.remove(list, i)
        end
    end
    table.insert(list, 1, { name = name, len = length })
    list[61] = nil
end

local function CheckStacks(visible, keepList)
    local current, now_on = {}, {}
    local stacks, custom, gStacks, gName = {}, {}, 0, nil
    for i = 1, GetNumBuffs("player") do
        local name, started, ending, _, count, _, _, effectType, _, _, id = GetUnitBuffInfo("player", i)
        local clean = name and Clean(name) or ""
        if clean ~= "" and effectType ~= BUFF_EFFECT_TYPE_DEBUFF then
            local length = math.max(0, zo_floor((ending or 0) - (started or 0) + 0.5))
            -- 同じ名前でも、常時効果と時間付きの効果は別々に見る
            local key = (length > 0 and "T" or "P") .. clean
            if not current[key] then
                current[key] = true
                if not present or not present[key] then
                    Remember(clean, length)
                    -- 通知は付いた瞬間だけ(起動時から付いている効果は出さない)
                    if present and visible and SV.procs[clean] then now_on[clean] = true end
                end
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
    present = current
    for name in pairs(now_on) do Pop("proc", name) end
    local slotted = {}
    for _, bar in ipairs(BARS) do
        for slot = 3, 7 do
            local id = CombatBar.GetSlotBoundAbilityId(slot, bar)
            if kindOf[id] then slotted[kindOf[id]] = Clean(GetAbilityName(id)) end
        end
    end
    for kind in pairs(KINDS) do
        local on = slotted[kind] ~= nil and (stacks[kind] or 0) >= RS[kind]
        Sound(kind, on, RS.skillSound, RS.skillSoundName, "skillSoundName")
        Edge(kind, on and visible and SV.stack, "stack", slotted[kind] or "", keepList)
    end
    for id, c in pairs(SV.custom) do
        local key = "custom" .. id
        local ready = (custom[id] or 0) >= c.need
        Sound(key, ready, RS.skillSound, RS.skillSoundName, "skillSoundName")
        Edge(key, ready and visible and SV.stack, "stack", c.name, keepList)
    end
    local on = RS.set and gStacks >= 10
    Sound("set", on, RS.setSound, RS.setSoundName, "setSoundName")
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
    if on and not armed.ultMax then Pop("ult", "アルティメット MAX") end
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
    local samples = { { "buff", "バフ切れ" }, { "stack", "スタック" }, { "ult", "ウルト" }, { "potion", "ポーション" },
        { "proc", "プロック" }, { "ult", "アルティメット MAX" } }
    previewStep = previewStep % #samples + 1
    Pop(samples[previewStep][1], samples[previewStep][2])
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
    SV.slot = SV.slot or {}
    SV.custom = SV.custom or {}
    SV.procs = SV.procs or {}
    SV.seen = SV.seen or {}
    for i = 1, 10 do if SV.slot[i] == nil then SV.slot[i] = true end end
    local sounds = CombatBar.GetWarnSoundNames()
    RS.skillSoundName = RS.skillSoundName or sounds[1]
    RS.setSoundName = RS.setSoundName or sounds[1]

    win = WM:CreateTopLevelWindow(NAME)
    win:SetDimensions(10, 10)
    win:SetDrawTier(DT_HIGH)
    for i = 1, 5 do
        local label = WM:CreateControl(NAME .. i, win, CT_LABEL)
        label:SetHidden(true)
        pool[i] = { label = label }
    end
    keepLabel = WM:CreateControl(NAME .. "Keep", win, CT_LABEL)
    keepLabel:SetHidden(true)
    Apply()
    EM:RegisterForUpdate(NAME, 100, Tick)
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

local pickProc, regProc = nil, nil
local pickProcNames = {} -- 表示名 → 効果名

local function ProcPickList()
    local list = {}
    for k in pairs(pickProcNames) do pickProcNames[k] = nil end
    for _, v in ipairs(SV.seen) do
        if not SV.procs[v.name] then
            local label = v.name .. (v.len > 0 and ("（" .. v.len .. "秒）") or "（常時）")
            pickProcNames[label] = v.name
            list[#list + 1] = label
        end
    end
    if #list == 0 then list[1] = "なし" end
    return list
end

local function ProcRegList()
    local list = {}
    for name in pairs(SV.procs) do list[#list + 1] = name end
    table.sort(list)
    if #list == 0 then list[1] = "なし" end
    return list
end

local function RefreshProcLists()
    local p, r = WM:GetControlByName("CombatBarFloatProcPick"), WM:GetControlByName("CombatBarFloatProcReg")
    if p then p:UpdateChoices(ProcPickList()) end
    if r then r:UpdateChoices(ProcRegList()) end
end

local function ProcControls()
    return {
        { type = "description", title = "[ プロックの登録 ]",
          text = "一度でも自分に付いたバフが、新しい順に候補に出ます(最大60件・保存されます)。付いたあと「一覧を更新」を押してください。" },
        { type = "button", name = "一覧を更新", func = RefreshProcLists },
        { type = "dropdown", name = "候補", choices = ProcPickList(), reference = "CombatBarFloatProcPick", scrollable = 15,
          getFunc = function() return pickProc end, setFunc = function(v) pickProc = v end },
        { type = "button", name = "追加", func = function()
              if pickProc and pickProc ~= "なし" then
                  SV.procs[pickProcNames[pickProc] or pickProc] = true
                  pickProc = nil
                  RefreshProcLists()
              end
          end },
        { type = "dropdown", name = "登録済み", choices = ProcRegList(), reference = "CombatBarFloatProcReg", scrollable = 15,
          getFunc = function() return regProc end, setFunc = function(v) regProc = v end },
        { type = "button", name = "選んだ効果を削除", func = function()
              if regProc then
                  SV.procs[regProc] = nil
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
    for k, v in pairs(DEF) do
        SV[k] = type(v) == "table" and { unpack(v) } or v
    end
    for i = 1, 10 do SV.slot[i] = true end
    Apply()
end

function CombatBar.GetReadyMenu()
    local sounds = CombatBar.GetWarnSoundNames()
    local c = {
        { type = "description", text = "バフが切れる前、スタックやウルトが溜まった時、ポーションが使える時、登録したプロックが付いた時に、文字が浮き上がって知らせます。" },
        { type = "description", text = "「アクションバーの表示切替」でバーを出すと、実際の位置に見本が出ます。" },
        Opt(SV, "checkbox", "バフ切れ前", "buff"),
        Opt(SV, "checkbox", "スタックが溜まった時", "stack"),
        Opt(SV, "checkbox", "ウルトが溜まった時", "ult"),
        Opt(SV, "checkbox", "ポーションが使える時", "potion"),
        Opt(SV, "checkbox", "戦闘中のみ", "combatOnly"),
        Opt(SV, "checkbox", "使うまで小さく残す(スタック・ウルト)", "keep"),
        Slider(SV, "切れる何秒前に出すか", "lead", 1, 5),
        { type = "divider" },
        Slider(SV, "横位置(画面中央基準)", "x", -900, 900, 5),
        Slider(SV, "縦位置(画面中央基準)", "y", -500, 500, 5),
        Slider(SV, "文字の大きさ", "size", 16, 72),
        Opt(SV, "dropdown", "浮く方向", "dir", { choices = { "上", "下", "左", "右" } }),
        Slider(SV, "動く距離", "distance", 0, 300, 10),
        Opt(SV, "slider", "表示秒数", "duration", { min = 0.5, max = 3, step = 0.1, decimals = 1 }),
        Color("バフ切れの色", "buffColor"),
        Color("スタックの色", "stackColor"),
        Color("ウルトの色", "ultColor"),
        Color("ポーションの色", "potionColor"),
        Color("プロックの色", "procColor"),
        { type = "divider" },
        { type = "description", text = "バフ切れ通知を出す枠" },
    }
    for i = 1, 10 do
        c[#c + 1] = Opt(SV.slot, "checkbox", SlotName(i), i)
    end
    local rest = {
        { type = "divider" },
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
    }
    for _, v in ipairs(rest) do c[#c + 1] = v end
    for _, v in ipairs(StackControls()) do c[#c + 1] = v end
    c[#c + 1] = { type = "divider" }
    for _, v in ipairs(ProcControls()) do c[#c + 1] = v end
    c[#c + 1] = { type = "divider" }
    c[#c + 1] = { type = "button", name = "通知の位置・色などを初期値に戻す", func = ResetFloat }
    return { type = "submenu", name = "浮き出る通知", controls = c }
end

local build = CombatBar.BuildMenu
CombatBar.BuildMenu = function(sv, ...)
    Init(sv)
    return build(sv, ...)
end
