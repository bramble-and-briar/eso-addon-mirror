local ME = AllinOne
local GF = ME.GroupFrames
local Shared = GF.share

--------------------------------------------------
-- DPS Strip
--------------------------------------------------
local BAR_ALPHA  = 0.9
local METER_KEYS = { dps = "meterDpsColor", hps = "meterHpsColor" }

local tops = { dps = 0, hps = 0 }

function Shared.StripsOn()
    local meter = ME.Meter
    if not meter then return false end
    if GF.preview or GF.moving then return meter:UsesFrames() end
    return meter:UsesStrips() and meter:NumbersShowing() == true
end

function Shared.WantsStrip(d)
    local share = d.share
    if not share or d.offline then return false end
    if (share.dps or 0) <= 0 and (share.raw or 0) <= 0 then return false end
    return Shared.StripsOn()
end

function Shared.LayoutStrip(f, size, width, top)
    local k = size / Shared.BASE_SIZE
    if not f.strip then
        local name = "AllinOne_GroupFrame" .. f.index
        f.strip = Shared.RoundedBar(name .. "Strip", f.control, 3, { 1, 1, 1, BAR_ALPHA })
        f.rate = Shared.Label(name .. "Rate", f.control, TEXT_ALIGN_LEFT)
        f.amount = Shared.Label(name .. "Amount", f.control, TEXT_ALIGN_RIGHT)
    end
    local height = zo_floor(Shared.STRIP_H * k + 0.5)
    local font = Shared.Font(zo_max(9, zo_floor(Shared.STRIP_SIZE * k + 0.5)))
    local middle = top + zo_floor(height / 2) + zo_floor(Shared.STRIP_DROP * k + 0.5)
    f.stripY, f.stripW, f.stripH = top, width, height

    f.amount:SetFont(font)
    f.amount:ClearAnchors()
    f.amount:SetAnchor(RIGHT, f.control, TOPLEFT, width - f.textInset, middle)
    f.rate:SetFont(font)
    f.rate:ClearAnchors()
    f.rate:SetAnchor(LEFT, f.control, TOPLEFT, f.textInset, middle)
    f.rate:SetAnchor(RIGHT, f.amount, LEFT, -f.textInset, 0, ANCHOR_CONSTRAINS_X)
    return height
end

function Shared.HideStrip(f)
    f.rankKey = nil
    if not f.strip then return end
    f.strip:SetHidden(true)
    f.rate:SetHidden(true)
    f.amount:SetHidden(true)
end

local function IsHealer(d, share)
    local raw, dps = share.raw or 0, share.dps or 0
    if d.role and d.role ~= LFG_ROLE_INVALID then return d.role == LFG_ROLE_HEAL and (raw > 0 or dps <= 0) end
    return raw > dps
end

local function PercentText(damage)
    if not damage then return "" end
    local total
    if GF.preview or GF.moving then
        total = Shared.PREVIEW_TOTAL
    else
        total = ME.Meter:Stats().total
    end
    if not total or total <= 0 then return "" end
    return ME.Meter.share.ShareText(damage / total * 100)
end

function Shared.FillStrip(f, d)
    local share = d.share
    if not f.tall or not Shared.WantsStrip(d) then
        Shared.HideStrip(f)
        return
    end
    local healer = IsHealer(d, share)
    local value = healer and (share.raw or 0) or (share.dps or 0)
    local amount = healer and share.healing or share.damage
    local rate
    if healer then
        rate = Shared.Short(share.hps or 0) .. " / " .. Shared.Short(value) .. " HPS"
    else
        rate = Shared.Short(value) .. " DPS" .. PercentText(amount)
    end

    f.rate:SetText(rate)
    f.rate:SetHidden(false)
    f.amount:SetText(amount and Shared.TotalText(amount) or "")
    f.amount:SetHidden(amount == nil)

    f.rankKey = healer and "hps" or "dps"
    f.rankValue = value
    local meter = ME.Meter.share
    local key = METER_KEYS[f.rankKey]
    local r, g, b = meter.ColorOf(meter.SV()[key], meter.SCOPED[key])
    f.strip:SetColor(r, g, b, BAR_ALPHA)
end

function GF:RankStrips()
    tops.dps, tops.hps = 0, 0
    local any = false
    for i = 1, Shared.memberCount do
        local f = Shared.frames[i]
        if f and f.rankKey then
            any = true
            tops[f.rankKey] = zo_max(tops[f.rankKey], f.rankValue)
        end
    end
    if not any then return end
    for i = 1, Shared.memberCount do
        local f = Shared.frames[i]
        if f and f.rankKey then
            local top = tops[f.rankKey]
            local pct = top > 0 and f.rankValue / top or 0
            f.strip:SetHidden(pct <= 0)
            if pct > 0 then
                local radius = f.radius
                local width = zo_floor(f.stripW * pct)
                local full = width > f.stripW - radius
                f.strip:SetCorners(radius, false, true, full)
                f.strip:Place(0, f.stripY, full and f.stripW or width, f.stripH)
            end
        end
    end
end
