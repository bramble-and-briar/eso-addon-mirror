BGMeter = BGMeter or {}
local BGMeter = BGMeter

local U = BGMeter.UI._win
local W = U.W
local SEC = U.SEC

local K = BGMeter.Constants
local F = BGMeter.Format
local P = BGMeter.Plot.primitives
local S = BGMeter.Plot.style
local Prefs = BGMeter.Prefs
local Prof = BGMeter.Prof
local Presence = BGMeter.Presence

local BAR_H = 24
local MIN_PLOT = 60
local GUTTER = 132
local FRAME = 3
local DIM = 0.28
local NAME_DIM = 0.45
local VEIL = { 0.03, 0.025, 0.02, 0.72 }
local STEP_MAX = 300
local STEP_MS = 8
local HOVER_MS = 50
local DRAW_NAME = "BGMeterPresenceDraw"
local HOVER_NAME = "BGMeterPresenceHover"

local AXIS_LABEL = { damage = "damage", kills = "kills", assists = "assists", healing = "healing", taken = "taken", objective = "objective" }

SEC.PRESENCE_BAR = BAR_H + 2

local ST = { drawn = 0, total = 0, nrect = 0, steps = 0 }

local function band_alpha(k)
    local hover = ST.hover
    if hover == nil then return K.ALPHA.presence_fill end
    return hover == k and 1 or DIM
end
local ctl = {}
local col_r, col_g, col_b = {}, {}, {}
local tmp_color = { 0, 0, 0 }
local lines, parts = {}, {}
local ROW_ON = { 1, 1, 1, K.ALPHA.row_hover }
local ROW_OFF = { 0, 0, 0, 0 }
local open_for = nil
local REVEAL_MS = 600
local AREA = { emitter = "polygons", border = false, alpha = 1, points = 0, ms = 0, seam = "white", seam_w = 1 }
local poly, poly_n = {}, 0
local seam, seam_at, seam_n = {}, {}, 0
local low, high = {}, {}
local xs, si, su = {}, {}, {}

local function events() return BGMeter.zenimax.events end

local function color_mode(model)
    return Prefs.get("presence_by") or ((model.nb <= 10) and "class" or "team")
end

local function stop_draw()
    if ST.ticking then
        events().unregister_update(DRAW_NAME)
        ST.ticking = false
    end
end

local function release(b)
    stop_draw()
    b.pres_pool:release_all()
    b.pres_line_pool:release_all()
    b.pres_veil_pool:release_all()
    if b.pres_poly_pool then
        b.pres_poly_pool:release_all()
        b.pres_seam_pool:release_all()
        b.pres_shade_pool:release_all()
    end
    poly_n, seam_n = 0, 0
    if b.presCanvas then b.presCanvas:SetHidden(true) end
    for i = 1, #b.presNames do b.presNames[i].hit:SetHidden(true) end
    for i = 1, #b.presNameSeps do b.presNameSeps[i]:SetHidden(true) end
    if b.presNameRule then b.presNameRule:SetHidden(true) end
    b.presCursor:SetHidden(true)
    if b.presCursorShape then b.presCursorShape:SetHidden(true) end
    b.presProg:SetHidden(true)
    ST.model, ST.lay, ST.hover, ST.cardBand, ST.cardCol = nil, nil, nil, nil, nil
    ST.drawn, ST.total, ST.nrect, ST.steps, ST.done = 0, 0, 0, 0, false
    ST.veils = 0
    ST.open = false
end

local function span(lay, c0, c1, pw)
    local x0 = math.floor((c0 - 1) * pw / lay.cols + 0.5)
    local x1 = math.floor(c1 * pw / lay.cols + 0.5)
    return x0, x1 - x0
end

local function place(b, i)
    local lay = ST.lay
    if i <= ST.nrect then
        local R = lay.rects
        local k = R.b[i]
        local x, w = span(lay, R.c0[i], R.c1[i], ST.pw)
        local h = R.y1[i] - R.y0[i]
        local gap = (h >= 2) and 1 or 0
        local r = b.pres_pool:acquire()
        r:ClearAnchors()
        r:SetAnchor(TOPLEFT, b.presPlot, TOPLEFT, x, lay.H - R.y1[i] + gap)
        r:SetDimensions(math.max(1, w), h - gap)
        r:SetColor(col_r[k], col_g[k], col_b[k], 1)
        r:SetAlpha(band_alpha(k))
        r:SetHidden(false)
        ctl[i] = r
        return
    end
    local Ln = lay.lines
    local j = i - ST.nrect
    local x, w = span(lay, Ln.c0[j], Ln.c1[j], ST.pw)
    local r = b.pres_line_pool:acquire()
    r:ClearAnchors()
    r:SetAnchor(TOPLEFT, b.presPlot, TOPLEFT, x, lay.H - Ln.y[j])
    r:SetDimensions(math.max(1, w), 1)
    r:SetColor(1, 1, 1, 0.85)
    r:SetHidden(false)
end

local function draw_tick()
    local b = W.battle
    if not ST.model or ST.done or W.win:IsHidden() or b.presPlot:IsHidden() then
        stop_draw()
        return
    end
    Prof.enter("tl:presence.draw")
    local A = BGMeter.zenimax.api
    local clock = type(A.now_ms) == "function"
    local t0 = clock and A.now_ms() or 0
    local i, made = ST.drawn, 0
    while i < ST.total do
        i = i + 1
        place(b, i)
        made = made + 1
        if made >= STEP_MAX then break end
        if clock and made % 16 == 0 and A.now_ms() - t0 >= STEP_MS then break end
    end
    ST.drawn = i
    ST.steps = ST.steps + 1
    if i >= ST.total then
        ST.done = true
        b.presProg:SetHidden(true)
        stop_draw()
    else
        b.presProg:SetDimensions(math.floor(b.pres:GetWidth() * i / ST.total), 2)
        b.presProg:SetHidden(false)
    end
    Prof.exit("tl:presence.draw")
end

local function start_draw()
    draw_tick()
    if not ST.done and not ST.ticking then
        ST.ticking = true
        events().register_update(DRAW_NAME, 0, draw_tick)
    end
end

local function name_row(b, i)
    local nm = b.presNames[i]
    if not nm then
        local hit = BGMeter.zenimax.ui.create_control(nil, b.presFrame, CT_CONTROL)
        hit:SetMouseEnabled(true)
        nm = { hit = hit }
        nm.chip = P.rect(hit, { 1, 1, 1, 1 })
        nm.chip:SetAnchor(LEFT, hit, LEFT, 2, 0)
        nm.label = P.label(hit, S.FONT.small, K.COLOR.text)
        nm.label:SetAnchor(LEFT, hit, LEFT, 12, 0)
        nm.label:SetAnchor(RIGHT, hit, RIGHT, -2, 0)
        nm.label:SetHeight(14)
        nm.label:SetMaxLineCount(1)
        nm.label:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
        hit:SetHandler("OnMouseEnter", function() W._presence_name_hover(i) end)
        hit:SetHandler("OnMouseExit", function() W._presence_name_hover(nil) end)
        b.presNames[i] = nm
    end
    return nm
end

local function place_names(b)
    if not ST.open then return end
    local model = ST.model
    local nb = model.nb
    local rh = ST.H / nb
    local x = FRAME + ST.pw + 4
    local seps = 0
    local gold, px = K.COLOR.gold, P.pixel()
    local rule = b.presNameRule
    if not rule then
        rule = P.hairline(b.presFrame, { gold[1], gold[2], gold[3], 0.45 })
        b.presNameRule = rule
    end
    rule:ClearAnchors()
    rule:SetAnchor(TOPLEFT, b.presFrame, TOPLEFT, x - 2, 0)
    rule:SetDimensions(px, ST.H + 2 * FRAME)
    rule:SetHidden(false)
    for k = 1, nb do
        local nm = name_row(b, k)
        local band = model.bands[k]
        local y = math.floor((nb - k) * rh + 0.5)
        nm.hit:ClearAnchors()
        nm.hit:SetAnchor(TOPLEFT, b.presFrame, TOPLEFT, x, FRAME + y)
        nm.hit:SetDimensions(GUTTER - 4, math.floor((nb - k + 1) * rh + 0.5) - y)
        nm.chip:SetDimensions(4, math.max(4, math.min(14, math.floor(rh) - 6)))
        nm.chip:SetColor(col_r[k], col_g[k], col_b[k], 1)
        nm.label:SetText(band.isLocal and "you" or band.name)
        if band.isLocal then
            S.color(nm.label, K.COLOR.you)
        else
            nm.label:SetColor(col_r[k], col_g[k], col_b[k], 1)
        end
        nm.hit:SetAlpha((ST.hover and ST.hover ~= k) and NAME_DIM or 1)
        nm.hit:SetHidden(false)
        if k < nb then
            seps = seps + 1
            local s = b.presNameSeps[seps]
            if not s then
                s = P.hairline(b.presFrame, { 1, 1, 1, 1 })
                b.presNameSeps[seps] = s
            end
            if band.team ~= model.bands[k + 1].team then
                s:SetColor(1, 1, 1, 0.30)
            else
                s:SetColor(gold[1], gold[2], gold[3], K.ALPHA.presence_rule)
            end
            s:ClearAnchors()
            s:SetAnchor(TOPLEFT, b.presFrame, TOPLEFT, x - 2, FRAME + y)
            s:SetDimensions(GUTTER + FRAME - 3, px)
            s:SetHidden(false)
        end
    end
end

local function place_rounds(b, m)
    local marks = BGMeter.Match.round_marks(m.timeline)
    if not marks then return end
    for i = 1, math.min(#marks, 8) do
        local r = b.pres_line_pool:acquire()
        r:ClearAnchors()
        r:SetAnchor(TOPLEFT, b.presPlot, TOPLEFT, math.floor(marks[i].t / ST.model.tspan * ST.pw + 0.5), 0)
        r:SetDimensions(1, ST.H)
        r:SetColor(1, 1, 1, 0.35)
        r:SetHidden(false)
    end
end

local function place_veils(b, shapes)
    local model = ST.model
    local list = model.pauses
    ST.veils = 0
    if not list then return end
    local pw, H = ST.pw, ST.H
    for i = 1, #list do
        local x0 = math.floor(list[i].a / model.tspan * pw + 0.5)
        local x1 = math.floor(list[i].b / model.tspan * pw + 0.5)
        if x1 > x0 then
            if shapes then
                local c = b.pres_shade_pool:acquire()
                c:ClearAnchors()
                c:SetAnchor(TOPLEFT, b.presPlot, TOPLEFT, 0, 0)
                c:SetDimensions(pw, H)
                c:SetSmoothingEnabled(false)
                c:SetBorderThickness(0, 0, 0)
                c:SetCenterColor(VEIL[1], VEIL[2], VEIL[3], VEIL[4])
                c:ClearPoints()
                c:AddPoint(x0 / pw, 0)
                c:AddPoint(x1 / pw, 0)
                c:AddPoint(x1 / pw, 1)
                c:AddPoint(x0 / pw, 1)
                c:SetHidden(false)
            else
                local r = b.pres_veil_pool:acquire()
                r:ClearAnchors()
                r:SetAnchor(TOPLEFT, b.presPlot, TOPLEFT, x0, 0)
                r:SetDimensions(x1 - x0, H)
                r:SetHidden(false)
            end
            ST.veils = ST.veils + 1
        end
    end
end

local function paused_at(model, tt)
    local list = model.pauses
    if not list then return false end
    for i = 1, #list do
        if tt >= list[i].a and tt <= list[i].b then return true end
    end
    return false
end

local function row_light(b, k, on)
    if not k or not ST.model then return end
    local row = b.rowOf and b.rowOf[ST.model.bands[k].row]
    if not row then return end
    P.set_rect_color(row.highlight, on and ROW_ON or (row.baseHL or ROW_OFF))
end

local function apply_hover(b, k, from_row)
    if not ST.model or ST.hover == k then return end
    local old = ST.hover
    ST.hover = k
    local R = ST.lay.rects
    local upto = (ST.drawn < ST.nrect) and ST.drawn or ST.nrect
    for i = 1, upto do
        local bk = R.b[i]
        if old == nil or k == nil or bk == old or bk == k then
            ctl[i]:SetAlpha(band_alpha(bk))
        end
    end
    for j = 1, poly_n do
        if old == nil or k == nil or j == old or j == k then
            poly[j]:SetAlpha(band_alpha(j))
        end
    end
    if ST.open then
        for j = 1, ST.model.nb do
            local nm = b.presNames[j]
            if nm and (old == nil or k == nil or j == old or j == k) then
                nm.hit:SetAlpha((k == nil or j == k) and 1 or NAME_DIM)
            end
        end
    end
    if not from_row then
        row_light(b, old, false)
        row_light(b, k, true)
    end
end

local function polygon_setup(b, model, pw, H)
    if not CT_POLYGON then return false end
    if not b.pres_poly_pool then
        local reset = function(r) r:SetHidden(true); r:ClearAnchors() end
        b.pres_poly_pool = BGMeter.Plot.pool.new(function() return P.polygon(b.presPlot) end, reset, "presence.polys")
        b.pres_seam_pool = BGMeter.Plot.pool.new(function()
            local r = P.polygon(b.presPlot)
            r:SetDrawLevel(2)
            return r
        end, reset, "presence.seams")
        b.pres_shade_pool = BGMeter.Plot.pool.new(function()
            local r = P.polygon(b.presPlot)
            r:SetDrawLevel(3)
            return r
        end, reset, "presence.shades")
        b.presCursorShape = P.polygon(b.presPlot)
        b.presCursorShape:SetDrawLevel(4)
    end
    local cs = b.presCursorShape
    cs:ClearAnchors()
    cs:SetAnchor(TOPLEFT, b.presPlot, TOPLEFT, 0, 0)
    cs:SetDimensions(pw, H)
    cs:SetSmoothingEnabled(false)
    cs:SetBorderThickness(0, 0, 0)
    cs:SetCenterColor(1, 1, 1, 0.45)
    cs:SetHidden(true)
    local ink = (AREA.seam == "black") and 0 or 1
    for k = 1, model.nb do
        local c = b.pres_poly_pool:acquire()
        c:ClearAnchors()
        c:SetAnchor(TOPLEFT, b.presPlot, TOPLEFT, 0, 0)
        c:SetDimensions(pw, H)
        c:SetSmoothingEnabled(false)
        if AREA.border then
            c:SetBorderDirection(POLYGON_BORDER_DIRECTION_IN)
            c:SetBorderThickness(1, 1, 0)
            c:SetBorderColor(0, 0, 0, 0.85)
        else
            c:SetBorderThickness(0, 0, 0)
        end
        c:SetCenterColor(col_r[k], col_g[k], col_b[k], AREA.alpha)
        c:SetAlpha(band_alpha(k))
        c:ClearPoints()
        c:SetHidden(false)
        poly[k] = c
        if k < model.nb and model.bands[k].team ~= model.bands[k + 1].team then
            local e = b.pres_seam_pool:acquire()
            e:ClearAnchors()
            e:SetAnchor(TOPLEFT, b.presPlot, TOPLEFT, 0, 0)
            e:SetDimensions(pw, H)
            e:SetSmoothingEnabled(false)
            e:SetBorderThickness(0, 0, 0)
            e:SetCenterColor(ink, ink, ink, 0.9)
            e:ClearPoints()
            e:SetHidden(false)
            seam_n = seam_n + 1
            seam[seam_n], seam_at[seam_n] = e, k
        end
    end
    poly_n = model.nb
    return true
end

local function polygon_points(model, front, H)
    local n, t, tspan = model.n, model.t, model.tspan
    local cnt = 0
    if t[1] > 0 then
        cnt = 1
        xs[1], si[1], su[1] = 0, 1, 0
    end
    local limit = front * tspan
    for i = 1, n do
        if t[i] <= limit then
            cnt = cnt + 1
            xs[cnt], si[cnt], su[cnt] = t[i] / tspan, i, 0
        elseif i > 1 and t[i - 1] < limit then
            cnt = cnt + 1
            xs[cnt], si[cnt], su[cnt] = front, i - 1, (limit - t[i - 1]) / (t[i] - t[i - 1])
            break
        else
            break
        end
    end
    local thick = AREA.seam_w / H
    local next_seam = 1
    for i = 1, n do low[i] = 0 end
    for k = 1, model.nb do
        local s = model.share[k]
        for i = 1, n do high[i] = low[i] + s[i] end
        local c = poly[k]
        c:ClearPoints()
        for j = 1, cnt do
            local i, u = si[j], su[j]
            local v = high[i]
            if u > 0 then v = v + (high[i + 1] - v) * u end
            c:AddPoint(xs[j], 1 - v)
        end
        for j = cnt, 1, -1 do
            local i, u = si[j], su[j]
            local v = low[i]
            if u > 0 then v = v + (low[i + 1] - v) * u end
            c:AddPoint(xs[j], 1 - v)
        end
        if next_seam <= seam_n and seam_at[next_seam] == k then
            local e = seam[next_seam]
            next_seam = next_seam + 1
            e:ClearPoints()
            for j = 1, cnt do
                local i, u = si[j], su[j]
                local v = high[i]
                if u > 0 then v = v + (high[i + 1] - v) * u end
                e:AddPoint(xs[j], 1 - v - thick)
            end
            for j = cnt, 1, -1 do
                local i, u = si[j], su[j]
                local v = high[i]
                if u > 0 then v = v + (high[i + 1] - v) * u end
                e:AddPoint(xs[j], 1 - v + thick)
            end
        end
        for i = 1, n do low[i] = high[i] end
    end
    AREA.points = 2 * cnt * (model.nb + seam_n)
end

local function reveal_tick()
    local b = W.battle
    if not ST.model or ST.done or W.win:IsHidden() or b.presPlot:IsHidden() then
        stop_draw()
        return
    end
    Prof.enter("tl:presence.draw")
    local A = BGMeter.zenimax.api
    local front = 1
    if ST.reveal0 and type(A.now_ms) == "function" then
        front = (A.now_ms() - ST.reveal0) / REVEAL_MS
        if front > 1 then front = 1 end
    end
    polygon_points(ST.model, front, ST.H)
    ST.steps = ST.steps + 1
    if front >= 1 then
        ST.done = true
        stop_draw()
    end
    Prof.exit("tl:presence.draw")
end

local function start_reveal(animate)
    local A = BGMeter.zenimax.api
    ST.reveal0 = (animate and type(A.now_ms) == "function") and A.now_ms() or nil
    reveal_tick()
    if not ST.done and not ST.ticking then
        ST.ticking = true
        events().register_update(DRAW_NAME, 0, reveal_tick)
    end
end

local function card_text(k, fx)
    local model = ST.model
    local band = model.bands[k]
    local tt = fx * model.tspan
    tmp_color[1], tmp_color[2], tmp_color[3] = col_r[k], col_g[k], col_b[k]
    local icon = BGMeter.Icons.class(band.classId)
    lines[1] = string.format("%s|c%s%s|r  ·  %s  ·  t %s",
        icon and (F.icon(icon, 18) .. " ") or "", U.hexc(band.isLocal and K.COLOR.you or tmp_color),
        band.isLocal and "you" or band.name, U.team_name(band.team), F.duration(tt))
    lines[2] = string.format("%d%% of the fight here  ·  peak %d%% at %s",
        math.floor(Presence.share_at(model, k, tt) * 100 + 0.5), math.floor(band.peak * 100 + 0.5), F.duration(model.t[band.peakAt]))
    for a = #parts, 1, -1 do parts[a] = nil end
    local last, np = 2, 0
    for a = 1, #model.axes do
        local name = model.axes[a]
        local v = band.split[name] or 0
        np = np + 1
        parts[np] = AXIS_LABEL[name] .. " " .. ((name == "objective") and (math.floor(v * 100 + 0.5) .. "%") or F.abbrev(v))
        if np == 3 or a == #model.axes then
            last = last + 1
            lines[last] = table.concat(parts, "  ·  ", 1, np)
            np = 0
        end
    end
    if paused_at(model, tt) then
        last = last + 1
        lines[last] = "the match was not running here"
    end
    if model.old then
        last = last + 1
        lines[last] = "damage only: recorded before the other counters were kept"
    end
    return table.concat(lines, "\n", 1, last)
end

local function hover_poll()
    local b = W.battle
    if not ST.model or W.win:IsHidden() or b.presPlot:IsHidden() then
        W._presence_hover_stop()
        return
    end
    local A = BGMeter.zenimax.api
    if type(A.get_ui_mouse) ~= "function" then return end
    local mx, my = A.get_ui_mouse()
    local fx = (mx - b.presPlot:GetLeft()) / ST.pw
    local fy = (my - b.presPlot:GetTop()) / ST.H
    local k = Presence.hit(ST.lay, fx, fy)
    apply_hover(b, k)
    if not k then
        b.presCursor:SetHidden(true)
        if b.presCursorShape then b.presCursorShape:SetHidden(true) end
        ST.cardBand, ST.cardCol = nil, nil
        if U.card_hide then U.card_hide() end
        return
    end
    b.presCursor:ClearAnchors()
    b.presCursor:SetAnchor(TOPLEFT, b.presPlot, TOPLEFT, math.floor(fx * ST.pw), 0)
    b.presCursor:SetDimensions(1, ST.H)
    b.presCursor:SetHidden(false)
    if poly_n > 0 and b.presCursorShape then
        local shape = b.presCursorShape
        local f0 = math.floor(fx * ST.pw) / ST.pw
        local f1 = f0 + 1 / ST.pw
        shape:ClearPoints()
        shape:AddPoint(f0, 0)
        shape:AddPoint(f1, 0)
        shape:AddPoint(f1, 1)
        shape:AddPoint(f0, 1)
        shape:SetHidden(false)
    end
    local col = math.floor(fx * ST.lay.cols)
    if ST.cardBand ~= k or ST.cardCol ~= col then
        ST.cardBand, ST.cardCol = k, col
        if U.card_show then
            if W.presence_open then
                U.card_show(b.presCursor, (fx < 0.5) and RIGHT or LEFT, card_text(k, fx))
            else
                U.card_show(b.presPlot, TOP, card_text(k, fx))
            end
        end
    end
    if W.chart_cursor_at then W.chart_cursor_at(fx * ST.model.tspan) end
end

function W._presence_hover_start()
    if not ST.model then return end
    events().register_update(HOVER_NAME, HOVER_MS, hover_poll)
end

function W._presence_hover_stop()
    events().unregister_update(HOVER_NAME)
    local b = W.battle
    if not b or not b.presPlot then return end
    apply_hover(b, nil)
    ST.cardBand, ST.cardCol = nil, nil
    b.presCursor:SetHidden(true)
    if b.presCursorShape then b.presCursorShape:SetHidden(true) end
    if b.cursor then b.cursor:SetHidden(true) end
    if U.card_hide then U.card_hide() end
end

function W._presence_name_hover(k)
    local b = W.battle
    if not b or not ST.model or not ST.open then return end
    apply_hover(b, k)
end

function U.presence_row_hover(prow)
    local b = W.battle
    if not b or not b.presPlot or not ST.model or ST.open or b.presPlot:IsHidden() then return end
    local k = nil
    if prow then
        for i = 1, ST.model.nb do
            if ST.model.bands[i].row == prow then k = i break end
        end
    end
    apply_hover(b, k, true)
end

function U.build_presence(b)
    local ui = BGMeter.zenimax.ui
    local Pool = BGMeter.Plot.pool
    local gold = K.COLOR.gold

    local bar = ui.create_control(nil, b.container, CT_CONTROL)
    bar:SetHeight(BAR_H)
    bar:SetHidden(true)
    b.pres = bar
    local Switch = BGMeter.UI.switch
    b.presViewSw = Switch.new(bar, "SCOREBOARD", "CHART", function(on)
        W.presence_open = on
        open_for = on and BGMeter.History.get(W.current_index) or nil
        BGMeter.Sound.play("nav")
        W.render(false)
    end)
    b.presViewSw.c:SetAnchor(RIGHT, bar, RIGHT, -4, 0)
    b.presBySw = Switch.new(bar, "TEAM", "CLASS", function(on)
        Prefs.set("presence_by", on and "class" or "team")
        BGMeter.Sound.play("nav")
        W.render(false)
    end)
    b.presProg = P.rect(bar, { gold[1], gold[2], gold[3], 0.95 })
    b.presProg:SetAnchor(BOTTOMLEFT, bar, BOTTOMLEFT, 0, 0)
    b.presProg:SetDimensions(0, 2)
    b.presProg:SetHidden(true)


    local frame = ui.create_control(nil, b.container, CT_CONTROL)
    frame:SetHidden(true)
    b.presFrame = frame
    b.presFrameBg = P.rect(frame, { 0, 0, 0, 0.55 })
    b.presFrameBg:SetAnchorFill(frame)
    b.presFrameBox = P.hairline_box(frame, { gold[1], gold[2], gold[3], 0.45 }, true)

    local plot = ui.create_control(nil, frame, CT_CONTROL)
    plot:SetAnchor(TOPLEFT, frame, TOPLEFT, FRAME, FRAME)
    plot:SetHidden(true)
    plot:SetMouseEnabled(true)
    plot:SetHandler("OnMouseEnter", function() W._presence_hover_start() end)
    plot:SetHandler("OnMouseExit", function() W._presence_hover_stop() end)
    b.presPlot = plot

    local function reset(r) r:SetHidden(true); r:ClearAnchors() end
    b.pres_pool = Pool.new(function() return P.rect(plot, { 1, 1, 1, 1 }) end, reset, "presence.rects")
    b.pres_line_pool = Pool.new(function()
        local r = P.rect(plot, { 1, 1, 1, 1 })
        r:SetDrawLevel(2)
        return r
    end, reset, "presence.lines")
    b.pres_veil_pool = Pool.new(function()
        local r = P.rect(plot, VEIL)
        r:SetDrawLevel(3)
        return r
    end, reset, "presence.veils")
    b.presCursor = P.rect(plot, { 1, 1, 1, 0.45 })
    b.presCursor:SetDrawLevel(4)
    b.presCursor:SetHidden(true)
    b.presNames = {}
    b.presNameSeps = {}
end

function SEC.presence_wanted(m)
    return Prefs.get("show_presence") ~= false and Presence.model(m) ~= nil
end

function SEC.presence_hide(b)
    if not b.pres then return end
    b.pres:SetHidden(true)
    b.presFrame:SetHidden(true)
    b.presPlot:SetHidden(true)
    b.table:SetHidden(false)
end

function SEC.presence(b, m, w, free, off, rows_h)
    local model = Presence.model(m)
    if not model or free < BAR_H then return end
    if W.presence_open and open_for ~= m then W.presence_open = false end
    local open = W.presence_open == true
    local fw, fh = w - 6, 0
    if open then
        fh = rows_h - 8
    elseif free >= BAR_H + 4 + MIN_PLOT then
        fh = free - BAR_H - 4
    end
    local plot_h = (fh > 0) and (fh - 2 * FRAME) or 0
    local pw = fw - 2 * FRAME - (open and GUTTER or 0)
    local lift = (open or fh == 0) and 0 or (fh + 2)
    b.pres:ClearAnchors()
    b.pres:SetAnchor(BOTTOMLEFT, b.container, BOTTOMLEFT, 0, -(off + lift))
    b.pres:SetAnchor(BOTTOMRIGHT, b.container, BOTTOMRIGHT, 0, -(off + lift))
    b.pres:SetHidden(false)
    b.table:SetHidden(open)

    local by = color_mode(model)
    local Switch = BGMeter.UI.switch
    local swap = open or plot_h <= 0 or model.nb >= K.PRESENCE.large_bands
    b.presViewSw.c:SetHidden(not swap)
    Switch.set(b.presViewSw, open, true)
    b.presBySw.c:SetHidden(plot_h <= 0)
    Switch.set(b.presBySw, by == "class", true)
    b.presBySw.c:ClearAnchors()
    if swap then
        b.presBySw.c:SetAnchor(RIGHT, b.presViewSw.c, LEFT, -18, 0)
    else
        b.presBySw.c:SetAnchor(RIGHT, b.pres, RIGHT, -4, 0)
    end

    if plot_h <= 0 then
        release(b)
        return
    end
    b.presFrame:ClearAnchors()
    if open then
        b.presFrame:SetAnchor(TOPLEFT, b.container, TOPLEFT, 0, 4)
    else
        b.presFrame:SetAnchor(TOPLEFT, b.pres, BOTTOMLEFT, 0, 2)
    end
    b.presFrame:SetDimensions(fw, fh)
    b.presFrame:SetHidden(false)
    b.presPlot:SetDimensions(pw, plot_h)
    b.presPlot:SetHidden(false)

    if ST.model == model and ST.H == plot_h and ST.pw == pw and ST.by == by and ST.open == open then
        if not ST.done and not ST.ticking then
            if poly_n > 0 then start_reveal(false) else start_draw() end
        end
        return
    end
    Prof.enter("tl:presence")
    release(b)
    local lay = Presence.fit(model, plot_h, pw)
    ST.model, ST.lay, ST.H, ST.pw, ST.by, ST.open = model, lay, plot_h, pw, by, open
    ST.free = free
    ST.nrect = math.min(lay.rects.n, K.PRESENCE.budget)
    ST.total = ST.nrect + math.min(lay.lines.n, K.PRESENCE.line_budget)
    for k = 1, model.nb do
        col_r[k], col_g[k], col_b[k] = Presence.color(model.bands[k], by == "team")
    end
    place_names(b)
    place_rounds(b, m)
    if AREA.emitter == "polygons" and polygon_setup(b, model, pw, plot_h) then
        place_veils(b, true)
        ST.nrect, ST.total = 0, 0
        Prof.exit("tl:presence")
        start_reveal(AREA.animate ~= false)
        return
    end
    place_veils(b, false)
    Prof.exit("tl:presence")
    start_draw()
end

function W.presence_probe(arg)
    for word in (arg or ""):gmatch("%S+") do
        if word == "rects" or word == "polygons" then AREA.emitter = word
        elseif word == "border" then AREA.border = true
        elseif word == "noborder" then AREA.border = false
        elseif word == "soft" then AREA.alpha = 0.8
        elseif word == "solid" then AREA.alpha = 1
        elseif word == "still" then AREA.animate = false
        elseif word == "animate" then AREA.animate = true
        elseif word == "whiteline" then AREA.seam = "white"
        elseif word == "blackline" then AREA.seam = "black"
        elseif word == "thickline" then AREA.seam_w = 2
        elseif word == "thinline" then AREA.seam_w = 1
        end
    end
    ST.model = nil
    if W.win and not W.win:IsHidden() then W.render(false) end
    local out = {
        string.format("--- area  ·  %s  ·  border %s  ·  alpha %.1f  ·  %s  ·  team line %s, %s ---", AREA.emitter, AREA.border and "on" or "off", AREA.alpha,
            (AREA.animate ~= false) and "animated" or "still", AREA.seam, (AREA.seam_w > 1) and "thick" or "thin"),
        "polygon control in this client: " .. tostring(CT_POLYGON ~= nil),
    }
    if ST.model then
        out[#out + 1] = string.format("bands %d  ·  samples %d  ·  plot %d x %d", ST.model.nb, ST.model.n, ST.pw, ST.H)
        if poly_n > 0 then
            out[#out + 1] = string.format("polygons %d  ·  team lines %d  ·  points per frame %d", poly_n, seam_n, AREA.points)
        else
            out[#out + 1] = string.format("rectangles %d  ·  line runs %d  ·  %d columns", ST.nrect, ST.total - ST.nrect, ST.lay.cols)
        end
    else
        out[#out + 1] = "no chart on screen: open a match that has one first"
    end
    out[#out + 1] = "usage: /bgmeter probe area [rects|polygons] [border|noborder] [soft|solid] [animate|still] [whiteline|blackline] [thinline|thickline]"
    return out
end

local REPORT_KEEP = 24

local function model_report(m)
    local out = {}
    local function add(fmt, ...)
        out[#out + 1] = (select("#", ...) > 0) and string.format(fmt, ...) or fmt
    end
    local KP = K.PRESENCE
    local A = BGMeter.zenimax.api
    add("--- model  ·  BGmeter %s  ·  api %s ---", tostring(K.VERSION), tostring(A.get_api_version and A.get_api_version() or "?"))
    add("constants: %s  ·  exponent %s  ·  contrast %s, in use %s  ·  half-life %s s, %s s from %s bands",
        table.concat(KP.variables, ","), tostring(KP.exponent), tostring(KP.contrast), tostring(Presence.contrast()), tostring(KP.half_life_s), tostring(KP.half_life_large_s), tostring(KP.large_bands))
    add("controls in this client: polygon %s  ·  canvas %s  ·  composite %s",
        tostring(CT_POLYGON ~= nil), tostring(CT_CANVAS ~= nil), tostring(CT_TEXTURECOMPOSITE ~= nil))
    local model = m and Presence.model(m)
    if not model then
        add("no match on screen with a chart")
        return out
    end
    local nb = model.nb
    local even = 1 / nb
    add("match %s  ·  %s  ·  result %s  ·  %d bands  ·  %d samples, first %d, counted %d  ·  %s  ·  my team %s",
        tostring(m.capturedAt), tostring(BGMeter.Profile.mode_key(m)), tostring(m.result), nb, model.n, model.first, model.counted,
        F.duration(model.tspan), tostring(model.localTeam))
    add("variables in this match: %s%s  ·  half-life in use %s s", table.concat(model.axes, ","), model.old and "  (old recording)" or "", tostring(model.half))
    local pz = m.pz
    if type(pz) == "table" then
        add("stored summary: v%s  q %s  g %s  h %s  n %s  first %s  counted %s  objective rule %s  ·  %s ms  %s KB  ·  %s",
            tostring(pz.v), tostring(pz.q), tostring(pz.g or 1), tostring(pz.h), tostring(pz.n), tostring(pz.first), tostring(pz.cn or "all"), tostring(pz.o or 1),
            tostring(pz.ms), tostring(pz.kb), tostring(pz.vars))
        if pz.q == KP.exponent and (pz.g or 1) == model.contrast and pz.h == model.half and pz.n == model.n
            and pz.vars == table.concat(model.axes, ",")
            and (pz.cn or ((pz.n or 0) - (pz.first or 1) + 1)) == model.counted
            and (pz.o or 1) == KP.objective_rule then
            local seen, wa, wk, same = 0, 0, 0, 0
            for k = 1, nb do
                local band = model.bands[k]
                local e = pz.p and pz.p[band.name]
                if e then
                    seen = seen + 1
                    wa = math.max(wa, math.abs((e.a or 0) - math.floor(band.mean * 1000 + 0.5)))
                    wk = math.max(wk, math.abs((e.k or 0) - math.floor(band.peak * 1000 + 0.5)))
                    if e.i == band.peakAt then same = same + 1 end
                end
            end
            add("stored against now: %d of %d players found  ·  worst gap %d thousandths on the mean, %d on the peak  ·  same peak sample for %d",
                seen, nb, wa, wk, same)
        else
            add("stored against now: not comparable, the summary was made with other constants, another length, the pauses counted or the older objective")
        end
    else
        add("stored summary: none")
    end
    if ST.model == model then
        if poly_n > 0 then
            add("chart: polygons %d  ·  team lines %d  ·  points per frame %d  ·  plot %d x %d  ·  %s after %d steps",
                poly_n, seam_n, AREA.points, ST.pw, ST.H, ST.done and "drawn" or "drawing", ST.steps)
        else
            add("chart: rectangles %d  ·  line runs %d  ·  %d columns  ·  plot %d x %d  ·  %s after %d steps",
                ST.nrect, ST.total - ST.nrect, ST.lay.cols, ST.pw, ST.H, ST.done and "drawn" or "drawing", ST.steps)
        end
        add("chart options: %s  ·  border %s  ·  alpha %.1f  ·  by %s  ·  %s",
            AREA.emitter, AREA.border and "on" or "off", AREA.alpha, tostring(ST.by), ST.open and "full view" or "strip")
        local paused = 0
        for i = 1, #(model.pauses or {}) do paused = paused + (model.pauses[i].b - model.pauses[i].a) end
        add("veils: %d on screen as %s  ·  the match was not running for %s of %s", ST.veils or 0, (poly_n > 0) and "polygons" or "rectangles", F.duration(paused), F.duration(model.tspan))
    else
        add("chart: not on screen")
    end
    local teams, order = {}, {}
    for k = 1, nb do
        local band = model.bands[k]
        if not teams[band.team] then
            teams[band.team] = { n = 0, mean = 0 }
            order[#order + 1] = band.team
        end
        local t = teams[band.team]
        t.n, t.mean = t.n + 1, t.mean + band.mean
    end
    for i = 1, #order do
        local t = teams[order[i]]
        add("team %s: %d bands  ·  %.1f%% of the match on average  ·  x%.2f of its even part",
            tostring(order[i]), t.n, t.mean * 100, t.mean / (t.n * even))
    end
    add("an even part is %.1f%%  ·  bands from the bottom up: team, class, mean %%, against an even part, peak %% and when, then each variable", even * 100)
    for k = 1, nb do
        local band = model.bands[k]
        local np = 0
        for a = 1, #model.axes do
            local name = model.axes[a]
            local v = band.split[name] or 0
            np = np + 1
            parts[np] = AXIS_LABEL[name] .. " " .. ((name == "objective") and (math.floor(v * 100 + 0.5) .. "%") or F.abbrev(v))
        end
        add("%2d %s t%s c%s  %5.1f  x%.2f  %3.0f at %s  ·  %s", k, band.isLocal and "you" or "  -", tostring(band.team),
            tostring(band.classId or "?"), band.mean * 100, band.mean / even, band.peak * 100, F.duration(model.t[band.peakAt]),
            table.concat(parts, "  ", 1, np))
    end
    return out
end

local function keep_report(m, report, prof, validate)
    local sv = BGMeter.zenimax.savedvars.get()
    if not (K.dev_tools() and m and sv) then return false end
    local A = BGMeter.zenimax.api
    local stamp = A.get_timestamp and A.get_timestamp() or 0
    local key = tostring(m.capturedAt or "?")
    local list = sv.devReports or {}
    sv.devReports = list
    for i = #list, 1, -1 do
        if list[i].match == key then table.remove(list, i) end
    end
    list[#list + 1] = { match = key, at = stamp, lines = report }
    while #list > REPORT_KEEP do table.remove(list, 1) end
    sv.devSession = { at = stamp, prof = prof, validate = validate }
    return true
end

function W.model_probe()
    local m = BGMeter.History.get(W.current_index)
    local report = model_report(m)
    local Val = BGMeter.Validate
    local prof = (Prof and Prof.on) and Prof.lines() or nil
    local validate = (Val and Val.on) and Val.lines() or nil
    local kept = Presence.model(m) and keep_report(m, report, prof, validate)
    local out = {}
    for i = 1, #report do out[i] = report[i] end
    for i = 1, #(prof or {}) do out[#out + 1] = prof[i] end
    for i = 1, #(validate or {}) do out[#out + 1] = validate[i] end
    out[#out + 1] = kept and "kept in the saved variables for reading after a reload or a logout" or "not kept: that needs the developer build and a match with a chart"
    out[#out + 1] = "usage: /bgmeter probe model  ·  with a match open  ·  no player names in this report"
    return out
end

local function chart_motion(model)
    local moved, steps = 0, 0
    for i = model.first + 1, model.n do
        local d = 0
        for k = 1, model.nb do d = d + math.abs(model.share[k][i] - model.share[k][i - 1]) end
        moved = moved + d / 2
        steps = steps + 1
    end
    return (steps > 0) and (moved / steps * 100) or 0
end

function W.memory_probe(arg)
    local word = (arg or ""):match("%S+")
    local h = tonumber(word)
    if word == "off" then
        Presence.try_half_life(nil)
    elseif h and h >= 10 and h <= 300 then
        Presence.try_half_life(h)
    end
    ST.model = nil
    if W.win and not W.win:IsHidden() then W.render(false) end
    local out = {
        string.format("--- memory %s s  ·  constants %s s, %s s from %s bands  ·  contrast %s ---", tostring(ST.model and ST.model.half or Presence.half_life()),
            tostring(K.PRESENCE.half_life_s), tostring(K.PRESENCE.half_life_large_s), tostring(K.PRESENCE.large_bands), tostring(Presence.contrast())),
    }
    if ST.model then
        out[#out + 1] = string.format("bands %d  ·  %.1f%% of the chart changes hands from one sample to the next", ST.model.nb, chart_motion(ST.model))
    else
        out[#out + 1] = "no chart on screen: open a match that has one first"
    end
    out[#out + 1] = "usage: /bgmeter probe memory [45|60|90|off]  ·  any value from 10 to 300 seconds, off goes back to the constant"
    return out
end

function U.presence_note(m, pres, cont_h, rows_h, chart_off, free)
    if not K.dev_tools() or not m or type(m.pz) ~= "table" or Prefs.get("show_presence") == false then return end
    if pres and free >= BAR_H then return end
    local sv = BGMeter.zenimax.savedvars.get()
    if not sv then return end
    local A = BGMeter.zenimax.api
    local list = sv.devNotes or {}
    sv.devNotes = list
    list[#list + 1] = string.format("%s  chart bar not shown  ·  match %s  ·  model %s  ·  container %s  rows %s  strips %s  free %s",
        tostring(A.get_timestamp and A.get_timestamp() or 0), tostring(m.capturedAt), tostring(pres), tostring(cont_h), tostring(rows_h), tostring(chart_off), tostring(free))
    while #list > 20 do table.remove(list, 1) end
end

function W.contrast_probe(arg)
    local word = (arg or ""):match("%S+")
    local g = tonumber(word)
    if word == "off" then
        Presence.try_contrast(nil)
    elseif g and g >= 0.5 and g <= 4 then
        Presence.try_contrast(g)
    end
    ST.model = nil
    if W.win and not W.win:IsHidden() then W.render(false) end
    local out = {
        string.format("--- contrast %s  ·  constant %s ---", tostring(Presence.contrast()), tostring(K.PRESENCE.contrast)),
    }
    local model = ST.model
    if model then
        local even = 1 / model.nb
        local hi, lo, under, over = model.bands[1], model.bands[1], 0, 0
        for k = 1, model.nb do
            local band = model.bands[k]
            if band.mean > hi.mean then hi = band end
            if band.mean < lo.mean then lo = band end
            if band.mean < even / 2 then under = under + 1 end
            if band.mean > even * 2 then over = over + 1 end
        end
        out[#out + 1] = string.format("bands %d  ·  an even part is %.1f%%", model.nb, even * 100)
        out[#out + 1] = string.format("largest band: %.1f%% on average, x%.2f of an even part  ·  peak %.0f%%",
            hi.mean * 100, hi.mean / even, hi.peak * 100)
        out[#out + 1] = string.format("smallest band: %.1f%% on average, x%.2f of an even part", lo.mean * 100, lo.mean / even)
        out[#out + 1] = string.format("over twice an even part: %d  ·  under half of one: %d", over, under)
        out[#out + 1] = string.format("%.1f%% of the chart changes hands from one sample to the next", chart_motion(model))
    else
        out[#out + 1] = "no chart on screen: open a match that has one first"
    end
    out[#out + 1] = "usage: /bgmeter probe contrast [1|1.5|2|3|off]  ·  any value from 0.5 to 4, off goes back to the constant"
    return out
end

local CANVAS_METHODS = { "Arc", "ArcTo", "BeginPath", "Circle", "Clear", "ClosePath", "ComputeCurrentPathLength", "Fill", "FillRect",
    "GetObjectFit", "LineTo", "MoveTo", "QuadraticCurveTo", "Rect", "RoundRect", "SetCanvasSize", "SetFillColor", "SetObjectFit",
    "SetStrokeCapStyle", "SetStrokeColor", "SetStrokeJoinType", "SetStrokeLineDash", "SetStrokeLineDashOffset", "SetStrokeWidth",
    "Stroke", "StrokeRect" }

local function canvas_edge(c, val, cnt, pw, H, back, smooth)
    local a, z, d = 1, cnt, 1
    if back then a, z, d = cnt, 1, -1 end
    local x0, y0 = xs[a] * pw, (1 - val[si[a]]) * H
    if back then c:LineTo(x0, y0) else c:MoveTo(x0, y0) end
    local used = 1
    if smooth and cnt > 2 then
        local x1, y1 = xs[a + d] * pw, (1 - val[si[a + d]]) * H
        c:LineTo((x0 + x1) / 2, (y0 + y1) / 2)
        for j = a + d, z - d, d do
            local xa, ya = xs[j] * pw, (1 - val[si[j]]) * H
            local xb, yb = xs[j + d] * pw, (1 - val[si[j + d]]) * H
            c:QuadraticCurveTo(xa, ya, (xa + xb) / 2, (ya + yb) / 2)
            used = used + 1
        end
        c:LineTo(xs[z] * pw, (1 - val[si[z]]) * H)
        return used + 2
    end
    for j = a + d, z, d do
        c:LineTo(xs[j] * pw, (1 - val[si[j]]) * H)
        used = used + 1
    end
    return used
end

local function canvas_bands(c, model, pw, H, stroke, smooth)
    local n, t, tspan = model.n, model.t, model.tspan
    local cnt, cmds = 0, 0
    if t[1] > 0 then
        cnt = 1
        xs[1], si[1] = 0, 1
    end
    for i = 1, n do
        cnt = cnt + 1
        xs[cnt], si[cnt] = t[i] / tspan, i
    end
    for i = 1, n do low[i] = 0 end
    if stroke then
        c:SetStrokeColor(0, 0, 0, 0.85)
        c:SetStrokeWidth(1)
    end
    for k = 1, model.nb do
        local s = model.share[k]
        for i = 1, n do high[i] = low[i] + s[i] end
        c:SetFillColor(col_r[k], col_g[k], col_b[k], 1)
        c:BeginPath()
        cmds = cmds + canvas_edge(c, high, cnt, pw, H, false, smooth) + canvas_edge(c, low, cnt, pw, H, true, smooth)
        c:ClosePath()
        c:Fill()
        if stroke then c:Stroke() end
        cmds = cmds + (stroke and 5 or 4)
        for i = 1, n do low[i] = high[i] end
    end
    return cmds, cnt
end

local function canvas_card(c, pw, H)
    local cmds = 0
    c:SetFillColor(0.07, 0.07, 0.08, 1)
    c:FillRect(0, 0, pw, H)
    local joins = { STROKE_JOIN_TYPE_MITER, STROKE_JOIN_TYPE_BEVEL, STROKE_JOIN_TYPE_ROUND }
    local caps = { STROKE_CAP_STYLE_FLAT, STROKE_CAP_STYLE_SQUARE, STROKE_CAP_STYLE_ROUND }
    local widths = { 1, 3, 8 }
    local cell = pw / 3
    c:SetStrokeColor(0.90, 0.75, 0.30, 1)
    for g = 1, 3 do
        local x0, y0 = (g - 1) * cell + 16, H * 0.24
        c:SetStrokeWidth(widths[g])
        if joins[g] ~= nil then c:SetStrokeJoinType(joins[g], 4) end
        if caps[g] ~= nil then c:SetStrokeCapStyle(caps[g]) end
        c:BeginPath()
        c:MoveTo(x0, y0)
        for z = 1, 6 do
            c:LineTo(x0 + z * (cell - 32) / 6, y0 - ((z % 2 == 1) and H * 0.16 or 0))
        end
        c:Stroke()
        cmds = cmds + 12
    end
    c:SetStrokeWidth(2)
    for pass = 1, 2 do
        local y0, amp, seg = H * (0.30 + pass * 0.12), H * 0.05, 12
        if pass == 1 then c:SetStrokeColor(0.35, 0.75, 0.95, 1) else c:SetStrokeColor(0.45, 0.90, 0.50, 1) end
        c:BeginPath()
        c:MoveTo(16, y0)
        local px, py = 16, y0
        for z = 1, seg do
            local x = 16 + z * (pw - 32) / seg
            local y = y0 + amp * math.sin(z * 1.9)
            if pass == 1 then
                c:LineTo(x, y)
            else
                c:QuadraticCurveTo(px, py, (px + x) / 2, (py + y) / 2)
            end
            px, py = x, y
        end
        if pass == 2 then c:LineTo(px, py) end
        c:Stroke()
        cmds = cmds + seg + 4
    end
    local r, cy = H * 0.09, H * 0.74
    c:SetFillColor(0.20, 0.60, 0.90, 1)
    c:BeginPath()
    c:Circle(16 + r, cy, r)
    c:Fill()
    c:SetFillColor(0.90, 0.30, 0.30, 0.5)
    c:BeginPath()
    c:RoundRect(16 + r * 1.4, cy - r, r * 3, r * 2, 6, 6, 6, 6)
    c:Fill()
    c:SetStrokeColor(1, 1, 1, 1)
    c:SetStrokeWidth(3)
    c:BeginPath()
    c:Arc(16 + r * 6.5, cy, r, 0, math.pi * 1.5, false)
    c:Stroke()
    c:SetStrokeWidth(1)
    c:StrokeRect(16 + r * 8.5, cy - r, r * 2, r * 2)
    c:SetStrokeColor(0.85, 0.85, 0.85, 1)
    c:SetStrokeWidth(2)
    c:SetStrokeLineDash(10, 6)
    c:BeginPath()
    c:MoveTo(16, H * 0.92)
    c:LineTo(pw - 16, H * 0.92)
    c:Stroke()
    return cmds + 24
end

function W.canvas_probe(arg)
    local b = W.battle
    local mode, stroke, smooth = "bands", true, false
    for word in (arg or ""):gmatch("%S+") do
        if word == "bands" or word == "card" or word == "off" then mode = word
        elseif word == "stroke" then stroke = true
        elseif word == "nostroke" then stroke = false
        elseif word == "smooth" then smooth = true
        elseif word == "plain" then smooth = false
        end
    end
    local usage = "usage: /bgmeter probe canvas [bands|card|off] [stroke|nostroke] [smooth|plain]"
    local out = {
        string.format("--- canvas  ·  %s%s ---", mode, (mode == "bands") and ((stroke and "  ·  stroke" or "  ·  no stroke") .. (smooth and "  ·  smooth" or "  ·  plain")) or ""),
        string.format("controls in this client: canvas %s  ·  vector %s  ·  composite %s  ·  polygon %s",
            tostring(CT_CANVAS ~= nil), tostring(CT_VECTOR ~= nil), tostring(CT_TEXTURECOMPOSITE ~= nil), tostring(CT_POLYGON ~= nil)),
    }
    if mode == "off" then
        ST.model = nil
        if W.win and not W.win:IsHidden() then W.render(false) end
        out[#out + 1] = "canvas hidden, the chart is drawn again"
        out[#out + 1] = usage
        return out
    end
    if not (b and ST.model and W.win and not W.win:IsHidden()) then
        out[#out + 1] = "no chart on screen: open a match that has one first"
        out[#out + 1] = usage
        return out
    end
    local c = b.presCanvas
    if not c then
        c = P.canvas(b.presPlot)
        if c then
            c:SetDrawLayer(DL_OVERLAY)
            c:SetDrawLevel(3)
            c:SetMouseEnabled(false)
            b.presCanvas = c
        end
    end
    if not c then
        out[#out + 1] = "the canvas control could not be created"
        out[#out + 1] = usage
        return out
    end
    local missing = {}
    for i = 1, #CANVAS_METHODS do
        if type(c[CANVAS_METHODS[i]]) ~= "function" then missing[#missing + 1] = CANVAS_METHODS[i] end
    end
    out[#out + 1] = string.format("methods found %d of %d%s", #CANVAS_METHODS - #missing, #CANVAS_METHODS,
        (#missing > 0) and ("  ·  missing: " .. table.concat(missing, ", ")) or "")
    if #missing > 0 then
        out[#out + 1] = usage
        return out
    end
    local A = BGMeter.zenimax.api
    local pw, H = ST.pw, ST.H
    c:ClearAnchors()
    c:SetAnchor(TOPLEFT, b.presPlot, TOPLEFT, 0, 0)
    c:SetDimensions(pw, H)
    c:SetCanvasSize(pw, H)
    c:Clear()
    c:BeginPath()
    c:MoveTo(0, 0)
    c:LineTo(100, 0)
    local len = c:ComputeCurrentPathLength()
    local t0 = A.now_ms()
    local cmds, pts
    if mode == "card" then
        cmds = canvas_card(c, pw, H)
    else
        cmds, pts = canvas_bands(c, ST.model, pw, H, stroke, smooth)
    end
    local ms = A.now_ms() - t0
    c:SetHidden(false)
    for k = 1, poly_n do poly[k]:SetHidden(true) end
    for k = 1, seam_n do seam[k]:SetHidden(true) end
    out[#out + 1] = string.format("canvas %d x %d  ·  object fit %s  ·  a line of 100 measures %s", pw, H, tostring(c:GetObjectFit()), tostring(len))
    out[#out + 1] = string.format("%d path commands in %d ms%s", cmds, ms,
        pts and string.format("  ·  %d bands, %d points per edge", ST.model.nb, pts) or "")
    out[#out + 1] = "the polygons are hidden while the canvas shows: /bgmeter probe canvas off brings them back"
    out[#out + 1] = usage
    return out
end

function W.presence_state() return ST end
