--[[
    Flag panel for quick client language switching. Shown together with the
    game menu (ESC); the panel position is saved.
]]

local RuESO = RuESO

local LanguageSwitcher = {}
RuESO.LanguageSwitcher = LanguageSwitcher

local FLAG_TEXTURE = "RuESO/textures/%s.dds"
local FLAG_SPACING = 34
local FLAG_OFFSET = 14
local INACTIVE_ALPHA = 0.3

-- Switches the client language with feedback for the player.
function RuESO.SwitchLanguage(lang)
    local switched, rejected = RuESO.SetClientLanguage(lang)
    if not switched and not rejected then
        ZO_Alert(UI_ALERT_CATEGORY_ERROR, SOUNDS.NEGATIVE_CLICK, "Вы уже переключены на этот язык.")
    end
end

-- Backward compatibility: the old name was used by key bindings and macros.
RuESO_Change = RuESO.SwitchLanguage

local function CreateFlag(control, lang, index, isCurrent)
    local flag = CreateControlFromVirtual("$(parent)Flag", control, "RuESO_FlagTemplate", lang)
    flag:GetNamedChild("Texture"):SetTexture(string.format(FLAG_TEXTURE, lang))
    flag:SetAnchor(LEFT, control, LEFT, FLAG_OFFSET + (index - 1) * FLAG_SPACING, 0)
    flag:SetAlpha(isCurrent and 1 or INACTIVE_ALPHA)
    if not isCurrent then
        flag:SetHandler("OnClicked", function()
            RuESO.SwitchLanguage(lang)
        end)
    end
    return flag
end

function LanguageSwitcher:Initialize()
    local control = RuESOUI
    self.control = control

    -- Languages without a flag (jp, zh, ...) match no flag, so every flag
    -- stays clickable for them.
    local currentLanguage = GetCVar("language.2")
    for index, lang in ipairs(RuESO.LANGUAGES) do
        CreateFlag(control, lang, index, lang == currentLanguage)
    end
    control:SetDimensions(25 + #RuESO.LANGUAGES * FLAG_SPACING, 50)

    self:RestoreAnchor()

    GAME_MENU_SCENE:AddFragment(ZO_SimpleSceneFragment:New(control))
end

function LanguageSwitcher:RestoreAnchor()
    local anchor = RuESO.sv.Anchor
    self.control:ClearAnchors()
    self.control:SetAnchor(anchor[1], GuiRoot, anchor[2], anchor[3], anchor[4])
end

function LanguageSwitcher:SaveAnchor()
    local isValid, point, _, relativePoint, offsetX, offsetY = self.control:GetAnchor(0)
    if isValid then
        RuESO.sv.Anchor = { point, relativePoint, offsetX, offsetY }
    end
end
