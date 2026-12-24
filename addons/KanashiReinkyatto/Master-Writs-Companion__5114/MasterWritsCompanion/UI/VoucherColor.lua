local MasterWritsCompanion = MasterWritsCompanion
MasterWritsCompanion.VoucherColor = {}

-- Gold per voucher in colour: pink at the cheapest, then purple, green, yellow, orange, red at the dearest, blended
-- in between. The player sets where each colour is and may pick each colour, in the settings. On by default.
local DEFAULT_COLORS = {
  "FF6EC7", -- pink
  "B070FF", -- purple
  "4CE04C", -- green
  "FFE040", -- yellow
  "FF9933", -- orange
  "FF5050", -- red
}
-- Gold per voucher at each colour. A voucher is worth about 370 (a crafting station costs 250 and sells for about
-- 100,000, less the store's cut): yellow there. With the quest's gold most writs break even at about 440 (orange),
-- the ones for few vouchers at 550 (red: a loss for nearly all).
local DEFAULT_STOPS = { 150, 225, 300, 375, 450, 550 }

function MasterWritsCompanion.VoucherColor.IsOn() return MasterWritsCompanion.sv.voucherColor ~= false end
function MasterWritsCompanion.VoucherColor.SetOn(enabled) MasterWritsCompanion.sv.voucherColor = enabled == true end
-- The G/V column of the addon's window too: off unless the player turns it on.
function MasterWritsCompanion.VoucherColor.InWindow() return MasterWritsCompanion.sv.voucherWindow == true end
function MasterWritsCompanion.VoucherColor.SetInWindow(enabled) MasterWritsCompanion.sv.voucherWindow = enabled == true end

function MasterWritsCompanion.VoucherColor.Stops()
  return MasterWritsCompanion.sv.voucherStops or DEFAULT_STOPS
end

-- The colour at a stop, "RRGGBB": the player's own (sv.voucherColors[index]) or the default.
function MasterWritsCompanion.VoucherColor.StopColor(index)
  local own = MasterWritsCompanion.sv.voucherColors
  return own and own[index] or DEFAULT_COLORS[index]
end

-- The player's colour for a stop, "RRGGBB"; nil (or the default itself) puts the default back.
function MasterWritsCompanion.VoucherColor.SetStopColor(index, hex)
  local own = {}
  for i, color in pairs(MasterWritsCompanion.sv.voucherColors or {}) do own[i] = color end
  hex = hex and string.upper(hex)
  own[index] = hex ~= DEFAULT_COLORS[index] and hex or nil
  MasterWritsCompanion.sv.voucherColors = next(own) and own or nil
end

local function Rgb(hex)
  return { tonumber(hex:sub(1, 2), 16), tonumber(hex:sub(3, 4), 16), tonumber(hex:sub(5, 6), 16) }
end

-- Sets one stop; refused (false) unless it is a whole number between its neighbours.
function MasterWritsCompanion.VoucherColor.SetStop(index, value)
  local stops = MasterWritsCompanion.VoucherColor.Stops()
  value = tonumber(value)
  if not value or value ~= math.floor(value) or value < 1 then return false end
  if (stops[index - 1] and value <= stops[index - 1]) or (stops[index + 1] and value >= stops[index + 1]) then
    return false
  end
  -- Left as it was: nothing of the player's to keep.
  if value == stops[index] then return true end
  local changed = {}
  for i, stop in ipairs(stops) do changed[i] = stop end
  changed[index] = value
  MasterWritsCompanion.sv.voucherStops = changed
  return true
end

-- "RRGGBB" for this much gold per voucher.
function MasterWritsCompanion.VoucherColor.Of(perVoucher)
  local stops = MasterWritsCompanion.VoucherColor.Stops()
  if perVoucher <= stops[1] then return MasterWritsCompanion.VoucherColor.StopColor(1) end
  for i = 2, #stops do
    if perVoucher < stops[i] then
      local from = Rgb(MasterWritsCompanion.VoucherColor.StopColor(i - 1))
      local to = Rgb(MasterWritsCompanion.VoucherColor.StopColor(i))
      local share = (perVoucher - stops[i - 1]) / (stops[i] - stops[i - 1])
      local function Blend(channel) return zo_round(from[channel] + (to[channel] - from[channel]) * share) end
      return string.format("%02X%02X%02X", Blend(1), Blend(2), Blend(3))
    end
  end
  return MasterWritsCompanion.VoucherColor.StopColor(#stops)
end

-- The text in the colour of its gold per voucher. As it is with colours switched off.
function MasterWritsCompanion.VoucherColor.Paint(text, perVoucher)
  if not MasterWritsCompanion.VoucherColor.IsOn() then return text end
  return MasterWritsCompanion.Colorize(MasterWritsCompanion.VoucherColor.Of(perVoucher), text)
end
