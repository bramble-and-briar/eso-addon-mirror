BGMeter = BGMeter or {}
local BGMeter = BGMeter

local U = BGMeter.UI._win
local W = U.W
local SEC = U.SEC
local set_text, set_count, set_bar, pop, hide_all, hit_proxy = U.set_text, U.set_count, U.set_bar, U.pop, U.hide_all, U.hit_proxy

local K = BGMeter.Constants
local L = BGMeter.Constants.LAYOUT
local F = BGMeter.Format
local P = BGMeter.Plot.primitives
local S = BGMeter.Plot.style
local Bar = BGMeter.Plot.bar
local Icons = BGMeter.Icons
local Prefs = BGMeter.Prefs

local MEDAL_PERROW, MEDAL_STEP, MEDAL_CAP = 7, 24, 14
local SHARE_SIZE = 26
local SHARE_COLS = 3
local SHARE_ROW_GAP = 4
local SHARE_MIN_FREE = 60
local EFF_BOTTOM = 281
local STAND_H = 70
local STAND_CUP_H = 112
local STAND_CUP, STAND_GLOW, STAND_TEXT_X = 72, 120, 84
local CUP_FX = "BGMeterHaulCupFx"
local CUP_SHEEN_MS, CUP_BREATH_MS = 1600, 2600

local function cup_tier(m)
    if not m or (m.competitive == false) or (m.competitive == nil and m.teamSize == nil and #m.battle > 10) then return nil end
    local st = m.standing
    local Pn = BGMeter.UI.panel
    if not (st and st.rank and st.rank > 0 and Pn and Pn.tier_of) then return nil end
    return Pn.tier_of(st.rank)
end

local function stand_h(m)
    return cup_tier(m) and STAND_CUP_H or STAND_H
end

local cup_fx = { on = false, tier = nil, t0 = 0, p = nil }

local function cup_fx_stop()
    if cup_fx.on then
        BGMeter.zenimax.events.unregister_update(CUP_FX)
        cup_fx.on = false
    end
    local p = cup_fx.p
    if p then
        local Fx = BGMeter.UI.cupfx
        Fx.sheen_tick(p.standSheen, nil)
        p.standPs = Fx.stop(p.standPs)
        Fx.unload(p.standRig)
    end
    cup_fx.tier = nil
end

local function cup_fx_tick()
    local p, tier = cup_fx.p, cup_fx.tier
    if not p or not tier or (W.win and W.win:IsHidden()) or p.standCup:IsHidden() then
        cup_fx_stop()
        return
    end
    local Fx = BGMeter.UI.cupfx
    local t = BGMeter.zenimax.api.now_ms() - cup_fx.t0
    if tier.sheen then
        local gs = (t % CUP_SHEEN_MS) / CUP_SHEEN_MS
        Fx.sheen_tick(p.standSheen, (gs < 0.5) and (gs / 0.5) or nil)
    end
    Fx.tick(p.standRig, t)
    local c = tier.col
    p.standGlow:SetColor(c[1], c[2], c[3], tier.glow * (0.80 + 0.20 * math.sin(2 * math.pi * t / CUP_BREATH_MS)))
end

local function cup_fx_start(p, tier)
    if cup_fx.on and cup_fx.tier == tier and cup_fx.p == p then return end
    cup_fx_stop()
    local Fx = BGMeter.UI.cupfx
    cup_fx.p, cup_fx.tier = p, tier
    local c = tier.col
    if tier.fx then
        p.standPs = Fx.particles(p.standCup, tier.fx, c[1], c[2], c[3], 8)
        if p.standPs then p.standPs:Start() end
    end
    Fx.load(p.standRig, tier.recipe)
    cup_fx.t0 = BGMeter.zenimax.api.now_ms()
    cup_fx.on = true
    BGMeter.zenimax.events.register_update(CUP_FX, 0, cup_fx_tick)
end

local function place_stand(p, big)
    if p.standBig == big then return end
    p.standBig = big
    local x = big and STAND_TEXT_X or 0
    local w = p.inner - x
    p.sep:ClearAnchors()
    p.sep:SetAnchor(BOTTOMLEFT, p.container, BOTTOMLEFT, p.pad, -(big and STAND_CUP_H or STAND_H))
    p.standHeading:ClearAnchors()
    p.standHeading:SetAnchor(TOPLEFT, p.sep, BOTTOMLEFT, x, 8)
    p.standHeading:SetDimensions(w, 16)
    p.standHeading:SetHorizontalAlignment(big and TEXT_ALIGN_LEFT or TEXT_ALIGN_CENTER)
    p.standRank:ClearAnchors()
    p.standSub:ClearAnchors()
    if big then
        p.standRank:SetAnchor(TOPLEFT, p.standHeading, BOTTOMLEFT, 0, 6)
        p.standRank:SetDimensions(w, 30)
        p.standRank:SetHorizontalAlignment(TEXT_ALIGN_LEFT)
        p.standSub:SetAnchor(TOPLEFT, p.standRank, BOTTOMLEFT, 0, 2)
        p.standSub:SetDimensions(w, 18)
    else
        local half = math.floor(p.inner * 0.5) - 5
        p.standRank:SetAnchor(TOPLEFT, p.standHeading, BOTTOMLEFT, 0, 2)
        p.standRank:SetDimensions(half, 30)
        p.standRank:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
        p.standSub:SetAnchor(TOPLEFT, p.standRank, TOPRIGHT, 10, 0)
        p.standSub:SetDimensions(p.inner - half, 30)
    end
end
local SHARE_KEYS = { "dmg", "heal", "kills", "taken", "obj", "medals" }
local RINGS_H = SHARE_ROW_GAP + 2 * (SHARE_SIZE + SHARE_ROW_GAP)
local MINI_GAP = 10
local RADAR_MIN = 110
local ARCH_H = 28
local MEDAL = 28
local ICE = { 0.72, 0.90, 1.00 }
local MVP_PULSE = { name = "BGMeterHaulMvp", ms = 50, on = false, t0 = 0 }
local MVP_PULSE_MS = 2400

local function mvp_pulse_stop()
    if not MVP_PULSE.on then return end
    MVP_PULSE.on = false
    BGMeter.zenimax.events.unregister_update(MVP_PULSE.name)
end

local function mvp_pulse_tick()
    local p = W.haul
    local g = p and p.mvpGlow
    if not g or g:IsHidden() or (W.win and W.win:IsHidden()) then mvp_pulse_stop() return end
    local t = GetGameTimeMilliseconds() - MVP_PULSE.t0
    g:SetColor(ICE[1], ICE[2], ICE[3], 0.45 + 0.30 * math.sin(2 * math.pi * t / MVP_PULSE_MS))
end

local function mvp_pulse_start()
    if MVP_PULSE.on then return end
    MVP_PULSE.on = true
    MVP_PULSE.t0 = GetGameTimeMilliseconds()
    BGMeter.zenimax.events.register_update(MVP_PULSE.name, MVP_PULSE.ms, mvp_pulse_tick)
end
local MINI_OUTER_MIN = 130
local function gold_line() return { K.COLOR.gold[1], K.COLOR.gold[2], K.COLOR.gold[3], 0.22 } end
local flag_col_spec, caps_count = U.flag_col_spec, U.caps_count
local Donut = BGMeter.Plot.donut
local SHARE_TRACK = { 0.50, 0.50, 0.56, 0.28 }

local medal_card = nil

local function build_medal_card()
    if medal_card then return medal_card end
    local root = BGMeter.zenimax.ui.create_control(nil, W.win, CT_CONTROL)
    root:SetDimensions(280, 96)
    root:SetDrawLevel(30)
    root:SetDrawTier(DT_HIGH)
    root:SetHidden(true)

    local bg = P.rect(root, { K.COLOR.bg[1], K.COLOR.bg[2], K.COLOR.bg[3], 0.98 })
    bg:SetAnchorFill(root)
    P.frame_thin(root):SetAnchorFill(root)

    local strip = P.rect(root, K.COLOR.gold)
    strip:SetAnchor(TOPLEFT, root, TOPLEFT, 4, 4)
    strip:SetAnchor(BOTTOMLEFT, root, BOTTOMLEFT, 4, -4)
    strip:SetWidth(2)

    local icon = P.icon(root)
    icon:SetDimensions(40, 40)
    icon:SetAnchor(TOPLEFT, root, TOPLEFT, 14, 12)

    local name = P.label(root, S.FONT.header, K.COLOR.text)
    U.clamp_line(name)
    name:SetAnchor(TOPLEFT, root, TOPLEFT, 64, 12)
    name:SetDimensions(202, 20)

    local count = P.label(root, S.FONT.small, K.COLOR.gold)
    count:SetAnchor(TOPLEFT, root, TOPLEFT, 64, 34)
    count:SetDimensions(202, 14)

    local cond = P.label(root, S.FONT.small, K.COLOR.text_dim)
    cond:SetAnchor(TOPLEFT, root, TOPLEFT, 14, 60)
    cond:SetWidth(252)

    local reward = P.label(root, S.FONT.small, K.COLOR.gold)
    reward:SetDimensions(252, 14)

    medal_card = { root = root, icon = icon, name = name, count = count, cond = cond, reward = reward }
    return medal_card
end

local function hide_medal_card()
    if medal_card then medal_card.root:SetHidden(true) end
end

local function show_medal_card(mi)
    local id = mi.bgmMedalId
    local n = mi.bgmMedalCount or 1
    BGMeter.Log.debug("medal hover: id=%s x%d", tostring(id), n)
    local info = id and Icons.medal_info(id) or nil
    if not info then return end
    local c = build_medal_card()

    c.icon:SetTexture(info.icon)
    set_text(c.name, info.name)
    set_text(c.count, (n > 1) and ("earned x" .. n) or "earned this match")

    local ch = 0
    if info.condition and info.condition ~= "" then
        set_text(c.cond, info.condition)
        ch = math.max(14, c.cond:GetTextHeight())
    else
        set_text(c.cond, "")
    end
    c.cond:SetHeight(ch)

    local rtext = (info.reward and info.reward > 0)
        and string.format("+%s score%s", F.commas(info.reward), n > 1 and " each" or "") or ""
    set_text(c.reward, rtext)
    c.reward:ClearAnchors()
    c.reward:SetAnchor(TOPLEFT, c.cond, BOTTOMLEFT, 0, 4)

    c.root:SetHeight(math.max(60 + ch + ((rtext ~= "") and 22 or 6), 64))
    c.root:ClearAnchors()
    c.root:SetAnchor(TOPRIGHT, mi, TOPLEFT, -10, -6)
    c.root:SetHidden(false)
end

local function build_haul(win)
    local p = {}
    local PAD = 16
    local INNER = L.haul_w - 2 * PAD

    p.container = BGMeter.zenimax.ui.create_control(nil, win, CT_CONTROL)
    p.container:SetAnchor(TOPRIGHT, win, TOPRIGHT, -L.margin, L.header_h)
    p.container:SetAnchor(BOTTOMRIGHT, win, BOTTOMRIGHT, -L.margin, -L.footer_h)
    p.container:SetWidth(L.haul_w)

    p.bd = P.backdrop(p.container)
    p.bd:SetAnchorFill(p.container)
    P.frame_thin(p.container):SetAnchorFill(p.container)

    p.heading = P.label(p.container, S.FONT.header, K.COLOR.gold)
    p.heading:SetText("YOUR HAUL")
    p.heading:SetAnchor(TOP, p.container, TOP, 0, 14)
    p.heading:SetHidden(true)

    p.vetIcon = P.icon(p.container)
    p.vetIcon:SetDimensions(46, 46)
    p.vetIcon:SetAnchor(TOPLEFT, p.container, TOPLEFT, PAD, 16)

    p.vetTitle = P.label(p.container, S.FONT.row, K.COLOR.veterancy)
    U.clamp_line(p.vetTitle)
    p.vetTitle:SetAnchor(TOPLEFT, p.vetIcon, TOPRIGHT, 12, 6)
    p.vetTitle:SetDimensions(INNER - 64, 22)
    p.vetTitle:SetVerticalAlignment(TEXT_ALIGN_CENTER)

    p.vetTier = P.label(p.container, S.FONT.small, K.COLOR.text_dim)
    U.clamp_line(p.vetTier)
    p.vetTier:SetAnchor(TOPLEFT, p.vetTitle, BOTTOMLEFT, 0, 8)
    p.vetTier:SetDimensions(INNER - 64, 18)

    p.track = Bar.create(p.container)
    p.track.container:SetAnchor(TOPLEFT, p.vetIcon, BOTTOMLEFT, 0, 10)
    p.track.container:SetDimensions(INNER, 12)

    p.vetDelta = P.label(p.container, S.FONT.small, K.COLOR.veterancy)
    U.clamp_line(p.vetDelta)
    p.vetDelta:SetAnchor(TOPLEFT, p.track.container, BOTTOMLEFT, 0, 8)
    p.vetDelta:SetDimensions(INNER, 16)

    p.div1 = P.rect(p.container, gold_line())
    p.div1:SetAnchor(TOPLEFT, p.vetDelta, BOTTOMLEFT, 0, 8)
    p.div1:SetDimensions(INNER, 1)

    local VAL_W = 74
    local NAME_W = INNER - 22 - 8 - VAL_W - 4
    local function receipt_line(anchorTo, dy, iconTex)
        local icon = P.icon(p.container, iconTex)
        icon:SetDimensions(22, 22)
        icon:SetAnchor(TOPLEFT, anchorTo, BOTTOMLEFT, 0, dy)
        local name = P.label(p.container, S.FONT.row, K.COLOR.text_dim)
        name:SetAnchor(LEFT, icon, RIGHT, 8, 0)
        name:SetDimensions(NAME_W, 22)
        name:SetVerticalAlignment(TEXT_ALIGN_CENTER)
        local val = P.label(p.container, S.FONT.row, K.COLOR.gold)
        val:SetAnchor(LEFT, name, RIGHT, 4, 0)
        val:SetDimensions(VAL_W, 22)
        val:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
        val:SetVerticalAlignment(TEXT_ALIGN_CENTER)
        return { icon = icon, name = name, val = val }
    end
    p.ap = receipt_line(p.div1, 8, Icons.ap()); p.ap.name:SetText("Alliance Pts")
    p.xp = receipt_line(p.ap.icon, 8, Icons.XP); p.xp.name:SetText("Experience")
    p.cp = receipt_line(p.xp.icon, 8, Icons.CP); p.cp.name:SetText("Champion Pts")

    p.medalLabel = P.label(p.container, S.FONT.row, K.COLOR.text_dim)
    U.clamp_line(p.medalLabel)
    p.medalLabel:SetText("Medals")
    p.div2 = P.rect(p.container, gold_line())
    p.div2:SetAnchor(TOPLEFT, p.cp.icon, BOTTOMLEFT, 0, 8)
    p.div2:SetDimensions(INNER, 1)
    p.medalLabel:SetAnchor(TOPLEFT, p.div2, BOTTOMLEFT, 0, 0)
    p.medalLabel:SetDimensions(INNER, 0)
    p.medalLabel:SetHidden(true)
    p.medalIcons = {}
    p.medalBadges = {}
    for i = 1, MEDAL_CAP do
        local col = (i - 1) % MEDAL_PERROW
        local rowN = math.floor((i - 1) / MEDAL_PERROW)
        local mi = P.icon(p.container)
        mi:SetDimensions(22, 22)
        mi:SetAnchor(TOPLEFT, p.medalLabel, BOTTOMLEFT, col * MEDAL_STEP, 6 + rowN * MEDAL_STEP)
        mi:SetHidden(true)
        p.medalIcons[i] = mi

        local badge = P.label(p.container, S.FONT.small, K.COLOR.gold)
        badge:SetAnchor(BOTTOMRIGHT, mi, BOTTOMRIGHT, 3, 3)
        badge:SetDimensions(20, 12)
        badge:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
        badge:SetDrawLevel(5)
        badge:SetHidden(true)
        p.medalBadges[i] = badge
    end
    p.medalMore = P.label(p.container, S.FONT.small, K.COLOR.medal)
    p.medalMore:SetAnchor(TOPLEFT, p.medalLabel, BOTTOMLEFT, 0, 6 + 2 * MEDAL_STEP)

    p.div3 = P.rect(p.container, gold_line())
    p.div3:SetAnchor(TOPLEFT, p.medalLabel, BOTTOMLEFT, 0, 14 + 2 * MEDAL_STEP)
    p.div3:SetDimensions(INNER, 1)

    p.share = {}
    local cellW = math.floor(INNER / SHARE_COLS)
    for i, key in ipairs(SHARE_KEYS) do
        local s = {}
        local col = (i - 1) % SHARE_COLS
        local row = math.floor((i - 1) / SHARE_COLS)
        s.donut = Donut.new("BGMeterShare" .. key, p.container, SHARE_SIZE, { track = SHARE_TRACK })
        s.donut:control():SetAnchor(TOPLEFT, p.div3, BOTTOMLEFT, col * cellW, SHARE_ROW_GAP + row * (SHARE_SIZE + SHARE_ROW_GAP))
        s.pct = P.label(p.container, S.FONT.small, K.COLOR.text)
        U.clamp_line(s.pct)
        s.pct:SetAnchor(TOPLEFT, s.donut:control(), TOPRIGHT, 4, 0)
        s.pct:SetDimensions(cellW - SHARE_SIZE - 6, 13)
        s.name = P.label(p.container, S.FONT.small, K.COLOR.text_dim)
        U.clamp_line(s.name)
        s.name:SetAnchor(TOPLEFT, s.donut:control(), TOPRIGHT, 4, 13)
        s.name:SetDimensions(cellW - SHARE_SIZE - 6, 12)
        s.hit = hit_proxy(s.donut:control())
        W.tip_dynamic(s.hit)
        p.share[key] = s
    end

    p.div4 = P.rect(p.container, gold_line())
    p.div4:SetAnchor(TOPLEFT, p.div3, BOTTOMLEFT, 0, RINGS_H + 6)
    p.div4:SetDimensions(INNER, 1)
    p.div4:SetHidden(true)

    p.radar = BGMeter.UI.radar.new(p.container, "haul.profile")
    p.radar:layout(INNER, RADAR_MIN)
    p.radar.root:SetHidden(true)
    p.radarSide = RADAR_MIN
    p.archetype = P.label(p.container, S.FONT.row, K.COLOR.gold)
    U.clamp_line(p.archetype)
    p.archetype:SetDimensions(INNER, ARCH_H)
    p.archetype:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    p.archetype:SetHidden(true)
    W.tip_dynamic(p.archetype)
    p.profileFor, p.profile, p.profileHover = nil, nil, nil

    p.sep = P.rect(p.container, gold_line())
    p.sep:SetAnchor(BOTTOMLEFT, p.container, BOTTOMLEFT, PAD, -STAND_H)
    p.sep:SetDimensions(INNER, 1)

    p.standHeading = P.label(p.container, S.FONT.small, K.COLOR.text_dim)
    p.standHeading:SetAnchor(TOPLEFT, p.sep, BOTTOMLEFT, 0, 8)
    p.standHeading:SetDimensions(INNER, 16)
    p.standHeading:SetHorizontalAlignment(TEXT_ALIGN_CENTER)

    p.standRank = P.label(p.container, S.FONT.big, K.COLOR.text)
    p.standRank:SetAnchor(TOPLEFT, p.standHeading, BOTTOMLEFT, 0, 2)
    p.standRank:SetDimensions(math.floor(INNER * 0.5) - 5, 30)
    p.standRank:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
    p.standRank:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    p.standGlow = P.icon(p.container, "bgmeter/assets/glow.dds")
    p.standGlow:SetDimensions(STAND_GLOW, STAND_GLOW)
    p.standGlow:SetBlendMode(TEX_BLEND_MODE_ADD)
    p.standGlow:SetDrawLevel(1)
    p.standGlow:SetHidden(true)
    p.standCupGlass = P.icon(p.container)
    p.standCupGlass:SetDimensions(STAND_CUP, STAND_CUP)
    p.standCupGlass:SetDrawLevel(2)
    p.standCupGlass:SetHidden(true)
    p.standCup = P.icon(p.container)
    p.standCup:SetDimensions(STAND_CUP, STAND_CUP)
    p.standCup:SetDrawLevel(6)
    p.standCup:SetHidden(true)
    p.standSheen = BGMeter.UI.cupfx.sheen(p.container, p.standCup, BGMeter.UI.panel.TROPHY_METAL, 7)
    p.standRig = BGMeter.UI.cupfx.rig(p.container, p.standCup, 7, 3)
    p.standHeading:SetDrawLevel(8)
    p.standRank:SetDrawLevel(8)
    p.pad, p.inner = PAD, INNER

    p.standSub = P.label(p.container, S.FONT.small, K.COLOR.text_dim)
    U.clamp_line(p.standSub)
    p.standSub:SetAnchor(TOPLEFT, p.standRank, TOPRIGHT, 10, 0)
    p.standSub:SetDimensions(INNER - math.floor(INNER * 0.5) - 5, 30)
    p.standSub:SetHorizontalAlignment(TEXT_ALIGN_LEFT)
    p.standSub:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    p.standSub:SetDrawLevel(8)

    W.tip_dynamic(p.standRank)
    p.medalHits = {}
    for i = 1, #p.medalIcons do
        local mi = p.medalIcons[i]
        local hit = hit_proxy(mi)
        hit:SetMouseEnabled(true)
        hit:SetHidden(true)
        hit:SetHandler("OnMouseEnter", function() show_medal_card(mi) end)
        hit:SetHandler("OnMouseExit", hide_medal_card)
        p.medalHits[i] = hit
    end
    return p
end

local SHARE_COLORS = { K.COLOR.you }

function SEC.haul_share_free(m)
    return (W.cur_h or L.window_h) - L.header_h - L.footer_h - stand_h(m) - EFF_BOTTOM
end

local function share_hide(s)
    s.donut:set_hidden(true); s.pct:SetHidden(true); s.name:SetHidden(true); s.hit:SetHidden(true)
end

local function share_set(s, mine, team, name, what, fmt)
    if not team or team <= 0 then share_hide(s) return end
    mine = math.min(mine, team)
    s.donut:set({ mine }, SHARE_COLORS, team)
    set_text(s.pct, string.format("%d%%", math.floor(mine / team * 100 + 0.5)))
    set_text(s.name, name)
    W.tips[s.hit] = what .. "\n" .. fmt(mine) .. " of " .. fmt(team)
    s.donut:set_hidden(false); s.pct:SetHidden(false); s.name:SetHidden(false); s.hit:SetHidden(false)
end

local function count_fmt(v) return F.commas(math.floor(v + 0.5)) end
local function time_fmt(v) return F.duration(v * 1000) end

function SEC.haul_share(m, lr)
    local p = W.haul
    local show = lr ~= nil and SEC.haul_share_free(m) >= SHARE_MIN_FREE
    if not show then
        for _, s in pairs(p.share) do share_hide(s) end
        return false
    end
    local t = { dmg = 0, heal = 0, kills = 0, taken = 0, caps = 0, carried = 0, medals = 0 }
    for _, row in ipairs(m.battle) do
        if row.team == lr.team then
            t.dmg = t.dmg + (row.damage or 0)
            t.heal = t.heal + (row.healing or 0)
            t.kills = t.kills + (row.kills or 0)
            t.taken = t.taken + (row.taken or 0)
            t.caps = t.caps + (row.caps or 0)
            t.carried = t.carried + (row.carried or 0)
            t.medals = t.medals + (row.medals or 0)
        end
    end
    share_set(p.share.dmg, lr.damage or 0, t.dmg, "dmg", "Your share of your team's damage", F.abbrev)
    share_set(p.share.heal, lr.healing or 0, t.heal, "heal", "Your share of your team's healing", F.abbrev)
    share_set(p.share.kills, (lr.kills or 0) + (lr.assists or 0), t.kills, "kills",
        "Your part in your team's kills\nkills + assists over team kills", count_fmt)
    share_set(p.share.taken, lr.taken or 0, t.taken, "taken", "Your share of the damage your team took", F.abbrev)
    if flag_col_spec(m) == "carried" then
        share_set(p.share.obj, lr.carried or 0, t.carried, "held", "Your share of your team's ball time", time_fmt)
    else
        share_set(p.share.obj, caps_count(m, lr.caps or 0), caps_count(m, t.caps), "caps", "Your share of your team's captures", count_fmt)
    end
    share_set(p.share.medals, lr.medals or 0, t.medals, "medals", "Your share of your team's medals", count_fmt)
    return true
end

local function standing_visible(m)
    if not Prefs.get("show_standing") then return false end
    local casual = (m.competitive == false)
        or (m.competitive == nil and m.teamSize == nil and #m.battle > 10)
    if casual then
        local sess = BGMeter.Session
        return sess ~= nil and sess.matches > 0
    end
    return true
end

local function haul_profile_body(p, top)
    local Profile = BGMeter.Profile
    local data = p.profile
    local idx = data and ((p.profileHover and Profile.index_of(data, p.profileHover)) or data.me) or nil
    if not idx then
        p.radar:clear()
        p.radar.root:SetHidden(true)
        p.archetype:SetHidden(true)
        return false
    end
    local pl = data.players[idx]
    local tm = data.teams[pl.team]
    local names = p.axisNames or {}
    p.axisNames = names
    for a = 1, #data.axes do names[a] = Profile.NAMES[data.axes[a]] end
    for a = #data.axes + 1, #names do names[a] = nil end
    local col = S.team_color(pl.team)
    p.radar.root:ClearAnchors()
    p.radar.root:SetAnchor(TOPLEFT, p.container, TOPLEFT, 16, top)
    p.radar.root:SetHidden(false)
    p.radar:set_axes(names)
    p.radar:clear_series()
    if tm then p.radar:set_series(1, tm.v, K.COLOR.gold, { width = 1, alpha = 0.75 }) end
    p.radar:set_series(2, pl.v, col, { fan = true, width = 2 })
    local c = Profile.classify(pl.v, data.axes, data.n)
    if c.kind == "pair" then p.radar:set_emphasis(c.top, c.with)
    elseif c.kind == "single" then p.radar:set_emphasis(c.top, nil)
    else p.radar:set_emphasis(nil, nil) end
    p.radar:render()
    local label = c.name:upper()
    if p.mvpRow and p.mvpRow == pl.row then label = F.icon(Profile.MVP_ICON, MEDAL) .. " " .. label end
    local ic = Profile.icon(c.name)
    if ic then label = F.icon(ic, MEDAL) .. " " .. label end
    W.tips[p.archetype] = Profile.meaning(c.name)
    p.archetype:ClearAnchors()
    p.archetype:SetAnchor(TOPLEFT, p.container, TOPLEFT, 16, top + (p.radarSide or RADAR_MIN) + 2)
    set_text(p.archetype, label)
    S.color(p.archetype, pl.row.isLocal and K.COLOR.gold or col)
    p.archetype:SetHidden(false)
    local isMvp = p.mvpRow ~= nil and p.mvpRow == pl.row
    if isMvp then
        if not p.mvpGlow then
            p.mvpGlow = P.icon(p.container, "bgmeter/assets/glow.dds")
            p.mvpGlow:SetDimensions(52, 52)
            p.mvpGlow:SetBlendMode(TEX_BLEND_MODE_ADD)
            p.mvpGlow:SetColor(ICE[1], ICE[2], ICE[3], 0.7)
        end
        local tw = p.archetype:GetTextWidth()
        local first = Profile.icon(c.name) and (MEDAL + 5) or 0
        p.mvpGlow:ClearAnchors()
        p.mvpGlow:SetAnchor(CENTER, p.archetype, LEFT, math.floor((L.haul_w - 32 - tw) / 2 + first + MEDAL / 2 + 0.5), 0)
        p.mvpGlow:SetColor(ICE[1], ICE[2], ICE[3], 0.7)
        p.mvpGlow:SetHidden(false)
        if Prefs.get("animate") then mvp_pulse_start() else mvp_pulse_stop() end
    elseif p.mvpGlow then
        p.mvpGlow:SetHidden(true)
        mvp_pulse_stop()
    end
    return true
end

local function haul_profile(p, top)
    return BGMeter.Prof.span("haul:profile", haul_profile_body, p, top)
end

function U.profile_hover(prow)
    local p = W.haul
    if not (p and p.profile) or p.container:IsHidden() then return end
    if p.profileHover == prow then return end
    p.profileHover = prow
    if not p.radarTop then return end
    haul_profile(p, p.radarTop)
end

function U.profile_state()
    local p = W.haul
    if not p then return nil end
    return { shown = not p.radar.root:IsHidden(), label = p.archetype:GetText(), axes = p.radar:axis_count(),
             lines = p.radar:count(), hover = p.profileHover ~= nil, top = p.radarTop, side = p.radarSide, mini = p.miniAvail,
             tip = W.tips[p.archetype] }
end

function SEC.haul(m, animate)
    local p, h = W.haul, m.haul
    local rec = m.records or {}
    local vet = h.vetEnd or h.vetStart
    local vetControls = { p.vetIcon, p.vetTitle, p.vetTier, p.track.container, p.vetDelta }

    if not Prefs.get("show_veterancy") then
        hide_all(vetControls, true)
    elseif vet and vet.rank then
        hide_all(vetControls, false)
        if vet.rankIcon then p.vetIcon:SetTexture(vet.rankIcon); p.vetIcon:SetHidden(false) else p.vetIcon:SetHidden(true) end
        set_text(p.vetTitle, vet.rankTitle or ("Veteran Rank " .. tostring(vet.rank)))
        local laps = vet.laps or 0
        local tierTxt = vet.tier and string.format("Tier %d", vet.tier) or ""
        if vet.pastMax then
            tierTxt = laps > 0 and string.format("Max rank  ·  reward ×%d", laps) or "Max rank"
        end
        set_text(p.vetTier, tierTxt)
        local hasPct = vet.percent ~= nil
        Bar.set_hidden(p.track, not hasPct)
        if hasPct then set_bar(p.track, math.max(0, math.min(1, vet.percent)), K.COLOR.veterancy, L.haul_w - 32, animate) end
        if h.vetRankUp then
            set_text(p.vetDelta, vet.pastMax and "REWARD this match!" or "RANK UP this match!"); S.color(p.vetDelta, K.COLOR.gold)
        elseif hasPct then
            local txt
            if vet.tierTotal and vet.tierTotal > 0 then
                txt = string.format("%s / %s to next %s", F.commas(vet.progressToNext or 0), F.commas(vet.tierTotal),
                    vet.pastMax and "reward" or "rank")
            else
                txt = "max rank reached"
            end
            set_text(p.vetDelta, txt); S.color(p.vetDelta, K.COLOR.veterancy)
        else
            set_text(p.vetDelta, "")
        end
    else
        hide_all(vetControls, false)
        p.vetIcon:SetHidden(true)
        set_text(p.vetTitle, "Veterancy"); set_text(p.vetTier, "(no season data)")
        Bar.set_hidden(p.track, true); set_text(p.vetDelta, "")
    end

    set_count(p.ap.val, h.apGained, "+", animate)
    set_count(p.xp.val, h.xpGained, "+", animate)
    set_text(p.cp.val, h.cpGained > 0 and F.signed(h.cpGained) or "+0")
    S.color(p.ap.val, rec.ap and K.COLOR.you or K.COLOR.gold)
    if rec.ap and animate then pop(p.ap.val) end

    local lr = BGMeter.Match.local_row(m)
    local ids = lr and lr.medalIds or {}
    local counts = lr and lr.medalCounts or {}
    hide_medal_card()
    for i = 1, #p.medalIcons do
        local mi, badge, id = p.medalIcons[i], p.medalBadges[i], ids[i]
        local hit = p.medalHits[i]
        local info = id and Icons.medal_info(id) or nil
        if info and info.icon then
            mi:SetTexture(info.icon); mi:SetHidden(false)
            if hit then hit:SetHidden(false) end
            local n = counts[id] or 1
            mi.bgmMedalId = id
            mi.bgmMedalCount = n
            if n > 1 then
                set_text(badge, "x" .. n)
                badge:SetHidden(false)
            else
                badge:SetHidden(true)
            end
        else
            mi:SetHidden(true); badge:SetHidden(true)
            if hit then hit:SetHidden(true) end
            mi.bgmMedalId = nil
            mi.bgmMedalCount = nil
        end
    end
    set_text(p.medalMore, (#ids > #p.medalIcons) and ("+" .. (#ids - #p.medalIcons)) or "")

    local rings = SEC.haul_share(m, lr)
    p.div4:SetHidden(not rings)
    local contH = (W.cur_h or L.window_h) - L.header_h - L.footer_h
    local inner = L.haul_w - 32
    local top = EFF_BOTTOM + (rings and (RINGS_H + 7) or 0) + MINI_GAP
    local bottom = standing_visible(m) and stand_h(m) or 0
    if p.profileFor ~= m then
        p.profileFor, p.profileHover = m, nil
        p.profile = BGMeter.Profile.compute(m)
        p.mvpRow = Prefs.get("show_awards") and BGMeter.Awards.compute(m).mvp or nil
    end
    local room = contH - bottom - top - MINI_GAP
    local side = room - ARCH_H - MINI_GAP - MINI_OUTER_MIN
    if side > inner then side = inner end
    if side < RADAR_MIN then side = RADAR_MIN end
    p.radarSide = side
    p.radar:layout(inner, side)
    p.radarTop = top
    if haul_profile(p, top) then top = top + side + ARCH_H + MINI_GAP end
    p.miniAvail = contH - bottom - top - MINI_GAP
    if BGMeter.UI.map then
        local outer = math.min(p.miniAvail, inner)
        local x = 16 + math.floor((inner - outer) / 2)
        BGMeter.UI.map.mini_update(m, p.container, x, top, p.miniAvail)
    end

    local standControls = { p.sep, p.standHeading, p.standRank, p.standSub }
    local big = Prefs.get("show_standing") and cup_tier(m) ~= nil
    place_stand(p, big)
    if not big then
        cup_fx_stop()
        p.standGlow:SetHidden(true)
    end
    p.standCup:SetHidden(true)
    p.standCupGlass:SetHidden(true)
    local casual = (m.competitive == false)
        or (m.competitive == nil and m.teamSize == nil and #m.battle > 10)
    if not Prefs.get("show_standing") then hide_all(standControls, true); return end

    if casual then
        local sess = BGMeter.Session
        if not sess or sess.matches == 0 then hide_all(standControls, true); return end
        hide_all(standControls, false)
        p.standHeading:SetText("SESSION")
        set_text(p.standRank, string.format("%dW - %dL", sess.wins, sess.losses))
        local col = K.COLOR.text
        if sess.wins > sess.losses then col = K.COLOR.heal
        elseif sess.losses > sess.wins then col = K.COLOR.accent end
        S.color(p.standRank, col)
        set_text(p.standSub, string.format("%s AP", F.commas(sess.ap)))
        S.color(p.standSub, K.COLOR.text_dim)
        W.tips[p.standRank] = string.format(
            "This play session (since login)\n%d wins, %d losses\n%s AP  ·  %s XP earned",
            sess.wins, sess.losses, F.commas(sess.ap), F.commas(sess.xp))
        return
    end
    hide_all(standControls, false)
    p.standHeading:SetText("")

    local st = m.standing
    if not st then
        set_text(p.standRank, "..."); S.color(p.standRank, K.COLOR.text_dim)
        set_text(p.standSub, "loading"); S.color(p.standSub, K.COLOR.text_dim)
        W.tips[p.standRank] = nil
    elseif st.rank and st.rank > 0 then
        local Pn = BGMeter.UI.panel
        local tier = Pn and Pn.tier_of and Pn.tier_of(st.rank)
        if tier then
            local cx, cy = STAND_CUP / 2 + 2, STAND_CUP_H - 10 - STAND_CUP / 2
            Pn.trophy_paint(p.standCup, p.standCupGlass, tier)
            Pn.trophy_fit(p.standCup, STAND_CUP, tier.zoom, CENTER, p.sep, BOTTOMLEFT, cx, cy)
            Pn.trophy_fit(p.standCupGlass, STAND_CUP, tier.zoom, CENTER, p.sep, BOTTOMLEFT, cx, cy)
            p.standGlow:ClearAnchors()
            p.standGlow:SetAnchor(CENTER, p.sep, BOTTOMLEFT, cx, cy)
            local c = tier.col
            p.standGlow:SetColor(c[1], c[2], c[3], tier.glow)
            p.standSheen:SetTexture((Pn.trophy_textures(tier)))
            if Prefs.get("animate") then cup_fx_start(p, tier) else cup_fx_stop() end
        end
        p.standGlow:SetHidden(not tier)
        p.standCup:SetHidden(not tier)
        p.standCupGlass:SetHidden(not tier)
        set_text(p.standRank, "#" .. F.commas(st.rank))
        local rankCol = K.COLOR.text
        if st.rankDelta > 0 then rankCol = K.COLOR.heal
        elseif st.rankDelta < 0 then rankCol = K.COLOR.accent
        elseif st.prevRank == 0 then rankCol = K.COLOR.gold end
        S.color(p.standRank, rec.rank and K.COLOR.gold or rankCol)
        if rec.rank and animate then pop(p.standRank) end
        local sub = F.commas(st.score)
        local subCol = K.COLOR.text_dim
        if st.scoreDelta and st.scoreDelta ~= 0 then
            sub = sub .. string.format("  %s%s", st.scoreDelta > 0 and "+" or "", F.commas(st.scoreDelta))
            subCol = st.scoreDelta > 0 and K.COLOR.heal or K.COLOR.accent
        end
        set_text(p.standSub, sub)
        S.color(p.standSub, subCol)
        local lines = {}
        if rec.rank then lines[#lines + 1] = "personal best rank" end
        if st.rankDelta > 0 then lines[#lines + 1] = string.format("up %d since your last match", st.rankDelta)
        elseif st.rankDelta < 0 then lines[#lines + 1] = string.format("down %d since your last match", -st.rankDelta)
        elseif st.prevRank == 0 then lines[#lines + 1] = "your first ranked match" end
        if st.mmr then lines[#lines + 1] = "hidden MMR: " .. F.commas(st.mmr) end
        if not st.impacts then lines[#lines + 1] = "this match did not affect rank" end
        W.tips[p.standRank] = (#lines > 0) and table.concat(lines, "\n") or nil
    else
        set_text(p.standRank, "unranked"); S.color(p.standRank, K.COLOR.text_dim)
        set_text(p.standSub, st.impacts and "no entry yet" or "not ranked"); S.color(p.standSub, K.COLOR.text_dim)
        W.tips[p.standRank] = nil
    end
end

U.build_haul = build_haul
U.hide_medal_card = hide_medal_card
