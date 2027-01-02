-- Trader bidding: travel to a trader with the game's own jumps, free ways first. See TraderBids.lua.

local GT = FurysGuildToolset
local U = GT.Util
local TB = GT.TraderBids
local I = TB.inner
local TW, Plans = I.TW, I.Plans

-- Travel to a trader with the game's own jumps, free ways first. Wayshrine travel that costs gold
-- asks first.

-- The known wayshrine in the zone that the trader's spot is named after, else any known one there.
local function Wayshrine(zoneId, spot)
    local want = zo_strlower(spot or "")
    want = (want:gsub(" outlaws refuge$", ""))
    want = (want:gsub("^%a+ of ", ""))
    want = (want:gsub(" wayshrine$", ""))
    return LibFury.WayshrineIn(zoneId, function(name)
        if want == "" then return nil end
        local short = (name:gsub(" wayshrine$", ""))
        if short == want then return "exact" end
        return (zo_plainstrfind(short, want) or zo_plainstrfind(want, short)) and "near" or nil
    end)
end

-- I.atNode: the wayshrine you stand at while its map is open. The game ignores travel to it, so say so.
local function AlreadyThere(nodeIndex, shrine, info)
    if not nodeIndex or nodeIndex ~= I.atNode then return false end
    U.Print(GetString(SI_FURYSGUILDTOOLSET_YOU_RE_ALREADY_AT_THE_WAYSHRINE), shrine, info.name, info.spot)
    return true
end

local TravelCost = LibFury.TravelCost

local function PaidPort(info, zoneId)
    local nodeIndex, shrine = Wayshrine(zoneId, info.spot)
    if not nodeIndex then
        U.Print(GetString(SI_FURYSGUILDTOOLSET_NOBODY_YOU_CAN_JUMP_TO_FOR), info.zone)
        return
    end
    if AlreadyThere(nodeIndex, shrine, info) then return end
    local cost = TravelCost()
    GT.Theme.Confirm(GetString(SI_FURYSGUILDTOOLSET_TRAVEL_COSTS_GOLD),
        string.format(GetString(SI_FURYSGUILDTOOLSET_NOBODY_YOU_CAN_JUMP_TO_FOR_2),
        info.zone, shrine, cost and U.FormatGold(cost) or "gold", info.name, info.spot), nil, function()
        TB:Traveling(info)
        FastTravelToNode(nodeIndex)
    end)
end

-- A free trip to a trader's zone (LibFury tries the ways); without one, the paid wayshrine.
local function FreePort(info, zoneId)
    local trip = {}
    function trip.Going(way)
        if way.stone then
            U.Print(GetString(SI_FURYSGUILDTOOLSET_NOBODY_TO_PORT_TO_IN_PORTING), info.zone, way.key,
                zo_strformat("<<C:1>>", GetZoneNameById(way.zoneId)), info.zone, info.name, info.spot)
        else
            U.Print(GetString(SI_FURYSGUILDTOOLSET_PORTING_TO_FOR_FREE_THROUGH), info.zone, info.name, info.spot, way.key)
        end
        TB:Traveling(info)
    end
    function trip.Failed(way, reason)
        U.Print(GetString(SI_FURYSGUILDTOOLSET_COULDN_T_TRAVEL_TO), way.key,
            reason or GetString(SI_FURYSGUILDTOOLSET_THE_TRAVEL_DIDN_T_START))
    end
    function trip.Stopped() U.Print(GetString(SI_FURYSGUILDTOOLSET_THE_GAME_GAVE_THE_SAME_ANSWER)) end
    function trip.NoWay() PaidPort(info, zoneId) end
    LibFury.FreeTrip(zoneId, trip)
end

function TB:Port(text)
    local info = self:Info(text)
    if not info then
        U.Print(GetString(SI_FURYSGUILDTOOLSET_GUILD_TOOLSET_DOESN_T_KNOW_WHERE), TB.Name(text)
            or GetString(SI_FURYSGUILDTOOLSET_THAT_TRADER))
        return
    end
    local zoneId = LibFury.ZoneIdByName(info.zone)
    if not zoneId then
        U.Print(GetString(SI_FURYSGUILDTOOLSET_COULDN_T_FIND_THE_ZONE), info.zone)
        return
    end
    if GetInteractionType() == INTERACTION_FAST_TRAVEL then
        local nodeIndex, shrine = Wayshrine(zoneId, info.spot)
        if AlreadyThere(nodeIndex, shrine, info) then return end
        if nodeIndex then
            U.Print(GetString(SI_FURYSGUILDTOOLSET_TRAVELING_TO_IN_FOR_FREE_FROM), shrine, info.zone, info.name, info.spot)
            self:Traveling(info)
            FastTravelToNode(nodeIndex)
            return
        end
    end
    FreePort(info, zoneId)
end

-- Next trader: the first one on your list that has no bid in yet or a bid under your plan.
function TB:NextTrader(guildId)
    if not guildId then
        U.Print(GetString(SI_FURYSGUILDTOOLSET_PICK_ONE_GUILD_IN_THE_TRADER))
        return
    end
    self:AskBids(guildId, function()
        for _, row in ipairs((self:Compare(guildId))) do
            if row.rank and (not row.placed or row.placed < row.planned) then
                local amount = row.planned > 0 and U.FormatGold(row.planned) or GetString(SI_FURYSGUILDTOOLSET_NO_PLANNED_AMOUNT_YET)
                if row.placed then
                    U.Print(GetString(SI_FURYSGUILDTOOLSET_NEXT_RAISE_FROM_TO_FOR), row.rank, row.name, self:Place(row.name),
                        U.FormatGold(row.placed), amount, U.GuildName(guildId))
                else
                    U.Print(GetString(SI_FURYSGUILDTOOLSET_NEXT_FOR), row.rank, row.name, self:Place(row.name), amount,
                        U.GuildName(guildId))
                end
                self:Port(row.name)
                return
            end
        end
        U.Print(#self:Plan(guildId) > 0 and (GetString(SI_FURYSGUILDTOOLSET_EVERY_BID_ON_YOUR_LIST_IS))
            or GetString(SI_FURYSGUILDTOOLSET_YOUR_LIST_IS_EMPTY_ADD_TRADERS),
            U.GuildName(guildId))
    end)
end

-- The guild Next trader is for when you press its key: the one picked on the Trader tab, else
-- the only guild with a list.
function TB:KeyGuild()
    local picked = TW():GetGuildFilter()
    if picked then return picked end
    local found
    for _, guildId in ipairs(U.GetGuildIds()) do
        if #(Plans()[guildId] or {}) > 0 then
            if found then return nil end
            found = guildId
        end
    end
    return found
end

function TB.KeyNext()
    TB:NextTrader(TB:KeyGuild())
end

-- At the trader
-- Where you arrived after a trip that Guild Toolset started, to measure the trader's wayshrine
-- distance when you talk to it.

function TB:Traveling(info)
    self.travelFor = zo_strlower(info.name)
end

function TB:OnPlayerActivatedAfterTravel()
    if not self.travelFor then
        self.landing = nil
        return
    end
    local zoneId, x, y, z = GetUnitRawWorldPosition("player")
    self.landing = { zoneId = zoneId, x = x, y = y, z = z, key = self.travelFor }
    self.travelFor = nil
end
