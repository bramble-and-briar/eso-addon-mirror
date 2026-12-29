-- The alert stack (T.Alert): the alerts of every Fury addon in one place, the newest on top at full
-- size, up to three lines, each with its addon's icon and name.

local L = LibFury

local ALERT_ID = "LibFuryAlerts"
local ALERT_W, ALERT_H, ALERT_FADE_MS = 760, 170, 250
local ALERT_LOOK = {
    { text = 40, who = 22, icon = 32, h = 50, alpha = 1 },
    { text = 30, who = 18, icon = 26, h = 40, alpha = 0.92 },
    { text = 24, who = 16, icon = 22, h = 34, alpha = 0.8 },
}
local ALERT_NOTE_W, ALERT_NOTE_FONT = 520, 20
local alertStack, alertRows = {}, {}
local alertBox, alertWash, alertHud
local alertTicking, alertMoving = false, false

local function AlertBuild(T)
    if alertBox then return end
    alertWash = WINDOW_MANAGER:CreateTopLevelWindow(ALERT_ID .. "Wash")
    alertWash:SetAnchorFill(GuiRoot)
    alertWash:SetMouseEnabled(false)
    alertWash:SetDrawTier(DT_HIGH)
    alertWash:SetHidden(true)
    alertWash.tint = WINDOW_MANAGER:CreateControl(ALERT_ID .. "WashTint", alertWash, CT_TEXTURE)
    alertWash.tint:SetAnchorFill(alertWash)
    alertWash.tint:SetDrawLayer(DL_BACKGROUND)

    local box = WINDOW_MANAGER:CreateTopLevelWindow(ALERT_ID)
    box:SetDimensions(ALERT_W, ALERT_H)
    box:SetDrawTier(DT_HIGH)
    box:SetDrawLevel(2)
    box:SetMouseEnabled(false)
    box:SetMovable(false)
    box:SetClampedToScreen(true)
    box:SetHidden(true)
    local pos = L.sv and L.sv.alertPos
    if pos then
        box:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, pos[1], pos[2])
    else
        -- the top line's middle where every addon's alert was: screen center, 160 up
        box:SetAnchor(TOP, GuiRoot, CENTER, 0, -160 - ALERT_LOOK[1].h / 2)
    end
    box:SetHandler("OnMoveStop", function(self)
        if L.sv then L.sv.alertPos = { self:GetLeft(), self:GetTop() } end
    end)
    alertBox = box
    alertHud = T.Hud(ALERT_ID, box)
    box.hint = WINDOW_MANAGER:CreateControl(ALERT_ID .. "Hint", box, CT_LABEL)
    box.hint:SetFont(T.Font(L.FONT_18))
    T.Paint(box.hint, T.SUB)
    box.hint:SetText(GetString(SI_LIBFURY_ALERTS_HERE))
    box.hint:SetAnchor(CENTER, box, CENTER, 0, 0)
    box.hint:SetHidden(true)

    for i, look in ipairs(ALERT_LOOK) do
        local name = ALERT_ID .. "Row" .. i
        local row = WINDOW_MANAGER:CreateControl(name, box, CT_CONTROL)
        row:SetHidden(true)
        -- a dark band behind the line, fading out at both ends
        local function Half(key, leftAlpha, rightAlpha)
            local t = WINDOW_MANAGER:CreateControl(name .. key, row, CT_TEXTURE)
            t:SetDrawLayer(DL_BACKGROUND)
            t:SetColor(1, 1, 1, 1)
            t:SetVertexColors(VERTEX_POINTS_TOPLEFT, 0, 0, 0, leftAlpha)
            t:SetVertexColors(VERTEX_POINTS_BOTTOMLEFT, 0, 0, 0, leftAlpha)
            t:SetVertexColors(VERTEX_POINTS_TOPRIGHT, 0, 0, 0, rightAlpha)
            t:SetVertexColors(VERTEX_POINTS_BOTTOMRIGHT, 0, 0, 0, rightAlpha)
            return t
        end
        local left = Half("Left", 0, 0.55)
        left:SetAnchor(TOPLEFT, row, TOPLEFT, -90, 2)
        left:SetAnchor(BOTTOMRIGHT, row, BOTTOM, 0, -2)
        local right = Half("Right", 0.55, 0)
        right:SetAnchor(TOPLEFT, row, TOP, 0, 2)
        right:SetAnchor(BOTTOMRIGHT, row, BOTTOMRIGHT, 90, -2)
        local icon = WINDOW_MANAGER:CreateControl(name .. "Icon", row, CT_TEXTURE)
        icon:SetDimensions(look.icon, look.icon)
        icon:SetAnchor(LEFT, row, LEFT, 0, 0)
        local who = WINDOW_MANAGER:CreateControl(name .. "Who", row, CT_LABEL)
        who:SetAnchor(LEFT, icon, RIGHT, 8, 0)
        local text = WINDOW_MANAGER:CreateControl(name .. "Text", row, CT_LABEL)
        text:SetAnchor(LEFT, who, RIGHT, 12, 0)
        local sub
        if i == 1 then
            -- the newest line keeps its smaller second line, centered under it
            sub = WINDOW_MANAGER:CreateControl(name .. "Sub", row, CT_LABEL)
            sub:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
            sub:SetAnchor(TOP, row, BOTTOM, 0, 2)
        end
        -- A note's text, smaller and wrapped, in place of the big line
        local note = WINDOW_MANAGER:CreateControl(name .. "Note", row, CT_LABEL)
        note:SetAnchor(LEFT, who, RIGHT, 12, 0)
        note:SetWidth(ALERT_NOTE_W)
        note:SetMaxLineCount(3)
        note:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
        note:SetHidden(true)
        alertRows[i] = { row = row, icon = icon, who = who, text = text, sub = sub, note = note }
    end
end

local function AlertRender()
    local y = 0
    for i = 1, #ALERT_LOOK do
        local r, entry, look = alertRows[i], alertStack[i], ALERT_LOOK[i]
        r.row:SetHidden(entry == nil)
        if entry then
            local T = entry.T
            r.icon:SetTexture(entry.glyph)
            T.Paint(r.icon, T.VIOLET)
            r.who:SetFont(T.Font("$(ANTIQUE_FONT)|" .. look.who .. "|outline"))
            T.Paint(r.who, T.SUB)
            r.who:SetText(entry.who)
            r.text:SetFont(i == 1 and T.FONT_ALERT or T.Font("$(ANTIQUE_FONT)|" .. look.text .. "|outline"))
            T.Paint(r.text, entry.level == "bad" and T.BAD or entry.level == "warn" and T.WARN
                or entry.level == "good" and T.GOOD or T.TEXT)
            r.text:SetText(entry.text)
            r.text:SetHidden(entry.small == true)
            r.note:SetHidden(entry.small ~= true)
            local wide, high = r.text:GetTextWidth(), look.h
            if entry.small then
                -- a note: one smaller size in every row, wrapped, up to three lines
                r.note:SetFont(T.Font("$(ANTIQUE_FONT)|" .. ALERT_NOTE_FONT .. "|outline"))
                T.Paint(r.note, entry.level == "bad" and T.BAD or entry.level == "warn" and T.WARN
                    or entry.level == "good" and T.GOOD or T.TEXT)
                r.note:SetText(entry.text)
                wide, high = r.note:GetTextWidth(), zo_max(look.h, r.note:GetTextHeight() + 10)
            end
            r.row:SetDimensions(look.icon + 8 + r.who:GetTextWidth() + 12 + wide, high)
            r.row:ClearAnchors()
            r.row:SetAnchor(TOP, alertBox, TOP, 0, y)
            y = y + high
            local has = r.sub and type(entry.sub) == "string" and entry.sub ~= ""
            if r.sub then r.sub:SetHidden(not has) end
            if has then
                r.sub:SetFont(T.FONT_FLOAT)
                T.Paint(r.sub, T.SUB)
                r.sub:SetText(entry.sub)
                y = y + r.sub:GetTextHeight() + 6
            end
        end
    end
    local top = alertStack[1]
    if top and top.wash then
        top.T.Paint(alertWash.tint, top.T.VIOLET)
        alertWash.tint:SetAlpha(0.18)
    end
end

local function AlertTick()
    local now = GetGameTimeMilliseconds()
    local gone = false
    for i = #alertStack, 1, -1 do
        if now >= alertStack[i].ends + ALERT_FADE_MS then
            table.remove(alertStack, i)
            gone = true
        end
    end
    if gone then AlertRender() end
    for i = 1, #alertStack do
        local entry = alertStack[i]
        local fade = now < entry.ends and 1 or zo_max(0, 1 - (now - entry.ends) / ALERT_FADE_MS)
        alertRows[i].row:SetAlpha(ALERT_LOOK[i].alpha * fade)
        if i == 1 then
            alertWash:SetHidden(not entry.wash)
            alertWash:SetAlpha(fade)
        end
    end
    if #alertStack == 0 then
        EVENT_MANAGER:UnregisterForUpdate(ALERT_ID)
        alertTicking = false
        alertWash:SetHidden(true)
        if not alertMoving then alertBox:SetHidden(true) end
    end
end

-- Move my windows: the stack's place shows as a framed box you can drag.
local function AlertMove(on)
    if not alertBox then
        if not on or not L.themes[1] then return end
        AlertBuild(L.themes[1])
    end
    alertMoving = on == true
    alertHud.Set(alertMoving, alertMoving)
    alertBox.hint:SetHidden(not alertMoving or #alertStack > 0)
    alertBox:SetMouseEnabled(alertMoving)
    alertBox:SetMovable(alertMoving)
    alertBox:SetHidden(not alertMoving and #alertStack == 0)
end

-- who = the addon's short name, glyph = its icon; the rest as T.Alert got it.
-- Small = true makes it a note (T.Note): smaller wrapped text, no screen tint.
function L:PushAlert(T, who, glyph, text, level, ms, sub, tint, small)
    AlertBuild(T)
    -- its place joins Move my windows once any addon has alerted on this PC
    L:AddMover(ALERT_ID, AlertMove)
    if L.sv then L.sv.alertSeen = true end
    for i = #alertStack, 1, -1 do
        if alertStack[i].T == T then table.remove(alertStack, i) end
    end
    table.insert(alertStack, 1, {
        T = T, who = who or "", glyph = glyph or "EsoUI/Art/MainMenu/menuBar_collections_up.dds",
        text = text or "", level = level, sub = sub,
        ends = GetGameTimeMilliseconds() + (ms or 900),
        -- in combat the screen tint is left off, so the fight stays clear, unless `tint` asks for it
        wash = small ~= true and (tint == true or not IsUnitInCombat("player")),
        small = small == true,
    })
    while #alertStack > #ALERT_LOOK do table.remove(alertStack) end
    AlertRender()
    alertBox.hint:SetHidden(true)
    alertBox:SetHidden(false)
    if not alertTicking then
        alertTicking = true
        EVENT_MANAGER:RegisterForUpdate(ALERT_ID, 50, AlertTick)
    end
    AlertTick()
end

L.inner.ALERT_ID, L.inner.AlertMove = ALERT_ID, AlertMove
