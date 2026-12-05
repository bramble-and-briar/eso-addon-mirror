-- The Position tab: where the window is, and what it's attached to.

local DT = DebuffTracker
local UI = DT.UI
local W = UI.W
local U = DT.Util
local C = DT.Const
local S = DT.Schema
local P = DT.Profiles
local D_NO_WINDOW = DT.Displays.NO_WINDOW
local L = DT.L
local WM = WINDOW_MANAGER
local TP = UI.TrackerPage
local T, TR, DS, TriggerIndex = TP.T, TP.TR, TP.DS, TP.TriggerIndex

local function BuildPositionTab(panel, w)
    local function PS() return T().position end
    local function heads() return DS().type == "heads" end
    local function notHeads() return not D_NO_WINDOW[DS().type] end
    panel:Add(W.Section(panel.content, w, L("Position")))
    panel:Add(W.Note(panel.content, w, L("Above-heads trackers follow your allies on screen, so there is nothing to place. Height above the head is in Settings > Above heads."), 34), 34, heads)
    panel:Add(W.Note(panel.content, w, L("These entries sit on the group frames, so there is nothing to place: move the Group frames tracker."), 34), 34,
        function() return DS().type == "onframes" end)
    panel:Add(W.Note(panel.content, w, L("Drag windows directly with \"Move windows\" (top right), or attach this tracker to another one so they move together."), 34), 34, notHeads)
    panel:Add(W.Dropdown(panel.content, w, L("Attach to"), function()
        local opts = { { "", L("Nothing (free position)") } }
        local me = UI.Current()
        for _, t in ipairs(P.ActiveTrackers()) do
            if (not me or t.id ~= me.id) and not D_NO_WINDOW[t.display.type] then opts[#opts + 1] = { t.id, t.name } end
        end
        return opts
    end, function() return PS().anchorTo end, function(v) PS().anchorTo = v end), 30, notHeads)
    local function attached() return notHeads() and PS().anchorTo ~= "" end
    panel:Add(W.Dropdown(panel.content, w, L("Side"), C.ANCHOR_SIDES, function() return PS().anchorSide end, function(v) PS().anchorSide = v end), 30, attached)
    panel:Add(W.Slider(panel.content, w, L("Gap"), -50, 100, 1, function() return PS().gap end, function(v) PS().gap = v end), 44, attached)
    -- attached below or above: centred or offset along that edge
    panel:Add(W.Dropdown(panel.content, w, L("Line up"), function()
        local across = PS().anchorSide == "above" or PS().anchorSide == "below"
        return { { "start", across and L("Left edges") or L("Top edges") }, { "center", L("Centred") },
            { "end", across and L("Right edges") or L("Bottom edges") } }
    end, function() return PS().anchorAlign end, function(v) PS().anchorAlign = v end), 30, attached)
    panel:Add(W.Slider(panel.content, w, L("Then shift it by"), -200, 200, 1, function() return PS().anchorShift end,
        function(v) PS().anchorShift = v end, nil,
        L("Along the edge it's attached to: right is positive (Above / Below), down is positive (Left of / Right of).")), 44, attached)
    local function free() return notHeads() and PS().anchorTo == "" end
    local halfW, halfH = math.floor(GuiRoot:GetWidth() / 2), math.floor(GuiRoot:GetHeight() / 2)
    panel:Add(W.Slider(panel.content, w, L("Horizontal (from screen center)"), -halfW, halfW, 1, function() return PS().x end, function(v) PS().x = v end), 44, free)
    panel:Add(W.Slider(panel.content, w, L("Vertical (from screen center)"), -halfH, halfH, 1, function() return PS().y end, function(v) PS().y = v end), 44, free)
    panel:Add(W.Button(panel.content, 200, L("Center on screen"), function() PS().x, PS().y = -math.floor(DS().width / 2), 0; UI.Changed() end), 28, free)
end

TP.BuildPositionTab = BuildPositionTab
