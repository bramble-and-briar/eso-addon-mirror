-- ScanPicture: a scan's picture on the screen's bar (job.picture: capture/ScanBar says what it holds), drawn for
-- ui/Bar, which hands it the bar's control and palette and calls it as the bar draws.
--
--   ScanPicture.New(control, colours) -> drawn  what a bar draws of a picture, made once a bar: nothing yet
--   ScanPicture.Draw(drawn, picture, across, filled, now)
--                              the picture over the bar `across` pixels wide, its slices as far as `filled` (the one
--                              fraction the widget's ring shows); `now`: laid at once (the bar shown anew, a new job)
--   ScanPicture.Clear(drawn)   the bar shows work with no picture: every texture hidden, nothing playing
--   ScanPicture.Stop(drawn)    the bar hides: nothing playing
--   ScanPicture.Shade(markup)  the red, green, blue of a colour's markup ("|cRRGGBB") and alpha 1, as a texture takes it
--
-- The bar is one bar, its own thickness the waveform (James, 2026-12-16: "the main bar is actually drawing a
-- waveform, pretty much, an audio waveform. It's a single bar that, at certain places, is taller and, at certain
-- places, is shorter, and it's got to be a gradual increase or decrease"). Its axis is listing age, from the bar's
-- left end to its right end. In layers, back to front:
--   the unseen     the days no scan of the trader had covered as the bar opened, in the bar's green at UNSEEN_ALPHA:
--                  dark green where the slices have yet to go, a texture a run of such days; the rest the plain track
--   the under-fill other work with a fraction (Work.Behind: "Deriving prices", a guild's history read, a reading) from
--                  the bar's left to its fraction, the bar's height, in the bar's blue at full strength (James: "it
--                  should be full strength, like the regular strength"), seen right of the slices
--   the slices     the scan's own fill, below
--   the marks      under the bar, what went otherwise
--   the list's     under the bar, over the marks: where the pages showed a listing of a Shopping List item
--   the target     over everything
-- The slices: the axis in slices LEAST_PX wide, edge to edge from its start, shown as far as the fraction reaches
-- (the last one shown as wide as is left to it). Each stands on the bar's bottom edge (GROWS) in the bar's green
-- where its middle's age lies in an unseen day or the stretch since the trader's newest scan (picture.fresh) and it
-- holds no hour of age a read had covered (picture.covered: the hours a going can stand at, by the slice that holds
-- each hour, as the goings are counted), else the bar's gold (Bar.COLOURS[Work.GOLD], the shade the bar had before
-- 1.0.20). A green slice is the bar's height: nothing can have been seen to sell there (James, 2026-12-16: "the green
-- part where it's scanning new listings should always be flat"). A gold slice's height is the bar's own plus its
-- swell: where listings likely sold at its ages (picture.sold, counted by slice), the bar's height times its count
-- over the most of any slice (SWELL bars at the most), at least STEP_PX; then no gold slice stands more than STEP_PX
-- under its neighbour (a pass each way), so a peak reads as a swell, and a swell meets the green with a step; nowhere
-- sold and no rise near, the plain bar. No slice is ever shorter than the bar (James, 2026-12-16: "It should
-- only ever expand, or the bar comes back down to its regular height").
-- It moves by the engine: one timeline a bar, made once, a size animation a slice inserted as its texture is made (as
-- the game's particle system inserts an animation a particle into one timeline and moves its start,
-- libraries/zo_particles/zo_particlesystem.lua:436-440; the announcement's icons each begun at their own offset,
-- ingame/centerscreenannounce/centerscreenannounce.lua:796; a size animation as libraries/globals/globalvars.lua:56
-- CreateSimpleAnimation makes one). As a page lands, over its time (picture.ms): the slices from the edge the engine
-- had drawn to the new depth come into sight in order, each its share of the time, begun (SetAnimationOffset) as the
-- edge reaches it, its width from nothing at the bar's height to its own width and height (so a swell rises from the
-- bar's height, and a slice never grows from nothing in height); a slice in sight whose height changed (a larger most
-- came, or a neighbour's swell reached it) glides there over the whole time. A slice whose size stays has its start
-- and end at that size, so a play moves nothing. Laid at once where picture.ms is 0 (a take-up begun, finishing) and
-- as the bar shows anew. Nothing of the add-on's runs a frame for it.
-- The marks of what went otherwise (picture.gone): the axis in slots a mark wide (as wide as the bar is high) and
-- LEAST_PX apart, the hours of age in one slot one mark, dim (Colours.DIM), hanging from the bar's bottom edge, each
-- a tab the bar's height whatever its count (James: "make the white tabs twice as tall, so they should hang off a
-- little bit lower below the bar"). The list's marks (picture.listed): in the same slots, of the same size and
-- hanging from the same edge, a slot a tab whatever its count, in the Shopping List's purple (Bar.COLOURS[Work.PURPLE],
-- its mark's on names), drawn over the dim tabs, so a slot that holds both reads purple and the dim tab stays laid
-- under it (James, 2026-12-16: "show a purple tab on the bottom, but it takes precedence over the white one").
-- The target (picture.target): a block as high as the bar and a mark wide, in the
-- bar's blue, centred on its age; none where the target is off (0).
-- Each texture is made the first time it is needed and kept for the session, and set only where its place, size or
-- colour differs from what is drawn; the picture is laid again only where it changed (picture.changes), the fraction
-- moved or the bar shows anew, and the under-fill alone where only the work behind moved. The drawing tells the
-- picture how many slices hold a sale and the most in one (picture.slices, picture.most: scan S09 says them).
local GM = GuildMarket
local Clock = GM.Clock
local Colours = GM.Colours
local Work = GM.Work

local ScanPicture = {}

function ScanPicture.Shade(markup)
  local hex = string.sub(markup, 3, 8)
  return { tonumber(string.sub(hex, 1, 2), 16) / 255, tonumber(string.sub(hex, 3, 4), 16) / 255,
    tonumber(string.sub(hex, 5, 6), 16) / 255, 1 }
end

-- A picture's layers, back to front, over the track (0); ui/Bar's plain fill is 3 (Screen.xml).
local UNSEEN_LEVEL, BEHIND_LEVEL, SLICE_LEVEL, GONE_LEVEL, LISTED_LEVEL, TARGET_LEVEL = 1, 2, 3, 5, 6, 7
local LEAST_PX = 2              -- the least that reads on a 1080 screen (pages-bar-design 4.4): a slice's width, the
                                -- gap between two marks
local STEP_PX = 1               -- the outline's finest step, the screen's own pixel: the least swell where anything
                                -- sold, and the most a slice stands under its neighbour
local SWELL = 1                 -- the most a slice swells above the bar, in the bar's own heights: twice the bar in all,
                                -- 1.0.24's tallest column (James: "use whatever the maximum range is currently")
local GROWS = BOTTOMLEFT        -- the point a slice stands on, its own and the bar's: the bottom edge, so it swells
                                -- upward and the bar's bottom edge stays one line over the marks (LEFT: both ways)
local UNSEEN_ALPHA = 0.35       -- the days no scan had covered: the bar's green, faint over the track (1.0.20's)
local GONE = ScanPicture.Shade("|c" .. Colours.DIM)   -- a gone otherwise mark
local sliceSold, swell, green, slotCount = {}, {}, {}, {}  -- by slice and by slot, filled in place at each drawing

function ScanPicture.New(control, colours)
  return { control = control, colours = colours, unseen = {}, behind = {}, slices = {}, gone = {}, listed = {},
    marker = {},
    wave = nil, made = 0, shown = 0, playing = false, startMs = 0, changes = nil, filled = nil }
end

-- The i-th texture of a list, made the first time it is needed.
local function Part(drawn, list, i, name, level)
  local part = list[i]
  if not part then
    local texture = CreateControl(drawn.control:GetName() .. name .. i, drawn.control, CT_TEXTURE)
    texture:SetDrawLevel(level)
    texture:SetHidden(true)
    part = { texture = texture, point = nil, left = nil, top = nil, width = nil, height = nil, shade = nil, alpha = nil,
      hidden = true }
    list[i] = part
  end
  return part
end

local function Hide(part)
  if not part.hidden then
    part.texture:SetHidden(true)
    part.hidden = true
  end
end

-- Shows a part with its `point` at `left`, `top` from the bar's same point, so wide and high, in a shade at an alpha,
-- setting only what differs.
local function Place(drawn, part, left, top, width, height, shade, alpha, point)
  local texture = part.texture
  if part.left ~= left or part.top ~= top or part.point ~= point then
    texture:ClearAnchors()
    texture:SetAnchor(point, drawn.control, point, left, top)
    part.point, part.left, part.top = point, left, top
  end
  if part.width ~= width or part.height ~= height then
    texture:SetDimensions(width, height)
    part.width, part.height = width, height
  end
  if part.shade ~= shade or part.alpha ~= alpha then
    texture:SetColor(shade[1], shade[2], shade[3], alpha)
    part.shade, part.alpha = shade, alpha
  end
  if part.hidden then
    texture:SetHidden(false)
    part.hidden = false
  end
end

-- Place from the bar's top left; hidden where it has no width.
local function Lay(drawn, part, left, top, width, height, shade, alpha)
  if width <= 0 then
    Hide(part)
  else
    Place(drawn, part, left, top, width, height, shade, alpha, TOPLEFT)
  end
end

local function HideAll(list, from)
  for i = from, #list do
    Hide(list[i])
  end
end

-- The days no scan had covered, dark green: a texture a run of such days, over the axis `span` pixels.
local function DrawUnseen(drawn, picture, span, high)
  local days, unseen, green = picture.days, picture.unseen, drawn.colours[Work.GREEN]
  local runs, day = 0, 1
  while day <= days do
    if unseen[day] then
      local last = day
      while last < days and unseen[last + 1] do
        last = last + 1
      end
      local x0 = math.floor(span * (day - 1) / days + 0.5)
      runs = runs + 1
      Lay(drawn, Part(drawn, drawn.unseen, runs, "Unseen", UNSEEN_LEVEL), x0, 0,
        math.floor(span * last / days + 0.5) - x0, high, green, UNSEEN_ALPHA)
      day = last
    end
    day = day + 1
  end
  -- (the stretch since the trader's newest scan, where its first day is not unseen as a whole: dark green too)
  local fresh = unseen[1] and 0 or math.floor(span * math.min(1, (picture.fresh or 0) / picture.span) + 0.5)
  if fresh > 0 then
    runs = runs + 1
    Lay(drawn, Part(drawn, drawn.unseen, runs, "Unseen", UNSEEN_LEVEL), 0, 0, fresh, high, green, UNSEEN_ALPHA)
  end
  HideAll(drawn.unseen, runs + 1)
end

-- Counts by hour of age (`counts`, picture.hours of them) as tabs hanging from the bar's bottom edge, a slot a tab,
-- over the axis `across` px: the textures of `list`, made as `name` at `level`, in `shade`.
local function DrawTabs(drawn, list, name, level, counts, hours, shade, across, high)
  local slot = high + LEAST_PX
  local slots = math.floor(across / slot) + 1
  for s = 1, slots do
    slotCount[s] = 0
  end
  for h = 1, hours do
    if counts[h] > 0 then
      local s = math.floor(across * (h - 0.5) / hours / slot) + 1
      slotCount[s] = slotCount[s] + counts[h]
    end
  end
  local down = 0
  for s = 1, slots do
    if slotCount[s] > 0 then
      down = down + 1
      local x = math.min(across - high, (s - 1) * slot)
      Lay(drawn, Part(drawn, list, down, name, level), x, high, high, high, shade, 1)
    end
  end
  HideAll(list, down + 1)
end

-- The slice of the axis's `count`, `axis` pixels, that holds hour `h` of `hours`: a going's, a covered hour's.
local function SliceOf(h, hours, count, axis)
  return math.min(count, math.floor(axis * (h - 0.5) / hours / LEAST_PX) + 1)
end

-- Each slice's colour (above): green where its middle's age lies in an unseen day or the stretch since the newest
-- scan and it holds no hour a read had covered (picture.covered).
local function Greens(picture, count, axis)
  local unseen, days, hours, covered = picture.unseen, picture.days, picture.hours, picture.covered
  for k = 1, count do
    local middle = math.min(1, (k - 0.5) * LEAST_PX / axis)   -- (the slice's middle, as a share of the axis)
    green[k] = unseen[math.min(days, math.floor(days * middle) + 1)] or middle * picture.span < (picture.fresh or 0)
  end
  for h = 1, hours do
    if covered[h] then
      green[SliceOf(h, hours, count, axis)] = false
    end
  end
end

-- The listings likely sold summed by slice over the axis's `count` slices, `axis` pixels; and each slice's swell
-- (above), `most` pixels at the most, none on a green slice. Gives how many slices hold a sale and the most in one.
local function Swells(picture, count, axis, most)
  local hours, sold = picture.hours, picture.sold
  Greens(picture, count, axis)
  for k = 1, count do
    sliceSold[k] = 0
  end
  for h = 1, hours do
    if sold[h] > 0 then
      local k = SliceOf(h, hours, count, axis)
      sliceSold[k] = sliceSold[k] + sold[h]
    end
  end
  local top, holding = 0, 0
  for k = 1, count do
    top = math.max(top, sliceSold[k])
    holding = holding + (sliceSold[k] > 0 and 1 or 0)
  end
  for k = 1, count do
    swell[k] = sliceSold[k] > 0 and not green[k] and math.max(STEP_PX, math.floor(most * sliceSold[k] / top + 0.5)) or 0
  end
  -- (a swell's side falls inside the gold: a green slice keeps the bar's height, so a swell meets it with a step)
  for k = 2, count do
    swell[k] = green[k] and 0 or math.max(swell[k], swell[k - 1] - STEP_PX)
  end
  for k = count - 1, 1, -1 do
    swell[k] = green[k] and 0 or math.max(swell[k], swell[k + 1] - STEP_PX)
  end
  return holding, top
end

-- The k-th slice: its texture and its size animation in the bar's timeline, made the first time it is needed.
local function Slice(drawn, k)
  local slice = drawn.slices[k]
  if not slice then
    slice = Part(drawn, drawn.slices, k, "Slice", SLICE_LEVEL)
    if not drawn.wave then
      drawn.wave = GetAnimationManager():CreateTimeline()
    end
    slice.size = drawn.wave:InsertAnimation(ANIMATION_SIZE, slice.texture, 0)
    slice.fw, slice.tw, slice.fh, slice.th, slice.offset, slice.ms = nil, nil, nil, nil, 0, 0
    drawn.made = k
  end
  return slice
end

-- How far a slice's animation has run at `at`, 0 to 1: all of it where nothing plays.
local function Run(drawn, slice, at)
  if not drawn.playing or slice.ms <= 0 then
    return 1
  end
  return math.max(0, math.min(1, (at - drawn.startMs - slice.offset) / slice.ms))
end

-- Asks a slice's animation for these sizes, `offset` after the play begins, over `ms`; only what differs.
local function Ask(drawn, slice, fw, tw, fh, th, offset, ms)
  if slice.fw ~= fw or slice.tw ~= tw then
    slice.size:SetStartAndEndWidth(fw, tw)
    slice.fw, slice.tw = fw, tw
  end
  if slice.fh ~= fh or slice.th ~= th then
    slice.size:SetStartAndEndHeight(fh, th)
    slice.fh, slice.th = fh, th
  end
  if slice.offset ~= offset then
    drawn.wave:SetAnimationOffset(slice.size, offset)
    slice.offset = offset
  end
  if slice.ms ~= ms then
    slice.size:SetDuration(ms)
    slice.ms = ms
  end
end

-- The slices as far as `filled`, the bar `high`: laid at once where `ms` is 0, else run by the engine over `ms`
-- (above).
local function DrawSlices(drawn, picture, across, filled, high, ms, at)
  local count = math.ceil(across / LEAST_PX)
  picture.slices, picture.most = Swells(picture, count, across, high * SWELL)
  local reach = math.floor(across * (filled or 0) + 0.5)   -- (the depth's pixel: the last slice ends there)
  local shown = math.min(count, math.ceil(reach / LEAST_PX))
  local inSight = math.min(drawn.shown, shown)   -- (the slices the engine has drawn whole: the edge it reached)
  while inSight > 0 and Run(drawn, drawn.slices[inSight], at) < 1 do
    inSight = inSight - 1
  end
  if drawn.wave then
    drawn.wave:Stop()
  end
  local colours, played = drawn.colours, false
  for k = 1, math.max(shown, drawn.made) do
    if k > shown then
      if drawn.slices[k] then
        Hide(drawn.slices[k])
      end
    else
      local slice = Slice(drawn, k)
      local x = (k - 1) * LEAST_PX
      local width, height = math.min(LEAST_PX, reach - x), high + swell[k]
      local shade = green[k] and colours[Work.GREEN] or colours[Work.GOLD]
      local standing = slice.fh and math.floor(slice.fh + (slice.th - slice.fh) * Run(drawn, slice, at) + 0.5)
      if ms <= 0 or (k <= inSight and standing == height) then
        Ask(drawn, slice, width, width, height, height, 0, slice.ms)   -- (a play moves it nowhere)
        Place(drawn, slice, x, 0, width, height, shade, 1, GROWS)
      elseif k > inSight then
        -- (into sight as the edge reaches it, its share of the time: its width from nothing, at the bar's height)
        local offset = math.floor(ms * (k - inSight - 1) / (shown - inSight))
        Ask(drawn, slice, 0, width, high, height, offset,
          math.max(1, math.floor(ms * (k - inSight) / (shown - inSight)) - offset))
        Place(drawn, slice, x, 0, 0, high, shade, 1, GROWS)
        slice.width, slice.height, played = nil, nil, true             -- (the engine's size from now)
      else
        Ask(drawn, slice, width, width, standing, height, 0, ms)        -- (in sight: it glides from where it stands)
        Place(drawn, slice, x, 0, width, standing, shade, 1, GROWS)
        slice.width, slice.height, played = nil, nil, true
      end
    end
  end
  drawn.shown, drawn.playing, drawn.startMs = shown, played, at
  if played then
    drawn.wave:PlayFromStart()
  end
end

-- The work behind the scan's (Work.Behind) as the under-fill, where its width changes.
local function DrawBehind(drawn, across, high)
  local _, fraction = Work.Behind()
  local width = fraction and math.floor(across * math.max(0, math.min(1, fraction)) + 0.5) or 0
  local blue = drawn.colours.BLUE
  Lay(drawn, Part(drawn, drawn.behind, 1, "Behind", BEHIND_LEVEL), 0, 0, width, high, blue, blue[4])
end

function ScanPicture.Draw(drawn, picture, across, filled, now)
  local high = drawn.control:GetHeight()
  DrawBehind(drawn, across, high)
  if not now and drawn.changes == picture.changes and drawn.filled == filled then
    return                      -- (only the work behind moved)
  end
  drawn.changes, drawn.filled = picture.changes, filled
  DrawUnseen(drawn, picture, across, high)
  DrawSlices(drawn, picture, across, filled, high, now and 0 or picture.ms, Clock.Ms())
  DrawTabs(drawn, drawn.gone, "Gone", GONE_LEVEL, picture.gone, picture.hours, GONE, across, high)
  DrawTabs(drawn, drawn.listed, "Listed", LISTED_LEVEL, picture.listed, picture.hours, drawn.colours[Work.PURPLE],
    across, high)
  local x = math.floor(across * math.min(1, picture.target / picture.span) - high / 2 + 0.5)
  Lay(drawn, Part(drawn, drawn.marker, 1, "Target", TARGET_LEVEL), math.max(0, math.min(across - high, x)), 0,
    picture.target > 0 and high or 0, high, drawn.colours.BLUE, 1)     -- (no width, hidden: the target off)
end

function ScanPicture.Stop(drawn)
  if drawn.wave then
    drawn.wave:Stop()
  end
  drawn.playing = false
end

function ScanPicture.Clear(drawn)
  ScanPicture.Stop(drawn)
  drawn.shown, drawn.changes = 0, nil
  HideAll(drawn.unseen, 1)
  HideAll(drawn.behind, 1)
  HideAll(drawn.slices, 1)
  HideAll(drawn.gone, 1)
  HideAll(drawn.listed, 1)
  HideAll(drawn.marker, 1)
end

GM.ScanPicture = ScanPicture
