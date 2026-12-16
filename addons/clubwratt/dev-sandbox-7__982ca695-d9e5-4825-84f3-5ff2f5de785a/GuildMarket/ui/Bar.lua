-- Bar: what work shows. It is a function of the scheduler's Work.Shown() alone: the first job that has a label,
-- and its fraction. Two views of it, never both: while a screen of the add-on's is up, the screen's own
-- bar (its label, its fill); while none is, the work widget at the top right (Screen.xml's
-- GuildMarket_Work: a thin blue ring, and the label in a few words, no backdrop), where the setting lets it and
-- only while the world shows (Scenes.World: hud or hudui on show; any menu or other page of the game's hides it).
-- Nothing sets either: they are drawn anew when the signal "work shown" says the job or its fraction is another,
-- and as a scene of the world changes, and then only where the label, a width in pixels or the ring's frame differs
-- from what is on the screen; the widget's words are worked out only when the label changes.
--
--   Bar.State(job, fraction)   shown, label, filled: whether a bar shows, its words, and how full it is from 0 to 1
--                              (nil for a job that gives no fraction: the label and an empty track)
--   Bar.COLOURS                each colour a scan's picture names (Work.GREEN, Work.GOLD, Work.PURPLE), as red,
--                              green, blue and alpha from 0 to 1: the shades of base/Colours (green its fine
--                              quality's; gold the deal's, the bar's gold before 1.0.20, which a scan's picture is
--                              drawn in past the days no scan had covered; purple its epic quality's, the Shopping
--                              List's mark), and BLUE, the bar's own, its fill's
--   Bar.Screen(name)           a screen is up: name is its bar's control (a Track, a Fill and a Label inside);
--                              nil: no screen is up. The shell says so as its screen shows and hides
--   Bar.Outside(on)            whether work shows on the widget while no screen is up (true until told): the
--                              setting's, told by the settings page as the facts open and as he turns it
--
-- The fill runs from the left to how full the bar is, in the bar's blue.
--
-- The widget's words (WORDS): the label as the first rule that matches it words it, else the label up to its first
-- colon, else the label whole. Its ring (James, 2026-12-12: "a blue circle line similar to the pvp ua boss timer, a
-- circular progress indicator") is three textures of the add-on's own white art (tools/ring): the Track, the
-- sheet's last frame, the whole ring in BLUE at TRACK_ALPHA; over it, for work that gives its share, the Fill, the
-- frame of the sheet (COLS x COLS frames, frame n the arc n / FRAMES of the way round, clockwise from the top) for
-- the share rounded up, no frame for none, its coords set only when the frame changes; for work that gives none,
-- the Turn, a quarter arc turned by the game's LoadIconAnimation (libraries/zo_templates/windowtemplates.xml:22: one
-- turn in 1.5 s, looping), played while it shows and stopped as it hides, as the game's own loading icon is
-- (windowtemplates.lua:244-260): the engine turns it, nothing of the add-on's runs a frame for it. One "ui U10:" line
-- each time a scene other than the world's hides it, naming it.
--
-- A scan's picture (job.picture: capture/ScanBar says what it holds) is drawn by ui/ScanPicture over the whole bar:
-- one bar of slices, green then gold, whose own height swells where listings likely sold; dark green where no scan
-- had covered; the work behind the scan's under it; tabs under it for what went otherwise, and in purple, over them,
-- where its pages showed a listing of a Shopping List item; the target block over it.
-- The fill above is not drawn under a picture.
--
-- Within one job the fill never falls back; with no job nothing shows, however the job ended. Work that waits for
-- combat's end (Work.WAITING) is said on a screen's own bar alone, never on the widget over the fight.
local GM = GuildMarket
local Switches = GM.Parts
local Signal = GM.Signal
local Colours = GM.Colours
local Work = GM.Work
local Controls = GM.Controls
local Log = GM.Log
local Scenes = GM.Scenes
local ScanPicture = GM.ScanPicture

local Bar = {}

local Shade = ScanPicture.Shade
local BLUE = { 0.23, 0.57, 1, 1 }
Bar.COLOURS = { [Work.GOLD] = Shade(Colours.DEAL), [Work.GREEN] = Shade(Colours.Quality("", 2)),
  [Work.PURPLE] = Shade(Colours.Quality("", 4)), BLUE = BLUE }

local TRACK = { 0, 0, 0, 0.6 }
local WIDGET, SPIN = "GuildMarket_Work", "LoadIconAnimation"
local COLS = 8                  -- the ring's sheet (art/ring.dds): COLS x COLS frames
local FRAMES = COLS * COLS
local TRACK_ALPHA = 0.35        -- the whole ring, faint, under the part drawn full
local TURNING = -1              -- the ring's frame for work that gives no share: the quarter arc turning
-- The widget's words for a label the add-on writes (capture's and the features' own words, kept whole on the
-- screen's bar): a pattern over the whole label, and its few words with the pattern's captures.
local WORDS = {
  { "^Scanning: to ([^,;]+).*", "Scanning: to %1" },
  { "^Scanning: page (%S+).*", "Scanning: page %1" },
  { "^Scan stopped.*", "Scan stopped" },
  { "^Guild sales: .*", "Reading guild sales" },
  { "^Deriving prices$", "Pricing" },
  { "^Paused: add%-on memory .*", "Paused: memory nearly full" },
}

local screen = nil                      -- the name of the screen's bar while a screen is up
local outside = true                    -- Bar.Outside
local bars = {}                         -- by name: its controls, and what is drawn on it now
local widget = nil                      -- its controls and timeline, what it says and draws, whether it shows
local lastJob, lastFraction = nil, nil

function Bar.State(job, fraction)
  if not job then
    return false, nil, nil, nil
  end
  local filled = nil
  if type(fraction) == "number" then
    filled = math.max(0, math.min(1, fraction))
  end
  return true, job.label, filled
end

local function Paint(texture)
  texture:SetColor(BLUE[1], BLUE[2], BLUE[3], BLUE[4])
end

-- The bar's controls, coloured the first time it is used.
local function Parts(name)
  local bar = bars[name]
  if not bar then
    local control = Controls.Named(name)
    bar = { control = control, fill = control:GetNamedChild("Fill"), label = control:GetNamedChild("Label"),
      shown = false, text = nil, width = nil, pictured = false, job = nil,
      picture = ScanPicture.New(control, Bar.COLOURS) }
    Paint(bar.fill)
    control:GetNamedChild("Track"):SetColor(TRACK[1], TRACK[2], TRACK[3], TRACK[4])
    bars[name] = bar
  end
  return bar
end

local function Hide(name)
  local bar = bars[name]
  if bar and bar.shown then
    bar.control:SetHidden(true)
    bar.shown = false
    ScanPicture.Stop(bar.picture)
  end
end

-- The widget's few words for a label (WORDS, above).
local function Words(label)
  for i = 1, #WORDS do
    local words, n = string.gsub(label, WORDS[i][1], WORDS[i][2], 1)
    if n > 0 then
      return words
    end
  end
  return string.match(label, "^(.-):") or label
end

-- away: a scene not the world's hides it (one line names the scene, once a hiding).
local function HideWidget(away)
  if widget and widget.shown then
    widget.control:SetHidden(true)
    widget.spin:Stop()
    widget.shown = false
    if away then
      Log.Add("ui U10", "the work widget hides for %s", Scenes.Next() or Scenes.Current() or "no scene")
    end
  end
end

-- The widget's controls, its ring tinted, and its timeline; made the first time it shows.
local function MakeWidget()
  local control = Controls.Named(WIDGET)
  local track, turn = control:GetNamedChild("Track"), control:GetNamedChild("Turn")
  widget = { control = control, text = control:GetNamedChild("Label"), fill = control:GetNamedChild("Fill"),
    turn = turn, label = nil, words = nil, shown = false, step = 0,
    spin = GetAnimationManager():CreateTimelineFromVirtual(SPIN, turn) }
  track:SetTextureCoords(1 - 1 / COLS, 1, 1 - 1 / COLS, 1)
  track:SetColor(BLUE[1], BLUE[2], BLUE[3], TRACK_ALPHA)
  Paint(widget.fill)
  Paint(turn)
end

-- The ring for the share filled (nil: none given), where its frame differs from the one drawn.
local function DrawRing(filled)
  local step = filled and math.min(FRAMES, math.ceil(filled * FRAMES)) or TURNING
  local was = widget.step
  if step == was then
    return
  end
  widget.step = step
  if step > 0 then
    local col, line = (step - 1) % COLS, math.floor((step - 1) / COLS)
    widget.fill:SetTextureCoords(col / COLS, (col + 1) / COLS, line / COLS, (line + 1) / COLS)
  end
  if (step > 0) ~= (was > 0) then
    widget.fill:SetHidden(step <= 0)
  end
  if step == TURNING then
    widget.turn:SetHidden(false)
    if widget.shown then
      widget.spin:PlayForward()
    end
  elseif was == TURNING then
    widget.turn:SetHidden(true)
    widget.spin:Stop()
  end
end

-- The widget saying the label, its ring as the share filled stands; made the first time it shows.
local function ShowWidget(label, filled)
  if not widget then
    MakeWidget()
  end
  if widget.label ~= label then
    widget.label = label
    local words = Words(label)
    if widget.words ~= words then
      widget.text:SetText(words)
      widget.words = words
    end
  end
  DrawRing(filled)
  if not widget.shown then
    widget.control:SetHidden(false)
    if widget.step == TURNING then
      widget.spin:PlayForward()
    end
    widget.shown = true
  end
end

-- The screen's bar drawn as the job and its fraction stand.
local function DrawBar(name, job, filled, text)
  local bar = Parts(name)
  local across = bar.control:GetWidth()
  local picture = job.picture
  local width = picture and 0 or math.floor(across * (filled or 0) + 0.5)
  if bar.text ~= text then
    bar.label:SetText(text or "")
    bar.text = text
  end
  if bar.width ~= width then
    bar.fill:SetWidth(width)
    bar.width = width
  end
  if picture then
    ScanPicture.Draw(bar.picture, picture, across, filled, not bar.shown or bar.job ~= job)
  elseif bar.pictured then
    ScanPicture.Clear(bar.picture)
  end
  bar.pictured, bar.job = picture ~= nil, job
  if not bar.shown then
    bar.control:SetHidden(false)
    bar.shown = true
  end
end

local function Draw(job, fraction)
  if job == Work.WAITING and not screen then
    job, fraction = nil, nil    -- (over a fight nothing is said: the wait shows on the add-on's own screen)
  end
  if job ~= nil and job == lastJob and fraction and lastFraction and fraction < lastFraction then
    fraction = lastFraction
  end
  lastJob, lastFraction = job, job and fraction or nil
  local shown, text, filled = Bar.State(job, fraction)
  if screen then
    HideWidget()
    if shown then
      DrawBar(screen, job, filled, text)
    else
      Hide(screen)
    end
  elseif not (shown and outside and Switches.scenes) then
    HideWidget(false)
  elseif Scenes.World() then
    ShowWidget(text, filled)
  else
    HideWidget(true)
  end
end

function Bar.Screen(name)
  if name ~= screen then
    if screen then
      Hide(screen)
    end
    screen = name
    Draw(Work.Shown())
  end
end

function Bar.Outside(on)
  if on ~= outside then
    outside = on
    Draw(Work.Shown())
  end
end

Signal.On("work shown", Draw)

-- The scenes of the world (Scenes.World): the widget drawn anew at each change of either.
local function Redraw()
  Draw(Work.Shown())
end
Signal.On(Switches.DECIDED, function()      -- (the parts decided at the load: game/Parts)
  if Switches.scenes then
    Scenes.Watch("hud", "the work widget", Redraw)
    Scenes.Watch("hudui", "the work widget", Redraw)
  end
end)

GM.Bar = Bar
