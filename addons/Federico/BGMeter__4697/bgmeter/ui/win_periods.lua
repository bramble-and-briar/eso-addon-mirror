BGMeter = BGMeter or {}
local BGMeter = BGMeter
BGMeter.UI = BGMeter.UI or {}

local U = BGMeter.UI._win
local K = BGMeter.Constants
local S = BGMeter.Plot.style
local P = BGMeter.Plot.primitives
local F = BGMeter.Format
local Prefs = BGMeter.Prefs
local Drawer = BGMeter.UI.Drawer
local set_text = U.set_text
local hexc = Drawer.hexc

local NAME = "BGMeterPeriodsFx"
local CUP, GLOW, CUP_Y = 96, 190, 84
local PANEL_H = 242
local INFO_Y, INFO_STEP, LABEL_W = 178, 18, 50
local ROW_CUP = 20
local SHEEN_MS, BREATH_MS = 1600, 2600
local WEEK_S = 7 * 86400
local DEMO_RANKS = { 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 14, 20, 40, 80, 200, 480, 620, 0 }

local M = {}
local view = { sel = nil, key = nil, tier = nil, t0 = 0, on = false, open_end = nil }
local ui = nil
local D

local function now_ms() return BGMeter.zenimax.api.now_ms() end

local function entries()
    if M._demo then return M._demo end
    local out = {}
    local list = BGMeter.Standing.periods()
    if list then
        for i = #list, 1, -1 do out[#out + 1] = list[i] end
    end
    return out
end

local function is_open(e)
    if e.demo_open then return true end
    return view.open_end ~= nil and BGMeter.Periods.same(e.e, view.open_end)
end

local function read_schedule()
    local state, left = BGMeter.Standing.schedule()
    view.open_end = (state == "open") and BGMeter.Periods.key(BGMeter.zenimax.api.get_timestamp(), left) or nil
end

local function stop_fx()
    if view.on then
        BGMeter.zenimax.events.unregister_update(NAME)
        view.on = false
    end
    if ui then
        local Fx = BGMeter.UI.cupfx
        Fx.sheen_tick(ui.sheen, nil)
        ui.ps = Fx.stop(ui.ps)
        Fx.unload(ui.rig)
    end
end

local function tick()
    local tier = view.tier
    if not ui or not tier or D.drawer.root:IsHidden() then
        stop_fx()
        return
    end
    local Fx = BGMeter.UI.cupfx
    local t = now_ms() - view.t0
    if tier.sheen then
        local gs = (t % SHEEN_MS) / SHEEN_MS
        Fx.sheen_tick(ui.sheen, (gs < 0.5) and (gs / 0.5) or nil)
    end
    Fx.tick(ui.rig, t)
    local c = tier.col
    ui.glow:SetColor(c[1], c[2], c[3], tier.glow * (0.80 + 0.20 * math.sin(2 * math.pi * t / BREATH_MS)))
end

local function start_fx(tier)
    local Fx = BGMeter.UI.cupfx
    local c = tier.col
    if tier.fx then
        ui.ps = Fx.particles(ui.metal, tier.fx, c[1], c[2], c[3], 8)
        if ui.ps then ui.ps:Start() end
    end
    Fx.load(ui.rig, tier.recipe)
    view.t0 = now_ms()
    view.on = true
    BGMeter.zenimax.events.register_update(NAME, 0, tick)
    tick()
end

local function show_cup(shown)
    ui.glow:SetHidden(not shown)
    ui.glass:SetHidden(not shown)
    ui.metal:SetHidden(not shown)
end

local function share_text(e, tier)
    local parts = { "BGmeter", "Battlegrounds standing" }
    parts[#parts + 1] = (e.r > 0) and ("rank #" .. F.commas(e.r)) or "not placed"
    if (e.s or 0) > 0 then parts[#parts + 1] = F.commas(e.s) .. " points" end
    if tier then parts[#parts + 1] = (tier.word:gsub("!", "")) .. " cup" end
    parts[#parts + 1] = (is_open(e) and "period in progress, closes " or "period closed ") .. BGMeter.zenimax.api.date_string(e.e)
    return table.concat(parts, "  ·  ")
end

local function paint(e)
    stop_fx()
    view.tier = nil
    view.share = nil
    ui.share:SetHidden(e == nil)
    if not e then
        show_cup(false)
        set_text(ui.title, "NO PERIOD YET")
        S.color(ui.title, K.COLOR.text_dim)
        set_text(ui.line1, "")
        set_text(ui.line2, "kept as you play")
        set_text(ui.who, "")
        return
    end
    local A = BGMeter.zenimax.api
    local Pn = BGMeter.UI.panel
    local tier = BGMeter.Standing.tier_of(e.r)
    local col = tier and tier.col or ((e.r > 0) and K.COLOR.text or K.COLOR.text_dim)
    if tier then
        Pn.trophy_paint(ui.metal, ui.glass, tier)
        Pn.trophy_fit(ui.metal, CUP, tier.zoom, CENTER, ui.root, TOP, 0, CUP_Y)
        Pn.trophy_fit(ui.glass, CUP, tier.zoom, CENTER, ui.root, TOP, 0, CUP_Y)
        ui.sheen:SetTexture((Pn.trophy_textures(tier)))
        ui.glow:SetColor(col[1], col[2], col[3], tier.glow)
        show_cup(true)
        set_text(ui.title, (tier.word:gsub("!", "")):upper())
    else
        show_cup(false)
        set_text(ui.title, (e.r > 0) and "RANKED" or "UNRANKED")
    end
    S.color(ui.title, col)
    if e.r > 0 then
        set_text(ui.line1, string.format("|c%s#%s|r  ·  %s points", hexc(K.COLOR.gold), F.commas(e.r), F.commas(e.s or 0)))
    elseif (e.s or 0) > 0 then
        set_text(ui.line1, string.format("not placed  ·  %s points", F.commas(e.s)))
    else
        set_text(ui.line1, "no ranked match")
    end
    set_text(ui.line2, (is_open(e) and "in progress  ·  closes " or "closed ") .. A.date_string(e.e))
    set_text(ui.who, string.format("%s  ·  %s", A.get_display_name(), A.get_world_name()))
    view.tier = tier
    view.share = share_text(e, tier)
    if tier and Prefs.get("animate") then start_fx(tier) end
end

local function pick(list)
    local sel = view.sel
    if sel then
        for i = 1, #list do
            if list[i] == sel then return sel end
        end
    end
    return BGMeter.Periods.best(list) or list[1]
end

local function tally(list)
    local counts, order = {}, {}
    for i = 1, #list do
        local tier = BGMeter.Standing.tier_of(list[i].r)
        if tier then
            local word = tier.word:gsub("!", "")
            if not counts[word] then
                counts[word] = 0
                order[#order + 1] = word
            end
            counts[word] = counts[word] + 1
        end
    end
    local parts = {}
    for i = 1, math.min(3, #order) do parts[i] = string.format("%s ×%d", order[i], counts[order[i]]) end
    return table.concat(parts, "  ·  ")
end

D = Drawer.new({
    key = "periods",
    art = true,
    index = 2,
    title = "Standing history",
    icon = "EsoUI/Art/Journal/journal_tabIcon_leaderboard_up.dds",
    icon_down = "EsoUI/Art/Journal/journal_tabIcon_leaderboard_down.dds",
    icon_over = "EsoUI/Art/Journal/journal_tabIcon_leaderboard_over.dds",
    drag_name = "BGMeterPeriodsDrag",
    panel_top = true,
    panel_h = PANEL_H,
    row_always = true,
    cache_key = function(self)
        local list = BGMeter.Standing.periods()
        local last = list and list[#list]
        return table.concat({ M._demo and "demo" or "real", list and #list or 0, last and last.r or 0, last and last.l or 0 }, "|")
    end,
    fetch = function(self)
        read_schedule()
        local list = entries()
        table.sort(list, function(a, b) return a.e > b.e end)
        view.sel = pick(list)
        return list
    end,
    panel_build = function(self, panel, w)
        local Fx = BGMeter.UI.cupfx
        local Pn = BGMeter.UI.panel
        local glow = P.icon(panel, "bgmeter/assets/glow.dds")
        glow:SetDimensions(GLOW, GLOW)
        glow:SetAnchor(CENTER, panel, TOP, 0, CUP_Y)
        glow:SetBlendMode(TEX_BLEND_MODE_ADD)
        glow:SetDrawLevel(1)
        local glass = P.icon(panel, Pn.TROPHY_GLASS)
        glass:SetDimensions(CUP, CUP)
        glass:SetAnchor(CENTER, panel, TOP, 0, CUP_Y)
        glass:SetDrawLevel(2)
        local metal = P.icon(panel, Pn.TROPHY_METAL)
        metal:SetDimensions(CUP, CUP)
        metal:SetAnchor(CENTER, panel, TOP, 0, CUP_Y)
        metal:SetDrawLevel(6)
        local sheen = Fx.sheen(panel, metal, Pn.TROPHY_METAL, 7)
        local mark = P.label(panel, S.FONT.small, K.COLOR.gold)
        mark:SetAnchor(TOPLEFT, panel, TOPLEFT, 0, 0)
        mark:SetDimensions(80, 14)
        mark:SetAlpha(0.55)
        set_text(mark, "BGmeter")
        local title = P.label(panel, S.FONT.title, K.COLOR.gold)
        title:SetAnchor(TOP, panel, TOP, 0, 140)
        title:SetDimensions(w, 26)
        title:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
        local gold, px = K.COLOR.gold, P.pixel()
        local rules = {}
        for i, y in ipairs({ INFO_Y - 7, INFO_Y + 3 * INFO_STEP + 5 }) do
            local rule = P.hairline(panel, { gold[1], gold[2], gold[3], 0.30 })
            rule:SetAnchor(TOPLEFT, panel, TOPLEFT, 0, y)
            rule:SetDimensions(w, px)
            rules[i] = rule
        end
        local values, labels = {}, {}
        for i, name in ipairs({ "Rank", "Period", "Player" }) do
            local y = INFO_Y + (i - 1) * INFO_STEP
            local label = P.label(panel, S.FONT.small, K.COLOR.text_dim)
            label:SetAnchor(TOPLEFT, panel, TOPLEFT, 2, y)
            label:SetDimensions(LABEL_W, INFO_STEP)
            set_text(label, name)
            local value = P.label(panel, S.FONT.small, K.COLOR.text)
            value:SetAnchor(TOPRIGHT, panel, TOPRIGHT, -2, y)
            value:SetDimensions(w - LABEL_W - 4, INFO_STEP)
            value:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
            U.clamp_line(value)
            labels[i], values[i] = label, value
        end
        local share = P.lit_button(panel, "bgmeter/assets/registry/share", 26, function()
            if view.share then BGMeter.zenimax.api.start_chat(view.share) end
        end, function(c, over)
            if over then
                if U.card_show then U.card_show(c, BOTTOM, "Share this period in chat\nIt fills the chat box: you choose the channel and send it") end
            elseif U.card_hide then
                U.card_hide()
            end
        end, 34)
        share:SetAnchor(TOPRIGHT, panel, TOPRIGHT, 2, 140)
        ui = { root = panel, glow = glow, glass = glass, metal = metal, sheen = sheen, mark = mark, title = title, share = share,
            line1 = values[1], line2 = values[2], who = values[3], labels = labels, rules = rules, rig = Fx.rig(panel, metal, 7, 3) }
    end,
    panel_refresh = function(self)
        if not ui then return end
        local list = self.list_cache or {}
        local sel = pick(list)
        local key = sel and table.concat({ sel.e, sel.r, sel.s or 0, is_open(sel) and 1 or 0, Prefs.get("animate") and 1 or 0 }, ":") or "none"
        if key == view.key and (view.on or not (view.tier and Prefs.get("animate"))) then return end
        view.sel, view.key = sel, key
        paint(sel)
    end,
    row_make = function(self, r)
        r.sel = P.rect(r.container, { K.COLOR.gold[1], K.COLOR.gold[2], K.COLOR.gold[3], 0.14 })
        r.sel:SetAnchorFill(r.container)
        r.sel:SetHidden(true)
        r.cupGlass = P.icon(r.container)
        r.cupGlass:SetDimensions(ROW_CUP, ROW_CUP)
        r.cupGlass:SetAnchor(LEFT, r.container, LEFT, 8, 0)
        r.cup = P.icon(r.container)
        r.cup:SetDimensions(ROW_CUP, ROW_CUP)
        r.cup:SetAnchor(LEFT, r.container, LEFT, 8, 0)
        r.name:ClearAnchors()
        r.name:SetAnchor(LEFT, r.container, LEFT, 36, 0)
        r.name:SetAnchor(RIGHT, r.container, RIGHT, -96, 0)
        r.count:SetDimensions(88, Drawer.row_h())
        r.box = P.hairline_box(r.container, { K.COLOR.gold[1], K.COLOR.gold[2], K.COLOR.gold[3], 0.22 }, true)
    end,
    row_fill = function(self, r, e)
        local tier = BGMeter.Standing.tier_of(e.r)
        if tier then BGMeter.UI.panel.trophy_paint(r.cup, r.cupGlass, tier) end
        r.cup:SetHidden(not tier)
        r.cupGlass:SetHidden(not tier)
        local rank
        if e.r > 0 then
            rank = string.format("|c%s#%s|r", hexc(tier and tier.col or K.COLOR.text), F.commas(e.r))
        else
            rank = "|c" .. hexc(K.COLOR.text_dim) .. "unranked|r"
        end
        set_text(r.name, rank)
        set_text(r.count, "|c" .. hexc(K.COLOR.text_dim) .. BGMeter.zenimax.api.date_string(e.e) .. "|r")
        r.sel:SetHidden(view.sel ~= e)
    end,
    describe = function(self, e)
        local A = BGMeter.zenimax.api
        if e.r <= 0 then
            return ((e.s or 0) > 0) and string.format("Not placed on the leaderboard\n%s points", F.commas(e.s)) or "No ranked match in this period"
        end
        return string.format("Best rank #%s with %s points\nreached %s\nlast seen at #%s", F.commas(e.r), F.commas(e.s or 0),
            A.date_string(e.t or e.e), F.commas(e.l or e.r))
    end,
    on_click = function(self, e)
        view.sel = e
        BGMeter.Sound.play("nav")
        self:refresh()
    end,
    on_toggle = function(self, open)
        if not open then
            stop_fx()
            view.key = nil
        end
    end,
    foot = function(self, list)
        if #list == 0 then return "fills in as you play ranked" end
        local t = tally(list)
        return (t ~= "") and t or string.format("%d periods", #list)
    end,
})

function M.demo()
    if M._demo then
        M._demo = nil
    else
        local A = BGMeter.zenimax.api
        local state, left = BGMeter.Standing.schedule()
        local now = A.get_timestamp()
        local ends = (state == "open") and BGMeter.Periods.key(now, left) or (math.floor(now / 3600) * 3600)
        local list = {}
        for i, rank in ipairs(DEMO_RANKS) do
            list[i] = { e = ends - (i - 1) * WEEK_S, r = rank, s = 120000 - i * 5000, t = ends - (i - 1) * WEEK_S - 86400, l = rank + 3, demo_open = (i == 1) }
        end
        M._demo = list
    end
    view.sel, view.key = nil, nil
    D:invalidate()
    if D.drawer then
        if D:is_open() then D:refresh() else D:toggle() end
    end
    return M._demo ~= nil
end

function M.invalidate() D:invalidate() end
function M.refresh() D:refresh() end
function M.scroll(delta) D:scroll(delta) end
function M.scroll_to(want) D:scroll_to(want) end
function M.on_track_click() D:on_track_click() end
function M.on_thumb_down() D:on_thumb_down() end
function M.on_thumb_up() D:on_thumb_up() end
function M.drag_active() return D:drag_active() end
function M.on_host_resized() D:on_host_resized() end
function M.is_open() return D:is_open() end
function M.toggle() D:toggle() end
function M.on_menu_shown() D:on_menu_shown() end
function M.init(pw) D:init(pw) end
function M.controls() return D:controls() end
function M.state() return view, ui end
M.drawer = D

BGMeter.UI.periods = M
