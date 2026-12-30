-- Events, settings page.

local GT = FurysGuildToolset
local U = GT.Util
local Events = GT.Events

function Events:BuildSettings(options)
    self.panel = GT.Settings:AddPage("Events", GetString(SI_FURYSGUILDTOOLSET_EVENTS_2), self:SettingsControls(), true)
    GT.Settings:AddPointer(options, GetString(SI_FURYSGUILDTOOLSET_EVENTS_2), GetString(SI_FURYSGUILDTOOLSET_SIGN_UPS_FROM_SESH_POSTS_OR),
        function() LibAddonMenu2:OpenToPanel(self.panel) end, function() return self.sv.enabled end)
end

function Events:OpenSettings()
    GT.Settings:ShowWindow(GetString(SI_FURYSGUILDTOOLSET_EVENTS_2))
end

function Events:SettingsControls()
    local sv = self.sv
    local controls = {
        { type = "description", text = GetString(SI_FURYSGUILDTOOLSET_COPY_A_SIGN_UP_SHEET_IN_2) },
        { type = "checkbox", name = GetString(SI_FURYSGUILDTOOLSET_TURN_ON_EVENTS),
            tooltip = GetString(SI_FURYSGUILDTOOLSET_SHOWS_THE_EVENTS_TAB_AND_KEEPS),
          getFunc = function() return sv.enabled end, setFunc = function(v) self:SetEnabled(v) end, default = false },
        { type = "header", name = GetString(SI_FURYSGUILDTOOLSET_WHISPER_AND_MAIL_TEXTS),
            tip = GetString(SI_FURYSGUILDTOOLSET_WHAT_RIGHT_CLICK_WHISPER_AND_MAIL) },
        { type = "description", title = GetString(SI_FURYSGUILDTOOLSET_TEXTS),
            text = GetString(SI_FURYSGUILDTOOLSET_YOU_CAN_USE_NAME_THEIR_DISCORD) },
        { type = "editbox", name = GetString(SI_FURYSGUILDTOOLSET_WHISPER),
            tooltip = GetString(SI_FURYSGUILDTOOLSET_GOES_IN_THE_CHAT_BOX_WHEN),
          getFunc = LibFury.SvGet(sv, "whisperText"), setFunc = LibFury.SvSet(sv, "whisperText"), default = Events.defaults.whisperText },
        { type = "editbox", name = GetString(SI_FURYSGUILDTOOLSET_MAIL_SUBJECT),
            tooltip = GetString(SI_FURYSGUILDTOOLSET_FOR_RIGHT_CLICK_MAIL_THE_MAIL),
          getFunc = LibFury.SvGet(sv, "mailSubject"), setFunc = LibFury.SvSet(sv, "mailSubject"), default = Events.defaults.mailSubject },
        { type = "editbox", name = GetString(SI_FURYSGUILDTOOLSET_MAIL_TEXT), isMultiline = true,
            tooltip = GetString(SI_FURYSGUILDTOOLSET_FOR_RIGHT_CLICK_MAIL),
          getFunc = LibFury.SvGet(sv, "mailText"), setFunc = LibFury.SvSet(sv, "mailText"), default = Events.defaults.mailText },
        { type = "header", name = GetString(SI_FURYSGUILDTOOLSET_GUILD_ADS_AND_INVITE_BY_CODE),
            tip = GetString(SI_FURYSGUILDTOOLSET_WHEN_THE_GROUP_FORMS_THE_TWO) },
        { type = "slider", name = GetString(SI_FURYSGUILDTOOLSET_GROUP_FORMS_MINUTES_BEFORE_START), min = 0, max = 60, step = 5,
          tooltip = GetString(SI_FURYSGUILDTOOLSET_BEFORE_THIS_ADS_ASK_PEOPLE_TO),
          getFunc = function() return sv.formUpMinutes or 15 end, setFunc = function(v) sv.formUpMinutes = v; self.cache = nil end,
              default = Events.defaults.formUpMinutes },
        { type = "editbox", name = GetString(SI_FURYSGUILDTOOLSET_GUILD_AD_FOR_SIGN_UPS),
            tooltip = GetString(SI_FURYSGUILDTOOLSET_BEFORE_THE_GROUP_FORMS_ADVERTISE_IN),
          getFunc = function() return sv.signupAdText or Events.defaults.signupAdText end, setFunc = function(v) sv.signupAdText = v end,
              default = Events.defaults.signupAdText },
        { type = "description", title = GetString(SI_LIBFURY_AUTO_INVITE_2),
          text = GetString(SI_FURYSGUILDTOOLSET_INVITE_BY_CODE_IS_ON_THE) },
        { type = "button", name = GetString(SI_FURYSGUILDTOOLSET_OPEN_AUTO_INVITE), width = "half",
          tooltip = GetString(SI_FURYSGUILDTOOLSET_OPENS_THE_AUTO_INVITE_TAB),
          disabled = function() return not sv.enabled end,
          func = function() GT.Report:Show("group") end },
        { type = "editbox", name = GetString(SI_FURYSGUILDTOOLSET_GUILD_AD_FOR_REPLACEMENTS),
            tooltip = GetString(SI_FURYSGUILDTOOLSET_ONCE_THE_GROUP_FORMS_ADVERTISE_IN),
          getFunc = LibFury.SvGet(sv, "adText"), setFunc = LibFury.SvSet(sv, "adText"), default = Events.defaults.adText },
        { type = "header", name = GetString(SI_FURYSGUILDTOOLSET_GUILDS_TO_ADVERTISE_IN),
            tip = GetString(SI_FURYSGUILDTOOLSET_THE_GUILDS_ADVERTISE_IN_GUILDS_PUTS) },
    }
    for _, guildId in ipairs(U.GetGuildIds()) do
        local gid = guildId
        controls[#controls + 1] = { type = "checkbox", name = U.GuildName(gid),
            tooltip = GetString(SI_FURYSGUILDTOOLSET_ADVERTISE_IN_GUILDS_PUTS_THE_AD),
            getFunc = function() return sv.adGuilds[gid] == true end, setFunc = function(v) sv.adGuilds[gid] = v or nil end,
                default = false }
    end
    controls[#controls + 1] = { type = "header", name = GetString(SI_FURYSGUILDTOOLSET_DISCORD_NAMES),
        tip = GetString(SI_FURYSGUILDTOOLSET_THE_DISCORD_NAMES_YOU_MATCHED_TO) }
    controls[#controls + 1] = { type = "button", name = GetString(SI_FURYSGUILDTOOLSET_FORGET_ALL_MATCHED_ACCOUNTS), width = "half",
        isDangerous = true,
        tooltip = GetString(SI_FURYSGUILDTOOLSET_FORGETS_EVERY_ACCOUNT_YOU_PICKED_FOR),
        warning = GetString(SI_FURYSGUILDTOOLSET_FORGETS_EVERY_DISCORD_NAME_TO_ACCOUNT),
        func = function()
            GT.Actions.Confirm(GetString(SI_FURYSGUILDTOOLSET_FORGET_ALL_MATCHED_ACCOUNTS),
                GetString(SI_FURYSGUILDTOOLSET_FORGET_EVERY_ACCOUNT_YOU_PICKED_FOR), function()
                sv.map = {}
                self.cache = nil
                GT.Report:RefreshIfShown()
                U.Print(GetString(SI_FURYSGUILDTOOLSET_FORGOT_EVERY_MATCHED_ACCOUNT))
            end)
        end }
    return controls
end
