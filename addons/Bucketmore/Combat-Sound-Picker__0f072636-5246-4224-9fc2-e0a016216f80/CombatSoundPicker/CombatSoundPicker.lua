-- CombatSoundPicker v1.0.0 by Bucketmore
local ADDON = "CombatSoundPicker"
local ALL, FAV, EXC, OTHER = "すべて", "お気に入り", "除外済み", "その他"
local LEVELS = { "注意", "危険", "緊急" }

local sv, win, label, names, list, cats, prefixCount
local index, filter = 1, ALL
local preview, auto = false, false
local count, gap = 1, 150
local token, abA, abB = 0, nil, nil

local defaults = { x = 0, y = -200, scale = 100, fav = {}, exc = {}, levels = {} }

local function prefix(key) return key:match("^([^_]+)") or key end

-- 音名の一覧(文字列だけを持つ)。同じ音の別名は1件にまとめる
local function buildNames()
    local keys, seen = {}, {}
    for k, v in pairs(SOUNDS) do
        if type(k) == "string" and type(v) == "string" and v ~= "" and k ~= "NONE" then
            keys[#keys + 1] = k
        end
    end
    table.sort(keys)
    names, prefixCount = {}, {}
    for _, k in ipairs(keys) do
        local v = SOUNDS[k]
        if not seen[v] then
            seen[v] = true
            names[#names + 1] = k
            local p = prefix(k)
            prefixCount[p] = (prefixCount[p] or 0) + 1
        end
    end
    cats = { ALL, FAV, EXC }
    local big = {}
    for p, n in pairs(prefixCount) do if n >= 8 then big[#big + 1] = p end end
    table.sort(big)
    for _, p in ipairs(big) do cats[#cats + 1] = p end
    cats[#cats + 1] = OTHER
end

local function matches(k)
    if filter == EXC then return sv.exc[k] == true end
    if sv.exc[k] then return false end
    if filter == ALL then return true end
    if filter == FAV then return sv.fav[k] == true end
    if filter == OTHER then return prefixCount[prefix(k)] < 8 end
    return prefix(k) == filter
end

local function rebuild()
    list = {}
    for _, k in ipairs(names) do if matches(k) then list[#list + 1] = k end end
    if index > #list then index = #list end
    if index < 1 then index = 1 end
end

local function current() return list[index] end

local function describe()
    local k = current()
    if not k then return "該当する音がありません" end
    local mark = (sv.fav[k] and " ★" or "") .. (sv.exc[k] and " [除外]" or "")
    return string.format("%d / %d  %s%s", index, #list, k, mark)
end

local function updateHud()
    label:SetText(describe())
    win:SetHidden(not preview)
end

local function applyLayout()
    win:ClearAnchors()
    win:SetAnchor(CENTER, GuiRoot, CENTER, sv.x, sv.y)
    win:SetScale(sv.scale / 100)
end

local function stopSequence()
    token = token + 1
end

-- steps = { {音名, 鳴らすまでの待ち時間ms}, ... }
local function playSteps(steps)
    stopSequence()
    local my, i = token, 0
    local function nextStep()
        if my ~= token then return end
        i = i + 1
        local s = steps[i]
        if not s then return end
        local function fire()
            if my ~= token then return end
            if SOUNDS[s[1]] then PlaySound(SOUNDS[s[1]]) end
            nextStep()
        end
        if s[2] > 0 then zo_callLater(fire, s[2]) else fire() end
    end
    nextStep()
end

local function playPattern(k, n, g)
    if not k then return end
    local steps = {}
    for i = 1, n do steps[i] = { k, i == 1 and 0 or g } end
    playSteps(steps)
end

local function stopAuto()
    if auto then EVENT_MANAGER:UnregisterForUpdate(ADDON .. "Auto") end
    auto = false
end

local function playCurrent()
    updateHud()
    playPattern(current(), count, gap)
end

local function move(d)
    stopAuto()
    if #list > 0 then index = (index - 1 + d) % #list + 1 end
    playCurrent()
end

local function toggleAuto()
    if auto then stopAuto() return end
    if #list == 0 then return end
    auto, preview = true, true
    playCurrent()
    EVENT_MANAGER:RegisterForUpdate(ADDON .. "Auto", 1500, function()
        if index >= #list then stopAuto() return end
        index = index + 1
        playCurrent()
    end)
end

local function mark(set)
    local k = current()
    if not k then return end
    stopAuto()
    set[k] = not set[k] or nil
    rebuild()
    updateHud()
end

local function createHud()
    win = WINDOW_MANAGER:CreateTopLevelWindow(ADDON .. "Win")
    win:SetDimensions(700, 50)
    win:SetDrawTier(DT_HIGH)
    win:SetMouseEnabled(false)
    local bg = WINDOW_MANAGER:CreateControl(nil, win, CT_BACKDROP)
    bg:SetAnchorFill(win)
    bg:SetCenterColor(0, 0, 0, 0.7)
    bg:SetEdgeColor(0, 0, 0, 0)
    label = WINDOW_MANAGER:CreateControl(nil, win, CT_LABEL)
    label:SetAnchorFill(win)
    label:SetFont("ZoFontGamepad27")
    label:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    label:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    applyLayout()
    updateHud()
end

local function createMenu()
    local LAM = LibAddonMenu2
    local o = {}
    local function add(t) o[#o + 1] = t end
    local function button(name, func) add({ type = "button", name = name, func = func, width = "full" }) end
    local function header(name) add({ type = "header", name = name }) end
    local function slider(name, min, max, step, get, set)
        add({ type = "slider", name = name, min = min, max = max, step = step, getFunc = get, setFunc = set })
    end

    header("表示")
    button("表示切替", function() preview = not preview updateHud() end)
    slider("左右の位置", -900, 900, 10, function() return sv.x end,
        function(v) sv.x = v preview = true applyLayout() updateHud() end)
    slider("上下の位置", -500, 500, 10, function() return sv.y end,
        function(v) sv.y = v preview = true applyLayout() updateHud() end)
    slider("サイズ(%)", 50, 200, 5, function() return sv.scale end,
        function(v) sv.scale = v preview = true applyLayout() updateHud() end)

    header("試聴")
    add({ type = "description", text = describe })
    add({ type = "dropdown", name = "分類", choices = cats,
        getFunc = function() return filter end,
        setFunc = function(v) stopAuto() filter = v index = 1 preview = true rebuild() updateHud() end })
    button("次へ", function() preview = true move(1) end)
    button("前へ", function() preview = true move(-1) end)
    button("10件 進む", function() preview = true move(10) end)
    button("10件 戻る", function() preview = true move(-10) end)
    button("もう一度鳴らす", function() preview = true playCurrent() end)
    button("自動再生 開始/停止", toggleAuto)
    slider("回数", 1, 5, 1, function() return count end, function(v) count = v end)
    slider("間隔(ミリ秒、0で重ねる)", 0, 1000, 50, function() return gap end, function(v) gap = v end)
    button("お気に入り 登録/解除", function() mark(sv.fav) end)
    button("除外 登録/解除", function() mark(sv.exc) end)

    header("警告音の保存")
    for i, name in ipairs(LEVELS) do
        add({ type = "description", text = function()
            local p = sv.levels[i]
            if not p then return name .. ": 未登録" end
            return string.format("%s: %s (%d回 / %dms)", name, p.key, p.count, p.gap)
        end })
        button(name .. "に保存", function()
            local k = current()
            if k then sv.levels[i] = { key = k, count = count, gap = gap } end
        end)
        button(name .. "を再生", function()
            local p = sv.levels[i]
            if p then stopAuto() playPattern(p.key, p.count, p.gap) end
        end)
    end

    header("A/B聞き比べ")
    add({ type = "description", text = function()
        return "A: " .. (abA or "未選択") .. "\nB: " .. (abB or "未選択")
    end })
    button("今の音をAにする", function() abA = current() end)
    button("今の音をBにする", function() abB = current() end)
    button("A→B→A→B で再生", function()
        if not (abA and abB) then return end
        stopAuto()
        playSteps({ { abA, 0 }, { abB, 800 }, { abA, 800 }, { abB, 800 } })
    end)

    local panel = LAM:RegisterAddonPanel(ADDON .. "Panel", {
        type = "panel", name = ADDON, author = "Bucketmore", version = "1.0.0",
        registerForRefresh = true,
    })
    LAM:RegisterOptionControls(ADDON .. "Panel", o)
    return panel
end

EVENT_MANAGER:RegisterForEvent(ADDON, EVENT_ADD_ON_LOADED, function(_, name)
    if name ~= ADDON then return end
    EVENT_MANAGER:UnregisterForEvent(ADDON, EVENT_ADD_ON_LOADED)
    sv = ZO_SavedVars:NewAccountWide("CombatSoundPicker_SV", 1, nil, defaults)
    buildNames()
    rebuild()
    createHud()
    createMenu()
    -- 設定画面を閉じて通常画面に戻ったら、表示と再生を止める
    SCENE_MANAGER:RegisterCallback("SceneStateChanged", function(scene, _, new)
        local n = scene:GetName()
        if (n == "hud" or n == "hudui") and new == SCENE_SHOWN then
            preview = false
            stopAuto()
            stopSequence()
            win:SetHidden(true)
        end
    end)
end)
