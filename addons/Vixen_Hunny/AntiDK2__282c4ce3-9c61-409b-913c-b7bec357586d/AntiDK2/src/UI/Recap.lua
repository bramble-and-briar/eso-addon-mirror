--[[---------------------------------------------------------------------------
    AntiDK2 - Death recap (shown when a tracked DK kills you)

      ┌──────────────────────────────────────┐
      │ KILLED BY                            │
      │ Scalebreaker Vex                     │
      │ 48.2k · 31 hits · Molten Whip        │
      ├──────────────────────────────────────┤
      │ [ic] Molten Whip           crit 12.9k│  last hits, newest first
      │ [ic] Power Lash                 8.3k │
      ├━━━━━━━━━━━━━━━━━━━━━━━───────────────┤  2px, time left on screen
      └──────────────────────────────────────┘
-----------------------------------------------------------------------------]]

local ADK = AntiDK2
local Kit = ADK.UI.Kit
local M   = {}
ADK.UI.Recap = M

local C       = ADK.COLORS
local PAD     = Kit.PAD
local WIDTH   = 300
local LINES   = 4
local LINE_H  = 24
local TOP_H   = 82
local HOLD_MS = 7000

local win, card, killer, summary, rule, bar, capLbl
local lines = {}
local shownAt = 0

local function Height(n) return TOP_H + (n > 0 and (Kit.GAP + n * LINE_H) or 0) + PAD end

local function IsCrit(r)
    return r.result == ACTION_RESULT_CRITICAL_DAMAGE or r.result == ACTION_RESULT_DOT_TICK_CRITICAL
        or (type(r.resultName) == "string" and r.resultName:upper():find("CRIT") ~= nil)
end

local function Tick(now)
    local t = (now - shownAt) / HOLD_MS
    bar:SetValue(1 - t)
    if t >= 1 then Kit.FadeOut(card, 260); return false end
end

--- e: Trackers enemy entry; recap: LibFights death recap rows (may be nil)
function M.Show(e, recap)
    if not card then return end
    Kit.Hold("recap", HOLD_MS + 500)     -- you are out of combat once dead
    killer:SetText(e.name)
    local top = ADK.Trackers.TopAbility(e)
    local parts = { ADK.Short(e.damage), e.hits .. (e.hits == 1 and " hit" or " hits") }
    if top then parts[#parts + 1] = ADK.Data.Name(top) end
    summary:SetText(table.concat(parts, ADK.Colorize(C.FAINT, "  ·  ")))

    local hits = {}
    if type(recap) == "table" then
        for i = #recap, 1, -1 do
            local r = recap[i]
            if (r.hit or 0) > 0 and r.source and r.source ~= "" and not ADK.IsPlayerName(r.source) then
                hits[#hits + 1] = r
                if #hits >= LINES then break end
            end
        end
    end
    for i, line in ipairs(lines) do
        local r = hits[i]
        line.root:SetHidden(not r)
        if r then
            local crit = IsCrit(r)
            line.icon:SetIcon(ADK.Data.Icon(r.abilityId))
            line.name:SetText((r.abilityName and r.abilityName ~= "") and r.abilityName or ADK.Data.Name(r.abilityId))
            line.name:SetColor(ADK.RGB(ADK.Data.IsDKAbility(r.abilityId) and C.TEXT or C.MUTED))
            line.dmg:SetText(ADK.Short(r.hit))
            line.dmg:SetColor(ADK.RGB(crit and C.DANGER or C.TEXT))
            line.crit:SetHidden(not crit)
        end
    end
    rule:SetHidden(#hits == 0)

    local h = Height(#hits)
    card:SetHeight(h)
    win:SetDimensions(WIDTH, h)
    shownAt = ADK.Now()
    bar:SetValue(1)
    Kit.FadeIn(card, 160)
    Kit.Ticker("recap", Tick)
end

function M.ApplyText()
    if capLbl then capLbl:SetText(ADK.Text("textKilledBy")) end
end

function M.Test()
    ADK.Trackers.InjectTestData()
    local IDS = ADK.IDS
    local e = ADK.Trackers.GetEnemies()["Scalebreaker Vex"]
    M.Show(e, {
        { abilityId = IDS.SHATTERING_ROCKS, hit = 6120,  source = e.name },
        { abilityId = IDS.POWER_LASH,       hit = 8333,  source = "Ash-in-the-Wind" },
        { abilityId = IDS.MOLTEN_ATTACK,    hit = 12940, source = e.name, result = ACTION_RESULT_CRITICAL_DAMAGE },
    })
end

function M.Init()
    win  = Kit.Window("recap", WIDTH, Height(LINES))
    card = Kit.Surface(win, WIDTH, Height(LINES))
    card:SetAnchor(TOP, win, TOP, 0, 0)
    card:SetHidden(true)

    local cap = Kit.Label(card, 11, "bold", C.DANGER)
    cap:SetAnchor(TOPLEFT, card, TOPLEFT, PAD, PAD)
    cap:SetText(ADK.Text("textKilledBy"))
    capLbl = cap

    killer = Kit.Label(card, 22, "display", C.TEXT)
    killer:SetAnchor(TOPLEFT, cap, BOTTOMLEFT, 0, 2)
    killer:SetWidth(WIDTH - 2 * PAD)
    killer:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)

    summary = Kit.Label(card, 12, "medium", C.MUTED)
    summary:SetAnchor(TOPLEFT, killer, BOTTOMLEFT, 0, 0)
    summary:SetWidth(WIDTH - 2 * PAD)
    summary:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)

    rule = Kit.Rule(card)
    rule:SetAnchor(TOPLEFT, card, TOPLEFT, 0, TOP_H)
    rule:SetWidth(WIDTH)

    for i = 1, LINES do
        local root = WINDOW_MANAGER:CreateControl("AntiDK2RecapLine" .. i, card, CT_CONTROL)
        root:SetDimensions(WIDTH - 2 * PAD, LINE_H)
        root:SetAnchor(TOPLEFT, card, TOPLEFT, PAD, TOP_H + Kit.GAP + (i - 1) * LINE_H)
        root:SetHidden(true)

        local icon = Kit.Icon(root, 16)
        icon:SetAnchor(LEFT, root, LEFT, 0, 0)
        local name = Kit.Label(root, 13, "medium", C.TEXT)
        name:SetAnchor(LEFT, icon, RIGHT, 8, 0)
        name:SetWidth(WIDTH - 2 * PAD - 110)
        name:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
        local dmg = Kit.Label(root, 14, "display", C.TEXT, TEXT_ALIGN_RIGHT)
        dmg:SetAnchor(RIGHT, root, RIGHT, 0, 0)
        local crit = Kit.Label(root, 10, "bold", C.DANGER, TEXT_ALIGN_RIGHT)
        crit:SetAnchor(RIGHT, dmg, LEFT, -6, 1)
        crit:SetText("CRIT")
        crit:SetHidden(true)

        lines[i] = { root = root, icon = icon, name = name, dmg = dmg, crit = crit }
    end

    bar = Kit.Bar(card, WIDTH - 2, 2, C.DANGER)
    bar:SetAnchor(BOTTOMLEFT, card, BOTTOMLEFT, 1, -1)
    bar:ShowTrack(false)
end
