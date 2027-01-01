-- Blackmoon Herald. Copyright 2026 Soral. All rights reserved. Free for personal use, see LICENSE.txt.
-- Combat text. Left of the character: damage and healing received, resources gained.
-- Right: damage and healing done. Further right: experience. Each column is a short stack
-- that new lines push up, so nothing overlaps, and repeated hits of one skill are added
-- together. The labels are reused and nothing runs while there is nothing to show.
local HUD = BlackmoonHerald
local WM, EM = WINDOW_MANAGER, EVENT_MANAGER
local NAME = "BlackmoonHeraldText"
local LIFE, FADE, MERGE, MERGE_SMALL = 2.6, 0.7, 0.25, 1.2 -- seconds
local MAX_LINES = 11

-- Columns: x and y of the bottom line from the middle of the screen, reading direction.
local COLUMNS = {
    incoming = { x = -520, y = 130, right = true },
    outgoing = { x = 520, y = 130 },
    gains = { x = 1020, y = 60 },
}
local SIZES = { small = 31, normal = 40, big = 60 } -- times sv.textSize

local DAMAGE = {
    [DAMAGE_TYPE_FIRE] = "FF7A2E", [DAMAGE_TYPE_SHOCK] = "F7E25A", [DAMAGE_TYPE_COLD] = "7FD4FF",
    [DAMAGE_TYPE_MAGIC] = "6F9BFF", [DAMAGE_TYPE_POISON] = "A6D93B", [DAMAGE_TYPE_DISEASE] = "B98AE0",
    [DAMAGE_TYPE_BLEED] = "E0483A", [DAMAGE_TYPE_OBLIVION] = "C05CFF", [DAMAGE_TYPE_EARTH] = "C49A5A",
}
local PLAIN, HEAL, SHIELD, QUIET, XP_COLOUR = "F2EBDD", "4FE06A", "9CCBEE", "BDB5A5", "E7C46A"
local POWER = {
    [COMBAT_MECHANIC_FLAGS_MAGICKA] = { "5C8DFF", "Magicka" },
    [COMBAT_MECHANIC_FLAGS_STAMINA] = { "5CCB6B", "Stamina" },
    [COMBAT_MECHANIC_FLAGS_ULTIMATE] = { "E7C46A", "Ultimate" },
}

local KIND = {
    [ACTION_RESULT_DAMAGE] = "damage", [ACTION_RESULT_CRITICAL_DAMAGE] = "damageCrit",
    [ACTION_RESULT_DOT_TICK] = "dot", [ACTION_RESULT_DOT_TICK_CRITICAL] = "dotCrit",
    [ACTION_RESULT_BLOCKED_DAMAGE] = "blocked", [ACTION_RESULT_DAMAGE_SHIELDED] = "shielded",
    [ACTION_RESULT_FALL_DAMAGE] = "damage",
    [ACTION_RESULT_HEAL] = "heal", [ACTION_RESULT_CRITICAL_HEAL] = "healCrit",
    [ACTION_RESULT_HOT_TICK] = "hot", [ACTION_RESULT_HOT_TICK_CRITICAL] = "hotCrit",
    [ACTION_RESULT_DODGED] = "Dodged", [ACTION_RESULT_MISS] = "Missed", [ACTION_RESULT_PARRIED] = "Parried",
    [ACTION_RESULT_REFLECTED] = "Reflected", [ACTION_RESULT_IMMUNE] = "Immune", [ACTION_RESULT_INTERRUPT] = "Interrupted",
    [ACTION_RESULT_POWER_ENERGIZE] = "gain",
}
-- size, damage or heal, critical, added together over a longer time
local STYLE = {
    damage = { "normal", "damage" }, damageCrit = { "big", "damage", true }, blocked = { "normal", "damage" },
    dot = { "small", "damage", false, true }, dotCrit = { "small", "damage", true, true },
    shielded = { "small", "shield", false, true },
    heal = { "normal", "heal" }, healCrit = { "big", "heal", true },
    hot = { "small", "heal", false, true }, hotCrit = { "small", "heal", true, true },
}

local root, running = nil, false
local free, columns = {}, {}

-- HDR bleaches colours: orange turns yellow, red pink. Darker ones come out as they should.
local function Tint(hex)
    local k = zo_min(HUD.sv.tone * 1.05, 1)
    return (hex:gsub("%x%x", function(part) return string.format("%02X", zo_round(tonumber(part, 16) * k)) end))
end

local icons = {}

local function Line(column)
    local line = table.remove(free)
    if not line then
        local index = root:GetNumChildren() + 1
        line = WM:CreateControl(NAME .. "Line" .. index, root, CT_CONTROL)
        line:SetDimensions(900, 40)
        line:SetMouseEnabled(false)
        line.text = WM:CreateControl(NAME .. "LineText" .. index, line, CT_LABEL)
        line.text:SetVerticalAlignment(TEXT_ALIGN_CENTER)
        line.text:SetMouseEnabled(false)
        line.icon = WM:CreateControl(NAME .. "LineIcon" .. index, line, CT_TEXTURE)
        line.icon:SetMouseEnabled(false)
    end
    line.column = column
    return line
end

local function Release(line)
    line:SetHidden(true)
    line.key = nil
    free[#free + 1] = line
end

local function SetAppearance(line, right, size, iconFile)
    local pixels = zo_round(SIZES[size] * HUD.sv.textSize)
    line.height = pixels + 6
    line.text:SetFont(string.format("$(BOLD_FONT)|%d|thick-outline", pixels))
    line.text:SetDimensions(860, pixels + 6)
    line.text:SetHorizontalAlignment(right and TEXT_ALIGN_RIGHT or TEXT_ALIGN_LEFT)
    line.icon:SetHidden(iconFile == nil)
    if iconFile then line.icon:SetTexture(iconFile) end
    line.icon:SetDimensions(pixels, pixels)
    line.icon:ClearAnchors()
    line.text:ClearAnchors()
    if right then
        line.icon:SetAnchor(TOPRIGHT, line, TOPRIGHT, 0, 3)
        line.text:SetAnchor(TOPRIGHT, line, TOPRIGHT, iconFile and -pixels - 7 or 0, 0)
    else
        line.icon:SetAnchor(TOPLEFT, line, TOPLEFT, 0, 3)
        line.text:SetAnchor(TOPLEFT, line, TOPLEFT, iconFile and pixels + 7 or 0, 0)
    end
end

local lastFrame = 0
local function Move()
    local now = GetFrameTimeSeconds()
    local step = zo_min((now - lastFrame) * 14, 1)
    lastFrame = now
    local any = false
    for _, column in pairs(columns) do
        local height = 0
        for i = #column, 1, -1 do -- newest last, at the bottom
            local line = column[i]
            local age = now - line.touched
            if age >= LIFE or #column - i >= MAX_LINES then
                table.remove(column, i)
                Release(line)
            else
                any = true
                height = height + line.height
                line.y = line.y + (height - line.y) * step
                line:SetAlpha(zo_min((LIFE - age) / FADE, 1))
                line:ClearAnchors()
                line:SetAnchor(column.right and TOPRIGHT or TOPLEFT, root, CENTER, column.x, column.y - line.y)
            end
        end
    end
    if not any then
        running = false
        EM:UnregisterForUpdate(NAME .. "Move")
    end
end

local function Number(value)
    return ZO_CommaDelimitNumber and ZO_CommaDelimitNumber(value) or tostring(value)
end

local function WriteText(line)
    local text = line.format(line)
    if line.count > 1 and line.value then text = string.format("%s |cBDB5A5x%d|r", text, line.count) end
    text = text:gsub("|c(%x%x%x%x%x%x)", function(hex) return "|c" .. Tint(hex) end)
    line.text:SetText(text)
end

-- Hits with the same key within `wait` seconds are added together.
local function Show(name, key, value, size, icon, wait, format)
    local column, now = columns[name], GetFrameTimeSeconds()
    for i = #column, 1, -1 do
        local line = column[i]
        if line.key == key and now - line.started <= wait then
            if value then line.value = line.value + value end
            line.count, line.touched = line.count + 1, now
            WriteText(line)
            return
        end
    end
    local line = Line(column)
    line.key, line.value, line.count, line.started, line.touched, line.format, line.y = key, value, 1, now, now, format, 0
    SetAppearance(line, column.right, size, icon)
    WriteText(line)
    line:SetHidden(false)
    column[#column + 1] = line
    if not running then
        running, lastFrame = true, now
        EM:RegisterForUpdate(NAME .. "Move", 16, Move)
        Move()
    else
        line:ClearAnchors()
        line:SetAnchor(column.right and TOPRIGHT or TOPLEFT, root, CENTER, column.x, column.y)
    end
end
HUD.ShowCombatText = Show

local function Icon(abilityId)
    if not abilityId or abilityId == 0 then return nil end
    local icon = icons[abilityId]
    if icon == nil then
        icon = GetAbilityIcon(abilityId)
        if not icon or icon == "" or icon:find("icon_missing") then icon = false end
        icons[abilityId] = icon
    end
    return icon or nil
end

local MINE = { [COMBAT_UNIT_TYPE_PLAYER] = true, [COMBAT_UNIT_TYPE_PLAYER_PET] = true }

local function Formatter(colour, sign, critical, note)
    return function(line)
        return string.format("|c%s%s%s%s|r%s", colour, sign, Number(line.value), critical and "!" or "", note or "")
    end
end
local formats = {}
local function FormatFor(colour, sign, critical, note)
    local key = colour .. sign .. (critical and "!" or "") .. (note or "")
    formats[key] = formats[key] or Formatter(colour, sign, critical, note)
    return formats[key]
end

local function OnCombat(_, result, isError, _, _, _, _, sourceType, _, targetType, hitValue, powerType, damageType, _, _, _, abilityId)
    local kind = KIND[result]
    if not kind or isError then return end
    local fromMe, toMe = MINE[sourceType], targetType == COMBAT_UNIT_TYPE_PLAYER
    if not fromMe and not toMe then return end
    local style = STYLE[kind]

    if kind == "gain" then
        local power = POWER[powerType]
        if not (toMe and power and hitValue > 0) then return end
        Show("incoming", "gain" .. powerType, hitValue, "small", nil, MERGE_SMALL, FormatFor(power[1], "+", false, " |c" .. power[1] .. power[2] .. "|r"))
        return
    end
    if not style then -- dodged, immune and the like
        local column = toMe and "incoming" or "outgoing"
        Show(column, kind, nil, "small", Icon(abilityId), 1, function() return string.format("|c%s%s|r", QUIET, kind) end)
        return
    end

    local value, isHeal = hitValue or 0, style[2] == "heal"
    -- A heal on yourself is shown once, with what you received.
    local column = toMe and "incoming" or "outgoing"
    local colour, note
    if isHeal then
        colour = HEAL
    elseif style[2] == "shield" then
        colour, note = SHIELD, " |c" .. SHIELD .. "shielded|r"
    else
        colour = DAMAGE[damageType] or PLAIN
        if kind == "blocked" then note = " |c" .. QUIET .. "blocked|r" end
    end
    if value <= 0 then return end -- also healing that was all above full health
    local sign = isHeal and "+" or column == "incoming" and "-" or ""
    local key = kind .. (abilityId or 0)
    Show(column, key, value, style[1], Icon(abilityId), style[4] and MERGE_SMALL or MERGE, FormatFor(colour, sign, style[3], note))
end

local function OnExperience(_, _, _, previous, current)
    if not HUD.sv.xpText then return end
    local gained = (current or 0) - (previous or 0)
    if gained > 0 then Show("gains", "xp", gained, "normal", nil, MERGE_SMALL, FormatFor(XP_COLOUR, "+", false, " |c" .. XP_COLOUR .. "XP|r")) end
end

local function OnAlliancePoints(_, _, _, difference)
    if difference and difference > 0 then Show("gains", "ap", difference, "normal", nil, MERGE_SMALL, FormatFor("7FC98B", "+", false, " |c7FC98BAP|r")) end
end

local failures = 0
local function Guard(f)
    return function(...)
        if failures > 5 then return end
        local ok, message = pcall(f, ...)
        if not ok then
            failures = failures + 1
            HUD.sv.textError = tostring(message)
        end
    end
end

-- The game's list of new items at the edge of the screen has a line for each gain too.
function HUD.QuietGameExperience()
    if LOOT_HISTORY_KEYBOARD then ZO_PreHook(LOOT_HISTORY_KEYBOARD, "OnExperienceGainUpdate", function() return not HUD.sv.xpText end) end
end

-- The chat of gamepad mode stands at the right edge, 490 wide, up to 520 above the bottom. On a
-- narrow screen the numbers on that side keep away from it.
local CHAT_WIDTH, CHAT_TOP = 500, 520
local function Place()
    local layout, small = HUD.layout, not HUD.KeyboardChat()
    local room = GuiRoot:GetWidth() / 2 - CHAT_WIDTH
    for name, c in pairs(COLUMNS) do
        local x, y = (layout and layout.spec.text[name] or c.x) * (layout and layout.fit or 1), c.y
        if small and name == "outgoing" then x = zo_min(x, room - 205) end
        if small and name == "gains" and x + 170 > room then y = zo_min(y, GuiRoot:GetHeight() / 2 - CHAT_TOP - 30) end
        columns[name].x, columns[name].y = x, y
    end
end

function HUD.InitCombatText()
    if not HUD.sv.text then return end
    root = WM:CreateTopLevelWindow(NAME)
    root:SetAnchor(CENTER, GuiRoot, CENTER, 0, 0)
    root:SetDimensions(10, 10)
    root:SetMouseEnabled(false)
    root:SetHidden(true)
    root:SetDrawTier(DT_MEDIUM)
    local fragment = ZO_HUDFadeSceneFragment:New(root)
    for _, sceneName in ipairs({ "hud", "hudui" }) do
        local scene = SCENE_MANAGER:GetScene(sceneName)
        if scene then scene:AddFragment(fragment) end
    end
    for name, c in pairs(COLUMNS) do columns[name] = { right = c.right } end
    Place()
    HUD.OnSwitch("text", Place)
    Move = Guard(Move)

    -- One registration each for: from me, from my pet, to me. An event that fits two of
    -- them is taken by the first only.
    local combat = Guard(OnCombat)
    local function Listen(suffix, handler, filter, unitType)
        EM:RegisterForEvent(NAME .. suffix, EVENT_COMBAT_EVENT, handler)
        EM:AddFilterForEvent(NAME .. suffix, EVENT_COMBAT_EVENT, filter, unitType, REGISTER_FILTER_IS_ERROR, false)
    end
    Listen("Mine", combat, REGISTER_FILTER_SOURCE_COMBAT_UNIT_TYPE, COMBAT_UNIT_TYPE_PLAYER)
    Listen("Pet", combat, REGISTER_FILTER_SOURCE_COMBAT_UNIT_TYPE, COMBAT_UNIT_TYPE_PLAYER_PET)
    Listen("ToMe", function(event, result, isError, a, b, c, d, sourceType, ...)
        if not MINE[sourceType] then combat(event, result, isError, a, b, c, d, sourceType, ...) end
    end, REGISTER_FILTER_TARGET_COMBAT_UNIT_TYPE, COMBAT_UNIT_TYPE_PLAYER)
    EM:RegisterForEvent(NAME, EVENT_EXPERIENCE_GAIN, Guard(OnExperience))
    EM:RegisterForEvent(NAME, EVENT_ALLIANCE_POINT_UPDATE, Guard(OnAlliancePoints))
    EM:RegisterForEvent(NAME, EVENT_PLAYER_ACTIVATED, function()
        pcall(HUD.SetGameSetting, "sct", SETTING_TYPE_COMBAT, COMBAT_SETTING_SCROLLING_COMBAT_TEXT_ENABLED, "false")
    end)
end

function HUD.OnTextCommand(value)
    if value then
        HUD.sv.textSize = zo_clamp(tonumber(value), 0.5, 2)
        BlackmoonHerald.Print(string.format("Blackmoon Herald: size of the fight numbers is %.2f", HUD.sv.textSize))
        if columns.outgoing then -- an example
            local now = tostring(GetFrameTimeSeconds())
            Show("outgoing", "a" .. now, 2315, "normal", nil, 0, FormatFor(PLAIN, ""))
            Show("outgoing", "b" .. now, 11874, "big", nil, 0, FormatFor("FF7A2E", "", true))
        end
        return
    end
    HUD.sv.text = not HUD.sv.text
    BlackmoonHerald.Reload()
end
