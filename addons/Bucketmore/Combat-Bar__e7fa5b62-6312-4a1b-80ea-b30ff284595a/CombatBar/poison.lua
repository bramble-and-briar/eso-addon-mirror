-- 錬金毒: クールダウン表示と命中通知
-- 装備中の毒が戦闘中に1個減ったら「発動」と判定する
local CombatBar = CombatBar
local EM, WM = EVENT_MANAGER, WINDOW_MANAGER
local NAME = "CombatBarPoison"
local SV

local DEF = {
    cd = true, seconds = 10, size = 32, x = 0, y = 210,
    hit = true, hitSize = 36, hitX = 0, hitY = 110,
    hitSound = true, hitSoundName = nil, cdSound = true, cdSoundName = nil,
}
local state = {}
local cdEnd, hitEnd, running = 0, 0, false
local cdWin, cdLabel, hitWin, hitLabel

local function Slots() return { EQUIP_SLOT_POISON, EQUIP_SLOT_BACKUP_POISON } end

local function Read(slot)
    return { count = GetSlotStackSize(BAG_WORN, slot) or 0, link = GetItemLink(BAG_WORN, slot) or "" }
end

local function Snapshot()
    for _, slot in ipairs(Slots()) do state[slot] = Read(slot) end
end

local function IsPvP()
    if IsPlayerInAvAWorld() or IsActiveWorldBattleground() then return true end
    return GetDuelInfo ~= nil and GetDuelInfo() == DUEL_STATE_DUELING
end

local function Preview()
    local hud = SCENE_MANAGER:IsShowing("hud") or SCENE_MANAGER:IsShowing("hudui")
    return hud, (not hud and not ZO_ActionBar1:IsHidden())
end

local function Draw()
    local now = GetGameTimeSeconds()
    if cdEnd > 0 and now >= cdEnd then
        cdEnd = 0
        if SV.cdSound and not IsUnitDead("player") then
            CombatBar.PlayResourceWarning(SV.cdSoundName, "poisonCd")
        end
    end
    local hud, preview = Preview()
    local left = cdEnd - now
    cdLabel:SetText(preview and "毒 10" or (left > 0 and ("毒 " .. zo_ceil(left)) or ""))
    cdWin:SetHidden(not (SV.cd and (preview or (hud and left > 0))))
    hitWin:SetHidden(not (SV.hit and (preview or (hud and now < hitEnd))))
end

local function Tick()
    Draw()
    local _, preview = Preview()
    if running and not preview and cdEnd == 0 and GetGameTimeSeconds() >= hitEnd then
        running = false
        EM:UnregisterForUpdate(NAME .. "Run")
    end
end

local function Run()
    if not running then
        running = true
        EM:RegisterForUpdate(NAME .. "Run", 200, Tick)
    end
    Draw()
end

local function OnSlot(_, bagId, slot)
    if bagId ~= BAG_WORN or (slot ~= EQUIP_SLOT_POISON and slot ~= EQUIP_SLOT_BACKUP_POISON) then return end
    local old, new = state[slot], Read(slot)
    state[slot] = new
    if not old or old.count - new.count ~= 1 then return end
    if new.count > 0 and old.link ~= new.link then return end
    if not IsUnitInCombat("player") then return end
    local now = GetGameTimeSeconds()
    cdEnd = now + SV.seconds
    if SV.hit and IsPvP() then
        hitEnd = now + 3
        if SV.hitSound then CombatBar.PlayResourceWarning(SV.hitSoundName, "poisonHit") end
    end
    Run()
end

local function Apply()
    cdLabel:SetFont(string.format("$(BOLD_FONT)|%d|thick-outline", SV.size))
    cdWin:ClearAnchors()
    cdWin:SetAnchor(CENTER, GuiRoot, CENTER, SV.x, SV.y)
    hitLabel:SetFont(string.format("$(BOLD_FONT)|%d|thick-outline", SV.hitSize))
    hitWin:ClearAnchors()
    hitWin:SetAnchor(CENTER, GuiRoot, CENTER, SV.hitX, SV.hitY)
end

local function Window(suffix, r, g, b)
    local win = WM:CreateTopLevelWindow(NAME .. suffix)
    win:SetDimensions(400, 70)
    win:SetDrawTier(DT_HIGH)
    win:SetHidden(true)
    local label = WM:CreateControl(NAME .. suffix .. "Label", win, CT_LABEL)
    label:SetAnchor(CENTER, win, CENTER, 0, 0)
    label:SetColor(r, g, b)
    return win, label
end

local function Init(sv)
    sv.poison = sv.poison or {}
    SV = sv.poison
    local sounds = CombatBar.GetWarnSoundNames()
    for k, v in pairs(DEF) do if SV[k] == nil then SV[k] = v end end
    SV.hitSoundName = SV.hitSoundName or sounds[1]
    SV.cdSoundName = SV.cdSoundName or sounds[1]
    cdWin, cdLabel = Window("Cd", 0.6, 1, 0.3)
    hitWin, hitLabel = Window("Hit", 0.8, 0.4, 1)
    hitLabel:SetText("毒 命中")
    Apply()
    Snapshot()
    EM:RegisterForEvent(NAME, EVENT_INVENTORY_SINGLE_SLOT_UPDATE, OnSlot)
    EM:AddFilterForEvent(NAME, EVENT_INVENTORY_SINGLE_SLOT_UPDATE, REGISTER_FILTER_BAG_ID, BAG_WORN)
    EM:RegisterForEvent(NAME, EVENT_PLAYER_ACTIVATED, Snapshot)
    -- 設定画面で「アクションバーの表示切替」中は実位置に見本を出す
    EM:RegisterForUpdate(NAME, 250, function()
        local _, preview = Preview()
        if preview then Run() end
    end)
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
    return Opt("slider", name, key, { min = min, max = max, step = step })
end

local function Test(key, soundKey)
    return { type = "button", name = "テスト再生", func = function() CombatBar.PlayResourceWarning(SV[key], soundKey) end }
end

function CombatBar.GetPoisonMenu()
    local sounds = CombatBar.GetWarnSoundNames()
    return {
        type = "submenu", name = "錬金毒",
        controls = {
            { type = "description", text = "位置の確認は「アクションバーの表示切替」でバーを出してください。命中通知はPvPのみです。" },
            Opt("checkbox", "クールダウン表示", "cd"),
            Slider("クールダウン秒数", "seconds", 5, 12, 1),
            Slider("文字の大きさ", "size", 16, 72, 1),
            Slider("横位置(画面中央基準)", "x", -900, 900, 5),
            Slider("縦位置(画面中央基準)", "y", -500, 500, 5),
            Opt("checkbox", "クールダウン終了音", "cdSound"),
            Opt("dropdown", "終了音", "cdSoundName", { choices = sounds }),
            CombatBar.RhythmOption("poisonCd"),
            Test("cdSoundName", "poisonCd"),
            { type = "divider" },
            Opt("checkbox", "命中通知(3秒)", "hit"),
            Slider("文字の大きさ", "hitSize", 16, 72, 1),
            Slider("横位置(画面中央基準)", "hitX", -900, 900, 5),
            Slider("縦位置(画面中央基準)", "hitY", -500, 500, 5),
            Opt("checkbox", "命中音", "hitSound"),
            Opt("dropdown", "命中の音", "hitSoundName", { choices = sounds }),
            CombatBar.RhythmOption("poisonHit"),
            Test("hitSoundName", "poisonHit"),
        },
    }
end

local build = CombatBar.BuildMenu
CombatBar.BuildMenu = function(sv, ...)
    Init(sv)
    return build(sv, ...)
end
