BGMeter = BGMeter or {}
local BGMeter = BGMeter
BGMeter.UI = BGMeter.UI or {}

local U = BGMeter.UI._win
local set_text, mk_button = U.set_text, U.mk_button
local TX = U.TX

local K = BGMeter.Constants
local F = BGMeter.Format
local P = BGMeter.Plot.primitives
local S = BGMeter.Plot.style
local Prefs = BGMeter.Prefs

local Panel = {}

local TELVAR = CURT_TELVAR_STONES
local LINK_SIZE = 32
local CLAIM_SIZE = 20
local GLINT = "EsoUI/Art/HUD/starburst.dds"

local stats = nil
local host = nil
local split_currency_row

local function clean(s)
    if not s or s == "" then return nil end
    return (tostring(s):gsub("%^.*$", ""))
end

local TROPHY_METAL = "bgmeter/assets/trophies/trophy_metal.dds"
local TROPHY_GLASS = "bgmeter/assets/trophies/trophy_glass.dds"
local TIERS = BGMeter.Standing.TIERS
Panel.TIERS = TIERS
Panel.TROPHY_METAL, Panel.TROPHY_GLASS = TROPHY_METAL, TROPHY_GLASS
local LEADERBOARD_ICON = "EsoUI/Art/Journal/journal_tabIcon_leaderboard_up.dds"
local VERTS = { VERTEX_POINTS_TOPLEFT, VERTEX_POINTS_TOPRIGHT, VERTEX_POINTS_BOTTOMLEFT, VERTEX_POINTS_BOTTOMRIGHT }
local WHITE = { 1, 1, 1 }

local function paint(ic, r, g, b)
    ic:SetColor(r, g, b, 1)
    if ic.SetVertexColors then
        for i = 1, 4 do ic:SetVertexColors(VERTS[i], r, g, b, 1) end
    end
end

function Panel.trophy_textures(tier)
    if tier.art then return tier.art, tier.art end
    return TROPHY_METAL, TROPHY_GLASS
end

function Panel.trophy_paint(metal, glass, tier)
    local mt, gt = Panel.trophy_textures(tier)
    metal:SetTexture(mt)
    glass:SetTexture(gt)
    local m = tier.metal or WHITE
    paint(metal, m[1], m[2], m[3])
    local gc = tier.glass or tier.col
    paint(glass, gc[1], gc[2], gc[3])
    glass:SetAlpha(tier.art and 0 or 1)
end

function Panel.trophy_fit(icon, size, zoom, point, rel, relPoint, x, y)
    local grow = size * ((zoom or 1) - 1)
    icon:ClearAnchors()
    icon:SetDimensions(size + grow, size + grow)
    icon:SetAnchor(point, rel, relPoint, x - ((point == LEFT) and grow / 2 or 0), y - grow / 2)
end

local FX = { name = "BGMeterStandingFx", ms = 40, on = false, t0 = 0, tier = nil, rank = 0, cup = nil }
local LEFT_W, RIGHT_W = 216, 126
local CUP_SMALL = 38
local SHOW = { max = 84, min = 60, pad = 10, y = 64 }
local BREATH_MS = 2600
local GLINT_MS = 3400
local GLINT_ON = 0.16
local SWEEP_FROM, SWEEP_TO = 0.16, 0.60
local SWEEP_WIDTH = 0.14
local SWEEP_FRAMES = 24

local function fx_now()
    return GetGameTimeMilliseconds()
end

local function trophy_tier(rank)
    return BGMeter.Standing.tier_of(rank)
end

function Panel.tier_of(rank) return trophy_tier(rank) end

local SWEEP_REST = 0.62
local SHEEN_ON = 0.30
local SHEEN_LAG = 900

local function shimmer(word, col, spot, u)
    local n = #word
    local parts = {}
    for i = 1, n do
        local d = ((i - 0.5) / n - u) / SWEEP_WIDTH
        local w = math.exp(-d * d)
        local rest = SWEEP_REST + (1 - SWEEP_REST) * w
        local c = {
            col[1] * rest + (spot[1] - col[1] * rest) * w,
            col[2] * rest + (spot[2] - col[2] * rest) * w,
            col[3] * rest + (spot[3] - col[3] * rest) * w,
        }
        parts[i] = "|c" .. F.hexc(c) .. word:sub(i, i)
    end
    return table.concat(parts) .. "|r"
end

local function word_text(st, tier, u)
    if u then return st.rankText .. " · " .. shimmer(tier.word, tier.col, WHITE, u) end
    return st.rankText .. " · |c" .. F.hexc(tier.col) .. tier.word .. "|r"
end

local function sweep_frames(st, tier)
    local frames = {}
    for f = 1, SWEEP_FRAMES do
        local u = (f - 1) / (SWEEP_FRAMES - 1) * 1.3 - 0.15
        frames[f] = word_text(st, tier, u)
    end
    frames.rest = word_text(st, tier, nil)
    return frames
end

local function glint_set(ic, u, side)
    if not ic then return end
    if u == nil then ic:SetHidden(true) return end
    local s = math.sin(math.pi * u)
    ic:SetAlpha(s)
    ic:SetScale(0.5 + 0.7 * s)
    ic:SetTextureRotation(u * math.pi * 0.5 * side)
    ic:SetHidden(false)
end

local function fx_clear(cup)
    if not cup then return end
    glint_set(cup.glint1, nil); glint_set(cup.glint2, nil)
    BGMeter.UI.cupfx.sheen_tick(cup.sheen, nil)
    cup.ps = BGMeter.UI.cupfx.stop(cup.ps)
    BGMeter.UI.cupfx.unload(cup.rig)
end

function Panel.podium_stop()
    if not FX.on then return end
    FX.on = false
    FX.tier = nil
    BGMeter.zenimax.events.unregister_update(FX.name)
    fx_clear(FX.cup)
    FX.cup = nil
end

local function fx_tick()
    local st = stats and stats.stand
    local cup = FX.cup
    local tier = FX.tier
    if not (st and cup and cup.glow and tier) or host.win:IsHidden() then Panel.podium_stop() return end
    local t = fx_now() - FX.t0
    local breath = 0.82 + 0.18 * math.sin(2 * math.pi * t / BREATH_MS)
    local col = tier.col
    cup.glow:SetColor(col[1], col[2], col[3], tier.glow * breath)
    local g = (t % GLINT_MS) / GLINT_MS
    if tier.sheen then
        local gs = ((t + SHEEN_LAG) % GLINT_MS) / GLINT_MS
        BGMeter.UI.cupfx.sheen_tick(cup.sheen, (gs < SHEEN_ON) and (gs / SHEEN_ON) or nil)
    end
    BGMeter.UI.cupfx.tick(cup.rig, t)
    glint_set(cup.glint1, (g < GLINT_ON) and (g / GLINT_ON) or nil, 1)
    local g2 = ((t + GLINT_MS / 2) % GLINT_MS) / GLINT_MS
    glint_set(cup.glint2, (FX.rank == 1 and g2 < GLINT_ON) and (g2 / GLINT_ON) or nil, -1)
    local frames = st.sweepFrames
    if frames then
        if g >= SWEEP_FROM and g < SWEEP_TO then
            local f = math.floor((g - SWEEP_FROM) / (SWEEP_TO - SWEEP_FROM) * SWEEP_FRAMES) + 1
            if f > SWEEP_FRAMES then f = SWEEP_FRAMES end
            if st.frame ~= f then
                st.frame = f
                set_text(st.label, frames[f])
            end
        elseif st.frame ~= 0 then
            st.frame = 0
            set_text(st.label, frames.rest)
        end
    end
end

local function fx_particles(cup, tier)
    cup.ps = BGMeter.UI.cupfx.stop(cup.ps)
    if tier.fx then
        local c = tier.col
        cup.ps = BGMeter.UI.cupfx.particles(cup.icon, tier.fx, c[1], c[2], c[3], 7)
        if cup.ps then cup.ps:Start() end
    end
    BGMeter.UI.cupfx.load(cup.rig, tier.recipe)
end

local function fx_start(tier, rank, cup)
    if FX.cup ~= cup then
        fx_clear(FX.cup)
        FX.cup = cup
        fx_particles(cup, tier)
    elseif FX.tier ~= tier or not FX.on then
        fx_particles(cup, tier)
    end
    FX.tier, FX.rank = tier, rank
    if FX.on then return end
    FX.on = true
    FX.t0 = fx_now()
    BGMeter.zenimax.events.register_update(FX.name, FX.ms, fx_tick)
    fx_tick()
end

function Panel.podium_on() return FX.on end

local function ensure_fx_controls(st)
    if st.glow then return end
    st.glow = P.icon(st.c, "bgmeter/assets/glow.dds")
    st.glow:SetAnchor(CENTER, st.icon, CENTER, 0, 0)
    st.glow:SetDimensions(64, 64)
    st.glow:SetBlendMode(TEX_BLEND_MODE_ADD)
    st.glow:SetDrawLevel(1)
    st.glass = P.icon(st.c, TROPHY_GLASS)
    st.glass:SetAnchorFill(st.icon)
    st.glass:SetDrawLevel(1)
    st.icon:SetDrawLevel(5)
    st.sheen = BGMeter.UI.cupfx.sheen(st.c, st.icon, TROPHY_METAL, 6)
    st.rig = BGMeter.UI.cupfx.rig(st.c, st.icon, 6, 2)
    st.glint1 = P.icon(st.c, GLINT)
    st.glint1:SetDimensions(14, 14)
    st.glint1:SetAnchor(CENTER, st.icon, TOPRIGHT, -8, 7)
    st.glint2 = P.icon(st.c, GLINT)
    st.glint2:SetDimensions(10, 10)
    st.glint2:SetAnchor(CENTER, st.icon, BOTTOMLEFT, 9, -9)
    for _, ic in ipairs({ st.glint1, st.glint2 }) do
        ic:SetBlendMode(TEX_BLEND_MODE_ADD)
        ic:SetDrawLevel(6)
        ic:SetHidden(true)
    end
end

local function showcase_size()
    local gap = host.win:GetWidth() - 2 * (host.inset_pad + 2) - LEFT_W - RIGHT_W
    local size = math.floor(math.min(SHOW.max, gap - 2 * SHOW.pad))
    if size < SHOW.min then return 0, gap end
    return size, gap
end

local function showcase_hide()
    local show = stats.show
    if not show then return end
    if FX.cup == show then
        fx_clear(show)
        FX.cup = nil
    end
    show.c:SetHidden(true)
end

local function showcase_paint(tier)
    local size, gap = showcase_size()
    if size == 0 then
        showcase_hide()
        return nil
    end
    local show = stats.show
    if not show then
        show = { c = BGMeter.zenimax.ui.create_control(nil, host.win, CT_CONTROL), size = 0 }
        show.icon = P.icon(show.c)
        show.icon:SetAnchor(CENTER, show.c, CENTER, 0, 0)
        ensure_fx_controls(show)
        stats.show = show
    end
    if show.size ~= size or show.gap ~= gap then
        if FX.cup == show then
            fx_clear(show)
            FX.cup = nil
        end
        show.size, show.gap = size, gap
        local k = size / CUP_SMALL
        show.c:ClearAnchors()
        show.c:SetDimensions(size, size)
        show.c:SetAnchor(CENTER, host.win, TOPLEFT, host.inset_pad + 2 + LEFT_W + gap / 2, host.head_h + SHOW.y)
        local halo = math.min(64 * k, gap + 2 * SHOW.pad)
        show.glow:SetDimensions(halo, halo)
        show.glint1:SetDimensions(14 * k, 14 * k)
        show.glint1:ClearAnchors()
        show.glint1:SetAnchor(CENTER, show.icon, TOPRIGHT, -8 * k, 7 * k)
        show.glint2:SetDimensions(10 * k, 10 * k)
        show.glint2:ClearAnchors()
        show.glint2:SetAnchor(CENTER, show.icon, BOTTOMLEFT, 9 * k, -9 * k)
    end
    show.glass:SetHidden(false)
    Panel.trophy_paint(show.icon, show.glass, tier)
    Panel.trophy_fit(show.icon, size, tier.zoom, CENTER, show.c, CENTER, 0, 0)
    show.sheen:SetTexture((Panel.trophy_textures(tier)))
    local col = tier.col
    show.glow:SetColor(col[1], col[2], col[3], tier.glow)
    show.glow:SetHidden(false)
    show.c:SetHidden(false)
    return show
end

local vet_dirty = true

local function same(st, a, b, c, d, e, f, g)
    if st._k1 == a and st._k2 == b and st._k3 == c and st._k4 == d and st._k5 == e and st._k6 == f and st._k7 == g and st._keyed then
        return true
    end
    st._k1, st._k2, st._k3, st._k4, st._k5, st._k6, st._k7, st._keyed = a, b, c, d, e, f, g, true
    return false
end

function Panel.mark_vet_dirty() vet_dirty = true end

function Panel.stats() return stats end

local function refresh_ava()
    local A = BGMeter.zenimax.api
    local st = stats.ava
    local rank = A.get_ava_rank()
    if not (rank and rank > 0) then st.c:SetHidden(true) return end
    st.c:SetHidden(false)
    local gender = A.get_gender() or 1
    local pts = A.get_ava_rank_points() or 0
    local base = A.get_ava_points_needed(rank) or 0
    local nextNeed = A.get_ava_points_needed(rank + 1)
    if same(st, rank, gender, pts, base, nextNeed) then return end
    local rname = clean(A.get_ava_rank_name(gender, rank)) or "?"
    if st.icon then st.icon:SetTexture(A.get_ava_rank_icon(rank) or "") end
    set_text(st.label, string.format("%s  %d", rname, rank))
    if nextNeed and nextNeed > pts then
        st.tip = string.format("Alliance War rank %d\n%s AP to the next rank", rank, F.commas(nextNeed - pts))
    else
        st.tip = string.format("Alliance War rank %d", rank)
    end
    if st.bar then
        if nextNeed and nextNeed > base then
            local pct = math.max(0, math.min(1, (pts - base) / (nextNeed - base)))
            U.inset_bar_set(st.bar, pct, K.COLOR.gold, st.barW)
            st.bar.container:SetHidden(false)
        else
            st.bar.container:SetHidden(true)
        end
    end
end

local function refresh_vet()
    local A = BGMeter.zenimax.api
    local st = stats.vet
    if not vet_dirty and st._seen then return end
    vet_dirty, st._seen = false, true
    local snap = BGMeter.Veterancy and BGMeter.Veterancy.snapshot()
    if st.link then st.link:SetHidden(not (snap and snap.rank)) end
    if not (snap and snap.rank) then st.c:SetHidden(true) return end
    st.c:SetHidden(false)
    if st.icon then
        st.icon:SetTexture(A.get_veterancy_rank_icon(snap.iconRank or snap.rank, snap.seasonId)
            or snap.rankIcon or "")
    end
    local laps = snap.laps or 0
    set_text(st.label, string.format("%s  %d%s", clean(snap.rankTitle) or "Veterancy", snap.rank,
        laps > 0 and (" ×" .. laps) or ""))
    local waiting = snap.claimable or 0
    if st.claim then
        st.claim:SetHidden(waiting <= 0)
        st.claim_tip = string.format("Claim your veterancy rewards (%d waiting)", waiting)
        st.label:ClearAnchors()
        st.label:SetAnchor(TOPLEFT, st.c, TOPLEFT, st.textX, 3)
        st.label:SetAnchor(TOPRIGHT, st.c, TOPRIGHT, waiting > 0 and -(LINK_SIZE + CLAIM_SIZE + 4) or -(LINK_SIZE + 2), 3)
    end
    local season = clean(snap.seasonName)
    local seasonLine = season and ("\n" .. season) or ""
    if snap.tierTotal and snap.tierTotal > 0 then
        st.tip = string.format("Veterancy rank %d%s\n%s / %s to the next %s%s",
            snap.rank, laps > 0 and string.format("  ·  max rank, reward ×%d", laps) or "",
            F.commas(snap.progressToNext or 0), F.commas(snap.tierTotal),
            snap.pastMax and "reward" or "rank", seasonLine)
    else
        st.tip = string.format("Veterancy rank %d%s", snap.rank, seasonLine)
    end
    if st.bar then
        if snap.percent then
            local pct = math.max(0, math.min(1, snap.percent))
            U.inset_bar_set(st.bar, pct, K.COLOR.veterancy, st.barW)
            st.bar.container:SetHidden(false)
        else
            st.bar.container:SetHidden(true)
        end
    end
end

local function refresh_standing()
    local st = stats.stand
    local sv = BGMeter.zenimax.savedvars.get()
    local standing = sv and sv.standing
    local demo = BGMeter.UI.menu and BGMeter.UI.menu._demo_rank
    if demo then standing = { rank = demo, score = 123456 } end
    st.c:SetHidden(false)
    if st.link then st.link:SetHidden(false) end
    if same(st, standing and standing.rank or 0, standing and standing.score or 0, demo or 0, Prefs.get("animate") and 1 or 0, showcase_size()) then
        if st.tier and not FX.on and Prefs.get("animate") then fx_start(st.tier, st.rankNum, st.stage or st) end
        return
    end
    st.tier, st.rankNum, st.stage = nil, 0, nil
    if standing and (standing.rank or 0) > 0 then
        local tier = trophy_tier(standing.rank)
        st.tier, st.rankNum = tier, standing.rank
        if st.icon then
            local tierTag = ""
            if tier then
                ensure_fx_controls(st)
                st.glass:SetHidden(false)
                Panel.trophy_paint(st.icon, st.glass, tier)
                Panel.trophy_fit(st.icon, CUP_SMALL, tier.snug, LEFT, st.c, LEFT, 0, 0)
                if st.sheen then st.sheen:SetTexture((Panel.trophy_textures(tier))) end
                local col = tier.col
                st.glow:SetColor(col[1], col[2], col[3], tier.glow)
                st.glow:SetHidden(false)
                st.rankText = "#" .. F.commas(standing.rank)
                st.sweepFrames = sweep_frames(st, tier)
                st.frame = 0
                st.stage = showcase_paint(tier) or st
                if Prefs.get("animate") then fx_start(tier, standing.rank, st.stage) else Panel.podium_stop() end
                tierTag = string.format(" · |c%s%s|r", F.hexc(col), tier.word)
            else
                Panel.podium_stop()
                showcase_hide()
                Panel.trophy_fit(st.icon, CUP_SMALL, 1, LEFT, st.c, LEFT, 0, 0)
                st.icon:SetTexture(LEADERBOARD_ICON)
                paint(st.icon, 1, 1, 1)
                if st.glow then st.glow:SetHidden(true) end
                if st.glass then st.glass:SetHidden(true) end
            end
            st.tierTag = tierTag
        end
        set_text(st.label, "#" .. F.commas(standing.rank) .. (st.tierTag or ""))
        S.color(st.label, K.COLOR.gold)
        st.tip = string.format("Competitive standing\nrating %s", F.commas(standing.score or 0))
    else
        Panel.podium_stop()
        showcase_hide()
        if st.icon then
            Panel.trophy_fit(st.icon, CUP_SMALL, 1, LEFT, st.c, LEFT, 0, 0)
            st.icon:SetTexture(LEADERBOARD_ICON)
            paint(st.icon, 1, 1, 1)
            if st.glow then st.glow:SetHidden(true) end
            if st.glass then st.glass:SetHidden(true) end
        end
        set_text(st.label, "unranked")
        S.color(st.label, K.COLOR.text_dim)
        if standing and (standing.score or 0) > 0 then
            st.tip = string.format("Competitive standing\nrating %s", F.commas(standing.score))
        else
            st.tip = "Competitive standing\nplay a ranked battleground to appear"
        end
    end
end

local SPLIT_W = 62
local SPLIT_ICON = 20

split_currency_row = function(on)
    local tv, jm = stats.telvar, stats.jerall
    if not (tv and jm) then return end
    local right = -(host.inset_pad + 2)
    local y = host.head_h + 30
    tv.c:ClearAnchors()
    jm.c:ClearAnchors()
    if on then
        tv.c:SetAnchor(TOPRIGHT, host.win, TOPRIGHT, right - SPLIT_W - 2, y)
        tv.c:SetWidth(SPLIT_W)
        jm.c:SetAnchor(TOPRIGHT, host.win, TOPRIGHT, right, y)
        jm.c:SetWidth(SPLIT_W)
        for _, st in ipairs({ tv, jm }) do
            if st.icon then st.icon:SetDimensions(SPLIT_ICON, SPLIT_ICON) end
            st.label:ClearAnchors()
            st.label:SetAnchor(LEFT, st.c, LEFT, SPLIT_ICON + 3, 0)
            st.label:SetAnchor(RIGHT, st.c, RIGHT, 0, 0)
        end
    else
        tv.c:SetAnchor(TOPRIGHT, host.win, TOPRIGHT, right, y)
        tv.c:SetWidth(RIGHT_W)
        if tv.icon then tv.icon:SetDimensions(26, 26) end
        tv.label:ClearAnchors()
        tv.label:SetAnchor(LEFT, tv.c, LEFT, 32, 0)
        tv.label:SetAnchor(RIGHT, tv.c, RIGHT, 0, 0)
        jm.c:SetHidden(true)
    end
end

local function refresh_currencies()
    local A = BGMeter.zenimax.api
    local C = BGMeter.zenimax.constants
    local st = stats.ap
    st.c:SetHidden(false)
    local ap = A.get_alliance_points() or 0
    if not same(st, ap) then
        if st.icon then st.icon:SetTexture(A.get_currency_icon(C.CURT_ALLIANCE_POINTS) or "") end
        set_text(st.label, F.commas(ap))
        st.tip = "Alliance Points"
    end

    local JM = A.jerall_currency and A.jerall_currency() or nil
    local split = (TELVAR ~= nil) and (JM ~= nil)
    if stats._split ~= split then
        stats._split = split
        split_currency_row(split)
    end

    st = stats.telvar
    if TELVAR then
        st.c:SetHidden(false)
        local tv = A.get_currency(TELVAR, C.CURRENCY_LOCATION_CHARACTER) or 0
        if not same(st, tv) then
            if st.icon then st.icon:SetTexture(A.get_currency_icon(TELVAR) or "") end
            set_text(st.label, split and F.abbrev(tv) or F.commas(tv))
            st.tip = "Tel Var Stones\n" .. F.commas(tv)
        end
    else
        st.c:SetHidden(true)
    end

    st = stats.jerall
    if JM then
        st.c:SetHidden(false)
        local jm = A.get_currency(JM, C.CURRENCY_LOCATION_CHARACTER) or 0
        if not same(st, jm) then
            if st.icon then st.icon:SetTexture(A.get_currency_icon(JM) or "") end
            set_text(st.label, split and F.abbrev(jm) or F.commas(jm))
            local nm = A.get_currency_name(JM, false, false)
            st.tip = ((nm and nm ~= "") and nm or "Jerall Marks") .. "\n" .. F.commas(jm)
        end
    else
        st.c:SetHidden(true)
    end
end

local function refresh_session()
    local st = stats.session
    local sess = BGMeter.Session
    local lrev = BGMeter.Ledger and BGMeter.Ledger.rev and BGMeter.Ledger.rev() or 0
    local hrev = BGMeter.History.rev and BGMeter.History.rev() or 0
    if same(st, sess and sess.matches or 0, sess and sess.wins or 0, sess and sess.losses or 0, sess and sess.streak or 0, sess and sess.ap or 0, sess and sess.xp or 0, lrev * 100003 + hrev) then
        st.c:SetHidden(false)
        return
    end
    if sess and sess.matches > 0 then
        if (sess.streak or 0) >= 2 then
            set_text(st.label, string.format("%dW-%dL  ·  %dx streak", sess.wins, sess.losses, sess.streak))
        else
            set_text(st.label, string.format("%dW-%dL tonight", sess.wins, sess.losses))
        end
        local col = K.COLOR.text_dim
        if sess.wins > sess.losses then col = K.COLOR.heal
        elseif sess.losses > sess.wins then col = K.COLOR.accent end
        S.color(st.label, col)
        st.tip = string.format("This play session\n%d battlegrounds%s\n%s AP  ·  %s XP earned",
            sess.matches,
            (sess.streak or 0) >= 2 and string.format("\n%d wins in a row", sess.streak) or "",
            F.commas(sess.ap), F.commas(sess.xp))
    else
        local tot = BGMeter.Ledger and BGMeter.Ledger.totals() or { n = 0, w = 0, l = 0, t = 0 }
        local n, aw, al = tot.n, tot.w, tot.l
        if n == 0 then
            local Hist = BGMeter.History
            n = Hist.count()
            for i = 1, n do
                local m = Hist.get(i)
                if m.result == "WIN" then aw = aw + 1 elseif m.result == "LOSS" then al = al + 1 end
            end
        end
        if n > 0 then
            set_text(st.label, string.format("%dW-%dL all time", aw, al))
            local col = K.COLOR.text_dim
            if aw > al then col = K.COLOR.heal elseif al > aw then col = K.COLOR.accent end
            S.color(st.label, col)
            st.tip = string.format("Every battleground recorded since the ledger began\n%d battles%s\nNo battles yet this session", n,
                (tot.t > 0) and string.format("  ·  %d tied", tot.t) or "")
        else
            set_text(st.label, "no battles yet")
            S.color(st.label, K.COLOR.text_dim)
            st.tip = "This play session (since login)"
        end
    end
    st.c:SetHidden(false)
end

local function refresh_balance()
    local st = stats.balance
    local Ledger = BGMeter.Ledger
    if not (st and Ledger and Ledger.recent_balance) then return end
    if same(st, Ledger.rev and Ledger.rev() or 0, BGMeter.History.rev and BGMeter.History.rev() or 0) then return end
    local recent, rn = Ledger.recent_balance(20)
    if not recent then
        st.c:SetHidden(true)
        return
    end
    st.c:SetHidden(false)
    if st.icon then
        st.icon:SetTexture(BGMeter.Icons.BALANCE)
        st.icon:SetColor(K.COLOR.text[1], K.COLOR.text[2], K.COLOR.text[3], 1)
    end
    local score = math.floor(recent + 0.5)
    set_text(st.label, string.format("balance %d", score))
    S.color(st.label, U.balance_color(score))
    local all = Ledger.balance()
    local lines = {
        string.format("Match balance, your last %d %s: %d / 100", rn, (rn == 1) and "match" or "matches", score),
    }
    if all.n > 0 then
        lines[#lines + 1] = string.format("all time %d over %d matches%s%s", math.floor(all.avg + 0.5), all.n,
            all.wavg and string.format("  ·  wins %d", math.floor(all.wavg + 0.5)) or "",
            all.lavg and string.format("  ·  losses %d", math.floor(all.lavg + 0.5)) or "")
    end
    st.tip = table.concat(lines, "\n")
end

function Panel.refresh()
    if not stats then return end
    refresh_ava()
    refresh_vet()
    refresh_standing()
    refresh_currencies()
    refresh_session()
    refresh_balance()
end

local function make_stat(pw, rowi, right, withIcon, withBar, link)
    local c = BGMeter.zenimax.ui.create_control(nil, pw, CT_CONTROL)
    local rowH = right and 28 or 38
    local iconS = right and 26 or 38
    local pad = right and 6 or 9
    c:SetHeight(rowH)
    c:SetMouseEnabled(true)
    local y = host.head_h + (rowi - 1) * (right and 30 or 40)
    if right then
        c:SetAnchor(TOPRIGHT, pw, TOPRIGHT, -(host.inset_pad + 2), y)
        c:SetWidth(RIGHT_W)
    else
        c:SetAnchor(TOPLEFT, pw, TOPLEFT, host.inset_pad + 2, y)
        c:SetWidth(LEFT_W)
    end
    local st = { c = c }
    if withIcon then
        st.icon = P.icon(c)
        st.icon:SetDimensions(iconS, iconS)
        st.icon:SetAnchor(LEFT, c, LEFT, 0, 0)
    end
    local textX = withIcon and (iconS + pad) or 2
    st.label = P.label(c, right and S.FONT.small or S.FONT.row, K.COLOR.text)
    U.clamp_line(st.label)
    local linkInset = link and -(LINK_SIZE + 2) or 0
    if withBar then
        st.label:SetAnchor(TOPLEFT, c, TOPLEFT, textX, 3)
        st.label:SetAnchor(TOPRIGHT, c, TOPRIGHT, linkInset, 3)
        st.label:SetHeight(20)
        if link then
            st.link = mk_button(c, link.tx, LINK_SIZE, link.fn, link.tip)
            st.link:SetAnchor(RIGHT, c, RIGHT, 4, 0)
            st.link:SetHidden(true)
            if link.claim then
                st.textX = textX
                st.claim = mk_button(c, TX.satchel, CLAIM_SIZE, link.claim, nil)
                st.claim:SetAnchor(TOPRIGHT, c, TOPRIGHT, -(LINK_SIZE + 2), 1)
                st.claim:SetHidden(true)
                st.claim:SetHandler("OnMouseEnter", function(b)
                    if U.card_show then U.card_show(b, BOTTOM, st.claim_tip or "") end
                end)
                st.claim:SetHandler("OnMouseExit", function()
                    if U.card_hide then U.card_hide() end
                end)
            end
        end
        st.bar = U.inset_bar(c)
        st.bar.container:SetAnchor(BOTTOMLEFT, c, BOTTOMLEFT, textX, -3)
        st.bar.container:SetAnchor(BOTTOMRIGHT, c, BOTTOMRIGHT, linkInset, -3)
        st.bar.container:SetHeight(9)
        st.barW = LEFT_W - textX + linkInset
    else
        st.label:SetAnchor(LEFT, c, LEFT, textX, 0)
        st.label:SetAnchor(RIGHT, c, RIGHT, linkInset, 0)
        st.label:SetHeight(rowH)
        if link then
            st.link = mk_button(c, link.tx, LINK_SIZE, link.fn, link.tip)
            st.link:SetAnchor(RIGHT, c, RIGHT, 4, 0)
            st.link:SetHidden(true)
        end
    end
    c:SetHandler("OnMouseEnter", function()
        if st.tip and U.card_show then U.card_show(c, BOTTOM, st.tip) end
    end)
    c:SetHandler("OnMouseExit", function()
        if U.card_hide then U.card_hide() end
    end)
    return st
end

function Panel.build(pw, opts)
    host = { win = pw, head_h = opts.head_h, inset_pad = opts.inset_pad }
    stats = {
        ava     = make_stat(pw, 1, false, true, true),
        vet     = make_stat(pw, 2, false, true, true, { tx = TX.vet, fn = opts.open_veterancy, tip = "View veterancy",
                                                      claim = opts.claim_veterancy }),
        stand   = make_stat(pw, 3, false, true, false, { tx = TX.board, fn = opts.open_leaderboard, tip = "View competitive leaderboard" }),
        ap      = make_stat(pw, 1, true, true),
        telvar  = make_stat(pw, 2, true, true),
        jerall  = make_stat(pw, 2, true, true),
        session = make_stat(pw, 3, true, false),
        balance = make_stat(pw, opts.session_y and 3 or 4, true, true),
    }
    stats.jerall.c:SetHidden(true)
    if opts.session_y then
        local c = stats.session.c
        c:ClearAnchors()
        c:SetAnchor(BOTTOMRIGHT, pw, BOTTOMRIGHT, -(host.inset_pad + 2), opts.session_y)
        stats.session.label:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
    end
    for _, key in ipairs({ "ap", "telvar", "jerall" }) do
        local lbl = stats[key].label
        lbl:SetFont(S.FONT.row)
    end
    return stats
end

function Panel.stats() return stats end

function Panel.stat_text(key) return stats and stats[key] and stats[key].label:GetText() or nil end

function Panel.stat_link_hidden(key)
    local st = stats and stats[key]
    return not (st and st.link) or st.link:IsHidden()
end

function Panel.stat_link_texture(key)
    local st = stats and stats[key]
    return st and st.link and st.link._tex_normal or nil
end

function Panel.stat_claim_hidden(key)
    local st = stats and stats[key]
    return not (st and st.claim) or st.claim:IsHidden()
end

function Panel.stat_claim_tip(key)
    local st = stats and stats[key]
    return st and st.claim_tip or nil
end

BGMeter.UI.panel = Panel
