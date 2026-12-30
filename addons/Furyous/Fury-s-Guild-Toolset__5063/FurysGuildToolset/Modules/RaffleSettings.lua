-- Raffle, settings page and the /gt raffle add and remove commands.

local GT = FurysGuildToolset
local U = GT.Util
local Raffle = GT.Raffle
local NiceDate, CONFIRM_SUBJECT, CONFIRM_BODY = Raffle.NiceDate, Raffle.CONFIRM_SUBJECT, Raffle.CONFIRM_BODY
local OLD_CONFIRM_SUBJECT, CONFIRM_MODES = Raffle.OLD_CONFIRM_SUBJECT, Raffle.CONFIRM_MODES
local CONFIRM_MODE_NAMES = Raffle.CONFIRM_MODE_NAMES

-- /gt raffle add @name 3 [reason], /gt raffle remove @name 3 [reason]
-- They change tickets in the raffle shown on the Raffle tab.

function Raffle:Slash(args)
    local verb, rest = args:match("^(%S+)%s*(.*)$")
    verb = verb and zo_strlower(verb) or ""
    if verb == "add" or verb == "remove" then
        local name, count, why = rest:match("^(%S+)%s+(%d+)%s*(.*)$")
        if not name then
            U.Print(GetString(SI_FURYSGUILDTOOLSET_USAGE_FGT_RAFFLE_NAME_3_OPTIONAL), verb)
            return
        end
        if not self.sv.enabled then
            U.Print(GetString(SI_FURYSGUILDTOOLSET_THE_RAFFLE_IS_TURNED_OFF_TURN))
            return
        end
        local r = self:Cur()
        local n = tonumber(count)
        if verb == "remove" then n = -n end
        local found, close = self:FindAccount(r, name)
        if found then
            self:AddTickets(r, found, n, why)
            return
        end
        local typed = U.NormalizeName(name)
        local hint = #close > 0
            and string.format(GetString(SI_FURYSGUILDTOOLSET_DID_YOU_MEAN_NAMES_NEW_PARAGRAPH), table.concat(close, ", ")) or ""
        U.Print(GetString(SI_FURYSGUILDTOOLSET_ISN_T_A_RAFFLE_BUYER_A), typed, #close > 0
            and string.format(GetString(SI_FURYSGUILDTOOLSET_DID_YOU_MEAN_NAMES), table.concat(close, ", ")) or "")
        GT.Actions.Confirm(GetString(SI_FURYSGUILDTOOLSET_UNKNOWN_ACCOUNT),
            string.format(GetString(SI_FURYSGUILDTOOLSET_ISN_T_A_RAFFLE_BUYER_A_2), typed, hint, typed), function()
            self:AddTickets(r, typed, n, why)
        end)
    elseif verb == "rehearse" or verb == "test" then
        self:RehearseShow(self:Cur())
    else
        GT.Report:Show("raffle")
    end
end

function Raffle:GuildChoices()
    local names, ids = { GetString(SI_FURYSGUILDTOOLSET_NO_GUILD) }, { 0 }
    for _, guildId in ipairs(U.GetGuildIds()) do
        names[#names + 1] = U.GuildName(guildId)
        ids[#ids + 1] = guildId
    end
    return names, ids
end

function Raffle:Started(r)
    local start = self:StartTime(r)
    return start ~= nil and GetTimeStamp() >= start
end

function Raffle:SetValue(r, key, value)
    r[key] = value
    if key == "guildId" or key == "useBank" then GT.History:CheckGuilds() end   -- see WantsHistoryGuild
    self:Dirty()
    GT.Report:RefreshIfShown()
end

function Raffle:SetStartText(r, text)
    text = zo_strtrim(text or "")
    if text ~= "" and not Raffle.ParseTime(text) then
        U.Print(GetString(SI_FURYSGUILDTOOLSET_TYPE_THE_START_AS_YYYY_MM))
        return
    end
    -- clicking into the box and out again is no change: a running or ended sale stays as it is
    if text == (r.startText or "") then return end
    r.startedAt = nil
    r.endedAt = nil
    self:SetValue(r, "startText", text)
    local start = Raffle.ParseTime(text)
    if start and r.endAt and start >= r.endAt then
        U.Alert(string.format(GetString(SI_FURYSGUILDTOOLSET_NOW_STARTS_AFTER_ITS_PICKED_END), self:Name(r), NiceDate(r.endAt)))
    end
end

-- The start and end are picked on a calendar (Core/DatePicker.lua).
local function RoundUp(ts, step)
    return math.ceil(ts / step) * step
end

function Raffle:RefreshSettings()
    if self.panel then CALLBACK_MANAGER:FireCallbacks("LAM-RefreshPanel", self.panel) end
end

function Raffle:PickStart(r)
    if r.draw then return end
    GT.DatePicker:Open({
        title = GetString(SI_FURYSGUILDTOOLSET_WHEN_TICKET_SALES_START),
        what = GetString(SI_FURYSGUILDTOOLSET_SALES_START),
        value = self:StartTime(r) or RoundUp(GetTimeStamp(), 900),
        check = function(ts)
            if r.endAt and ts >= r.endAt then
                return string.format(GetString(SI_FURYSGUILDTOOLSET_THAT_S_AFTER_SALES_END_PICK), NiceDate(r.endAt))
            end
        end,
        okText = GetString(SI_FURYSGUILDTOOLSET_SET_START),
        okTip = GetString(SI_FURYSGUILDTOOLSET_SALES_START_AT_THIS_DATE_AND),
        onPick = function(ts)
            self:SetStartText(r, os.date("%Y-%m-%d %H:%M", ts))
            U.Print(GetString(SI_FURYSGUILDTOOLSET_TICKET_SALES_START), self:Tag(r), NiceDate(ts))
            self:RefreshSettings()
        end,
    })
end

function Raffle:PickEnd(r)
    if r.draw then return end
    local start = self:StartTime(r)
    local now = GetTimeStamp()
    GT.DatePicker:Open({
        title = GetString(SI_FURYSGUILDTOOLSET_WHEN_TICKET_SALES_END),
        what = GetString(SI_FURYSGUILDTOOLSET_SALES_END),
        value = self:EndTime(r) or RoundUp(math.max(now, start or 0) + r.hours * 3600, 900),
        min = math.max(now, start or 0),
        check = function(ts)
            if ts <= GetTimeStamp() then
                return GetString(SI_FURYSGUILDTOOLSET_THAT_TIME_HAS_ALREADY_PASSED_PICK)
            end
            if start and ts <= start then
                return string.format(GetString(SI_FURYSGUILDTOOLSET_THAT_S_BEFORE_SALES_START_PICK), NiceDate(start))
            end
        end,
        okText = GetString(SI_FURYSGUILDTOOLSET_SET_END),
        okTip = GetString(SI_FURYSGUILDTOOLSET_TICKET_SALES_END_AT_THIS_DATE),
        onPick = function(ts) self:SetEnd(r, ts) end,
    })
end

function Raffle:SetEnd(r, ts)
    if r.draw then return end
    r.endedAt = nil
    r.endAt = ts
    self:Dirty()
    GT.Report:RefreshIfShown()
    U.Print(GetString(SI_FURYSGUILDTOOLSET_TICKET_SALES_END), self:Tag(r), NiceDate(ts))
    self:PrintWarnings(r)
    self:RefreshSettings()
end

-- The "Sales end" line in the raffle settings.
function Raffle:EndText(r)
    if r.draw then
        local finish = self:EndTime(r)
        return finish and string.format(GetString(SI_FURYSGUILDTOOLSET_DATE_THE_WINNERS_ARE_DRAWN), NiceDate(finish))
            or GetString(SI_FURYSGUILDTOOLSET_THE_WINNERS_ARE_DRAWN_2)
    end
    if r.endedAt then
        return string.format(GetString(SI_FURYSGUILDTOOLSET_ENDED_EARLY_PICK_A_NEW_END), NiceDate(r.endedAt))
    end
    if r.endAt then
        return string.format(GetString(SI_FURYSGUILDTOOLSET_DATE_YOUR_LOCAL_TIME), NiceDate(r.endAt))
    end
    local start = self:StartTime(r)
    if start then
        return string.format(GetString(SI_FURYSGUILDTOOLSET_HOURS_AFTER_THE_START_PICK_A), NiceDate(start + r.hours * 3600), r.hours)
    end
    return string.format(GetString(SI_FURYSGUILDTOOLSET_HOURS_AFTER_SALES_START_PICK_A), r.hours)
end

function Raffle:SetPrice(r, text)
    local price = tonumber((tostring(text or ""):gsub("[,%.%s]", "")))
    if not price or price < 1 or price > 10000000 or price ~= math.floor(price) then
        U.Print(GetString(SI_FURYSGUILDTOOLSET_TYPE_THE_TICKET_PRICE_AS_A))
        return
    end
    self:SetValue(r, "price", price)
    self:PrintWarnings(r)
end

-- The raffle settings have a page of their own, "Fury's Guild Toolset - Raffle", which New raffle and
-- Raffle settings open. Since 1.10.0 the main page only points to it.
function Raffle:BuildSettings(options)
    self.panel = GT.Settings:AddPage("Raffle", GetString(SI_FURYSGUILDTOOLSET_RAFFLE_2), self:SettingsControls(), false)
    GT.Settings:AddPointer(options, GetString(SI_FURYSGUILDTOOLSET_RAFFLE_2),
        GetString(SI_FURYSGUILDTOOLSET_TURNING_THE_RAFFLE_ON_PRIZES_TICKET),
        function() LibAddonMenu2:OpenToPanel(self.panel) end, function() return self.sv.enabled end)
end

function Raffle:OpenSettings()
    GT.Settings:ShowWindow(GetString(SI_FURYSGUILDTOOLSET_RAFFLE_2))
end

function Raffle:GeneralOptions()
    local sv = self.sv
    return {
        { type = "description", text = GetString(SI_FURYSGUILDTOOLSET_SELL_RAFFLE_TICKETS_FOR_GOLD_DEPOSITED) },
        { type = "checkbox", name = GetString(SI_FURYSGUILDTOOLSET_TURN_ON_THE_RAFFLE),
            tooltip = GetString(SI_FURYSGUILDTOOLSET_READS_GUILD_BANK_GOLD_DEPOSITS_THROUGH),
          getFunc = LibFury.SvGet(sv, "enabled"), setFunc = LibFury.SvSet(sv, "enabled"), default = false, requiresReload = true },
        { type = "checkbox", name = GetString(SI_FURYSGUILDTOOLSET_CHAT_LINE_WHEN_SOMEONE_BUYS_TICKETS),
            tooltip = GetString(SI_FURYSGUILDTOOLSET_PRINTS_A_LINE_IN_YOUR_CHAT),
          getFunc = LibFury.SvGet(sv, "buyNotice"), setFunc = LibFury.SvSet(sv, "buyNotice"), default = false },
        { type = "checkbox", name = GetString(SI_FURYSGUILDTOOLSET_WARN_WHEN_SALES_ARE_ENDING_SOON),
            tooltip = GetString(SI_FURYSGUILDTOOLSET_A_POP_UP_ONCE_PER_RAFFLE),
          getFunc = LibFury.SvGet(sv, "soonAlert"), setFunc = LibFury.SvSet(sv, "soonAlert"), default = false },
        { type = "slider", name = GetString(SI_FURYSGUILDTOOLSET_ENDING_SOON_THE_LAST_HOURS), min = 1, max = 48, step = 1,
            tooltip = GetString(SI_FURYSGUILDTOOLSET_HOW_MANY_HOURS_BEFORE_THE_END),
          getFunc = LibFury.SvGet(sv, "soonHours"), setFunc = LibFury.SvSet(sv, "soonHours"), default = 12 },
    }
end

function Raffle:ConfirmOptions()
    local sv = self.sv
    return {
        { type = "header", name = GetString(SI_FURYSGUILDTOOLSET_TICKET_CONFIRMATIONS),
            tip = GetString(SI_FURYSGUILDTOOLSET_A_MAIL_TO_EACH_TICKET_HOLDER) },
        { type = "checkbox", name = GetString(SI_FURYSGUILDTOOLSET_TICKET_CONFIRMATIONS),
            tooltip = GetString(SI_FURYSGUILDTOOLSET_LETS_TICKET_HOLDERS_KNOW_THEIR_ORDER),
          getFunc = function() return sv.confirm end,
              setFunc = function(v) sv.confirm = v; GT.Report:RefreshIfShown(); if v then self:ConfirmSoon() end end, default = false },
        { type = "dropdown", name = GetString(SI_FURYSGUILDTOOLSET_WHEN_A_PAYMENT_ARRIVES), choices = CONFIRM_MODE_NAMES,
            choicesValues = CONFIRM_MODES,
          tooltip = GetString(SI_FURYSGUILDTOOLSET_NOTHING_YOU_SEND_CONFIRMATIONS_WITH_THE),
          getFunc = function() return sv.confirmMode end,
          setFunc = function(v)
            if v == "auto" and sv.confirmMode ~= "auto" then sv.confirmSince = GetTimeStamp() end
            sv.confirmMode = v
          end, default = "link", disabled = function() return not sv.confirm end },
        { type = "editbox", name = GetString(SI_FURYSGUILDTOOLSET_CONFIRMATION_SUBJECT),
            tooltip = GetString(SI_FURYSGUILDTOOLSET_THE_MAIL_S_SUBJECT_KEEP_IT),
          getFunc = function() return (sv.confirmSubject ~= "" and sv.confirmSubject ~= OLD_CONFIRM_SUBJECT) and sv.confirmSubject
              or CONFIRM_SUBJECT end,
          setFunc = function(v) sv.confirmSubject = (zo_strtrim(v or "") == "" or v == CONFIRM_SUBJECT) and "" or v end,
              default = CONFIRM_SUBJECT,
          disabled = function() return not sv.confirm end },
        { type = "editbox", name = GetString(SI_FURYSGUILDTOOLSET_CONFIRMATION_TEXT), isMultiline = true, isExtraWide = true,
          tooltip = GetString(SI_FURYSGUILDTOOLSET_NAME_THEIR_NAME_TICKETS_HOW_MANY),
          getFunc = function() return sv.confirmBody ~= "" and sv.confirmBody or CONFIRM_BODY end,
          setFunc = function(v) sv.confirmBody = (zo_strtrim(v or "") == "" or v == CONFIRM_BODY) and "" or v end, default = CONFIRM_BODY,
          disabled = function() return not sv.confirm end },
    }
end

function Raffle:ShowOptions()
    local sv = self.sv
    return {
        { type = "header", name = GetString(SI_FURYSGUILDTOOLSET_DRAW_SHOW),
            tip = GetString(SI_FURYSGUILDTOOLSET_THE_COUNTDOWN_SPINNING_NAMES_AND_SOUNDS) },
        { type = "checkbox", name = GetString(SI_FURYSGUILDTOOLSET_DRAW_SHOW),
            tooltip = GetString(SI_FURYSGUILDTOOLSET_WHEN_YOU_DRAW_THE_WINNERS_A),
          getFunc = LibFury.SvGet(sv, "show"), setFunc = LibFury.SvSet(sv, "show"), default = false },
        { type = "slider", name = GetString(SI_FURYSGUILDTOOLSET_DRAW_SHOW_COUNTDOWN_SECONDS), min = 0, max = 10, step = 1,
            tooltip = GetString(SI_FURYSGUILDTOOLSET_COUNTDOWN_BEFORE_EACH_WINNER_0_NO),
          getFunc = LibFury.SvGet(sv, "showCountdown"), setFunc = LibFury.SvSet(sv, "showCountdown"), default = 5,
              disabled = function() return not sv.show end },
        { type = "slider", name = GetString(SI_FURYSGUILDTOOLSET_DRAW_SHOW_SPINNING_NAMES_SECONDS), min = 1, max = 10, step = 1,
            tooltip = GetString(SI_FURYSGUILDTOOLSET_HOW_LONG_THE_BUYERS_NAMES_SPIN),
          getFunc = LibFury.SvGet(sv, "showSpin"), setFunc = LibFury.SvSet(sv, "showSpin"), default = 4,
              disabled = function() return not sv.show end },
        { type = "checkbox", name = GetString(SI_FURYSGUILDTOOLSET_DRAW_SHOW_SOUNDS),
            tooltip = GetString(SI_FURYSGUILDTOOLSET_A_TICK_FOR_EACH_SECOND_OF),
          getFunc = LibFury.SvGet(sv, "showSound"), setFunc = LibFury.SvSet(sv, "showSound"), default = true,
              disabled = function() return not sv.show end },
        { type = "checkbox", name = GetString(SI_FURYSGUILDTOOLSET_DRAW_SHOW_OPEN_IN_FULL_SCREEN),
            tooltip = GetString(SI_FURYSGUILDTOOLSET_THE_DRAW_SHOW_COVERS_THE_WHOLE),
          getFunc = function() return sv.showFull end,
              setFunc = function(v) sv.showFull = v; if self.showState then self:ShowLayout() end end, default = false,
              disabled = function() return not sv.show end },
        { type = "button", name = GetString(SI_FURYSGUILDTOOLSET_REHEARSE_DRAW_SHOW),
            tooltip = GetString(SI_FURYSGUILDTOOLSET_PLAYS_THE_DRAW_SHOW_WITH_PRETEND),
          func = function() self:RehearseShow(self:Cur()) end },
    }
end

-- Every control here works on the raffle shown on the Raffle tab.
function Raffle:SaleOptions()
    local function R() return self:Cur() end
    local function Locked() return R().draw ~= nil end
    local function SalesLocked() return R().draw ~= nil or self:Started(R()) end
    local names, ids = self:GuildChoices()
    return {
        { type = "header", name = GetString(SI_FURYSGUILDTOOLSET_PRIZES_PRICE_AND_SALE_TIMES),
            tip = GetString(SI_FURYSGUILDTOOLSET_THE_RAFFLE_YOU_ARE_SETTING_UP) },
        { type = "description", title = GetString(SI_FURYSGUILDTOOLSET_SETTING_UP), text = function()
            local r = R()
            return string.format("%s (%s)%s", self:Name(r), self:StatusShort(r), self:Multi()
                and string.format(GetString(SI_FURYSGUILDTOOLSET_RAFFLE_OF_SWITCH_WITH_NEW_OTHER), self:IndexOf(r), #self.sv.raffles) or "")
          end },
        { type = "editbox", name = GetString(SI_FURYSGUILDTOOLSET_RAFFLE_NAME_OPTIONAL),
            tooltip = GetString(SI_FURYSGUILDTOOLSET_SHOWN_IN_YOUR_LISTS_AND_CHAT),
          getFunc = function() return R().name end, setFunc = function(v) self:SetValue(R(), "name", zo_strtrim(v or "")) end },
        { type = "dropdown", name = GetString(SI_FURYSGUILDTOOLSET_RAFFLE_GUILD), choices = names, choicesValues = ids,
            tooltip = GetString(SI_FURYSGUILDTOOLSET_THE_GUILD_WHOSE_BANK_DEPOSITS_BUY),
          getFunc = function() return R().guildId end, setFunc = function(v) self:SetValue(R(), "guildId", v) end, disabled = SalesLocked },
        { type = "checkbox", name = GetString(SI_FURYSGUILDTOOLSET_GUILD_BANK_DEPOSITS_BUY_TICKETS),
            tooltip = GetString(SI_FURYSGUILDTOOLSET_GOLD_DEPOSITED_INTO_THE_RAFFLE_GUILD),
          getFunc = function() return R().useBank end, setFunc = function(v) self:SetValue(R(), "useBank", v) end, disabled = SalesLocked },
        { type = "checkbox", name = GetString(SI_FURYSGUILDTOOLSET_MAILED_GOLD_BUYS_TICKETS),
            tooltip = GetString(SI_FURYSGUILDTOOLSET_GOLD_MAILED_TO_YOU_DURING_THE),
          getFunc = function() return R().useMail end, setFunc = function(v) self:SetValue(R(), "useMail", v) end, disabled = SalesLocked },
        { type = "editbox", name = GetString(SI_FURYSGUILDTOOLSET_MAIL_SUBJECT_KEYWORD),
            tooltip = GetString(SI_FURYSGUILDTOOLSET_EMPTY_THE_DEFAULT_EVERY_MAIL_WITH),
          getFunc = function() return R().mailSubject end,
              setFunc = function(v) self:SetValue(R(), "mailSubject", zo_strtrim(v or "")); self:PrintWarnings(R()) end,
                  disabled = Locked },
        { type = "editbox", name = GetString(SI_FURYSGUILDTOOLSET_PRIZES_ONE_PER_LINE_OR_SEPARATE), isMultiline = true,
            tooltip = GetString(SI_FURYSGUILDTOOLSET_ONE_PRIZE_PER_WINNER_IN_ORDER),
          getFunc = function() return R().prize end, setFunc = function(v) self:SetPrizes(R(), v) end, disabled = Locked },
        { type = "editbox", name = GetString(SI_FURYSGUILDTOOLSET_TICKET_PRICE_GOLD),
            tooltip = GetString(SI_FURYSGUILDTOOLSET_GOLD_PER_TICKET_ANY_WHOLE_NUMBER),
          getFunc = function() return tostring(R().price) end, setFunc = function(v) self:SetPrice(R(), v) end, disabled = SalesLocked },
        { type = "slider", name = GetString(SI_FURYSGUILDTOOLSET_NUMBER_OF_WINNERS), min = 1, max = 20, step = 1,
            tooltip = GetString(SI_FURYSGUILDTOOLSET_HOW_MANY_TICKETS_TO_DRAW_ONE),
          getFunc = function() return R().winners end, setFunc = function(v) self:SetValue(R(), "winners", v) end, disabled = Locked },
        { type = "checkbox", name = GetString(SI_FURYSGUILDTOOLSET_ONE_WIN_PER_PERSON),
            tooltip = GetString(SI_FURYSGUILDTOOLSET_ON_ONCE_SOMEONE_WINS_THEIR_OTHER),
          getFunc = function() return R().oneWin end, setFunc = function(v) self:SetValue(R(), "oneWin", v) end, disabled = Locked },
        { type = "slider", name = GetString(SI_FURYSGUILDTOOLSET_MOST_TICKETS_PER_PERSON_0_NO), min = 0, max = 1000, step = 1,
            tooltip = GetString(SI_FURYSGUILDTOOLSET_GOLD_OVER_THE_LIMIT_SHOWS_AS),
          getFunc = function() return R().maxTickets end, setFunc = function(v) self:SetValue(R(), "maxTickets", v) end,
              disabled = Locked },
        { type = "editbox", name = GetString(SI_FURYSGUILDTOOLSET_START_YYYY_MM_DD_HH_MM),
            tooltip = GetString(SI_FURYSGUILDTOOLSET_WHEN_SALES_START_IN_YOUR_LOCAL),
          getFunc = function() return R().startText end, setFunc = function(v) self:SetStartText(R(), v) end, disabled = Locked },
        { type = "button", name = GetString(SI_FURYSGUILDTOOLSET_PICK_START_DATE_AND_TIME),
            tooltip = GetString(SI_FURYSGUILDTOOLSET_OPENS_A_CALENDAR_CLICK_A_DAY),
          func = function() self:PickStart(R()) end, disabled = Locked },
        { type = "description", title = GetString(SI_FURYSGUILDTOOLSET_SALES_END), text = function() return self:EndText(R()) end },
        { type = "button", name = GetString(SI_FURYSGUILDTOOLSET_PICK_END_DATE_AND_TIME),
            tooltip = GetString(SI_FURYSGUILDTOOLSET_OPENS_A_CALENDAR_CLICK_A_DAY_2),
          func = function() self:PickEnd(R()) end, disabled = Locked },
    }
end

function Raffle:SettingsControls()
    local controls = {}
    for _, part in ipairs({ self:GeneralOptions(), self:ConfirmOptions(), self:ShowOptions(), self:SaleOptions() }) do
        for _, option in ipairs(part) do controls[#controls + 1] = option end
    end
    return controls
end

function Raffle:IndexOf(r)
    for i, o in ipairs(self.sv.raffles) do if o == r then return i end end
    return 0
end
