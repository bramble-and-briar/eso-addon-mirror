-- Controls: how the screens come by the engine's controls and hear from them. A control is userdata: a part
-- keeps the handle and calls its methods (SetText, SetHidden); nothing tests one as a table.
--
--   Controls.Named(name)                   the control the add-on's XML made under that name; nil for none
--   Controls.Make(name, parent, template)  a control made from one of the add-on's XML templates
--   Controls.On(control, event, label, fn) sets the control's handler for an engine event ("OnTextChanged"),
--                                          guarded; returns what takes it off again
--   Controls.Soon(control, label, fn)      fn() once, at the next frame the control is in sight; returns what
--                                          calls it off. The engine runs a control's OnUpdate only while the
--                                          control is not hidden, so work for a screen that hid never runs
--   Controls.Color(control, name)          sets a label's colour to one of the game's own text colours:
--                                          "normal", "selected" or "dim"
--   Controls.TextWidth(label, text)        the width the label's font gives the text, in the UI's units: the
--                                          game's own measure (label:GetStringWidth, in native pixels, over
--                                          GetUIGlobalScale(), as its gamepad chat menu does), with a texture's
--                                          markup |t<w>:<h>:...|t counted as <w> and a colour's as nothing, since
--                                          that measure reads markup as letters (its smithing screen does the same)
--
-- A control has one handler an event: a part sets handlers only on controls it owns.
local GM = GuildMarket
local Guard = GM.Guard

local Controls = {}

function Controls.Named(name)
  return GetControl(name)
end

function Controls.Make(name, parent, template)
  return CreateControlFromVirtual(name, parent, template)
end

function Controls.On(control, event, label, fn)
  local guarded = Guard.Wrap(label, fn)
  control:SetHandler(event, guarded)
  return function()
    if control:GetHandler(event) == guarded then
      control:SetHandler(event, nil)
    end
  end
end

function Controls.Soon(control, label, fn)
  local guarded
  local function Off()
    if control:GetHandler("OnUpdate") == guarded then
      control:SetHandler("OnUpdate", nil)
    end
  end
  guarded = Guard.Wrap(label, function()
    Off()
    fn()
  end)
  control:SetHandler("OnUpdate", guarded)
  return Off
end

function Controls.Color(control, name)
  local color = name == "selected" and ZO_SELECTED_TEXT or name == "dim" and ZO_DISABLED_TEXT or ZO_NORMAL_TEXT
  control:SetColor(color:UnpackRGBA())
end

function Controls.TextWidth(label, text)
  local icons = 0
  local plain = text:gsub("|t([0-9]+):[0-9]+:[^|]*|t", function(width)
    icons = icons + tonumber(width)
    return ""
  end)
  plain = plain:gsub("|c%x%x%x%x%x%x", ""):gsub("|r", "")
  return icons + (plain ~= "" and label:GetStringWidth(plain) / GetUIGlobalScale() or 0)
end

GM.Controls = Controls
