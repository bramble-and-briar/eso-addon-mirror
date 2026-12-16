-- FocusBox: the one mark of the part of the screen the cursor is on, a filter, the search box, a column's header or
-- an option of a set's list: the game's white outline box (Screen.xml's GuildMarket_Box, which the rows' cursor
-- inherits too), placed as the game's own gamepad lists place theirs round a focused filter and header
-- (libraries/zo_sortfilterlist/gamepad/zo_interactivesortfilterlist_gamepad.xml: ZO_GamepadInteractiveFilterHighlight
-- and ZO_GamepadInteractiveSortFilterHeaderHighlight stand ZO_GAMEPAD_INTERACTIVE_FILTER_HIGHLIGHT_PADDING, 10, out
-- from what they mark at each side). The box's edges stand PAD out from the words they mark, left and right: the
-- room the rows' cursor leaves its row's words, since a table lays its first column PAD in from the row's edge
-- (ui/TableDraw.lua takes its PAD from here). So a header's words sit in its box as a cell's sit in the row's.
--
--   FocusBox.PAD                              10, the room between a box's side and the words in it
--   FocusBox.Round(box, first, last, height)  the box round the controls first to last (first's left edge to last's
--                                             right edge, PAD out at each side), height high, centred on first
--   FocusBox.Span(box, parent, left, right)   the box round the stretch left to right across parent (from parent's
--                                             left edge, PAD out at each side), as high as parent: a column's
--                                             header, as the game's ZO_GamepadInteractiveSortFilterHeaderHighlight
--   FocusBox.Said(box, words, what, rowPad)   one line for the export: what the box is round, its edges across
--                                             against the words' (the control words), and where given the room
--                                             a row's cursor leaves its words (rowPad), from the engine's places
local GM = GuildMarket
local Log = GM.Log

local FocusBox = {}

FocusBox.PAD = 10

function FocusBox.Round(box, first, last, height)
  box:ClearAnchors()
  box:SetAnchor(LEFT, first, LEFT, -FocusBox.PAD, 0)
  box:SetAnchor(RIGHT, last, RIGHT, FocusBox.PAD, 0)
  box:SetHeight(height)
  box:SetHidden(false)
end

function FocusBox.Span(box, parent, left, right)
  box:ClearAnchors()
  box:SetAnchor(LEFT, parent, LEFT, left - FocusBox.PAD, 0)
  box:SetAnchor(RIGHT, parent, LEFT, right + FocusBox.PAD, 0)
  box:SetHeight(parent:GetHeight())
  box:SetHidden(false)
end

function FocusBox.Said(box, words, what, rowPad)
  local origin = box:GetParent():GetLeft()
  Log.Add("ui U12", "the box round %s: across %.0f to %.0f, the words %.0f to %.0f (%.0f in at the left, %.0f at the "
    .. "right)%s", what, box:GetLeft() - origin, box:GetRight() - origin, words:GetLeft() - origin,
    words:GetRight() - origin, words:GetLeft() - box:GetLeft(), box:GetRight() - words:GetRight(),
    rowPad and string.format("; a row's cursor leaves its words %.0f", rowPad) or "")
end

GM.FocusBox = FocusBox
