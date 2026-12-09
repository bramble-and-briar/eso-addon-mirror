-- Bar: the progress bar. What it shows is a function of the scheduler's Work.Shown() alone: the first job that
-- has a label, and its fraction. It is drawn along the top edge while no screen of the add-on's is up, and on
-- the screen's own bar while one is. Nothing sets the bar: it is drawn anew when the signal "work shown" says
-- the job or its fraction is another, and then only where the label or the fill's width in pixels differs from
-- what is on the screen.
--
--   Bar.State(job, fraction)   shown, label, filled: whether a bar shows, its words, and how full it is from 0
--                              to 1 (nil for a job that gives no fraction: the label and an empty track)
--   Bar.Screen(name)           a screen is up: name is its bar's control (a Track, a Fill and a Label inside);
--                              nil: no screen is up. The shell says so as its screen shows and hides
--
-- Within one job the fill never falls back; with no job no bar shows, however the job ended.
local GM = GuildMarket
local Signal = GM.Signal
local Work = GM.Work
local Controls = GM.Controls

local Bar = {}

local EDGE = "GuildMarket_Edge"
local FILL = { 0.23, 0.57, 1, 1 }       -- blue
local TRACK = { 0, 0, 0, 0.6 }

local screen = nil                      -- the name of the screen's bar while a screen is up
local bars = {}                         -- by name: its controls, and what is drawn on it now
local lastJob, lastFraction = nil, nil

function Bar.State(job, fraction)
  if not job then
    return false, nil, nil
  end
  local filled = nil
  if type(fraction) == "number" then
    filled = math.max(0, math.min(1, fraction))
  end
  return true, job.label, filled
end

-- The bar's controls, coloured the first time it is used.
local function Parts(name)
  local bar = bars[name]
  if not bar then
    local control = Controls.Named(name)
    bar = { control = control, fill = control:GetNamedChild("Fill"), label = control:GetNamedChild("Label"),
      shown = false, text = nil, width = nil }
    bar.fill:SetColor(FILL[1], FILL[2], FILL[3], FILL[4])
    control:GetNamedChild("Track"):SetColor(TRACK[1], TRACK[2], TRACK[3], TRACK[4])
    local back = control:GetNamedChild("Back")
    if back then
      back:SetColor(TRACK[1], TRACK[2], TRACK[3], TRACK[4])
    end
    bars[name] = bar
  end
  return bar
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
  local shown, text, filled = Bar.State(job, fraction)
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
