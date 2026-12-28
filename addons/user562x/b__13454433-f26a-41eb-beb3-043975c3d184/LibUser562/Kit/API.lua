local L = LibUser562
if not L then return end
L.parts = L.parts or {}
L.parts.kit = L.parts.kit or {}
local P = L.parts.kit
local Kit = P.Kit

--------------------------------------------------
-- API
--------------------------------------------------
function L:MakeAddon(addon)
    if type(addon) ~= "table" then return addon end
    addon.defaults      = addon.defaults or {}
    addon.charDefaults  = addon.charDefaults or {}
    addon.features      = addon.features or {}
    addon.pendingKeys   = addon.pendingKeys or {}
    for name, fn in pairs(Kit) do
        if addon[name] == nil then addon[name] = fn end
    end
    if addon.SAVED_ACCOUNT_TIP == nil then addon.SAVED_ACCOUNT_TIP = L.SAVED_ACCOUNT_TIP end
    if addon.SAVED_CHARACTER_TIP == nil then addon.SAVED_CHARACTER_TIP = L.SAVED_CHARACTER_TIP end
    if addon.CHARACTER_SETTINGS_TIP == nil then addon.CHARACTER_SETTINGS_TIP = L.CHARACTER_SETTINGS_TIP end
    if addon.FONT_CHOICES == nil then addon.FONT_CHOICES = L.FONT_CHOICES end
    if addon.RainbowText == nil then addon.RainbowText = L.RainbowText end
    return addon
end
