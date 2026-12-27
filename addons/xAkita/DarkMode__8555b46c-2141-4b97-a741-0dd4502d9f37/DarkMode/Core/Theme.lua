--[[
    DarkMode Theme
    Shared colors and transparency values.
]]

DarkMode = DarkMode or {}
DarkMode.Theme = DarkMode.Theme or {}

-- Semi-transparent black overlay preserves the original resource bar colors.
DarkMode.Theme.ATTRIBUTE_OVERLAY = { 0, 0, 0, 0.20 }

-- Shared charcoal tint for Gamepad panels, dividers and skill frames.
DarkMode.Theme.MENU_PANEL_TINT = { 0.22, 0.22, 0.22, 0.78 }

-- Attribute frames and backgrounds.
DarkMode.Theme.BLACK = { 0, 0, 0, 1 }
