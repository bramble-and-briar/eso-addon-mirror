-- Recruiting, settings page.

local GT = FurysGuildToolset
local U = GT.Util
local Recruit = GT.Recruit
local WELCOME_TEXT, MAIL_SUBJECT, MAIL_BODY = Recruit.WELCOME_TEXT, Recruit.MAIL_SUBJECT, Recruit.MAIL_BODY

function Recruit:SettingChanged()
    self:Listen()
    GT.Report:RefreshIfShown()
end

function Recruit:AdOptions()
    local sv, d = self.sv, self.defaults
    local function refresh() self:SettingChanged() end
    local names, ids = { GetString(SI_FURYSGUILDTOOLSET_YOUR_FIRST_GUILD) }, { 0 }
    for _, guildId in ipairs(U.GetGuildIds()) do
        names[#names + 1] = U.GuildName(guildId)
        ids[#ids + 1] = guildId
    end
    return {
        { type = "description", text = GetString(SI_FURYSGUILDTOOLSET_EVERYTHING_HERE_STARTS_TURNED_OFF_CHAT) },
        { type = "header", name = GetString(SI_FURYSGUILDTOOLSET_AUTO_RECRUIT) },
        { type = "checkbox", name = GetString(SI_FURYSGUILDTOOLSET_TURN_ON_AUTO_RECRUIT_ZONE_ADS),
          tooltip = GetString(SI_FURYSGUILDTOOLSET_ADDS_ZONE_COOLDOWNS_AND_THE_ZONE),
          getFunc = function() return sv.enabled end, setFunc = function(v) sv.enabled = v; if not v then self:StopTour() end; refresh(
              ) end,
              default = d.enabled },
        { type = "dropdown", name = GetString(SI_FURYSGUILDTOOLSET_RECRUIT_FOR), choices = names, choicesValues = ids,
          tooltip = GetString(SI_FURYSGUILDTOOLSET_THE_GUILD_YOUR_ZONE_AD_WHISPER),
          getFunc = function() return sv.guildId end, setFunc = function(v) sv.guildId = v; refresh() end, default = d.guildId },
        { type = "description", text = GetString(SI_FURYSGUILDTOOLSET_SAVE_UP_TO_FIVE_ZONE_ADS) },
        { type = "editbox", name = GetString(SI_FURYSGUILDTOOLSET_ZONE_AD_1), isMultiline = true, isExtraWide = true,
          tooltip = GetString(SI_FURYSGUILDTOOLSET_SAVED_AD_1_FOR_THE_GUILD),
          getFunc = function() return self:SavedAd(self:GuildId(), 1) end,
              setFunc = function(v) self:SetSavedAd(self:GuildId(), 1, v); refresh() end, default = "" },
        { type = "editbox", name = GetString(SI_FURYSGUILDTOOLSET_ZONE_AD_2), isMultiline = true, isExtraWide = true,
          tooltip = GetString(SI_FURYSGUILDTOOLSET_SAVED_AD_2_FOR_THE_GUILD),
          getFunc = function() return self:SavedAd(self:GuildId(), 2) end,
              setFunc = function(v) self:SetSavedAd(self:GuildId(), 2, v); refresh() end, default = "" },
        { type = "editbox", name = GetString(SI_FURYSGUILDTOOLSET_ZONE_AD_3), isMultiline = true, isExtraWide = true,
          tooltip = GetString(SI_FURYSGUILDTOOLSET_SAVED_AD_3_FOR_THE_GUILD),
          getFunc = function() return self:SavedAd(self:GuildId(), 3) end,
              setFunc = function(v) self:SetSavedAd(self:GuildId(), 3, v); refresh() end, default = "" },
        { type = "editbox", name = GetString(SI_FURYSGUILDTOOLSET_ZONE_AD_4), isMultiline = true, isExtraWide = true,
          tooltip = GetString(SI_FURYSGUILDTOOLSET_SAVED_AD_4_FOR_THE_GUILD),
          getFunc = function() return self:SavedAd(self:GuildId(), 4) end,
              setFunc = function(v) self:SetSavedAd(self:GuildId(), 4, v); refresh() end, default = "" },
        { type = "editbox", name = GetString(SI_FURYSGUILDTOOLSET_ZONE_AD_5), isMultiline = true, isExtraWide = true,
          tooltip = GetString(SI_FURYSGUILDTOOLSET_SAVED_AD_5_FOR_THE_GUILD),
          getFunc = function() return self:SavedAd(self:GuildId(), 5) end,
              setFunc = function(v) self:SetSavedAd(self:GuildId(), 5, v); refresh() end, default = "" },
        { type = "dropdown", name = GetString(SI_FURYSGUILDTOOLSET_AD_IN_USE),
            choices = { GetString(SI_FURYSGUILDTOOLSET_AD_1), GetString(SI_FURYSGUILDTOOLSET_AD_2_2), GetString(SI_FURYSGUILDTOOLSET_AD_3),
                GetString(SI_FURYSGUILDTOOLSET_AD_4), GetString(SI_FURYSGUILDTOOLSET_AD_5) },
            choicesValues = { 1, 2, 3, 4, 5 },
          tooltip = GetString(SI_FURYSGUILDTOOLSET_THE_SAVED_AD_THAT_GOES_IN),
          getFunc = function() return self:AdInUse() end, setFunc = function(v) self:UseAd(v, true) end, default = 1 },
        { type = "dropdown", name = GetString(SI_FURYSGUILDTOOLSET_SWITCH_ADS_BY_THEMSELVES),
            choices = { GetString(SI_FURYSGUILDTOOLSET_OFF_ALWAYS_THE_AD_IN_USE), GetString(SI_FURYSGUILDTOOLSET_NEXT_AD_AFTER_EVERY_POST),
                GetString(SI_FURYSGUILDTOOLSET_NEXT_AD_EACH_TIME_YOU_START) },
          choicesValues = { "off", "post", "tour" },
          tooltip = GetString(SI_FURYSGUILDTOOLSET_ROTATES_THROUGH_YOUR_SAVED_ADS_SO),
          getFunc = LibFury.SvGet(sv, "adRotate"), setFunc = LibFury.SvSet(sv, "adRotate"), default = d.adRotate },
    }
end

function Recruit:TourOptions()
    local sv, d = self.sv, self.defaults
    local function refresh() self:SettingChanged() end
    return {
        { type = "slider", name = GetString(SI_FURYSGUILDTOOLSET_ZONE_COOLDOWN_MINUTES), min = 5, max = 240, step = 5,
          tooltip = GetString(SI_FURYSGUILDTOOLSET_AFTER_YOU_POST_THE_AD_IN),
          getFunc = function() return sv.cooldownMinutes end, setFunc = function(v) sv.cooldownMinutes = v; refresh() end,
              default = d.cooldownMinutes },
        { type = "checkbox", name = GetString(SI_FURYSGUILDTOOLSET_TRAVEL_THROUGH_FRIENDS_TOO),
            tooltip = GetString(SI_FURYSGUILDTOOLSET_BESIDES_GUILDMATES_THE_TOUR_CAN_TRAVEL),
          getFunc = LibFury.SvGet(sv, "useFriends"), setFunc = LibFury.SvSet(sv, "useFriends"), default = d.useFriends },
        { type = "dropdown", name = GetString(SI_FURYSGUILDTOOLSET_STATUS_BAR),
            choices = { GetString(SI_FURYSGUILDTOOLSET_OFF_3), GetString(SI_FURYSGUILDTOOLSET_WHILE_THE_ZONE_TOUR_RUNS),
                GetString(SI_LIBFURY_W_ALWAYS) },
            choicesValues = { "off", "tour", "always" },
          tooltip = GetString(SI_FURYSGUILDTOOLSET_A_SMALL_BAR_ON_SCREEN_WITH),
          getFunc = function() return sv.statusBar end, setFunc = function(v) sv.statusBar = v; self:RefreshBar() end,
              default = d.statusBar },
        { type = "button", name = GetString(SI_FURYSGUILDTOOLSET_RESET_BAR_POSITION), width = "half",
          tooltip = GetString(SI_FURYSGUILDTOOLSET_MOVES_THE_STATUS_BAR_BACK_TO),
          func = function() self:ResetBarPosition() end },
        { type = "checkbox", name = GetString(SI_FURYSGUILDTOOLSET_TRAVEL_TO_MY_HOUSES_WHEN_NOBODY),
            tooltip = GetString(SI_FURYSGUILDTOOLSET_IF_NO_GUILDMATE_OR_FRIEND_IS),
          getFunc = LibFury.SvGet(sv, "useHouses"), setFunc = LibFury.SvSet(sv, "useHouses"), default = d.useHouses },
    }
end

function Recruit:ScoreOptions()
    local sv, d = self.sv, self.defaults
    local function refresh() self:SettingChanged() end
    return {
        { type = "header", name = GetString(SI_FURYSGUILDTOOLSET_RECRUIT_SCOREBOARD) },
        { type = "checkbox", name = GetString(SI_FURYSGUILDTOOLSET_TURN_ON_THE_RECRUIT_SCOREBOARD),
          tooltip = GetString(SI_FURYSGUILDTOOLSET_COUNTS_YOUR_AD_POSTS_AND_WHICH),
          getFunc = function() return sv.score end,
              setFunc = function(v) sv.score = v; if not v and self.view == "score" then self.view = "zones" end; refresh() end,
              default = d.score },
        { type = "slider", name = GetString(SI_FURYSGUILDTOOLSET_A_JOIN_COUNTS_FOR_AN_AD), min = 5, max = 120, step = 5,
          tooltip = GetString(SI_FURYSGUILDTOOLSET_HOW_LONG_AFTER_AN_AD_POST),
          getFunc = LibFury.SvGet(sv, "scoreMinutes"), setFunc = LibFury.SvSet(sv, "scoreMinutes"), default = d.scoreMinutes,
          disabled = function() return not sv.score end },
        { type = "slider", name = GetString(SI_FURYSGUILDTOOLSET_SCOREBOARD_COVERS_THE_LAST_DAYS), min = 1, max = 90, step = 1,
          tooltip = GetString(SI_FURYSGUILDTOOLSET_THE_SCOREBOARD_ADDS_UP_THIS_MANY),
          getFunc = function() return sv.scoreDays end, setFunc = function(v) sv.scoreDays = v; refresh() end, default = d.scoreDays,
          disabled = function() return not sv.score end },
    }
end

function Recruit:InviteOptions()
    local sv, d = self.sv, self.defaults
    local function refresh() self:SettingChanged() end
    return {
        { type = "header", name = GetString(SI_FURYSGUILDTOOLSET_INVITES_2) },
        { type = "checkbox", name = GetString(SI_FURYSGUILDTOOLSET_INVITE_FROM_PLAYER_NAMES_IN_CHAT),
          tooltip = GetString(SI_FURYSGUILDTOOLSET_RIGHT_CLICK_A_PLAYER_S_NAME),
          getFunc = function() return sv.playerMenu end, setFunc = function(v) sv.playerMenu = v; refresh() end, default = d.playerMenu },
        { type = "checkbox", name = GetString(SI_FURYSGUILDTOOLSET_WHISPER_LEADS),
          tooltip = GetString(SI_FURYSGUILDTOOLSET_WHEN_SOMEONE_WHO_ISN_T_IN),
          getFunc = function() return sv.leads end, setFunc = function(v) sv.leads = v; refresh() end, default = d.leads },
        { type = "checkbox", name = GetString(SI_FURYSGUILDTOOLSET_INVITE_AUTOMATICALLY),
          tooltip = GetString(SI_FURYSGUILDTOOLSET_A_KEYWORD_WHISPER_SENDS_THE_GUILD),
          getFunc = LibFury.SvGet(sv, "leadsAutoInvite"), setFunc = LibFury.SvSet(sv, "leadsAutoInvite"), default = d.leadsAutoInvite,
          disabled = function() return not sv.leads end },
        { type = "editbox", name = GetString(SI_FURYSGUILDTOOLSET_LEAD_KEYWORDS),
          tooltip = GetString(SI_FURYSGUILDTOOLSET_SEPARATED_BY_COMMAS_WHOLE_WORDS_ONLY),
          getFunc = LibFury.SvGet(sv, "keywords"), setFunc = LibFury.SvSet(sv, "keywords"), default = d.keywords },
    }
end

function Recruit:NewMemberOptions()
    local sv, d = self.sv, self.defaults
    local function refresh() self:SettingChanged() end
    return {
        { type = "header", name = GetString(SI_FURYSGUILDTOOLSET_NEW_MEMBERS) },
        { type = "checkbox", name = GetString(SI_FURYSGUILDTOOLSET_JOIN_NOTICES),
          tooltip = GetString(SI_FURYSGUILDTOOLSET_A_CHAT_LINE_WHEN_SOMEONE_JOINS),
          getFunc = function() return sv.joinNotice end, setFunc = function(v) sv.joinNotice = v; refresh() end, default = d.joinNotice },
        { type = "slider", name = GetString(SI_FURYSGUILDTOOLSET_WARN_WHEN_OPEN_SLOTS_ARE_AT), min = 0, max = 50, step = 1,
          tooltip = GetString(SI_FURYSGUILDTOOLSET_THE_JOIN_NOTICE_SAYS_THE_GUILD),
          getFunc = LibFury.SvGet(sv, "nearlyFull"), setFunc = LibFury.SvSet(sv, "nearlyFull"), default = d.nearlyFull },
        { type = "checkbox", name = GetString(SI_FURYSGUILDTOOLSET_SAY_WHEN_THE_GUILD_HAS_NO),
            tooltip = GetString(SI_FURYSGUILDTOOLSET_THE_JOIN_NOTICE_ALSO_SAYS_WHEN),
          getFunc = LibFury.SvGet(sv, "traderWarning"), setFunc = LibFury.SvSet(sv, "traderWarning"), default = d.traderWarning },
        { type = "dropdown", name = GetString(SI_FURYSGUILDTOOLSET_WELCOME),
            choices = { GetString(SI_FURYSGUILDTOOLSET_PEOPLE_I_INVITED_OR_ACCEPTED), GetString(SI_FURYSGUILDTOOLSET_EVERYONE_WHO_JOINS) },
            choicesValues = { "mine", "all" },
          tooltip = GetString(SI_FURYSGUILDTOOLSET_WHO_GETS_THE_WELCOME_MESSAGE_AND),
          getFunc = LibFury.SvGet(sv, "welcomeWho"), setFunc = LibFury.SvSet(sv, "welcomeWho"), default = d.welcomeWho },
        { type = "checkbox", name = GetString(SI_FURYSGUILDTOOLSET_WELCOME_MESSAGE_IN_GUILD_CHAT), requiresReload = true,
          tooltip = GetString(SI_FURYSGUILDTOOLSET_WHEN_A_NEW_MEMBER_JOINS_WHILE),
          getFunc = function() return sv.welcomeChat end, setFunc = function(v) sv.welcomeChat = v; refresh() end,
              default = d.welcomeChat },
        { type = "description", text = GetString(SI_FURYSGUILDTOOLSET_EACH_GUILD_HAS_ITS_OWN_WELCOME) },
    }
end

function Recruit:WelcomeOptions()
    local sv, d = self.sv, self.defaults
    local function refresh() self:SettingChanged() end
    -- Which guild's welcome the boxes below edit (not saved; starts on the guild you recruit for).
    local welcomeNames, welcomeIds = {}, {}
    for _, guildId in ipairs(U.GetGuildIds()) do
        welcomeNames[#welcomeNames + 1] = U.GuildName(guildId)
        welcomeIds[#welcomeIds + 1] = guildId
    end
    local editing = self:GuildId()
    local function W() return sv.welcomes[editing] end
    local function SetW(key, v)
        local w = sv.welcomes[editing]
        if not w then
            w = { on = false, text = WELCOME_TEXT, subject = MAIL_SUBJECT, body = MAIL_BODY }
            sv.welcomes[editing] = w
        end
        w[key] = v
    end
    local function NotOn() local w = W(); return not (w and w.on) end
    return {
        { type = "dropdown", name = GetString(SI_FURYSGUILDTOOLSET_WELCOME_SETTINGS_FOR), choices = welcomeNames,
            choicesValues = welcomeIds,
          tooltip = GetString(SI_FURYSGUILDTOOLSET_PICK_A_GUILD_TO_SEE_AND),
          getFunc = function() return editing end, setFunc = function(v) editing = v end, default = self:GuildId() },
        { type = "checkbox", name = GetString(SI_FURYSGUILDTOOLSET_WELCOME_NEW_MEMBERS_IN_THIS_GUILD),
          tooltip = GetString(SI_FURYSGUILDTOOLSET_TURNS_THE_WELCOME_MESSAGE_AND_WELCOME),
          getFunc = function() local w = W(); return w and w.on or false end, setFunc = function(v) SetW("on", v) end, default = false },
        { type = "editbox", name = GetString(SI_FURYSGUILDTOOLSET_WELCOME_MESSAGE), isMultiline = true, isExtraWide = true,
          tooltip = GetString(SI_FURYSGUILDTOOLSET_FOR_THE_GUILD_PICKED_ABOVE_ONLY),
          getFunc = function() local w = W(); return w and w.text or WELCOME_TEXT end, setFunc = function(v) SetW("text", v) end,
              default = WELCOME_TEXT,
          disabled = NotOn },
        { type = "slider", name = GetString(SI_FURYSGUILDTOOLSET_WELCOME_COOLDOWN_MINUTES), min = 0, max = 60, step = 1,
          tooltip = GetString(SI_FURYSGUILDTOOLSET_AFTER_A_WELCOME_THE_NEXT_ONE),
          getFunc = LibFury.SvGet(sv, "welcomeCooldownMinutes"), setFunc = LibFury.SvSet(sv, "welcomeCooldownMinutes"),
              default = d.welcomeCooldownMinutes },
        { type = "checkbox", name = GetString(SI_FURYSGUILDTOOLSET_WELCOME_MAIL_2), requiresReload = true,
          tooltip = GetString(SI_FURYSGUILDTOOLSET_WHEN_A_NEW_MEMBER_JOINS_WHILE_2),
          getFunc = function() return sv.welcomeMail end, setFunc = function(v) sv.welcomeMail = v; refresh() end,
              default = d.welcomeMail },
        { type = "checkbox", name = GetString(SI_FURYSGUILDTOOLSET_MAIL_NEW_MEMBERS_WHO_JOIN_WHILE),
          tooltip = GetString(SI_FURYSGUILDTOOLSET_NORMALLY_ONLY_MEMBERS_WHO_JOINED_WHILE),
          getFunc = LibFury.SvGet(sv, "welcomeMailOnline"), setFunc = LibFury.SvSet(sv, "welcomeMailOnline"), default = d.welcomeMailOnline,
          disabled = function() return not sv.welcomeMail end },
        { type = "checkbox", name = GetString(SI_FURYSGUILDTOOLSET_SEND_THE_WELCOME_MAIL_AUTOMATICALLY),
          tooltip = GetString(SI_FURYSGUILDTOOLSET_SENDS_THE_WELCOME_MAIL_IN_THE),
          getFunc = LibFury.SvGet(sv, "welcomeMailAuto"), setFunc = LibFury.SvSet(sv, "welcomeMailAuto"), default = d.welcomeMailAuto,
          disabled = function() return not sv.welcomeMail end },
        { type = "editbox", name = GetString(SI_FURYSGUILDTOOLSET_WELCOME_MAIL_SUBJECT),
            tooltip = GetString(SI_FURYSGUILDTOOLSET_FOR_THE_GUILD_PICKED_ABOVE_ONLY_2),
          getFunc = function() local w = W(); return w and w.subject or MAIL_SUBJECT end, setFunc = function(v) SetW("subject", v) end,
              default = MAIL_SUBJECT,
          disabled = NotOn },
        { type = "editbox", name = GetString(SI_FURYSGUILDTOOLSET_WELCOME_MAIL_TEXT), isMultiline = true, isExtraWide = true,
          tooltip = GetString(SI_FURYSGUILDTOOLSET_FOR_THE_GUILD_PICKED_ABOVE_ONLY_3),
          getFunc = function() local w = W(); return w and w.body or MAIL_BODY end, setFunc = function(v) SetW("body", v) end,
              default = MAIL_BODY,
          disabled = NotOn },
    }
end

function Recruit:BuildSettings(options)
    local controls = {}
    for _, part in ipairs({ self:AdOptions(), self:TourOptions(), self:ScoreOptions(), self:InviteOptions(), self:NewMemberOptions(),
        self:WelcomeOptions() }) do
        for _, option in ipairs(part) do controls[#controls + 1] = option end
    end
    self:AppSettings(controls)   -- Applications log box
    -- On a page of its own, "Fury's Guild Toolset - Recruiting"; the main page points to it.
    self.panel = GT.Settings:AddPage("Recruit", GetString(SI_FURYSGUILDTOOLSET_RECRUITING), controls, true)
    GT.Settings:AddPointer(options, GetString(SI_FURYSGUILDTOOLSET_RECRUITING),
        GetString(SI_FURYSGUILDTOOLSET_ZONE_ADS_THE_ZONE_TOUR_WELCOMES),
        function() LibAddonMenu2:OpenToPanel(self.panel) end, function() return self.sv.enabled end)
end

function Recruit:OpenSettings()
    GT.Settings:ShowWindow(GetString(SI_FURYSGUILDTOOLSET_RECRUITING))
end
