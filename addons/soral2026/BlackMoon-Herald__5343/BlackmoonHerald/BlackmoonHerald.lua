-- Blackmoon Herald. Copyright 2026 Soral. All rights reserved. Free for personal use, see LICENSE.txt.
-- Blackmoon Herald: anything the game places left or right of a central zone is
-- slid inward by the width of the side margin. Its height and its distance from
-- the zone's edge stay as the game set them. Centred elements are not touched.
-- Chat is never touched, and neither is anything the player has moved: an element
-- is only slid while it sits at the stock position remembered for it.
local NAME = "BlackmoonHerald"
local DEFAULTS = { enabled = true, ratio = 16 / 9, compass = true, compassSize = 0.85, bar = true, barScale = 1.25, dragons = true, xp = true, level = true, chat = true, windows = true,
    own = true, frames = true, frameDragons = false, text = true, info = true, flash = true, tone = 0.45,
    map = true, mapSize = 390, mapZoom = 1, quests = true, questWidth = 390, textSize = 1, mapFrame = true, messages = true, progressTab = true, padLines = false, messageKinds = { partyloot = true, exp = false }, chatFade = false, statsScale = 0.9, bosses = true, placesOn = true, placesInfo = true, placesDone = false, placesCompass = true, places = {}, craft = {}, craftFavourites = {}, windowFrames = true, windowInside = true, windowClose = true, padClose = true, ownEffects = true, ultimateReady = true, warnings = true, icons = true, reminders = true, junk = true, junkSell = true, setSign = true, setMark = true, buffTracker = true, buffMinor = false, groupFrame = true, groupLow = true, todayOn = true, today = {}, morphHelp = true, advisor = true, clock = true, writs = true, writBank = true, writQuests = true, writBoxes = true,
    traderSearch = true, padLoot = true, mapShape = "round", mapCoords = true, mapPlace = true, mapTitle = true, groupColours = true, mapFinds = true, mapChests = true,
    companionRapport = true, companionXp = true, companionDislikes = true, companionGear = true, companionItems = true, companionXpQuiet = true, companionCall = true, recharge = true, repair = true, poison = true, poisonRefill = true,
    xpText = false, potion = true, questObjectives = 3, events = true, watch = { Riding = true, Research = true, Writs = true, Bag = true, Food = true, Mail = true } }
local MIN_SCREEN_RATIO = 2.0
local sv
-- VERSION is what players see. BUILD only ever rises and equals AddOnVersion in the manifest.
BlackmoonHerald = { VERSION = "0.0.8", BUILD = 359, WEBSITE = "https://operationblackmoon.com" }
-- Stands in for CraftLook.lua: a /reloadui before the first full restart loads this file, not the new one.
BlackmoonHerald.Look = setmetatable({ SCENES = {}, ABOVE = 0 }, { __index = function() return function() end end })

-- While the settings window changes something, a reload waits until it closes and the lines
-- that a typed command writes in the chat are left out.
function BlackmoonHerald.Reload()
    if BlackmoonHerald.inSettings then BlackmoonHerald.reloadAsked = true else ReloadUI() end
end
function BlackmoonHerald.Print(text)
    if BlackmoonHerald.inSettings then return end
    if not (BlackmoonHerald.PrintInTab and BlackmoonHerald.sv and BlackmoonHerald.PrintInTab(text)) then d(text) end
end

-- With HDR on, the game shows interface pictures about 2.7 times as bright as they are, and
-- bronze turns into silver. All painted pieces are darkened by sv.tone to make up for it.
-- Bar fillings keep their colours. colour: a piece's own tint. Without a fourth value the alpha stays as it is: the
-- game fades some of its pictures itself, and SetColor would overwrite that.
local toned = {}
local function ApplyTone(texture, colour)
    local tone = BlackmoonHerald.sv and BlackmoonHerald.sv.tone or 0.45
    local alpha = not colour[4] and texture:GetControlAlpha()
    texture:SetColor(colour[1] * tone, colour[2] * tone * (0.85 + 0.15 * tone), colour[3] * tone * (0.7 + 0.3 * tone), colour[4] or 1)
    if alpha then texture:SetAlpha(alpha) end
end
local PAINTED = { "^bar_", "^chat_", "^compass_", "^ouro_", "^gr_", "^pl_", "^tg_", "^role_", "^xp_", "^fr_bar", "^map_", "^quest_", "^st_" }
function BlackmoonHerald.Tone(texture, file, colour)
    if file == "xp_fill.dds" or file == "xp_glow.dds" then return end
    for _, pattern in ipairs(PAINTED) do
        if file:find(pattern) then
            toned[texture] = colour or { 1, 1, 1, 1 }
            ApplyTone(texture, toned[texture])
            return
        end
    end
end
function BlackmoonHerald.NoTone(texture) toned[texture] = nil end
function BlackmoonHerald.OnToneCommand(value)
    BlackmoonHerald.sv.tone = zo_clamp(tonumber(value), 0.15, 1)
    for texture, colour in pairs(toned) do ApplyTone(texture, colour) end
    if BlackmoonHerald.RefreshQuests then BlackmoonHerald.RefreshQuests() end
    BlackmoonHerald.Print(string.format("Blackmoon Herald: brightness of the bronze is %.2f", BlackmoonHerald.sv.tone))
end

-- Screen layouts -------------------------------------------------------------------------
-- A complete set of first places and sizes for each kind of screen. The shape decides where
-- things go, the height how large they are. Frames: x and bottom (or top) are the upper left
-- corner, from the middle and from the lower (or upper) edge of the screen; scale is the size
-- while your own bars have their first one: the frames of target and companion follow those.
-- effects: their icons and small letters never get smaller than this.
-- centred: x is the middle of the frame. overChat: at the left, right above the chat.
-- text: columns of the fight numbers from the middle.
local LAYOUTS = {
    ["32:9"] = { name = "32:9, very wide", about = "5120 x 1440", shape = 32 / 9, height = 1440, text = {},
        frames = { Target = { scale = 0.9, effects = 1 }, TargetTarget = { scale = 0.9, effects = 1 }, Companion = { scale = 0.9, effects = 1 } },
        sizes = { barScale = 1.25, statsScale = 0.9, mapSize = 390, questWidth = 390, questObjectives = 3, compassSize = 0.85, textSize = 1, ratio = 16 / 9 } },
    ["21:9"] = { name = "21:9, wide", about = "3440 x 1440", shape = 3440 / 1440, height = 1440,
        frames = { Target = { scale = 0.9, effects = 0.9 }, TargetTarget = { scale = 0.9 },
            Companion = { scale = 0.9, effects = 0.95 } }, text = { gains = 860 },
        sizes = { barScale = 1.25, statsScale = 0.9, mapSize = 370, questWidth = 370, questObjectives = 3, compassSize = 0.85, textSize = 1, ratio = 16 / 9 } },
    ["16:9-1440"] = { name = "16:9 at 1440p", about = "2560 x 1440", shape = 16 / 9, height = 1440,
        frames = { Target = { scale = 0.8 }, TargetTarget = { above = true, scale = 0.8 },
            Companion = { overChat = true, scale = 0.85 }, Group = { scale = 0.9 }, Effects = { scale = 0.9 }, Loot = { scale = 0.95 }, Warning = { centred = true, x = 0, top = 300, scale = 0.95 } },
        text = { incoming = -400, outgoing = 400, gains = 640 },
        sizes = { barScale = 1.15, statsScale = 0.8, mapSize = 340, questWidth = 340, questObjectives = 2, compassSize = 0.85, textSize = 0.9, ratio = 16 / 9 } },
    ["16:9-1080"] = { name = "16:9 at 1080p", about = "1920 x 1080", shape = 16 / 9, height = 1080,
        frames = { Target = { centred = true, x = 0, top = 158, scale = 0.75 }, TargetTarget = { x = 290, top = 162, scale = 0.9 },
            Companion = { overChat = true, scale = 0.8 }, Group = { scale = 0.8 }, Effects = { scale = 0.85 }, Loot = { scale = 0.8 }, Warning = { centred = true, x = 0, top = 372, scale = 0.8 } },
        text = { incoming = -290, outgoing = 290, gains = 440 },
        sizes = { barScale = 1, statsScale = 0.7, mapSize = 260, questWidth = 300, questObjectives = 1, compassSize = 0.85, textSize = 0.7, ratio = 16 / 9 } },
}
BlackmoonHerald.LAYOUTS = LAYOUTS
-- What belongs to one layout: its sizes and everything placed by hand on it.
local OF_LAYOUT = { "barScale", "statsScale", "mapSize", "questWidth", "questObjectives", "compassSize", "textSize", "ratio", "framePos", "panelPos", "writPos" }
local LIMITS = { barScale = { 0.8, 2 }, statsScale = { 0.6, 1.4 }, mapSize = { 240, 700, 10 }, questWidth = { 280, 600, 10 }, textSize = { 0.5, 2 } }

local function DetectLayout()
    local width, height = GuiRoot:GetDimensions()
    if not width or height <= 0 then return "32:9" end
    local shape = width / height
    if shape >= 2.95 then return "32:9" elseif shape >= 2.05 then return "21:9" end
    return height >= 1260 and "16:9-1440" or "16:9-1080"
end

-- Automatic also fits a layout to a screen of another height; a chosen one only ever shrinks.
local function UseLayout(choice, asBefore)
    local name = LAYOUTS[choice] and choice or DetectLayout()
    local spec, width, height = LAYOUTS[name], GuiRoot:GetDimensions()
    local fit = zo_clamp(height / spec.height, 0.6, LAYOUTS[choice] and 1 or 1.5)
    if asBefore or zo_abs(fit - 1) < 0.04 then fit = 1 end
    -- A narrower layout on a wider screen stays together in the middle.
    local inset = width / height > spec.shape * 1.04 and choice ~= "auto" and zo_round((width - height * spec.shape) / 2) or 0
    BlackmoonHerald.layout = { name = name, spec = spec, fit = fit, inset = inset, frames = spec.frames }
    return fit == 1 and name or string.format("%s@%.2f", name, fit)
end

local function CopyOf(value)
    if type(value) ~= "table" then return value end
    local copy = {}
    for k, v in pairs(value) do copy[k] = CopyOf(v) end
    return copy
end

local function ReadSet(sv)
    local set = {}
    for _, key in ipairs(OF_LAYOUT) do set[key] = CopyOf(sv[key]) end
    return set
end

local function FirstSet(layout)
    local set = {}
    for key, value in pairs(layout.spec.sizes) do
        local limit = LIMITS[key]
        if limit then
            value = value * layout.fit
            value = limit[3] and zo_round(value / limit[3]) * limit[3] or zo_round(value * 20) / 20
            value = zo_clamp(value, limit[1], limit[2])
        end
        set[key] = value
    end
    return set
end

local function WriteSet(sv, set)
    for _, key in ipairs(OF_LAYOUT) do sv[key] = CopyOf(set[key]) end
end

-- sv.layout: what was chosen ("auto" or a layout). sv.layoutNow: whose sizes and places are in
-- use. The others wait in sv.layouts. Someone who had this addon before the layouts existed
-- keeps everything as it was until they choose.
function BlackmoonHerald.InitLayout(sv)
    if not sv.layout then
        if sv.stock then sv.layout, sv.layoutNow, sv.layoutAsBefore = "32:9", "32:9", true else sv.layout = "auto" end
    end
    local key = UseLayout(sv.layout, sv.layoutAsBefore)
    if sv.layoutNow ~= key then
        sv.layouts = sv.layouts or {}
        if sv.layoutNow then sv.layouts[sv.layoutNow] = ReadSet(sv) end
        WriteSet(sv, sv.layouts[key] or FirstSet(BlackmoonHerald.layout))
        sv.layoutNow = key
    end
end

function BlackmoonHerald.LayoutName(choice)
    if choice == "auto" then return "Automatic" end
    return LAYOUTS[choice] and LAYOUTS[choice].name or "?"
end

-- The first value of a setting on this layout, for the reset buttons.
function BlackmoonHerald.FirstValue(key)
    if LIMITS[key] or LAYOUTS["32:9"].sizes[key] ~= nil then return FirstSet(BlackmoonHerald.layout)[key] end
    return BlackmoonHerald.DEFAULTS[key]
end

local function CanReload()
    if not IsUnitInCombat("player") then return true end
    d("Blackmoon Herald: not during a fight. Nothing was changed, please try again after it.")
end

-- The change itself happens while the interface loads again.
function BlackmoonHerald.SetLayout(choice)
    local sv = BlackmoonHerald.sv
    if choice ~= "auto" and not LAYOUTS[choice] then return end
    if choice == sv.layout then return BlackmoonHerald.Print(string.format("Blackmoon Herald: the screen layout is already %s.", BlackmoonHerald.LayoutName(choice))) end
    if not CanReload() then return end
    sv.layoutUndo = { choice = sv.layout, now = sv.layoutNow, set = ReadSet(sv), asBefore = sv.layoutAsBefore }
    sv.layout, sv.layoutAsBefore = choice, nil
    ReloadUI()
end

function BlackmoonHerald.ResetLayout()
    local sv = BlackmoonHerald.sv
    if not CanReload() then return end
    sv.layoutUndo = { choice = sv.layout, now = sv.layoutNow, set = ReadSet(sv), asBefore = sv.layoutAsBefore }
    WriteSet(sv, FirstSet(BlackmoonHerald.layout))
    ReloadUI()
end

function BlackmoonHerald.UndoLayout()
    local sv, back = BlackmoonHerald.sv, BlackmoonHerald.sv.layoutUndo
    if not back then return BlackmoonHerald.Print("Blackmoon Herald: there is no layout change to take back.") end
    if not CanReload() then return end
    sv.layouts = sv.layouts or {}
    if back.now ~= sv.layoutNow then sv.layouts[sv.layoutNow] = ReadSet(sv) end
    WriteSet(sv, back.set)
    sv.layout, sv.layoutNow, sv.layoutAsBefore, sv.layoutUndo = back.choice, back.now, back.asBefore, nil
    ReloadUI()
end

-- The bar for dragging things: "Drag to move" and a Reset button. The same everywhere.
BlackmoonHerald.GRIP_WIDTH, BlackmoonHerald.GRIP_HEIGHT = 190, 22
function BlackmoonHerald.DressGrip(grip, name, onReset)
    local WM, width, height, button = WINDOW_MANAGER, BlackmoonHerald.GRIP_WIDTH, BlackmoonHerald.GRIP_HEIGHT, 58
    grip:SetDimensions(width, height)
    local function Box(suffix, x, w, dark)
        local box = WM:CreateControl(name .. suffix, grip, CT_BACKDROP)
        box:SetDimensions(w, height)
        box:SetAnchor(TOPLEFT, grip, TOPLEFT, x, 0)
        box:SetCenterColor(dark[1], dark[2], dark[3], 0.94)
        box:SetEdgeTexture("", 1, 1, 1)
        box:SetEdgeColor(0.55, 0.4, 0.2, 1)
        box:SetMouseEnabled(false)
        box:SetDrawLayer(DL_OVERLAY)
        local label = WM:CreateControl(name .. suffix .. "Text", box, CT_LABEL)
        label:SetFont("$(BOLD_FONT)|15|soft-shadow-thin")
        label:SetColor(0.93, 0.79, 0.5, 1)
        label:SetAnchor(CENTER, box, CENTER, 0, 0)
        label:SetMouseEnabled(false)
        label:SetDrawLayer(DL_OVERLAY)
        label:SetDrawLevel(2)
        return box, label
    end
    local move, moveText = Box("Move", 0, width - button - 3, { 0.05, 0.043, 0.036 })
    moveText:SetText("Drag to move")
    local reset, resetText = Box("Reset", width - button, button, { 0.13, 0.095, 0.055 })
    resetText:SetText("Reset")
    reset:SetMouseEnabled(true)
    reset:SetHandler("OnMouseEnter", function() reset:SetEdgeColor(1, 0.9, 0.6, 1) resetText:SetColor(1, 0.95, 0.8, 1) end)
    reset:SetHandler("OnMouseExit", function() reset:SetEdgeColor(0.55, 0.4, 0.2, 1) resetText:SetColor(0.93, 0.79, 0.5, 1) end)
    reset:SetHandler("OnMouseUp", function(_, mouse, inside)
        if inside and mouse == MOUSE_BUTTON_INDEX_LEFT then onReset() end
    end)
    grip:SetHandler("OnMouseEnter", function() move:SetEdgeColor(1, 0.9, 0.6, 1) end)
    grip:SetHandler("OnMouseExit", function() move:SetEdgeColor(0.55, 0.4, 0.2, 1) end)
    return grip
end

-- Changes in these bags only. The game takes one bag for each registration, so each has a name of its own.
function BlackmoonHerald.HearBags(name, func, ...)
    for i = 1, select("#", ...) do
        local own = i == 1 and name or name .. "Bag" .. i
        EVENT_MANAGER:RegisterForEvent(own, EVENT_INVENTORY_SINGLE_SLOT_UPDATE, func)
        EVENT_MANAGER:AddFilterForEvent(own, EVENT_INVENTORY_SINGLE_SLOT_UPDATE, REGISTER_FILTER_BAG_ID, (select(i, ...)))
    end
end

-- Elements that are not always attached to the HUD scene. Missing names are skipped.
local EXTRA = {
    "ZO_HUDTrackers", "ZO_FocusedQuestTrackerPanel", "ZO_SmallGroupAnchorFrame",
    "ZO_LargeGroupAnchorFrame1", "ZO_LargeGroupAnchorFrame2", "ZO_LargeGroupAnchorFrame3",
    "ZO_LootHistoryControl_Keyboard", "ZO_LootHistoryControl_Gamepad", "ZO_AlertTextNotification", "ZO_AlertTextNotificationGamepad", "ZO_PlayerProgress",
    "ZO_HUDInfamyMeter", "ZO_HUDTelvarMeter",
    "ZO_HUDEquipmentStatus", "ZO_ActivityTracker", "ZO_ZoneStoryTracker",
}
local NEVER_MOVE = { ZO_ChatWindow = true, ZO_GamepadTextChat = true, ZO_PerformanceMeters = true }
-- Recorded for fine-tuning only.
local WATCH = {
    "ZO_ChatWindow", "ZO_PerformanceMeters",
    "ZO_CompassFrame", "ZO_ActionBar1", "ZO_PlayerAttributeHealth",
    "ZO_PlayerAttributeMagicka", "ZO_PlayerAttributeStamina",
    "ZO_TargetUnitFramereticleover",
}

local function CollectControls()
    local list, seen = {}, {}
    local function add(control)
        if control and control ~= GuiRoot and not seen[control] and control.GetAnchor
            and not NEVER_MOVE[control:GetName() or ""] then
            seen[control] = true
            list[#list + 1] = control
        end
    end
    for _, sceneName in ipairs({ "hud", "hudui" }) do
        local scene = SCENE_MANAGER:GetScene(sceneName)
        for _, fragment in pairs(scene and scene.fragments or {}) do
            if type(fragment) == "table" then add(fragment.control) end
        end
    end
    for _, name in ipairs(EXTRA) do add(_G[name]) end
    return list
end

local function ReadAnchors(control)
    local anchors = {}
    for i = 0, 1 do
        local valid, point, relTo, relPoint, x, y, constrains = control:GetAnchor(i)
        if valid then
            anchors[#anchors + 1] = { point, relTo, relPoint, x, y, constrains }
        end
    end
    return anchors
end

-- Horizontal placement only, so a height change does not count as a move.
local function Signature(control)
    local parts = {}
    for _, a in ipairs(ReadAnchors(control)) do
        parts[#parts + 1] = string.format("%d:%d:%.0f", a[1], a[3], a[4])
    end
    return table.concat(parts, "|")
end

local function IsAtStockPosition(control)
    local name, signature = control:GetName() or "", Signature(control)
    -- Our own frames and Lui Extended's keep their own positions.
    if name == "" or name:find("^LUIE") or name:find("^Lui") or name:find("^BlackmoonHerald") then return false end
    -- The game keeps re-stacking the small trackers under each other, so their
    -- anchors change without the player touching them.
    -- Under our quest list they already are where they belong.
    if BlackmoonHerald.trackersUnderQuests and name:find("Tracker") then return false end
    if name:find("Tracker") and name ~= "ZO_FocusedQuestTrackerPanel" then return true end
    -- Gamepad mode has places of its own for the same pieces.
    local key = BlackmoonHerald.IsPad() and name .. "@pad" or name
    if not sv.stock[key] then sv.stock[key] = signature end
    return sv.stock[key] == signature
end

-- True when target is itself moved, or hangs off something that is moved.
local function Follows(target, moving, depth)
    if not target or target == GuiRoot or depth > 8 then return false end
    if moving[target] then return true end
    for _, a in ipairs(ReadAnchors(target)) do
        if Follows(a[2] or target:GetParent(), moving, depth + 1) then return true end
    end
    return false
end

local function Describe(control)
    return string.format("%s x=%.0f y=%.0f w=%.0f h=%.0f", control:GetName() or "?",
        control:GetLeft() or -1, control:GetTop() or -1,
        control:GetWidth() or -1, control:GetHeight() or -1)
end

local function HudIsShown()
    return SCENE_MANAGER:IsShowing("hud") or SCENE_MANAGER:IsShowing("hudui")
end

-- When the game re-stacks a tracker we moved, it can keep our offset while hanging
-- it on another moved tracker, which would slide it twice. Take ours back out.
local shifted = {}
local function UndoDoubleShift()
    for control, record in pairs(shifted) do
        local anchors = ReadAnchors(control)
        local a = anchors[1]
        if a and a[2] ~= record.relTo then
            shifted[control] = nil
            if a[2] and a[2] ~= GuiRoot and zo_abs(a[4] - record.x) < 1 then
                a[4] = a[4] - record.dx
                control:ClearAnchors()
                for _, b in ipairs(anchors) do
                    control:SetAnchor(b[1], b[2], b[3], b[4], b[5], b[6])
                end
            end
        end
    end
end

local function Apply()
    if not (sv and sv.enabled) or not HudIsShown() then return end
    local screenW, screenH = GuiRoot:GetDimensions()
    if screenH <= 0 or screenW / screenH < MIN_SCREEN_RATIO then return end
    local margin = (screenW - screenH * sv.ratio) / 2
    if margin <= 0 then return end

    UndoDoubleShift()
    local controls, moving, settled = CollectControls(), {}, {}
    for _, control in ipairs(controls) do
        local left, right = control:GetLeft(), control:GetRight()
        if left and right then
            local centre = (left + right) / 2
            local dx
            if centre >= 0 and centre < margin then
                dx = margin
            elseif centre <= screenW and centre > screenW - margin then
                dx = -margin
            end
            if dx then
                if IsAtStockPosition(control) then
                    moving[control] = dx
                    settled[control] = true
                else
                    settled[control] = true -- placed by the player: leave it, and what hangs on it
                end
            end
        end
    end

    -- Read everything before changing anything.
    local plan = {}
    for control, dx in pairs(moving) do
        local anchors, needed = ReadAnchors(control), false
        for _, a in ipairs(anchors) do
            if not Follows(a[2] or control:GetParent(), settled, 0) then
                a[4] = a[4] + dx
                needed = true
            end
        end
        if needed then
            plan[#plan + 1] = { control, anchors }
            shifted[control] = { relTo = anchors[1][2], x = anchors[1][4], dx = dx }
        end
    end
    for _, item in ipairs(plan) do
        local control, before = item[1], Describe(item[1])
        control:ClearAnchors()
        for _, a in ipairs(item[2]) do
            control:SetAnchor(a[1], a[2], a[3], a[4], a[5], a[6])
        end
        sv.moved[control:GetName() or "?"] = before
    end
end

local function Report()
    local w, h = GuiRoot:GetDimensions()
    sv.screen = string.format("%.0fx%.0f scale=%.3f", w, h, GetUIGlobalScale and GetUIGlobalScale() or 0)
    sv.elements = {}
    for _, control in ipairs(CollectControls()) do
        sv.elements[#sv.elements + 1] = Describe(control)
    end
    for _, name in ipairs(WATCH) do
        if _G[name] then sv.elements[#sv.elements + 1] = Describe(_G[name]) end
    end
end

local ApplyCompass -- defined below

-- Buffs and debuffs both under the bars, in horizontal rows. Lui Extended hangs
-- buffs below its frames and debuffs above them, with no setting for it, so the
-- debuff row is re-hung under the last row of buffs whenever that row count changes.
local ROW_GAP = 4
local debuffOffsets = {}
local function PlaceDebuffs(buffs, debuffs)
    if not (buffs and debuffs and buffs.icons and debuffs.iconHolder) then return end
    local top, lowest = buffs:GetTop(), nil
    for _, icon in ipairs(buffs.icons) do
        if not icon:IsControlHidden() then
            local bottom = icon:GetBottom()
            if bottom and (not lowest or bottom > lowest) then lowest = bottom end
        end
    end
    local offset = 0
    if top and lowest then offset = zo_clamp(zo_round(lowest - top) + ROW_GAP, 0, 400) end
    local valid, _, relTo = debuffs:GetAnchor(0)
    if debuffOffsets[debuffs] ~= offset or not valid or relTo ~= buffs then
        debuffOffsets[debuffs] = offset
        debuffs:ClearAnchors()
        debuffs:SetAnchor(TOP, buffs, TOP, 0, offset)
    end
    debuffs.iconHolder:SetChildFlexWrap(FLEX_WRAP_WRAP) -- extra rows go down, not up into the buffs
end

local function PlaceAllDebuffs()
    local scb = LUIE and LUIE.SpellCastBuffs
    if not (sv and sv.enabled and scb and scb.SV and scb.SV.lockPositionToUnitFrames and scb.BuffContainers) then return end
    local c = scb.BuffContainers
    PlaceDebuffs(c.player1, c.player2)
    PlaceDebuffs(c.target1, c.target2)
end

-- Runs several times a second, so an unexpected Lui Extended change must stop it
-- quietly instead of filling the screen with errors.
local function UpdateDebuffRows()
    local ok, message = pcall(PlaceAllDebuffs)
    if not ok then
        sv.debuffError = tostring(message)
        EVENT_MANAGER:UnregisterForUpdate(NAME .. "Debuffs")
    end
end

-- Both fps and latency boxes sit just above the chat: Lui Extended's on the left,
-- the game's own on the right. Each is placed only while it is still where the game
-- or our first layout had put it, so dragging it elsewhere sticks.
local CHAT_GAP = 12
local function PlaceMetersByChat()
    if not (sv and sv.enabled and ZO_ChatWindow) then return end
    local left, right, top = ZO_ChatWindow:GetLeft(), ZO_ChatWindow:GetRight(), ZO_ChatWindow:GetTop()
    if not (left and right and top) or left < 0 or top < 100 then return end -- chat is minimised or not laid out
    local gap = sv.chat and BlackmoonHerald.CHAT_TOP_ROOM or CHAT_GAP

    local meter = ZO_PerformanceMeters
    if meter and Signature(meter) == string.format("%d:%d:-20", BOTTOMLEFT, BOTTOMLEFT) then
        meter:ClearAnchors()
        meter:SetAnchor(BOTTOMRIGHT, GuiRoot, TOPLEFT, right, top - gap)
    end

    local panel = LUIE and LUIE.InfoPanel
    local position = panel and panel.SV and panel.SV.position
    if not (position and panel.ApplyPanelPosition) then return end
    -- Also where our layout or an earlier run had put it, with or without the chat frame.
    local ours = position[1] == 3662 and position[2] == 44 or position[1] == 170 and position[2] == 1103
    for _, room in ipairs({ CHAT_GAP, BlackmoonHerald.CHAT_TOP_ROOM or CHAT_GAP }) do
        if zo_abs(position[1] - left - 170) < 3 and zo_abs(position[2] - (top - room - 25)) < 3 then ours = true end
    end
    if ours and zo_abs(position[2] - (top - gap - 25)) >= 1 then
        panel.SV.position = { left + 170, top - gap - 25 }
        panel.ApplyPanelPosition()
    end
end

local pending = false
local function ApplySoon()
    if pending then return end
    pending = true
    zo_callLater(function()
        pending = false
        Apply()
        PlaceMetersByChat()
        ApplyCompass()
        zo_callLater(ApplyCompass, 1500) -- textures load a moment after they are created
        zo_callLater(function() if HudIsShown() then Report() end end, 500)
    end, 300)
end

-- Ouroboros compass: painted artwork behind the game's own compass. The pins and
-- the control that holds them are not touched, so quest, skyshard, lorebook and
-- other addon pins keep working.
local MEDIA = NAME .. "/media/"
local HALF_WIDTH, HEIGHT, CENTRE_SHIFT = 466.1, 117.65, -9 -- the ring's middle is 10 below the middle of the picture: this puts it on the letters
local MEDALLION_REACH = 51 -- from the middle of the bar to the medallion's lower tip
local compassParts

local function MakeHalf(suffix, file, point)
    local t = WINDOW_MANAGER:CreateControl(NAME .. "Compass" .. suffix, ZO_CompassFrame, CT_TEXTURE)
    t:SetTexture(MEDIA .. file)
    BlackmoonHerald.Tone(t, file)
    t:SetTextureCoords(0, 832 / 1024, 0, 210 / 256)
    t:SetDimensions(HALF_WIDTH * sv.compassSize, HEIGHT * sv.compassSize)
    t:SetAnchor(point, ZO_CompassFrame, CENTER, 0, CENTRE_SHIFT * sv.compassSize)
    t:SetDrawLayer(DL_BACKGROUND)
    return t
end

-- Only these named pieces. The compass itself also lives inside this frame, so hiding
-- "every texture in it" would hide quest, skyshard and lorebook pins too.
local STOCK_COMPASS_ART = {
    "ZO_CompassFrameLeft", "ZO_CompassFrameRight", "ZO_CompassFrameCenter",
    "ZO_CompassFrameCenterTopMungeOverlay", "ZO_CompassFrameCenterBottomMungeOverlay",
}
local function HideStockCompassArt()
    for _, name in ipairs(STOCK_COMPASS_ART) do
        if _G[name] then _G[name]:SetColor(0, 0, 0, 0) end
    end
end

-- Everything on the compass grows and shrinks with the one size of the compass. At 100% a symbol
-- close by is a little larger than the game's own, which fills the bar; one far away stays nearly as large.
local FRAME_HEIGHT, NEAR, FAR = 39, 1.05, 0.86
local NAME_SIZE = 25
local TOP_GAP = 4 -- the medallion stays this far below the edge of the screen
local function SymbolScale() return sv.compassSize * NEAR end
function BlackmoonHerald.SymbolScale() return sv.compass and SymbolScale() or 1 end

-- The size is set by the compass's real width, the way the game itself fits it to the
-- screen (400 to 800), and never by SetScale: HarvestMap's detection reads the distance to a
-- node from the scale of its pin.
local function SizeCompass()
    ZO_CompassFrame:SetWidth(zo_clamp(GuiRoot:GetWidth() * 0.35, 400, 800) * sv.compassSize)
    ZO_CompassFrame:SetHeight(FRAME_HEIGHT * sv.compassSize)
    -- Back to where the game or the player put it, then down only if the medallion would be cut off.
    local element = COMPASS_FRAME and COMPASS_FRAME[BlackmoonHerald.IsPad() and "gamepadHUDElement" or "keyboardHUDElement"]
    if element and element.RevertOffsetModifications then element:RevertOffsetModifications() end
    local ok, point, target, targetPoint, x, y = ZO_CompassFrame:GetAnchor(0)
    local _, middle = ZO_CompassFrame:GetCenter()
    local missing = TOP_GAP - (middle + (CENTRE_SHIFT - HEIGHT / 2) * sv.compassSize)
    if ok and missing > 0 then
        ZO_CompassFrame:ClearAnchors()
        ZO_CompassFrame:SetAnchor(point, target, targetPoint, x, y + missing)
    end
end

-- Symbols: every kind of the game's own gets our near and far scale (the game's answer about its
-- own is not to be trusted: it says 0 for the near one of a quest), except the
-- invisible ones of crafting nodes, which HarvestMap measures. Our own marks (Pins.lua) ask for
-- the size themselves; those another addon draws through CustomCompassPins get it right after.
local pinScales, addonPins
local function SizeSymbols()
    local container, f = COMPASS and COMPASS.container, SymbolScale()
    if container and container.GetScaleDropoffBehavior and MAP_PIN_TYPE_HARVEST_NODE then
        if not pinScales then
            pinScales = {}
            for kind = 0, MAP_PIN_TYPE_MAX_VALUE or 400 do
                if kind ~= MAP_PIN_TYPE_HARVEST_NODE then
                    local ok, near, far, nearAt, farAt = pcall(container.GetScaleDropoffBehavior, container, kind)
                    if ok and near and farAt then pinScales[kind] = { near, far, nearAt, farAt } end
                end
            end
        end
        for kind, was in pairs(pinScales) do
            pcall(container.SetScaleDropoffBehavior, container, kind, f, f * FAR, was[3], was[4])
        end
    end
    local manager = COMPASS_PINS and COMPASS_PINS.pinManager
    if manager and manager.UpdateSinglePin and not addonPins then
        addonPins = true
        SecurePostHook(manager, "UpdateSinglePin", function(self, data)
            local pin = data and data.pinKey and self:GetActiveObject(data.pinKey)
            if not pin or pin:IsHidden() then return end
            local width, height = pin:GetDimensions()
            local scale = SymbolScale()
            if pin.heraldScale == scale and zo_abs(width - pin.heraldWidth) < 0.01 then return end
            pin.heraldScale, pin.heraldWidth = scale, width * scale
            pin:SetDimensions(width * scale, height * scale)
        end)
    end
end

-- A font of the game in our size. "size" is for a compass at 100%.
local function SizeFont(label, font, size)
    if not (label and font and font.GetFontInfo) then return end
    local face = font:GetFontInfo()
    if face then label:SetFont(string.format("%s|%d|soft-shadow-thick", face, zo_max(10, zo_round(size * sv.compassSize)))) end
end

-- The boss's health bar takes the place of the compass in the same frame.
local function SizeBossBar()
    if not ZO_BossBarHealth then return end
    local f = sv.compassSize
    for _, name in ipairs({ "BarLeft", "BarRight" }) do
        local bar = _G["ZO_BossBarHealth" .. name]
        if bar then bar:SetHeight(23 * f) end
    end
    for _, name in ipairs({ "Left", "Right" }) do
        local bracket = _G["ZO_BossBarBracket" .. name]
        if bracket then bracket:SetDimensions(64 * f, 64 * f) end
    end
    SizeFont(ZO_BossBarHealthText, ZoFontWinH3, 20)
end

local function StyleCardinals()
    local container = COMPASS and COMPASS.container
    if not (container and container.SetCardinalDirection and CARDINAL_DIRECTION_NORTH) then return end
    for _, c in ipairs({
        { SI_COMPASS_NORTH_ABBREVIATION, CARDINAL_DIRECTION_NORTH },
        { SI_COMPASS_EAST_ABBREVIATION, CARDINAL_DIRECTION_EAST },
        { SI_COMPASS_SOUTH_ABBREVIATION, CARDINAL_DIRECTION_SOUTH },
        { SI_COMPASS_WEST_ABBREVIATION, CARDINAL_DIRECTION_WEST },
    }) do
        pcall(container.SetCardinalDirection, container, GetString(c[1]), string.format("$(ANTIQUE_FONT)|%d|soft-shadow-thick", zo_round(30 * sv.compassSize)), c[2])
    end
end

-- The game writes the name of what you are facing, and new quest areas, above the compass,
-- where the medallion now is: both go below it. Set again each time, because the game puts
-- them back when it changes its style.
local function ClearPinLabel()
    if not COMPASS then return end
    for _, control in ipairs({ COMPASS.centerOverPinLabel or false, COMPASS.areaOverride or false }) do
        if control then
            control:ClearAnchors()
            control:SetAnchor(TOP, ZO_CompassFrame, CENTER, 0, MEDALLION_REACH * sv.compassSize + 2)
            if control == COMPASS.areaOverride then control:SetHeight(NAME_SIZE * 1.4 * sv.compassSize) end
        end
    end
    SizeFont(COMPASS.centerOverPinLabel, ZoFontHeader2, NAME_SIZE)
    SizeFont(COMPASS.areaOverrideLabel, ZoFontHeader2, NAME_SIZE)
end

-- For a report: how large the marks on the compass really are.
local function NoteSymbols()
    local container = COMPASS and COMPASS.container
    if not (container and container.GetNumChildren) then return end
    local was, seen = pinScales and MAP_PIN_TYPE_ASSISTED_QUEST_CONDITION and pinScales[MAP_PIN_TYPE_ASSISTED_QUEST_CONDITION], {}
    for i = 1, container:GetNumChildren() do
        local pin = container:GetChild(i)
        if #seen < 6 and pin and not pin:IsControlHidden() then
            seen[#seen + 1] = string.format("%.0fx%.0f at %.2f", pin:GetWidth(), pin:GetHeight(), pin:GetScale())
        end
    end
    sv.compassLook = string.format("size %.2f, game %s, %s", sv.compassSize, was and table.concat(was, " ") or "?", table.concat(seen, "; "))
end

function ApplyCompass()
    if not (sv and sv.compass and ZO_CompassFrame) then return end
    if not compassParts then
        compassParts = {
            MakeHalf("Left", "ouro_left.dds", RIGHT),
            MakeHalf("Right", "ouro_right.dds", LEFT),
        }
        StyleCardinals()
        -- The game puts its own size and place back when a boss bar comes or the screen changes.
        if COMPASS_FRAME and SecurePostHook then
            local function Again() if sv.compass then SizeCompass() SizeBossBar() HideStockCompassArt() end end
            for _, name in ipairs({ "ApplyStyle", "UpdateWidth" }) do
                if COMPASS_FRAME[name] then SecurePostHook(COMPASS_FRAME, name, Again) end
            end
        end
        -- Letters and names get the look of the other mode when it changes.
        if COMPASS and COMPASS.OnGamepadPreferredModeChanged and SecurePostHook then
            SecurePostHook(COMPASS, "OnGamepadPreferredModeChanged", function()
                if sv.compass then StyleCardinals() ClearPinLabel() end
            end)
        end
    end
    SizeCompass()
    SizeSymbols()
    SizeBossBar()
    HideStockCompassArt()
    ClearPinLabel()
    zo_callLater(function() pcall(NoteSymbols) end, 5000)
    if compassParts[1].GetTextureFileDimensions then
        local w, h = compassParts[1]:GetTextureFileDimensions()
        sv.compassTexture = string.format("%sx%s", tostring(w), tostring(h))
    end
end

-- Keybindings are kept per character by the game. These copy them through our
-- account-wide saved data, by action name because positions can shift between addons.
local UNBOUND = KEY_INVALID or 0
local MAX_KEY_PASSES = 4
local loadingKeys = false

local function ReadKeys()
    local keys, slots = {}, GetMaxBindingsPerAction()
    for layer = 1, GetNumActionLayers() do
        local _, categories = GetActionLayerInfo(layer)
        for category = 1, categories do
            local _, actions = GetActionLayerCategoryInfo(layer, category)
            for action = 1, actions do
                local name, rebindable = GetActionInfo(layer, category, action)
                if rebindable and name and name ~= "" then
                    local entry = {}
                    for slot = 1, slots do
                        entry[slot] = table.concat({ GetActionBindingInfo(layer, category, action, slot) }, ",")
                    end
                    keys[name] = entry
                end
            end
        end
    end
    return keys
end

local function KeyParts(text)
    local parts = {}
    for number in text:gmatch("%d+") do parts[#parts + 1] = tonumber(number) end
    for i = 1, 5 do parts[i] = parts[i] or UNBOUND end
    return parts
end

-- Returns the slots that differ from the wanted keys, and how many saved actions
-- do not exist here (their addon is off on this character).
local function KeyDifferences(wanted)
    local current, list, missing = ReadKeys(), {}, 0
    for name, entry in pairs(wanted) do
        if current[name] then
            for slot, text in pairs(entry) do
                if current[name][slot] and current[name][slot] ~= text then
                    list[#list + 1] = { name = name, slot = slot, wanted = KeyParts(text), bound = KeyParts(current[name][slot])[1] ~= UNBOUND }
                end
            end
        else
            missing = missing + 1
        end
    end
    return list, missing
end

local function CallKeyFunction(functionName, ...)
    if IsProtectedFunction(functionName) then return CallSecureProtected(functionName, ...) end
    _G[functionName](...)
end

-- Clears every slot that is wrong first, so a key never clashes with its old use,
-- then binds, then looks again: the game may drop a key when another one takes it.
local function LoadKeys(wanted, pass)
    if IsUnitInCombat("player") then
        loadingKeys = false
        BlackmoonHerald.Print("Blackmoon Herald: the game does not allow this in combat. Type the command again once you are out of combat.")
        return
    end
    local list, missing = KeyDifferences(wanted)
    if #list == 0 or pass > MAX_KEY_PASSES then
        loadingKeys = false
        if #list == 0 then
            BlackmoonHerald.Print("Blackmoon Herald: done, all keybindings on this character match the saved ones.")
        else
            BlackmoonHerald.Print(string.format("Blackmoon Herald: %d keybindings could not be set, for example %s.", #list, list[1].name))
        end
        if missing > 0 then
            BlackmoonHerald.Print(string.format("Blackmoon Herald: %d saved actions belong to addons that are off on this character.", missing))
        end
        sv.keysReport = string.format("pass %d, wrong %d, missing %d", pass, #list, missing)
        return
    end
    for _, item in ipairs(list) do
        if item.bound then
            local layer, category, action = GetActionIndicesFromName(item.name)
            if layer then CallKeyFunction("UnbindKeyFromAction", layer, category, action, item.slot) end
        end
    end
    for _, item in ipairs(list) do
        if item.wanted[1] ~= UNBOUND then
            local layer, category, action = GetActionIndicesFromName(item.name)
            if layer then CallKeyFunction("BindKeyToAction", layer, category, action, item.slot, unpack(item.wanted, 1, 5)) end
        end
    end
    zo_callLater(function() LoadKeys(wanted, pass + 1) end, 1000)
end

local function OnKeysCommand(value)
    if loadingKeys then return end
    if value == "save" then
        sv.keys, sv.keysFrom = ReadKeys(), GetUnitName("player")
        local count = 0
        for _, entry in pairs(sv.keys) do
            for _, text in pairs(entry) do
                if KeyParts(text)[1] ~= UNBOUND then count = count + 1 end
            end
        end
        BlackmoonHerald.Print(string.format("Blackmoon Herald: saved %d keybindings from %s. On another character, type /herald keys load", count, sv.keysFrom))
    elseif value == "load" and sv.keys then
        sv.keysBefore = sv.keysBefore or {}
        local name = GetUnitName("player")
        sv.keysBefore[name] = sv.keysBefore[name] or ReadKeys() -- keep the oldest
        loadingKeys = true
        BlackmoonHerald.Print(string.format("Blackmoon Herald: copying the keybindings of %s...", sv.keysFrom or "?"))
        LoadKeys(sv.keys, 1)
    elseif value == "undo" and sv.keysBefore and sv.keysBefore[GetUnitName("player")] then
        loadingKeys = true
        LoadKeys(sv.keysBefore[GetUnitName("player")], 1)
    elseif value == "load" then
        BlackmoonHerald.Print("Blackmoon Herald: nothing saved yet. Type /herald keys save on the character that has your keybindings.")
    elseif value == "undo" then
        BlackmoonHerald.Print("Blackmoon Herald: nothing to undo on this character.")
    end
end

-- Every typed command: the word, what may follow it ("number" for any number), and what it does.
-- The settings window (Settings.lua) runs these too, and its page of commands explains them.
local H = BlackmoonHerald
local function Turn(key, what)
    sv[key] = not sv[key]
    BlackmoonHerald.Print(string.format("Blackmoon Herald: %s %s", what, sv[key] and "on." or "off."))
end

local COMMANDS = {
    { "frames", run = function() H.OnFramesCommand("") end },
    { "frames", "reset", run = function() H.OnFramesCommand("reset") end },
    { "frames", "loot", run = function() Turn("padLoot", "the list of what you get, with a controller, is") end },
    { "frames", "dragons", run = function() H.OnFramesCommand("dragons") end },
    { "frames", "off", run = function() H.OnFramesCommand("off") end },
    { "frames", "on", run = function() H.OnFramesCommand("on") end },
    { "stats", "number", run = function(value) H.OnStatsCommand(value) end },
    { "flash", run = function() H.OnFlashCommand() end },
    { "text", run = function() H.OnTextCommand() end },
    { "text", "number", run = function(value) H.OnTextCommand(value) end },
    { "mine", run = function()
        sv.ownEffects = not sv.ownEffects
        BlackmoonHerald.Print("Blackmoon Herald: your own effects on the target " .. (sv.ownEffects and "come first and are larger." or "stand among the others."))
    end },
    { "warnings", run = function() H.OnWarningsCommand() end },
    { "recharge", run = function() if H.OnRechargeCommand then H.OnRechargeCommand() end end },
    { "repair", run = function() if H.OnRepairCommand then H.OnRepairCommand() end end },
    { "poison", run = function() if H.OnPoisonCommand then H.OnPoisonCommand() end end },
    { "poison", "refill", run = function() if H.OnPoisonRefillCommand then H.OnPoisonRefillCommand() end end },
    { "icons", run = function() H.OnIconsCommand() end },
    { "reminders", run = function()
        sv.reminders = not sv.reminders
        BlackmoonHerald.Print("Blackmoon Herald: reminders are " .. (sv.reminders and "on, once for each thing." or "off."))
    end },
    { "junk", run = function() H.OnJunkCommand() end },
    { "junk", "sell", run = function() Turn("junkSell", "selling the trash in your junk at merchants is") end },
    { "sets", run = function() Turn("setSign", "the sign for set pieces missing in your collection is") end },
    { "sets", "mark", run = function() Turn("setMark", "the mark at set pieces missing in your collection is") end },
    { "effects", run = function() Turn("buffTracker", "the major effects beside the skill bar are") end },
    { "effects", "minor", run = function() Turn("buffMinor", "the minor effects beside the skill bar are") end },
    { "group", run = function() H.OnGroupCommand() end },
    { "group", "low", run = function() Turn("groupLow", "the red pulse of a group member low on health is") end },
    { "today", run = function() Turn("todayOn", "the list of what is left today is") H.RefreshToday() end },
    { "morphs", run = function() H.sv.morphHelp = not H.sv.morphHelp end },
    { "advisor", run = function() if H.OnAdvisorCommand then H.OnAdvisorCommand() end end },
    { "advisor", "open", run = function() if H.ShowAdvisor then zo_callLater(H.ShowAdvisor, 300) end end },
    { "progress", run = function() H.OnProgressCommand() end },
    { "materials", run = function() H.ToggleMaterials(300) end },
    { "potions", run = function() H.TogglePotions(300) end },
    { "writs", run = function() H.OnWritsCommand("writs") end },
    { "writs", "bank", run = function() H.OnWritsCommand("writBank") end },
    { "writs", "quests", run = function() H.OnWritsCommand("writQuests") end },
    { "craft", "enchanting", run = function() H.OnCraftCommand("enchanting") end },
    { "craft", "cooking", run = function() H.OnCraftCommand("cooking") end },
    { "craft", "alchemy", run = function() H.OnCraftCommand("alchemy") end },
    { "craft", "blacksmithing", run = function() H.OnCraftCommand("blacksmithing") end },
    { "craft", "clothing", run = function() H.OnCraftCommand("clothing") end },
    { "craft", "woodworking", run = function() H.OnCraftCommand("woodworking") end },
    { "craft", "jewelry", run = function() H.OnCraftCommand("jewelry") end },
    { "writs", "boxes", run = function() H.OnWritsCommand("writBoxes") end },
    { "delves", run = function() H.OnProgressCommand() end },
    { "skyshards", run = function() H.OnProgressCommand() end },
    { "skyshards", "check", run = function() H.CheckShards() end },
    { "lorebooks", run = function() H.OnProgressCommand() end },
    { "bar", run = function() H.OnBarCommand("") end },
    { "bar", "number", run = function(value) H.OnBarCommand(value) end },
    { "ultimate", run = function()
        sv.ultimateReady = not sv.ultimateReady
        BlackmoonHerald.Print("Blackmoon Herald: the glow of a ready ultimate is " .. (sv.ultimateReady and "on." or "off."))
    end },
    { "dragons", run = function() H.OnDragonsCommand() end },
    { "potion", run = function()
        sv.potion = not sv.potion
        BlackmoonHerald.Print("Blackmoon Herald: the potion countdown is " .. (sv.potion and "on." or "off."))
    end },
    { "xp", run = function() H.OnExperienceCommand() end },
    { "xp", "level", run = function() H.OnLevelCommand() end },
    { "xp", "numbers", run = function()
        sv.xpText = not sv.xpText
        BlackmoonHerald.Print("Blackmoon Herald: experience numbers at every kill are " .. (sv.xpText and "on." or "off."))
    end },
    { "map", run = function() H.OnMapCommand() end },
    { "clock", run = function() sv.clock = not sv.clock BlackmoonHerald.Reload() end },
    { "bosses", run = function() H.OnBossesCommand() end },
    { "places", run = function() H.OnPlacesCommand("placesOn") end },
    { "places", "done", run = function() H.OnPlacesCommand("placesDone") end },
    { "places", "compass", run = function() H.OnPlacesCommand("placesCompass") end },
    { "places", "details", run = function() H.OnPlacesCommand("placesInfo") end },
    { "shape", run = function() H.OnShapeCommand() end },
    { "shape", "round", run = function() H.OnShapeCommand("round") end },
    { "shape", "square", run = function() H.OnShapeCommand("square") end },
    { "map", "coordinates", run = function() H.OnMapPart("mapCoords") end },
    { "map", "place", run = function() H.OnMapPart("mapPlace") end },
    { "map", "title", run = function() H.OnMapTitleCommand() end },
    { "map", "colours", run = function() H.OnMapPart("groupColours") end },
    { "map", "finds", run = function() H.OnMapPart("mapFinds") end },
    { "map", "chests", run = function() H.OnMapPart("mapChests") end },
    { "map", "frame", run = function() H.OnMapFrameCommand() end },
    { "map", "number", run = function(value) H.OnMapCommand(value) end },
    { "zoom", "number", run = function(value) H.OnZoomCommand(value) end },
    { "quests", run = function() H.OnQuestsCommand() end },
    { "quests", "number", run = function(value) H.OnQuestsCommand(value) end },
    { "objectives", "number", run = function(value)
        sv.questObjectives = zo_round(zo_clamp(tonumber(value), 1, 5))
        H.RefreshQuests()
    end },
    { "events", run = function()
        sv.events = not sv.events
        H.RefreshQuests()
    end },
    { "compass", run = function() sv.compass = not sv.compass BlackmoonHerald.Reload() end },
    { "compass", "number", run = function(value)
        sv.compass, sv.compassSize = true, zo_clamp(tonumber(value), 0.5, 1.5)
        BlackmoonHerald.Reload()
    end },
    { "tone", "number", run = function(value) H.OnToneCommand(value) end },
    { "chat", run = function() H.OnChatCommand() end },
    { "chat", "fade", run = function() H.OnChatFadeCommand() end },
    { "info", run = function() H.OnInfoCommand() end },
    { "say", run = function() H.OnMessagesCommand() end },
    { "say", "tab", run = function() H.OnProgressTabCommand() end },
    { "say", "pad", run = function() H.OnPadLinesCommand() end },
    { "say", "loot", run = function(kind) H.OnMessagesCommand(kind) end },
    { "say", "gold", run = function(kind) H.OnMessagesCommand(kind) end },
    { "say", "group", run = function(kind) H.OnMessagesCommand(kind) end },
    { "say", "level", run = function(kind) H.OnMessagesCommand(kind) end },
    { "say", "quests", run = function(kind) H.OnMessagesCommand(kind) end },
    { "say", "learned", run = function(kind) H.OnMessagesCommand(kind) end },
    { "say", "companion", run = function(kind) H.OnMessagesCommand(kind) end },
    { "say", "partyloot", run = function(kind) H.OnMessagesCommand(kind) end },
    { "say", "exp", run = function(kind) H.OnMessagesCommand(kind) end },
    { "companion", "rapport", run = function() Turn("companionRapport", "the rapport of your companion is") end },
    { "companion", "experience", run = function() Turn("companionXp", "the experience of your companion is") end },
    { "companion", "dislikes", run = function() Turn("companionDislikes", "the line before something your companion dislikes is") end },
    { "companion", "quiet", run = function() Turn("companionXpQuiet", "hiding the game's messages about companion experience is") end },
    { "companion", "items", run = function() Turn("companionItems", "the sign for companion items is") end },
    { "companion", "gear", run = function() Turn("companionGear", "the sign for better companion gear is") end },
    { "companion", "call", run = function() Turn("companionCall", "the reminder to call your companion back is") end },
    { "windows", run = function() H.OnWindowsCommand("") end },
    { "windows", "frame", run = function() H.OnWindowFramesCommand() end },
    { "windows", "inside", run = function() H.OnWindowInsideCommand() end },
    { "windows", "close", run = function() Turn("windowClose", "the X at the top right of windows is") end },
    { "windows", "exit", run = function() Turn("padClose", "the line about the button that closes everything, with a controller, is") end },
    { "windows", "reset", run = function() H.OnWindowsCommand("reset") end },
    { "windows", "trader", run = function() Turn("traderSearch", "\"Start search\" at guild traders, with a controller, is") end },
    { "keys", "save", run = OnKeysCommand },
    { "keys", "load", run = OnKeysCommand },
    { "keys", "undo", run = OnKeysCommand },
    { "champion", run = function() H.OnChampionCommand() end },
    { "champion", "stamina", run = function() H.OnChampionCommand("stamina") end },
    { "champion", "magicka", run = function() H.OnChampionCommand("magicka") end },
    { "champion", "health", run = function() H.OnChampionCommand("health") end },
    { "champion", "ok", run = function() H.OnChampionCommand("ok") end },
    { "screen", "auto", run = function() H.SetLayout("auto") end },
    { "screen", "32", run = function() H.SetLayout("32:9") end },
    { "screen", "21", run = function() H.SetLayout("21:9") end },
    { "screen", "1440", run = function() H.SetLayout("16:9-1440") end },
    { "screen", "1080", run = function() H.SetLayout("16:9-1080") end },
    { "screen", "undo", run = function() H.UndoLayout() end },
    { "off", run = function() sv.enabled = false BlackmoonHerald.Reload() end },
    { "on", run = function() sv.enabled = true BlackmoonHerald.Reload() end },
    { "width", "number", run = function(value)
        sv.ratio = zo_clamp(tonumber(value), 1.3, 3.5)
        BlackmoonHerald.Reload()
    end },
    { "lui", "back", run = function() H.OnLuiBack() end },
    { "lui", "off", run = function() H.OnLuiOff() end },
    { "lui", run = function()
        if not LUIE then BlackmoonHerald.Print("Blackmoon Herald: Lui Extended is not installed or not ticked. This addon does not need it.") elseif sv.own then BlackmoonHerald.Print("Blackmoon Herald: Lui Extended is not used any more. /herald lui back brings it back.") else BlackmoonHerald.Print("Blackmoon Herald: Lui Extended shows the frames and bars. /herald lui off brings ours back.") end
    end },
    { "settings", run = function() H.ToggleSettings(300) end },
    { "help", run = function() H.ToggleSettings(300) end },
    { "commands", run = function() H.ToggleHelp() end },
    { "report", run = function() H.ToggleReport(300) end },
}
H.COMMANDS, H.DEFAULTS = COMMANDS, DEFAULTS

local function OnSlash(text)
    local cmd, value = zo_strlower(text or ""):match("^%s*(%S*)%s*(%S*)")
    if cmd == "" then cmd = "settings" end
    if value == "" then value = nil end
    for _, entry in ipairs(COMMANDS) do
        if type(entry) == "table" and entry[1] == cmd and (entry[2] == value or entry[2] == "number" and value and tonumber(value)) then
            entry.run(value)
            return
        end
    end
    BlackmoonHerald.Print("Blackmoon Herald: I don't know that command. /herald commands shows them all.")
end
H.Run = OnSlash

EVENT_MANAGER:RegisterForEvent(NAME, EVENT_ADD_ON_LOADED, function(_, addonName)
    if addonName ~= NAME then return end
    EVENT_MANAGER:UnregisterForEvent(NAME, EVENT_ADD_ON_LOADED)
    -- Without HDR the pictures are shown as bright as they are. A value that was chosen stays.
    if not (IsSystemUsingHDR and IsSystemUsingHDR()) then DEFAULTS.tone = 1 end
    sv = ZO_SavedVars:NewAccountWide("BlackmoonHerald_SV", 1, nil, DEFAULTS)
    BlackmoonHerald.sv = sv
    BlackmoonHerald.InitLayout(sv)
    if BlackmoonHerald.InitRetire then BlackmoonHerald.InitRetire() end
    if sv.own then
        BlackmoonHerald.InitFrames()
        BlackmoonHerald.InitCombatText()
        BlackmoonHerald.InitInfo()
        BlackmoonHerald.InitWarnings()
        if BlackmoonHerald.InitMorphs then
            local ok, message = pcall(BlackmoonHerald.InitMorphs)
            if not ok then sv.morphError = tostring(message) end
        end
        if BlackmoonHerald.InitAdvisor then
            local ok, message = pcall(BlackmoonHerald.InitAdvisor)
            if not ok then sv.advisorError = tostring(message) end
        end
        if BlackmoonHerald.InitCompanion then BlackmoonHerald.InitCompanion() end -- a new file: not there before a full restart of the game
    end
    BlackmoonHerald.QuietGameExperience()
    BlackmoonHerald.InitSettings()
    local ok, message = pcall(BlackmoonHerald.InitMinimap)
    if not ok then sv.mapError = tostring(message) end
    ok, message = pcall(BlackmoonHerald.InitQuests)
    if not ok then sv.questError = tostring(message) end
    ok, message = pcall(BlackmoonHerald.InitUpkeep or function() end)
    if not ok then sv.upkeepError = tostring(message) end
    if BlackmoonHerald.InitSkillBar then BlackmoonHerald.InitSkillBar() end
    if BlackmoonHerald.InitWindows then BlackmoonHerald.InitWindows() end
    BlackmoonHerald.InitWindowFrames()
    if BlackmoonHerald.InitWays then BlackmoonHerald.InitWays() end
    if BlackmoonHerald.InitChat then BlackmoonHerald.InitChat() end
    sv.moved = {}
    sv.stock = sv.stock or {}
    SLASH_COMMANDS["/uwhud"], SLASH_COMMANDS["/herald"] = OnSlash, OnSlash
    for _, sceneName in ipairs({ "hud", "hudui" }) do
        local scene = SCENE_MANAGER:GetScene(sceneName)
        if scene then
            scene:RegisterCallback("StateChange", function(_, newState)
                if newState == SCENE_SHOWN then ApplySoon() end
            end)
        end
    end
    EVENT_MANAGER:RegisterForEvent(NAME .. "GameSettings", EVENT_PLAYER_ACTIVATED, function()
        pcall(BlackmoonHerald.GiveBackGameSettings)
    end)
    EVENT_MANAGER:RegisterForUpdate(NAME .. "Debuffs", 200, UpdateDebuffRows)
    for _, event in ipairs({ EVENT_PLAYER_ACTIVATED, EVENT_SCREEN_RESIZED, EVENT_GROUP_MEMBER_JOINED }) do
        EVENT_MANAGER:RegisterForEvent(NAME, event, ApplySoon)
    end
    BlackmoonHerald.OnSwitch("core", function()
        shifted = {} -- the game has put everything at the places of this mode
        if compassParts then
            StyleCardinals()
            ApplyCompass()
        end
        ApplySoon()
    end)
end)
