-- Blackmoon Herald. Copyright 2026 Soral. All rights reserved. Free for personal use, see LICENSE.txt.
-- The stone look: dark slate, bronze corners with a gem, the wolf crest, carved plates and buttons.
-- Drawing only: nothing here knows what a window does. The pieces fit any size, so other windows
-- can take them: Look.Border for a frame, Look.Plate, Look.Button, Look.Step and Look.Field for what is in it.
local HUD = BlackmoonHerald
local WM, EM = WINDOW_MANAGER, EVENT_MANAGER
local MEDIA = "BlackmoonHerald/media/"
local Look = {}
HUD.Look = Look

local WHOLE = { 0, 1, 0, 1 }
local METAL, LIT, EMBER = { 0.85, 0.85, 0.85, 1 }, { 1, 1, 1, 1 }, { 1, 0.5, 0.16, 1 }
local BRONZE = { 1.75, 1.25, 0.72, 1 } -- the stone button that does the work
local RAIL = 15.5
-- The one black behind every window, so that they are all alike. It was 0.135 at the crafting stations and let 3% of the
-- world through; this solid ground looks like that window with a dim room behind it (39, 37, 33 in the real game, HDR, 45%).
Look.BLACK = { 0.15, 0.142, 0.135, 1 }
Look.ABOVE = 45 -- how far the crest reaches over the frame

-- One picture. It hangs on parent, whose size and place it follows by the caller's anchors.
local function Piece(parent, name, file, at, level, colour, coords)
    local t = WM:CreateControl(name, parent, CT_TEXTURE)
    t:SetTexture(MEDIA .. file .. ".dds")
    local c = coords or WHOLE
    t:SetTextureCoords(c[1], c[2], c[3], c[4])
    t:SetMouseEnabled(false)
    if at.tier then t:SetDrawTier(at.tier) end
    t:SetDrawLayer(at.layer)
    t:SetDrawLevel(zo_max(at.level + level, 0))
    HUD.Tone(t, file, colour or METAL)
    return t
end
local INSIDE = { layer = DL_BACKGROUND, level = 0 }

-- A picture whose two ends keep their shape: cap is the share of the picture that is an end, wide its
-- width on the screen. Fills "over", a little higher if asked.
local function Slices(over, name, file, cap, wide, level, colour, more)
    local parts, up = {}, more or 0
    for i, c in ipairs({ { 0, cap }, { cap, 1 - cap }, { 1 - cap, 1 } }) do parts[i] = Piece(over, name .. i, file, INSIDE, level, colour, { c[1], c[2], 0, 1 }) end
    parts[1]:SetAnchor(TOPLEFT, over, TOPLEFT, 0, -up)
    parts[1]:SetAnchor(BOTTOMRIGHT, over, BOTTOMLEFT, wide, up)
    parts[2]:SetAnchor(TOPLEFT, over, TOPLEFT, wide, -up)
    parts[2]:SetAnchor(BOTTOMRIGHT, over, BOTTOMRIGHT, -wide, up)
    parts[3]:SetAnchor(TOPLEFT, over, TOPRIGHT, -wide, -up)
    parts[3]:SetAnchor(BOTTOMRIGHT, over, BOTTOMRIGHT, 0, up)
    return parts
end
local function Show(parts, on) for _, part in ipairs(parts) do part:SetHidden(not on) end end

-- What a control does already when the pointer or the controller comes to it stays, ours is added.
local function OnHover(control, run)
    local enter, exit = control.GetHandler and control:GetHandler("OnMouseEnter"), control.GetHandler and control:GetHandler("OnMouseExit")
    control:SetHandler("OnMouseEnter", function(...) if enter then enter(...) end run(true) end)
    control:SetHandler("OnMouseExit", function(...) if exit then exit(...) end run(false) end)
end

-- The frame: rails, corners with their gems, the crest. The caller anchors it.
-- at: place in the drawing order. size: 1 as in the big windows, less for small ones.
function Look.Border(name, parent, at, size)
    size = size or 1
    local frame = WM:CreateControl(name, parent, CT_CONTROL)
    frame:SetMouseEnabled(false)
    local rail = RAIL * size
    local top = Piece(frame, name .. "Top", "st_rail_h", at, 2)
    top:SetAnchor(TOPLEFT, frame, TOPLEFT, 0, 0)
    top:SetAnchor(BOTTOMRIGHT, frame, TOPRIGHT, 0, rail)
    local bottom = Piece(frame, name .. "Bottom", "st_rail_h", at, 2, nil, { 1, 0, 0, 1 })
    bottom:SetAnchor(TOPLEFT, frame, BOTTOMLEFT, 0, -rail)
    bottom:SetAnchor(BOTTOMRIGHT, frame, BOTTOMRIGHT, 0, 0)
    local left = Piece(frame, name .. "Left", "st_rail_v", at, 2)
    left:SetAnchor(TOPLEFT, frame, TOPLEFT, 0, 0)
    left:SetAnchor(BOTTOMRIGHT, frame, BOTTOMLEFT, rail, 0)
    local right = Piece(frame, name .. "Right", "st_rail_v", at, 2, nil, { 1, 0, 0, 1 })
    right:SetAnchor(TOPLEFT, frame, TOPRIGHT, -rail, 0)
    right:SetAnchor(BOTTOMRIGHT, frame, BOTTOMRIGHT, 0, 0)
    frame.lights = {}
    for i, c in ipairs({ { TOPLEFT, -1, -1, 0, 1, 0, 1 }, { TOPRIGHT, 1, -1, 1, 0, 0, 1 }, { BOTTOMLEFT, -1, 1, 0, 1, 1, 0 }, { BOTTOMRIGHT, 1, 1, 1, 0, 1, 0 } }) do
        local corner = Piece(frame, name .. "Corner" .. i, "st_corner", at, 5, LIT, { c[4], c[5], c[6], c[7] })
        corner:SetDimensions(89 * size, 88 * size)
        corner:SetAnchor(c[1], frame, c[1], 6 * size * c[2], 4 * size * c[3])
        local light = Piece(frame, name .. "Light" .. i, "st_glow", at, 6, EMBER)
        light:SetBlendMode(TEX_BLEND_MODE_ADD)
        light:SetDimensions(84 * size, 84 * size)
        light:SetAnchor(CENTER, frame, c[1], -9 * size * c[2], -10 * size * c[3]) -- the middle of the gem
        light:SetHidden(true)
        frame.lights[i] = light
    end
    local crest = Piece(frame, name .. "Crest", "st_crest", at, 6, LIT)
    crest:SetDimensions(319 * size, 74.5 * size)
    crest:SetAnchor(TOP, frame, TOP, 0, -Look.ABOVE * size)
    frame.crest = crest
    return frame
end

-- Dark stone over the whole of "over".
function Look.Ground(over, name, at, level, inset, alpha)
    local ground = Piece(over, name, "st_ground", at, level, { Look.BLACK[1], Look.BLACK[2], Look.BLACK[3], alpha or 1 }) -- solid: with HDR even a little of a bright world shines through
    ground:SetAnchor(TOPLEFT, over, TOPLEFT, inset, inset)
    ground:SetAnchor(BOTTOMRIGHT, over, BOTTOMRIGHT, -inset, -inset)
    return ground
end

-- A carved wooden plate in place of the plain highlight of a choice at the left (Kit.AddChoices).
local function Plate(choice, name)
    Slices(choice, name .. "Plate", "st_plate", 20 / 212, 23, 1, METAL, -2)
    local over = Slices(choice, name .. "PlateOver", "st_plate_on", 20 / 212, 23, 2, { 0.8, 0.8, 0.8, 0.45 }, -2)
    Show(over, false)
    -- "back" is shown for the chosen one, by the window itself.
    choice.back:SetTexture(MEDIA .. "st_plate_on.dds")
    HUD.Tone(choice.back, "st_plate_on", LIT)
    choice.back:ClearAnchors()
    choice.back:SetAnchor(TOPLEFT, choice, TOPLEFT, 0, 2)
    choice.back:SetDimensions(choice:GetWidth(), choice:GetHeight() - 4)
    choice.mark:SetAlpha(0)
    choice.label:ClearAnchors()
    choice.label:SetAnchor(LEFT, choice, LEFT, 28, 0)
    choice.label:SetWidth(choice:GetWidth() - 52)
    OnHover(choice, function(on) Show(over, on and choice.back:IsHidden()) end)
end

-- Stone with pointed ends for Kit.Button. strong: the one that makes or takes apart, in bronze.
function Look.Button(button, strong)
    local name = button:GetName()
    local art = _G[name .. "Art"]
    if art then art:SetHidden(true) end
    local parts = Slices(button, name .. "Stone", "st_button", 35 / 193, 38, 3, strong and BRONZE or METAL, 2)
    local glow = Piece(button, name .. "Shine", "st_glow", INSIDE, 4, EMBER)
    glow:SetBlendMode(TEX_BLEND_MODE_ADD)
    glow:SetAlpha(0.45)
    glow:SetAnchor(TOPLEFT, button, TOPLEFT, 24, 1)
    glow:SetAnchor(BOTTOMRIGHT, button, BOTTOMRIGHT, -24, -1)
    glow:SetHidden(true)
    OnHover(button, function(on) glow:SetHidden(not on) end)
    return parts
end

-- A small framed square behind a sign such as < or +, which stays a text.
function Look.Step(label, size, tone)
    size = size or 26
    local name = label:GetName()
    local square = Piece(label, name .. "Square", "st_step", INSIDE, 3, tone)
    square:SetDimensions(size, size)
    square:SetAnchor(CENTER, label, CENTER, 0, 0)
    local glow = Piece(label, name .. "Shine", "st_glow", INSIDE, 4, EMBER)
    glow:SetBlendMode(TEX_BLEND_MODE_ADD)
    glow:SetAlpha(0.6)
    glow:SetDimensions(size, size)
    glow:SetAnchor(CENTER, label, CENTER, 0, 0)
    glow:SetHidden(true)
    OnHover(label, function(on) glow:SetHidden(not on) end)
end

-- The frame of a field to type in; the game's own backdrop behind the text is emptied.
function Look.Field(hole)
    hole:SetCenterColor(0, 0, 0, 0)
    hole:SetEdgeColor(0, 0, 0, 0)
    hole:SetDrawLayer(DL_CONTROLS)
    Slices(hole, hole:GetName() .. "Field", "st_field", 10 / 211, 12, 3, METAL)
end

-- The rows of a list: olive stone, bronze light from the left on the chosen one.
local function Row(row, name)
    row.shine = Piece(row, name .. "Shine", "st_row", INSIDE, 4, { 1, 0.6, 0.22, 1 })
    row.shine:SetAnchor(TOPLEFT, row.back, TOPLEFT, 0, 0)
    row.shine:SetAnchor(BOTTOMRIGHT, row.back, BOTTOMRIGHT, 0, 0)
    row.shine:SetHidden(true)
    row.icon:SetDrawLayer(DL_CONTROLS) -- above the light and the stone
end
function Look.Shade(row)
    if not row.shine then return end
    local chosen = row.item and row.item.chosen
    local tone = HUD.sv.tone or 1
    row.back:SetColor(0.5 * tone, 0.47 * tone, 0.36 * tone, 0.1)
    row.shine:SetHidden(not (chosen or row.over))
    row.shine:SetAlpha(chosen and (row.over and 1 or 0.85) or 0.45)
end

local OLD = { "Ground", "Stone", "Top", "Bottom", "Left", "Right", "Corner1", "Corner2", "Corner3", "Corner4", "Crest", "Foot", "Rule", "RuleMiddle", "Side", "SideLine", "UseLine" }
local POST_X = 268

-- A whole station window, once everything is in it.
function Look.Station(window, listTop, lineY)
    if window.look then return end
    local name = window:GetName()
    for _, old in ipairs(OLD) do if _G[name .. old] then _G[name .. old]:SetHidden(true) end end
    local own = name .. "Look"
    local border = Look.Border(own, window, INSIDE)
    border:SetAnchorFill(window)
    window.look = border
    Look.Ground(border, own .. "Ground", INSIDE, 0, 5)
    window:SetScale(zo_min(1, GuiRoot:GetHeight() * 0.99 / (window:GetHeight() + 2 * Look.ABOVE))) -- the crest stands above it
    if window.SetClampedToScreenInsets then window:SetClampedToScreenInsets(-6, -Look.ABOVE, 6, 4) end
    -- the header: lighter stone, a carved panel with a glowing rune on both sides of the title
    local head = Piece(border, own .. "Head", "st_head", INSIDE, 1, { 0.8, 0.8, 0.8, 1 })
    head:SetAnchor(TOPLEFT, border, TOPLEFT, 10, 12)
    head:SetAnchor(BOTTOMRIGHT, border, TOPRIGHT, -10, 90)
    for i, side in ipairs({ { TOPLEFT, 1, 0, 1 }, { TOPRIGHT, -1, 1, 0 } }) do
        local knot = Piece(border, own .. "Knot" .. i, "st_knot", INSIDE, 3, METAL, { side[3], side[4], 0, 1 })
        knot:SetDimensions(257, 52)
        knot:SetAnchor(side[1], border, side[1], 20 * side[2], 25)
        local light = Piece(border, own .. "Rune" .. i, "st_glow", INSIDE, 4, EMBER)
        light:SetBlendMode(TEX_BLEND_MODE_ADD)
        light:SetDimensions(130, 90)
        light:SetAnchor(CENTER, border, side[1], 49 * side[2], 53)
        light:SetHidden(true)
        border.lights[#border.lights + 1] = light
        local fin = Piece(border, own .. "Fin" .. i, "st_ledge_end", INSIDE, 4, METAL, { side[3], side[4], 0, 1 })
        fin:SetDimensions(29, 23)
        fin:SetAnchor(side[1], border, side[1], 13 * side[2], 79)
    end
    local ledge = Piece(border, own .. "Ledge", "st_ledge", INSIDE, 3)
    ledge:SetAnchor(TOPLEFT, border, TOPLEFT, 14, 85)
    ledge:SetAnchor(BOTTOMRIGHT, border, TOPRIGHT, -14, 96)
    -- the post between the pages and the list
    local post = Piece(border, own .. "Post", "st_post", INSIDE, 2)
    post:SetAnchor(TOPLEFT, border, TOPLEFT, POST_X, 95)
    post:SetAnchor(BOTTOMRIGHT, border, BOTTOMLEFT, POST_X + 11, -13)
    for i, c in ipairs({ { TOP, TOPLEFT, 95, 0, 1 }, { BOTTOM, BOTTOMLEFT, -13, 1, 0 } }) do
        local tip = Piece(border, own .. "Tip" .. i, "st_post_end", INSIDE, 3, METAL, { 0, 1, c[4], c[5] })
        tip:SetDimensions(35, 27)
        tip:SetAnchor(c[1], border, c[2], POST_X + 5.5, c[3])
    end
    local title, hint = _G[name .. "Title"], window.hint
    title:ClearAnchors()
    title:SetAnchor(TOP, window, TOP, 0, 23)
    hint:ClearAnchors()
    hint:SetAnchor(TOP, window, TOP, 0, 57)
    -- the emblem behind the list, the line of knots under it
    local kit = HUD.Kit
    local x, wide = kit.RIGHT_X + 6, kit.RIGHT_W - 6
    local emblem = Piece(border, own .. "Emblem", "st_emblem", INSIDE, 2, { 0.62, 0.62, 0.6, 0.24 })
    emblem:SetDimensions(368, 377)
    emblem:SetAnchor(TOP, border, TOPLEFT, x + wide / 2 + 14, listTop + 1)
    for i, c in ipairs({ { 0, 0.72 }, { 0.28, 1 } }) do
        local band = Piece(border, own .. "Band" .. i, "st_band", INSIDE, 3, METAL, { c[1], c[2], 0, 1 })
        band:SetDimensions(wide / 2, 14)
        band:SetAnchor(TOPLEFT, border, TOPLEFT, x + (i - 1) * wide / 2, lineY - 6)
    end
    for i, choice in ipairs(window.choices) do Plate(choice, own .. "Choice" .. i) end
    for i, row in ipairs(window.rows) do Row(row, own .. "Row" .. i) end
    Look.Field(window.search:GetParent())
    for _, step in ipairs({ window.less, window.more }) do Look.Step(step) end
    for _, slot in ipairs(window.slots or {}) do Look.Step(slot[2]) Look.Step(slot[4]) end
    for _, step in ipairs({ "StepDown", "StepUp" }) do if _G[name .. step] then Look.Step(_G[name .. step]) end end
    for _, button in ipairs({ "Make", "Apart", "All", "Every", "Game", "Close" }) do
        if _G[name .. button] then Look.Button(_G[name .. button], button == "Make" or button == "Apart") end
    end
    if window.cross then Look.PlaceCross(window.cross, border, _G[own .. "Knot2"]) end
end

-- The gems and runes light up and fade: once when a window opens, brighter when something was made.
local FLARE = "BlackmoonHeraldLookFlare"
function Look.Flare(window, strength)
    local border = window and window.look
    if not border then return end
    if Look.fading then Look.fading() end
    local from, long = GetFrameTimeMilliseconds(), 1400
    local function Stop()
        EM:UnregisterForUpdate(FLARE)
        for _, light in ipairs(border.lights) do light:SetHidden(true) end
        Look.fading = nil
    end
    Look.fading = Stop
    for _, light in ipairs(border.lights) do
        light:SetAlpha(0)
        light:SetHidden(false)
    end
    EM:RegisterForUpdate(FLARE, 30, function()
        local at = (GetFrameTimeMilliseconds() - from) / long
        if at >= 1 or window:IsHidden() then return Stop() end
        local alpha = strength * (at < 0.2 and at / 0.2 or (1 - at) / 0.8)
        for _, light in ipairs(border.lights) do light:SetAlpha(alpha) end
    end)
end

-- The writ helper's panel beside the window.
function Look.Panel(panel, title)
    local ground = _G[panel:GetName() .. "Ground"]
    if ground then ground:SetHidden(true) end
    panel.look = Look.Border(panel:GetName() .. "Look", panel, INSIDE, 0.7)
    panel.look:SetAnchorFill(panel)
    Look.Ground(panel.look, panel:GetName() .. "LookGround", INSIDE, 0, 4)
    title:ClearAnchors()
    title:SetAnchor(TOP, panel, TOP, 0, 16)
    Look.Button(panel.button, true)
end

-- What is inside the game's own windows. The game makes its rows and buttons while a window is open,
-- so the open windows are read again and again, a part at a time, and each piece is dressed once. Only the
-- looks change: pictures are swapped or covered, nothing is moved, and every handler of the game stays.
local LINES = { horizontaldivider = true, centerscreen_topdivider = true, characterwindow_leftside_divider = true, questjournal_divider = true, wide_divider_left = "parent",
    wide_divider_right = "parent", horizontaldivider_dynamic = "parent", ava_rightcolumndivider_left = "parent", ava_rightcolumndivider_right = "parent" }
local ROWS = { listitem_backdrop = { "st_slab", { 0.62, 0.62, 0.62, 0.4 } }, listitem_backdrop_white = { "st_slab", { 0.62, 0.62, 0.62, 0.4 } },
    listitem_highlight = { "st_row", { 1, 0.6, 0.22 } }, listitem_selectedhighlight = { "st_row", { 1.3, 0.8, 0.3 } } } -- these two are faded by the game
local CREAM = { 0.96, 0.94, 0.87 }
local dressed, count, lines, areas, lists, watched = setmetatable({}, { __mode = "k" }), 0, {}, {}, {}, {}
local function NewName() count = count + 1 return "BlackmoonHeraldInside" .. count end
-- Where our pieces lie: right above the ground of the frame, so below everything the game writes and draws.
local floor = { layer = DL_BACKGROUND, level = 9 }
local ABOVE_FRAME = 8

-- The game draws most of its icons and buttons in the lowest layer, at level 0 or 1, where our stone would hide
-- them. So everything it draws in the open windows, except large pictures, goes above our pieces, all by the same
-- step: among themselves the order stays.
local DRAWN = {}
for _, kind in pairs({ CT_TEXTURE, CT_BUTTON, CT_LABEL, CT_BACKDROP, CT_STATUSBAR, CT_COOLDOWN, CT_EDITBOX, CT_SLIDER, CT_TEXTURECOMPOSITE }) do DRAWN[kind] = true end
local lifted = setmetatable({}, { __mode = "k" })
local function Lift(control, kind)
    if lifted[control] or not DRAWN[kind] then return end
    if floor.pad and (control:GetDrawTier() == DT_MEDIUM or control:GetDrawTier() == DT_HIGH) then lifted[control] = true return end
    if kind ~= CT_BUTTON and kind ~= CT_LABEL and control:GetWidth() >= 200 and control:GetHeight() >= 90 then return end
    lifted[control] = true
    if control:GetDrawLayer() > floor.layer then return end
    control:SetDrawLayer(floor.layer)
    control:SetDrawLevel(control:GetDrawLevel() + floor.level + 10)
end
local function LiftAll(control, depth)
    for i = 1, control:GetNumChildren() do
        local child = control:GetChild(i)
        if child and not (child:GetName() or ""):find("^BlackmoonHerald") then
            Lift(child, child:GetType())
            if depth < 8 then LiftAll(child, depth + 1) end
        end
    end
end

-- The band of knots instead of the thin white line, as under the lists at the crafting stations.
local BAND = 583 -- units of the whole picture
local function Line(texture, whole)
    texture:SetColor(0, 0, 0, 0)
    local over = whole and texture:GetParent() or texture
    dressed[texture] = "line"
    if lines[over] then return end
    lines[over] = true
    local part = zo_clamp(over:GetWidth() / 2 / BAND, 0.2, 1)
    local line = {}
    for i, c in ipairs({ { 0, part }, { 1 - part, 1 } }) do
        line[i] = Piece(over, NewName(), "st_band", floor, 1, METAL, { c[1], c[2], 0, 1 })
        line[i]:SetExcludeFromResizeToFitExtents(true)
        line[i]:SetHeight(12)
        line[i]:SetAnchor(LEFT, over, i == 1 and LEFT or CENTER, 0, 0)
        line[i]:SetAnchor(RIGHT, over, i == 1 and CENTER or RIGHT, 0, 0)
    end
    line.over = over
    lines[#lines + 1] = line
end

local function Swap(texture)
    local file = texture:GetTextureFileName()
    file = file and file:lower():match("([%w_]+)%.dds$")
    if not file then return end
    if LINES[file] then
        if dressed[texture] ~= "line" then
            Line(texture, LINES[file] == "parent")
        end
    elseif ROWS[file] then
        texture:SetTexture(MEDIA .. ROWS[file][1] .. ".dds")
        texture:SetTextureCoords(0, 1, 0, 1)
        HUD.Tone(texture, ROWS[file][1], ROWS[file][2])
    elseif (file == "centerscreen_indexarea_left" or file == "centerscreen_indexarea_right") and not dressed[texture] then
        -- the light shade behind the list at the left goes; a post of stone stands at its edge (Heads)
        dressed[texture] = true
        texture:SetColor(0, 0, 0, 0)
        if file:find("right", 1, true) then areas[#areas + 1] = texture end
    end
end

-- Three pieces under what a control writes.
local function Under(over, at, file, cap, wide, colour, more, width)
    local parts = {}
    local x, up = width or over:GetWidth(), more or 0
    for i, c in ipairs({ { 0, cap }, { cap, 1 - cap }, { 1 - cap, 1 } }) do
        local part = Piece(over, NewName(), file, at, 0, colour, { c[1], c[2], 0, 1 })
        part:SetExcludeFromResizeToFitExtents(true)
        parts[i] = part
    end
    parts[1]:SetAnchor(TOPLEFT, over, TOPLEFT, 0, -up)
    parts[1]:SetAnchor(BOTTOMRIGHT, over, BOTTOMLEFT, wide, up)
    parts[3]:SetAnchor(TOPLEFT, over, width and TOPLEFT or TOPRIGHT, width and x - wide or -wide, -up)
    parts[3]:SetAnchor(BOTTOMRIGHT, over, width and BOTTOMLEFT or BOTTOMRIGHT, width and x or 0, up)
    parts[2]:SetAnchor(TOPLEFT, parts[1], TOPRIGHT, 0, 0)
    parts[2]:SetAnchor(BOTTOMRIGHT, parts[3], BOTTOMLEFT, 0, 0)
    return parts
end

local function EmptyBox(box)
    box:SetCenterColor(0, 0, 0, 0)
    box:SetEdgeColor(0, 0, 0, 0)
    Under(box, floor, "st_field", 10 / 211, 12, { 1.2, 1.1, 0.95, 1 })
end

local function ScrollWidth(control)
    for _ = 1, 6 do
        control = control and control:GetParent()
        if control and control:GetType() == CT_SCROLL then return control:GetWidth(), control:GetParent() end
    end
end

local function Written(button)
    local label = button.GetLabelControl and button:GetLabelControl()
    return label and (label:GetText() or "") ~= ""
end

-- Titles and headings in the letters of our own windows, hardly taller than they were.
local STORY = "$(ANTIQUE_FONT)|%d|soft-shadow-thick"
local function Heading(label)
    local over = label:GetParent()
    if over and (over.sortHeaderGroup or over.key) then return end -- the head of a column has just the room for the game's letters
    local tall = label:GetFontHeight()
    local size = zo_round(tall)
    label:SetFont(STORY:format(size))
    local now = label:GetFontHeight()
    if now > tall * 1.08 then label:SetFont(STORY:format(zo_floor(size * tall * 1.08 / now))) end
    if label.SetModifyTextType then label:SetModifyTextType(MODIFY_TEXT_TYPE_NONE) end
    while size > 14 and label:WasTruncated() do
        size = size - 1
        label:SetFont(STORY:format(size))
    end
    label:SetColor(CREAM[1], CREAM[2], CREAM[3], 1)
end

-- Pieces that are shown while something is chosen.
local function Watch(control, parts, chosen)
    Show(parts, false)
    watched[#watched + 1] = { control = control, parts = parts, chosen = chosen }
end

-- One of the small round signs in a row that filter a list: a stone square, bronze for the chosen one.
local function Tab(control)
    local parts = {}
    for i, tone in ipairs({ METAL, { 2.2, 1.35, 0.6, 1 }, EMBER }) do
        parts[i] = Piece(control, NewName(), i == 3 and "st_glow" or "st_step", floor, i, tone)
        parts[i]:SetExcludeFromResizeToFitExtents(true)
        parts[i]:SetAnchor(TOPLEFT, control, TOPLEFT, 3, 1)
        parts[i]:SetAnchor(BOTTOMRIGHT, control, BOTTOMRIGHT, -3, -1)
    end
    parts[3]:SetBlendMode(TEX_BLEND_MODE_ADD)
    parts[3]:SetAlpha(0.6)
    Watch(control, { parts[2], parts[3] }, function() return control.m_object:GetState() == BSTATE_PRESSED end)
end

local function DressControl(control, kind)
    local name = control:GetName() or ""
    if kind == CT_BUTTON then
        local width, height = control:GetWidth(), control:GetHeight()
        if width >= 90 and height >= 26 and height <= 40 and control:GetNumChildren() == 0 then -- the game's button with a text
            if not Written(control) then return false end -- maybe it gets one later
            control:SetNormalTexture(MEDIA .. "st_none.dds")
            control:SetPressedTexture(MEDIA .. "st_none.dds")
            control:SetMouseOverTexture(MEDIA .. "st_none.dds")
            control:SetDisabledTexture(MEDIA .. "st_none.dds")
            Under(control, floor, "st_button", 35 / 193, 38, { 1, 1, 1, 1 }, 3)
            local label = control:GetLabelControl()
            if label then Lift(label, CT_LABEL) end
        elseif width >= 36 and width <= 68 and zo_abs(width - height) < 1 and control:GetNamedChild("Icon") then -- the place of an item
            local ring = Piece(control, NewName(), "bar_ring", { layer = DL_CONTROLS, level = 5 }, 0, LIT)
            local number = control:GetNamedChild("StackCount") -- stands on the ring
            if number then
                number:SetDrawLayer(DL_TEXT)
                number:SetDrawLevel(5)
            end
            ring:SetDimensions(width * 1.12, height * 1.12)
            ring:SetAnchor(CENTER, control, CENTER, 0, 0)
        end
    elseif kind == CT_BACKDROP then
        local first = control:GetChild(1)
        local parent = control:GetParent()
        if parent and parent.m_comboBox or first and first:GetType() == CT_EDITBOX then EmptyBox(control) end
    elseif kind == CT_SLIDER then
        local thumb = control.GetThumbTextureControl and control:GetThumbTextureControl()
        local tone = HUD.sv.tone or 1
        if thumb then thumb:SetColor(0.7 * tone, 0.5 * tone, 0.27 * tone, 1) end
    elseif kind == CT_LABEL then
        local r, g, b = control:GetColor()
        if control:GetFontHeight() >= 21 and r > 0.7 and g > 0.7 and b > 0.6 and (control:GetText() or ""):find("[%a\128-\255]") then Heading(control) end
    elseif control.m_object and control.m_object.GetState and control.m_object.m_menuBar then
        Tab(control)
    elseif name:find("IconHeader%d*$") or name:find("IconChildlessHeader%d*$") or control.iconHighlight and control.text and control.icon then
        local wide, list = ScrollWidth(control)
        if wide and wide > 120 then
            if list and not lists[list] then
                lists[list] = true
                lists[#lists + 1] = list
            end
            local text, icon = control.text, control.icon -- certainly above the plate
            if type(text) == "userdata" and text.SetModifyTextType then
                text:SetModifyTextType(MODIFY_TEXT_TYPE_NONE)
                text:SetDrawLayer(DL_TEXT)
            end
            if type(icon) == "userdata" then icon:SetDrawLayer(DL_CONTROLS) end
            local plates = {}
            for n, file in ipairs({ "st_plate", "st_plate_on" }) do
                plates[n] = Under(control, { tier = floor.tier, layer = floor.layer, level = floor.level + n }, file, 20 / 212, 26, LIT, 0, wide - 8)
                for i, part in ipairs(plates[n]) do -- as high as a plate, whatever is open below it
                    if i ~= 2 then
                        part:ClearAnchors()
                        part:SetDimensions(26, 42)
                        part:SetAnchor(TOPLEFT, control, TOPLEFT, i == 1 and 0 or wide - 34, 3)
                    end
                end
            end
            Watch(control, plates[2], function() return control.text and control.text.selected end)
        end
        return "plate"
    end
end

-- A line in the list of categories: bronze light on the chosen one.
local function Entry(label)
    label:SetDrawLayer(DL_TEXT)
    local light = Piece(label, NewName(), "st_row", floor, 1, { 1.2, 0.7, 0.26, 1 })
    light:SetExcludeFromResizeToFitExtents(true)
    light:SetAnchor(TOPLEFT, label, TOPLEFT, -14, -1)
    light:SetAnchor(BOTTOMLEFT, label, BOTTOMLEFT, -14, 1)
    light:SetWidth(zo_max((ScrollWidth(label) or 200) - 80, 120))
    Watch(label, { light }, function() return label.selected end)
end

-- Goes through the open windows; it stops after a while and goes on from there the next time.
local PORTION = 350
local function Walk(control, depth, inRow)
    for i = 1, control:GetNumChildren() do
        local child = control:GetChild(i)
        if child then
            Look.left = Look.left - 1
            if Look.left <= 0 then
                coroutine.yield()
                Look.left = PORTION
            end
            local name = child:GetName() or ""
            if not name:find("^BlackmoonHerald") then
                local kind = child:GetType()
                Lift(child, kind)
                if kind == CT_TEXTURE then
                    Swap(child)
                elseif not dressed[child] and not child:IsHidden() then
                    -- the names in rows and in the list of categories keep the colours that mean something
                    if kind == CT_LABEL and (inRow or child.selected ~= nil) then
                        if child.selected ~= nil and not (child:GetParent() or {}).iconHighlight then
                            dressed[child] = true
                            Entry(child)
                        end
                    else 
                        local done = DressControl(child, kind)
                        if done ~= false then dressed[child] = done or true end
                    end
                end
                if depth < 12 and not child:IsControlHidden() and child:GetNumChildren() > 0 then
                    Walk(child, depth + 1, inRow or dressed[child] == "plate" or name:find("Contents$") ~= nil or name:find("Slot") ~= nil)
                end
            end
        end
    end
end

-- The title bar of a window: carved stone with the name in the middle and a plaque of knots with a rune on both
-- sides. Where the game writes a title of its own above a line, the bar takes that place; else it is set on top.
local TITLES = { "ZO_SharedTitleLabel", "ZO_SharedRightPanelTitleLabel", "ZO_CharacterHeaderSectionTitle", "ZO_UpcomingLevelUpRewards_KeyboardTitle", "ZO_CompanionCharacterWindow_Keyboard_TopLevelHeaderSectionTitle" }
local BAR, KNOT = 84, 257
local function NewHead(frame)
    local name, at, head = frame:GetName(), frame.at, {}
    head.stone = Piece(frame, name .. "Head", "st_head", at, 1, { 0.8, 0.8, 0.8, 1 })
    head.stone:SetAnchor(TOPLEFT, frame, TOPLEFT, 13, 14)
    head.stone:SetAnchor(TOPRIGHT, frame, TOPRIGHT, -13, 14)
    head.ledge = Piece(frame, name .. "Ledge", "st_ledge", at, 3)
    head.ledge:SetAnchor(TOPLEFT, head.stone, BOTTOMLEFT, 4, -5)
    head.ledge:SetAnchor(BOTTOMRIGHT, head.stone, BOTTOMRIGHT, -4, 6)
    head.knots, head.fins = {}, {}
    for i, side in ipairs({ { LEFT, 1, 0, 1 }, { RIGHT, -1, 1, 0 } }) do
        local fin = Piece(frame, name .. "Fin" .. i, "st_ledge_end", at, 4, METAL, { side[3], side[4], 0, 1 })
        fin:SetDimensions(29, 23)
        fin:SetAnchor(i == 1 and BOTTOMLEFT or BOTTOMRIGHT, head.stone, i == 1 and BOTTOMLEFT or BOTTOMRIGHT, 3 * side[2], 12)
        head.fins[i] = fin
        local rune = Piece(frame, name .. "Knot" .. i, "st_knot", at, 3)
        local rest = Piece(frame, name .. "KnotEnd" .. i, "st_knot", at, 3)
        rune:SetAnchor(side[1], head.stone, side[1], 12 * side[2], 1)
        rest:SetAnchor(side[1], rune, i == 1 and RIGHT or LEFT, 0, 0)
        head.knots[i] = { rune, rest }
    end
    head.title = WM:CreateControl(name .. "Title", frame, CT_LABEL)
    head.title:SetFont(STORY:format(30))
    head.title:SetColor(CREAM[1], CREAM[2], CREAM[3], 1)
    head.title:SetAnchor(CENTER, head.stone, CENTER, 0, 2)
    head.title:SetDrawLayer(DL_TEXT)
    -- the post between the categories and the page
    head.post = Piece(frame, name .. "Post", "st_post", at, 2)
    head.post:SetWidth(12)
    head.tips = {}
    for i, c in ipairs({ { TOP, 0, 1 }, { BOTTOM, 1, 0 } }) do
        head.tips[i] = Piece(frame, name .. "Tip" .. i, "st_post_end", at, 4, METAL, { 0, 1, c[2], c[3] })
        head.tips[i]:SetDimensions(38, 29)
        head.tips[i]:SetAnchor(c[1], head.post, c[1], 0, 0)
    end
    head.post:SetHidden(true)
    Show(head.tips, false)
    frame.bar = head
    return head
end

local function ShowHead(head, on)
    for _, part in ipairs({ head.stone, head.ledge, head.title }) do part:SetHidden(not on) end
    Show(head.fins, on)
    for _, knot in ipairs(head.knots) do Show(knot, on) end
end

-- As much of the plaques as there is room for: the rune's end stays, the plain knots become shorter.
local function FitKnots(frame, head, tall)
    local size = zo_min(1, (tall - 14) / 66)
    local room = (frame:GetWidth() - head.title:GetTextWidth()) / 2 - 52
    local wide = zo_min(KNOT, room / size)
    for i, knot in ipairs(head.knots) do
        Show(knot, wide > 105)
        if wide > 105 then
            local cap = 14 / KNOT
            local part = wide / KNOT - cap
            knot[1]:SetDimensions(part * KNOT * size, 52 * size)
            knot[2]:SetDimensions(cap * KNOT * size, 52 * size)
            if i == 1 then
                knot[1]:SetTextureCoords(0, part, 0, 1)
                knot[2]:SetTextureCoords(1 - cap, 1, 0, 1)
            else
                knot[1]:SetTextureCoords(part, 0, 0, 1)
                knot[2]:SetTextureCoords(1, 1 - cap, 0, 1)
            end
        end
    end
end

-- Moves the upper edge of a frame up by this much.
local function Raise(frame, by)
    if (frame.raised or 0) == by then return end
    local _, p, to, q, x, y = frame:GetAnchor(0)
    local _, p2, to2, q2, x2, y2 = frame:GetAnchor(1)
    y = y + (frame.raised or 0)
    frame.raised = by
    frame:ClearAnchors()
    frame:SetAnchor(p, to, q, x, y - by)
    frame:SetAnchor(p2, to2, q2, x2, y2)
end

local function Inside(control, frame, deep)
    local x, y = control:GetCenter()
    return x > frame:GetLeft() and x < frame:GetRight() and y > frame:GetTop() and y < (deep and frame:GetBottom() or frame:GetTop() + 150)
end

-- The name for a window without a title: the page of the game's main menu, or who you talk to.
local function PageName()
    local menu = MAIN_MENU_KEYBOARD
    if menu and menu:IsShowing() then
        local info = ZO_CATEGORY_LAYOUT_INFO and ZO_CATEGORY_LAYOUT_INFO[menu.lastCategory]
        if info and info.categoryName then return GetString(info.categoryName) end
    end
    if GetInteractionType() ~= INTERACTION_NONE then return zo_strformat("<<C:1>>", GetUnitName("interact")) end
    return ""
end

local function Head(frame)
    local head = frame.bar or NewHead(frame)
    local text, own = nil, false
    for _, name in ipairs(TITLES) do
        local label = _G[name]
        if label and not label:IsHidden() and Inside(label, frame) then
            text, own = label:GetText(), label
            break
        end
    end
    local tall
    if own then
        Raise(frame, 0)
        local top, left, right = frame:GetTop(), frame:GetLeft(), frame:GetRight()
        for _, line in ipairs(lines) do
            if not line.over:IsHidden() then
                local _, y = line.over:GetCenter()
                local shared = zo_min(right, line.over:GetRight()) - zo_max(left, line.over:GetLeft())
                if y - top > 40 and y - top < 150 and shared > (right - left) * 0.35 and (not tall or y - top < tall) then
                    tall = y - top
                    head.line = line
                end
            end
        end
        if head.line then Show(head.line, not tall) end -- the ledge of the bar lies there
        tall = tall or zo_clamp(own:GetBottom() - top + 8, 64, 110)
        own:SetAlpha(0)
    elseif frame.page and (frame:GetLeft() + frame:GetRight()) / 2 > GuiRoot:GetWidth() / 2 then
        text = PageName()
        if text ~= "" then
            if frame.fresh then Raise(frame, zo_clamp(frame:GetTop() + (frame.raised or 0) - 57 - 28, 30, BAR - 34)) end -- room for the crest and the grip
            tall = (frame.raised or 0) + 34 -- the first 34 units of these windows are empty
        end
    end
    if not tall or not text or text == "" then
        Raise(frame, 0)
        ShowHead(head, false)
        tall = nil
    else
        if head.text ~= text then
            head.text = text
            head.title:SetText(text)
        end
        ShowHead(head, true)
        head.stone:SetHeight(tall - 14)
        FitKnots(frame, head, tall)
    end
    local post
    for _, area in ipairs(areas) do if not area:IsHidden() and Inside(area, frame, true) then post = area:GetRight() - 34 - frame:GetLeft() end end
    for _, list in ipairs(lists) do -- right beside the list of categories, whose width differs from window to window
        if not list:IsHidden() and Inside(list, frame, true) and list:GetLeft() - frame:GetLeft() < 120 and list:GetWidth() < frame:GetWidth() / 2 then post = list:GetRight() + 10 - frame:GetLeft() end
    end
    head.post:SetHidden(not post)
    Show(head.tips, post)
    if post then
        head.post:ClearAnchors()
        head.post:SetAnchor(TOPLEFT, frame, TOPLEFT, post, (tall or 14) - 1)
        head.post:SetAnchor(BOTTOMLEFT, frame, BOTTOMLEFT, post, -16)
    end
    if frame.emblem and (frame.emblemAt ~= (post or 0) or frame.emblemTop ~= (tall or 0)) then
        frame.emblemAt, frame.emblemTop = post or 0, tall or 0
        frame.emblem:ClearAnchors()
        frame.emblem:SetAnchor(CENTER, frame, CENTER, (post or 0) / 2, (tall or 48) / 2)
    end
    frame.fresh = false
end

function Look.Heads(frames)
    for _, frame in pairs(frames) do
        if not frame.pad and frame.at and frame.page then
            if frame:IsHidden() then frame.fresh = true else Head(frame) end
        end
    end
end

-- The keys at the bottom of the screen that belong to an open window stand on stone as well.
local function DressKeys(holder)
    for i = 1, holder and holder:GetNumChildren() or 0 do
        local key = holder:GetChild(i)
        if key and not dressed[key] and not key:IsHidden() then
            if key:GetNamedChild("NameLabel") then
                dressed[key] = true
                local before = floor -- the walk through the windows goes on with its own
                floor = { layer = DL_BACKGROUND, level = 2 }
                LiftAll(key, 1)
                floor = before
                local parts = Under(key, { layer = DL_BACKGROUND, level = 2 }, "st_button", 35 / 193, 38, METAL, -7)
                Watch(key, parts, function() return not HUD.IsPad() end)
            elseif (key:GetName() or ""):find("CenterParent$") then
                DressKeys(key)
            end
        end
    end
end

-- windows: gives the windows of the game that are open. frames: our borders around them.
local walking
function Look.Inside(windows, frames)
    if not walking then
        walking = coroutine.create(function()
            while true do
                for _, window in ipairs(windows()) do
                    local at = window[2].at
                    floor = { tier = at.tier, layer = at.layer, level = at.level + ABOVE_FRAME }
                    if window[3] then LiftAll(window[1], 1) else Walk(window[1], 1, false) end
                end
                Look.left = 0
                coroutine.yield()
                Look.left = PORTION
            end
        end)
    end
    if Look.left == nil then Look.left = 3000 end
    local ok, message = coroutine.resume(walking)
    if not ok then
        walking = nil
        error(message)
    end
    if not HUD.IsPad() and SCENE_MANAGER:IsInUIMode() then DressKeys(ZO_KeybindStripControl) end
    for _, item in ipairs(watched) do
        if not item.control:IsHidden() then
            local on = item.chosen() and true or false
            if on ~= item.on then
                item.on = on
                Show(item.parts, on)
            end
        end
    end
    Look.Heads(frames)
end

-- The game's gamepad screens. They are built from a few templates: a heading above a line, or a row of tabs, and
-- lists whose entries grow when they are chosen. Our stone hangs on the entries themselves, so it moves, grows, fades
-- and is cut off with them; the title bar hangs on the panel's frame, because the game cuts the headings off at their
-- edge. Only what is drawn changes. Icons lie in a higher tier there, texts are raised above the stone (Lift).
local pads, padAt = { lists = {}, tables = {}, heads = {}, bars = {}, rows = setmetatable({}, { __mode = "k" }), fonts = {}, on = setmetatable({}, { __mode = "k" }) }, nil
local PAD_LINES = { gp_nav1_hordivider = true }
local PAD_ROW = { least = 26, most = 150 } -- heights of what is an entry and not a field of its own
local MENU = { "^ZO_GamepadMenuEntry", "^ZO_GamepadNewMenuEntry", "^ZO_GamepadItemEntry", "^ZO_GamepadSkillLineEntry", "MainMenu" }

local function PadPiece(over, file, level, tone, left, right)
    local part = Piece(over, NewName(), file, padAt, level, tone)
    part:SetExcludeFromResizeToFitExtents(true)
    part:SetAnchor(TOPLEFT, over, TOPLEFT, left, 1)
    part:SetAnchor(BOTTOMRIGHT, over, BOTTOMRIGHT, right, -1)
    return part
end

local function PadPlate(row, file, level, tone)
    local parts = {}
    local cap = 20 / 212
    for i, c in ipairs({ { 0, cap }, { cap, 1 - cap }, { 1 - cap, 1 } }) do
        parts[i] = Piece(row, NewName(), file, padAt, level, tone, { c[1], c[2], 0, 1 })
        parts[i]:SetExcludeFromResizeToFitExtents(true)
    end
    parts[1]:SetAnchor(TOPLEFT, row, TOPLEFT, 0, 0)
    parts[1]:SetAnchor(BOTTOMRIGHT, row, BOTTOMLEFT, 24, 0)
    parts[2]:SetAnchor(TOPLEFT, row, TOPLEFT, 24, 0)
    parts[2]:SetAnchor(BOTTOMRIGHT, row, BOTTOMRIGHT, -24, 0)
    parts[3]:SetAnchor(TOPLEFT, row, TOPRIGHT, -24, 0)
    parts[3]:SetAnchor(BOTTOMRIGHT, row, BOTTOMRIGHT, 0, 0)
    return parts
end

-- The storybook letters are wider than the game's narrow ones, so they are a little smaller.
local PAD_SHARE = 0.84
local function PadFont(font)
    if pads.fonts[font] == nil then
        local object, size = _G[font], nil
        if object and object.GetFontInfo then
            local _, own = object:GetFontInfo()
            size = tonumber(own)
        end
        size = size or tonumber(tostring(font):match("(%d+)"))
        pads.fonts[font] = size and STORY:format(zo_round(size * PAD_SHARE)) or false
    end
    return pads.fonts[font]
end

local function PadTitle(label)
    if dressed[label] then return end
    dressed[label] = true
    if type(label.fonts) == "table" and label.MarkDirty and not label.fontsFunction then -- the game picks the largest font that fits
        local fonts = {}
        for i, entry in ipairs(label.fonts) do
            fonts[i] = ZO_ShallowTableCopy(entry)
            fonts[i].font = PadFont(entry.font) or entry.font
        end
        label.fonts = fonts
        label:MarkDirty()
    else
        label:SetFont(STORY:format(zo_round(label:GetFontHeight() * 0.76)))
    end
    if label.SetModifyTextType then label:SetModifyTextType(MODIFY_TEXT_TYPE_NONE) end
    label:SetColor(CREAM[1], CREAM[2], CREAM[3], 1)
end

local function PadHeading(label)
    if dressed[label] or label:GetType() ~= CT_LABEL or label.fonts then return end
    dressed[label] = true
    label:SetFont(STORY:format(zo_round(label:GetFontHeight() * PAD_SHARE)))
    if label.SetModifyTextType then label:SetModifyTextType(MODIFY_TEXT_TYPE_NONE) end
end

-- An entry of a list. False while it has no size yet.
local function PadRow(row, plate)
    local tall = row:GetHeight()
    if tall < 4 then return false end
    LiftAll(row, 1)
    if tall < PAD_ROW.least or tall > PAD_ROW.most or row:GetWidth() < 240 then return {} end
    local item = {}
    if plate then
        PadPlate(row, "st_plate", 1, { 0.9, 0.9, 0.9, 1 })
        item.parts = PadPlate(row, "st_plate_on", 2, LIT)
    else
        PadPiece(row, "st_slab", 1, { 0.75, 0.75, 0.75, 0.6 }, 0, 0)
        item.parts = { PadPiece(row, "st_row", 2, { 1.3, 0.8, 0.3, 1 }, 0, 0) }
    end
    Show(item.parts, false)
    return item
end

local function Light(row, item, on)
    if item.parts and item.on ~= on then
        item.on = on
        Show(item.parts, on)
    end
end

local function PadLists()
    for _, list in ipairs(pads.lists) do
        local control = list.control
        if not control:IsHidden() then
            padAt = pads.on[control]
            floor = padAt
            local holder = list.scrollControl
            for i = 1, holder:GetNumChildren() do
                local row = holder:GetChild(i)
                if row and row.dataIndex and not row:IsControlHidden() then
                    local item = pads.rows[row]
                    if not item then
                        local plate, name = false, row.templateName or row:GetName() or ""
                        for _, pattern in ipairs(MENU) do plate = plate or name:find(pattern) ~= nil end
                        item = PadRow(row, plate)
                        if item then
                            pads.rows[row] = item
                            if row.headerControl then
                                Lift(row.headerControl, row.headerControl:GetType())
                                LiftAll(row.headerControl, 1)
                                PadHeading(row.headerControl)
                            end
                        end
                    end
                    if item then Light(row, item, list.selectedIndex == row.dataIndex) end
                end
            end
        end
    end
    for _, holder in ipairs(pads.tables) do -- the lists with columns: results at a trader, the guild, friends
        if not holder:IsHidden() then
            padAt = pads.on[holder]
            floor = padAt
            local chosen = holder:GetParent().selectedControl
            for i = 1, holder:GetNumChildren() do
                local row = holder:GetChild(i)
                if row and not row:IsControlHidden() then
                    local item = pads.rows[row]
                    if not item then
                        if row:GetType() == CT_LABEL then
                            Lift(row, CT_LABEL)
                            item = {}
                        else
                            item = PadRow(row, false)
                        end
                        local mark = item and row:GetNamedChild("Highlight")
                        if mark and mark:GetType() == CT_BACKDROP then
                            item.mark = mark
                            mark:SetEdgeColor(1, 0.68, 0.3, 1)
                        end
                        pads.rows[row] = item or nil
                    end
                    if item then Light(row, item, chosen == row or item.mark ~= nil and not item.mark:IsControlHidden()) end
                end
            end
        end
    end
end

local H = nil -- the game's numbers for the parts of a heading
local function PadHeads(control)
    H = H or ZO_GAMEPAD_HEADER_CONTROLS
    local parts = control.controls
    if not H or type(parts) ~= "table" or not parts[H.TITLE] or not parts[H.TITLE_BASELINE] then return end
    pads.heads[control] = true
    pads.heads[#pads.heads + 1] = control
end

local function PadWalk(control, depth)
    for i = 1, control:GetNumChildren() do
        local child = control:GetChild(i)
        if child and not child:IsControlHidden() then
            Look.left = Look.left - 1
            if Look.left <= 0 then
                coroutine.yield()
                Look.left = PORTION
            end
            local at = pads.at
            floor = at
            local name = child:GetName() or ""
            if not name:find("^BlackmoonHerald") then
                local kind = child:GetType()
                Lift(child, kind)
                if kind == CT_TEXTURE and not dressed[child] then
                    local file = child:GetTextureFileName()
                    file = file and file:lower():match("([%w_]+)%.dds$")
                    if file == "gp_nav1_hordividerflat" then
                        dressed[child] = true
                        HUD.Tone(child, "st_rail_h", { 0.85, 0.66, 0.42 })
                    elseif PAD_LINES[file or ""] and child:GetWidth() > 200 then
                        Line(child)
                    end
                end
                local list = child.scrollList
                if type(list) == "table" and list.scrollControl and list.control == child then
                    if not pads.on[child] and list.mode ~= PARAMETRIC_SCROLL_LIST_HORIZONTAL then
                        pads.on[child] = at
                        pads.lists[#pads.lists + 1] = list
                    end
                elseif name:find("Contents$") and kind == CT_SCROLL and (child:GetParent() or {}).dataTypes then
                    if not pads.on[child] then
                        pads.on[child] = at
                        pads.tables[#pads.tables + 1] = child
                    end
                elseif not pads.heads[child] and type(child.controls) == "table" then
                    PadHeads(child)
                end
                -- the entries of a list are dressed on their own, right when they come up
                if depth < 14 and child:GetNumChildren() > 0 and not pads.rows[child] then PadWalk(child, depth + 1) end
            end
        end
    end
end

-- The title bar of a panel, from the heading that stands in it now.
local function PadBar(frame)
    local head = NewHead(frame)
    head.stone:ClearAnchors()
    head.stone:SetAnchor(TOPLEFT, frame, TOPLEFT, 14, 60)
    head.stone:SetAnchor(TOPRIGHT, frame, TOPRIGHT, -14, 60)
    head.title:SetHidden(true) -- the game's own letters stay
    frame.crest:ClearAnchors()
    frame.crest:SetAnchor(BOTTOM, head.stone, TOP, 0, 9)
    frame.crest:SetDimensions(274, 64)
    frame.crest:SetDrawLevel(frame.at.level + 5)
    return head
end

local function TitleOf(control)
    local parts = control.controls
    local bar = control.tabBar
    if bar and bar.control and not bar.control:IsHidden() then
        local holder = bar.scrollControl
        for i = 1, holder:GetNumChildren() do
            local tab = holder:GetChild(i)
            local label = tab and (tab.text or tab.label or tab:GetNamedChild("Label"))
            if type(label) == "userdata" and label.GetText then
                PadTitle(label)
                if tab.dataIndex == bar.selectedIndex and not tab:IsControlHidden() and (label:GetText() or "") ~= "" then return label, true end
            end
        end
    end
    local title = parts[H.TITLE]
    if title:IsHidden() or (title:GetText() or "") == "" then return nil end
    PadTitle(title)
    return title, false
end

local function FitPadKnots(head, frame, label, tall)
    local size = zo_clamp((tall - 14) / 66, 0.5, 1)
    local width = zo_min(label:GetTextWidth(), label:GetWidth())
    local left, right = label:GetLeft(), label:GetRight()
    local way = label.GetHorizontalAlignment and label:GetHorizontalAlignment() or TEXT_ALIGN_CENTER
    if way == TEXT_ALIGN_LEFT then right = left + width
    elseif way == TEXT_ALIGN_RIGHT then left = right - width
    else
        local middle = (left + right) / 2
        left, right = middle - width / 2, middle + width / 2
    end
    local from, to = frame:GetLeft() + 26, frame:GetRight() - 26
    local rooms = { left - from - 14, to - right - 14 }
    if way ~= TEXT_ALIGN_LEFT and way ~= TEXT_ALIGN_RIGHT then rooms[1] = zo_min(rooms[1], rooms[2]) rooms[2] = rooms[1] end
    if head.full then rooms = { 0, 0 } end -- something of the game stands beside the title
    for i, knot in ipairs(head.knots) do
        local wide = zo_min(KNOT, rooms[i] / size)
        Show(knot, wide > 72)
        if wide > 72 then
            local cap = 14 / KNOT
            local part = wide / KNOT - cap
            knot[1]:SetDimensions(part * KNOT * size, 52 * size)
            knot[2]:SetDimensions(cap * KNOT * size, 52 * size)
            knot[1]:SetTextureCoords(i == 1 and 0 or part, i == 1 and part or 0, 0, 1)
            knot[2]:SetTextureCoords(i == 1 and 1 - cap or 1, i == 1 and 1 or 1 - cap, 0, 1)
        end
    end
end

local function HideBar(frame)
    local head = frame.bar
    if head and head.shown then
        head.shown = false
        ShowHead(head, false)
        frame.crest:SetHidden(true)
        if head.line then head.line:SetAlpha(1) end
        head.line = nil
    end
end

local function PadBars(frames)
    local now = GetFrameTimeMilliseconds()
    for _, frame in pairs(frames) do
        if frame.pad and frame.at and frame.crest and not frame:IsHidden() then
            local left, right, top = frame:GetLeft(), frame:GetRight(), frame:GetTop()
            local found, label, tabs
            for _, control in ipairs(pads.heads) do
                if not found and not control:IsHidden() then
                    local x = control:GetCenter()
                    local box = control.controls[H.TITLE_BASELINE]
                    if x and x > left and x < right and control:GetWidth() > (right - left) * 0.5 and box:GetTop() - top > -30 and box:GetTop() - top < 130 then
                        label, tabs = TitleOf(control)
                        if label then found = control end
                    end
                end
            end
            if found then
                local head = frame.bar or PadBar(frame)
                local parts = found.controls
                local box = parts[H.TITLE_BASELINE]
                local foot = box:GetBottom() + 6
                local plain = parts[H.DIVIDER_SIMPLE]
                local line = not tabs and plain and not plain:IsHidden() and plain:GetNamedChild("Divider") or nil
                if line then
                    local _, y = line:GetCenter()
                    foot = y
                end
                if head.line ~= line then
                    if head.line then head.line:SetAlpha(1) end
                    head.line = line
                    if line then line:SetAlpha(0) end -- the ledge of the bar lies there
                end
                head.full = found:GetNamedChild("DropdownFilter") ~= nil or found:GetNamedChild("SearchFilter") ~= nil
                local letters = zo_max(label:GetTextHeight(), 30)
                local upper = zo_max(zo_min(label:GetBottom() - letters - 12, foot - 58), top + 15)
                if head.upper ~= upper - top or head.tall ~= foot - upper then
                    head.upper, head.tall = upper - top, foot - upper
                    head.stone:ClearAnchors()
                    head.stone:SetAnchor(TOPLEFT, frame, TOPLEFT, 14, head.upper)
                    head.stone:SetAnchor(TOPRIGHT, frame, TOPRIGHT, -14, head.upper)
                    head.stone:SetHeight(head.tall)
                end
                ShowHead(head, true)
                head.title:SetHidden(true)
                FitPadKnots(head, frame, label, head.tall + 14)
                frame.crest:SetHidden(head.upper < 57 or right - left < 320)
                head.shown, head.seen = true, now
            elseif frame.bar and frame.bar.shown and now - (frame.bar.seen or 0) > 350 then -- not while one page slides out and the next one in
                HideBar(frame)
            end
        end
    end
end

-- windows: gives the open windows of the gamepad screens, each with the frame it stands on.
local padding
function Look.Pads(windows, frames)
    if not padding then
        padding = coroutine.create(function()
            while true do
                for _, window in ipairs(windows()) do
                    local at = window[2].at
                    pads.at = { tier = at.tier, layer = at.layer, level = at.level, pad = true }
                    PadWalk(window[1], 1)
                end
                Look.left = 0
                coroutine.yield()
                Look.left = PORTION
            end
        end)
    end
    if Look.left == nil then Look.left = 3000 end
    local ok, message = coroutine.resume(padding)
    if not ok then
        padding = nil
        error(message)
    end
    PadLists()
    PadBars(frames)
end

-- The way to close a window: an X that glows like the runes of the title bar. control: gets the picture, in the
-- middle, and tells what it does; its own text goes.
function Look.CloseSign(control, size)
    local name = control:GetName()
    if control.SetText then control:SetText("") end
    control.sign = Piece(control, name .. "Sign", "st_close", INSIDE, 7)
    control.shine = Piece(control, name .. "Shine", "st_close", INSIDE, 8, EMBER)
    control.shine:SetBlendMode(TEX_BLEND_MODE_ADD)
    control.shine:SetAlpha(0.6)
    control.shine:SetHidden(true)
    for _, part in ipairs({ control.sign, control.shine }) do
        part:SetDimensions(size, size)
        part:SetAnchor(CENTER, control, CENTER, 0, 0)
    end
    OnHover(control, function(on)
        control.shine:SetHidden(not on)
        if on then
            InitializeTooltip(InformationTooltip, control, BOTTOM, 0, -4, TOP)
            SetTooltipText(InformationTooltip, "Close")
        else
            ClearTooltip(InformationTooltip)
        end
    end)
end

-- The X of a window. The caller shows it. It begins in the inner corner.
function Look.Cross(name, parent, over, run)
    local cross = WM:CreateControl(name, parent, CT_CONTROL)
    cross:SetDimensions(44, 44)
    cross:SetMouseEnabled(true)
    cross.padSkip = true
    cross:SetAnchor(CENTER, over, TOPRIGHT, -36, 36)
    Look.CloseSign(cross, 40)
    cross:SetHandler("OnMouseUp", function(_, button, inside)
        if not inside or button ~= MOUSE_BUTTON_INDEX_LEFT then return end
        cross.shine:SetHidden(true)
        ClearTooltip(InformationTooltip)
        run()
    end)
    return cross
end

-- In a window with a title bar the X takes the place of the rune at the right, in its size: it covers it.
-- Else it stands in the inner corner, beside the frame, never on it. knot: the plaque with that rune.
local RUNE_X, RUNE_Y, RUNE = 29.6, 26.8, 44 -- in a plaque of 257 x 52: the rune's middle from the outer end and from the top, and its size
function Look.PlaceCross(cross, frame, knot)
    local bar = frame.bar
    knot = knot or bar and bar.knots[2][1]
    local over, x, y, size, point = frame, -48, 48, 40, TOPRIGHT
    if knot and not knot:IsHidden() then
        local share = knot:GetHeight() / 52
        over, x, y, size = knot, -RUNE_X * share, RUNE_Y * share, RUNE * share
    elseif bar and not bar.stone:IsHidden() then -- too narrow for the plaques
        over, point = bar.stone, RIGHT
        size = zo_min(40, bar.stone:GetHeight() - 14)
        x, y = -12 - size / 2, 1
    end
    if cross.over == over and cross.size == size then return end
    cross.over, cross.size = over, size
    cross:ClearAnchors()
    cross:SetAnchor(CENTER, over, point, x, y)
    cross.sign:SetDimensions(size, size)
    cross.shine:SetDimensions(size, size)
end
