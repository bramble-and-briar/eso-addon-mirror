local strings = {
    -- Settings Menu
    SI_AIF_PANEL_NAME             = "Ability Icons Framework",
    SI_AIF_PANEL_DESC             = "Framework for customizing ability icons and combat UI.",
    SI_AIF_SETTINGS_HEADER        = "Settings",
    SI_AIF_GLOBAL_SETTINGS        = "Use the same settings for all characters",
    SI_AIF_GLOBAL_SETTINGS_WARN   = "Switching copies your current scribing, base-icon, and resolution settings onto the destination profile.",
    SI_AIF_SCRIBING_ICONS         = "Use Custom Scribed Ability Icons",
    SI_AIF_BASE_GAME_ICONS        = "Replace Base Game Icons",
    SI_AIF_RESOLUTION             = "Base game icons resolution",
    SI_AIF_RESOLUTION_TIP         = "Texture resolution to use for default game icons",
    SI_AIF_RESOLUTION_WARN        = "Requires /reloadui to apply the changes",
    SI_AIF_RELOAD_UI              = "Reload UI",
    SI_AIF_PACK_ORDER_SUBMENU     = "Icon Packs load order",
    SI_AIF_PACK_PRIORITY          = "Icon pack priority",

    -- Slash Commands & Chat
    SI_AIF_COMMANDS_HEADER        = "Available commands:",
    SI_AIF_COMMAND_DETAILS        = "  /aif details <slot 3-8> [1 for backbar]",
    SI_AIF_COMMAND_ICONS          = "  /aif icons <slot 3-8> [1 for backbar]",
    SI_AIF_COMMAND_VARS           = "  /aif vars (inspect saved variables)",
    SI_AIF_COMMAND_SETTINGS       = "  /aifgb (open settings menu)",
    SI_AIF_SLOT_EMPTY             = "Slot <<1>> (bar <<2>>) is empty.",
    SI_AIF_SLOT_REDIRECT_NONE     = "  Redirected to: (none)",
}

for stringId, stringValue in pairs(strings) do
    ZO_CreateStringId(stringId, stringValue)
    SafeAddVersion(_G[stringId], 1)
end