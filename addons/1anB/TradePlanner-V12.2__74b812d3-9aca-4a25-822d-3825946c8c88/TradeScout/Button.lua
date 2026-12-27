-- The scan button at the trader. The game's trader screens leave two of its keys alone: the fifth action and the left
-- stick. Other add-ons use the left stick there, so it is only the second choice. The label shows whichever one is held.
-- It is added as an "ethereal" key, one with no button drawn for it. A drawn one would come out of the pool the
-- game's own buttons share, and one made by an add-on can break the game's use of it later.
TradeScout = TradeScout or {}
local TS = TradeScout
local Button = {}
TS.Button = Button

local WATCH = "TradeScoutButton"

local function Press()
    if TS.Send.Busy() then return end
    if TS.Results.Up() then TS.Results.Next() elseif TS.Scan.Running() then TS.Scan.Pause("Paused") elseif TS.Results.Kept() then TS.Results.Reopen() else TS.Scan.Start() end
end
local keys = {}
for i, action in ipairs({ "UI_SHORTCUT_QUINARY", "UI_SHORTCUT_LEFT_STICK" }) do
    keys[i] = { name = "Trade Scout", keybind = action, ethereal = true, callback = TS.Guard(Press) }
end

---The key we hold now, if any.
local function Mine()
    for _, key in ipairs(keys) do
        if KEYBIND_STRIP.keybinds[key.keybind] == key then return key end
    end
end

---The picture of the button an action is on; nil when it has none.
local function Picture(key)
    local picture, code = ZO_Keybindings_GetHighestPriorityBindingStringFromAction(key.keybind, KEYBIND_TEXT_OPTIONS_FULL_NAME, KEYBIND_TEXTURE_OPTIONS_EMBED_MARKUP, true, false, 150)
    -- both actions on one button would leave us fighting over it
    if key == keys[1] and code == KEY_GAMEPAD_LEFT_STICK then return nil end
    return picture
end

local function Take()
    for _, key in ipairs(keys) do
        if not KEYBIND_STRIP.keybinds[key.keybind] and Picture(key) then
            KEYBIND_STRIP:AddKeybindButton(key)
            return key
        end
    end
end

local function Drop()
    local key = Mine()
    if key then KEYBIND_STRIP:RemoveKeybindButton(key) end
end

-- The button the player sees: our own label at the lower right, above the guild's name and the game's row of buttons.
local window, label, text
local function Paint(words)
    if words == text then return end
    text = words
    if not window then
        window = WINDOW_MANAGER:CreateTopLevelWindow("TradeScoutButtonWindow")
        window:SetAnchor(BOTTOMRIGHT, GuiRoot, BOTTOMRIGHT, -90, -150)
        window:SetDimensions(430, 56)
        window:SetDrawTier(DT_HIGH)
        window:SetMouseEnabled(false)
        local back = WINDOW_MANAGER:CreateControl("TradeScoutButtonBack", window, CT_BACKDROP)
        back:SetCenterColor(0.05, 0.02, 0.06, 0.9)
        back:SetEdgeColor(0.42, 0.23, 0.39, 1)
        back:SetEdgeTexture("", 1, 1, 2)
        back:SetAnchor(TOPLEFT, window, TOPLEFT, 0, 0)
        back:SetAnchor(BOTTOMRIGHT, window, BOTTOMRIGHT, 0, 0)
        label = WINDOW_MANAGER:CreateControl("TradeScoutButtonLabel", window, CT_LABEL)
        label:SetFont("ZoFontGamepad27")
        label:SetAnchor(CENTER, window, CENTER, 0, 0)
    end
    if words then label:SetText(words) end
    window:SetHidden(words == nil)
end

local function Words()
    if TS.Results.Up() then return TS.Results.Words() end
    if TS.Send.Busy() then return "Opening the browser" end
    local run = TS.Scan.Running() and TS.Scan.last
    if run then return string.format("Pause scan (%d of %d)", math.min(run.at, #run.items), #run.items) end
    local held = TS.Scan.Paused()
    if held then return string.format("Continue scan (%d of %d)", held.at - 1, #held.items) end
    if TS.Results.Kept() then return "See this scan again" end
    return string.format("Scan %d item%s", #TS.sv.items, #TS.sv.items == 1 and "" or "s")
end

local function Watch()
    -- while a dialog is up the strip belongs to it, and what was there before comes back afterwards
    if #KEYBIND_STRIP.keybindStateStack > 0 then return Paint(nil) end
    if GetInteractionType() ~= INTERACTION_TRADINGHOUSE then
        EVENT_MANAGER:UnregisterForUpdate(WATCH)
        Drop()
        return Paint(nil)
    end
    local scene = TRADING_HOUSE_GAMEPAD_SCENE
    if not scene or scene:GetState() ~= SCENE_SHOWN then return Paint(nil) end
    local key = Mine() or Take()
    Paint(key and (Picture(key) or "") .. "  " .. Words() or "No free scan button. Use /scout autoscan on")
end

function Button.Register()
    EVENT_MANAGER:RegisterForEvent(TS.name .. "ButtonOpen", EVENT_OPEN_TRADING_HOUSE, TS.Guard(function()
        EVENT_MANAGER:UnregisterForUpdate(WATCH)
        EVENT_MANAGER:RegisterForUpdate(WATCH, 250, TS.Guard(Watch))
    end))
    EVENT_MANAGER:RegisterForEvent(TS.name .. "ButtonClose", EVENT_CLOSE_TRADING_HOUSE, TS.Guard(function()
        Paint(nil)
        if #KEYBIND_STRIP.keybindStateStack == 0 then Drop() end
    end))
end
