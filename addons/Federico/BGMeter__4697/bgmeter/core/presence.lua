BGMeter = BGMeter or {}
local BGMeter = BGMeter

local K = BGMeter.Constants

local Presence = {}

local LN2 = math.log(2)
local memo = setmetatable({}, { __mode = "k" })
local trial

function Presence.contrast()
    return trial or K.PRESENCE.contrast or 1
end

function Presence.try_contrast(g)
    trial = g
    for m in pairs(memo) do memo[m] = nil end
end

local trial_half

function Presence.half_life(nb)
    if trial_half then return trial_half end
    local P = K.PRESENCE
    if nb and nb >= P.large_bands then return P.half_life_large_s end
    return P.half_life_s
end

function Presence.try_half_life(h)
    trial_half = h
    for m in pairs(memo) do memo[m] = nil end
end

local function clean(nm)
    return (nm:gsub("%^.*$", ""))
end

local function roster(m, tl)
    local rows = {}
    for _, r in ipairs(m.battle or {}) do
        local nm = r.displayName or r.charName
        if nm then rows[clean(nm)] = r end
    end
    local names = {}
    for nm in pairs(tl.p) do names[#names + 1] = nm end
    table.sort(names)
    local bands = {}
    for _, nm in ipairs(names) do
        local rec = tl.p[nm]
        local row = rows[nm]
        local team = (row and row.team) or rec.tm
        if team and team ~= 0 then
            bands[#bands + 1] = {
                name = nm, team = team, row = row, rec = rec,
                classId = row and row.classId or nil,
                isLocal = (row and row.isLocal) and true or false,
                first = rec.f or 1,
                split = {},
            }
        end
    end
    return bands
end

local function gather(bands, stat, n, any)
    local Match = BGMeter.Match
    local def = Match.counter_def(stat)
    local part = { dense = {}, idx = {}, val = {}, cnt = {}, tot = {}, sum = 0, max = 0 }
    for b = 1, #bands do
        local rec = bands[b].rec
        local total = 0
        if def then
            local packed = rec.q and rec.q[def.key]
            if packed then
                local idx, val, cnt = Match.sparse_events(packed)
                part.idx[b], part.val[b], part.cnt[b] = idx, val, cnt
                local prev = 0
                for e = 1, cnt do
                    local i, v = idx[e], val[e]
                    if i > 1 and i <= n and v > prev then
                        total = total + (v - prev)
                        any[i] = true
                    end
                    prev = v
                end
            end
        else
            local series = Match.series_of(rec, stat, n)
            if series then
                part.dense[b] = series
                local prev = series[1] or 0
                for i = 2, n do
                    local v = series[i] or prev
                    if v > prev then
                        total = total + (v - prev)
                        any[i] = true
                    end
                    prev = v
                end
            end
        end
        part.tot[b] = total
        part.sum = part.sum + total
        if total > part.max then part.max = total end
    end
    return part
end

local function add_levels(lev, part, b, coef, seed, n, i0, keep)
    local out = lev[b]
    local level = seed
    local series = part.dense[b]
    if series then
        local prev = series[1] or 0
        for i = 1, n do
            local inc = 0
            if i > 1 then
                local v = series[i] or prev
                if v > prev then inc = v - prev end
                prev = v
            end
            if i == i0 then
                level = level + inc
            elseif i > i0 then
                level = level * keep[i] + inc
            end
            out[i] = out[i] + coef * level
        end
        return
    end
    local idx, val, cnt = part.idx[b], part.val[b], part.cnt[b] or 0
    local e, prev = 1, 0
    for i = 1, n do
        local inc = 0
        while e <= cnt and idx[e] <= i do
            local v = val[e]
            if idx[e] == i and i > 1 and v > prev then inc = inc + (v - prev) end
            prev = v
            e = e + 1
        end
        if i == i0 then
            level = level + inc
        elseif i > i0 then
            level = level * keep[i] + inc
        end
        out[i] = out[i] + coef * level
    end
end

local function arrange(bands, localTeam)
    local ctot = {}
    for b = 1, #bands do
        local band = bands[b]
        band.ckey = band.team * 1000 + (band.classId or 0)
        ctot[band.ckey] = (ctot[band.ckey] or 0) + band.total
    end
    for b = 1, #bands do bands[b].ctot = ctot[bands[b].ckey] end
    table.sort(bands, function(a, z)
        if a.team ~= z.team then
            if a.team == localTeam then return true end
            if z.team == localTeam then return false end
            return a.team < z.team
        end
        if a.ckey ~= z.ckey then
            if a.ctot ~= z.ctot then return a.ctot > z.ctot end
            return a.ckey < z.ckey
        end
        if a.total ~= z.total then return a.total > z.total end
        return a.name < z.name
    end)
    local b = 1
    while b <= #bands do
        local e = b
        while e < #bands and bands[e + 1].ckey == bands[b].ckey do e = e + 1 end
        for k = b, e do
            bands[k].tone = (e == b) and 0 or (-1 + 2 * (k - b) / (e - b))
        end
        b = e + 1
    end
    local pos = 0
    for k = 1, #bands do
        pos = (k > 1 and bands[k - 1].team == bands[k].team) and (pos + 1) or 0
        bands[k].stripe = (pos % 3) - 1
    end
end

function Presence.build(m)
    local tl = m and m.timeline
    if not (tl and tl.t and tl.p) then return nil end
    local n = #tl.t
    if n < 3 then return nil end
    local P = K.PRESENCE
    local Profile = BGMeter.Profile
    local bands = roster(m, tl)
    local nb = #bands
    if nb == 0 then return nil end

    local any = {}
    local vars = {}
    for a = 1, #P.variables do
        local name = P.variables[a]
        local parts = {}
        if name == "objective" then
            local kind = Profile and Profile.objective_kind(Profile.mode_key(m)) or nil
            local groups = kind and P.objective[kind] or nil
            local held = 0
            for gi = 1, #(groups or {}) do
                local from = #parts + 1
                for f = 1, #groups[gi] do
                    local part = gather(bands, groups[gi][f], n, any)
                    if part.max > 0 then parts[#parts + 1] = part end
                end
                if #parts >= from then
                    held = held + 1
                    for f = from, #parts do parts[f].w = 1 / (#parts - from + 1) end
                end
            end
            for f = 1, #parts do parts[f].w = parts[f].w / held end
        else
            local part = gather(bands, name, n, any)
            if part.max > 0 then
                part.w = 1
                parts[1] = part
            end
        end
        if #parts > 0 then
            local top = 0
            for b = 1, nb do
                local v = 0
                for f = 1, #parts do v = v + parts[f].w * parts[f].tot[b] / parts[f].max end
                bands[b].split[name] = (name == "objective") and v or parts[1].tot[b]
                if v > top then top = v end
            end
            if name == "objective" then
                for b = 1, nb do bands[b].split[name] = bands[b].split[name] / top end
            end
            vars[#vars + 1] = { name = name, parts = parts, top = top }
        end
    end
    if #vars == 0 then return nil end

    local t = tl.t
    local i0, i1
    for i = 1, n do
        if any[i] then
            i0 = i0 or i
            i1 = i
        end
    end
    if not i0 then return nil end

    local half = Presence.half_life(nb)
    local q = P.exponent
    local g = Presence.contrast()
    local seconds = math.max(1, (t[i1] - t[i0]) / 1000)
    local keep = { 1 }
    for i = 2, n do keep[i] = 2 ^ (-((t[i] - t[i - 1]) / 1000) / half) end
    local here = 0
    for b = 1, nb do
        if bands[b].first <= i0 then here = here + 1 end
    end

    local lev, acc = {}, {}
    for b = 1, nb do
        lev[b], acc[b] = {}, {}
        for i = 1, n do acc[b][i] = 0 end
    end
    for a = 1, #vars do
        local var = vars[a]
        for b = 1, nb do
            local out = lev[b]
            for i = 1, n do out[i] = 0 end
        end
        for f = 1, #var.parts do
            local part = var.parts[f]
            local coef = part.w / (part.max * var.top)
            local seed = (here > 0) and ((part.sum / seconds) * half / LN2 / here) or 0
            for b = 1, nb do
                add_levels(lev, part, b, coef, (bands[b].first <= i0) and seed or 0, n, i0, keep)
            end
        end
        for b = 1, nb do
            local out, sum = lev[b], acc[b]
            for i = 1, n do sum[i] = sum[i] + out[i] ^ q end
        end
    end

    local pauses = BGMeter.Match.pauses(m, math.max(1, t[n] or 1))
    local live, span = {}, 0
    for i = i0, n do
        local on = true
        if pauses and i > 1 then
            local from, to = t[i - 1], t[i]
            for p = 1, #pauses do
                if pauses[p].a <= from and to <= pauses[p].b then
                    on = false
                    break
                end
            end
        end
        live[i] = on
        if on then span = span + 1 end
    end
    if span == 0 then
        for i = i0, n do live[i] = true end
        span = n - i0 + 1
    end

    local inv = 1 / q
    for b = 1, nb do
        bands[b].peak, bands[b].peakAt, bands[b].total = 0, 1, 0
    end
    for i = 1, n do
        local sum = 0
        for b = 1, nb do
            local v = acc[b][i] ^ inv
            if g ~= 1 then v = v ^ g end
            acc[b][i] = v
            sum = sum + v
        end
        for b = 1, nb do
            local v = (sum > 0) and (acc[b][i] / sum) or (1 / nb)
            acc[b][i] = v
            if live[i] then
                local band = bands[b]
                band.total = band.total + v
                if v > band.peak then band.peak, band.peakAt = v, i end
            end
        end
    end
    for b = 1, nb do
        local band = bands[b]
        band.mean = band.total / span
        band.sh, band.rec = acc[b], nil
    end

    local localTeam = m.localTeam
    for b = 1, nb do
        if bands[b].isLocal then localTeam = bands[b].team end
    end
    arrange(bands, localTeam)
    local share, axes = {}, {}
    for b = 1, nb do
        share[b], bands[b].sh = bands[b].sh, nil
    end
    for a = 1, #vars do axes[a] = vars[a].name end
    return {
        n = n, t = t, tspan = math.max(1, t[n] or 1),
        nb = nb, bands = bands, share = share,
        axes = axes, old = (#axes == 1 and axes[1] == "damage"),
        first = i0, localTeam = localTeam, contrast = g,
        pauses = pauses, counted = span, half = half,
    }
end

function Presence.digest(m)
    local now = BGMeter.zenimax.api.now_ms
    local t0 = now and now() or 0
    local kb0 = collectgarbage("count")
    local model = Presence.model(m)
    if not model then return nil end
    local players = {}
    for b = 1, model.nb do
        local band = model.bands[b]
        players[band.name] = {
            a = math.floor(band.mean * 1000 + 0.5),
            k = math.floor(band.peak * 1000 + 0.5),
            i = band.peakAt,
        }
    end
    return {
        v = 1, q = K.PRESENCE.exponent, h = model.half, g = model.contrast,
        vars = table.concat(model.axes, ","), n = model.n, first = model.first, cn = model.counted, o = K.PRESENCE.objective_rule,
        ms = (now and now() or 0) - t0,
        kb = math.floor(collectgarbage("count") - kb0 + 0.5),
        p = players,
    }
end

function Presence.model(m)
    if not m then return nil end
    local hit = memo[m]
    local n = m.timeline and m.timeline.t and #m.timeline.t or 0
    if hit and hit.n == n then return hit.model or nil end
    local model = Presence.build(m)
    memo[m] = { n = n, model = model or false }
    return model
end

function Presence.forget(m)
    if m then memo[m] = nil end
end

local function bracket(t, n, j, tt)
    while j < n and t[j] < tt do j = j + 1 end
    local j0 = (j > 1) and (j - 1) or 1
    local u = 0
    if t[j] ~= t[j0] then
        u = (tt - t[j0]) / (t[j] - t[j0])
        if u < 0 then u = 0 elseif u > 1 then u = 1 end
    end
    return j, j0, u
end

local function sweep(model, cols, H, keep)
    local nb, n, t, tspan = model.nb, model.n, model.t, model.tspan
    local share, bands = model.share, model.bands
    local stride = nb + 1
    local edges = keep and {} or nil
    local rects = keep and { n = 0, b = {}, c0 = {}, c1 = {}, y0 = {}, y1 = {} } or { n = 0 }
    local lines = keep and { n = 0, c0 = {}, c1 = {}, y = {} } or { n = 0 }
    local run_c, run_y0, run_y1 = {}, {}, {}
    local line_c, line_y = {}, {}

    local function close_rect(k, last)
        local i = rects.n + 1
        rects.n = i
        if keep then
            rects.b[i], rects.c0[i], rects.c1[i] = k, run_c[k], last
            rects.y0[i], rects.y1[i] = run_y0[k], run_y1[k]
        end
        run_c[k] = nil
    end
    local function close_line(k, last)
        local i = lines.n + 1
        lines.n = i
        if keep then lines.c0[i], lines.c1[i], lines.y[i] = line_c[k], last, line_y[k] end
        line_c[k] = nil
    end

    local j = 1
    for c = 1, cols do
        local j0, u
        j, j0, u = bracket(t, n, j, (c - 0.5) / cols * tspan)
        local base = (c - 1) * stride
        local acc, y0 = 0, 0
        if keep then edges[base + 1] = 0 end
        for k = 1, nb do
            local s = share[k]
            acc = acc + s[j0] * (1 - u) + s[j] * u
            local y1 = (k == nb) and H or math.floor(acc * H + 0.5)
            if y1 < y0 then y1 = y0 elseif y1 > H then y1 = H end
            if keep then edges[base + k + 1] = y1 end
            if run_c[k] and (run_y0[k] ~= y0 or run_y1[k] ~= y1) then close_rect(k, c - 1) end
            if not run_c[k] and y1 > y0 then run_c[k], run_y0[k], run_y1[k] = c, y0, y1 end
            if k < nb and bands[k].team ~= bands[k + 1].team then
                if line_c[k] and line_y[k] ~= y1 then close_line(k, c - 1) end
                if not line_c[k] and y1 > 0 and y1 < H then line_c[k], line_y[k] = c, y1 end
            end
            y0 = y1
        end
    end
    for k = 1, nb do
        if run_c[k] then close_rect(k, cols) end
        if line_c[k] then close_line(k, cols) end
    end
    return { cols = cols, H = H, nb = nb, stride = stride, edges = edges, rects = rects, lines = lines }
end

function Presence.layout(model, cols, H)
    return sweep(model, cols, H, true)
end

function Presence.fit(model, H, max_cols)
    local P = K.PRESENCE
    local cols = P.columns[#P.columns]
    for i = 1, #P.columns do
        if not max_cols or P.columns[i] <= max_cols then
            local count = sweep(model, P.columns[i], H, false)
            if count.rects.n <= P.budget and count.lines.n <= P.line_budget then
                cols = P.columns[i]
                break
            end
        end
    end
    return sweep(model, cols, H, true)
end

function Presence.hit(lay, fx, fy)
    if not lay or fx < 0 or fx >= 1 or fy < 0 or fy >= 1 then return nil end
    local c = math.floor(fx * lay.cols) + 1
    local y = (1 - fy) * lay.H
    local base = (c - 1) * lay.stride
    for k = 1, lay.nb do
        if y >= lay.edges[base + k] and y < lay.edges[base + k + 1] then return k end
    end
    return nil
end

function Presence.share_at(model, k, tt)
    local j, j0, u = bracket(model.t, model.n, 1, tt)
    local s = model.share[k]
    return s[j0] * (1 - u) + s[j] * u
end

function Presence.color(band, by_team)
    local base
    local tone = band.tone or 0
    if by_team then
        base = BGMeter.Plot.style.team_color(band.team)
        tone = band.stripe or 0
    else
        base = K.COLOR.class[band.classId or 0] or K.COLOR.class_unknown
    end
    local f = K.PRESENCE.tone_step * tone
    if f < 0 then
        return base[1] * (1 + f), base[2] * (1 + f), base[3] * (1 + f)
    end
    return base[1] + (1 - base[1]) * f, base[2] + (1 - base[2]) * f, base[3] + (1 - base[3]) * f
end

BGMeter.Presence = Presence
