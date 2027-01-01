-- Blackmoon Herald. Copyright 2026 Soral. All rights reserved. Free for personal use, see LICENSE.txt.
-- Unit frames: own character, target, companion, pets and group, in painted frames, each
-- with its effects in rows. Nothing here depends on another addon. Values the game does not
-- give to addons are left out, never estimated.
local HUD = BlackmoonHerald
local WM, EM = WINDOW_MANAGER, EVENT_MANAGER
local MEDIA = "BlackmoonHerald/media/"
local NAME = "BlackmoonHeraldFrames"
local REASON = "BlackmoonHerald"
local HEALTH, MAGICKA, STAMINA = COMBAT_MECHANIC_FLAGS_HEALTH, COMBAT_MECHANIC_FLAGS_MAGICKA, COMBAT_MECHANIC_FLAGS_STAMINA
local BOLD, NARROW, TITLE = "$(BOLD_FONT)|%d|soft-shadow-thick", "$(MEDIUM_FONT)|%d|soft-shadow-thick", "$(ANTIQUE_FONT)|%d|soft-shadow-thick"
-- Outlined: readable on bright bars and bright ground.
local OUTLINED, OUTLINED_TITLE = "$(BOLD_FONT)|%d|thick-outline", "$(ANTIQUE_FONT)|%d|thick-outline"
local GOLD, CREAM, GREY, RED = { 0.86, 0.74, 0.5 }, { 0.93, 0.89, 0.8 }, { 0.66, 0.63, 0.57 }, { 0.95, 0.3, 0.2 }

-- Artwork: file, width and height as painted, width and height of the image file.
local ART = {
    pl_dragons = { 1020, 160, 1024, 256 }, pl_plain = { 1020, 160, 1024, 256 },
    tg_boss = { 1017, 187, 1024, 256 }, tg_cast = { 470, 47, 512, 64 }, tg_skull = { 72, 76, 128, 128 },
    gr_top = { 724, 112, 1024, 128 }, gr_bottom = { 724, 96, 1024, 128 }, gr_side = { 24, 64, 32, 64 },
    gr_panel_top = { 644, 104, 1024, 128 }, gr_panel_low = { 644, 52, 1024, 64 },
    fr_bar = { 518, 52, 1024, 64 }, fr_shield = { 48, 53, 64, 64 },
    role_tank = { 82, 90, 128, 128 }, role_heal = { 84, 86, 128, 128 }, role_dps = { 84, 86, 128, 128 },
    gr_crown = { 40, 34, 64, 64 },
}

local counter = 0
local function NextName()
    counter = counter + 1
    return NAME .. counter
end

local function Colour(control, colour, alpha)
    control:SetColor(colour[1], colour[2], colour[3], alpha or 1)
end

local function Texture(parent, file, x, y, w, h, level)
    local t = WM:CreateControl(NextName(), parent, CT_TEXTURE)
    t:SetTexture(MEDIA .. file .. ".dds")
    HUD.Tone(t, file)
    t:SetMouseEnabled(false)
    t:SetDimensions(w, h)
    t:SetAnchor(TOPLEFT, parent, TOPLEFT, x, y)
    t:SetDrawLayer(DL_BACKGROUND)
    t:SetDrawLevel(level or 0)
    return t
end

local function Art(parent, key, x, y, scale, level)
    local a = ART[key]
    local t = Texture(parent, key, x, y, a[1] * scale, a[2] * scale, level)
    t:SetTextureCoords(0, a[1] / a[3], 0, a[2] / a[4])
    return t
end

local function Label(parent, font, size, x, y, w, align, colour)
    local l = WM:CreateControl(NextName(), parent, CT_LABEL)
    l:SetFont(string.format(font, size))
    l:SetDimensions(w, size + 8)
    l:SetAnchor(TOPLEFT, parent, TOPLEFT, x, y)
    l:SetHorizontalAlignment(align or TEXT_ALIGN_LEFT)
    l:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    l:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
    l:SetMouseEnabled(false)
    l:SetDrawLayer(DL_TEXT)
    Colour(l, colour or CREAM)
    return l
end

local function Group(parent, x, y, w, h)
    local c = WM:CreateControl(NextName(), parent, CT_CONTROL)
    c:SetDimensions(w, h)
    c:SetAnchor(TOPLEFT, parent, TOPLEFT, x, y)
    c:SetMouseEnabled(false)
    return c
end

-- Bars --------------------------------------------------------------------------------

local Bar = {}
Bar.__index = Bar

-- fromRight: the bar empties towards its right end.
local function NewBar(parent, x, y, w, h, fill, fontSize, fromRight)
    local bar = setmetatable({ w = w, h = h, x = x, y = y, parent = parent, fromRight = fromRight }, Bar)
    bar.back = Texture(parent, "fr_flat", x, y, w, h, 0)
    bar.back:SetColor(0.05, 0.045, 0.04, 0.88)
    bar.fill = Texture(parent, fill, x, y, w, h, 1)
    bar.edge = Texture(parent, "fr_edge", x, y, h * 0.5, h, 2)
    bar.edge:SetTextureCoords(fromRight and 1 or 0, fromRight and 0 or 1, 0, 1)
    if fontSize then
        bar.text = Label(parent, OUTLINED, fontSize, x, y + (h - fontSize - 8) / 2, w, TEXT_ALIGN_CENTER)
    end
    return bar
end

function Bar:AddShield()
    self.shield = Texture(self.parent, "fr_flat", self.x, self.y, 1, self.h * 0.4, 3)
    self.shield:SetColor(0.55, 0.8, 1, 0.6)
    self.shield:SetHidden(true)
end

function Bar:SetFill(file)
    if self.file ~= file then
        self.file = file
        self.fill:SetTexture(MEDIA .. file .. ".dds")
    end
end

local function Place(texture, bar, width, fromRight)
    texture:ClearAnchors()
    texture:SetAnchor(TOPLEFT, bar.parent, TOPLEFT, bar.x + (fromRight and bar.w - width or 0), bar.y)
    texture:SetWidth(width)
end

function Bar:Set(current, maximum)
    if self.current == current and self.maximum == maximum then return end
    self.current, self.maximum = current, maximum
    local part = maximum > 0 and zo_clamp(current / maximum, 0, 1) or 0
    local width = self.w * part
    self.fill:SetHidden(part <= 0)
    if part > 0 then
        Place(self.fill, self, width, self.fromRight)
        if self.fromRight then self.fill:SetTextureCoords(1 - part, 1, 0, 1) else self.fill:SetTextureCoords(0, part, 0, 1) end
    end
    local showEdge = part > 0.03 and part < 0.995
    self.edge:SetHidden(not showEdge)
    if showEdge then
        self.edge:ClearAnchors()
        local x = self.fromRight and self.x + self.w - width or self.x + width - self.h * 0.5
        self.edge:SetAnchor(TOPLEFT, self.parent, TOPLEFT, x, self.y)
    end
end

function Bar:SetShield(value)
    if not self.shield or self.shieldValue == value then return end
    self.shieldValue = value
    local part = (self.maximum or 0) > 0 and zo_clamp(value / self.maximum, 0, 1) or 0
    self.shield:SetHidden(part <= 0)
    if part > 0 then Place(self.shield, self, self.w * part, false) end
end

function Bar:SetHidden(hidden)
    for _, key in ipairs({ "back", "fill", "edge", "text", "shield" }) do
        if self[key] then self[key]:SetHidden(hidden) end
    end
    self.current, self.shieldValue = nil, nil
end

-- 1234567 -> 1.23M, 45210 -> 45,210
local function Short(value)
    if value >= 1000000 then return string.format("%.2fM", value / 1000000) end
    return ZO_CommaDelimitNumber and ZO_CommaDelimitNumber(value) or tostring(value)
end

local function SetText(label, text)
    if label.shown ~= text then
        label.shown = text
        label:SetText(text)
    end
end

-- Any surprise from a game update stops the frames' own refresh and is written down, instead
-- of repeating an error on screen several times a second.
local function Guard(name, f)
    local failures = 0
    return function(...)
        if failures > 5 then return end
        local ok, message = pcall(f, ...)
        if not ok then
            failures = failures + 1
            HUD.sv.frameErrors = HUD.sv.frameErrors or {}
            HUD.sv.frameErrors[name] = tostring(message)
        end
    end
end

-- Effects -----------------------------------------------------------------------------

local LONG = 3600
local function TimeText(seconds)
    if seconds >= LONG then return string.format("%dh", zo_floor(seconds / LONG)) end
    if seconds >= 100 then return string.format("%dm", zo_floor(seconds / 60)) end
    if seconds >= 10 then return string.format("%d", seconds) end
    return string.format("%.1f", seconds)
end

local function OnEffectEnter(icon)
    if not icon.effect then return end
    InitializeTooltip(InformationTooltip, icon, BOTTOM, 0, -4, TOP)
    SetTooltipText(InformationTooltip, icon.effect.name)
end

local function OnEffectUp(icon, button, upInside)
    local effect = icon.effect
    if upInside and button == MOUSE_BUTTON_INDEX_RIGHT and effect and effect.cancel then CancelBuff(effect.slot) end
end

local Row = {}
Row.__index = Row

-- The frame of an icon: bronze, red for a debuff, and the two colours of the flash.
local RINGS = { [false] = { 1, 1, 1, 1 }, [true] = { 1.9, 0.3, 0.2, 1 }, late = { 2.2, 0.75, 0.15, 1 }, bright = { 2.2, 1.9, 0.8, 1 } }
local HURRY = 3.5 -- seconds before the end when your own effects start to flash

-- Icons fill from the left, or from the right when alignRight is set, and wrap downwards.
-- row.own: the row of your own effects, with larger seconds and a warning before the end.
local function NewRow(parent, x, y, size, perLine, maximum, alignRight)
    return setmetatable({ parent = parent, x = x, y = y, size = size, perLine = perLine, maximum = maximum, right = alignRight, icons = {} }, Row)
end

function Row:Icon(index)
    local icon = self.icons[index]
    if icon then return icon end
    local size = self.size
    local column, line = (index - 1) % self.perLine, zo_floor((index - 1) / self.perLine)
    local x = self.right and self.x - (column + 1) * (size + 4) + 4 or self.x + column * (size + 4)
    icon = Group(self.parent, x, self.y + line * (size + 4), size, size)
    icon.dark = Texture(icon, "fr_flat", -1, -1, size + 2, size + 2, 1)
    icon.dark:SetColor(0, 0, 0, 1)
    icon.image = Texture(icon, "fr_flat", 0, 0, size, size, 2)
    local rim = self.own and 4 or 3
    icon.ring = Texture(icon, "bar_ring", -rim, -rim, size + rim * 2, size + rim * 2, 3)
    -- A dark strip behind the seconds, which are otherwise lost in a bright picture.
    local font = zo_max(zo_round(size * (self.own and 0.46 or 0.54)), 14)
    icon.strip = Texture(icon, "fr_flat", 0, size - font, size, font, 3)
    icon.strip:SetColor(0, 0, 0, 0.6)
    icon.time = Label(icon, OUTLINED, font, -6, size - font - (self.own and 5 or 3), size + 12, TEXT_ALIGN_CENTER)
    icon.stack = Label(icon, BOLD, zo_round(size * 0.4), -4, -6, size + 6, TEXT_ALIGN_RIGHT, GOLD)
    icon:SetMouseEnabled(true)
    icon:SetHandler("OnMouseEnter", OnEffectEnter)
    icon:SetHandler("OnMouseExit", function() ClearTooltip(InformationTooltip) end)
    icon:SetHandler("OnMouseUp", OnEffectUp)
    self.icons[index] = icon
    return icon
end

function Row:Show(list, now)
    local count = zo_min(#list, self.maximum)
    for i = 1, count do
        local effect, icon = list[i], self:Icon(i)
        icon.effect = effect
        icon:SetHidden(false)
        if icon.file ~= effect.icon then
            icon.file = effect.icon
            icon.image:SetTexture(effect.icon)
        end
        local left = self.own and effect.ends and effect.ends - now
        local look = left and left < HURRY and (left * 2.5 % 1 < 0.5 and "bright" or "late") or effect.debuff
        if icon.debuff ~= look then
            icon.debuff = look
            HUD.Tone(icon.ring, "bar_ring", RINGS[look or false])
            if self.own then
                if type(look) == "string" then icon.time:SetColor(1, 0.5, 0.2, 1) else icon.time:SetColor(1, 0.95, 0.8, 1) end
                icon.image:SetAlpha(look == "late" and 0.6 or 1)
            end
        end
        SetText(icon.time, effect.ends and TimeText(zo_max(effect.ends - now, 0)) or "")
        icon.strip:SetHidden(not effect.ends)
        SetText(icon.stack, effect.stacks > 1 and tostring(effect.stacks) or "")
    end
    for i = count + 1, self.count or 0 do self.icons[i]:SetHidden(true) end
    self.count = count
end

-- Soonest to run out first, effects without a timer last.
local function SortEffects(a, b)
    if a.ends and b.ends then
        if a.ends ~= b.ends then return a.ends < b.ends end
    elseif a.ends or b.ends then
        return a.ends ~= nil
    end
    return a.slot < b.slot
end

local NONE = {}
-- splitOwn: what you cast yourself, with a time, comes back as a fourth list.
local function ReadEffects(unit, onlyTimed, splitOwn)
    local buffs, debuffs, own, now, seen, mine = {}, {}, {}, GetGameTimeSeconds(), {}, {}
    for i = 1, GetNumBuffs(unit) do
        local name, started, ending, slot, stacks, icon, _, effectType, _, _, abilityId, cancel, byMe = GetUnitBuffInfo(unit, i)
        local ends = ending and ending > started and ending or nil
        local isOwn = splitOwn and byMe and ends ~= nil
        local known = isOwn and mine or seen
        if name and name ~= "" and icon and icon ~= "" and not known[abilityId] and (ends and ends > now or not ends and not onlyTimed) then
            known[abilityId] = true
            local debuff = effectType == BUFF_EFFECT_TYPE_DEBUFF
            local list = isOwn and own or debuff and debuffs or buffs
            list[#list + 1] = { name = zo_strformat("<<C:1>>", name), icon = icon, ends = ends, slot = slot, stacks = stacks or 0, debuff = debuff, cancel = cancel }
        end
    end
    table.sort(buffs, SortEffects)
    table.sort(debuffs, SortEffects)
    table.sort(own, SortEffects)
    return buffs, debuffs, now, own
end

-- Frames -------------------------------------------------------------------------------

local frames = {}  -- every movable frame by name
local unlocked = false

-- The frames around your bars stand on the skill bar: right above it while it has one row,
-- higher when the second row is in use. `lowered` is how far they are below their highest place.
local lowered = 0
local PLAYER_BOTTOM = 344 -- lower edge of the bars from the bottom of the screen, when not lowered
local LOW_FRAMES = { Player = true, Target = true, TargetTarget = true, Companion = true }
local player
local dragonReach = 0 -- how far the skill bar's dragons stand out from the middle of the screen

-- The group: far left of the real screen, level with the quest list on the far right. A tall chat
-- pushes it up, and beside the chat when there is no room left above.
local GROUP_CREST = 14 -- its crest stands above the frame's edge: the edge is level with the page's
local function GroupPosition(frame)
    local x, level = 10 + (HUD.layout and HUD.layout.inset or 0), HUD.sv.map and 16 + zo_clamp(HUD.sv.mapSize, 240, 700) or 24
    local page = BlackmoonHeraldQuests -- where it really is, if it was moved a little
    if page and page:GetTop() and page:GetTop() >= 8 and page:GetTop() < GuiRoot:GetHeight() * 0.5 then level = page:GetTop() end
    level = zo_max(level - GROUP_CREST * frame.scale, 4)
    local y = level
    local chat, height = ZO_ChatWindow, (frame.height or 540) * frame.scale + 12
    local ally = frames.Companion
    if ally and ally.spot.overChat and ally.isShown then -- on small screens the companion is between the two
        local top = ally.root:GetTop() - ally.lift
        if top < y + height and ally.root:GetLeft() < x + frame.root:GetWidth() then return x, zo_max(top - height, 8) end
    end
    if chat and HUD.KeyboardChat() and not chat:IsHidden() and chat:GetLeft() < x + frame.root:GetWidth() then
        local top = chat:GetTop() - 76 -- its tabs and frame reach above it
        if chat:GetBottom() > y and top < y + height then
            y = top - height
            if y < 8 then
                x, y = chat:GetRight() + 24, level
            end
        end
    end
    return x, y
end

-- The frames of the target, whom it attacks and the companion always have the size of your own
-- bars: they grow and shrink with that one setting.
local FOLLOWS = { Target = true, TargetTarget = true, Companion = true }
local SIDE_WIDTH = 357 -- of target and companion: their bar is as long as your health bar
local SIDE_GAP = 80 -- between your bars and either of them, at size 1
local HEALTH_LINE = 44.35 -- the middle of your health bar, from the top of your bars
-- The middle of the bar in a small frame, from its top.
local function BarMiddle(width)
    return (width > 300 and 19 or 15) + 6 + 26 * width / ART.fr_bar[1]
end
-- The frame of a boss is as wide as the compass above it, whatever size that has.
local BOSS_WIDTH, COMPASS_WIDTH = 700, 932
local function BossSize()
    local compass, size = ZO_CompassFrame, HUD.sv.compassSize or 1
    local width = HUD.sv.compass and COMPASS_WIDTH * size or compass and compass:GetWidth() or 0
    return zo_clamp((width > 0 and width or 700) / BOSS_WIDTH, 0.5, 2.1)
end

local function SizeOf(name, spot)
    local layout = HUD.layout
    if name == "BossTarget" then return BossSize() end
    if name == "Player" then return 1 end -- its body is sized in SizePlayer
    if not FOLLOWS[name] or not layout then return (spot.scale or 1) * (layout and layout.fit or 1) end
    return (spot.scale or 1) * HUD.sv.statsScale / layout.spec.sizes.statsScale
end

-- Free of the compass and the name that the game writes under it.
local function UnderCompass()
    local compass, size = ZO_CompassFrame, HUD.sv.compassSize or 1
    if not compass or not compass:GetBottom() then return 140 end
    local _, middle = compass:GetCenter()
    return zo_max(HUD.sv.compass and middle + 98 * size + 12 or compass:GetBottom() + 14, 60)
end

local function DefaultPosition(frame)
    if frame.name == "Group" then return GroupPosition(frame) end
    local w, h = GuiRoot:GetDimensions()
    if frame.name == "BossTarget" then return w / 2 - frame.wide * frame.scale / 2, UnderCompass() + 27 * frame.scale end
    local spot, fit = frame.spot, HUD.layout and HUD.layout.fit or 1
    if FOLLOWS[frame.name] and not spot.overChat and not spot.top then
        -- Left and right of your bars, all bars on the line of your health bar, with the same gap.
        local size, mine = HUD.sv.statsScale, HUD.sv.framePos and HUD.sv.framePos.Player
        local middle, top = w / 2, h - 342 - 134 * size + lowered
        if mine then middle, top = mine[1] + 420 * size, mine[2] end
        local inner = (420 + SIDE_GAP) * size
        if not mine then inner = zo_max(inner, dragonReach + 8) end -- free of a large skill bar's dragons
        local y = top + HEALTH_LINE * size - frame.middle * frame.scale
        if frame.name == "Companion" then return middle - inner - frame.wide * frame.scale, y end
        if frame.name == "TargetTarget" then
            local target = frames.Target
            if spot.above then return middle + inner + 90 * frame.scale, top + HEALTH_LINE * size - target.middle * target.scale - 78 * frame.scale end
            inner = inner + (target.wide + 30) * target.scale
        end
        return middle + inner, y
    end
    if spot.overChat then
        local chat, tall = ZO_ChatWindow, (frame.height or 62) * frame.scale
        local top = chat and not chat:IsHidden() and chat:GetTop() or h * 0.68
        if not HUD.KeyboardChat() then top = h + 24 end -- only the small plate is below
        return (HUD.layout.inset or 0) + 24, zo_max(top - 84 - tall, 60)
    elseif spot.x then
        local x = w / 2 + spot.x * fit
        if spot.centred then x = x - frame.wide * frame.scale / 2 end
        if spot.top then return x, spot.top * fit end
        return x, h - spot.bottom * fit + (LOW_FRAMES[frame.name] and lowered or 0)
    end
    return w / 2 + frame.fromCentre * (frame.scaled and 1 or fit), h - frame.fromBottom * (frame.scaled and 1 or fit) + (LOW_FRAMES[frame.name] and lowered or 0)
end

local function PlaceFrame(frame)
    local saved = HUD.sv.framePos and HUD.sv.framePos[frame.name]
    local x, y = DefaultPosition(frame)
    if saved then x, y = saved[1], saved[2] end
    frame.root:ClearAnchors()
    frame.root:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, x, y)
end

-- Your bars were moved: the frames beside them go along, unless they were moved themselves.
local function PlaceSides()
    for name in pairs(FOLLOWS) do
        if frames[name] then PlaceFrame(frames[name]) end
    end
end

local function NewFrame(name, title, fromCentre, fromBottom, w, h)
    local root = WM:CreateTopLevelWindow(NAME .. name)
    root:SetDimensions(w, h)
    root:SetClampedToScreen(true)
    root:SetMouseEnabled(false)
    root:SetHidden(true)
    root:SetDrawTier(DT_LOW)
    local fragment = ZO_HUDFadeSceneFragment:New(root)
    for _, sceneName in ipairs({ "hud", "hudui" }) do
        local scene = SCENE_MANAGER:GetScene(sceneName)
        if scene then scene:AddFragment(fragment) end
    end
    local layout = HUD.layout
    local spot = layout and layout.frames[name] or {}
    local scale = SizeOf(name, spot)
    local frame = { name = name, root = root, fromCentre = fromCentre, fromBottom = fromBottom, spot = spot, scale = scale, scaled = name == "Player", lift = 0, wide = w, middle = BarMiddle(w), w = w, h = h }
    -- Effects and small letters on a frame are made this much larger again when it is small.
    frame.fine = zo_max(1, (spot.effects or spot.scale or 1) * (layout and layout.fit or 1) / scale)
    frame.body = Group(root, 0, 0, w, h)
    if scale ~= 1 then frame.body:SetScale(scale) end
    w, h = w * scale, h * scale
    root:SetDimensions(w, h)
    frame.handle = Texture(root, "fr_flat", 0, 0, w, h, 9)
    frame.handle:SetColor(0.8, 0.62, 0.3, 0.28)
    frame.handle:SetHidden(true)
    frame.title = Label(root, TITLE, 20, 0, zo_max(h / 2 - 14, 28), w, TEXT_ALIGN_CENTER)
    -- The whole box can be dragged, the bar shows it and holds the button.
    frame.fragment, frame.label = fragment, title
    function frame.Reset()
        if HUD.sv.framePos then HUD.sv.framePos[name] = nil end
        PlaceFrame(frame)
        if name == "Player" then PlaceSides() end
    end
    function frame.Drop()
        HUD.sv.framePos = HUD.sv.framePos or {}
        HUD.sv.framePos[name] = { zo_round(root:GetLeft()), zo_round(root:GetTop()) }
        if name == "Player" then PlaceSides() end
    end
    frame.grip = WM:CreateControl(NAME .. name .. "Grip", root, CT_CONTROL)
    frame.grip:SetAnchor(TOP, root, TOP, 0, 4)
    HUD.DressGrip(frame.grip, NAME .. name .. "Grip", frame.Reset)
    frame.grip:SetHidden(true)
    frame.title:SetText(title)
    frame.title:SetHidden(true)
    root:SetHandler("OnMoveStop", frame.Drop)
    frames[name] = frame
    PlaceFrame(frame)
    return frame
end

-- Another size of your bars: the frames that follow them. One that was moved keeps its middle.
local function FollowSize()
    for name in pairs(FOLLOWS) do
        local frame = frames[name]
        if frame then
            local old, scale = frame.scale, SizeOf(name, frame.spot)
            frame.scale = scale
            frame.fine = zo_max(1, (frame.spot.effects or frame.spot.scale or 1) * (HUD.layout and HUD.layout.fit or 1) / scale)
            frame.body:SetScale(scale)
            frame.root:SetDimensions(frame.w * scale, frame.h * scale)
            frame.handle:SetDimensions(frame.w * scale, frame.h * scale)
            frame.title:SetWidth(frame.w * scale)
            local saved = HUD.sv.framePos and HUD.sv.framePos[name]
            if saved then
                saved[1] = zo_round(saved[1] + frame.wide * (old - scale) / 2)
                saved[2] = zo_round(saved[2] + frame.middle * (old - scale))
            end
            if frame.LayFine then frame:LayFine() end
            PlaceFrame(frame)
        end
    end
end

local function UnitTitle(unit)
    return zo_strformat("<<C:1>>", GetUnitName(unit))
end

local function LevelText(unit)
    local champion = GetUnitChampionPoints(unit) or 0
    if champion > 0 then return string.format("CP %d", champion) end
    local level = GetUnitLevel(unit) or 0
    return level > 0 and string.format("Level %d", level) or ""
end

local function Shield(unit)
    return GetUnitAttributeVisualizerEffectInfo(unit, ATTRIBUTE_VISUAL_POWER_SHIELDING, STAT_MITIGATION, ATTRIBUTE_HEALTH, HEALTH) or 0
end

local function HealthText(current, maximum, shield, full)
    local percent = maximum > 0 and zo_ceil(current / maximum * 100) or 0
    if full then
        return shield > 0 and string.format("%s (+%s) / %s", Short(current), Short(shield), Short(maximum)) or string.format("%s / %s", Short(current), Short(maximum))
    end
    return string.format("%s%s  %d%%", Short(current), shield > 0 and string.format(" (+%s)", Short(shield)) or "", percent)
end

-- Room between the bars and the skill bar: two lines of effects, between the heads of
-- the skill bar's dragons.
local function StandOnSkillBar()
    if unlocked or not HUD.SkillBarTop then return end
    local top = HUD.SkillBarTop()
    if not top or top <= 0 then return end
    local wanted = zo_round(zo_clamp(top - 84 - (GuiRoot:GetHeight() - PLAYER_BOTTOM), -60, 160))
    -- The frames at the sides stay outside of a large skill bar's dragons.
    local edge, dragonTop, snout
    if HUD.DragonEdges then edge, dragonTop, snout = HUD.DragonEdges() end
    -- Your own effects get smaller when they are between two dragon heads that are close.
    local fits = 1
    if snout and top - 10 > dragonTop then fits = zo_clamp((GuiRoot:GetWidth() / 2 - snout - 6) / 206, 0.6, 1) end
    fits = fits / HUD.sv.statsScale -- the effects keep their size when the bars get smaller
    if zo_abs(player.effects:GetScale() - fits) > 0.01 then player.effects:SetScale(fits) end
    local reach = edge and GuiRoot:GetWidth() / 2 - edge or 0
    if zo_abs(wanted - lowered) < 3 and zo_abs(reach - dragonReach) < 3 then return end
    lowered, dragonReach = wanted, reach
    for name in pairs(LOW_FRAMES) do PlaceFrame(frames[name]) end
end

-- The game's hints low in the middle, where our bars are, go right above the bars: combat tips
-- ("Hold ... to Block"), synergies, tutorial lines ("Hold ... to Sprint"), the tutorial box, the
-- prompt for other players (with it the subtitles, which stand on it) and the battering ram.
-- The number: how far a hint reaches down past its own control.
local PROMPTS = { ZO_ActiveCombatTipsTip = 0, ZO_SynergyTopLevelContainer = 0, ZO_TutorialBriefHudTip = 0,
    ZO_TutorialHudInfoTipKeyboard = 0, ZO_TutorialHudInfoTipGamepad = 0, ZO_PlayerToPlayerAreaPromptContainer = 62, ZO_RamTopLevel = 0 }
local promptAt = {}
local function RaisePrompts()
    if HUD.sv.framePos and HUD.sv.framePos.Player then return end
    local bars, middle = frames.Player.root:GetTop(), GuiRoot:GetWidth() / 2
    for name, below in pairs(PROMPTS) do
        local prompt = _G[name]
        if prompt then
            local wanted = zo_round(bars - GuiRoot:GetHeight()) - 28 - below
            local valid, _, _, _, _, y = prompt:GetAnchor(0)
            local ours = valid and promptAt[name] and zo_abs(y - promptAt[name]) < 1
            local x = prompt:GetCenter()
            local covers = prompt:GetBottom() + below > bars - 20 and x and zo_abs(x - middle) < 200
            if ours and zo_abs(y - wanted) > 1 or not ours and covers then
                promptAt[name] = wanted
                prompt:ClearAnchors()
                prompt:SetAnchor(BOTTOM, GuiRoot, BOTTOM, 0, wanted)
            end
        end
    end
end

-- Own character -----------------------------------------------------------------------

local PLAYER_SCALE = 0.7 / 0.85

local function SizePlayer()
    local s = HUD.sv.statsScale
    player.root:SetDimensions(840 * s, 134 * s)
    player.handle:SetDimensions(840 * s, 134 * s)
    player.title:SetWidth(840 * s)
    player.body:SetScale(s)
    player.effects:SetScale(1 / s)
    player.fromCentre, player.fromBottom = -420 * s, 342 + 134 * s
    PlaceFrame(player)
end

local function CreatePlayer()
    -- 840 x 132 for the art, then room for two lines of effects.
    local f = NewFrame("Player", "Your bars", -420, 476, 840, 134)
    local b = f.body
    f.health = NewBar(b, 255.7, 29.9, 328.6, 28.9, "fr_health", 26)
    f.health:AddShield()
    f.magicka = NewBar(b, 59.7, 73.3, 318.1, 29.1, "fr_magicka", 25)
    f.stamina = NewBar(b, 462.2, 73.3, 318.1, 29.1, "fr_stamina", 25)
    Art(b, HUD.sv.frameDragons and "pl_dragons" or "pl_plain", 0, 0, PLAYER_SCALE, 5)
    f.glow = Art(b, HUD.sv.frameDragons and "pl_dragons" or "pl_plain", 0, 0, PLAYER_SCALE, 6)
    HUD.NoTone(f.glow)
    f.glow:SetColor(1, 0.12, 0.05, 1)
    f.glow:SetBlendMode(TEX_BLEND_MODE_ADD)
    f.glow:SetHidden(true)
    f.wash = Texture(b, "fr_flat", 255.7, 29.9, 328.6, 28.9, 4)
    f.wash:SetColor(1, 0.35, 0.2, 1)
    f.wash:SetHidden(true)
    -- Mount stamina, werewolf time or siege health, only while there is any.
    -- It is right under the stamina bar, in the gap above the effects.
    f.extra = Group(b, 501, 112, 240, 24)
    f.extraBar = NewBar(f.extra, 0, 5, 240, 14, "fr_cast", 18)
    f.extra:SetHidden(true)
    f.effects = Group(b, 0, 0, 408, 66)
    f.effects:ClearAnchors()
    f.effects:SetAnchor(TOP, Group(b, 0, 0, 840, 138), BOTTOM, 0, 0) -- no offsets: they would shrink with it
    f.buffs = NewRow(f.effects, 0, 0, 30, 6, 12)
    f.debuffs = NewRow(f.effects, 408, 0, 30, 6, 12, true)
    player = f
    SizePlayer()
end

-- /herald stats 0.9: the bars grow and shrink around the middle of their lower edge, and the
-- frames of target and companion with them.
function HUD.OnStatsCommand(value)
    local size = tonumber(value)
    if not size then return end
    local old, sv = HUD.sv.statsScale, HUD.sv
    sv.statsScale = zo_clamp(size, 0.6, 1.4)
    local saved = sv.framePos and sv.framePos.Player
    if saved then
        saved[1] = zo_round(saved[1] + 420 * (old - sv.statsScale))
        saved[2] = zo_round(saved[2] + 134 * (old - sv.statsScale))
    end
    if player then
        SizePlayer()
        FollowSize()
    end
    BlackmoonHerald.Print(string.format("Blackmoon Herald: size of your bars %.2f", sv.statsScale))
end

local function UpdatePlayerPower(powerType)
    if powerType == HEALTH then
        local current, maximum = GetUnitPower("player", HEALTH)
        local shield = Shield("player")
        player.health:Set(current, maximum)
        player.health:SetShield(shield)
        SetText(player.health.text, HealthText(current, maximum, shield, true))
    elseif powerType == MAGICKA or powerType == STAMINA then
        local bar = powerType == MAGICKA and player.magicka or player.stamina
        local current, maximum = GetUnitPower("player", powerType)
        bar:Set(current, maximum)
        SetText(bar.text, string.format("%s / %s", Short(current), Short(maximum)))
    end
end

local function UpdateExtra()
    local title, current, maximum
    if DoesUnitExist("controlledsiege") then
        title, current, maximum = "Siege", GetUnitPower("controlledsiege", HEALTH)
    elseif IsWerewolf and IsWerewolf() then
        title, current, maximum = "Werewolf", GetUnitPower("player", COMBAT_MECHANIC_FLAGS_WEREWOLF)
    elseif IsMounted() then
        title, current, maximum = "Mount", GetUnitPower("player", COMBAT_MECHANIC_FLAGS_MOUNT_STAMINA)
    end
    local show = title ~= nil and (maximum or 0) > 0 and (title ~= "Mount" or current < maximum)
    player.extra:SetHidden(not show)
    if show then
        player.extraBar:Set(current, maximum)
        SetText(player.extraBar.text, title)
    end
end

-- Soft red pulse while enemies attack the player. The game does not tell addons whom an
-- enemy has targeted, so this follows attacks and casts aimed at the player.
local PULSE, HOLD = 1.3, 3
local dangerUntil, flashing = 0, false

local function Pulse()
    local now = GetFrameTimeSeconds()
    local strength = 0.5 - 0.5 * math.cos((now - player.flashStart) / PULSE * 2 * math.pi)
    strength = strength * zo_clamp((dangerUntil - now) / 0.8, 0, 1)
    player.glow:SetAlpha(0.7 * strength)
    player.wash:SetAlpha(0.22 * strength)
    if now >= dangerUntil then
        flashing = false
        player.glow:SetHidden(true)
        player.wash:SetHidden(true)
        EM:UnregisterForUpdate(NAME .. "Pulse")
    end
end

local function Danger()
    if not HUD.sv.flash then return end
    local now = GetFrameTimeSeconds()
    dangerUntil = now + HOLD
    if flashing then return end
    flashing, player.flashStart = true, now
    player.glow:SetHidden(false)
    player.wash:SetHidden(false)
    EM:RegisterForUpdate(NAME .. "Pulse", 30, Pulse)
end

-- Small frame: normal enemies, companion, pets, target of target ------------------------

local Small = {}
Small.__index = Small

local function NewSmall(parent, x, y, width, fill)
    local s = setmetatable({}, Small)
    local scale = width / ART.fr_bar[1]
    local title = width > 300 and 19 or 15
    s.body = Group(parent, x, y, width, title + 8 + 52 * scale)
    s.name = Label(s.body, OUTLINED_TITLE, title, 21 * scale, 0, width * 0.62, TEXT_ALIGN_LEFT)
    s.info = Label(s.body, OUTLINED, title - 4, width * 0.6, 3, width * 0.4 - 21 * scale, TEXT_ALIGN_RIGHT, GREY)
    s.bar = NewBar(s.body, 21 * scale, title + 6 + 10.5 * scale, 476 * scale, 31.5 * scale, fill, zo_round(24 * scale + 2.5))
    s.bar:AddShield()
    s.frame = Art(s.body, "fr_bar", 0, title + 6, scale, 5)
    s.bottom = title + 6 + 52 * scale
    return s
end

function Small:Update(unit, info)
    local current, maximum = GetUnitPower(unit, HEALTH)
    local shield = Shield(unit)
    SetText(self.name, UnitTitle(unit))
    SetText(self.info, info or "")
    local hasHealth = maximum > 0
    if self.hasHealth ~= hasHealth then
        self.hasHealth = hasHealth
        self.bar:SetHidden(not hasHealth)
        self.frame:SetHidden(not hasHealth)
    end
    if not hasHealth then return end
    self.bar:Set(current, maximum)
    self.bar:SetShield(shield)
    SetText(self.bar.text, IsUnitDead(unit) and "Dead" or HealthText(current, maximum, shield))
end

-- Target ------------------------------------------------------------------------------

local BOSS_SCALE = 0.592 / 0.86
local target
local lastHit = {}   -- enemy name -> { who, when }

local function CreateTarget()
    local f = NewFrame("Target", "Target", 440, 478, SIDE_WIDTH, 132)
    f.small = NewSmall(f.body, 0, 0, SIDE_WIDTH, "fr_target")
    f.skull = Art(f.body, "tg_skull", SIDE_WIDTH + 4, 16, 0.55, 5)
    -- Bosses, and others of their kind such as guards: a large frame right under the compass.
    local high = NewFrame("BossTarget", "Boss or guard you target", -350, 0, 700, 132)
    local boss = high.body
    f.high, f.boss = high, boss
    high.letters = {}
    local function Letters(font, size, x, y, width, align, colour, least)
        local label = Label(boss, font, size, x, y, width, align, colour)
        high.letters[#high.letters + 1] = { label = label, font = font, size = size, least = least }
        return label
    end
    -- The size of the compass now. Small letters and the icons stay readable, and icons don't grow.
    function high:Fit()
        local scale = BossSize()
        if self.fitted == scale then return end
        self.fitted, self.scale = scale, scale
        self.fine = zo_clamp(scale, 0.85, 1) / scale
        self.body:SetScale(scale)
        for _, box in ipairs({ self.root, self.handle }) do box:SetDimensions(self.w * scale, self.h * scale) end
        self.title:SetWidth(self.w * scale)
        for _, l in ipairs(self.letters) do l.label:SetFont(string.format(l.font, zo_max(l.size, zo_round(l.least / scale)))) end
    end
    f.bossBar = NewBar(boss, 124.3, 48.4, 533.2, 32.9, "fr_target", 25)
    f.bossBar:AddShield()
    for i = 1, 9 do Texture(boss, "fr_flat", 124.3 + 533.2 * i / 10 - 1, 48.4, 2, 32.9, 4):SetColor(0.12, 0.02, 0.01, 0.55) end
    Art(boss, "tg_boss", 0, 0, BOSS_SCALE, 5)
    f.bossShield = Art(boss, "fr_shield", 618, 48, 0.62, 6)
    f.bossName = Letters(OUTLINED_TITLE, 23, 225, -26, 400, TEXT_ALIGN_CENTER, GOLD, 17)
    f.bossCaption = Letters(NARROW, 15, 225, 3, 230, TEXT_ALIGN_LEFT, GREY, 13)
    f.bossHealth = Letters(OUTLINED, 18, 425, 0, 232, TEXT_ALIGN_RIGHT, nil, 14)
    f.bossLevel = Letters(NARROW, 14, 0, -22, 140, TEXT_ALIGN_CENTER, GREY, 13)
    high:Fit()
    boss:SetHidden(true)
    -- Cast bar
    local cast = Group(f.body, 0, 0, 352, 36)
    f.cast = cast
    f.castBar = NewBar(cast, 15, 8.8, 319.5, 18, "fr_cast", nil)
    Art(cast, "tg_cast", 0, 0, 0.75, 5)
    f.castName = Label(cast, BOLD, 13, 26, 7, 220, TEXT_ALIGN_LEFT)
    f.castTime = Label(cast, BOLD, 13, 240, 7, 84, TEXT_ALIGN_RIGHT)
    cast:SetHidden(true)
    -- Effects: your own first and larger, then debuffs, they matter most in a fight.
    f.rows = Group(f.body, 0, 0, 440, 34)
    f.mine = NewRow(f.rows, 0, 0, 42, 9, 9)
    f.mine.own = true
    f.debuffs, f.buffs = NewRow(Group(f.rows, 0, 0, 440, 34), 0, 0, 30, 13, 13), NewRow(Group(f.rows, 0, 0, 440, 34), 0, 0, 30, 13, 13)
    function f:LayFine()
        self.isBoss = nil -- laid out again with the next look at the target
    end
    target = f

    local second = NewFrame("TargetTarget", "Who the target attacks", 1084, 478, 230, 70)
    second.small = NewSmall(second.body, 0, 0, 230, "fr_ally")
    second.note = Label(second.body, NARROW, 13, 9, 46, 212, TEXT_ALIGN_LEFT, GREY)
    function second:LayFine() -- offsets are scaled with the letters
        self.note:SetScale(self.fine)
        self.note:ClearAnchors()
        self.note:SetAnchor(TOPLEFT, self.body, TOPLEFT, 9 / self.fine, 46 / self.fine)
    end
    second:LayFine()
    f.second = second
end

local function CleanName(name)
    return zo_strformat("<<C:1>>", name or "")
end

local function IsBoss(unit)
    return GetUnitDifficulty(unit) >= MONSTER_DIFFICULTY_DEADLY
end

local function TargetFill(unit)
    if IsUnitDead(unit) then return "fr_grey" end
    local reaction = GetUnitReaction(unit)
    if reaction == UNIT_REACTION_HOSTILE then return "fr_target" end
    if reaction == UNIT_REACTION_NEUTRAL and IsUnitAttackable(unit) then return "fr_target" end
    if reaction == UNIT_REACTION_NEUTRAL then return "fr_grey" end
    return "fr_ally"
end

local OWN_TAGS = { "player", "companion" }
local function TagOf(name)
    for _, tag in ipairs(OWN_TAGS) do
        if DoesUnitExist(tag) and UnitTitle(tag) == name then return tag end
    end
    for i = 1, MAX_PET_UNIT_TAGS do
        local tag = "playerpet" .. i
        if DoesUnitExist(tag) and UnitTitle(tag) == name then return tag end
    end
    for i = 1, GetGroupSize() do
        local tag = GetGroupUnitTagByIndex(i)
        if tag and DoesUnitExist(tag) and UnitTitle(tag) == name then return tag end
    end
end

-- The real target of the target when the game gives it (it has kept that empty for years);
-- otherwise whom this enemy last hit, and labelled as that.
local function UpdateSecond(targetName)
    local second = target.second
    if DoesUnitExist("reticleovertarget") then
        HUD.sv.targetOfTargetWorks = true
        second.small:Update("reticleovertarget", "")
        SetText(second.note, "Target")
        second.body:SetHidden(false)
        if AreUnitsEqual("player", "reticleovertarget") and GetUnitReaction("reticleover") == UNIT_REACTION_HOSTILE then Danger() end
        return
    end
    local hit = targetName and lastHit[targetName]
    local tag = hit and GetFrameTimeSeconds() - hit.time < 8 and not IsUnitDead("reticleover") and TagOf(hit.who)
    second.body:SetHidden(not tag)
    if tag then
        second.small:Update(tag, "")
        SetText(second.note, "Last hit by this enemy")
    end
end

local casting
local function UpdateCast()
    local left = casting and casting.ends - GetFrameTimeSeconds() or 0
    if not casting or left <= 0 or casting.source ~= target.unitName then
        target.cast:SetHidden(true)
        if left <= 0 then
            casting = nil
            EM:UnregisterForUpdate(NAME .. "Cast")
        end
        return
    end
    target.cast:SetHidden(false)
    target.castBar:Set(casting.length - left, casting.length)
    SetText(target.castName, casting.name)
    SetText(target.castTime, string.format("%.1f / %.1f", casting.length - left, casting.length))
end

local function UpdateTarget()
    local unit = "reticleover"
    local exists = DoesUnitExist(unit) and not AreUnitsEqual(unit, "player")
    if not exists then
        target.body:SetHidden(true)
        target.boss:SetHidden(true)
        target.isBoss = nil
    end
    target.unitName = exists and UnitTitle(unit) or nil
    UpdateSecond(target.unitName)
    if not exists then return end

    local boss, fill = IsBoss(unit), TargetFill(unit)
    if target.isBoss ~= boss then
        target.isBoss = boss
        local host, high = boss and target.high or target, target.high
        target.boss:SetHidden(not boss)
        target.body:SetHidden(boss)
        if boss then -- the compass may have another size now
            high:Fit()
            PlaceFrame(high)
        end
        for _, part in ipairs({ target.cast, target.rows }) do
            part:SetParent(host.body)
            part:ClearAnchors()
        end
        target.rows:SetScale(host.fine)
        local second, moved = target.second, HUD.sv.framePos and HUD.sv.framePos.TargetTarget
        second.body:ClearAnchors()
        if moved then
            second.body:SetAnchor(TOPLEFT, second.root, TOPLEFT, 0, 0)
        elseif boss then
            second.body:SetAnchor(TOPLEFT, high.root, TOPRIGHT, 20, 0)
        else -- close to the small frame
            second.body:SetAnchor(TOPLEFT, second.root, TOPLEFT, target.spot.centred and -130 or 0, 0)
        end
        if boss then
            target.cast:SetAnchor(TOPLEFT, high.body, TOPLEFT, 305, 98)
            target.rows:SetAnchor(TOPLEFT, high.body, TOPLEFT, 128 / high.fine, 138 / high.fine)
        else
            target.cast:SetAnchor(TOPLEFT, target.body, TOPLEFT, 3, target.small.bottom - 3)
            target.rows:SetAnchor(TOPLEFT, target.body, TOPLEFT, 18 / target.fine, (target.small.bottom + 36) / target.fine)
        end
        if HUD.PlaceWarning then HUD.PlaceWarning() end
    end
    local level, caption = LevelText(unit), GetUnitCaption(unit)
    if boss then
        local current, maximum = GetUnitPower(unit, HEALTH)
        local shield = Shield(unit)
        target.bossBar:SetFill(fill)
        target.bossBar:Set(current, maximum)
        target.bossBar:SetShield(shield)
        target.bossShield:SetHidden(shield <= 0)
        SetText(target.bossBar.text, IsUnitDead(unit) and "Dead" or string.format("%d%%", maximum > 0 and zo_ceil(current / maximum * 100) or 0))
        SetText(target.bossHealth, string.format("%s / %s", Short(current), Short(maximum)))
        SetText(target.bossName, target.unitName)
        SetText(target.bossCaption, caption and caption ~= "" and zo_strformat("<<C:1>>", caption) or "")
        SetText(target.bossLevel, level)
        target.skull:SetHidden(true)
    else
        if IsUnitPlayer(unit) then
            level = string.format("%s  %s", GetUnitDisplayName(unit) or "", level)
        elseif caption and caption ~= "" then
            level = string.format("%s  %s", zo_strformat("<<C:1>>", caption), level)
        end
        target.small.bar:SetFill(fill)
        target.small:Update(unit, level)
        target.skull:SetHidden(GetUnitDifficulty(unit) ~= MONSTER_DIFFICULTY_HARD)
    end
end

local function UpdateTargetEffects()
    if target.isBoss == nil then return end
    local buffs, debuffs, now, own = ReadEffects("reticleover", false, HUD.sv.ownEffects)
    local y = 0
    target.mine:Show(own, now)
    if #own > 0 then y = 51 end
    for _, row in ipairs({ target.debuffs, target.buffs }) do
        if row.at ~= y then
            row.at = y
            row.parent:ClearAnchors()
            row.parent:SetAnchor(TOPLEFT, target.rows, TOPLEFT, 0, y)
        end
        local list = row == target.debuffs and debuffs or buffs
        row:Show(list, now)
        if #list > 0 then y = y + 36 end
    end
end

-- Companion and pets --------------------------------------------------------------------

local allies

local function CreateAllies()
    local f = NewFrame("Companion", "Companion and pets", -825, 456, SIDE_WIDTH, 62)
    f.companion = NewSmall(f.body, 0, 0, SIDE_WIDTH, "fr_ally")
    f.effects = Group(f.companion.body, 0, 0, SIDE_WIDTH, 22)
    f.buffs = NewRow(f.effects, 16, 0, 22, 12, 12)
    function f:LayFine()
        self.effects:SetScale(self.fine)
        self.effects:ClearAnchors()
        self.effects:SetAnchor(TOPLEFT, self.companion.body, TOPLEFT, 0, (self.companion.bottom + 4) / self.fine)
    end
    f:LayFine()
    f.pets = {}
    for i = 1, MAX_PET_UNIT_TAGS do
        f.pets[i] = NewSmall(f.body, SIDE_WIDTH - 260, 0, 260, "fr_ally")
        f.pets[i].body:SetHidden(true)
    end
    allies = f
end

local function UpdateAllies()
    local hasCompanion = DoesUnitExist("companion") and HasActiveCompanion()
    allies.companion.body:SetHidden(not hasCompanion)
    local y = 0
    if hasCompanion then
        local level = GetUnitLevel("companion") or 0
        allies.companion:Update("companion", level > 0 and string.format("Companion Level %d", level) or "Companion")
        local buffs, debuffs, now = ReadEffects("companion", true)
        for _, effect in ipairs(buffs) do debuffs[#debuffs + 1] = effect end
        allies.buffs:Show(debuffs, now)
        y = allies.companion.bottom + (#debuffs > 0 and 12 + 22 * allies.fine or 6)
    end
    for i, pet in ipairs(allies.pets) do
        local tag = "playerpet" .. i
        local exists = DoesUnitExist(tag)
        pet.body:SetHidden(not exists)
        if exists then
            if pet.y ~= y then
                pet.y = y
                pet.body:ClearAnchors()
                pet.body:SetAnchor(TOPLEFT, allies.body, TOPLEFT, SIDE_WIDTH - 260, y)
            end
            pet:Update(tag, "Pet")
            y = y + pet.bottom + 2
        end
    end
    allies.isShown = y > 0
    if allies.spot.overChat and not (HUD.sv.framePos and HUD.sv.framePos.Companion) then
        allies.height = zo_max(y, 62)
        local left, top = DefaultPosition(allies)
        if zo_abs(allies.root:GetLeft() - left) > 1 or zo_abs(allies.root:GetTop() - top) > 1 then PlaceFrame(allies) end
        allies.lift = 24 * allies.scale -- the name stands above it
    end
end

-- Group -------------------------------------------------------------------------------

local GROUP_SCALE, FULL_MAX = 0.56, 4
local ROW_HEIGHT = 33
local ROLES = { [LFG_ROLE_TANK] = "role_tank", [LFG_ROLE_HEAL] = "role_heal", [LFG_ROLE_DPS] = "role_dps" }
local group

local function MemberMenu(row, button, upInside)
    if not upInside or not row.tag then return end
    if GetCursorContentType() ~= MOUSE_CONTENT_EMPTY then
        row.m_unitTag = row.tag
        UnitFrame_HandleMouseUp(row, button) -- dropping something on a member
        return
    end
    if button ~= MOUSE_BUTTON_INDEX_RIGHT and button ~= MOUSE_BUTTON_INDEX_LEFT then return end
    -- The same choices, in the same cases, as in the game's own group list.
    local tag, display, name = row.tag, GetUnitDisplayName(row.tag), GetUnitName(row.tag)
    local me, online, leading = AreUnitsEqual(tag, "player"), IsUnitOnline(tag), IsUnitGroupLeader("player")
    local change, voting = IsGroupModificationAvailable(), DoesGroupModificationRequireVote()
    ClearMenu()
    if me then
        AddMenuItem(GetString(SI_GROUP_LIST_MENU_LEAVE_GROUP), function() ZO_Dialogs_ShowDialog("GROUP_LEAVE_DIALOG") end)
        if leading and change and not voting then
            AddMenuItem(GetString(SI_GROUP_LIST_MENU_DISBAND_GROUP), function() ZO_Dialogs_ShowDialog("GROUP_DISBAND_DIALOG") end)
        end
        ShowMenu(row)
        return
    end
    if online then
        AddMenuItem(GetString(SI_SOCIAL_LIST_PANEL_WHISPER), function() StartChatInput("", CHAT_CHANNEL_WHISPER, name) end)
        AddMenuItem(GetString(SI_SOCIAL_MENU_VISIT_HOUSE), function() JumpToHouse(display) end)
        AddMenuItem(GetString(SI_SOCIAL_MENU_JUMP_TO_PLAYER), function() JumpToGroupMember(name) end)
    end
    if not IsFriend(display) and not IsIgnored(display) then
        AddMenuItem(GetString(SI_SOCIAL_MENU_ADD_FRIEND), function() ZO_Dialogs_ShowDialog("REQUEST_FRIEND", { name = display }) end)
    end
    if leading and online then
        AddMenuItem(GetString(SI_GROUP_LIST_MENU_PROMOTE_TO_LEADER), function()
            ZO_Dialogs_ShowDialog("GROUP_PROMOTE_LEADER", { unitTag = tag, characterName = name, displayName = display }, { mainTextParams = { name, display } })
        end)
    end
    if change and voting then
        AddMenuItem(GetString(SI_GROUP_LIST_MENU_VOTE_KICK_FROM_GROUP), function()
            BeginGroupElection(GROUP_ELECTION_TYPE_KICK_MEMBER, ZO_GROUP_ELECTION_DESCRIPTORS.NONE, tag)
        end)
    elseif change and leading then
        AddMenuItem(GetString(SI_GROUP_LIST_MENU_KICK_FROM_GROUP), function() GroupKick(tag) end)
    end
    ShowMenu(row)
end

-- The small mark in the colour that this member has on the minimap.
local function AddMark(parent, x, y, w, h)
    parent.markEdge = Texture(parent, "fr_flat", x - 1, y - 1, w + 2, h + 2, 7)
    parent.markEdge:SetColor(0.03, 0.025, 0.019, 1)
    parent.mark = Texture(parent, "fr_flat", x, y, w, h, 8)
    parent.mark:SetHidden(true)
    parent.markEdge:SetHidden(true)
end
function HUD.Mark(row, colour)
    if row.marked == colour then return end
    row.marked = colour
    row.mark:SetHidden(not colour)
    row.markEdge:SetHidden(not colour)
    if colour then row.mark:SetColor(colour[1], colour[2], colour[3], 1) end
end

local function RoleIcon(parent, x, y, size)
    local t = Texture(parent, "role_dps", x, y, size, size, 6)
    return t
end

local function SetRole(texture, tag)
    local key = ROLES[GetGroupMemberSelectedRole(tag)]
    texture:SetHidden(not key)
    if key and texture.key ~= key then
        texture.key = key
        local a = ART[key]
        texture:SetTexture(MEDIA .. key .. ".dds")
        texture:SetTextureCoords(0, a[1] / a[3], 0, a[2] / a[4])
    end
end

local function NewPanel(parent)
    local s = GROUP_SCALE
    local p = Group(parent, 40 * s, 0, 644 * s, 208 * s)
    local shade = Texture(p, "fr_flat", 12 * s, 18 * s, 620 * s, 180 * s, 0) -- bright sky shines through the rest
    shade:SetColor(0.03, 0.025, 0.019, 0.95)
    local back = Texture(p, "chat_panel", 6 * s, 14 * s, 632 * s, 188 * s, 0)
    HUD.Tone(back, "chat_panel", { 0.8, 0.8, 0.78, 0.94 })
    Art(p, "gr_panel_top", 0, 0, s, 4)
    Art(p, "gr_panel_low", 0, 156 * s, s, 4)
    for _, x in ipairs({ 0, 632 }) do -- the sides between the two corner pieces
        local side = Texture(p, "gr_panel_top", x * s, 103 * s, 12 * s, 54 * s, 4)
        side:SetTextureCoords(x / 1024, (x + 12) / 1024, 70 / 128, 102 / 128)
    end
    p.crown = Art(p, "gr_crown", 46 * s, 28 * s, s, 6)
    p.role = RoleIcon(p, 25 * s, 68 * s, 84 * s)
    p.name = Label(p, TITLE, 20, 124 * s, 30 * s, 330 * s, TEXT_ALIGN_LEFT)
    p.levelText = Label(p, NARROW, 14, 124 * s, 67 * s, 330 * s, TEXT_ALIGN_LEFT, GREY)
    p.health = NewBar(p, 133 * s, 108.5 * s, 476 * s, 31.5 * s, "fr_health", 18)
    p.health:AddShield()
    Art(p, "fr_bar", 112 * s, 98 * s, s, 5)
    local function Thin(x, w, fill)
        local edge = Texture(p, "fr_flat", x * s - 1.5, 155 * s - 1.5, w * s + 3, 22 * s + 3, 0)
        edge:SetColor(0.5, 0.4, 0.26, 1)
        local bar = NewBar(p, x * s, 155 * s, w * s, 22 * s, fill, 12)
        bar.rim = edge
        return bar
    end
    p.magicka, p.stamina = Thin(133, 230, "fr_magicka"), Thin(379, 230, "fr_stamina")
    p.friend = Thin(133, 476, "fr_ally")
    p.buffs = NewRow(p, 616 * s, 32 * s, 22, 4, 4, true)
    AddMark(p, 109 * s, 34 * s, 4, 56 * s)
    return p
end

local function NewCompact(parent)
    local s = GROUP_SCALE
    local width = 644 * s
    local p = Group(parent, 40 * s, 0, width, ROW_HEIGHT)
    local rim = Texture(p, "fr_flat", 30, 2, width - 30, ROW_HEIGHT - 5, 0)
    rim:SetColor(0.5, 0.4, 0.26, 1)
    p.health = NewBar(p, 32, 4, width - 34, ROW_HEIGHT - 9, "fr_health", nil)
    p.health:AddShield()
    p.role = RoleIcon(p, 0, 1, 27)
    p.crown = Art(p, "gr_crown", 38, 9, 0.4, 6)
    p.name = Label(p, BOLD, 15, 60, 4, 200, TEXT_ALIGN_LEFT)
    p.health.text = Label(p, BOLD, 14, width - 124, 5, 116, TEXT_ALIGN_RIGHT)
    AddMark(p, 33, 5, 5, ROW_HEIGHT - 11)
    return p
end

local function CreateGroup()
    local s = GROUP_SCALE
    local f = NewFrame("Group", "Group", 0, 0, 724 * s, 700) -- place: GroupPosition
    f.shade = Texture(f.body, "fr_flat", 16 * s, 80 * s, 692 * s, 100, 0)
    f.shade:SetColor(0.03, 0.025, 0.019, 0.95)
    f.back = Texture(f.body, "chat_panel", 14 * s, 90 * s, 696 * s, 100, 0)
    HUD.Tone(f.back, "chat_panel", { 0.45, 0.45, 0.44, 0.9 })
    f.left = Texture(f.body, "gr_side", 2 * s, 100 * s, 24 * s, 100, 1)
    f.right = Texture(f.body, "gr_side", 698 * s, 100 * s, 24 * s, 100, 1)
    for _, side in ipairs({ f.left, f.right }) do side:SetTextureCoords(0, 24 / 32, 0, 1) end
    Art(f.body, "gr_top", 0, 0, s, 3)
    f.bottom = Art(f.body, "gr_bottom", 0, 0, s, 3)
    f.panels, f.compact, f.shown = {}, {}, {}
    f.body:SetHidden(true)
    group = f
end

local function ThinBar(bar, tag, powerType)
    local current, maximum = GetUnitPower(tag, powerType)
    local show = (maximum or 0) > 0
    if bar.isShown ~= show then
        bar.isShown = show
        bar:SetHidden(not show)
        bar.rim:SetHidden(not show)
    end
    if show then
        bar:Set(current, maximum)
        SetText(bar.text, Short(current))
    end
    return show
end

local function UpdateMember(row)
    local tag = row.tag
    if not tag or not DoesUnitExist(tag) then return end
    HUD.Mark(row, HUD.sv.map and not AreUnitsEqual(tag, "player") and HUD.UnitColour(tag))
    local online, dead = IsUnitOnline(tag), IsUnitDead(tag)
    local near = online and (AreUnitsEqual(tag, "player") or IsUnitInGroupSupportRange(tag))
    row:SetAlpha(near and 1 or 0.55)
    SetText(row.name, UnitTitle(tag))
    row.crown:SetHidden(not IsUnitGroupLeader(tag))
    SetRole(row.role, tag)
    local current, maximum = GetUnitPower(tag, HEALTH)
    local shield = online and Shield(tag) or 0
    row.health:SetFill(dead and "fr_grey" or "fr_health")
    row.health:Set(online and current or 0, maximum)
    row.health:SetShield(shield)
    local text
    if not online then
        text = "Offline"
    elseif dead then
        text = IsUnitBeingResurrected(tag) and "Being revived" or DoesUnitHaveResurrectPending(tag) and "Revive offered" or "Dead"
    elseif row.levelText then
        text = HealthText(current, maximum, shield, true)
    else
        text = string.format("%d%%", maximum > 0 and zo_ceil(current / maximum * 100) or 0)
    end
    SetText(row.health.text, text)
    if not row.levelText then return end

    local champion, level = GetUnitChampionPoints(tag) or 0, GetUnitLevel(tag) or 0
    SetText(row.levelText, not online and "" or champion > 0 and string.format("Level %d  ·  Champion %d", level, champion) or string.format("Level %d", level))
    -- The game may keep these two to itself for other players: then they are not drawn, and
    -- the member's companion takes the place when there is one.
    local magicka = ThinBar(row.magicka, tag, MAGICKA)
    local stamina = ThinBar(row.stamina, tag, STAMINA)
    local friend = not (magicka or stamina) and GetCompanionUnitTagByGroupUnitTag(tag)
    if friend and not DoesUnitExist(friend) then friend = nil end
    if row.friend.isShown ~= (friend ~= nil and friend ~= false) then
        row.friend.isShown = friend and true or false
        row.friend:SetHidden(not friend)
        row.friend.rim:SetHidden(not friend)
    end
    if friend then
        row.friend:Set(GetUnitPower(friend, HEALTH))
        SetText(row.friend.text, UnitTitle(friend))
    end
end

local function LayoutGroup()
    local s, tags = GROUP_SCALE, {}
    for i = 1, GetGroupSize() do
        local tag = GetGroupUnitTagByIndex(i)
        if tag and DoesUnitExist(tag) then tags[#tags + 1] = tag end
    end
    group.body:SetHidden(#tags < 2)
    group.shown = {}
    local full = #tags <= FULL_MAX
    local pool, make = full and group.panels or group.compact, full and NewPanel or NewCompact
    local y, step = 100 * s, full and 208 * s + 2 or ROW_HEIGHT
    if not full then y = 112 * s end
    for i, tag in ipairs(tags) do
        local row = pool[i]
        if not row then
            row = make(group.body)
            row:SetMouseEnabled(true)
            row:SetHandler("OnMouseUp", MemberMenu)
            pool[i] = row
        end
        row.tag = tag
        row:SetHidden(false)
        row:ClearAnchors()
        row:SetAnchor(TOPLEFT, group.body, TOPLEFT, 40 * s, y + (i - 1) * step)
        group.shown[i] = row
        UpdateMember(row)
    end
    for _, list in ipairs({ group.panels, group.compact }) do
        for i, row in ipairs(list) do
            if list ~= pool or i > #tags then
                row.tag = nil
                row:SetHidden(true)
            end
        end
    end
    local bottom = y + #tags * step + 6
    group.bottom:ClearAnchors()
    group.bottom:SetAnchor(TOPLEFT, group.body, TOPLEFT, 0, bottom - 66 * s)
    group.back:SetHeight(bottom - 90 * s + 6)
    group.shade:SetHeight(bottom - 90 * s)
    group.height = bottom
    group.left:SetHeight(zo_max(bottom - 166 * s + 8, 1))
    group.right:SetHeight(zo_max(bottom - 166 * s + 8, 1))
end

-- Follows the chat's size; a place chosen by hand stays.
local function PlaceGroup()
    if group.body:IsHidden() or HUD.sv.framePos and HUD.sv.framePos.Group then return end
    local x, y = GroupPosition(group)
    if zo_abs(group.root:GetLeft() - x) > 1 or zo_abs(group.root:GetTop() - y) > 1 then PlaceFrame(group) end
end

local function UpdateGroupEffects()
    if group.body:IsHidden() then return end
    for _, row in ipairs(group.shown) do
        if row.buffs and row.tag and DoesUnitExist(row.tag) then
            local buffs, debuffs, now = ReadEffects(row.tag, true)
            for _, effect in ipairs(buffs) do debuffs[#debuffs + 1] = effect end
            row.buffs:Show(debuffs, now)
        end
    end
end

local function RowOf(tag)
    for _, row in ipairs(group.shown) do
        if row.tag == tag then return row end
    end
end

-- Warnings ------------------------------------------------------------------------------

-- One small sign under the compass: it flashes three times, stays a moment and fades. Several
-- warnings come one after the other. Who calls it decides that it comes once per situation.
local warning
local waiting = {}

local function CreateWarning()
    local f = NewFrame("Warning", "Warnings", -270, 1130, 540, 66)
    local b = Group(f.body, 0, 0, 540, 66)
    f.sign = b
    Texture(b, "fr_flat", 12, 3, 516, 60, 0):SetColor(0.03, 0.025, 0.019, 0.93)
    for i, y in ipairs({ 0, 60 }) do
        local rail = Texture(b, "chat_rule", 0, y, 540, 6, 2)
        rail:SetTextureCoords(0, 1, 0, 9 / 16)
    end
    f.glow = Texture(b, "fr_flat", 12, 5, 516, 56, 1)
    f.icon = Texture(b, "fr_flat", 26, 12, 42, 42, 3)
    f.head = Label(b, TITLE, 24, 82, 6, 440, TEXT_ALIGN_LEFT, { 1, 0.74, 0.36 })
    f.detail = Label(b, NARROW, 17, 82, 34, 440, TEXT_ALIGN_LEFT)
    b:SetHidden(true)
    warning = f
end

local SHOWN = 7
local function UpdateWarning()
    local now = GetFrameTimeSeconds()
    if not warning.started then
        if warning.root:IsHidden() then return end -- a menu is open: it waits
        local item = table.remove(waiting, 1)
        if not item then
            EM:UnregisterForUpdate(NAME .. "Warning")
            return
        end
        warning.started = now
        warning.icon:SetTexture(item.icon)
        warning.icon:SetColor(1, 0.7, 0.34, 1)
        SetText(warning.head, item.head)
        SetText(warning.detail, item.detail)
        warning.sign:SetHidden(false)
        PlaySound(SOUNDS.NEW_TIMED_NOTIFICATION)
    end
    local t = now - warning.started
    warning.sign:SetAlpha(zo_clamp(zo_min(t * 5, (SHOWN - t) * 1.5), 0, 1))
    warning.glow:SetColor(1, 0.45, 0.1, t < 2.4 and 0.32 * (0.5 - 0.5 * math.cos(t * math.pi * 2 / 0.8)) or 0)
    if t >= SHOWN then
        warning.sign:SetHidden(true)
        warning.started = nil
    end
end

-- Under the frame of a boss you target, when there is one.
function HUD.PlaceWarning()
    if not warning or HUD.sv.framePos and HUD.sv.framePos.Warning then return end
    PlaceFrame(warning)
    local high = target and target.isBoss and target.high
    if not high then return end
    local least = high.root:GetTop() + (138 + 130 * high.fine) * high.scale
    if warning.root:GetTop() < least then
        local x = warning.root:GetLeft()
        warning.root:ClearAnchors()
        warning.root:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, x, least)
    end
end

function HUD.Warn(head, detail, icon)
    if not warning then
        BlackmoonHerald.Print(string.format("Blackmoon Herald: %s. %s", head, detail))
        return
    end
    waiting[#waiting + 1] = { head = head, detail = detail, icon = icon }
    EM:RegisterForUpdate(NAME .. "Warning", 30, Guard("warning", UpdateWarning))
end

-- Moving --------------------------------------------------------------------------------

function HUD.AreFramesUnlocked() return unlocked end

local function SetUnlocked(on)
    unlocked = on
    for _, frame in pairs(frames) do
        frame.root:SetMovable(on)
        frame.root:SetMouseEnabled(on)
        frame.handle:SetHidden(not on)
        frame.title:SetHidden(not on)
        frame.grip:SetHidden(not on)
    end
    if HUD.UnlockPanels then HUD.UnlockPanels(on) end
end

HUD.SetFramesUnlocked = SetUnlocked

-- Everything that can be moved, for the controller.
local PANEL_NAMES = { Map = "the minimap", Quests = "the quest page" }
function HUD.Movables()
    local list = {}
    for _, frame in pairs(frames) do
        list[#list + 1] = { control = frame.root, name = frame.label, fragment = frame.fragment, drop = frame.Drop, reset = frame.Reset, place = function() PlaceFrame(frame) end }
    end
    HUD.EachPanel(function(panel)
        list[#list + 1] = { control = panel.root, name = PANEL_NAMES[panel.name] or panel.name, fragment = panel.fragment, drop = panel.Drop, reset = panel.Reset, place = function() HUD.PlacePanel(panel) end }
    end)
    return list
end

function HUD.OnFramesCommand(value)
    local sv = HUD.sv
    if value == "reset" then
        sv.framePos = nil
        if HUD.ResetPanels then HUD.ResetPanels() end
        for _, frame in pairs(frames) do PlaceFrame(frame) end
        BlackmoonHerald.Print("Blackmoon Herald: all frames are back in place.")
    elseif value == "dragons" then
        sv.frameDragons = not sv.frameDragons
        BlackmoonHerald.Reload()
    elseif value == "off" or value == "on" then
        sv.frames = value == "on"
        BlackmoonHerald.Reload()
    elseif HUD.IsPad() then
        HUD.PadMove()
    else
        SetUnlocked(not unlocked)
        BlackmoonHerald.Print(unlocked and "Blackmoon Herald: drag the gold boxes where you want them, then lock them in the settings, or type /herald frames again." or "Blackmoon Herald: frames are locked.")
    end
end

function HUD.OnFlashCommand()
    HUD.sv.flash = not HUD.sv.flash
    BlackmoonHerald.Print("Blackmoon Herald: red pulse when you are attacked is " .. (HUD.sv.flash and "on." or "off."))
end

-- The game's own frames --------------------------------------------------------------------

local function HideGameFrames()
    if PLAYER_ATTRIBUTE_BARS_FRAGMENT then PLAYER_ATTRIBUTE_BARS_FRAGMENT:SetHiddenForReason(REASON, true) end
    if UNIT_FRAMES then
        for _, tag in ipairs({ "reticleover", "companion" }) do
            local frame = UNIT_FRAMES:GetFrame(tag)
            if frame then frame:SetHiddenForReason(REASON, true) end
        end
        UNIT_FRAMES:SetGroupAndRaidFramesHiddenForReason(REASON, true)
    end
end

-- Settings of the game that would show the same thing twice. The old values are kept.
function HUD.SetGameSetting(key, system, id, value)
    local kept = HUD.sv.gameSettings
    if not kept then
        kept = {}
        HUD.sv.gameSettings = kept
    end
    if kept[key] == nil then kept[key] = { system, id, GetSetting(system, id) } end
    if GetSetting(system, id) ~= value then SetSetting(system, id, value) end
end

-- What a part of ours replaced comes back once that part is off.
local PART = { buffs = "frames", sct = "text", fps = "info", latency = "info", backRow = "bar", ultimate = "bar" }
function HUD.GiveBackGameSettings()
    local kept = HUD.sv.gameSettings
    for key, part in pairs(PART) do
        local entry = kept and kept[key]
        if entry and not HUD.sv[part] then
            SetSetting(entry[1], entry[2], entry[3])
            kept[key] = nil
        end
    end
end

function HUD.RestoreGameSettings()
    for _, entry in pairs(HUD.sv.gameSettings or {}) do SetSetting(entry[1], entry[2], entry[3]) end
    HUD.sv.gameSettings = nil
end

-- Start -------------------------------------------------------------------------------------

local ATTACKS = {}
for _, result in ipairs({
    ACTION_RESULT_DAMAGE, ACTION_RESULT_CRITICAL_DAMAGE, ACTION_RESULT_BLOCKED_DAMAGE, ACTION_RESULT_DAMAGE_SHIELDED,
    ACTION_RESULT_DOT_TICK, ACTION_RESULT_DOT_TICK_CRITICAL, ACTION_RESULT_DODGED, ACTION_RESULT_MISS,
    ACTION_RESULT_PARRIED, ACTION_RESULT_REFLECTED, ACTION_RESULT_IMMUNE, ACTION_RESULT_ABSORBED,
}) do ATTACKS[result] = true end

local FRIENDS = { [COMBAT_UNIT_TYPE_PLAYER] = true, [COMBAT_UNIT_TYPE_PLAYER_PET] = true, [COMBAT_UNIT_TYPE_GROUP] = true }
if COMBAT_UNIT_TYPE_PLAYER_COMPANION then FRIENDS[COMBAT_UNIT_TYPE_PLAYER_COMPANION] = true end

-- The numbers are for a game version that no longer names these two.
local BEGIN, BEGIN_CHANNEL = ACTION_RESULT_BEGIN or 2200, ACTION_RESULT_BEGIN_CHANNEL or 2210

local function OnAttack(_, result, isError, abilityName, _, _, sourceName, sourceType, targetName, targetType, hitValue, _, _, _, _, _, abilityId)
    if isError or FRIENDS[sourceType] then return end
    local begins = result == BEGIN or result == BEGIN_CHANNEL
    if not begins and not ATTACKS[result] then
        if casting and result == ACTION_RESULT_INTERRUPT and casting.source == CleanName(sourceName) then casting = nil end
        return
    end
    if not sourceName or sourceName == "" then return end
    local source = CleanName(sourceName)
    if targetType == COMBAT_UNIT_TYPE_PLAYER then Danger() end
    if targetName and targetName ~= "" then
        lastHit[source] = lastHit[source] or {}
        lastHit[source].who, lastHit[source].time = CleanName(targetName), GetFrameTimeSeconds()
    end
    if begins and hitValue and hitValue >= 300 and hitValue <= 20000 then
        local name = abilityName and abilityName ~= "" and abilityName or GetAbilityName(abilityId)
        casting = { source = source, name = CleanName(name), length = hitValue / 1000, ends = GetFrameTimeSeconds() + hitValue / 1000 }
        EM:UnregisterForUpdate(NAME .. "Cast")
        EM:RegisterForUpdate(NAME .. "Cast", 40, Guard("cast", UpdateCast))
    end
end

function HUD.InitFrames()
    if not HUD.sv.frames then return end
    CreatePlayer()
    CreateTarget()
    CreateAllies()
    CreateGroup()
    CreateWarning()

    local function UpdatePlayer()
        for _, powerType in ipairs({ HEALTH, MAGICKA, STAMINA }) do UpdatePlayerPower(powerType) end
        UpdateExtra()
        local buffs, debuffs, now = ReadEffects("player")
        player.buffs:Show(buffs, now)
        player.debuffs:Show(debuffs, now)
    end
    local all = {
        player = Guard("player", UpdatePlayer), target = Guard("target", UpdateTarget), effects = Guard("effects", UpdateTargetEffects),
        allies = Guard("allies", UpdateAllies), group = Guard("group", LayoutGroup), groupEffects = Guard("groupEffects", UpdateGroupEffects),
        members = Guard("members", function() PlaceGroup() for _, row in ipairs(group.shown) do UpdateMember(row) end end),
    }
    HUD.frameUpdates = all
    local stand = Guard("stand", StandOnSkillBar)
    local prompts = Guard("prompts", RaisePrompts)
    EM:RegisterForUpdate(NAME .. "Fast", 200, function()
        stand() prompts() all.player() all.target() all.effects() all.allies()
    end)
    EM:RegisterForUpdate(NAME .. "Slow", 500, function() all.members() all.groupEffects() end)

    local power = Guard("power", function(_, unit, _, powerType)
        if unit == "player" then
            UpdatePlayerPower(powerType)
        elseif powerType == HEALTH then
            if unit == "reticleover" then UpdateTarget() return end
            local row = RowOf(unit)
            if row then UpdateMember(row) end
        end
    end)
    for i, prefix in ipairs({ "player", "reticleover", "group" }) do
        EM:RegisterForEvent(NAME .. "Power" .. i, EVENT_POWER_UPDATE, power)
        EM:AddFilterForEvent(NAME .. "Power" .. i, EVENT_POWER_UPDATE, i == 3 and REGISTER_FILTER_UNIT_TAG_PREFIX or REGISTER_FILTER_UNIT_TAG, prefix)
    end
    EM:RegisterForEvent(NAME, EVENT_RETICLE_TARGET_CHANGED, function() all.target() all.effects() end)

    local attack = Guard("attack", OnAttack)
    for i, unitType in ipairs({ COMBAT_UNIT_TYPE_PLAYER, COMBAT_UNIT_TYPE_PLAYER_PET, COMBAT_UNIT_TYPE_GROUP, COMBAT_UNIT_TYPE_PLAYER_COMPANION }) do
        EM:RegisterForEvent(NAME .. "Attack" .. i, EVENT_COMBAT_EVENT, attack)
        EM:AddFilterForEvent(NAME .. "Attack" .. i, EVENT_COMBAT_EVENT, REGISTER_FILTER_TARGET_COMBAT_UNIT_TYPE, unitType)
    end

    local pending = false
    local function GroupSoon()
        if pending then return end
        pending = true
        zo_callLater(function() pending = false all.group() end, 150)
    end
    for _, event in ipairs({ EVENT_GROUP_UPDATE, EVENT_GROUP_MEMBER_JOINED, EVENT_GROUP_MEMBER_LEFT, EVENT_LEADER_UPDATE, EVENT_GROUP_MEMBER_CONNECTED_STATUS, EVENT_GROUP_MEMBER_ROLE_CHANGED, EVENT_UNIT_CREATED, EVENT_UNIT_DESTROYED }) do
        EM:RegisterForEvent(NAME .. "Group", event, GroupSoon)
    end

    local hide = Guard("hide", HideGameFrames)
    EM:RegisterForEvent(NAME .. "Start", EVENT_PLAYER_ACTIVATED, function()
        hide()
        zo_callLater(hide, 1500) -- the game builds some of its frames a moment later
        lastHit = {}
        pcall(HUD.SetGameSetting, "buffs", SETTING_TYPE_BUFFS, BUFFS_SETTING_ALL_ENABLED, tostring(BUFF_DEBUFF_ENABLED_CHOICE_DONT_SHOW or 0))
        GroupSoon()
    end)
    EM:RegisterForEvent(NAME .. "Screen", EVENT_SCREEN_RESIZED, function()
        for _, frame in pairs(frames) do PlaceFrame(frame) end
    end)
    HUD.OnSwitch("frames", function()
        hide()
        for _, frame in pairs(frames) do if not frame.moving then PlaceFrame(frame) end end
        GroupSoon()
    end)
end
