local G = ESODungeonGuide
local defaults = {
    autoCards = false, autoGroupDraft = false, scale = 1, width = 1040, height = 720, x = 100, y = 80,
    theme = { accent = { 0.78, 0.66, 0.44 }, ui = "Original" },
    hudAlerts = { enabled = true }, settingsWindow = {},
    journal = { screen = "home", difficulty = "Normal", role = "Everyone" },
    card = { role = "Auto", width = 430, height = 450 }, expanded = {}, categories = {},
}
local bindings = {
    UP = { "up", KEY_UPARROW, KEY_GAMEPAD_DPAD_UP },
    DOWN = { "down", KEY_DOWNARROW, KEY_GAMEPAD_DPAD_DOWN },
    LEFT = { "left", KEY_LEFTARROW, KEY_GAMEPAD_DPAD_LEFT },
    RIGHT = { "right", KEY_RIGHTARROW, KEY_GAMEPAD_DPAD_RIGHT },
    ACCEPT = { "activate", KEY_ENTER, KEY_GAMEPAD_BUTTON_1 },
    BACK = { "back", KEY_ESCAPE, KEY_GAMEPAD_BUTTON_2 },
    ROLE = { "role", KEY_R, KEY_GAMEPAD_BUTTON_3 },
    DIFFICULTY = { "difficulty", KEY_D, KEY_GAMEPAD_BUTTON_4 },
    SCROLLUP = { "scrollup", KEY_PAGEUP, KEY_GAMEPAD_LEFT_TRIGGER },
    SCROLLDOWN = { "scrolldown", KEY_PAGEDOWN, KEY_GAMEPAD_RIGHT_TRIGGER },
    PREVCATEGORY = { "dungeons", KEY_F1, KEY_GAMEPAD_LEFT_SHOULDER },
    NEXTCATEGORY = { "trials", KEY_F2, KEY_GAMEPAD_RIGHT_SHOULDER },
}
ZO_CreateStringId("SI_BINDING_NAME_ESODG_TOGGLE", "Open / close Dungeon & Raid Guide")
ZO_CreateStringId("SI_BINDING_NAME_ESODG_CARD", "Focus current encounter card")
ZO_CreateStringId("SI_BINDING_NAME_ESODG_DISMISS_CARD", "Dismiss current encounter card (no menu)")
ZO_CreateStringId("SI_KEYBINDINGS_CATEGORY_ESODG", "ESO Dungeon & Raid Guide")
for name, config in pairs(bindings) do
    ZO_CreateStringId("SI_BINDING_NAME_ESODG_" .. name, "Guide: " .. config[1])
end

function G:MigrateCardOptIn()
    -- One-time switch for existing installs; preserve subsequent explicit opt-in.
    if not self.saved.cardOptInVersion then
        self.saved.autoCards = false
        self.saved.cardOptInVersion = 1
    end
end

function G:Initialize()
    self.saved = ZO_SavedVars:NewAccountWide("ESODungeonGuideSaved", 1, nil, defaults)
    self:MigrateCardOptIn()
    self.saved.interrupt = nil -- Retired alert feature; discard old opt-in/position data.
    self:Index()
    local e, instance = self:GetEncounter(self.saved.journal.instance, self.saved.journal.encounter)
    if not instance and self.saved.journal.screen == "encounter" then self.saved.journal.screen = "home" end
    self.saved.journal.difficulty = self.Difficulty(e, self.saved.journal.difficulty)
    for name, config in pairs(bindings) do
        CreateDefaultActionBind("ESODG_" .. name, config[2], 0, 0, 0, 0)
        CreateDefaultActionBind("ESODG_" .. name, config[3], 0, 0, 0, 0)
    end
    self:CreateUI()
    self:InitHUDAlerts()
    self:InitDetection()
    if SLASH_COMMANDS["/guide"] then self:Notify("Another add-on registered /guide; ESO Guide now owns it. /esoguide is also available.") end
    SLASH_COMMANDS["/guide"] = function() self:Toggle() end
    SLASH_COMMANDS["/esoguide"] = SLASH_COMMANDS["/guide"]
    SLASH_COMMANDS["/guidecard"] = function() self:InteractCard() end
    SLASH_COMMANDS["/guidepreview"] = function() self:PreviewCard() end
    SLASH_COMMANDS["/guidereset"] = function()
        self.saved.x, self.saved.y, self.saved.scale, self.saved.width, self.saved.height = 100, 80, 1, 1040, 720
        self.window:ClearAnchors(); self.window:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, 100, 80)
        self.window:SetScale(1); self.window:SetDimensions(1040, 720); self:Layout()
        self.saved.card.x, self.saved.card.y, self.saved.card.width, self.saved.card.height = nil, nil, 430, 450
        self.card:ClearAnchors(); self.card:SetAnchor(TOPRIGHT, GuiRoot, TOPRIGHT, -35, 160)
        self.card:SetWidth(430); self:RenderCard()
    end
end

EVENT_MANAGER:RegisterForEvent(G.name, EVENT_ADD_ON_LOADED, function(_, name)
    if name ~= G.name then return end
    EVENT_MANAGER:UnregisterForEvent(G.name, EVENT_ADD_ON_LOADED)
    G:Initialize()
end)
