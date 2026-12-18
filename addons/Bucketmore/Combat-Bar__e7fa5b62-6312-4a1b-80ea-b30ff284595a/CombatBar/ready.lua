-- スタックのREADY表示(スキル / 流血の盗賊)
local CombatBar = CombatBar
local EM, WM = EVENT_MANAGER, WINDOW_MANAGER
local SV

local DEF = {
    skill = true, size = 22, x = 0, y = -35, color = { 0.3, 1, 0.3 },
    grim = 5, merciless = 5, relentless = 4, bound = 4,
    skillSound = false, skillSoundName = nil,
    set = true, setCount = true, setSize = 40, setX = 0, setY = 150, setColor = { 1, 0.8, 0 },
    setSound = false, setSoundName = nil,
}
local KINDS = {
    grim = { 61902, 61907, 122585 }, merciless = { 61919, 61930, 122586 },
    relentless = { 61927, 61932, 122587 }, bound = { 24165, 203447 },
}
local kindOf, buffKind = {}, { [122585] = "grim", [122586] = "merciless", [122587] = "relentless", [203447] = "bound" }
for k, ids in pairs(KINDS) do for _, id in ipairs(ids) do kindOf[id] = k end end

local labels, ready, stacks = {}, {}, {}
local setWin, setLabel, sample, setReady, serial = nil, nil, nil, false, 0

local function Font(size) return string.format("$(BOLD_FONT)|%d|thick-outline", size) end

local function NewLabel(parent)
    serial = serial + 1
    local l = WM:CreateControl("CombatBarReady" .. serial, parent, CT_LABEL)
    l:SetDrawTier(DT_HIGH)
    l:SetHidden(true)
    return l
end

local function Style(l, anchor)
    l:SetFont(Font(SV.size))
    l:SetColor(unpack(SV.color))
    l:SetText("READY")
    l:ClearAnchors()
    l:SetAnchor(CENTER, anchor, CENTER, SV.x, SV.y)
end

local function Apply()
    for ctl, e in pairs(labels) do Style(e.label, ctl:GetParent()) end
    if sample and ActionButton3 then Style(sample, ActionButton3) end
    setLabel:SetFont(Font(SV.setSize))
    setWin:ClearAnchors()
    setWin:SetAnchor(CENTER, GuiRoot, CENTER, SV.setX, SV.setY)
end

local function Tick()
    local now = GetGameTimeSeconds()
    local gStacks, gEnd = 0, 0
    for k in pairs(KINDS) do stacks[k] = 0 end
    for i = 1, GetNumBuffs("player") do
        local name, _, ending, _, count, _, _, _, _, _, id = GetUnitBuffInfo("player", i)
        local k = buffKind[id]
        if k then
            stacks[k] = count
        elseif name and (name:find("流血の盗賊", 1, true) or name:find("Gorethief", 1, true)) then
            gStacks, gEnd = count, ending
        end
    end

    local hud = SCENE_MANAGER:IsShowing("hud") or SCENE_MANAGER:IsShowing("hudui")
    local preview = not hud and not ZO_ActionBar1:IsHidden()

    for k in pairs(KINDS) do
        local r = SV.skill and stacks[k] >= SV[k]
        if r and not ready[k] and SV.skillSound then CombatBar.PlayResourceWarning(SV.skillSoundName, "skillSoundName") end
        ready[k] = r
    end
    for _, e in pairs(labels) do e.label:SetHidden(not (e.kind and ready[e.kind])) end
    if sample then sample:SetHidden(not (preview and SV.skill)) end

    local r = SV.set and gStacks >= 10
    if r and not setReady and SV.setSound then CombatBar.PlayResourceWarning(SV.setSoundName, "setSoundName") end
    setReady = r

    local text, left = "", gEnd - now
    if preview then
        text = "READY 30"
    elseif gStacks > 0 then
        text = r and "READY" or (SV.setCount and (gStacks .. "/10") or "")
        if text ~= "" and left > 0 then text = text .. " " .. zo_ceil(left) end
    end
    if not preview and left > 0 and left <= 5 then
        setLabel:SetColor(1, 0.2, 0.2)
    else
        setLabel:SetColor(unpack(SV.setColor))
    end
    setLabel:SetText(text)
    setWin:SetHidden(not (SV.set and (hud or preview) and text ~= ""))
end

local function Init(sv)
    sv.ready = sv.ready or {}
    SV = sv.ready
    local sounds = CombatBar.GetWarnSoundNames()
    for k, v in pairs(DEF) do if SV[k] == nil then SV[k] = v end end
    SV.skillSoundName = SV.skillSoundName or sounds[1]
    SV.setSoundName = SV.setSoundName or sounds[1]

    setWin = WM:CreateTopLevelWindow("CombatBarReadySet")
    setWin:SetDimensions(400, 70)
    setWin:SetDrawTier(DT_HIGH)
    setWin:SetHidden(true)
    setLabel = WM:CreateControl("CombatBarReadySetLabel", setWin, CT_LABEL)
    setLabel:SetAnchor(CENTER, setWin, CENTER, 0, 0)
    if ActionButton3 then sample = NewLabel(ActionButton3) end
    Apply()

    local original = CombatBar.UpdateStacksControl
    CombatBar.UpdateStacksControl = function(slot, ctl, ...)
        local result = original(slot, ctl, ...)
        local kind = slot and (kindOf[slot.abilityId] or kindOf[slot.effectId])
        local e = labels[ctl]
        if kind and not e then
            e = { label = NewLabel(ctl:GetParent()) }
            labels[ctl] = e
            Style(e.label, ctl:GetParent())
        end
        if e then e.kind = kind end
        return result
    end
    EM:RegisterForUpdate("CombatBarReady", 250, Tick)
end

local function Opt(kind, name, key, extra)
    local c = {
        type = kind, name = name, width = "full",
        getFunc = function() return SV[key] end,
        setFunc = function(v) SV[key] = v Apply() end,
    }
    for k, v in pairs(extra or {}) do c[k] = v end
    return c
end

local function Slider(name, key, min, max, step)
    return Opt("slider", name, key, { min = min, max = max, step = step or 1 })
end

local function Color(name, key)
    return {
        type = "colorpicker", name = name,
        getFunc = function() return unpack(SV[key]) end,
        setFunc = function(r, g, b) SV[key] = { r, g, b } Apply() end,
    }
end

local function Test(key)
    return { type = "button", name = "音を試聴", func = function() CombatBar.PlayResourceWarning(SV[key], key) end }
end

function CombatBar.GetReadyMenu()
    local sounds = CombatBar.GetWarnSoundNames()
    return {
        type = "submenu", name = "READY表示",
        controls = {
            { type = "description", text = "位置の確認は「アクションバーの表示切替」でバーを出してください。" },
            Opt("checkbox", "スキルのREADY", "skill"),
            Slider("暗殺者の集中の必要数", "grim", 1, 10),
            Slider("無慈悲な決意の必要数", "merciless", 1, 10),
            Slider("容赦なき集中の必要数", "relentless", 1, 10),
            Slider("バウンドアーマメントの必要数", "bound", 1, 8),
            Slider("文字の大きさ", "size", 10, 40),
            Slider("横位置(アイコン基準)", "x", -100, 100, 5),
            Slider("縦位置(アイコン基準)", "y", -100, 100, 5),
            Color("文字の色", "color"),
            Opt("checkbox", "READY時に音を鳴らす", "skillSound"),
            Opt("dropdown", "音", "skillSoundName", { choices = sounds }),
            CombatBar.RhythmOption("skillSoundName"),
            Test("skillSoundName"),
            { type = "divider" },
            Opt("checkbox", "流血の盗賊のREADY", "set"),
            Opt("checkbox", "9以下の数も表示(2/10)", "setCount"),
            Slider("文字の大きさ", "setSize", 16, 72),
            Slider("横位置(画面中央基準)", "setX", -900, 900, 5),
            Slider("縦位置(画面中央基準)", "setY", -500, 500, 5),
            Color("文字の色", "setColor"),
            Opt("checkbox", "READY時に音を鳴らす", "setSound"),
            Opt("dropdown", "音", "setSoundName", { choices = sounds }),
            CombatBar.RhythmOption("setSoundName"),
            Test("setSoundName"),
        },
    }
end

local build = CombatBar.BuildMenu
CombatBar.BuildMenu = function(sv, ...)
    Init(sv)
    return build(sv, ...)
end
