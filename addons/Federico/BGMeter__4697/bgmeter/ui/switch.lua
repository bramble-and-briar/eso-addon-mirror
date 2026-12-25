BGMeter = BGMeter or {}
local BGMeter = BGMeter
BGMeter.UI = BGMeter.UI or {}

local K = BGMeter.Constants
local P = BGMeter.Plot.primitives
local S = BGMeter.Plot.style
local SW = K.SWITCH

local Switch = {}
local UPDATE = "BGMeterSwitch"
local moving, nmoving = {}, 0

local function paint(sw, k)
    sw.k = k
    local shade = SW.off + (1 - SW.off) * k
    sw.track:SetColor(shade, shade, shade, 1)
    local g = SW.light
    sw.light:SetColor(g[1] * k, g[2] * k, g[3] * k, SW.shade + (1 - SW.shade) * k)
    local ks = SW.knob_off + (1 - SW.knob_off) * k
    sw.knob:SetColor(ks, ks, ks, 1)
    sw.knob:ClearAnchors()
    sw.knob:SetAnchor(CENTER, sw.track, LEFT, sw.x0 + (sw.x1 - sw.x0) * k, 0)
end

local function labels(sw)
    local idle = sw.hot and K.COLOR.gold or K.COLOR.text_dim
    S.color(sw.left, sw.on and idle or K.COLOR.text)
    S.color(sw.right, sw.on and K.COLOR.text or idle)
end

local function tick()
    local t = BGMeter.zenimax.api.now_ms()
    for i = nmoving, 1, -1 do
        local sw = moving[i]
        local u = (t - sw.t0) / SW.ms
        if u >= 1 then
            paint(sw, sw.to)
            sw.moving = false
            moving[i] = moving[nmoving]
            moving[nmoving] = nil
            nmoving = nmoving - 1
        else
            local v = 1 - u
            paint(sw, sw.from + (sw.to - sw.from) * (1 - v * v * v))
        end
    end
    if nmoving == 0 then BGMeter.zenimax.events.unregister_update(UPDATE) end
end

function Switch.set(sw, on, animate)
    on = on and true or false
    if sw.on == on and sw.k ~= nil then return end
    local from = sw.k
    sw.on = on
    labels(sw)
    local to = on and 1 or 0
    if animate and from ~= nil and BGMeter.Prefs.get("animate") then
        sw.from, sw.to, sw.t0 = from, to, BGMeter.zenimax.api.now_ms()
        if not sw.moving then
            sw.moving = true
            nmoving = nmoving + 1
            moving[nmoving] = sw
            if nmoving == 1 then BGMeter.zenimax.events.register_update(UPDATE, 0, tick) end
        end
    else
        sw.from, sw.to = to, to
        paint(sw, to)
    end
end

function Switch.new(parent, left, right, on_toggle, tip)
    local c = BGMeter.zenimax.ui.create_control(nil, parent, CT_CONTROL)
    local w, h = SW.w, SW.h
    local sw = { c = c, w = w, h = h, on = false, hot = false }
    sw.left = P.label(c, S.FONT.small, K.COLOR.text)
    sw.left:SetText(left)
    sw.right = P.label(c, S.FONT.small, K.COLOR.text_dim)
    sw.right:SetText(right)
    local lw, rw = sw.left:GetTextWidth(), sw.right:GetTextWidth()
    sw.left:SetDimensions(lw, h)
    sw.left:SetAnchor(LEFT, c, LEFT, 0, 0)
    sw.track = P.icon(c, "bgmeter/assets/switch/track.dds")
    sw.track:SetDimensions(w, h)
    sw.track:SetAnchor(LEFT, sw.left, RIGHT, SW.gap, 0)
    sw.light = P.icon(c, "bgmeter/assets/switch/light.dds")
    sw.light:SetAnchorFill(sw.track)
    sw.light:SetDrawLevel(1)
    sw.knob = P.icon(c, "bgmeter/assets/switch/knob.dds")
    local kd = h * SW.knob
    sw.knob:SetDimensions(kd, kd)
    sw.knob:SetDrawLevel(2)
    sw.right:SetDimensions(rw, h)
    sw.right:SetAnchor(LEFT, sw.track, RIGHT, SW.gap, 0)
    c:SetDimensions(lw + rw + w + 2 * SW.gap, h)
    local reach = kd * SW.disc * 0.45
    sw.x0 = h * SW.rim + reach
    sw.x1 = w - h * SW.rim - reach
    c:SetMouseEnabled(true)
    c:SetHandler("OnMouseUp", function(_, _, upInside)
        if upInside then on_toggle(not sw.on) end
    end)
    c:SetHandler("OnMouseEnter", function()
        sw.hot = true
        labels(sw)
        local U = BGMeter.UI._win
        if tip and U and U.card_show then U.card_show(c, TOP, tip) end
    end)
    c:SetHandler("OnMouseExit", function()
        sw.hot = false
        labels(sw)
        local U = BGMeter.UI._win
        if U and U.card_hide then U.card_hide() end
    end)
    paint(sw, 0)
    labels(sw)
    sw.k = nil
    return sw
end

BGMeter.UI.switch = Switch
