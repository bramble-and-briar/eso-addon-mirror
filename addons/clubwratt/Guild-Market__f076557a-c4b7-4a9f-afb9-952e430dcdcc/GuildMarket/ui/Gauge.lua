-- Gauge: a figure out of a whole as a short bar with its words, at the right of the status band of the add-on's
-- screen (Screen.xml's Status: its Gauge, the Words on the band's first line and the Track under them on the
-- second). The fill runs from the left as far as the figure is of the whole, and is coloured along its length by
-- stops: a list of { figure, red, green, blue } rising from 0 to the whole, the colour at a figure between two stops
-- blended from theirs. So the fill is one gradient through every stop it passes, and it ends in the colour of the
-- figure. It is drawn when told (the band's lines are made: the page shows, or is asked again), never at a frame;
-- the engine draws each gradient.
--
--   Gauge.Draw(figure, whole, stops, words)   lays the fill and the words; with a nil figure the gauge is hidden
--   Gauge.Drawn() -> width, height, "hidden" or "shown", parts   the track's size, whether the gauge is hidden and how many
--                   parts of the fill show, as last drawn (for the band's log line)
--
-- A part of the fill is a texture from one stop to the next, or to the figure, its two ends coloured by the engine's
-- own horizontal gradient (TextureControl:SetGradientColors, ESOUIDocumentation.txt; the game's own status bars
-- are coloured the same way, libraries/zo_templates/statusbartemplates.lua:1-13). A part is made the first time a
-- figure reaches its stop, and hidden while the figure is short of it.
-- A drawing sets five things a part and makes nothing.
local GM = GuildMarket
local Controls = GM.Controls

local Gauge = {}

local NAME = "GuildMarket_ScreenStatusGauge"
local FILL_LEVEL = 2            -- the parts lie over the track, as the screen bar's fill does

local gauge = nil               -- its controls, found at its first drawing: control, words, track, parts by stop

local function Parts()
  if not gauge then
    local control = Controls.Named(NAME)
    gauge = { control = control, words = control:GetNamedChild("Words"), track = control:GetNamedChild("Track"),
      parts = {} }
  end
  return gauge
end

-- The colour at a figure, as red, green, blue: the one rule of the blend.
local function Colour(stops, figure)
  local i = 1
  while stops[i + 1] and stops[i + 1][1] < figure do
    i = i + 1
  end
  local a, b = stops[i], stops[i + 1] or stops[i]
  local t = b[1] > a[1] and math.max(0, math.min(1, (figure - a[1]) / (b[1] - a[1]))) or 0
  return a[2] + (b[2] - a[2]) * t, a[3] + (b[3] - a[3]) * t, a[4] + (b[4] - a[4]) * t
end

-- The part of the fill from the i-th stop, made the first time it is needed.
local function Part(g, i)
  local part = g.parts[i]
  if not part then
    part = CreateControl(NAME .. "Fill" .. i, g.control, CT_TEXTURE)
    part:SetDrawLevel(FILL_LEVEL)
    g.parts[i] = part
  end
  return part
end

function Gauge.Drawn()
  if not gauge then
    return 0, 0, true, 0
  end
  local shown = 0
  for i = 1, #gauge.parts do
    shown = shown + (gauge.parts[i]:IsHidden() and 0 or 1)
  end
  return gauge.track:GetWidth(), gauge.track:GetHeight(), gauge.control:IsHidden() and "hidden" or "shown", shown
end

function Gauge.Draw(figure, whole, stops, words)
  local g = Parts()
  g.control:SetHidden(figure == nil)
  if figure == nil then
    return
  end
  g.words:SetText(words)
  local width, height = g.track:GetWidth(), g.track:GetHeight()
  local upto = math.max(0, math.min(figure, whole))
  for i = 1, #stops - 1 do
    local from, to = stops[i][1], math.min(stops[i + 1][1], upto)
    if to > from then
      local part = Part(g, i)
      part:ClearAnchors()
      part:SetAnchor(TOPLEFT, g.track, TOPLEFT, width * from / whole, 0)
      part:SetDimensions(width * (to - from) / whole, height)
      local r, gr, b = Colour(stops, from)
      local r2, g2, b2 = Colour(stops, to)
      part:SetGradientColors(ORIENTATION_HORIZONTAL, r, gr, b, 1, r2, g2, b2, 1)
      part:SetHidden(false)
    elseif g.parts[i] then
      g.parts[i]:SetHidden(true)
    end
  end
end

GM.Gauge = Gauge
