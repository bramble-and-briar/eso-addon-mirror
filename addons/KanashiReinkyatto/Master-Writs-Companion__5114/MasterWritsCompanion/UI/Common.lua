local MasterWritsCompanion = MasterWritsCompanion
MasterWritsCompanion.UI = {}

-- What the main window's files share.
local Common = { GOLD = { 0.77, 0.76, 0.62, 1 }, ROW_TYPE = 1 }
MasterWritsCompanion.UI.Common = Common

function Common.Number(value)
  return ZO_CommaDelimitNumber(zo_round(value))
end

function Common.SetQuality(texture, quality)
  texture:SetColor(GetItemQualityColor(quality):UnpackRGBA())
end

-- Rows are reused, so the stripe color is set every time: red or orange tint, or the plain stripe.
local TINT_RGB = {
  red = { 0.9, 0.15, 0.15 }, orange = { 0.94, 0.63, 0.16 }, purple = { 0.62, 0.4, 0.95 },
  green = { 0.25, 0.75, 0.3 }, grey = { 0.55, 0.55, 0.55 },
}

function Common.SetRowBackground(row, odd, tint)
  local bg = row:GetNamedChild("BG")
  local rgb = tint and TINT_RGB[tint]
  if rgb then
    bg:SetColor(rgb[1], rgb[2], rgb[3], odd and 0.22 or 0.16)
    bg:SetHidden(false)
  else
    bg:SetColor(1, 1, 1, 0.04)
    bg:SetHidden(not odd)
  end
end

-- Column titles in a list header: small and gold, the row parts a header has no use for hidden.
function Common.StyleHeader(header, titles, hidden)
  header:SetMouseEnabled(false)
  for child, text in pairs(titles) do
    local label = header:GetNamedChild(child)
    label:SetFont("ZoFontGameSmall")
    label:SetColor(unpack(Common.GOLD))
    label:SetText(text)
  end
  for _, child in ipairs(hidden) do
    header:GetNamedChild(child):SetHidden(true)
  end
end
