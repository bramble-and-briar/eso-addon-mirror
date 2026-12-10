-- Bar: the progress bar. What it shows is a function of the scheduler's Work.Shown() alone: the first job that
-- has a label, its fraction and its phases. It is drawn along the top edge while no screen of the add-on's is up,
-- and on the screen's own bar while one is. Nothing sets the bar: it is drawn anew when the signal "work shown"
-- says the job, its fraction or its phase is another, and then only where the label, a colour or a width in pixels
-- differs from what is on the screen.
--
--   Bar.State(job, fraction)   shown, label, filled, colour: whether a bar shows, its words, how full it is from 0
--                              to 1 (nil for a job that gives no fraction: the label and an empty track), and the
--                              colour its fill takes now: the phase under way's (Work.Phase), else the bar's own
--   Bar.COLOURS                each colour a phase may name, as red, green, blue and alpha from 0 to 1: the
--                              shades of base/Colours (gold its deal colour, green its fine quality's), and BLUE,
--                              the bar's own for work of no phase
--   Bar.Screen(name)           a screen is up: name is its bar's control (a Track, a Fill and a Label inside);
--                              nil: no screen is up. The shell says so as its screen shows and hides
--
-- The phases. The fill runs from the left to how full the bar is, in the colour of the phase under way; each
-- phase that has ended lies over it, from where the phase before it ended to where it ended, in its own colour (a
-- texture of its own inside the bar's control, made the first time one is needed).
--
-- Within one job the fill never falls back; with no job no bar shows, however the job ended.
local GM = GuildMarket
local Signal = GM.Signal
local Colours = GM.Colours
local Work = GM.Work
local Controls = GM.Controls

local Bar = {}

-- The red, green, blue of a colour's markup ("|cRRGGBB"), and alpha 1.
local function Shade(markup)
  local hex = string.sub(markup, 3, 8)
  return { tonumber(string.sub(hex, 1, 2), 16) / 255, tonumber(string.sub(hex, 3, 4), 16) / 255,
    tonumber(string.sub(hex, 5, 6), 16) / 255, 1 }
end

local BLUE = { 0.23, 0.57, 1, 1 }
Bar.COLOURS = { [Work.GOLD] = Shade(Colours.DEAL), [Work.GREEN] = Shade(Colours.Quality("", 2)), BLUE = BLUE }

local EDGE = "GuildMarket_Edge"
local TRACK = { 0, 0, 0, 0.6 }
local OVER_LEVEL = 3            -- an ended phase lies over the fill (the fill's level is 2)

local screen = nil                      -- the name of the screen's bar while a screen is up
local bars = {}                         -- by name: its controls, and what is drawn on it now
local lastJob, lastFraction = nil, nil

function Bar.State(job, fraction)
  if not job then
    return false, nil, nil, nil
  end
  local filled = nil
  if type(fraction) == "number" then
    filled = math.max(0, math.min(1, fraction))
  end
  local phases = job.phases
  local colour = phases and phases[#phases] and phases[#phases].colour or nil
  return true, job.label, filled, colour
end

local function Paint(texture, colour)
  local rgba = Bar.COLOURS[colour] or BLUE
  texture:SetColor(rgba[1], rgba[2], rgba[3], rgba[4])
end

-- The bar's controls, coloured the first time it is used.
local function Parts(name)
  local bar = bars[name]
  if not bar then
    local control = Controls.Named(name)
    bar = { control = control, fill = control:GetNamedChild("Fill"), label = control:GetNamedChild("Label"),
      shown = false, text = nil, width = nil, colour = nil, over = {} }
    Paint(bar.fill, nil)
    control:GetNamedChild("Track"):SetColor(TRACK[1], TRACK[2], TRACK[3], TRACK[4])
    local back = control:GetNamedChild("Back")
    if back then
      back:SetColor(TRACK[1], TRACK[2], TRACK[3], TRACK[4])
    end
    bars[name] = bar
  end
  return bar
end

-- The texture of the i-th ended phase, made the first time it is needed.
local function Over(bar, i)
  local over = bar.over[i]
  if not over then
    local texture = CreateControl(bar.control:GetName() .. "Phase" .. i, bar.control, CT_TEXTURE)
    texture:SetDrawLevel(OVER_LEVEL)
    over = { texture = texture, left = nil, width = nil, colour = nil, hidden = true }
    texture:SetHidden(true)
    bar.over[i] = over
  end
  return over
end

-- Lays the i-th ended phase from `from` to `to` (fractions) over the fill, where any of it differs.
local function LayOver(bar, i, colour, left, width)
  local over = Over(bar, i)
  local texture = over.texture
  if over.left ~= left or over.width ~= width then
    texture:ClearAnchors()
    texture:SetAnchor(TOPLEFT, bar.control, TOPLEFT, left, 0)
    texture:SetDimensions(width, bar.fill:GetHeight())
    over.left, over.width = left, width
  end
  if over.colour ~= colour then
    Paint(texture, colour)
    over.colour = colour
  end
  if over.hidden then
    texture:SetHidden(false)
    over.hidden = false
  end
end

-- The ended phases of the job over the fill; the textures of none hidden.
local function DrawPhases(bar, phases, across, filled)
  local laid, from = 0, 0
  if phases then
    for i = 1, #phases - 1 do
      local to = math.min(phases[i].ends or 0, filled or 0)
      local left = math.floor(across * from + 0.5)
      local width = math.floor(across * to + 0.5) - left
      if width > 0 then
        laid = laid + 1
        LayOver(bar, laid, phases[i].colour, left, width)
      end
      from = math.max(from, to)
    end
  end
  for i = laid + 1, #bar.over do
    local over = bar.over[i]
    if not over.hidden then
      over.texture:SetHidden(true)
      over.hidden = true
    end
  end
end

local function Hide(name)
  local bar = bars[name]
  if bar and bar.shown then
    bar.control:SetHidden(true)
    bar.shown = false
  end
end

local function Draw(job, fraction)
  if job ~= nil and job == lastJob and fraction and lastFraction and fraction < lastFraction then
    fraction = lastFraction
  end
  lastJob, lastFraction = job, job and fraction or nil
  local shown, text, filled, colour = Bar.State(job, fraction)
  local name = screen or EDGE
  if name ~= EDGE then
    Hide(EDGE)
  end
  if not shown then
    Hide(name)
    return
  end
  local bar = Parts(name)
  local across = name == EDGE and Controls.Named("GuiRoot"):GetWidth() or bar.control:GetWidth()
  local width = math.floor(across * (filled or 0) + 0.5)
  if bar.text ~= text then
    bar.label:SetText(text or "")
    bar.text = text
  end
  if bar.width ~= width then
    bar.fill:SetWidth(width)
    bar.width = width
  end
  if bar.colour ~= colour then
    Paint(bar.fill, colour)
    bar.colour = colour
  end
  DrawPhases(bar, job.phases, across, filled)
  if not bar.shown then
    bar.control:SetHidden(false)
    bar.shown = true
  end
end

function Bar.Screen(name)
  if name ~= screen then
    Hide(screen or EDGE)
    screen = name
    Draw(Work.Shown())
  end
end

Signal.On("work shown", Draw)

GM.Bar = Bar
