--[[---------------------------------------------------------------------------
    AntiDK2 - Classic layout (the v1.5 look)

    Plain floating text, no cards. Same data, windows, positions and hide
    rules as the clean layout; only the drawing differs:

      main panel                      corrosive popup
        Anti DK 2.0                         CORROSIVE ARMOR
        WINGS                                  IN RANGE
        Scalebreaker Vex      2x        0:07                 x3
        WHIP STACKS
        Molten Whip  III  EMPOWERED   alerts
        Power Lash   II...   2/5            Fossilize  AVOID

    Each module has the same functions as its clean counterpart, so
    Init.lua can swap it into ADK.UI before anything is built.
-----------------------------------------------------------------------------]]

local ADK = AntiDK2
local Kit = ADK.UI.Kit
local T   = ADK.Trackers
local Classic = {}
ADK.UI.Classic = Classic

local C = {
    LIGHT_BLUE = ADK.Color("5BCEFA"),
    PINK       = ADK.Color("F5A9B8"),
    WHITE      = ADK.Color("FFFFFF"),
    CORROSIVE  = ADK.Color("70E62E"),
    DANGER     = ADK.Color("FF2E2E"),
    WARN       = ADK.Color("FFA619"),
    ROLL       = ADK.Color("FFFF00"),
    GREY       = ADK.Color("8C8C99"),
    PIP_EMPTY  = ADK.Color("444455"),
}

local FONT_SIZES = {
    corrosive = { Small = 28, Medium = 38, Large = 48, XLarge = 60 },
    avoid     = { Small = 24, Medium = 32, Large = 40, XLarge = 52 },
}

local function Font(size) return ADK.Font(size, "bold", "soft-shadow-thick") end

local function PresetFont(winKey)
    local sizes = FONT_SIZES[winKey]
    return Font(sizes[ADK.Get(ADK.WINDOWS[winKey].font)] or sizes.Large)
end

local function Label(parent, font, color, align)
    local l = Kit.Label(parent, 14, "bold", color, align)
    l:SetFont(font)
    return l
end

-- ── Main panel ───────────────────────────────────────────────────────────────
local Radar = {}
Classic.Radar = Radar
do
    local W, H      = 280, 230
    local ROWS_MAX  = 5
    local Y_ROW1    = 38
    local ROW_H     = 24
    local UPDATE    = ADK.name .. "_ClassicRadar"

    local panel, header, wingsHdr, whipHdr, whip, lash
    local rows = {}
    local polling = false

    -- "III" / "II..." pips: filled pips in the row's colour, red once maxed
    local function Pips(n, max, color)
        return string.rep(ADK.Colorize(n >= max and C.DANGER or color, "I"), n)
            .. string.rep(ADK.Colorize(C.PIP_EMPTY, "."), max - n)
    end

    local function StackRow(text, y, max, color, fullText)
        local name = Label(panel, Font(13), C.GREY)
        name:SetAnchor(TOPLEFT, panel, TOPLEFT, 0, y)
        name:SetText(text)
        local pips = Label(panel, Font(14), C.WHITE)
        pips:SetAnchor(TOPLEFT, panel, TOPLEFT, 90, y)
        local count = Label(panel, Font(18), color, TEXT_ALIGN_RIGHT)
        count:SetAnchor(TOPRIGHT, panel, TOPRIGHT, 0, y)

        local shown
        return function(n)
            n = math.floor(zo_clamp(n, 0, max))
            if n == shown then return end
            shown = n
            for _, l in ipairs({ name, pips, count }) do l:SetHidden(n == 0) end
            pips:SetText(Pips(n, max, color))
            count:SetFont(Font(n >= max and 13 or 18))
            count:SetColor(ADK.RGB(n >= max and C.DANGER or color, 1))
            count:SetText(n >= max and fullText or (n > 0 and (n .. "/" .. max)) or "")
        end
    end

    local function Refresh()
        local now, list = ADK.Now(), T.GetActiveEnemies()
        local maxWhip, maxLash, wings = 0, 0, {}
        for _, e in ipairs(list) do
            maxWhip, maxLash = math.max(maxWhip, e.whip), math.max(maxLash, e.lash)
            if T.WingsShown(e) > 0 then wings[#wings + 1] = e end
        end
        table.sort(wings, function(a, b)
            if a.wings ~= b.wings then return a.wings > b.wings end
            return a.wingsAt > b.wingsAt
        end)

        local maxRows = math.min(ADK.Get("radarMaxRows"), ROWS_MAX)
        for i, row in ipairs(rows) do
            local e = i <= maxRows and wings[i] or nil
            row.root:SetHidden(not e)
            if e then
                row.name:SetText(e.name)
                row.count:SetText(e.wings .. "x")
                -- bar drains over the stagger
                row.bar:SetValue(100 * zo_clamp(1 - (now - e.wingsAt) / T.WING_STAGGER_MS, 0, 1))
            end
        end
        whip(maxWhip)
        lash(maxLash)
        -- empty sections leave nothing behind, not even their header
        wingsHdr:SetHidden(#wings == 0)
        whipHdr:SetHidden(maxWhip == 0 and maxLash == 0)

        local show = Kit.IsEnabled("main") and (#wings > 0 or maxWhip > 0 or maxLash > 0
            or ADK.Get("radarAlwaysShow") or ADK.Get("unlocked") or now < T.testUntil)
        panel:SetHidden(not show)
        -- keep polling while any DK is tracked; MarkDirty restarts it
        if not show and polling and (#list == 0 or not Kit.IsEnabled("main")) then
            polling = false
            EVENT_MANAGER:UnregisterForUpdate(UPDATE)
        end
    end

    function Radar.MarkDirty()
        if panel and not polling and Kit.IsEnabled("main") then
            polling = true
            EVENT_MANAGER:RegisterForUpdate(UPDATE, 100, ADK.Guard("Radar", Refresh))
        end
    end

    function Radar.Refresh()
        if panel then Refresh(); Radar.MarkDirty() end
    end

    function Radar.ApplyText()
        if not header then return end
        local text = ADK.Text("textRadarTitle")
        if text == ADK.TextDefault("textRadarTitle") then
            text = ADK.Colorize(C.LIGHT_BLUE, "Anti DK") .. " " .. ADK.Colorize(C.PINK, "2.0")
        end
        header:SetText(text)
    end

    function Radar.Test()
        T.InjectTestData()
        Radar.Refresh()
    end

    function Radar.Init()
        local win = Kit.Window("main", W, H)
        panel = WINDOW_MANAGER:CreateControl("AntiDK2ClassicMain", win, CT_CONTROL)
        panel:SetAnchorFill(win)
        panel:SetHidden(true)

        header = Label(panel, Font(14), C.LIGHT_BLUE)
        header:SetAnchor(TOPLEFT, panel, TOPLEFT, 0, 2)
        Radar.ApplyText()

        wingsHdr = Label(panel, Font(12), C.GREY)
        wingsHdr:SetAnchor(TOPLEFT, panel, TOPLEFT, 0, 20)
        wingsHdr:SetText("WINGS")

        for i = 1, ROWS_MAX do
            local root = WINDOW_MANAGER:CreateControl("AntiDK2ClassicRow" .. i, panel, CT_CONTROL)
            root:SetDimensions(W, ROW_H)
            root:SetAnchor(TOPLEFT, panel, TOPLEFT, 0, Y_ROW1 + (i - 1) * ROW_H)
            root:SetHidden(true)

            local bar = WINDOW_MANAGER:CreateControl("AntiDK2ClassicRowBar" .. i, root, CT_STATUSBAR)
            bar:SetDimensions(200, ROW_H)
            bar:SetAnchor(TOPLEFT, root, TOPLEFT, 4, 0)
            bar:SetTexture("/esoui/art/miscellaneous/progressbar_genericfill.dds")
            bar:SetColor(ADK.RGB(C.PINK, 1))
            bar:SetMinMax(0, 100)
            bar:SetValue(0)

            local name = Label(root, Font(17), C.WHITE)
            name:SetAnchor(TOPLEFT, root, TOPLEFT, 4, 0)
            name:SetDimensions(200, ROW_H)
            name:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)

            local count = Label(root, Font(19), C.PINK, TEXT_ALIGN_RIGHT)
            count:SetAnchor(TOPRIGHT, root, TOPRIGHT, 0, 0)

            rows[i] = { root = root, bar = bar, name = name, count = count }
        end

        whipHdr = Label(panel, Font(12), C.GREY)
        whipHdr:SetAnchor(TOPLEFT, panel, TOPLEFT, 0, 158)
        whipHdr:SetText("WHIP STACKS")

        whip = StackRow("Molten Whip", 176, T.WHIP_MAX, C.PINK,       "EMPOWERED")
        lash = StackRow("Power Lash",  200, T.LASH_MAX, C.LIGHT_BLUE, "LASH READY")

        Radar.Refresh()
    end
end

-- ── Corrosive Armor popup ────────────────────────────────────────────────────
local Corrosive = {}
Classic.Corrosive = Corrosive
do
    local W, H     = 480, 130
    local MAX_MULT = 4          -- highest "xN" shown
    local panel, title, status, timer, mult
    local shown, crit = false, false

    local function FadeMs() return math.max(ADK.Get("corrosiveFadeDelay") * 1000, 1000) end

    local function SetStatus(isCrit)
        crit = isCrit and true or false
        status:SetText(ADK.Text(crit and "textCorrosiveCrit" or "textCorrosiveHit"))
        status:SetColor(ADK.RGB(crit and C.DANGER or C.WARN, 1))
    end

    local function Tick(now)
        if not shown then return false end
        local st = T.corrosive
        local n  = math.min(T.CorrosiveRate(), MAX_MULT)
        timer:SetText(ADK.Clock(now - st.start))
        mult:SetText(n > 0 and ("x" .. n) or "")
        if now - st.lastTick >= FadeMs() then Corrosive.Hide(); return false end
    end

    function Corrosive.OnTick(state)
        if not panel then return end
        shown = true
        SetStatus(state.crit)
        panel:SetHidden(false)
        Kit.Hold("corrosive", FadeMs() + 500)
        Kit.Ticker("corrosive", Tick)
    end

    function Corrosive.Hide()
        if not panel or not shown then return end
        shown = false
        T.EndCorrosive()
        Kit.StopTicker("corrosive")
        panel:SetHidden(true)
    end

    function Corrosive.ApplyFont()
        if not panel then return end
        title:SetFont(PresetFont("corrosive"))
        mult:SetFont(PresetFont("corrosive"))
    end

    function Corrosive.ApplyText()
        if not panel then return end
        title:SetText(ADK.Text("textCorrosiveTitle"))
        SetStatus(crit)
    end

    function Corrosive.Test()
        local st, now = T.corrosive, ADK.Now()
        st.active, st.start, st.lastTick = true, now - 7000, now
        st.ticks, st.damage, st.crit, st.source = 14, 8420, false, "Scalebreaker Vex"
        st.window = { now - 600, now - 300, now }
        Corrosive.OnTick(st)
    end

    function Corrosive.Init()
        local win = Kit.Window("corrosive", W, H)
        panel = WINDOW_MANAGER:CreateControl("AntiDK2ClassicCorrosive", win, CT_CONTROL)
        panel:SetAnchorFill(win)
        panel:SetHidden(true)

        title = Label(panel, PresetFont("corrosive"), C.CORROSIVE, TEXT_ALIGN_CENTER)
        title:SetAnchor(TOP, panel, TOP, 0, 0)
        status = Label(panel, Font(26), C.WARN, TEXT_ALIGN_CENTER)
        status:SetAnchor(TOP, title, BOTTOM, 0, 2)
        timer = Label(panel, Font(22), C.WHITE)
        timer:SetAnchor(BOTTOMLEFT, panel, BOTTOMLEFT, 0, 0)
        mult = Label(panel, PresetFont("corrosive"), C.PINK, TEXT_ALIGN_RIGHT)
        mult:SetAnchor(BOTTOMRIGHT, panel, BOTTOMRIGHT, 0, 0)
        Corrosive.ApplyText()
    end
end

-- ── AVOID / ROLL NOW lines ───────────────────────────────────────────────────
local Alerts = {}
Classic.Alerts = Alerts
do
    local W, SLOT_H, MAX = 480, 52, 4
    local ready = false
    local slots = {}

    local function Draw(s)
        s.label:SetText(ADK.Colorize(C.WHITE, s.title) .. "  "
            .. ADK.Colorize(s.rolled and C.ROLL or C.DANGER, ADK.Text(s.rolled and "textRoll" or "textAvoid")))
    end

    local function Release(s)
        s.busy = false
        s.label:SetHidden(true)
    end

    local function Tick(now)
        local any = false
        for _, s in ipairs(slots) do
            if s.busy then
                local elapsed = now - s.start
                if elapsed >= s.duration then
                    Release(s)
                else
                    any = true
                    if s.roll and not s.rolled and elapsed >= ADK.Get("rollDelayMs") then
                        s.rolled = true
                        Draw(s)
                        ADK.PlaySound("roll")
                    end
                end
            end
        end
        return any
    end

    -- first free line, else the oldest one
    local function Acquire()
        local oldest = slots[1]
        for _, s in ipairs(slots) do
            if not s.busy then return s end
            if s.start < oldest.start then oldest = s end
        end
        return oldest
    end

    --- opts: { abilityId, source, roll, title? } (repeats are merged in Trackers)
    function Alerts.Show(opts)
        if not ready or not Kit.IsEnabled("avoid") then return end
        local s = Acquire()
        s.busy, s.rolled, s.roll, s.start = true, false, opts.roll, ADK.Now()
        s.title    = opts.title or ADK.Data.Name(opts.abilityId)
        s.duration = math.max(ADK.Get("avoidFadeDelay") * 1000, opts.roll and (ADK.Get("rollDelayMs") + 900) or 0)
        Draw(s)
        s.label:SetHidden(false)
        Kit.Hold("avoid", s.duration + 400)
        ADK.PlaySound("avoid")
        Kit.Ticker("alerts", Tick)
    end

    function Alerts.Clear()
        for _, s in ipairs(slots) do Release(s) end
    end

    function Alerts.ApplyFont()
        for _, s in ipairs(slots) do s.label:SetFont(PresetFont("avoid")) end
    end

    function Alerts.ApplyText()
        for _, s in ipairs(slots) do if s.busy then Draw(s) end end
    end

    function Alerts.Test()
        local IDS = ADK.IDS
        Alerts.Show({ abilityId = IDS.SHIFTING_STANDARD, roll = false })
        Alerts.Show({ abilityId = IDS.FOSSILIZE,         roll = true })
        Alerts.Show({ abilityId = IDS.SHATTERING_ROCKS,  roll = true })
    end

    function Alerts.Init()
        local win = Kit.Window("avoid", W, MAX * SLOT_H)
        for i = 1, MAX do
            local l = Label(win, PresetFont("avoid"), C.WHITE, TEXT_ALIGN_CENTER)
            l:SetAnchor(TOPLEFT, win, TOPLEFT, 0, (i - 1) * SLOT_H)
            l:SetDimensions(W, SLOT_H)
            l:SetHidden(true)
            slots[i] = { label = l, busy = false, start = 0 }
        end
        ready = true
    end
end

-- ── Death recap (new in v2, drawn the v1.5 way) ──────────────────────────────
local Recap = {}
Classic.Recap = Recap
do
    local W, H     = 480, 210
    local LINES    = 4
    local SHOW_MS  = 7000
    local panel, caption, killer, summary
    local lines, shownAt = {}, 0

    local function Tick(now)
        if now - shownAt >= SHOW_MS then panel:SetHidden(true); return false end
    end

    function Recap.Show(e, recap)
        if not panel then return end
        killer:SetText(e.name)
        local top = T.TopAbility(e)
        summary:SetText(ADK.Short(e.damage) .. "  " .. e.hits .. (e.hits == 1 and " hit" or " hits")
            .. (top and ("  " .. ADK.Data.Name(top)) or ""))
        local hits = T.RecapHits(recap, LINES)
        for i, l in ipairs(lines) do
            local h = hits[i]
            l:SetHidden(not h)
            if h then
                l:SetText(ADK.Colorize(C.WHITE, h.name) .. "  "
                    .. ADK.Colorize(h.crit and C.DANGER or C.PINK, ADK.Short(h.hit) .. (h.crit and " CRIT" or "")))
            end
        end
        shownAt = ADK.Now()
        panel:SetHidden(false)
        Kit.Hold("recap", SHOW_MS + 500)
        Kit.Ticker("recap", Tick)
    end

    function Recap.Hide()
        if not panel then return end
        Kit.StopTicker("recap")
        panel:SetHidden(true)
    end

    function Recap.ApplyText()
        if caption then caption:SetText(ADK.Text("textKilledBy")) end
    end

    function Recap.Test() Recap.Show(T.TestRecap()) end

    function Recap.Init()
        local win = Kit.Window("recap", W, H)
        panel = WINDOW_MANAGER:CreateControl("AntiDK2ClassicRecap", win, CT_CONTROL)
        panel:SetAnchorFill(win)
        panel:SetHidden(true)

        caption = Label(panel, Font(22), C.DANGER, TEXT_ALIGN_CENTER)
        caption:SetAnchor(TOP, panel, TOP, 0, 0)
        killer = Label(panel, Font(34), C.WHITE, TEXT_ALIGN_CENTER)
        killer:SetAnchor(TOP, caption, BOTTOM, 0, 0)
        summary = Label(panel, Font(17), C.GREY, TEXT_ALIGN_CENTER)
        summary:SetAnchor(TOP, killer, BOTTOM, 0, 0)
        local prev = summary
        for i = 1, LINES do
            local l = Label(panel, Font(17), C.WHITE, TEXT_ALIGN_CENTER)
            l:SetAnchor(TOP, prev, BOTTOM, 0, i == 1 and 6 or 0)
            l:SetHidden(true)
            lines[i], prev = l, l
        end
        Recap.ApplyText()
    end
end

--- Put the classic modules in place of the clean ones. Call before Init().
function Classic.Install()
    ADK.UI.Radar, ADK.UI.Corrosive, ADK.UI.Alerts, ADK.UI.Recap = Radar, Corrosive, Alerts, Recap
end
