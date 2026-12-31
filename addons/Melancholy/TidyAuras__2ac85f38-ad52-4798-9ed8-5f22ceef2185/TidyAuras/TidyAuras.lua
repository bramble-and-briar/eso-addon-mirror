-- Tidy Auras: the game's buff bar, split into three rows for you and your target.
--   Debuffs  : every negative effect, including Major/Minor ones
--   Common   : Major and Minor buffs
--   Uncommon : every other buff

local NAME = "TidyAuras"

---------------------------------------------------------------------------
-- Tweak these, then upload a new version
---------------------------------------------------------------------------
local ICON_GAP          = 5     -- space between icons
local ROW_HEIGHT        = 76    -- 46px icon + timer text underneath
local SHOW_TARGET_BUFFS = true  -- the base game only shows target debuffs

-- A buff is "Common" when its name starts with one of these (English client).
local COMMON_PREFIXES = { "Major ", "Minor " }

-- Vertical offset of each row from where the game's own bar sits.
-- Both read top to bottom: Debuffs, Common, Uncommon.
local LAYOUT =
{
    player      = { debuff = -2 * ROW_HEIGHT, common = -ROW_HEIGHT, uncommon = 0 },
    reticleover = { debuff = 0, common = ROW_HEIGHT, uncommon = 2 * ROW_HEIGHT },
}
---------------------------------------------------------------------------

local ROWS = { "debuff", "common", "uncommon" }
local panels = {}
local saved                 -- saved.hidden[iconPath] = effect name
local seen, seenByIcon = {}, {}  -- icons met since the UI loaded, numbered for /auras

local function Remember(name, icon)
    local entry = seenByIcon[icon]
    if not entry then
        entry = { icon = icon }
        table.insert(seen, entry)
        seenByIcon[icon] = entry
    end
    entry.name = name
end

local function IsCommon(name)
    for _, prefix in ipairs(COMMON_PREFIXES) do
        if name:sub(1, #prefix) == prefix then return true end
    end
    return false
end

-- Follows the choices made in the game's own Buffs & Debuffs settings.
local function IsWanted(panel, effectType, started, ending, castByPlayer)
    local stock, unitTag = panel.stock, panel.unitTag

    if effectType == BUFF_EFFECT_TYPE_DEBUFF then
        if not stock:GetVisibilitySetting(BUFFS_SETTING_DEBUFFS_ENABLED) then return false end
        if unitTag == "reticleover" and not castByPlayer
            and not stock:GetVisibilitySetting(BUFFS_SETTING_DEBUFFS_ENABLED_FOR_TARGET_FROM_OTHERS) then
            return false
        end
    elseif unitTag == "reticleover" then
        -- The game has no working "target buffs" switch, so we use our own.
        if not SHOW_TARGET_BUFFS then return false end
    elseif not stock:GetVisibilitySetting(BUFFS_SETTING_BUFFS_ENABLED) then
        return false
    end

    local duration = ending - started
    if duration == 0 then
        return stock:GetVisibilitySetting(BUFFS_SETTING_PERMANENT_EFFECTS)
    elseif duration >= ZO_BUFF_DEBUFF_LONG_EFFECT_DURATION_SECONDS then
        return stock:GetVisibilitySetting(BUFFS_SETTING_LONG_EFFECTS)
    end
    return true
end

local function AddEffect(panel, lists, name, icon, stacks, effectType, started, ending, castByPlayer)
    name = zo_strformat("<<1>>", name)
    Remember(name, icon)
    if saved.hidden[icon] then return end
    if not IsWanted(panel, effectType, started, ending, castByPlayer) then return end

    local row
    if effectType == BUFF_EFFECT_TYPE_DEBUFF then
        row = "debuff"
    elseif IsCommon(name) then
        row = "common"
    else
        row = "uncommon"
    end

    table.insert(lists[row],
    {
        buffName = name, iconFilename = icon, stackCount = stacks, effectType = effectType,
        timeEnding = ending, duration = ending - started,
    })
end

-- Soonest to expire on the left, permanent effects on the right.
local function SortByExpiry(a, b)
    local aPermanent, bPermanent = a.duration == 0, b.duration == 0
    if aPermanent ~= bPermanent then return bPermanent end
    if not aPermanent and a.timeEnding ~= b.timeEnding then return a.timeEnding < b.timeEnding end
    return a.buffName < b.buffName
end

local function Collect(panel)
    local lists = { debuff = {}, common = {}, uncommon = {} }
    local unitTag = panel.unitTag

    if unitTag == "player" then
        -- Battle Spirit, ESO Plus and similar are reported separately by the game.
        for effectId in ZO_GetNextActiveArtificialEffectIdIter do
            local name, icon, effectType, _, started, ending = GetArtificialEffectInfo(effectId)
            AddEffect(panel, lists, name, icon, 0, effectType, started, ending, false)
        end
    end

    for i = 1, GetNumBuffs(unitTag) do
        local name, started, ending, _, stacks, icon, _, effectType, _, _, _, _, castByPlayer = GetUnitBuffInfo(unitTag, i)
        AddEffect(panel, lists, name, icon, stacks, effectType, started, ending, castByPlayer)
    end

    for _, row in ipairs(ROWS) do table.sort(lists[row], SortByExpiry) end
    return lists
end

local function GetIcon(panel, index)
    local control = panel.icons[index]
    if not control then
        control = CreateControlFromVirtual(panel.control:GetName() .. "Icon", panel.control, "ZO_BuffDebuffIcon", index)
        ApplyTemplateToControl(control, ZO_GetPlatformTemplate("ZO_BuffDebuffIcon"))
        control:SetMouseEnabled(false)
        panel.icons[index] = control
    end
    return control
end

local function Rebuild(panel)
    local lists = Collect(panel)
    local layout = LAYOUT[panel.unitTag]
    local used = 0

    for _, row in ipairs(ROWS) do
        local list = lists[row]
        for i, data in ipairs(list) do
            used = used + 1
            local control = GetIcon(panel, used)
            control.data = data
            control.blinkAnimation:Stop()
            panel.style:SetupIcon(control)  -- icon, stack count, red/normal frame

            local step = control:GetWidth() + ICON_GAP
            control:ClearAnchors()
            control:SetAnchor(CENTER, panel.control, CENTER, (i - (#list + 1) / 2) * step, layout[row])
            control:SetHidden(false)
        end
    end

    for i = used + 1, #panel.icons do
        panel.icons[i].data = nil
        panel.icons[i].blinkAnimation:Stop()
        panel.icons[i]:SetHidden(true)
    end

    panel.used = used
    panel.dirty = false
end

local function UpdateTimers(panel, now)
    for i = 1, panel.used do
        local control = panel.icons[i]
        local data = control.data
        local timed = data.duration > 0
        control.duration:SetHidden(not timed)
        if timed then
            local remaining = math.max(data.timeEnding - now, 0)
            if remaining <= ZO_EFFECT_EXPIRATION_IMMINENCE_THRESHOLD_S and not control.blinkAnimation:IsPlaying() then
                control.blinkAnimation:PlayFromStart()
            end
            control.duration:SetText(ZO_FormatTimeShowUnitOverThresholdShowDecimalUnderThreshold(
                remaining, ZO_ONE_MINUTE_IN_SECONDS, 0, TIME_FORMAT_STYLE_SHOW_LARGEST_UNIT))
        end
    end
end

local function OnUpdate()
    local now = GetFrameTimeSeconds()
    for _, panel in ipairs(panels) do
        -- Covers the "Don't show" option and the utility wheel being open.
        local show = panel.stock:ShouldContextuallyShow()
        panel.control:SetHidden(not show)
        if show then
            if panel.dirty then Rebuild(panel) end
            UpdateTimers(panel, now)
        else
            panel.dirty = true
        end
    end
end

local function MarkAllDirty()
    for _, panel in ipairs(panels) do panel.dirty = true end
end

local function CreatePanel(unitTag, suffix)
    local stock = BUFF_DEBUFF.containerObjectsByUnitTag[unitTag]
    local stockControl = stock:GetControl()

    -- A child of the game's bar, so it hides in menus, fades in combat-only mode,
    -- and moves with the bar if you reposition it in the HUD editor.
    local control = WINDOW_MANAGER:CreateControl(NAME .. suffix, stockControl, CT_CONTROL)
    control:SetExcludeFromResizeToFitExtents(true)
    control:SetDimensions(1, 1)
    control:SetAnchor(CENTER, stockControl, CENTER)

    -- Make the game's single row invisible. Nothing of the game's is replaced or hooked.
    stockControl:GetNamedChild("Container1"):SetAlpha(0)
    stockControl:GetNamedChild("Container2"):SetAlpha(0)

    table.insert(panels,
    {
        unitTag = unitTag, stock = stock, style = stock.styleObject,
        control = control, icons = {}, used = 0, dirty = true,
    })

    EVENT_MANAGER:RegisterForEvent(NAME .. suffix, EVENT_EFFECT_CHANGED, MarkAllDirty)
    EVENT_MANAGER:AddFilterForEvent(NAME .. suffix, EVENT_EFFECT_CHANGED, REGISTER_FILTER_UNIT_TAG, unitTag)
end

local function Describe(number, name, icon)
    d(string.format("%d. |t32:32:%s|t %s%s", number, icon, name, saved.hidden[icon] and " (hidden)" or ""))
end

local function HiddenList()
    local list = {}
    for icon, name in pairs(saved.hidden) do table.insert(list, { icon = icon, name = name }) end
    table.sort(list, function(a, b) return a.icon < b.icon end)
    return list
end

-- /auras            list icons seen recently
-- /auras hide 3     hide every effect using icon number 3
-- /auras hidden     list what you've hidden
-- /auras show 1     unhide number 1 from the hidden list
local function OnCommand(text)
    local command, number = string.match(string.lower(text or ""), "^%s*(%a*)%s*(%d*)")
    number = tonumber(number)

    if command == "" then
        if #seen == 0 then d("Tidy Auras: no effects seen yet.") end
        for i = math.max(1, #seen - 19), #seen do Describe(i, seen[i].name, seen[i].icon) end
    elseif command == "hide" and seen[number] then
        saved.hidden[seen[number].icon] = seen[number].name
        d("Tidy Auras: hidden " .. seen[number].name)
    elseif command == "hidden" then
        local list = HiddenList()
        if #list == 0 then d("Tidy Auras: nothing is hidden.") end
        for i, entry in ipairs(list) do Describe(i, entry.name, entry.icon) end
    elseif command == "show" and HiddenList()[number] then
        local entry = HiddenList()[number]
        saved.hidden[entry.icon] = nil
        d("Tidy Auras: showing " .. entry.name)
    else
        d("Tidy Auras: /auras, /auras hide <number>, /auras hidden, /auras show <number>")
    end
    MarkAllDirty()
end

local function Start()
    EVENT_MANAGER:UnregisterForEvent(NAME .. "Start", EVENT_PLAYER_ACTIVATED)

    saved = ZO_SavedVars:NewAccountWide("TidyAurasSaved", 1, nil, { hidden = {} })
    SLASH_COMMANDS["/auras"] = OnCommand

    CreatePanel("player", "Self")
    CreatePanel("reticleover", "Target")

    for _, event in ipairs({ EVENT_PLAYER_ACTIVATED, EVENT_EFFECTS_FULL_UPDATE, EVENT_RETICLE_TARGET_CHANGED,
        EVENT_ARTIFICIAL_EFFECT_ADDED, EVENT_ARTIFICIAL_EFFECT_REMOVED, EVENT_INTERFACE_SETTING_CHANGED }) do
        EVENT_MANAGER:RegisterForEvent(NAME, event, MarkAllDirty)
    end
    EVENT_MANAGER:RegisterForUpdate(NAME, 100, OnUpdate)
end

EVENT_MANAGER:RegisterForEvent(NAME .. "Start", EVENT_PLAYER_ACTIVATED, Start)
