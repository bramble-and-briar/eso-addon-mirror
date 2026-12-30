-- History tab: the line over the list, the drop-downs, the quick views and the export. See HistoryTab.lua.

local GT = FurysGuildToolset
local U = GT.Util
local HT = GT.HistoryTab
local I = HT.inner
local MAX_ROWS_SHOWN, COLOR_OUT, COLOR_DIM, CATS, CAT_BY_ID = I.MAX_ROWS_SHOWN, I.COLOR_OUT, I.COLOR_DIM, I.CATS, I.CAT_BY_ID
local TYPE_CHOICES, WHEN, VIEWS, FindChoice, ItemName, Plain = I.TYPE_CHOICES, I.WHEN, I.VIEWS, I.FindChoice, I.ItemName, I.Plain
local TypeLabel, Details, TEXT_CATS, Number = I.TypeLabel, I.Details, I.TEXT_CATS, I.Number

local function Clean(value)
    return (tostring(value or ""):gsub("[\t\n]", " "))
end

-- Top line

function HT:FilterWords()
    local f = self.filter
    local cat = CAT_BY_ID[f.cat]
    local choice = FindChoice(TYPE_CHOICES[f.cat], f.type)
    local _, _, when = self:TimeRange()
    local what = cat.label
    if choice.id ~= "all" then what = what .. ": " .. choice.label end
    return string.format("%s, %s, %s", what, when, GT.Report.GuildsText(self.filter.guildId, GetString(SI_FURYSGUILDTOOLSET_ALL_GUILDS_2)))
end

-- The oldest event in the History log, for "Log goes back to".
function HT:OldestLogged()
    return GT.Report:Cached("log:oldest", function()
        -- Ask GuildShown once per guild, not once per entry (was 0.6 s)
        local oldest, shown = nil, {}
        for _, e in ipairs(self.log.entries) do
            local s = shown[e.g]
            if s == nil then s = GT.Report.GuildShown(self.filter.guildId, e.g); shown[e.g] = s end
            if s and (not oldest or e.ts < oldest) then oldest = e.ts end
        end
        return oldest
    end)
end

-- Of the stacks taken in a list: how many, how many came back whole, how many partly.
local function ReturnCounts(list, returns)
    local taken, whole, part = 0, 0, 0
    for _, e in ipairs(list) do
        local state = e.t == "item_out" and I.EventLog.ReturnState(returns.byEntry[e])
        if e.t == "item_out" then taken = taken + 1 end
        if state == "whole" then
            whole = whole + 1
        elseif state == "partial" then
            part = part + 1
        end
    end
    return taken, whole, part
end

function HT:Summary()
    local f = self.filter
    local view = self:View()
    local count
    if view == "taken" then
        local taken, back = 0, 0
        for _, m in ipairs(self:TakenList()) do taken = taken + m.taken; back = back + m.back end
        count = string.format(GetString(SI_FURYSGUILDTOOLSET_ITEMS_TAKEN_PUT_BACK_KEPT_MEMBER),
            Number(taken), Number(back), COLOR_OUT, Number(taken - back), #self:TakenList())
    elseif view == "members" then
        count = string.format(GetString(SI_FURYSGUILDTOOLSET_MEMBERS_2), #self:MemberList())
    elseif view == "days" then
        count = string.format(GetString(SI_FURYSGUILDTOOLSET_DAYS), #self:DayList())
    elseif view == "sellers" then
        count = string.format(GetString(SI_FURYSGUILDTOOLSET_SELLERS), #self:SellerList())
    elseif f.cat == "trader" then
        local list, gold, tax = self:Filtered(), 0, 0
        for _, e in ipairs(list) do gold = gold + (e.amount or 0); tax = tax + (e.tax or 0) end
        count = string.format(GetString(#list == 1 and SI_FURYSGUILDTOOLSET_PAID_TAX_1_SALE or SI_FURYSGUILDTOOLSET_PAID_TAX_N_SALES),
            Number(#list), U.FormatGold(gold), U.FormatGold(tax))
    else
        local list = self:Filtered()
        count = string.format(GetString(#list == 1 and SI_FURYSGUILDTOOLSET_N_EVENT_ONE_NUM or SI_FURYSGUILDTOOLSET_N_EVENTS_NUM),
            Number(#list))
        if f.cat == "items" and f.type ~= "notback" and f.type ~= "back" then
            local taken, whole, part = ReturnCounts(list, self.log:GetReturns())
            if taken > 0 then
                count = string.format(GetString(SI_FURYSGUILDTOOLSET_STACKS_TAKEN_PUT_BACK_WHOLE_PARTLY), count, taken, whole, part,
                    taken - whole - part)
            end
        end
        if #list > MAX_ROWS_SHOWN then
            count = count .. string.format(GetString(SI_FURYSGUILDTOOLSET_NEWEST_SHOWN), Number(MAX_ROWS_SHOWN))
        end
    end
    local text = string.format("%s: %s.", self:FilterWords(), count)
    -- A search left in the box filters every category, so say so up front.
    local search = zo_strtrim(f.search or "")
    if search ~= "" then
        text = string.format(GetString(SI_FURYSGUILDTOOLSET_ONLY_EVENTS_MATCHING_THE_SEARCH_BOX), COLOR_OUT, search, text)
    end
    local categories = self:LiveCategories()
    if #categories > 0 then
        local note = self:LiveNote(self:GuildIds(), categories)
        if note ~= "" then text = text .. "  " .. note end
    end
    if f.cat == "all" or f.cat == "roster" or f.cat == "items" or f.cat == "gold" then
        local oldest = self:OldestLogged()
        if oldest then
            text = text .. string.format(GetString(SI_FURYSGUILDTOOLSET_LOG_GOES_BACK_TO), COLOR_DIM, os.date("%Y-%m-%d", oldest))
        end
    end
    return text
end

function HT:EmptyText()
    if not GT.History:IsCaughtUp(GUILD_HISTORY_EVENT_CATEGORY_BANKED_ITEM) then
        return GetString(SI_FURYSGUILDTOOLSET_GUILD_HISTORY_IS_STILL_LOADING_EVENTS)
    end
    local search = zo_strtrim(self.filter.search or "")
    if search ~= "" then
        return string.format(GetString(SI_FURYSGUILDTOOLSET_NOTHING_HERE_MATCHES_THE_SEARCH_CLICK), search)
    end
    return GetString(SI_FURYSGUILDTOOLSET_NO_EVENTS_MATCH_TRY_ANOTHER_CATEGORY)
end

-- Category row and drop-downs

local function Menu(button, entries, current, onPick)
    ClearMenu()
    for _, entry in ipairs(entries) do
        AddCustomMenuItem(GT.Report.Pick(entry.label, entry.id == current), function() onPick(entry) end)
    end
    ShowMenu(button)
end

-- The category row is one drop-down now, first in the footer. Auto shows its count of new entries.
function HT:CategoryButton()
    local n = GT.AutoLog:CountNew()
    local choices = {}
    for _, cat in ipairs(CATS) do
        local c = { id = cat.id, label = cat.label }
        if cat.id == "auto" and n > 0 then
            c.label = string.format(GetString(SI_FURYSGUILDTOOLSET_AUTO_NEW), n)
        end
        choices[#choices + 1] = c
    end
    return GT.Report.ChoiceButton(GetString(SI_FURYSGUILDTOOLSET_CATEGORY), choices, self.filter.cat,
        function()
            local lines = { GetString(SI_FURYSGUILDTOOLSET_WHICH_PART_OF_THE_GUILD_HISTORY) }
            for _, cat in ipairs(CATS) do lines[#lines + 1] = cat.label .. ": " .. cat.tip end
            return table.concat(lines, "\n\n")
        end,
        function(id) self:SetCategory(id) end)
end

-- Quick views: one click sets every filter for a common question.
local QUICK = {
    { label = GetString(SI_FURYSGUILDTOOLSET_WITHDRAWALS_NOT_PUT_BACK_7_DAYS),
        tip = GetString(SI_FURYSGUILDTOOLSET_BANK_ITEMS_TAKEN_AND_NEVER_PUT),
      set = { cat = "items", type = "notback", when = "7", view = "events" } },
    { label = GetString(SI_FURYSGUILDTOOLSET_TAKEN_PUT_BACK_SUMMARY_7_DAYS),
        tip = GetString(SI_FURYSGUILDTOOLSET_PER_MEMBER_AND_ITEM_TAKEN_PUT),
      set = { cat = "items", type = "all", when = "7", view = "taken" } },
    { label = GetString(SI_FURYSGUILDTOOLSET_TAKEN_PUT_BACK_SUMMARY_30_DAYS), tip = GetString(SI_FURYSGUILDTOOLSET_THE_SAME_OVER_30_DAYS),
      set = { cat = "items", type = "all", when = "30", view = "taken" } },
    { label = GetString(SI_FURYSGUILDTOOLSET_GOLD_DEPOSITS_7_DAYS), tip = GetString(SI_FURYSGUILDTOOLSET_WHO_PUT_GOLD_IN_THE_BANK),
      set = { cat = "gold", type = "in", when = "7", view = "events" } },
    { label = GetString(SI_FURYSGUILDTOOLSET_GOLD_DEPOSITS_PER_MEMBER_30_DAYS),
        tip = GetString(SI_FURYSGUILDTOOLSET_GOLD_IN_AND_OUT_PER_MEMBER),
      set = { cat = "gold", type = "in", when = "30", view = "members" } },
    { label = GetString(SI_FURYSGUILDTOOLSET_JOINED_7_DAYS), tip = GetString(SI_FURYSGUILDTOOLSET_EVERYONE_WHO_JOINED_IN_THE_LAST),
      set = { cat = "roster", type = "join", when = "7", view = "events" } },
    { label = GetString(SI_FURYSGUILDTOOLSET_LEFT_AND_KICKED_30_DAYS), tip = GetString(SI_FURYSGUILDTOOLSET_LEAVES_AND_KICKS_LAST_30_DAYS),
      set = { cat = "roster", type = "all", when = "30", view = "days" } },
    { label = GetString(SI_FURYSGUILDTOOLSET_PROMOTIONS_AND_DEMOTIONS_30_DAYS),
        tip = GetString(SI_FURYSGUILDTOOLSET_RANK_CHANGES_LAST_30_DAYS),
      set = { cat = "roster", type = "ranks", when = "30", view = "events" } },
    { label = GetString(SI_FURYSGUILDTOOLSET_KICKS_AND_BLACKLIST_90_DAYS),
        tip = GetString(SI_FURYSGUILDTOOLSET_KICKS_AND_BLACKLIST_CHANGES_LAST_90),
      set = { cat = "roster", type = "kickbl", when = "90", view = "events" } },
    { label = GetString(SI_FURYSGUILDTOOLSET_TRADER_BIDS_AND_HIRES_90_DAYS),
        tip = GetString(SI_FURYSGUILDTOOLSET_THE_GUILD_S_HIRED_TRADER_BIDS),
      set = { cat = "gold", type = "trader", when = "90", view = "events" } },
    { label = GetString(SI_FURYSGUILDTOOLSET_TRADER_SALES_TODAY), tip = GetString(SI_FURYSGUILDTOOLSET_EVERY_SALE_AT_THE_GUILD_S_2),
      set = { cat = "trader", type = "all", when = "today", view = "events" } },
    { label = GetString(SI_FURYSGUILDTOOLSET_BANK_ACTIVITY_PER_DAY_30_DAYS),
        tip = GetString(SI_FURYSGUILDTOOLSET_ITEMS_AND_GOLD_IN_AND_OUT),
      set = { cat = "all", type = "all", when = "30", view = "days" } },
}

function HT:QuickTip()
    local lines = { GetString(SI_FURYSGUILDTOOLSET_READY_MADE_SETUPS_FOR_COMMON_QUESTIONS) }
    for i, q in ipairs(QUICK) do lines[#lines + 1] = string.format("%d. %s", i, q.label) end
    lines[#lines + 1] = GetString(SI_FURYSGUILDTOOLSET_AT_THE_BOTTOM_CLEAR_FILTERS_BACK)
    return table.concat(lines, "\n")
end

function HT:ShowQuickViews(button)
    ClearMenu()
    for _, q in ipairs(QUICK) do
        AddCustomMenuItem(q.label, function() self:ApplyQuick(q) end)
    end
    -- What the More button had, so the footer keeps room for the drop-downs.
    AddCustomMenuItem("-", function() end)
    AddCustomMenuItem(GetString(SI_FURYSGUILDTOOLSET_CLEAR_FILTERS), function()
        self:ResetFilters()
        self:Redraw()
    end)
    if #self:LiveCategories() > 0 then
        AddCustomMenuItem(GetString(SI_FURYSGUILDTOOLSET_RELOAD_FROM_LIBHISTOIRE), function() self:ReloadLive() end)
    end
    ShowMenu(button)
end

function HT:ApplyQuick(q)
    local f = self.filter
    for k, v in pairs(q.set) do f[k] = v end
    f.sortKey, f.sortDesc = nil, nil
    self:Redraw()
end

-- Footer and export

function HT:WhenLabel()
    local f = self.filter
    if f.when == "custom" then
        local from, to = self:TimeRange()
        return string.format(GetString(SI_FURYSGUILDTOOLSET_TO_3), os.date("%m-%d", from), os.date("%m-%d", to))
    end
    return FindChoice(WHEN, f.when).label
end

function HT:Footer()
    local f = self.filter
    return {
        { label = string.format(GetString(SI_FURYSGUILDTOOLSET_TYPE_CHOICE), FindChoice(TYPE_CHOICES[f.cat], f.type).label), width = 250,
          filter = true,
          tip = string.format(GetString(SI_FURYSGUILDTOOLSET_WHICH_EVENTS_OF_TO_SHOW), CAT_BY_ID[f.cat].label),
          fn = function(button)
              Menu(button, TYPE_CHOICES[f.cat], f.type, function(choice)
                  f.type = choice.id
                  self:Redraw()
              end)
          end },
        { label = string.format(GetString(SI_FURYSGUILDTOOLSET_WHEN_CHOICE), self:WhenLabel()), width = 180, filter = true,
          tip = GetString(SI_FURYSGUILDTOOLSET_HOW_FAR_BACK_TO_LOOK_CLICK),
          fn = function(button)
              Menu(button, WHEN, f.when, function(choice)
                  if choice.id == "custom" then
                      self:PickDates()
                  else
                      f.when = choice.id
                      self:Redraw()
                  end
              end)
          end },
        GT.Report.GuildChoiceButton(f.guildId, GetString(SI_FURYSGUILDTOOLSET_WHICH_GUILDS_TO_SHOW), function(value) f.guildId = value end,
            true),
        { label = GetString(SI_FURYSGUILDTOOLSET_VIEW_2) .. FindChoice(VIEWS, self:View()).label, width = 180, filter = true,
          tip = function()
              local lines = { string.format(GetString(SI_FURYSGUILDTOOLSET_HOW_TO_SHOW_CATEGORY_CLICK_TO_PICK), CAT_BY_ID[f.cat].label) }
              for _, v in ipairs(self:ViewChoices()) do lines[#lines + 1] = v.label .. ": " .. v.tip end
              return table.concat(lines, "\n")
          end,
          fn = function(button) Menu(button, self:ViewChoices(), self:View(), function(v) self:SetView(v.id) end) end },
        { label = GetString(SI_FURYSGUILDTOOLSET_QUICK_VIEWS), width = 130, menu = true, tip = function() return self:QuickTip() end,
          fn = function(button) self:ShowQuickViews(button) end },
    }
end

function HT:ExportLines()
    local view = self:View()
    local cat = self.filter.cat
    local lines = {}
    if view == "taken" then
        lines[1] = "Member\tGuild\tItem\tTaken\tStacks\tPut back\tKept\tOther deposits\tLast"
        for _, m in ipairs(self:TakenList()) do
            lines[#lines + 1] = table.concat({ Clean(m.who), Clean(U.GuildName(m.g)), Clean(ItemName(m.link)), m.taken, m.stacks,
                m.back, m.kept, m.gave, U.FormatDate(m.last) }, "\t")
        end
    elseif view == "members" then
        lines[1] = "Guild\tMember\tStacks withdrawn\tStacks put back whole\tStacks put back partly\tItems withdrawn\tItems " ..
            "deposited\tGold withdrawn\tGold deposited\tEvents\tLast activity"
        for _, m in ipairs(self:MemberList()) do
            lines[#lines + 1] = table.concat({ Clean(U.GuildName(m.g)), Clean(m.who), m.stacks, m.whole, m.part, m.itemsOut, m.itemsIn,
                m.goldOut, m.goldIn, m.count, U.FormatDate(m.last) }, "\t")
        end
    elseif view == "days" then
        lines[1] = "Day\tEvents\tItems taken\tItems kept\tItems given\tGold in\tGold out\tJoined\tLeft or kicked"
        for _, d in ipairs(self:DayList()) do
            lines[#lines + 1] = table.concat({ os.date("%Y-%m-%d", d.day), d.count, d.itemsOut, d.kept, d.itemsIn, d.goldIn, d.goldOut,
                    d.joined, d.left },
                "\t")
        end
    elseif view == "sellers" then
        lines[1] = "Seller\tGuild\tSales\tItems sold\tGold\tTax\tLast sale"
        for _, m in ipairs(self:SellerList()) do
            lines[#lines + 1] = table.concat({ Clean(m.who), Clean(U.GuildName(m.g)), m.count, m.items, m.gold, m.tax,
                    U.FormatDate(m.last) },
                "\t")
        end
    elseif cat == "trader" then
        lines[1] = "Date\tGuild\tSeller\tBuyer\tItem\tQuantity\tPrice\tTax"
        for _, e in ipairs(self:EventList()) do
            lines[#lines + 1] = table.concat({ U.FormatDate(e.ts), Clean(U.GuildName(e.g)), Clean(e.who), Clean(e.target),
                Clean(ItemName(e.link)), e.qty or "", e.amount or "", e.tax or "" }, "\t")
        end
    elseif TEXT_CATS[cat] then
        lines[1] = "Date\tGuild\tMember\tWhat happened"
        for _, e in ipairs(self:EventList()) do
            lines[#lines + 1] = table.concat({ U.FormatDate(e.ts), Clean(U.GuildName(e.g)), Clean(e.who),
                    Clean(Plain(e.text or Details(e))) },
                "\t")
        end
    else
        lines[1] = "Date\tGuild\tEvent\tMember\tTarget\tItem\tQuantity\tGold\tRank\tReturned\tReturned by\tDetails"
        local returns = self.log:GetReturns()
        for _, e in ipairs(self:EventList()) do
            local r, returned, returnedBy = returns.byEntry[e], "", ""
            if e.t == "item_out" then
                returned = r and r.returned or 0
                returnedBy = r and r.lastTs and U.FormatDate(r.lastTs) or ""
            elseif e.t == "item_in" and r then
                returned = "put back " .. r.returnQty
            end
            local details = e.text and Plain(e.text) or (e.kiosk or (e.t == "sale" and e.tax and ("tax " .. e.tax)) or "")
            lines[#lines + 1] = table.concat({ U.FormatDate(e.ts), Clean(U.GuildName(e.g)), TypeLabel(e),
                Clean(e.who), Clean(e.target), Clean(e.link and ItemName(e.link) or ""),
                e.qty or "", e.amount or "", Clean(e.rank), returned, returnedBy, Clean(details) }, "\t")
        end
    end
    return lines
end
