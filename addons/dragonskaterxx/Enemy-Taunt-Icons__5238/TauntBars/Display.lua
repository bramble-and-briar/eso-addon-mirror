--[[
  The bar at the crosshair and the list. (The rings over the enemies' heads: Ring.lua)
]]
local TB = TauntBars
local D = {}
TB.Display = D

local WM = WINDOW_MANAGER
local floor, max, min = math.floor, math.max, math.min

local world, list
local rows = {}

--------------------------------------------------------------------------------
-- one bar: background, fill, tank name on the left, seconds on the right
--------------------------------------------------------------------------------
local function Font(size) return string.format("$(BOLD_FONT)|%d|soft-shadow-thick", size) end

local function CreateBar(parent, withName)
    local b = { root = WM:CreateControl(nil, parent, CT_CONTROL) }
    b.back = WM:CreateControl(nil, b.root, CT_BACKDROP)
    b.back:SetAnchorFill(b.root)
    b.back:SetEdgeTexture("", 1, 1, 1)
    b.fill = WM:CreateControl(nil, b.root, CT_STATUSBAR)
    b.fill:SetAnchor(TOPLEFT, b.root, TOPLEFT, 1, 1)
    b.fill:SetAnchor(BOTTOMRIGHT, b.root, BOTTOMRIGHT, -1, -1)
    b.fill:SetMinMax(0, 1)
    b.who = WM:CreateControl(nil, b.root, CT_LABEL)
    b.time = WM:CreateControl(nil, b.root, CT_LABEL)
    b.time:SetAnchor(RIGHT, b.root, RIGHT, -4, 0)
    b.time:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
    b.who:SetAnchor(LEFT, b.root, LEFT, 4, 0)
    b.who:SetAnchor(RIGHT, b.time, LEFT, -3, 0)
    for _, l in ipairs({ b.who, b.time }) do
        l:SetMaxLineCount(1)
        l:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
        l:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    end
    if withName then
        b.name = WM:CreateControl(nil, b.root, CT_LABEL)
        b.name:SetAnchor(BOTTOMLEFT, b.root, TOPLEFT, 1, 0)
        b.name:SetAnchor(BOTTOMRIGHT, b.root, TOPRIGHT, 0, 0)
        b.name:SetMaxLineCount(1)
        b.name:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
        b.name:SetFont(Font(14))
    else
        b.icon = WM:CreateControl(nil, b.root, CT_TEXTURE)
        b.icon:SetAnchor(RIGHT, b.root, LEFT, -2, 0)
        b.icon:SetHidden(true)
    end
    b.root:SetMouseEnabled(false)
    b.root:SetHidden(true)
    return b
end

local function SizeBar(b, w, h)
    w, h = floor(w + 0.5), floor(h + 0.5)
    if b.w == w and b.h == h then return end
    b.w, b.h = w, h
    b.root:SetDimensions(w, h)
    if b.icon then b.icon:SetDimensions(floor(h * 1.35), floor(h * 1.35)) end
    local size = TB.Clamp(floor(h * 0.95), 9, 26)
    if b.font ~= size then
        b.font = size
        b.who:SetFont(Font(size))
        b.time:SetFont(Font(size))
    end
end

local function SetText(label, text)
    if label.tbText ~= text then
        label.tbText = text
        label:SetText(text)
    end
end

local function PaintBar(b, u, now)
    local sv = TB.sv
    local left = u.lostAt and 0 or max(0, u.finish - now)
    local c = TB.ColorOf(u)
    local icon = b.icon and sv.showMarker and u.marker or nil
    if b.icon and b.iconOf ~= icon then -- the same sign as over the enemy's head: tells stacked bars apart
        b.iconOf = icon
        b.icon:SetHidden(not icon)
        if icon then b.icon:SetTexture(TB.Pins.IconFile(icon)) end
    end
    local active = left > 0
    if b.active ~= active then
        b.active = active
        b.back:SetCenterColor(active and 0 or 0.35, 0, 0, 0.65)
        b.who:SetColor(1, active and 1 or 0.3, active and 1 or 0.25, 1)
    end
    b.fill:SetValue(u.duration and left / u.duration or 0)
    if left > 0 then
        b.fill:SetColor(c[1], c[2], c[3], 0.9)
        SetText(b.who, sv.showWho and TB.WhoText(u) or "")
        SetText(b.time, sv.showTime and (left < sv.warnAt and string.format("%.1f", left) or tostring(math.ceil(left))) or "")
        if left < sv.warnAt then
            local k = left / sv.warnAt                          -- yellow, then red
            b.back:SetEdgeColor(1, 0.15 + 0.75 * k, 0.1, 1)
            b.time:SetColor(1, 0.35 + 0.6 * k, 0.25, 1)
        else
            b.back:SetEdgeColor(0, 0, 0, 0.9)
            b.time:SetColor(1, 1, 1, 1)
        end
    else
        local pulse = 0.65 + 0.35 * math.sin(now * 8)
        SetText(b.who, u.immune and "TAUNT IMMUNE" or "NO TAUNT")
        SetText(b.time, u.immune and tostring(math.ceil(u.immune - now)) or "")
        b.back:SetEdgeColor(1, 0.15, 0.1, pulse)
    end
end

-- is there anything to show for this enemy?
local function Shown(u, now)
    if not u.marker and TB.Markers.TooSmall(u.rank) then return false end -- (setting: left out on purpose)
    if not u.lostAt then return true end
    if now - u.lostAt < 0.4 then return false end -- another tank taking over, or the enemy just died
    return now - u.lostAt < TB.sv.lostShow
end
D.Wanted = Shown

--------------------------------------------------------------------------------
-- the bar at the crosshair, every frame: the enemy I look at is taunted but has no ring; or it has one and
-- another tank has the taunt, then this bar tells the name
--------------------------------------------------------------------------------
function D.Frame(now)
    local sv, t = TB.sv, TB.Markers.target
    local cross = D.cross
    if sv.crosshairBar and t and TB.Taunts.units[t.id] == t and now - TB.Markers.targetAt < 0.25
        and (t.who ~= "me" or not TB.Ring.IsDrawn(t)) and Shown(t, now) then
        if not cross then
            cross = CreateBar(world)
            D.cross = cross
            cross.root:SetAnchor(BOTTOM, GuiRoot, CENTER, 0, -70)
        end
        SizeBar(cross, sv.width, sv.height)
        PaintBar(cross, t, now)
        if cross.alpha ~= sv.opacity then
            cross.alpha = sv.opacity
            cross.root:SetAlpha(sv.opacity)
        end
        if not cross.on then cross.root:SetHidden(false) end
        cross.on = true
    elseif cross and cross.on then
        cross.on = false
        cross.root:SetHidden(true)
    end
end

--------------------------------------------------------------------------------
-- the list, ten times a second
--------------------------------------------------------------------------------
local ROW, GAP = 18, 19
local entries = {}
local function ByFinish(a, b)
    if a.finish ~= b.finish then return a.finish < b.finish end
    return tostring(a.id) < tostring(b.id)
end

function D.List(now)
    local sv = TB.sv
    local n = 0
    local unlocked = D.unlocked
    if unlocked or (sv.list ~= "off" and not world:IsHidden()) then
        for _, u in pairs(TB.Taunts.units) do
            local ring = TB.Ring.IsDrawn(u)
            -- gone before its time and nowhere to be seen: dead, not loose
            local dead = u.early and not ring
            if Shown(u, now) and not dead and (sv.list == "always" or unlocked or not ring) then
                n = n + 1
                entries[n] = u
            end
        end
    end
    for i = n + 1, #entries do entries[i] = nil end
    if n > 1 then table.sort(entries, ByFinish) end
    local previous = D.listed or 0
    n = min(n, 12)
    for i = 1, n do
        local r, u = rows[i], entries[i]
        if not r then
            r = CreateBar(list, true)
            rows[i] = r
            r.root:SetAnchor(TOPLEFT, list, TOPLEFT, 0, i * GAP + (i - 1) * ROW)
        end
        SizeBar(r, sv.listWidth, ROW)
        PaintBar(r, u, now)
        SetText(r.name, (u.marker and "|t18:18:" .. TB.Pins.IconFile(u.marker) .. "|t " or "") .. (u.name ~= "" and u.name or "Enemy out of range"))
        if i > previous then r.root:SetHidden(false) end
    end
    for i = n + 1, previous do rows[i].root:SetHidden(true) end
    D.listed = n
    if not unlocked and (n == 0) ~= (previous == 0) then list:SetHidden(n == 0) end
end

function D.HideAll()
    for i = 1, D.listed or 0 do rows[i].root:SetHidden(true) end
    for i = 1, #entries do entries[i] = nil end
    if D.cross then D.cross.on = false; D.cross.root:SetHidden(true) end
    D.listed = 0
    list:SetHidden(not D.unlocked)
end

function D.PlaceList()
    list:ClearAnchors()
    list:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, TB.sv.listX, TB.sv.listY)
    list:SetDimensions(TB.sv.listWidth, 120)
end

-- settings: show the list's frame so it can be dragged
function D.Unlock(on)
    D.unlocked = on or nil
    list:SetMouseEnabled(on)
    list:SetMovable(on)
    D.frame:SetHidden(not on)
    list:SetHidden(not on and (D.listed or 0) == 0)
    if on then TB.Wake() end
end

function D.Init()
    world = WM:CreateTopLevelWindow("TauntBars_World")
    world:SetAnchorFill(GuiRoot)
    world:SetMouseEnabled(false)
    world:SetDrawLayer(DL_BACKGROUND)
    world:SetDrawTier(DT_LOW)

    list = WM:CreateTopLevelWindow("TauntBars_List")
    list:SetClampedToScreen(true)
    list:SetMouseEnabled(false)
    list:SetHidden(true)
    list:SetHandler("OnMoveStop", function()
        TB.sv.listX, TB.sv.listY = list:GetLeft(), list:GetTop()
    end)
    D.frame = WM:CreateControl(nil, list, CT_BACKDROP)
    D.frame:SetAnchorFill(list)
    D.frame:SetCenterColor(0.1, 0.4, 0.6, 0.35)
    D.frame:SetEdgeTexture("", 1, 1, 1)
    D.frame:SetEdgeColor(0.4, 0.8, 1, 0.8)
    D.frame:SetHidden(true)
    D.PlaceList()

    -- only while playing: not over menus, the map, or dialogs
    -- (the list follows "world", see D.List)
    local fragment = ZO_SimpleSceneFragment:New(world)
    HUD_SCENE:AddFragment(fragment)
    HUD_UI_SCENE:AddFragment(fragment)
end
