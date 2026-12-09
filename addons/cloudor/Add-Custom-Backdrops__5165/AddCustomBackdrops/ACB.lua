local NAME = "AddCustomBackdrops"
local GLOBAL = "ACB" -- the addon's global handle (language packs and other addons use it)
local VERSION = "1.0.2"
local AUTHOR = "Cloudor"
local SV_NAME = "AddCustomBackdrops_SV" -- esoui review: the FULL addon name + _SV (was ACBSV, migrated below)
local SV_NAME_LEGACY = "ACBSV"
local SV_VERSION = 1

-- One-file addon. Sections below are in load order; the manifest loads the language packs
-- (i18n/en.lua, then i18n/$(language).lua) AFTER this file, so putText must exist when they run.
--   1. addon frame + i18n
--   2. saved variables (account-wide)
--   3. block model: new / serialize / apply anchors
--   4. container + layering (GuiRoot's first child, lowest draw triple)
--   5. scene gating (normal gameplay scene only)
--   6. hover panel: drag, window-style edge/corner resize, tool buttons
--   7. editors: colour picker + alpha slider (WYSIWYG)
--   8. settings panel + slash commands
--   9. bootstrap
-- Design contract and phased plan: docs/design.md.

local m = { NAME = NAME, VERSION = VERSION }
_G[GLOBAL] = m -- the only intended global
local l = {}

--========================================
--        1. i18n
--========================================
---@type table<string, string>
local dict = {}

---Register a translation. Key = the English text (also the fallback).
---@type fun(key: string, value: string)
m.putText = function(key, value)
  dict[key] = value
end

---Translate: returns dict[key] or key; extra arguments go through string.format.
---@type fun(key: string, ...): string
m.text = function(key, ...)
  local s = dict[key] or key
  if select("#", ...) == 0 then
    return s
  end
  return string.format(s, ...)
end

---@type fun(key: string, ...): string
local function t(key, ...)
  return m.text(key, ...)
end

--========================================
--        2. saved variables
--================================--------
---@class acb.block
---@field id number stable id, used by commands and the settings list
---@field w number width in UI pixels
---@field h number height in UI pixels
---@field hRef integer anchor point for the horizontal axis: LEFT, RIGHT or CENTER (nearest to the block)
---@field vRef integer anchor point for the vertical axis: TOP, BOTTOM or CENTER
---@field hOff number horizontal offset from hRef (UI pixels)
---@field vOff number vertical offset from vRef (UI pixels)
---@field r number 0..1
---@field g number 0..1
---@field b number 0..1
---@field a number 0..1

---@class acb.sv
---@field blocks acb.block[]

---@type acb.sv
local defaults = {
  blocks = {},
}

l.sv = nil

---@type fun(): acb.sv
l.getSV = function()
  return l.sv
end
m.getSavedVars = l.getSV

---@type fun(): acb.block[]
l.blocks = function()
  return l.sv.blocks
end

--========================================
--        3. block model
--========================================
-- Geometry is stored as (w, h) plus one reference point per axis and its offset in UI pixels:
--   hRef LEFT   -> hOff = distance from the screen's left edge to the block's left edge
--   hRef RIGHT  -> hOff = distance from the screen's right edge to the block's right edge (<= 0)
--   hRef CENTER -> hOff = distance from the screen's centre to the block's centre
--   vRef TOP / BOTTOM / CENTER likewise. Offsets are stored verbatim, so a resolution change moves
--   the block with its reference edge exactly like a native window (design 4).

---@type fun(): acb.block
l.newBlock = function()
  local n = 0
  for _, b in ipairs(l.blocks()) do
    if b.id > n then n = b.id end
  end
  -- default block: screen centre, 300x200, dark grey, 80% alpha (design 6)
  return { id = n + 1, w = 300, h = 200, hRef = CENTER, vRef = CENTER, hOff = 0, vOff = 0, r = 0.12, g = 0.12, b = 0.12, a = 0.8 }
end

---Is this one of OUR blocks? Every field of acb.block, right type, in range: the fingerprint used
---before importing a legacy table (owner: import only what is really ours) - a foreign addon's
---global of the same name, or a hand-edited file, fails here instead of erroring in applyBlock.
---@type fun(b: any): boolean
l.validBlock = function(b)
  if type(b) ~= "table" then return false end
  local function num(v, lo, hi) return type(v) == "number" and v == v and v >= lo and v <= hi end
  if not (num(b.id, 1, 1e9) and math.floor(b.id) == b.id) then return false end
  if not (num(b.w, 1, 100000) and num(b.h, 1, 100000) and num(b.hOff, -100000, 100000) and num(b.vOff, -100000, 100000)) then return false end
  if not (b.hRef == LEFT or b.hRef == RIGHT or b.hRef == CENTER) then return false end
  if not (b.vRef == TOP or b.vRef == BOTTOM or b.vRef == CENTER) then return false end
  return num(b.r, 0, 1) and num(b.g, 0, 1) and num(b.b, 0, 1) and num(b.a, 0, 1)
end

---@type fun(id: number): acb.block?, number?
l.findBlock = function(id)
  for i, b in ipairs(l.blocks()) do
    if b.id == id then return b, i end
  end
  return nil, nil
end

---@type fun(id: number): boolean
l.deleteBlock = function(id)
  local _, i = l.findBlock(id)
  if not i then return false end
  table.remove(l.blocks(), i)
  return true
end

---Screen rectangle of a block for a root size, in UI pixels (scale 1).
---@type fun(b: acb.block, rootW: number, rootH: number): number, number, number, number
l.rectOf = function(b, rootW, rootH)
  local lt, tp
  if b.hRef == LEFT then
    lt = b.hOff
  elseif b.hRef == RIGHT then
    lt = rootW + b.hOff - b.w
  else
    lt = rootW / 2 + b.hOff - b.w / 2
  end
  if b.vRef == TOP then
    tp = b.vOff
  elseif b.vRef == BOTTOM then
    tp = rootH + b.vOff - b.h
  else
    tp = rootH / 2 + b.vOff - b.h / 2
  end
  return lt, tp, lt + b.w, tp + b.h
end

---Per axis: the reference whose offset has the smallest absolute value (ties favour the edge
---listed first: LEFT/RIGHT before CENTER).
local function chooseRef(cands)
  local best, bestOff
  for _, c in ipairs(cands) do
    if bestOff == nil or math.abs(c[2]) < math.abs(bestOff) then best, bestOff = c[1], c[2] end
  end
  return best, bestOff
end

---Store a screen rectangle (UI pixels) into a block: size + nearest reference per axis.
---@type fun(b: acb.block, lt: number, tp: number, rg: number, bt: number, rootW: number, rootH: number)
l.setRect = function(b, lt, tp, rg, bt, rootW, rootH)
  b.w, b.h = rg - lt, bt - tp
  b.hRef, b.hOff = chooseRef({ { LEFT, lt }, { RIGHT, rg - rootW }, { CENTER, (lt + rg) / 2 - rootW / 2 } })
  b.vRef, b.vOff = chooseRef({ { TOP, tp }, { BOTTOM, bt - rootH }, { CENTER, (tp + bt) / 2 - rootH / 2 } })
end

-- pure layout helpers, exposed for the hover panel (phase 3), the settings panel (phase 4) and scenarios
m.layout = { rectOf = l.rectOf, setRect = l.setRect, findBlock = l.findBlock }

--========================================
--        4. container + layering
--========================================
-- MEASURED (S1, 2026-12-06): a top-level window that is GuiRoot's FIRST child with the draw triple
-- (DL_BACKGROUND, DT_LOW, 0) renders under the native HUD; its children inherit that slot. Inserted
-- once at load - never re-asserted per frame (a state that needs re-assertion is a design smell).
local CONTAINER = "ACBContainer"
l.SCENES = { hud = true, hudui = true } -- MEASURED (S2): typing in chat switches hud -> hudui; show in both only

l.container = nil
l.views = {} -- block id -> control
l.viewPool = {} -- hidden controls waiting for reuse (ESO cannot destroy controls)
l.viewSeq = 0

---@type fun(): number, number  -- root size in UI pixels (GetDimensions are scale-included: normalise)
local function rootSize()
  local w, h = GuiRoot:GetDimensions()
  local s = GuiRoot:GetScale()
  return w / s, h / s
end
m.layout.rootSize = rootSize

---Pin a control to the lowest draw triple. MEASURED 2026-12-06 (/acb debug): a never-set CT_CONTROL
---reads 1/0/0 (layer DL_CONTROLS) and our colour surface, reading 0/0/0, still drew ABOVE LUI's
---0/0/0 frames and BELOW the 1/1/30 chat window - an unset control renders at its parent's effective
---triple, GetDraw* just reports 0 for "unset". Every control we create goes through here (ADR:
---"unset and hope is not a placement strategy").
---@type fun(c: any): any
local function lowest(c)
  c:SetDrawLayer(DL_BACKGROUND)
  c:SetDrawTier(DT_LOW)
  c:SetDrawLevel(0)
  return c
end

---@type fun(): any
local function acquireView()
  local c = table.remove(l.viewPool)
  if not c then
    l.viewSeq = l.viewSeq + 1
    c = lowest(l.container:CreateControl("$(parent)Block" .. l.viewSeq, CT_CONTROL))
    c:SetMouseEnabled(false) -- blocks never intercept clicks (design 1)
    -- the colour surface is CENTRED on its wrapper, so a scale animation (the identification pulse)
    -- grows from the centre: a scaled control keeps its anchored point fixed (ADR scale lesson)
    local bd = lowest(c:CreateControl("$(parent)Backdrop", CT_BACKDROP))
    bd:SetMouseEnabled(false)
    bd:SetAnchor(CENTER, c, CENTER, 0, 0)
    c.backdrop = bd
    -- the hover handle: drawn above the colour surface (later sibling); visual only (mouse off), its
    -- edge texture IS the resize band (CFG.edge px, bright); the nine zone children take the mouse.
    local h = lowest(c:CreateControl("$(parent)Handle", CT_BACKDROP))
    h:SetMouseEnabled(false)
    h:SetAlpha(0)
    h:SetCenterColor(0, 0, 0, 0) -- a transparent container: the band/ring pieces draw, the zones take the mouse
    h:SetEdgeColor(0, 0, 0, 0)
    local mg = l.CFG.margin
    h:SetAnchor(TOPLEFT, c, TOPLEFT, -mg, -mg)
    h:SetAnchor(BOTTOMRIGHT, c, BOTTOMRIGHT, mg, mg)
    c.handle = h
    l.createZones(h)
  end
  c:SetHidden(false)
  return c
end

---Create or update the control of a block from its saved geometry and colour.
---@type fun(b: acb.block)
l.applyBlock = function(b)
  local c = l.views[b.id]
  if not c then
    c = acquireView()
    l.views[b.id] = c
  end
  c:SetDimensions(b.w, b.h)
  c:ClearAnchors()
  -- ONE combined-point anchor per block. MEASURED 2026-12-06: every ESO anchor constrains BOTH axes -
  -- explicitly on the axes its point names, implicitly CENTRED on the others (ZOS relies on it:
  -- thumb:SetAnchor(LEFT, color, LEFT, 4, 0) is vertically centred). Two single-axis anchors on one
  -- control fight: the later one's implicit centring overrides the earlier one's edge (a LEFT -200 +
  -- TOP 600 probe landed at x = centre). The combined point names both axes, so hOff/vOff apply
  -- verbatim: edge offsets are to that edge, a CENTRE reference is the control's centre to the root's.
  local point = (b.hRef == LEFT and LEFT or b.hRef == RIGHT and RIGHT or 0)
    + (b.vRef == TOP and TOP or b.vRef == BOTTOM and BOTTOM or 0)
  if point == 0 then point = CENTER end
  c:SetAnchor(point, l.container, point, b.hOff, b.vOff)
  local bd = c.backdrop
  bd:SetDimensions(b.w, b.h)
  bd:SetCenterColor(b.r, b.g, b.b, b.a)
  bd:SetEdgeColor(b.r, b.g, b.b, b.a)
  bd:SetAlpha(1) -- opacity lives in the colour; the control alpha is only the pulse's lever
  c.blockId = b.id
end

---Identification pulse for the /acb list links: one heartbeat beat of the colour surface - it grows
---and becomes fully opaque, then shrinks back to the saved opacity (owner). Scale is about the
---centre (the surface is centred on its wrapper); opacity is driven through the CONTROL alpha while
---the colour's own alpha is parked at 1, so the control alpha can represent the real opacity.
local PULSE_SCALE, PULSE_BEAT_MS = 1.12, 420
l.pulses = {} -- block id -> timeline

---@type fun(b: acb.block)
l.pulse = function(b)
  local view = l.views[b.id]
  if not view then return end
  local tl = l.pulses[b.id]
  if tl and tl:IsPlaying() then tl:Stop() end
  tl = ANIMATION_MANAGER:CreateTimeline()
  local bd = view.backdrop
  bd:SetCenterColor(b.r, b.g, b.b, 1)
  bd:SetEdgeColor(b.r, b.g, b.b, 1)
  bd:SetAlpha(b.a)
  local upMs = math.floor(PULSE_BEAT_MS * 0.3)
  local function beat(kind, t0, dur, from, to, easing)
    local a = tl:InsertAnimation(kind, bd, t0)
    a:SetDuration(dur)
    if kind == ANIMATION_SCALE then a:SetScaleValues(from, to) else a:SetAlphaValues(from, to) end
    a:SetEasingFunction(easing)
  end
  beat(ANIMATION_SCALE, 0, upMs, 1, PULSE_SCALE, ZO_EaseOutQuadratic)
  beat(ANIMATION_ALPHA, 0, upMs, b.a, 1, ZO_EaseOutQuadratic)
  beat(ANIMATION_SCALE, upMs, PULSE_BEAT_MS - upMs, PULSE_SCALE, 1, ZO_EaseInQuadratic)
  beat(ANIMATION_ALPHA, upMs, PULSE_BEAT_MS - upMs, 1, b.a, ZO_EaseInQuadratic)
  tl:SetPlaybackType(ANIMATION_PLAYBACK_ONE_SHOT)
  tl:SetHandler("OnStop", function()
    l.applyBlock(b) -- colour alpha back from the SV, control alpha 1
    l.hideHandleIfLeft(view.handle) -- the ring went up with the beat (owner: it is conspicuous); down unless the mouse is on it
  end)
  l.pulses[b.id] = tl
  l.showHandle(view.handle, true)
  tl:PlayFromStart()
end

---@type fun(id: number)
l.removeView = function(id)
  local c = l.views[id]
  if not c then return end
  if l.drag and l.drag.view == c then l.cancelDrag() end
  if l.shownHandle == c.handle then l.shownHandle = nil end
  l.views[id] = nil
  c:SetHidden(true)
  c.handle:SetAlpha(0)
  l.viewPool[#l.viewPool + 1] = c
end

---Bring controls in line with the saved blocks (after load, add, delete).
---@type fun()
l.rebuild = function()
  for id in pairs(l.views) do
    if not l.findBlock(id) then l.removeView(id) end
  end
  for _, b in ipairs(l.blocks()) do l.applyBlock(b) end
end
m.applyBlock = l.applyBlock -- re-apply a block after its saved geometry/colour changed (settings panel, scenarios)

---@type fun()
local function createContainer()
  local c = lowest(WINDOW_MANAGER:CreateTopLevelWindow(CONTAINER))
  c:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, 0, 0)
  c:SetAnchor(BOTTOMRIGHT, GuiRoot, BOTTOMRIGHT, 0, 0)
  c:SetMouseEnabled(false)
  c:SetHidden(true) -- the scene fragment (section 5) shows it (draw triple set by lowest())
  local first = GuiRoot:GetChild(1) -- 1-based (MEASURED); GuiRoot's native children are named
  if first and first ~= c then
    GuiRoot:InsertChildBefore(c, first)
  end
  l.container = c
end

---Put the container back in front of every other GuiRoot child. MEASURED 2026-12-06: GuiRoot drops a
---top-level window back to its creation position as soon as it is CLICKED (hover and SetDraw* do
---nothing; after the first click on a block the container was #58 again, behind LUI's 0/0/0 frames).
---Our own clicks are the only known trigger, so the position is re-asserted right after them: on the
---zone press (the hold must stack correctly too - owner), on every drag frame while the button is
---held, on mouse-up / button clicks, and once per hud show - never per frame outside a drag.
---@type fun()
l.ensureFirst = function()
  local first = GuiRoot:GetChild(1)
  if first ~= l.container and first then
    GuiRoot:InsertChildBefore(l.container, first)
  end
end

---1-based index of the container among GuiRoot's named children (diagnostics).
---@type fun(): number
l.containerIndex = function()
  for i = 1, GuiRoot:GetNumChildren() do
    if GuiRoot:GetChild(i) == l.container then return i end
  end
  return -1
end

--========================================
--        5. scene gating
--========================================
-- One fragment, attached to every scene the blocks live in. The scene manager keeps a fragment that
-- is part of both the old and the new scene shown (no flicker on hud -> hudui) and hides it in every
-- other scene: map, inventory, interact, menus, loading (design 5 + the S2 decision).
---@type fun()
local function registerSceneGating()
  local fragment = ZO_SimpleSceneFragment:New(l.container)
  local show = fragment.Show
  fragment.Show = function(self)
    show(self)
    if l.ensureFirst then l.ensureFirst() end -- other addons may have reordered GuiRoot meanwhile
  end
  local hide = fragment.Hide
  fragment.Hide = function(self)
    hide(self)
    if l.closeEditor then l.closeEditor() end -- the hud is going away: so is the editor
  end
  for name in pairs(l.SCENES) do
    local scene = SCENE_MANAGER:GetScene(name)
    if scene then scene:AddFragment(fragment) end -- explicit guard: a scene may be absent in a client state
  end
  l.fragment = fragment
end

--========================================
--        6. hover panel: show/hide, hit zones, drag, window-style resize, tool buttons
--========================================
-- Skeleton from ADR's drag handle (Layout.lua, in-game proven): the handle is transparent (alpha 0,
-- NOT hidden - hidden controls get no mouse events) and mouse-enabled; enter/exit switch alpha and
-- cursor; no native movable - OnUpdate recomputes the rect from the mouse delta every frame; exit
-- during a drag is ignored. MEASURED (S5): parts covered by mouse-enabled native UI are not
-- hittable, which is why the handle is larger than the block.
l.CFG = {
  margin = 24,      -- the handle extends this far beyond the block on every side (owner: 12 resize + 12 move)
  fadeMs = 150,     -- hover fade in
  unfadeMs = 100,   -- hover fade out
  edge = 12,        -- resize band along the edges (px)
  corner = 24,      -- corner resize squares (px): the band's corner plus the move ring's corner
  minSize = 10,     -- design 2
  keepVisible = 20, -- at least this much of the block stays on screen while dragging
  button = 28,      -- tool button size (owner picked the icons at this size)
  buttonGap = 4,    -- between buttons and the handle's top-right corner
  cloneOffset = 100, -- a clone lands this far right and down from its source (owner)
}

local ZONE_CURSOR = {
  nw = MOUSE_CURSOR_RESIZE_NWSE, se = MOUSE_CURSOR_RESIZE_NWSE,
  ne = MOUSE_CURSOR_RESIZE_NESW, sw = MOUSE_CURSOR_RESIZE_NESW,
  n = MOUSE_CURSOR_RESIZE_NS, s = MOUSE_CURSOR_RESIZE_NS,
  e = MOUSE_CURSOR_RESIZE_EW, w = MOUSE_CURSOR_RESIZE_EW,
  pan = MOUSE_CURSOR_PAN,
}

m.handle = {} -- pure helpers, exposed for scenarios

---Hit zone of a point in the handle's local space (0,0 = handle top-left, w x h = handle size).
---Corners beat edges, edges beat the middle.
---@type fun(lx: number, ly: number, w: number, h: number): string
m.handle.zoneAt = function(lx, ly, w, h)
  local e, c = l.CFG.edge, l.CFG.corner
  if (lx < c or lx > w - c) and (ly < c or ly > h - c) then
    return (ly < c and "n" or "s") .. (lx < c and "w" or "e")
  end
  if ly < e then return "n" end
  if ly > h - e then return "s" end
  if lx < e then return "w" end
  if lx > w - e then return "e" end
  return "pan"
end

---@type fun(zone: string): number
m.handle.cursorFor = function(zone) return ZONE_CURSOR[zone] or MOUSE_CURSOR_PAN end

---The rect after dragging `zone` by (dx, dy): pan moves everything, an edge/corner moves its own
---sides and leaves the opposite ones fixed; the minimum size clamps on the dragged side.
---@type fun(r: {l: number, t: number, r: number, b: number}, zone: string, dx: number, dy: number): {l: number, t: number, r: number, b: number}
m.handle.resize = function(r, zone, dx, dy)
  local L, T, R, B = r.l, r.t, r.r, r.b
  if zone == "pan" then return { l = L + dx, t = T + dy, r = R + dx, b = B + dy } end
  local hasW, hasE = zone:find("w", 1, true) ~= nil, zone:find("e", 1, true) ~= nil
   local hasN, hasS = zone:find("n", 1, true) ~= nil, zone:find("s", 1, true) ~= nil
  if hasW then L = L + dx elseif hasE then R = R + dx end
  if hasN then T = T + dy elseif hasS then B = B + dy end
  local m_ = l.CFG.minSize
  if R - L < m_ then if hasW then L = R - m_ else R = L + m_ end end
  if B - T < m_ then if hasN then T = B - m_ else B = T + m_ end end
  return { l = L, t = T, r = R, b = B }
end

---Shift the rect so at least CFG.keepVisible px of it stay inside the root.
---@type fun(r: {l: number, t: number, r: number, b: number}, rootW: number, rootH: number): {l: number, t: number, r: number, b: number}
m.handle.clamp = function(r, rootW, rootH)
  local k = l.CFG.keepVisible
  local dx, dy = 0, 0
  if r.r < k then dx = k - r.r elseif r.l > rootW - k then dx = rootW - k - r.l end
  if r.b < k then dy = k - r.b elseif r.t > rootH - k then dy = rootH - k - r.t end
  return { l = r.l + dx, t = r.t + dy, r = r.r + dx, b = r.b + dy }
end

---Current rect of a view in root UI pixels (GetLeft etc. are scale-included: normalise).
---@type fun(view: any): {l: number, t: number, r: number, b: number}
local function viewRect(view)
  local s = GuiRoot:GetScale()
  return { l = view:GetLeft() / s, t = view:GetTop() / s, r = view:GetRight() / s, b = view:GetBottom() / s }
end
m.handle.viewRect = viewRect

---Move/size the view's control to a rect without touching the saved data (during a drag).
---@type fun(view: any, r: {l: number, t: number, r: number, b: number})
local function applyRectToView(view, r)
  local w, h = r.r - r.l, r.b - r.t
  view:ClearAnchors()
  view:SetAnchor(TOPLEFT, l.container, TOPLEFT, r.l, r.t)
  view:SetDimensions(w, h)
  view.backdrop:SetDimensions(w, h)
end

---@type fun(handle: any, mx: number, my: number): string
local function zoneFromMouse(handle, mx, my)
  local s = GuiRoot:GetScale()
  local w, h = handle:GetDimensions()
  return m.handle.zoneAt(mx - handle:GetLeft() / s, my - handle:GetTop() / s, w / s, h / s)
end

---Is the mouse (root UI px) inside the control's rect?
---@type fun(c: any, mx: number, my: number): boolean
local function mouseInRect(c, mx, my)
  local s = GuiRoot:GetScale()
  return mx >= c:GetLeft() / s and mx <= c:GetRight() / s and my >= c:GetTop() / s and my <= c:GetBottom() / s
end

---Fade the handle in/out (two one-shot alpha timelines per handle, created on first use).
---INVARIANT: at most one handle is shown (one mouse). Showing a handle hides the previous one -
---this is what ends the hover when the mouse crosses an OVERLAP into another block: geometry
---cannot tell "a sibling of mine" from "the other block's zone" (burned: the first handle stayed).
l.shownHandle = nil
---@type fun(handle: any, show: boolean)
local function showHandle(handle, show)
  if not handle.fadeIn then
    handle.fadeIn = ANIMATION_MANAGER:CreateTimeline()
    handle.fadeIn:InsertAnimation(ANIMATION_ALPHA, handle):SetAlphaValues(0, 1)
    handle.fadeIn:GetFirstAnimation():SetDuration(l.CFG.fadeMs)
    handle.fadeOut = ANIMATION_MANAGER:CreateTimeline()
    handle.fadeOut:InsertAnimation(ANIMATION_ALPHA, handle):SetAlphaValues(1, 0)
    handle.fadeOut:GetFirstAnimation():SetDuration(l.CFG.unfadeMs)
  end
  if show then
    if l.shownHandle and l.shownHandle ~= handle then showHandle(l.shownHandle, false) end
    l.shownHandle = handle
  elseif l.shownHandle == handle then
    l.shownHandle = nil
  end
  local tl, other = show and handle.fadeIn or handle.fadeOut, show and handle.fadeOut or handle.fadeIn
  if other:IsPlaying() then other:Stop() end
  if show and handle:GetAlpha() == 1 then return end
  if not show and handle:GetAlpha() == 0 then return end
  tl:PlayFromStart()
end
l.showHandle = showHandle
l.mouseInRect = mouseInRect

---Hide the handle unless the mouse is over it (used when a highlight ends).
---@type fun(handle: any)
l.hideHandleIfLeft = function(handle)
  local mx, my = GetUIMousePosition()
  if not mouseInRect(handle, mx, my) then showHandle(handle, false) end
end

-- ESO has no per-move control event (esoui never uses OnMouseMove; DOCUMENTED by absence) and a
-- control's OnMouseExit fires when the mouse moves onto one of its children. So the hover is purely
-- event driven on NINE transparent, mouse-enabled zone controls under the handle: 4 corners, 4 edge
-- bands, 1 move area. Enter sets the zone cursor and shows the handle; exit checks the mouse position
-- right then - still inside the handle rect means the mouse moved to a sibling zone or a button (their
-- enter follows), otherwise the hover ends. No per-frame code while hovering. OnUpdate exists only
-- while a drag is held - the only way to track the mouse without move events (ADR's drag does the
-- same). Native StartMoving is not an option: it moves the control that received the press (ADR
-- lesson), which is a zone, not the block.
---@type fun(self: any)
l.onZoneEnter = function(self)
  showHandle(self:GetParent(), true)
  WINDOW_MANAGER:SetMouseCursor(m.handle.cursorFor(self.zone))
end

---@type fun(self: any)
l.onZoneExit = function(self)
  if l.drag then return end
  local h = self:GetParent()
  local mx, my = GetUIMousePosition()
  if mouseInRect(h, mx, my) then return end -- onto a sibling zone or a button: its enter follows
  WINDOW_MANAGER:SetMouseCursor(MOUSE_CURSOR_DO_NOT_CARE)
  showHandle(h, false)
end

l.drag = nil -- { view, handle, zone, sx, sy, rect }

---@type fun(self: any, button: number)
l.onZoneDown = function(self, button)
  if button ~= 1 or l.drag then return end
  local h = self:GetParent()
  local view = h:GetParent()
  if not l.findBlock(view.blockId) then return end
  local mx, my = GetUIMousePosition()
  l.drag = { view = view, handle = h, zone = self.zone, sx = mx, sy = my, rect = viewRect(view) }
  l.ensureFirst() -- the press itself moved the container back (engine rule): fix it now, not on release
  showHandle(h, true) -- makes sure the fade timelines exist
  h.fadeIn:Stop()
  h.fadeOut:Stop()
  h:SetAlpha(1)
  h:SetHandler("OnUpdate", l.onDragUpdate)
end

---@type fun(self: any)
l.onDragUpdate = function(self)
  local d = l.drag
  if not d then
    self:SetHandler("OnUpdate", nil)
    return
  end
  l.ensureFirst() -- keeps the stacking right for the whole hold (one comparison per drag frame)
  local mx, my = GetUIMousePosition()
  local r = m.handle.resize(d.rect, d.zone, mx - d.sx, my - d.sy)
  local rootW, rootH = rootSize()
  applyRectToView(d.view, m.handle.clamp(r, rootW, rootH))
end

---End the drag: the saved data changes HERE and only here (design 4: save on drag end). One-off
---mouse check afterwards: over a button -> arrow, over a zone -> its cursor, outside -> hover ends.
---@type fun()
l.endDrag = function()
  local d = l.drag
  if not d then return end
  l.drag = nil
  local h = d.handle
  h:SetHandler("OnUpdate", nil)
  local r = viewRect(d.view)
  local rootW, rootH = rootSize()
  local b = l.findBlock(d.view.blockId)
  if b then
    l.setRect(b, r.l, r.t, r.r, r.b, rootW, rootH) -- re-selects the nearest references
    l.applyBlock(b)
  end
  local mx, my = GetUIMousePosition()
  if not mouseInRect(h, mx, my) then
    WINDOW_MANAGER:SetMouseCursor(MOUSE_CURSOR_DO_NOT_CARE)
    showHandle(h, false)
  elseif l.mouseOverButtons(h, mx, my) then
    WINDOW_MANAGER:SetMouseCursor(MOUSE_CURSOR_DO_NOT_CARE)
  else
    WINDOW_MANAGER:SetMouseCursor(m.handle.cursorFor(zoneFromMouse(h, mx, my)))
  end
end

---@type fun()
l.cancelDrag = function()
  if not l.drag then return end
  local d = l.drag
  l.drag = nil
  d.handle:SetHandler("OnUpdate", nil)
  WINDOW_MANAGER:SetMouseCursor(MOUSE_CURSOR_DO_NOT_CARE)
end

---@type fun(self: any, button: number)
l.onZoneUp = function(self, button)
  if button ~= 1 then return end
  l.endDrag()
  l.ensureFirst() -- the click moved the container back (see ensureFirst)
end

---@type fun(handle: any, mx: number, my: number): boolean
l.mouseOverButtons = function(h, mx, my)
  return mouseInRect(h.btnDelete, mx, my) or mouseInRect(h.btnClone, mx, my) or mouseInRect(h.btnEdit, mx, my)
end

---Buttons own the default arrow and show a tooltip; leaving a button clears it and is checked
---like leaving a zone (same parent).
---@type fun(self: any)
l.onButtonEnter = function(self)
  WINDOW_MANAGER:SetMouseCursor(MOUSE_CURSOR_DO_NOT_CARE)
  local id = self:GetParent():GetParent().blockId
  local text
  if self.tip == "delete" then
    text = string.format(t("Delete block #%d"), id)
  elseif self.tip == "clone" then
    text = t("Clone this block: same color and size, placed to its lower right")
  else
    text = t("Edit color and opacity (double-clicking the block does the same)")
  end
  InitializeTooltip(InformationTooltip, self, TOPRIGHT, -10, 0, TOPLEFT) -- ZOS idiom: left of the owner
  SetTooltipText(InformationTooltip, text)
end

---@type fun(self: any)
l.onButtonExit = function(self)
  ClearTooltip(InformationTooltip)
  l.onZoneExit(self)
end

---@type fun(self: any, button: number, upInside: boolean)
l.onButtonClone = function(self, button, upInside)
  if button ~= 1 or not upInside then return end
  l.ensureFirst()
  l.cloneBlock(self:GetParent():GetParent().blockId) -- section 8
end

-- Zone layout on the handle: each zone is a TOPLEFT..BOTTOMRIGHT fill pair; offsets name the sizes.
local ZONE_RECTS = { -- { pointA, relPointA, offAx, offAy, pointB, relPointB, offBx, offBy }
  NW = { TOPLEFT, TOPLEFT, 0, 0, BOTTOMRIGHT, TOPLEFT, "corner", "corner" },
  N = { TOPLEFT, TOPLEFT, "corner", 0, BOTTOMRIGHT, TOPRIGHT, "-corner", "band" },
  NE = { TOPLEFT, TOPRIGHT, "-corner", 0, BOTTOMRIGHT, TOPRIGHT, 0, "corner" },
  E = { TOPLEFT, TOPRIGHT, "-band", "corner", BOTTOMRIGHT, BOTTOMRIGHT, 0, "-corner" },
  SE = { TOPLEFT, BOTTOMRIGHT, "-corner", "-corner", BOTTOMRIGHT, BOTTOMRIGHT, 0, 0 },
  S = { TOPLEFT, BOTTOMLEFT, "corner", "-band", BOTTOMRIGHT, BOTTOMRIGHT, "-corner", 0 },
  SW = { TOPLEFT, BOTTOMLEFT, 0, "-corner", BOTTOMRIGHT, BOTTOMLEFT, "corner", 0 },
  W = { TOPLEFT, TOPLEFT, 0, "corner", BOTTOMRIGHT, BOTTOMLEFT, "band", "-corner" },
  Pan = { TOPLEFT, TOPLEFT, "band", "band", BOTTOMRIGHT, BOTTOMRIGHT, "-band", "-band" },
}
local function zoneOff(v)
  local c = l.CFG
  if v == "band" then return c.edge end
  if v == "-band" then return -c.edge end
  if v == "corner" then return c.corner end
  if v == "-corner" then return -c.corner end
  return v
end

---Nine transparent, mouse-enabled zone controls tiling the handle, then the tool buttons (created
---last: hit before the zones they overlap). Called from acquireView.
---@type fun(handle: any)
l.createZones = function(handle)
  local zones = {}
  for name, zr in pairs(ZONE_RECTS) do
    local z = lowest(handle:CreateControl("$(parent)Zone" .. name, CT_BACKDROP))
    z:SetAlpha(0) -- transparent but hittable (S5); hidden controls get no mouse events
    z:SetMouseEnabled(true)
    z:SetAnchor(zr[1], handle, zr[2], zoneOff(zr[3]), zoneOff(zr[4]))
    z:SetAnchor(zr[5], handle, zr[6], zoneOff(zr[7]), zoneOff(zr[8]))
    z.zone = name:lower()
    z:SetHandler("OnMouseEnter", l.onZoneEnter)
    z:SetHandler("OnMouseExit", l.onZoneExit)
    z:SetHandler("OnMouseDown", l.onZoneDown)
    z:SetHandler("OnMouseUp", l.onZoneUp)
    if name == "Pan" then z:SetHandler("OnMouseDoubleClick", l.onZoneDoubleClick) end
    zones[name] = z
  end
  handle.zones = zones
  -- visuals: flat solid pieces. The chat_bg_edge texture draws a bevelled gradient (owner: "像某种
--渐变"), so the resize band is 4 opaque strips and the move ring 4 semi-transparent strips inset by
  -- the band; the block area stays completely clear.
  local function strips(name, inset, width, a)
    local i, w = inset, width
    local function piece(n, pA, rpA, ax, ay, pB, rpB, bx, by)
      -- CT_TEXTURE + SetColor, no texture file: a flat solid fill (how LAM paints its colour swatch).
      -- A Backdrop always draws an edge, which left seams between the pieces (owner: "拼接痕迹").
      local p = lowest(handle:CreateControl("$(parent)" .. name .. n, CT_TEXTURE))
      p:SetMouseEnabled(false)
      p:SetColor(0.85, 0.9, 1, a)
      p:SetAnchor(pA, handle, rpA, ax, ay)
      p:SetAnchor(pB, handle, rpB, bx, by)
    end
    piece("Top", TOPLEFT, TOPLEFT, i, i, BOTTOMRIGHT, TOPRIGHT, -i, i + w)
    piece("Bottom", TOPLEFT, BOTTOMLEFT, i, -i - w, BOTTOMRIGHT, BOTTOMRIGHT, -i, -i)
    piece("Left", TOPLEFT, TOPLEFT, i, i + w, BOTTOMRIGHT, BOTTOMLEFT, i + w, -i - w)
    piece("Right", TOPLEFT, TOPRIGHT, -i - w, i + w, BOTTOMRIGHT, BOTTOMRIGHT, -i, -i - w)
  end
  strips("Band", 0, l.CFG.edge, 1) -- resize band, opaque
  strips("Ring", l.CFG.edge, l.CFG.edge, 0.35) -- move ring, semi-transparent, centre clear
  local gap = l.CFG.buttonGap
  -- Buttons live INSIDE the 24 px band above the block (owner: nothing sticking out of the handle,
  -- nothing over the block): bottoms CFG.margin - 1 below the handle's top (1 px above the block),
  -- boxes small enough to fit. Box sizes differ because the icons' art fills different fractions of
  -- their textures (measured at 28 px: X art 19/28 tall, gear 16/28; the plus is smaller still).
  local widths = { delete = 20, clone = 22, edit = 22 }
  local rights = {} -- right offsets from the handle's right edge, delete rightmost
  local x = gap
  for _, name in ipairs({ "delete", "clone", "edit" }) do
    rights[name] = -x
    x = x + widths[name] + gap
  end
  local function place(btn, name)
    btn:SetDimensions(widths[name], widths[name])
    btn:SetAnchor(BOTTOMRIGHT, handle, TOPRIGHT, rights[name], l.CFG.margin - 1)
    btn:SetMouseEnabled(true)
    btn:SetHandler("OnMouseEnter", l.onButtonEnter)
    btn:SetHandler("OnMouseExit", l.onButtonExit)
  end
  -- delete: the red X of ZOS's dialog buttons (decline, three states) - owner's pick #4
  local del = lowest(handle:CreateControl("$(parent)Delete", CT_BUTTON))
  del:SetNormalTexture("EsoUI/Art/Buttons/decline_up.dds")
  del:SetPressedTexture("EsoUI/Art/Buttons/decline_down.dds")
  del:SetMouseOverTexture("EsoUI/Art/Buttons/decline_over.dds")
  del:SetHandler("OnMouseUp", l.onButtonDelete)
  place(del, "delete")
  -- edit: the skills advisor's settings gear (three states) - owner's pick #5; opens the colour +
  -- alpha editor (section 7). Double-clicking the move area does the same.
  local edit = lowest(handle:CreateControl("$(parent)Edit", CT_BUTTON))
  edit:SetNormalTexture("EsoUI/Art/SkillsAdvisor/advisor_tabIcon_settings_up.dds")
  edit:SetPressedTexture("EsoUI/Art/SkillsAdvisor/advisor_tabIcon_settings_down.dds")
  edit:SetMouseOverTexture("EsoUI/Art/SkillsAdvisor/advisor_tabIcon_settings_over.dds")
  edit:SetHandler("OnMouseUp", l.onButtonEdit)
  edit.tip = "edit"
  place(edit, "edit")
  -- clone: ZOS's plus button (three states); a copy with the same colour/size, CFG.cloneOffset to the lower right
  local clone = lowest(handle:CreateControl("$(parent)Clone", CT_BUTTON))
  clone:SetNormalTexture("EsoUI/Art/Buttons/plus_up.dds")
  clone:SetPressedTexture("EsoUI/Art/Buttons/plus_down.dds")
  clone:SetMouseOverTexture("EsoUI/Art/Buttons/plus_over.dds")
  clone:SetHandler("OnMouseUp", l.onButtonClone)
  clone.tip = "clone"
  place(clone, "clone")
  del.tip = "delete"
  handle.btnEdit, handle.btnClone, handle.btnDelete = edit, clone, del
end

---@type fun(self: any, button: number, upInside: boolean)
l.onButtonDelete = function(self, button, upInside)
  if button ~= 1 or not upInside then return end
  l.deleteBlockById(self:GetParent():GetParent().blockId) -- section 8
  l.ensureFirst()
end

---@type fun(self: any, button: number, upInside: boolean)
l.onButtonEdit = function(self, button, upInside)
  if button ~= 1 or not upInside then return end
  l.ensureFirst()
  l.openEditor(self:GetParent():GetParent().blockId)
end

---Double-click on the move area (which covers the block) = the gear button.
---@type fun(self: any, button: number)
l.onZoneDoubleClick = function(self, button)
  if button ~= MOUSE_BUTTON_INDEX_LEFT then return end
  if self.zone ~= "pan" then return end
  l.openEditor(self:GetParent():GetParent().blockId)
end
m.editorTarget = function() return l.editorTarget end -- section 7 opens the window

--========================================
--        7. editors: the colour + opacity window
--========================================
-- Auto-hiding (owner): shown by the gear button or a double-click on the move area, hidden as soon as
-- the mouse leaves it - no close button, no click-outside catcher (the first version closed on any
-- release that happened to land on its full-screen catcher). Locks: no hiding while a slider drag is
-- held, the numeric box has focus or the window itself is being dragged. It appears next to the block
-- (above its top-right corner; below when there is no room; kept inside the screen) - never centred,
-- so the live preview stays visible. Esc is not ours (owner agreed).
-- Colour is picked IN the window (owner's choice: ZOS's centred COLOR_PICKER dialog could cover the
-- block, and re-parenting that shared singleton would be invasive): the same engine pieces ZOS uses
-- (zo_colorpicker_keyboard.xml + zo_colorpicker_shared.lua) - a CT_COLORSELECT wheel with the pip
-- thumb, a vertical value slider whose gradient follows the hue, our horizontal alpha slider, the
-- swatch frame as a live preview. Every change applies to the block at once; 0% is allowed (owner).
-- Closed when its block is deleted or the hud scene hides.
-- Look = ZOS's own dialog pieces (zo_dialog.xml / windowtemplates.xml): ZO_DefaultBackdrop
-- (Tooltips/UI-Border.dds edge + UI-TooltipCenter.dds centre), title ZoFontWinH2 centred over a
-- horizontalDivider.dds, labels ZoFontWinH4 in INTERFACE_TEXT_COLOR_SELECTED.
local EDIT = "ACBEdit"
local EDIT_W = 420
local EDIT_H = 400 -- set by buildEditor from the laid-out content (hints wrap: measured, never guessed)
local WHEEL = 128
local GAP, SECTION, INSET = 8, 16, 30 -- after a row / after a section / left+right inset

local function hexOf(b)
  local function px(v) return math.floor(v * 255 + 0.5) end
  return string.format("#%02X%02X%02X", px(b.r), px(b.g), px(b.b))
end
local function pctOf(a) return math.floor(a * 100 + 0.5) end

---@type fun(): table
local function buildEditor()
  local r, g, b, a = GetInterfaceColor(INTERFACE_COLOR_TYPE_TEXT_COLORS, INTERFACE_TEXT_COLOR_SELECTED)
  local root = WINDOW_MANAGER:CreateTopLevelWindow(EDIT)
  root:SetDrawLayer(DL_CONTROLS) -- above the HUD and the chat
  root:SetDrawTier(DT_HIGH)
  root:SetDrawLevel(0)
  root:SetHidden(true)
  local box = root:CreateControl("$(parent)Box", CT_BACKDROP) -- ZO_DefaultBackdrop
  box:SetAnchor(TOPLEFT, root, TOPLEFT, 0, 0)
  box:SetAnchor(BOTTOMRIGHT, root, BOTTOMRIGHT, 0, 0)
  box:SetEdgeTexture("EsoUI/Art/Tooltips/UI-Border.dds", 128, 16, 16)
  box:SetCenterTexture("EsoUI/Art/Tooltips/UI-TooltipCenter.dds")
  box:SetMouseEnabled(true)
  box:SetHandler("OnMouseExit", function() l.editorHoverCheck() end)
  box:SetHandler("OnMouseDown", function(_, button) if button == 1 then l.editorDragStart() end end)
  box:SetHandler("OnMouseUp", function(_, button) if button == 1 then l.editorDragStop() end end)

  -- Cursor layout: everything is placed at the current y; wrapping labels advance it by their
  -- MEASURED text height (ZOS dialogs, LAM descriptions), so a translation that wraps differently
  -- only makes the window taller, never overlaps. Short texts in the window, details in tooltips.
  local y = 0
  local function label(name, x, w, font, text)
    local c = box:CreateControl("$(parent)" .. name, CT_LABEL)
    c:SetFont(font or "ZoFontWinH4")
    c:SetColor(r, g, b, a)
    c:SetAnchor(TOPLEFT, box, TOPLEFT, x, y)
    c:SetDimensions(w or 100, 22)
    if text then c:SetText(text) end
    return c
  end
  local function tip(c, text) -- the handle buttons' tooltip idiom, on a label
    c:SetMouseEnabled(true)
    c:SetHandler("OnMouseEnter", function(self)
      InitializeTooltip(InformationTooltip, self, TOPRIGHT, -10, 0, TOPLEFT)
      SetTooltipText(InformationTooltip, text)
    end)
    c:SetHandler("OnMouseExit", function() ClearTooltip(InformationTooltip) end)
  end
  local function hint(name, x, w, text) -- small, dim; width only, so the label wraps and grows
    local c = label(name, x, w, "ZoFontGame", text) -- LAM's description recipe: SetWidth, no height
    c:ClearDimensions()
    c:SetWidth(w)
    c:SetColor(0.7, 0.7, 0.7, 1)
    y = y + c:GetTextHeight()
    return c
  end
  local function texture(name, tex, x, w, h)
    local t = box:CreateControl("$(parent)" .. name, CT_TEXTURE)
    if tex then t:SetTexture(tex) end
    t:SetDimensions(w, h)
    t:SetAnchor(TOPLEFT, box, TOPLEFT, x, y)
    t:SetMouseEnabled(false)
    return t
  end
  local function sliderFrame(name, x, w, h) -- the picker's slider frame art
    local f = texture(name, "EsoUI/Art/Miscellaneous/colorPicker_sliderFrame.dds", x, w, h)
    f:SetTextureCoords(0, 0.6875, 0, 1)
    return f
  end

  -- title + divider
  y = 15
  local title = label("Title", INSET, EDIT_W - 2 * INSET, "ZoFontWinH2") -- ZO_DialogTitle: centred, 15 px down
  title:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
  tip(title, t("Drag the window by any blank area. It hides when the mouse leaves, but stays while you hold a slider or type in a box."))
  y = 52
  texture("Divider", "EsoUI/Art/Miscellaneous/horizontalDivider.dds", INSET, EDIT_W - 2 * INSET, 8)
  y = y + 8 + GAP
  hint("Hint", INSET, EDIT_W - 2 * INSET, t("Drag to move, hides when the mouse leaves"))
  y = y + SECTION

  -- color row: the wheel + the value slider (the picker's layout, 2x), live preview, hex
  local colorLabel = label("ColorLabel", INSET, 60, nil, t("Color"))
  tip(colorLabel, t("Drag the wheel to pick the color and the vertical bar for brightness. The box on the right previews the block; the text under it is the hex code."))
  local wheel = box:CreateControl("$(parent)Wheel", CT_COLORSELECT)
  wheel:SetDimensions(WHEEL, WHEEL)
  wheel:SetAnchor(TOPLEFT, box, TOPLEFT, 100, y)
  wheel:SetMouseEnabled(true)
  local pip = wheel:CreateControl("$(parent)Pip", CT_TEXTURE)
  pip:SetTexture("EsoUI/Art/Miscellaneous/colorPicker_pip.dds")
  wheel:SetColorWheelThumbTextureControl(pip)
  local valueGrad = texture("ValueGradient", nil, 248, 22, WHEEL) -- ZOS: black -> full-valued hue
  local valueFrame = sliderFrame("ValueFrame", 248, 22, WHEEL + 6)
  valueFrame:SetAnchor(TOPLEFT, box, TOPLEFT, 248, y - 3)
  local value = box:CreateControl("$(parent)ValueSlider", CT_SLIDER) -- vertical by default
  value:SetDimensions(22, WHEEL)
  value:SetAnchor(TOPLEFT, box, TOPLEFT, 248, y)
  value:SetThumbTexture("EsoUI/Art/Miscellaneous/colorPicker_slider_vertical.dds", nil, nil, 16, 32)
  value:SetMinMax(0, 1)
  value:SetValueStep(1 / 255)
  value:SetMouseEnabled(true)
  local preview = box:CreateControl("$(parent)Preview", CT_BACKDROP)
  preview:SetDimensions(58, 56)
  preview:SetAnchor(TOPLEFT, box, TOPLEFT, 300, y)
  preview:SetEdgeColor(0, 0, 0, 0)
  texture("PreviewFrame", "EsoUI/Art/Miscellaneous/colorPicker_swatchFrame.dds", 0, 64, 64):SetAnchor(CENTER, preview, CENTER, 0, 0)
  local hex = label("Hex", 296, 120)
  hex:SetAnchor(TOPLEFT, box, TOPLEFT, 296, y + 68)
  y = y + WHEEL + GAP
  hint("WheelHint", 100, 260, t("Wheel: color, bar: brightness"))
  y = y + SECTION

  -- RGB numeric boxes (owner: type the values), 0-255 each, Enter (or leaving the box) applies
  local rgbLabel = label("RGBLabel", INSET, 60, nil, "RGB")
  tip(rgbLabel, t("Type 0-255 in each box and press Enter (or click elsewhere) to apply."))
  local function numberBox(name, x, apply)
    local bg = WINDOW_MANAGER:CreateControlFromVirtual("$(parent)" .. name .. "BG", box, "ZO_EditBackdrop")
    bg:SetDimensions(44, 24)
    bg:SetAnchor(TOPLEFT, box, TOPLEFT, x, y - 3)
    local e = WINDOW_MANAGER:CreateControlFromVirtual("$(parent)" .. name, bg, "ZO_DefaultEditForBackdrop")
    e:SetMaxInputChars(3)
    e:SetHandler("OnFocusGained", function() l.editorHold(1); if l.editor then l.editor.editFocused = true end end)
    e:SetHandler("OnFocusLost", function()
      if l.editor then l.editor.editFocused = false end
      apply(e:GetText())
      l.editorHold(-1)
    end)
    e:SetHandler("OnEnter", function(self)
      apply(self:GetText())
      self:LoseFocus()
    end)
    return e
  end
  local function rgbApply(index)
    return function(text)
      local v = tonumber(text)
      if v then l.setRGBChannel(index, zo_clamp(math.floor(v + 0.5), 0, 255)) end
      if l.editor then local blk = l.findBlock(l.editor.blockId); if blk then l.refreshEditor(blk, true) end end
    end
  end
  local rBox = numberBox("RBox", 100, rgbApply(1))
  local gBox = numberBox("GBox", 152, rgbApply(2))
  local bBox = numberBox("BBox", 204, rgbApply(3))
  y = y + 24 + SECTION

  -- opacity row: the picker's horizontal slider (gradient + frame + rotated pip), numeric box
  local alphaLabel = label("AlphaLabel", INSET, 80, nil, t("Opacity"))
  tip(alphaLabel, t("Drag the slider or type 0-100 and press Enter. 100 = fully opaque."))
  local alphaGrad = texture("AlphaGradient", nil, 124, 200, 22) -- ZOS: color at 0 -> .85 alpha
  local alphaFrame = sliderFrame("AlphaFrame", 124, 206, 28)
  alphaFrame:SetAnchor(TOPLEFT, box, TOPLEFT, 121, y - 3)
  local slider = box:CreateControl("$(parent)AlphaSlider", CT_SLIDER)
  slider:SetOrientation(ORIENTATION_HORIZONTAL) -- a CT_SLIDER defaults to vertical
  slider:SetDimensions(200, 22)
  slider:SetAnchor(TOPLEFT, box, TOPLEFT, 124, y)
  slider:SetThumbTexture("EsoUI/Art/Miscellaneous/colorPicker_slider_vertical.dds", nil, nil, 32, 16)
  slider:GetThumbTextureControl():SetTextureRotation(ZO_HALF_PI) -- the picker's pip is vertical art
  slider:SetMinMax(0, 100)
  slider:SetValueStep(1)
  slider:SetMouseEnabled(true)
  slider:SetHandler("OnValueChanged", function(_, v, reason)
    if reason == EVENT_REASON_SOFTWARE then return end
    l.setAlpha(v)
  end)
  local function holdSlider(c)
    c:SetHandler("OnMouseDown", function() l.editorHold(1) end)
    c:SetHandler("OnMouseUp", function() l.editorHold(-1) end)
    c:SetHandler("OnSliderReleased", function() l.editorHold(-1) end) -- a drag released outside the control
  end
  holdSlider(slider)
  holdSlider(value)
  value:SetHandler("OnValueChanged", function(_, v, reason)
    if reason == EVENT_REASON_SOFTWARE then return end
    wheel:SetValue(1 - v) -- ZOS: the slider shows 1 - value
  end)
  wheel:SetHandler("OnColorSelected", function(_, cr, cg, cb) l.setColour(cr, cg, cb) end)
  -- numeric box (LAM's recipe; CreateControlFromVirtual exists on WindowManager only). It is the
  -- single value display: it follows the slider live and takes typed values (owner: no extra label).
  local valueBg = WINDOW_MANAGER:CreateControlFromVirtual("$(parent)AlphaValueBG", box, "ZO_EditBackdrop")
  valueBg:SetDimensions(64, 24)
  valueBg:SetAnchor(TOPLEFT, box, TOPLEFT, 340, y - 1)
  local edit = WINDOW_MANAGER:CreateControlFromVirtual("$(parent)AlphaValueBox", valueBg, "ZO_DefaultEditForBackdrop")
  edit:SetMaxInputChars(3)
  edit:SetHandler("OnFocusGained", function() l.editorHold(1); if l.editor then l.editor.editFocused = true end end)
  edit:SetHandler("OnFocusLost", function()
    if l.editor then l.editor.editFocused = false end
    l.editorHold(-1)
  end)
  edit:SetHandler("OnEnter", function(self)
    l.setAlphaFromText(self:GetText())
    self:LoseFocus()
  end)
  y = y + 28 + GAP
  hint("AlphaHint", 124, 266, t("Slider, or type 0-100 + Enter"))
  y = y + 16 -- bottom inset
  EDIT_H = y
  root:SetDimensions(EDIT_W, EDIT_H)

  ---@class acb.editorDrag
  ---@field sx number
  ---@field sy number
  ---@field x number
  ---@field y number

  ---@class acb.editor
  ---@field root any
  ---@field box any
  ---@field title any
  ---@field wheel any
  ---@field value any
  ---@field preview any
  ---@field hex any
  ---@field slider any
  ---@field edit any
  ---@field rBox any
  ---@field gBox any
  ---@field bBox any
  ---@field hold number
  ---@field blockId number?
  ---@field drag acb.editorDrag?
  ---@field editFocused boolean
  ---@field syncing boolean
  ---@type acb.editor
  local editor = { root = root, box = box, title = title, wheel = wheel, value = value, preview = preview,
    hex = hex, slider = slider, edit = edit, rBox = rBox, gBox = gBox, bBox = bBox, hold = 0, blockId = nil,
    drag = nil, editFocused = false, syncing = false, valueGrad = valueGrad, alphaGrad = alphaGrad }
  l.editor = editor
  return editor
end

---Drag the window by its blank area (owner): same skeleton as the block drag - OnUpdate while the
---button is held, nothing saved.
---@type fun()
l.editorDragStart = function()
  local e = l.editor
  if not e or e.drag then return end
  local mx, my = GetUIMousePosition()
  local s = GuiRoot:GetScale()
  ---@type acb.editorDrag
  local drag = { sx = mx, sy = my, x = e.root:GetLeft() / s, y = e.root:GetTop() / s }
  e.drag = drag
  l.editorHold(1)
  e.box:SetHandler("OnUpdate", l.editorDragUpdate)
end

---@type fun()
l.editorDragUpdate = function()
  local e = l.editor
  if not e or not e.drag then
    if e then e.box:SetHandler("OnUpdate", nil) end
    return
  end
  local mx, my = GetUIMousePosition()
  local x, y = e.drag.x + (mx - e.drag.sx), e.drag.y + (my - e.drag.sy)
  local rootW, rootH = rootSize()
  x = zo_clamp(x, -EDIT_W + 40, rootW - 40) -- keep a grabbable part on screen
  y = zo_clamp(y, 0, rootH - 40)
  e.root:ClearAnchors()
  e.root:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, x, y)
end

---@type fun()
l.editorDragStop = function()
  local e = l.editor
  if not e or not e.drag then return end -- a release without our press (children handle theirs)
  e.drag = nil
  e.box:SetHandler("OnUpdate", nil)
  l.editorHold(-1)
end

---The picker's gradients (zo_colorpicker_shared.lua UpdateColors): the value bar runs black ->
---full-valued hue, the alpha bar colour@0 -> colour@.85; the preview shows the colour.
---@type fun(cr: number, cg: number, cb: number, ca: number)
local function paintGradients(cr, cg, cb, ca)
  local e = l.editor
  if not e then return end
  local fr, fg, fb = e.wheel:GetFullValuedColorAsRGB()
  e.valueGrad:SetGradientColors(ORIENTATION_VERTICAL, 0, 0, 0, 1, fr, fg, fb, 1)
  e.alphaGrad:SetGradientColors(ORIENTATION_HORIZONTAL, cr, cg, cb, 0, cr, cg, cb, 0.85)
  e.preview:SetCenterColor(cr, cg, cb, ca)
end

---Reflect the block in the editor (wheel / value / alpha re-set only when `syncInputs`).
---@type fun(b: acb.block, syncInputs: boolean)
l.refreshEditor = function(b, syncInputs)
  local e = l.editor
  if not e then return end
  e.hex:SetText(hexOf(b))
  local p = pctOf(b.a)
  if syncInputs then -- the wheel first: the gradients read its full-valued colour
    e.syncing = true
    e.wheel:SetColorAsRGB(b.r, b.g, b.b)
    e.value:SetValue(1 - e.wheel:GetValue())
    e.slider:SetValue(p) -- software: the handler ignores it
    e.syncing = false
  end
  if not e.editFocused then -- live while the sliders move; typed text is left alone
    local function px(v) return tostring(math.floor(v * 255 + 0.5)) end
    e.edit:SetText(tostring(p))
    e.rBox:SetText(px(b.r)); e.gBox:SetText(px(b.g)); e.bBox:SetText(px(b.b))
  end
  paintGradients(b.r, b.g, b.b, b.a)
end

---One RGB channel from its numeric box (0-255), applied at once.
---@type fun(index: number, v: number)
l.setRGBChannel = function(index, v)
  local e = l.editor
  local b = e and l.findBlock(e.blockId)
  if not b then return end
  local key = ({ "r", "g", "b" })[index]
  b[key] = v / 255
  l.applyBlock(b)
end

---Live colour from the wheel (OnColorSelected): applies at once, nothing to confirm.
---@type fun(cr: number, cg: number, cb: number)
l.setColour = function(cr, cg, cb)
  local e = l.editor
  local b = e and l.findBlock(e.blockId)
  if not b or e.syncing then return end
  b.r, b.g, b.b = cr, cg, cb
  l.applyBlock(b)
  l.refreshEditor(b, false)
end

---@type fun(value: number)  -- slider, 0..100, live
l.setAlpha = function(value)
  local e = l.editor
  local b = e and l.findBlock(e.blockId)
  if not b then return end
  b.a = zo_clamp(value, 0, 100) / 100
  l.applyBlock(b)
  l.refreshEditor(b, false)
end

---@type fun(text: string)  -- the numeric box (Enter / focus lost)
l.setAlphaFromText = function(text)
  local e = l.editor
  local b = e and l.findBlock(e.blockId)
  if not b then return end
  local v = tonumber(text)
  if v then
    v = zo_clamp(math.floor(v + 0.5), 0, 100)
    b.a = v / 100
    l.applyBlock(b)
  end
  l.refreshEditor(b, true) -- shows the clamped value again
end

---@type fun(id: number)
l.openEditor = function(id)
  local b = l.findBlock(id)
  if not b then return end
  local e = l.editor or buildEditor()
  l.editorTarget = id
  e.blockId = id
  e.title:SetText(string.format(t("Edit block #%d"), id))
  l.refreshEditor(b, true)
  local rootW, rootH = rootSize()
  local lt, tp, rg, bt = l.rectOf(b, rootW, rootH)
  local x, y = rg - EDIT_W, tp - l.CFG.margin - 4 - EDIT_H -- above the handle, right-aligned to the block
  if y < 8 then y = bt + l.CFG.margin + 4 end -- no room above: below
  if x < 8 then x = 8 elseif x + EDIT_W > rootW - 8 then x = rootW - 8 - EDIT_W end
  if y + EDIT_H > rootH - 8 then y = rootH - 8 - EDIT_H end
  e.root:ClearAnchors()
  e.root:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, x, y)
  e.hold = 0
  e.root:SetHidden(false)
end
m.openEditor = l.openEditor

---@type fun()
l.closeEditor = function()
  l.editorTarget = nil
  if l.editor then l.editor.root:SetHidden(true) end
end

---Hide the editor unless a slider drag / the numeric box holds it, and only once the mouse is
---really outside the box (the box's OnMouseExit also fires when the mouse moves onto a child).
---@type fun()
l.editorHoverCheck = function()
  local e = l.editor
  if not e or e.root:IsHidden() or e.hold > 0 then return end
  local mx, my = GetUIMousePosition()
  if mouseInRect(e.box, mx, my) then return end
  l.closeEditor()
end

---@type fun(delta: number)
l.editorHold = function(delta)
  local e = l.editor
  if not e then return end
  e.hold = math.max(0, e.hold + delta)
  if delta < 0 then l.editorHoverCheck() end
end

--========================================
--        8. settings panel + slash commands
--========================================
l.USAGE = "/acb add | list | delete <n> | help"

---Chat colours. The system-message base colour is pale yellow, so the tag is ORANGE to stand out;
---our own text is white, secondary text grey; links keep the client's link colour.
local CLR_TAG, CLR_TEXT, CLR_DIM = "|cFFA500", "|cFFFFFF", "|cC8C8C8"

---@type fun(msg: string)
local function printRaw(msg)
  CHAT_SYSTEM:AddMessage(msg) -- ZOS's compatibility alias for CHAT_ROUTER:AddSystemMessage (the supported path)
end

---The addon's chat tag, shared by the startup line and the first line of every command reply.
---@type fun(): string
local function tag()
  return CLR_TAG .. "[" .. NAME .. "]|r"
end
local function white(s) return CLR_TEXT .. s .. "|r" end
local function dim(s) return CLR_DIM .. s .. "|r" end

---A tagged reply line (white text).
---@type fun(msg: string)
local function printLine(msg)
  printRaw(tag() .. " " .. white(msg))
end

---A continuation row: indented, untagged (it belongs to the tagged line above).
---@type fun(msg: string)
local function printRow(msg)
  printRaw("    " .. msg)
end

---Startup line: orange [tag], white "name by", green "@author[server]", white version + hint.
---@type fun(): string
local function startupLine()
  return tag() .. " " .. white("Add Custom Backdrops by ") .. "|c00C000@" .. AUTHOR .. "[PC_NA]|r "
    .. white(string.format(t("v%s loaded. Type /acb for help."), VERSION))
end

---@type fun()
local function printStartup()
  if l.startupPrinted then return end
  l.startupPrinted = true
  printRaw(startupLine())
end

---@type fun()
local function onPlayerActivated()
  EVENT_MANAGER:UnregisterForEvent(NAME, EVENT_PLAYER_ACTIVATED)
  zo_callLater(printStartup, 0) -- next frame: after the chat system's own handler (see onLoaded)
end

local REF_NAME = { [LEFT] = "L", [RIGHT] = "R", [CENTER] = "C", [TOP] = "T", [BOTTOM] = "B" }
local LINK_TYPE = "ACB"

---One line per block for /acb list: "[#id]  WxH  Href+off Vref+off  rgb  alpha%[  off-screen]".
---[#id] is a chat link of type "ACB": clicking it makes that block pulse, so the user can tell which
---one the line is - the rescue tool for blocks that drifted off-screen or whose handle is covered.
---@type fun(b: acb.block): string
local function describe(b)
  local function px(v) return math.floor(v + 0.5) end
  local rootW, rootH = rootSize()
  local lt, tp, rg, bt = l.rectOf(b, rootW, rootH)
  local off = (rg <= 0 or bt <= 0 or lt >= rootW or tp >= rootH) and ("  " .. t("off-screen")) or ""
  local text = string.format("#%d  %dx%d  %s%+d %s%+d  rgb(%d,%d,%d) %d%%%s",
    b.id, px(b.w), px(b.h),
    REF_NAME[b.hRef] or "?", px(b.hOff), REF_NAME[b.vRef] or "?", px(b.vOff),
    px(b.r * 255), px(b.g * 255), px(b.b * 255), px(b.a * 100), off)
  -- the whole line is the link (no brackets): a bare [#n] was not recognisable as clickable
  return ZO_LinkHandler_CreateLinkWithoutBrackets(text, nil, LINK_TYPE, b.id)
end

---A /acb list line was clicked: pulse that block. Registered for both link events the chat fires (ZOS's
---chat router does the same); returns true = handled, so no "unhandled link" fallback fires.
---@type fun(link: string, button: number, text: string, style: string, linkType: string, data: string): boolean?
local function onLinkClicked(_, _, _, _, linkType, data)
  if linkType ~= LINK_TYPE then return nil end
  local b = l.findBlock(tonumber(data))
  if b then l.pulse(b) end
  return true
end

local function helpRow(cmd, text)
  printRow(white(string.format("%-18s", cmd)) .. "  " .. dim(text))
end

---The help block: /acb and /acb help. Tagged header, indented rows (white commands, grey descriptions).
---@type fun()
local function printHelp()
  printLine(string.format(t("v%s - commands:"), VERSION))
  helpRow("/acb add", t("add a block at the screen center"))
  helpRow("/acb list", t("list all blocks (click a # to make that block pulse)"))
  helpRow("/acb delete <n>", t("delete block #n (n as shown by /acb list)"))
  helpRow("/acb help", t("show this help"))
  helpRow("/acb debug", t("diagnostics: draw triples and GuiRoot order"))
end

---Diagnostics: our draw triples, then every named GuiRoot child that matters here (ours, LUI's
---frames, the world map / minimap, the chat) with its index and triple. One line each, easy to copy.
---@type fun()
local function printDebug()
  local function tri(c) return string.format("%d/%d/%d", c:GetDrawLayer(), c:GetDrawTier(), c:GetDrawLevel()) end
  local view = l.views[l.blocks()[1] and l.blocks()[1].id or -1]
  if view then
    printLine(string.format("container %s  wrapper %s  surface %s  handle %s", tri(l.container), tri(view), tri(view.backdrop), tri(view.handle)))
  else
    printLine(string.format("container %s  (no block to inspect)", tri(l.container)))
  end
  printLine(string.format("GuiRoot: %d named children; ACBContainer is #%d", GuiRoot:GetNumChildren(), l.containerIndex()))
  for i = 1, GuiRoot:GetNumChildren() do
    local c = GuiRoot:GetChild(i)
    if c then
      local n = c:GetName()
      if n:find("ACB") or n:find("LUIE") or n:find("WorldMap") or n:find("Chat") or n:find("Votan") then
        printRow(white(string.format("#%d %s %s", i, n, tri(c))))
      end
    end
  end
end

---Delete by id from anywhere (slash command, tool button): model + view + chat reply.
---@type fun(id: number): boolean
l.deleteBlockById = function(id)
  if not l.deleteBlock(id) then return false end
  if l.editor and l.editor.blockId == id then l.closeEditor() end
  l.removeView(id)
  printLine(string.format(t("Block #%d deleted"), id))
  return true
end

---First rect in the diagonal chain start, start+offset, start+2*offset... that no existing block
---occupies exactly, or nil as soon as a candidate leaves the screen (owner: never pile up at the
---edge). Shared by /acb add and the clone button.
---@type fun(start: {l: number, t: number, r: number, b: number}, offset: number): {l: number, t: number, r: number, b: number}?
l.freeRect = function(start, offset)
  local rootW, rootH = rootSize()
  local r = start
  for _ = 1, 200 do -- bounded: a screen can hold only so many steps
    local occupied = false
    for _, other in ipairs(l.blocks()) do
      local ol, ot, orr, ob = l.rectOf(other, rootW, rootH)
      if math.abs(ol - r.l) < 0.5 and math.abs(ot - r.t) < 0.5 and math.abs(orr - r.r) < 0.5 and math.abs(ob - r.b) < 0.5 then
        occupied = true
        break
      end
    end
    if not occupied then break end
    r = { l = r.l + offset, t = r.t + offset, r = r.r + offset, b = r.b + offset }
  end
  if r.l < 0 or r.t < 0 or r.r > rootW or r.b > rootH then return nil end
  return r
end

---Store a new block at a rect and show it.
---@type fun(b: acb.block, r: table)
local function addBlockAt(b, r)
  local rootW, rootH = rootSize()
  l.setRect(b, r.l, r.t, r.r, r.b, rootW, rootH)
  l.blocks()[#l.blocks() + 1] = b
  l.applyBlock(b)
end

---Clone by id (tool button): same colour and size, placed CFG.cloneOffset px right and down from the
---source (overlapping is allowed), cascading further down-right while an existing block occupies the
---exact target rect (owner: click five times, get a diagonal row). No room -> no clone, a chat reply.
---@type fun(id: number): boolean
l.cloneBlock = function(id)
  local src = l.findBlock(id)
  if not src then return false end
  local b = l.newBlock()
  b.w, b.h, b.r, b.g, b.b, b.a = src.w, src.h, src.r, src.g, src.b, src.a
  local rootW, rootH = rootSize()
  local lt, tp, rg, bt = l.rectOf(src, rootW, rootH)
  local o = l.CFG.cloneOffset
  local r = l.freeRect({ l = lt + o, t = tp + o, r = rg + o, b = bt + o }, o)
  if not r then
    printLine(string.format(t("No room to clone block #%d to its lower right; not cloned"), id))
    return false
  end
  addBlockAt(b, r)
  printLine(string.format(t("Block #%d cloned as #%d"), id, b.id))
  return true
end
m.cloneBlock = l.cloneBlock

---New block (/acb add, panel button): the default block at the middle of the UPPER half of the screen
---(owner); while an existing block occupies exactly that rect, step down-right like the clone; no
---room -> not added, a chat reply.
---@type fun(): number?
l.addBlock = function()
  local b = l.newBlock()
  local rootW, rootH = rootSize()
  local cx, cy = rootW / 2, rootH / 4
  local r = l.freeRect({ l = cx - b.w / 2, t = cy - b.h / 2, r = cx + b.w / 2, b = cy + b.h / 2 }, l.CFG.cloneOffset)
  if not r then
    printLine(t("No room for a new block; not added"))
    return nil
  end
  addBlockAt(b, r)
  return b.id
end
m.addBlock = l.addBlock

---The panel button / /acb add path: add + chat reply (section 8 uses it too).
---@type fun(): number?
l.addBlockWithReply = function()
  local id = l.addBlock()
  if id then printLine(string.format(t("Block added") .. " #%d", id)) end
  return id
end

--========================================
--        8b. settings panel (LibAddonMenu-2.0): discoverability only
--========================================
-- Every change is made in the world (drag, resize, gear / double-click editor, clone, X) or with
-- /acb; the panel is where users look for an addon (owner's choice: a minimal panel, no list).
local function registerPanel()
  local options = {
    {
      type = "description",
      text = t("HOW TO USE\n- /acb add (or the button below) puts a new block at the upper middle of the screen.\n- Hover a block: a ring appears. Drag the middle to move; drag the 12 px outer band or a corner to resize.\n- Buttons above the block: pencil = edit color and opacity (double-click does the same), + = clone, X = delete.\n- /acb list prints the blocks as clickable lines: click one to make that block pulse - the way to find a block that drifted off-screen."),
    },
    { type = "button", name = t("New block"), func = l.addBlockWithReply },
    { type = "button", name = t("List blocks in chat"), func = function() l.onSlash("list") end },
  }
  LibAddonMenu2:RegisterAddonPanel("ACB_Options", {
    type = "panel", name = NAME, displayName = "Add Custom Backdrops", author = AUTHOR, version = VERSION,
    registerForRefresh = false, registerForDefaults = false,
  })
  LibAddonMenu2:RegisterOptionControls("ACB_Options", options)
  m.panelOptions = options
end

---@type fun(args: string)
l.onSlash = function(args)
  args = (args or ""):gsub("^%s+", ""):gsub("%s+$", "")
  local cmd, rest = args:match("^(%S*)%s*(.*)$")
  if not l.sv then
    printLine(t("Not loaded yet."))
    return
  end
  if cmd == "" or cmd == "help" then
    printHelp()
  elseif cmd == "debug" then
    printDebug()
  elseif cmd == "add" then
    l.addBlockWithReply()
  elseif cmd == "list" then
    if #l.blocks() == 0 then
      printLine(t("No blocks. Use /acb add"))
    else
      printLine(t("Click a line to make that block pulse:"))
    end
    for _, b in ipairs(l.blocks()) do
      printRow(describe(b))
    end
  elseif cmd == "delete" then
    local id = tonumber(rest)
    if not id or id ~= math.floor(id) then
      printLine(t("Usage:") .. " " .. l.USAGE)
      return
    end
    if not l.deleteBlockById(id) then
      printLine(string.format(t("No block #%d"), id))
      return
    end
  else
    printLine(t("Unknown command:") .. " " .. cmd .. " - " .. l.USAGE)
  end
end

--========================================
--        9. bootstrap
--========================================
---SavedVariables migration hook. ZO_SavedVars has ALREADY reset the table to the defaults when the
---stored version differs from SV_VERSION, so a future layout change must: read the raw table
---(_G[SV_NAME]["$AccountWide"]) BEFORE NewAccountWide, transform it here, then bump SV_VERSION.
---Never change the structure without a branch here (AGENTS.md: a structure change resets user data).
---@type fun(sv: acb.sv)
local function migrate(sv)
  -- version 1: initial layout. The SavedVariables NAME changed in 1.0.2 (esoui review: ACBSV was too
  -- short): the engine loads the old table from the same file if it still defines it (INFERRED, not
  -- verified in game) - copy its blocks once, when the new table is still empty. Only entries that
  -- pass validBlock (our exact structure) are imported, ids kept unique: a foreign addon's table of
  -- the same name, or a hand-edited entry, is skipped rather than erroring in applyBlock (owner).
  local legacy = rawget(_G, SV_NAME_LEGACY)
  if type(legacy) == "table" and type(legacy.blocks) == "table" and #sv.blocks == 0 then
    local seen = {}
    for _, b in ipairs(legacy.blocks) do
      if l.validBlock(b) and not seen[b.id] then
        seen[b.id] = true
        sv.blocks[#sv.blocks + 1] = b
      end
    end
  end
end

---@type fun(event: number, name: string)
local function onLoaded(_, name)
  if name ~= NAME then
    return
  end
  EVENT_MANAGER:UnregisterForEvent(NAME, EVENT_ADD_ON_LOADED)
  -- esoui review: callbacks and slash commands are registered from ADD_ON_LOADED, not at file scope
  LINK_HANDLER:RegisterCallback(LINK_HANDLER.LINK_CLICKED_EVENT, onLinkClicked)
  LINK_HANDLER:RegisterCallback(LINK_HANDLER.LINK_MOUSE_UP_EVENT, onLinkClicked)
  SLASH_COMMANDS["/acb"] = l.onSlash
  l.sv = ZO_SavedVars:NewAccountWide(SV_NAME, SV_VERSION, nil, defaults)
  migrate(l.sv)
  createContainer()
  registerSceneGating()
  l.rebuild()
  registerPanel()
  -- One chat line so users learn the command. Printed ONE FRAME after PLAYER_ACTIVATED, never in the
  -- event itself: the chat system creates its containers during its own PLAYER_ACTIVATED handler
  -- (SharedChatSystem:InitializeSharedEvents -> TryLoadingSettings) and the router drops a system
  -- message that arrives before they are registered (MEASURED 2026-12-06: the line never showed).
  -- LUIE does exactly this (ChatOutput:OnChatSystemPlayerActivatedDeferred -> zo_callLater(..., 0)).
  -- PLAYER_ACTIVATED fires after /reloadui, on a fresh client start and on every zone load alike;
  -- the flag keeps it to one line.
  EVENT_MANAGER:RegisterForEvent(NAME, EVENT_PLAYER_ACTIVATED, onPlayerActivated)
end

EVENT_MANAGER:RegisterForEvent(NAME, EVENT_ADD_ON_LOADED, onLoaded)
