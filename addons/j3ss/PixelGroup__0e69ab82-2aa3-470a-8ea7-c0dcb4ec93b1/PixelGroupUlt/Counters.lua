-- The strip above the cards: how many are on crown, how many ultimates are ready.
local PGU = PixelGroupUlt
local HEIGHT = 17
local box, bg, frame, crown, stack, ready

function PGU.CreateCounters()
    box = WINDOW_MANAGER:CreateControl(nil, PGU.root, CT_CONTROL)
    bg = PGU.Texture(box, "white", 1)
    frame = PGU.NewNine(box, "panel", 2)
    crown = PGU.Texture(box, "crown", 3)
    stack = PGU.NewText(box, 4)
    ready = PGU.NewText(box, 4)
    PGU.counterBox, PGU.stackText, PGU.readyText = box, stack, ready
end

local function Used()
    return PGU.sv.showStack or PGU.sv.showReady
end

function PGU.CountersHeight()
    return Used() and HEIGHT * PGU.sv.counterSize / 100 + PGU.sv.gapY or 0
end

function PGU.LayoutCounters()
    local sv = PGU.sv
    local f = sv.counterSize / 100
    local W, px = PGU.CardWidth() / f, PGU.px * f
    PGU.Place(box, PGU.root, 0, 0, W, HEIGHT, px)
    PGU.Place(bg, box, 1, 1, W - 2, HEIGHT - 2, px)
    PGU.TintBack(bg, sv.c.bg, sv.bgOpacity)
    frame:Place(0, 0, W, HEIGHT, px)
    frame:Color(sv.c.border)
    PGU.Place(crown, box, 5, 3, 15, 11, px)
    crown:SetHidden(not sv.showStack)
    stack.scale, ready.scale = px, px
    stack:Place(23, 5, 0)
    ready:Place(W - 6, 5, 1)
    box:SetAlpha(sv.opacity / 100)
end

function PGU.UpdateCounters()
    local sv, t = PGU.sv, PGU.totals
    local show = Used() and (PGU.preview or IsUnitGrouped("player"))
    box:SetHidden(not show)
    if not show then return end
    stack:Set(sv.showStack and t.near .. "/" .. t.players or "")
    stack:Color(t.players > 0 and t.near == t.players and sv.c.near or sv.c.counter)
    -- Use the shorter wording when the card is narrow.
    local long = t.ready .. " ULTS READY"
    local room = PGU.CardWidth() * 100 / sv.counterSize - 12 - (sv.showStack and 17 + PGU.TextWidth(stack.text) + 6 or 0)
    if t.ready == 1 then long = "1 ULT READY" end
    ready:Set(not sv.showReady and "" or PGU.TextWidth(long) <= room and long or "ULTS " .. t.ready)
    ready:Color(t.ready > 0 and sv.c.ready or sv.c.counter)
end
