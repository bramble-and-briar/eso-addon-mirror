local PS = PixelSquad
local EM = EVENT_MANAGER

PS.preview = false
PS.previewCount = 4
local rows, list, shownCount = {}, {}, 0
local window, header

function PS.Snap(value)
    local scale = GetUIGlobalScale()
    return zo_round(value * scale) / scale
end

-- One art pixel in UI units.
local function PixelSize()
    local scale = GetUIGlobalScale()
    if not PS.sv.snapSize then return PS.sv.size, scale end
    return zo_max(1, zo_round(PS.sv.size * scale)) / scale, scale
end

-- "x ULTS READY!" above the first row.
local function HeaderHeight(sv)
    return sv.showReady and zo_ceil(10 * sv.readyScale) + 5 or 0
end

local function RefreshHeader(sv)
    local ready = PS.readyCount or 0
    local show = sv.showReady and ready >= sv.readyFrom
    header:SetHidden(not show)
    if not show then return end
    local text = sv.readyText
    if ready == 1 then text = text:gsub("ULTS", "ULT"):gsub("Ults", "Ult"):gsub("ults", "ult") end
    -- Only an x standing on its own is the number, so words like "max" are safe.
    text = (" " .. text .. " "):gsub("(%A)[xX](%A)", "%1" .. ready .. "%2", 1):sub(2, -2)
    header:SetText(text)
end

local function ColumnGap(sv) return sv.compact and 4 or 10 end

local function Arrange(count)
    local sv = PS.sv
    local px = PixelSize()
    local width, height = PS.Row.Metrics(sv, px)
    local top = HeaderHeight(sv)
    for i = 1, count do
        local row = rows[i]
        if not row then
            row = PS.Row:New(window)
            rows[i] = row
        end
        if row.layout ~= PS.layoutId then
            row.layout = PS.layoutId
            local column = zo_floor((i - 1) / sv.perColumn)
            row:Layout(sv, px, column * (width + ColumnGap(sv)), top + ((i - 1) % sv.perColumn) * height)
            row:Paint(sv)
        end
        row:SetHidden(false)
    end
    for i = count + 1, #rows do rows[i]:SetHidden(true) end
    local columns = zo_ceil(zo_max(count, 1) / sv.perColumn)
    local total = columns * (width + ColumnGap(sv)) - ColumnGap(sv)
    window:SetDimensions(total * px, (top + zo_max(1, zo_min(count, sv.perColumn)) * height) * px)
    window:SetAlpha(sv.opacity / 100)
    header:SetColors(sv.colors.readyCount, sv.colors.textOutline)
    local align = sv.readyAlign
    header:Place(px, sv.readyScale, align == "left" and 4 or align == "right" and total - 4 or zo_floor(total / 2), 2,
        align == "left" and LEFT or align == "right" and RIGHT or CENTER, total - 8)
end

local function PlaceWindow()
    local _, scale = PixelSize()
    window:ClearAnchors()
    window:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, zo_round(PS.sv.x * scale) / scale, zo_round(PS.sv.y * scale) / scale)
    window:SetMovable(not PS.sv.locked)
    window:SetMouseEnabled(not PS.sv.locked)
end

local function Tick()
    local now = GetGameTimeMilliseconds()
    local onScreen = PS.preview or SCENE_MANAGER:IsShowingBaseScene()
    ZO_ClearNumericallyIndexedTable(list)
    local count = 0
    if PS.preview then
        count = PS.ReadPreview(list, now)
    elseif GetGroupSize() > 0 then
        count = PS.ReadGroup(list, now)
    end
    if ZO_UnitFramesGroups then
        local hide = PS.sv.hideGameFrames and not PS.preview and count > 0
        if hide ~= PS.gameFramesHidden and (hide or PS.gameFramesHidden) then
            PS.gameFramesHidden = hide
            ZO_UnitFramesGroups:SetHidden(hide)
        end
    end
    if count ~= shownCount or PS.arrangedId ~= PS.layoutId then
        shownCount, PS.arrangedId = count, PS.layoutId
        Arrange(count)
    end
    window:SetHidden(count == 0 or not onScreen)
    if not window:IsHidden() then
        RefreshHeader(PS.sv)
        for i = 1, count do rows[i]:Refresh(PS.sv, list[i], now) end
    end
end

local function Animate()
    local now, delta = GetGameTimeMilliseconds(), GetFrameDeltaTimeMilliseconds()
    for i = 1, shownCount do rows[i]:Animate(PS.sv, now, delta) end
end

function PS.Rebuild()
    PS.layoutId = (PS.layoutId or 0) + 1
    PlaceWindow()
    Tick()
end

function PS.SetPreview(on)
    PS.preview = on
    window:SetDrawTier(on and DT_HIGH or DT_LOW)
    PS.Rebuild()
end

EM:RegisterForEvent(PS.name, EVENT_ADD_ON_LOADED, function(_, addon)
    if addon ~= PS.name then return end
    EM:UnregisterForEvent(PS.name, EVENT_ADD_ON_LOADED)

    PS.sv = ZO_SavedVars:NewAccountWide("PixelSquadSV", 1, nil, PS.defaults)
    -- Saved before the compact layout existed: move the old default spacing to the new one, once.
    if not PS.sv.compactMoved then
        PS.sv.compactMoved = true
        if PS.sv.rowGap == 6 then PS.sv.rowGap = PS.defaults.rowGap end
    end
    PS.ConnectLibraries()

    window = WINDOW_MANAGER:CreateTopLevelWindow("PixelSquadWindow")
    window:SetClampedToScreen(true)
    window:SetDrawTier(DT_LOW)
    window:SetHidden(true)
    window:SetHandler("OnMoveStop", function()
        PS.sv.x, PS.sv.y = zo_round(window:GetLeft()), zo_round(window:GetTop())
        PlaceWindow()
    end)
    window:SetHandler("OnUpdate", Animate)
    header = PS.Text:New(window, 24)

    PS.BuildSettings()
    PS.Rebuild()

    EM:RegisterForUpdate(PS.name .. "Tick", 100, Tick)
    EM:RegisterForEvent(PS.name, EVENT_ALL_GUI_SCREENS_RESIZED, PS.Rebuild)
    -- Loading screens can reset values, which must not read as a cast.
    EM:RegisterForEvent(PS.name, EVENT_PLAYER_ACTIVATED, function()
        PS.quietUntil = GetGameTimeMilliseconds() + 4000
    end)
    EM:RegisterForEvent(PS.name, EVENT_PLAYER_COMBAT_STATE, function(_, inCombat)
        if inCombat and PS.preview then PS.SetPreview(false) end
    end)
end)
