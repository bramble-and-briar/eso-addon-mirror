local MCH = MonsterCofferHelper

local Gamepad = {}
MCH.Gamepad = Gamepad

--------------------------------------------------------------------------------
-- The gamepad store
--------------------------------------------------------------------------------
--
-- The gamepad store fills the screen from the left: the list, then the selected
-- item's tooltip, then the merchant. The last quarter is the game's right-hand
-- tooltip, where it compares the item with what the player wears. Coffers can't
-- be worn, so at a quartermaster it is free, and the panel goes there: it gets
-- the game's own gamepad fonts, background and scrolling, and leaves when the
-- store does.
--
-- Both hooks are on the store's Buy tab object. The game redraws its tooltips
-- from these two functions, each time after clearing them.
--------------------------------------------------------------------------------

-- Listed before the game's own styles, so these win over them.
local PANEL_SECTION = { customSpacing = 20, childSpacing = 6 }
local PANEL_LINE    = { fontSize = "$(GP_27)" }
local TOOLTIP_SIZE  = "$(GP_34)"

-- The name of our layout function on ZO_Tooltip. GAMEPAD_TOOLTIPS finds it
-- there, and shows and hides the tooltip's background around it.
local PANEL_LAYOUT = "LayoutMonsterCofferHelperPanel"

local buyTab
local panelShown = false

-- The panel's text as paragraphs, each a list of lines: blank lines separate
-- them in the text, spacing does in a gamepad tooltip.
-- Pure, so it can be tested outside the game.
function Gamepad.Paragraphs(body)
    local paragraphs, current = {}, nil
    for line in string.gmatch(body .. "\n", "([^\n]*)\n") do
        if line == "" then
            current = nil
        else
            if not current then
                current = {}
                paragraphs[#paragraphs + 1] = current
            end
            current[#current + 1] = line
        end
    end
    return paragraphs
end

local function LayoutPanel(tooltip, title, body)
    tooltip:AddLine(title, tooltip:GetStyle("title"))
    for _, lines in ipairs(Gamepad.Paragraphs(body)) do
        local section = tooltip:AcquireSection(PANEL_SECTION, tooltip:GetStyle("bodySection"))
        for _, line in ipairs(lines) do
            section:AddLine(line, PANEL_LINE)
        end
        tooltip:AddSection(section)
    end
end

-- The coffer's lines, below what the game says about the selected item.
local function OnSelectedItemChanged(_, itemData)
    if not itemData then return end
    local lines = MCH.Tooltips.LinesFor(itemData.slotIndex)
    if not lines then return end

    local tooltip = GAMEPAD_TOOLTIPS:GetTooltip(GAMEPAD_LEFT_TOOLTIP)
    local section = tooltip:AcquireSection(tooltip:GetStyle("bodySection"))
    for _, line in ipairs(lines) do
        section:AddLine(line.text, {
            fontSize  = TOOLTIP_SIZE,
            fontColor = ZO_ColorDef:New(line.rgb[1], line.rgb[2], line.rgb[3]),
        })
    end
    tooltip:AddSection(section)
end

-- Called with nil when the tab is closing or the list loses focus; the game has
-- just cleared the right-hand side, and it stays clear.
local function OnUpdatePreview(_, itemData)
    local scan = MCH.Store.current
    if not itemData or not scan or not panelShown then return end

    -- While previewing an item, the right-hand side belongs to the preview.
    if ITEM_PREVIEW_GAMEPAD:IsInteractionCameraPreviewEnabled() then return end
    -- The game found something to compare with.
    if GAMEPAD_TOOLTIPS:GetTooltip(GAMEPAD_RIGHT_TOOLTIP):HasControls() then return end

    local title = MCH.Model.GetVendorName(scan.vendorId)
    local body = MCH.Format.PanelBody(MCH.Advisor.ForVendor(scan.vendorId))
    GAMEPAD_TOOLTIPS[PANEL_LAYOUT](GAMEPAD_TOOLTIPS, GAMEPAD_RIGHT_TOOLTIP, title, body)
end

--------------------------------------------------------------------------------
-- Public
--------------------------------------------------------------------------------

-- Has the game redraw the selected item's tooltips, and our hooks add to them.
function Gamepad.Refresh()
    if not buyTab or not MCH.Store.current or not buyTab.list:IsActive() then return end
    buyTab:OnSelectedItemChanged(buyTab.list:GetTargetData())
end

-- The game opens its store before our scan runs, so by now the first item's
-- tooltip is on screen without our lines.
function Gamepad.OnOpenStore()
    panelShown = MCH.db.showPanel
    Gamepad.Refresh()
end

-- Shows or hides the panel, at a quartermaster in gamepad mode. Returns false
-- anywhere else, where there is no gamepad store to show it in.
function Gamepad.Toggle()
    if not buyTab or not MCH.Store.current or not IsInGamepadPreferredMode() then return false end
    panelShown = not panelShown
    Gamepad.Refresh()
    return true
end

function Gamepad.Initialize()
    buyTab = STORE_WINDOW_GAMEPAD and STORE_WINDOW_GAMEPAD.components
        and STORE_WINDOW_GAMEPAD.components[ZO_MODE_STORE_BUY]
    if not buyTab then return end

    ZO_Tooltip[PANEL_LAYOUT] = LayoutPanel
    ZO_PostHook(buyTab, "OnSelectedItemChanged", OnSelectedItemChanged)
    ZO_PostHook(buyTab, "UpdatePreview", OnUpdatePreview)
end
