local ME = AllinOne
local Board = ME.BoardGame

--------------------------------------------------
-- Config
--------------------------------------------------
local G = Board:New("AllianceCards", {
    title      = "Alliance Cards",
    gameId     = 5,
    boards     = 0,
    recordsKey = "cardsRecords",
})

G.defaults.cardsComputers = 2
G.defaults.cardsGroupComputers = 0

local AREA_W      = ME.GameFrame.WORLD_W
local AREA_H      = 680
local CARD_W      = 110
local CARD_H      = 156
local STACK_GAP   = 46
local STACK_SLIDE = 38
local HAND_TOP    = 376
local HAND_BOTTOM = 644
local STEP_MAX    = 30
local STEP_MIN    = 8
local WILD_STACK  = 5
local LEVEL_SELECTED = 400
local LEVEL_PICKER   = 500
local SMALL_W     = 60
local SMALL_H     = 86
local START_CARDS = 7
local PENALTY     = 2
local RNG_MOD     = 2147483647
local AI_DELAY    = 0.9
local MAX_GROUP_COMPUTERS = 2

local COLOR_COUNT = 4
local VALUE_AMBUSH  = 10
local VALUE_RETREAT = 11
local VALUE_TWIN    = 12
local VALUE_MUNDUS  = 13
local VALUE_FLURRY  = 14

local MOVE_PLAY = 1
local MOVE_DRAW = 2
local MOVE_PASS = 3
local MOVE_CALL  = 4
local MOVE_CAUGHT = 5
local MOVE_SAFE  = 6
local MOVE_CATCH = 7

local LAST_WINDOW = 3

local FONT_BIG    = "$(GAMEPAD_BOLD_FONT)|72|soft-shadow-thick"
local FONT_CORNER = "$(GAMEPAD_BOLD_FONT)|26|soft-shadow-thin"
local FONT_NAME   = "$(GAMEPAD_BOLD_FONT)|18|soft-shadow-thin"
local FONT_EFFECT = "$(GAMEPAD_MEDIUM_FONT)|16|soft-shadow-thin"
local FONT_STACK  = "$(GAMEPAD_MEDIUM_FONT)|20|soft-shadow-thin"
local FONT_SEAT   = "$(GAMEPAD_MEDIUM_FONT)|26|soft-shadow-thick"
local FONT_INFO   = "$(GAMEPAD_MEDIUM_FONT)|24|soft-shadow-thick"

local MUNDUS_ICON = "EsoUI/Art/Icons/mapKey/mapKey_mundus.dds"
local IMPERIAL_ICON = "EsoUI/Art/LFG/Gamepad/LFG_activityIcon_imperialCity.dds"
local FALLBACK_ICON = "EsoUI/Art/Icons/icon_missing.dds"

local CLASSES = { 1, 2, 3, 4, 5, 6, 117 }

local COLOR_NAMES = { "Dominion", "Pact", "Covenant", "Imperial" }
local IMPERIAL    = { 0.52, 0.3, 0.7 }
local WILD_FILL   = { 0.1, 0.1, 0.13 }
local BACK_FILL   = { 0.13, 0.15, 0.22 }
local BACK_EDGE   = { 0.3, 0.34, 0.46 }

local ACTIONS = {
    [VALUE_AMBUSH]  = { name = "Ambush",        effect = "Skip next player",            skill = "Ambush",              id = 25493 },
    [VALUE_RETREAT] = { name = "Retreat",       effect = "Reverse turns",               skill = "Retreating Maneuver", id = 40211 },
    [VALUE_TWIN]    = { name = "Twin Slashes",  effect = "Next player draws 2",         skill = "Twin Slashes",        id = 28379 },
    [VALUE_MUNDUS]  = { name = "Mundus Stone",  effect = "Pick a color",                icon = MUNDUS_ICON },
    [VALUE_FLURRY]  = { name = "Flurry",        effect = "Color + next draws 4",        skill = "Flurry",              id = 28607 },
}

local CARDS = {}
for color = 1, COLOR_COUNT do
    CARDS[#CARDS + 1] = { color = color, value = 0 }
    for value = 1, 9 do
        CARDS[#CARDS + 1] = { color = color, value = value }
        CARDS[#CARDS + 1] = { color = color, value = value }
    end
    for _, value in ipairs({ VALUE_AMBUSH, VALUE_RETREAT, VALUE_TWIN }) do
        CARDS[#CARDS + 1] = { color = color, value = value }
        CARDS[#CARDS + 1] = { color = color, value = value }
    end
end
for _ = 1, 4 do CARDS[#CARDS + 1] = { color = 0, value = VALUE_MUNDUS } end
for _ = 1, 4 do CARDS[#CARDS + 1] = { color = 0, value = VALUE_FLURRY } end

--------------------------------------------------
-- Helpers
--------------------------------------------------
local function IsWild(id)
    return CARDS[id] and CARDS[id].color == 0
end

local function ColorRGB(color)
    if color == 1 then return ME:AllianceColor(ALLIANCE_ALDMERI_DOMINION) end
    if color == 2 then return ME:AllianceColor(ALLIANCE_EBONHEART_PACT) end
    if color == 3 then return ME:AllianceColor(ALLIANCE_DAGGERFALL_COVENANT) end
    if color == 4 then return IMPERIAL[1], IMPERIAL[2], IMPERIAL[3] end
    return WILD_FILL[1], WILD_FILL[2], WILD_FILL[3]
end

local function ColorBadge(color)
    if color == 1 then return Board.AllianceIcon(ALLIANCE_ALDMERI_DOMINION) end
    if color == 2 then return Board.AllianceIcon(ALLIANCE_EBONHEART_PACT) end
    if color == 3 then return Board.AllianceIcon(ALLIANCE_DAGGERFALL_COVENANT) end
    if color == 4 then return IMPERIAL_ICON end
    return nil
end

local function ClassIcon(classId)
    return classId and ZO_GetGamepadClassIcon and ZO_GetGamepadClassIcon(classId) or ""
end

local function ClassMarkup(classId, size)
    local icon = ClassIcon(classId)
    if icon == "" then return "" end
    return "|c" .. ME:ClassHex(classId) .. zo_iconFormatInheritColor(icon, size, size) .. "|r "
end

local skillIcons = nil

local function FindSkillIcons()
    if skillIcons then return skillIcons end
    skillIcons = {}
    local wanted = {}
    for _, action in pairs(ACTIONS) do
        if action.skill then wanted[action.skill:lower()] = action end
    end
    for skillType = 1, GetNumSkillTypes() do
        for line = 1, GetNumSkillLines(skillType) do
            for skill = 1, GetNumSkillAbilities(skillType, line) do
                for morph = 0, 2 do
                    local abilityId = GetSpecificSkillAbilityInfo(skillType, line, skill, morph, 1)
                    if abilityId and abilityId ~= 0 then
                        local name = zo_strformat("<<1>>", GetAbilityName(abilityId)):lower()
                        local action = wanted[name]
                        if action and not skillIcons[action.skill] then skillIcons[action.skill] = GetAbilityIcon(abilityId) end
                    end
                end
            end
        end
    end
    return skillIcons
end

local function ActionIcon(action)
    if action.icon then return action.icon end
    local found = FindSkillIcons()[action.skill]
    if found and found ~= "" then return found end
    local icon = action.id and GetAbilityIcon(action.id)
    if icon and icon ~= "" then return icon end
    return FALLBACK_ICON
end

--------------------------------------------------
-- Random
--------------------------------------------------
function G:Seed(value)
    self.rng = (value % (RNG_MOD - 1)) + 1
end

function G:Rand(n)
    self.rng = (self.rng * 16807) % RNG_MOD
    return zo_floor((self.rng - 1) / (RNG_MOD - 1) * n) + 1
end

function G:Chance()
    return (self:Rand(10000) - 1) / 10000
end

function G:Shuffle(list)
    for i = #list, 2, -1 do
        local j = self:Rand(i)
        list[i], list[j] = list[j], list[i]
    end
end

--------------------------------------------------
-- Deck
--------------------------------------------------
function G:DrawCard()
    if #self.deck == 0 then
        local keep = table.remove(self.discard)
        for i = 1, #self.discard do self.deck[i] = self.discard[i] end
        self.discard = { keep }
        self:Shuffle(self.deck)
    end
    return table.remove(self.deck)
end

function G:GiveCards(seat, count)
    local hand = self.seats[seat].hand
    for _ = 1, count do
        local id = self:DrawCard()
        if not id then break end
        hand[#hand + 1] = id
    end
    self.seats[seat].called = false
end

function G:Playable(id)
    local card = CARDS[id]
    if not card then return false end
    if card.color == 0 then return true end
    local top = CARDS[self.discard[#self.discard]]
    return card.color == self.color or card.value == top.value
end

function G:NextSeat(from, steps)
    local n = #self.seats
    return ((from - 1 + self.dir * steps) % n + n) % n + 1
end

--------------------------------------------------
-- Setup
--------------------------------------------------
function G:Computers()
    local sv = self:SV()
    local count = tonumber(sv and sv.cardsComputers) or 2
    return zo_max(1, zo_min(3, count))
end

function G:GroupComputers()
    local sv = self:SV()
    local count = tonumber(sv and sv.cardsGroupComputers) or 0
    return zo_max(0, zo_min(MAX_GROUP_COMPUTERS, count))
end

function G:MatchComputers()
    if not self.match then return 0 end
    return zo_max(0, zo_min(MAX_GROUP_COMPUTERS, tonumber(self.match.extra) or 0))
end

function G:InviteExtra()
    return self:GroupComputers()
end

function G:InviteNote(extra)
    if extra == 1 then return "\n1 computer player will join you." end
    if extra and extra > 1 then return "\n" .. extra .. " computer players will join you." end
    return ""
end

function G:NewComputer(index, count)
    return {
        kind = "ai",
        name = count == 1 and "Computer" or ("Computer " .. index),
        classId = CLASSES[self:Rand(#CLASSES)],
        hand = {},
    }
end

function G:Reset()
    local seed = self.match and self.match.seed or math.random(1, RNG_MOD - 2)
    self:Seed(seed)
    local me = { kind = "me", name = GetUnitDisplayName("player"), classId = GetUnitClassId("player"), alliance = GetUnitAlliance("player"), hand = {} }
    self.seats = {}
    self.remoteSeat = nil
    if self.match then
        local them = { kind = "remote", name = self.match.name, classId = self.match.classId, alliance = self.match.alliance, hand = {} }
        local first, second = me, them
        if not self.match.inviter then first, second = them, me end
        local count = self:MatchComputers()
        if count == 2 then
            self.seats = { first, self:NewComputer(1, count), second, self:NewComputer(2, count) }
        elseif count == 1 then
            self.seats = { first, second, self:NewComputer(1, count) }
        else
            self.seats = { first, second }
        end
    else
        self.seats = { me }
        local count = self:Computers()
        for i = 1, count do self.seats[#self.seats + 1] = self:NewComputer(i, count) end
    end
    for seat = 1, #self.seats do
        if self.seats[seat].kind == "me" then self.mySeat = seat end
        if self.seats[seat].kind == "remote" then self.remoteSeat = seat end
    end
    self.deck = {}
    for i = 1, #CARDS do self.deck[i] = i end
    self:Shuffle(self.deck)
    self.discard = {}
    self.dir = 1
    for _ = 1, START_CARDS do
        for seat = 1, #self.seats do
            local hand = self.seats[seat].hand
            hand[#hand + 1] = table.remove(self.deck)
        end
    end
    while true do
        local id = table.remove(self.deck)
        if CARDS[id].value <= 9 then
            self.discard[1] = id
            break
        end
        table.insert(self.deck, 1, id)
    end
    self.color = CARDS[self.discard[1]].color
    self.phase = "play"
    self.pick = 1
    self.selectedId = nil
    self.selKey = 1
    self.selSlot = 1
    self.drawnId = nil
    self.event = nil
    self.current = self.mySeat
    self.winnerKind = nil
    self.pendingLast = nil
    self.catching = nil
end

function G:Begin(first)
    Board.Begin(self, first)
    if self.match then
        self.current = first and self.mySeat or self.remoteSeat
    else
        self.current = first and self.mySeat or self:NextSeat(self.mySeat, 1)
    end
    self:StartTurn(self.current)
end

function G:SetTurn(mine)
    Board.SetTurn(self, mine)
    local data = self.seats and self.seats[self.current]
    if self.state == Board.STATE_PLAYING and data and data.kind == "ai" then
        self.aiAt = self.time + AI_DELAY
    end
end

function G:StartTurn(seat)
    self.current = seat
    self.phase = "play"
    self.drawnId = nil
    self:SetTurn(seat == self.mySeat)
end

--------------------------------------------------
-- Moves
--------------------------------------------------
function G:SeatName(seat)
    local data = self.seats[seat]
    if not data then return "" end
    if data.kind == "me" then return "You" end
    if data.alliance and GetAllianceColor then
        local color = GetAllianceColor(data.alliance)
        if color and color.Colorize then return color:Colorize(data.name) end
    end
    return data.name
end

function G:Event(text)
    self.event = text
end

function G:ApplyPlay(seat, id, chosen, called)
    local hand = self.seats[seat].hand
    local index
    for i = 1, #hand do
        if hand[i] == id then
            index = i
            break
        end
    end
    if not index then return end
    table.remove(hand, index)
    self.discard[#self.discard + 1] = id
    local card = CARDS[id]
    self.color = card.color ~= 0 and card.color or zo_max(1, zo_min(COLOR_COUNT, chosen or 1))
    PlaySound(SOUNDS.GAMEPAD_MENU_DOWN)

    local who = self:SeatName(seat)
    local n = #self.seats
    local nextSeat = self:NextSeat(seat, 1)
    local action = ACTIONS[card.value]
    if card.value == VALUE_AMBUSH then
        self:Event(who .. " played Ambush. " .. self:SeatName(nextSeat) .. " " .. (self.seats[nextSeat].kind == "me" and "are" or "is") .. " skipped.")
        nextSeat = self:NextSeat(seat, 2)
    elseif card.value == VALUE_RETREAT then
        if n == 2 then
            nextSeat = seat
            self:Event(who .. " played Retreat and goes again.")
        else
            self.dir = -self.dir
            nextSeat = self:NextSeat(seat, 1)
            self:Event(who .. " played Retreat. Turns go the other way.")
        end
    elseif card.value == VALUE_TWIN then
        self:GiveCards(nextSeat, 2)
        self:Event(who .. " played Twin Slashes. " .. self:SeatName(nextSeat) .. " draw" .. (self.seats[nextSeat].kind == "me" and "" or "s") .. " 2.")
        nextSeat = self:NextSeat(seat, 2)
    elseif card.value == VALUE_FLURRY then
        self:GiveCards(nextSeat, 4)
        self:Event(who .. " played Flurry (" .. COLOR_NAMES[self.color] .. "). " .. self:SeatName(nextSeat) .. " draw" .. (self.seats[nextSeat].kind == "me" and "" or "s") .. " 4.")
        nextSeat = self:NextSeat(seat, 2)
    elseif card.value == VALUE_MUNDUS then
        self:Event(who .. " played Mundus Stone: " .. COLOR_NAMES[self.color] .. ".")
    elseif action == nil then
        self.event = nil
    end

    if #hand == 0 then
        self:Done(seat)
        return
    end
    if #hand == 1 and not called then
        self.pendingLast = { seat = seat, at = self.time, nextSeat = nextSeat }
        if seat == self.mySeat then
            self:Event("You have 1 card left! Press " .. Board.ButtonIcon(KEY_GAMEPAD_BUTTON_4) .. " for Last Card before you're caught.")
        elseif self.seats[seat].kind == "ai" then
            self:Event(who .. " didn't call Last Card! Press " .. Board.ButtonIcon(KEY_GAMEPAD_BUTTON_4) .. " to catch them.")
        else
            self:Event(who .. " has 1 card left...")
        end
        self.aiAt = nil
        self:Redraw()
        self:RefreshText()
        return
    elseif #hand == 1 then
        self.seats[seat].called = true
    end
    self:StartTurn(nextSeat)
end

function G:Resolver()
    local pending = self.pendingLast
    if not pending then return false end
    local kind = self.seats[pending.seat].kind
    if kind == "me" then return true end
    if kind == "remote" then return false end
    for seat = 1, #self.seats do
        local other = self.seats[seat].kind
        if other == "me" then return true end
        if other == "remote" then return false end
    end
    return false
end

function G:ResolveLast(how, catcher)
    local pending = self.pendingLast
    if not pending then return end
    self.pendingLast = nil
    self.catching = nil
    local seat = pending.seat
    local who = self:SeatName(seat)
    local mine = self.seats[seat].kind == "me"
    if how == MOVE_CALL then
        self.seats[seat].called = true
        self:Event(who .. " called Last Card!")
        PlaySound(SOUNDS.GAMEPAD_MENU_FORWARD)
    elseif how == MOVE_SAFE then
        self.seats[seat].called = true
        self:Event(who .. " called Last Card just in time.")
    else
        self:GiveCards(seat, PENALTY)
        local by = catcher and self.seats[catcher] and self:SeatName(catcher) or nil
        if by and catcher ~= seat then
            self:Event(by .. " caught " .. (mine and "you" or who) .. "! " .. (mine and "You draw " or who .. " draws ") .. PENALTY .. ".")
        else
            self:Event(who .. " forgot to call Last Card and draw" .. (mine and "" or "s") .. " " .. PENALTY .. ".")
        end
        PlaySound(mine and SOUNDS.NEGATIVE_CLICK or SOUNDS.GAMEPAD_MENU_FORWARD)
    end
    self:StartTurn(pending.nextSeat)
end

function G:OnTick()
    local pending = self.pendingLast
    if not pending or not self:Resolver() then return end
    if self.time - pending.at < LAST_WINDOW then return end
    if self.seats[pending.seat].kind == "me" then
        local catcher = pending.nextSeat ~= pending.seat and pending.nextSeat or 0
        self:SendMove(MOVE_CAUGHT, pending.seat, catcher, 0)
        self:ResolveLast(MOVE_CAUGHT, catcher ~= 0 and catcher or nil)
    else
        self:SendMove(MOVE_SAFE, pending.seat, 0, 0)
        self:ResolveLast(MOVE_SAFE)
    end
end

function G:ApplyDraw(seat)
    local hand = self.seats[seat].hand
    local before = #hand
    self:GiveCards(seat, 1)
    PlaySound(SOUNDS.GAMEPAD_MENU_UP)
    if #hand > before then return hand[#hand] end
    return nil
end

function G:ApplyPass(seat)
    self:StartTurn(self:NextSeat(seat, 1))
end

function G:Done(seat)
    self.phase = "over"
    self.winnerKind = self.seats[seat].kind
    if seat == self.mySeat then
        self:Finish("win", "You played your last card.")
    else
        self:Finish("lose", self:SeatName(seat) .. " played their last card.")
    end
end

--------------------------------------------------
-- My Turn
--------------------------------------------------
function G:MyHand()
    return self.seats and self.seats[self.mySeat] and self.seats[self.mySeat].hand or {}
end

function G:InHand(id)
    if not id then return false end
    for _, handId in ipairs(self:MyHand()) do
        if handId == id then return true end
    end
    return false
end

function G:Arrange()
    local groups = {}
    for key = 1, WILD_STACK do groups[key] = {} end
    for _, id in ipairs(self:MyHand()) do
        local color = CARDS[id].color
        local key = color > 0 and color or WILD_STACK
        groups[key][#groups[key] + 1] = id
    end
    local stacks = {}
    for key = 1, WILD_STACK do
        table.sort(groups[key], function(a, b)
            if CARDS[a].value ~= CARDS[b].value then return CARDS[a].value < CARDS[b].value end
            return a < b
        end)
        if #groups[key] > 0 then stacks[#stacks + 1] = key end
    end
    self.groups = groups
    self.stacks = stacks
    self.selStack = nil
    if #stacks == 0 then
        self.selectedId = nil
        return
    end
    if self:InHand(self.selectedId) then
        for index, key in ipairs(stacks) do
            for slot, id in ipairs(groups[key]) do
                if id == self.selectedId then
                    self.selStack, self.selSlot, self.selKey = index, slot, key
                    return
                end
            end
        end
    end
    local pick = #stacks
    for index, key in ipairs(stacks) do
        if key >= (self.selKey or 1) then
            pick = index
            break
        end
    end
    local key = stacks[pick]
    self.selStack = pick
    self.selKey = key
    self.selSlot = zo_max(1, zo_min(self.selSlot or 1, #groups[key]))
    self.selectedId = groups[key][self.selSlot]
end

function G:SelectedId()
    self:Arrange()
    return self.selectedId
end

function G:PlayMine(id, color)
    local called = self.seats[self.mySeat].called == true
    self:SendMove(MOVE_PLAY, id, color or 0, called and 1 or 0)
    self:ApplyPlay(self.mySeat, id, color, called)
end

function G:Act()
    if self.pendingLast then
        PlaySound(SOUNDS.NEGATIVE_CLICK)
        return
    end
    if self.phase == "pickColor" then
        local id = self.pending
        self.pending = nil
        self.phase = "play"
        self:PlayMine(id, self.pick)
        return
    end
    local id = self:SelectedId()
    if self.phase == "drawn" then id = self.drawnId end
    if not id or not self:Playable(id) then
        PlaySound(SOUNDS.NEGATIVE_CLICK)
        return
    end
    if IsWild(id) then
        self.pending = id
        self.phase = "pickColor"
        self.pick = self:BestColor(self.mySeat, id, true)
        self:Redraw()
        self:RefreshText()
        return
    end
    self:PlayMine(id)
end

function G:ActName()
    if self.phase == "pickColor" then return "Pick " .. COLOR_NAMES[self.pick or 1] end
    if self.phase == "drawn" then return "Play It" end
    return "Play"
end

function G:SecondaryName()
    if self.phase == "drawn" then return "Keep" end
    return "Draw"
end

function G:SecondaryVisible()
    return self.state == Board.STATE_PLAYING and self.myTurn and self.phase ~= "pickColor" and not self.pendingLast
end

function G:Secondary()
    if not self:SecondaryVisible() then return end
    if self.phase == "drawn" then
        self:SendMove(MOVE_PASS)
        self:ApplyPass(self.mySeat)
        return
    end
    self:SendMove(MOVE_DRAW)
    local id = self:ApplyDraw(self.mySeat)
    if id and self:Playable(id) then
        self.phase = "drawn"
        self.drawnId = id
        self.selectedId = id
        self:Redraw()
        self:RefreshText()
        return
    end
    self:SendMove(MOVE_PASS)
    self:ApplyPass(self.mySeat)
end

function G:TertiaryName()
    local pending = self.pendingLast
    if pending and pending.seat ~= self.mySeat then return "Catch" end
    return "Last Card"
end

function G:TertiaryVisible()
    if self.state ~= Board.STATE_PLAYING then return false end
    local pending = self.pendingLast
    if pending then
        if pending.seat == self.mySeat then return true end
        return self.seats[pending.seat].kind == "ai" and not self.catching
    end
    if not self.myTurn or self.phase == "pickColor" then return false end
    local me = self.seats[self.mySeat]
    return #me.hand == 2 and not me.called
end

function G:Tertiary()
    if not self:TertiaryVisible() then return end
    local pending = self.pendingLast
    if pending then
        if pending.seat == self.mySeat then
            self:SendMove(MOVE_CALL, pending.seat, 0, 0)
            self:ResolveLast(MOVE_CALL)
        elseif self:Resolver() then
            self:SendMove(MOVE_CAUGHT, pending.seat, self.mySeat, 0)
            self:ResolveLast(MOVE_CAUGHT, self.mySeat)
        else
            self.catching = true
            self:SendMove(MOVE_CATCH, pending.seat, self.mySeat, 0)
            self:Event("Catching " .. self:SeatName(pending.seat) .. "...")
            self:Redraw()
            self:RefreshText()
        end
        return
    end
    self.seats[self.mySeat].called = true
    PlaySound(SOUNDS.GAMEPAD_MENU_FORWARD)
    self:Event("You called Last Card!")
    self:Redraw()
    self:RefreshText()
end

function G:CursorMoved(dx, dy)
    dx, dy = dx or 0, dy or 0
    if self.phase == "pickColor" then
        if dx == 0 then return end
        self.pick = (self.pick - 1 + dx) % COLOR_COUNT + 1
    elseif self.phase ~= "drawn" then
        self:Arrange()
        if not self.selStack then return end
        if dx ~= 0 then
            local index = zo_max(1, zo_min(#self.stacks, self.selStack + dx))
            if index == self.selStack then return end
            local key = self.stacks[index]
            self.selStack, self.selKey = index, key
            self.selSlot = zo_min(self.selSlot, #self.groups[key])
        elseif dy ~= 0 then
            local group = self.groups[self.selKey]
            local slot = zo_max(1, zo_min(#group, self.selSlot + dy))
            if slot == self.selSlot then return end
            self.selSlot = slot
        else
            return
        end
        self.selectedId = self.groups[self.selKey][self.selSlot]
        PlaySound(SOUNDS.GAMEPAD_MENU_DOWN)
    else
        return
    end
    self:Redraw()
    if self.keybinds then KEYBIND_STRIP:UpdateKeybindButtonGroup(self.keybinds) end
end

function G:OnRemote(a, b, c, d)
    if a == MOVE_CALL or a == MOVE_CAUGHT or a == MOVE_SAFE or a == MOVE_CATCH then
        self:OnRemoteLast(a, b, c)
        return
    end
    while self.state == Board.STATE_PLAYING and not self.pendingLast and self.seats[self.current] and self.seats[self.current].kind == "ai" do
        self.aiAt = nil
        self:AiTurn()
    end
    if self.state ~= Board.STATE_PLAYING or self.pendingLast then return end
    local seat = self.remoteSeat
    if not seat or self.current ~= seat then return end
    if a == MOVE_PLAY then
        if CARDS[b] then self:ApplyPlay(seat, b, c, d == 1) end
    elseif a == MOVE_DRAW then
        self:ApplyDraw(seat)
        self:Redraw()
    elseif a == MOVE_PASS then
        self:ApplyPass(seat)
    end
end

function G:OnRemoteLast(a, seat, catcher)
    if self.state ~= Board.STATE_PLAYING then return end
    while not self.pendingLast and self.seats[self.current] and self.seats[self.current].kind == "ai" do
        self.aiAt = nil
        self:AiTurn()
        if self.state ~= Board.STATE_PLAYING then return end
    end
    local pending = self.pendingLast
    if not pending or pending.seat ~= seat then return end
    if a == MOVE_CATCH then
        if self:Resolver() then
            self:SendMove(MOVE_CAUGHT, seat, catcher, 0)
            self:ResolveLast(MOVE_CAUGHT, catcher)
        end
        return
    end
    self:ResolveLast(a, catcher ~= 0 and catcher or nil)
end

--------------------------------------------------
-- Computer
--------------------------------------------------
function G:BestColor(seat, skipId, own)
    local counts = { 0, 0, 0, 0 }
    for _, id in ipairs(self.seats[seat].hand) do
        local color = CARDS[id].color
        if id ~= skipId and color > 0 then counts[color] = counts[color] + 1 end
    end
    local best = own and math.random(1, COLOR_COUNT) or self:Rand(COLOR_COUNT)
    for color = 1, COLOR_COUNT do
        if counts[color] > counts[best] then best = color end
    end
    return best
end

function G:AiChoose(seat)
    local hand = self.seats[seat].hand
    local nextHand = #self.seats[self:NextSeat(seat, 1)].hand
    local best, bestScore
    for _, id in ipairs(hand) do
        if self:Playable(id) then
            local card = CARDS[id]
            local score = self:Chance() * 2
            if card.color == 0 then
                score = score - 6
                if nextHand <= 2 and card.value == VALUE_FLURRY then score = score + 12 end
            elseif card.value >= VALUE_AMBUSH then
                score = score + (nextHand <= 2 and 10 or 2)
            else
                score = score + card.value * 0.2
            end
            if card.color == self.color then score = score + 1 end
            if not bestScore or score > bestScore then best, bestScore = id, score end
        end
    end
    return best
end

function G:AiTurn()
    if self.pendingLast then return end
    local seat = self.current
    local data = self.seats[seat]
    if not data or data.kind ~= "ai" then return end
    if #data.hand == 2 then data.called = self:Chance() > 0.15 end
    local id = self:AiChoose(seat)
    if not id then
        local drawn = self:ApplyDraw(seat)
        if drawn and self:Playable(drawn) then
            id = drawn
        else
            self:Event(self:SeatName(seat) .. " drew a card.")
            self:ApplyPass(seat)
            return
        end
    end
    local color = IsWild(id) and self:BestColor(seat, id) or nil
    self:ApplyPlay(seat, id, color, data.called == true)
end

--------------------------------------------------
-- Screen
--------------------------------------------------
local function Label(name, parent, font, level)
    local label = WINDOW_MANAGER:CreateControl(name, parent, CT_LABEL)
    label:SetFont(font)
    label:SetDrawLevel(level or 20)
    label:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    return label
end

local ORDER = { back = 0, fill = 1, badge = 2, big = 4, cornerTop = 4, cornerBottom = 4, cornerIcon = 4, icon = 4, name = 4, effect = 4 }

local function SetCardLevel(card, base)
    if card.level == base then return end
    card.level = base
    for key, above in pairs(ORDER) do
        if card[key] then card[key]:SetDrawLevel(base + above) end
    end
    if card.swatches then
        for i = 1, COLOR_COUNT do card.swatches[i]:SetDrawLevel(base + 3) end
    end
end

function G:NewCard(name, parent, width, height)
    local card = { id = name, width = width, height = height, level = 14 }
    card.back = Board.Solid(name, parent, 14)
    card.back:SetDimensions(width, height)
    card.fill = Board.Solid(name .. "Fill", card.back, 15)
    card.fill:SetAnchor(TOPLEFT, card.back, TOPLEFT, 4, 4)
    card.fill:SetAnchor(BOTTOMRIGHT, card.back, BOTTOMRIGHT, -4, -4)
    card.badge = WINDOW_MANAGER:CreateControl(name .. "Badge", card.back, CT_TEXTURE)
    card.badge:SetDimensions(width * 0.7, width * 0.7)
    card.badge:SetAnchor(CENTER, card.back, CENTER, 0, 0)
    card.badge:SetDrawLevel(16)
    return card
end

local function AddNumber(card)
    if card.big then return end
    local level = card.level + 4
    card.big = Label(card.id .. "Big", card.back, FONT_BIG, level)
    card.big:SetAnchor(CENTER, card.back, CENTER, 0, 0)
    card.cornerTop = Label(card.id .. "CornerTop", card.back, FONT_CORNER, level)
    card.cornerTop:SetAnchor(TOPLEFT, card.back, TOPLEFT, 10, 2)
    card.cornerBottom = Label(card.id .. "CornerBottom", card.back, FONT_CORNER, level)
    card.cornerBottom:SetAnchor(BOTTOMRIGHT, card.back, BOTTOMRIGHT, -10, -4)
end

local function AddAction(card)
    if card.icon then return end
    local level = card.level + 4
    card.cornerIcon = WINDOW_MANAGER:CreateControl(card.id .. "CornerIcon", card.back, CT_TEXTURE)
    card.cornerIcon:SetDimensions(24, 24)
    card.cornerIcon:SetAnchor(TOPLEFT, card.back, TOPLEFT, 8, 4)
    card.cornerIcon:SetDrawLevel(level)
    card.icon = WINDOW_MANAGER:CreateControl(card.id .. "Icon", card.back, CT_TEXTURE)
    card.icon:SetDimensions(50, 50)
    card.icon:SetAnchor(TOP, card.back, TOP, 0, 32)
    card.icon:SetDrawLevel(level)
    card.name = Label(card.id .. "Name", card.back, FONT_NAME, level)
    card.name:SetDimensions(card.width - 8, 26)
    card.name:SetAnchor(TOP, card.icon, BOTTOM, 0, 2)
    card.effect = Label(card.id .. "Effect", card.back, FONT_EFFECT, level)
    card.effect:SetDimensions(card.width - 10, 44)
    card.effect:SetAnchor(BOTTOM, card.back, BOTTOM, 0, -4)
end

local function AddSwatches(card)
    if card.swatches then return end
    card.swatches = {}
    for i = 1, COLOR_COUNT do
        local swatch = Board.Solid(card.id .. "Swatch" .. i, card.back, card.level + 3)
        swatch:SetDimensions(12, 12)
        swatch:SetAnchor(TOPRIGHT, card.back, TOPRIGHT, -8 - (COLOR_COUNT - i) * 14, 10)
        local r, g, b = ColorRGB(i)
        swatch:SetCenterColor(r, g, b, 1)
        card.swatches[i] = swatch
    end
end

local function ShowPart(card, key, shown)
    if card[key] then card[key]:SetHidden(not shown) end
end

local function ShowParts(card, badge, number, action, swatches)
    card.badge:SetHidden(not badge)
    ShowPart(card, "big", number)
    ShowPart(card, "cornerTop", number)
    ShowPart(card, "cornerBottom", number)
    ShowPart(card, "icon", action)
    ShowPart(card, "cornerIcon", action)
    ShowPart(card, "name", action)
    ShowPart(card, "effect", action)
    if card.swatches then
        for i = 1, COLOR_COUNT do card.swatches[i]:SetHidden(not swatches) end
    end
end

function G:DrawFace(card, id, chosenColor, dim)
    local data = CARDS[id]
    card.back:SetHidden(data == nil)
    if not data then return end
    local color = data.color ~= 0 and data.color or chosenColor
    local r, g, b = ColorRGB(color or 0)
    local shade = dim and 0.45 or 1
    card.back:SetCenterColor(r * 0.55 * shade, g * 0.55 * shade, b * 0.55 * shade, 1)
    card.fill:SetCenterColor(r * 0.85 * shade, g * 0.85 * shade, b * 0.85 * shade, 1)
    local badge = data.color ~= 0 and ColorBadge(data.color) or nil
    if badge then
        card.badge:SetTexture(badge)
        card.badge:SetColor(0, 0, 0, 0.22)
    end
    if data.value <= 9 then
        AddNumber(card)
        local text = tostring(data.value)
        card.big:SetText(text)
        card.cornerTop:SetText(text)
        card.cornerBottom:SetText(text)
        card.big:SetColor(1, 1, 1, dim and 0.55 or 1)
        ShowParts(card, badge ~= nil, true, false, false)
    else
        local action = ACTIONS[data.value]
        local wild = data.color == 0 and not chosenColor
        AddAction(card)
        if wild then AddSwatches(card) end
        card.icon:SetTexture(ActionIcon(action))
        card.icon:SetColor(1, 1, 1, dim and 0.55 or 1)
        card.cornerIcon:SetTexture(ActionIcon(action))
        card.cornerIcon:SetColor(1, 1, 1, dim and 0.55 or 1)
        card.name:SetText(action.name)
        card.effect:SetText(action.effect)
        ShowParts(card, false, false, true, wild)
    end
end

function G:DrawBack(card, classId)
    card.back:SetHidden(false)
    card.back:SetCenterColor(BACK_EDGE[1], BACK_EDGE[2], BACK_EDGE[3], 1)
    card.fill:SetCenterColor(BACK_FILL[1], BACK_FILL[2], BACK_FILL[3], 1)
    local icon = ClassIcon(classId)
    card.badge:SetTexture(icon)
    local r, g, b = ME:ClassColor(classId)
    card.badge:SetColor(r, g, b, icon ~= "" and 0.9 or 0)
    ShowParts(card, icon ~= "", false, false, false)
end

local function TurnRGB()
    if ME.AccentRGB then
        local r, g, b = ME:AccentRGB()
        if r then return r, g, b end
    end
    return 1, 0.82, 0.3
end

local function NewFrame(name, parent, level)
    local lines = {}
    for i = 1, 4 do
        lines[i] = Board.Solid(name .. i, parent, level)
        lines[i]:SetHidden(true)
    end
    return lines
end

local function PlaceFrame(lines, parent, left, top, right, bottom, width)
    local r, g, b = TurnRGB()
    local boxes = {
        { left, top, right, top + width },
        { left, bottom - width, right, bottom },
        { left, top, left + width, bottom },
        { right - width, top, right, bottom },
    }
    for i = 1, 4 do
        local line, box = lines[i], boxes[i]
        line:ClearAnchors()
        line:SetAnchor(TOPLEFT, parent, TOPLEFT, box[1], box[2])
        line:SetAnchor(BOTTOMRIGHT, parent, TOPLEFT, box[3], box[4])
        line:SetCenterColor(r, g, b, 1)
        line:SetHidden(false)
    end
end

local function HideFrame(lines)
    for i = 1, 4 do lines[i]:SetHidden(true) end
end

function G:OnCreate()
    local area = WINDOW_MANAGER:CreateControl(self.uiName .. "Table", self.area, CT_CONTROL)
    area:SetAnchorFill(self.area)
    area:SetHidden(true)
    self.table = area
    self.eventLabel = Label(self.uiName .. "Event", area, FONT_INFO)
    self.eventLabel:SetDimensions(AREA_W - 80, 30)
    self.handCards = {}
    self.stackLabels = {}
    for key = 1, WILD_STACK do
        local label = Label(self.uiName .. "StackLabel" .. key, area, FONT_STACK)
        label:SetDimensions(CARD_W + 30, 26)
        self.stackLabels[key] = label
    end
    self.handFrame = NewFrame(self.uiName .. "HandFrame", area, 12)

    local centerY = 140
    self.pile = self:NewCard(self.uiName .. "Pile", area, CARD_W, CARD_H)
    self.pile.back:SetAnchor(TOPLEFT, area, TOPLEFT, AREA_W / 2 - CARD_W - 40, centerY)
    self.pileCount = Label(self.uiName .. "PileCount", area, FONT_INFO)
    self.pileCount:SetAnchor(TOP, self.pile.back, BOTTOM, 0, 6)
    self.top = self:NewCard(self.uiName .. "Top", area, CARD_W, CARD_H)
    self.top.back:SetAnchor(TOPLEFT, area, TOPLEFT, AREA_W / 2 + 40, centerY)
    self.colorLabel = Label(self.uiName .. "Color", area, FONT_INFO)
    self.colorLabel:SetAnchor(TOP, self.top.back, BOTTOM, 0, 6)
    self.ring = {}
    for i = 1, 4 do
        self.ring[i] = Board.Solid(self.uiName .. "Ring" .. i, area, 13)
    end
    local t = 6
    self.ring[1]:SetAnchor(TOPLEFT, self.top.back, TOPLEFT, -t, -t)
    self.ring[1]:SetAnchor(BOTTOMRIGHT, self.top.back, TOPRIGHT, t, 0)
    self.ring[2]:SetAnchor(TOPLEFT, self.top.back, BOTTOMLEFT, -t, 0)
    self.ring[2]:SetAnchor(BOTTOMRIGHT, self.top.back, BOTTOMRIGHT, t, t)
    self.ring[3]:SetAnchor(TOPLEFT, self.top.back, TOPLEFT, -t, 0)
    self.ring[3]:SetAnchor(BOTTOMRIGHT, self.top.back, BOTTOMLEFT, 0, 0)
    self.ring[4]:SetAnchor(TOPLEFT, self.top.back, TOPRIGHT, 0, 0)
    self.ring[4]:SetAnchor(BOTTOMRIGHT, self.top.back, BOTTOMRIGHT, t, 0)

    self.seatViews = {}
    for i = 1, 3 do
        local view = {}
        view.card = self:NewCard(self.uiName .. "Seat" .. i, area, SMALL_W, SMALL_H)
        view.name = Label(self.uiName .. "SeatName" .. i, area, FONT_SEAT)
        view.name:SetHorizontalAlignment(TEXT_ALIGN_LEFT)
        view.count = Label(self.uiName .. "SeatCount" .. i, area, FONT_INFO)
        view.count:SetHorizontalAlignment(TEXT_ALIGN_LEFT)
        view.name:SetAnchor(TOPLEFT, view.card.back, TOPRIGHT, 10, 6)
        view.count:SetAnchor(TOPLEFT, view.name, BOTTOMLEFT, 0, 4)
        view.frame = NewFrame(self.uiName .. "SeatFrame" .. i, area, 13)
        self.seatViews[i] = view
    end

    self.arrows = {}
    for i = 1, 2 do
        local arrow = ME.GameFrame.Picture(self.uiName .. "Arrow" .. i, area, 20, ME.GameFrame.TEX_ARROW)
        arrow:SetDimensions(56, 56)
        self.arrows[i] = arrow
    end

    self.picker = {}
    for i = 1, COLOR_COUNT do
        local box = Board.Solid(self.uiName .. "Pick" .. i, area, 40)
        box:SetDimensions(150, 110)
        box:SetAnchor(CENTER, area, TOPLEFT, AREA_W / 2 + (i - 2.5) * 170, 230)
        box:SetDrawLevel(LEVEL_PICKER)
        local r, g, b = ColorRGB(i)
        box:SetCenterColor(r, g, b, 1)
        local label = Label(self.uiName .. "PickLabel" .. i, box, FONT_SEAT, LEVEL_PICKER + 1)
        label:SetAnchor(CENTER, box, CENTER, 0, 0)
        label:SetText(COLOR_NAMES[i])
        box:SetHidden(true)
        self.picker[i] = box
    end
    self.pickFrame = {}
    for i = 1, 4 do
        self.pickFrame[i] = Board.Solid(self.uiName .. "PickFrame" .. i, area, LEVEL_PICKER + 2)
        self.pickFrame[i]:SetCenterColor(1, 1, 1, 1)
        self.pickFrame[i]:SetHidden(true)
    end
    self.pickShade = Board.Solid(self.uiName .. "PickShade", area, LEVEL_PICKER - 1)
    self.pickShade:SetCenterColor(0, 0, 0, 0.8)
    self.pickShade:SetAnchor(TOPLEFT, area, TOPLEFT, 0, 130)
    self.pickShade:SetAnchor(BOTTOMRIGHT, area, TOPRIGHT, 0, 330)
    self.pickShade:SetHidden(true)
end

function G:LayoutSeats()
    local others = {}
    for step = 1, #self.seats - 1 do
        others[step] = (self.mySeat - 1 + step) % #self.seats + 1
    end
    local width = AREA_W / zo_max(1, #others)
    for i = 1, #self.arrows do
        local arrow = self.arrows[i]
        arrow:SetHidden(i >= #others)
        if i < #others then
            local r, g, b = TurnRGB()
            arrow:SetColor(r, g, b, 1)
            arrow:SetTextureCoords(self.dir > 0 and 0 or 1, self.dir > 0 and 1 or 0, 0, 1)
            arrow:ClearAnchors()
            arrow:SetAnchor(CENTER, self.table, TOPLEFT, i * width + 75, 73)
        end
    end
    for i = 1, 3 do
        local view = self.seatViews[i]
        local seat = others[i]
        local hidden = seat == nil
        view.card.back:SetHidden(hidden)
        view.name:SetHidden(hidden)
        view.count:SetHidden(hidden)
        HideFrame(view.frame)
        if seat then
            local data = self.seats[seat]
            view.card.back:ClearAnchors()
            local seatLeft = (i - 1) * width + width / 2 - 140
            view.card.back:SetAnchor(TOPLEFT, self.table, TOPLEFT, seatLeft, 30)
            self:DrawBack(view.card, data.classId)
            local name = ClassMarkup(data.classId, 30) .. self:SeatName(seat)
            local turn = seat == self.current and self.state == Board.STATE_PLAYING
            view.name:SetText(name)
            if turn then PlaceFrame(view.frame, self.table, seatLeft - 14, 18, seatLeft + 290, 128, 4) end
            local count = #data.hand
            local text = count .. (count == 1 and " card" or " cards")
            if count == 1 then text = text .. "  ·  |cE05A4FLast Card!|r" end
            view.count:SetText(text)
        end
    end
end

function G:Redraw()
    if not self.seats or not self.handCards then return end
    self.table:SetHidden(self.state ~= Board.STATE_PLAYING)
    self.eventLabel:SetText(self.event or "")
    self:LayoutSeats()

    self:DrawBack(self.pile, GetUnitClassId("player"))
    self.pileCount:SetText(#self.deck .. " left")

    local topId = self.discard[#self.discard]
    self:DrawFace(self.top, topId, self.color)
    local r, g, b = ColorRGB(self.color)
    for i = 1, 4 do self.ring[i]:SetCenterColor(r, g, b, 1) end
    self.colorLabel:SetText("Color: " .. COLOR_NAMES[self.color])

    local myTurn = self.state == Board.STATE_PLAYING and self.myTurn
    self:PlaceCenter(self:DrawHand(myTurn))

    local picking = self.phase == "pickColor" and myTurn
    self.pickShade:SetHidden(not picking)
    for i = 1, COLOR_COUNT do self.picker[i]:SetHidden(not picking) end
    for i = 1, 4 do self.pickFrame[i]:SetHidden(not picking) end
    if picking then
        local box = self.picker[self.pick]
        local f = self.pickFrame
        local w = 5
        f[1]:ClearAnchors()
        f[1]:SetAnchor(TOPLEFT, box, TOPLEFT, -w, -w)
        f[1]:SetAnchor(BOTTOMRIGHT, box, TOPRIGHT, w, 0)
        f[2]:ClearAnchors()
        f[2]:SetAnchor(TOPLEFT, box, BOTTOMLEFT, -w, 0)
        f[2]:SetAnchor(BOTTOMRIGHT, box, BOTTOMRIGHT, w, w)
        f[3]:ClearAnchors()
        f[3]:SetAnchor(TOPLEFT, box, TOPLEFT, -w, 0)
        f[3]:SetAnchor(BOTTOMRIGHT, box, BOTTOMLEFT, 0, 0)
        f[4]:ClearAnchors()
        f[4]:SetAnchor(TOPLEFT, box, TOPRIGHT, 0, 0)
        f[4]:SetAnchor(BOTTOMRIGHT, box, BOTTOMRIGHT, w, 0)
    end
end

local function CornerOnly(card, id)
    local number = CARDS[id].value <= 9
    ShowParts(card, false, false, false, false)
    ShowPart(card, "cornerTop", number)
    ShowPart(card, "cornerIcon", not number)
end

function G:PlaceCenter(handTop)
    local seatsBottom = 128
    local block = CARD_H + 36 + 34
    local y = seatsBottom + zo_max(6, (handTop - 10 - seatsBottom - block) / 2)
    if y == self.centerY then return end
    self.centerY = y
    self.pile.back:ClearAnchors()
    self.pile.back:SetAnchor(TOPLEFT, self.table, TOPLEFT, AREA_W / 2 - CARD_W - 40, y)
    self.top.back:ClearAnchors()
    self.top.back:SetAnchor(TOPLEFT, self.table, TOPLEFT, AREA_W / 2 + 40, y)
    self.eventLabel:ClearAnchors()
    self.eventLabel:SetAnchor(TOP, self.table, TOPLEFT, AREA_W / 2, y + CARD_H + 40)
end

function G:HandCard(index)
    local card = self.handCards[index]
    if not card then
        card = self:NewCard(self.uiName .. "Hand" .. index, self.table, CARD_W, CARD_H)
        self.handCards[index] = card
    end
    return card
end

function G:DrawHand(myTurn)
    self:Arrange()
    local stacks = self.stacks
    local count = #stacks
    local width = count * CARD_W + zo_max(0, count - 1) * STACK_GAP
    local left = (AREA_W - width) / 2
    local used = 0
    local room = HAND_BOTTOM - HAND_TOP - CARD_H
    local tallest = CARD_H
    for _, key in ipairs(stacks) do
        local n = #self.groups[key]
        local step = n > 1 and zo_max(STEP_MIN, zo_min(STEP_MAX, room / (n - 1))) or 0
        tallest = zo_max(tallest, CARD_H + (n - 1) * step)
    end
    local top = HAND_BOTTOM - tallest
    for key = 1, WILD_STACK do self.stackLabels[key]:SetHidden(true) end
    for index, key in ipairs(stacks) do
        local group = self.groups[key]
        local x = left + (index - 1) * (CARD_W + STACK_GAP)
        local step = #group > 1 and zo_max(STEP_MIN, zo_min(STEP_MAX, room / (#group - 1))) or 0
        local front = group[#group]
        if myTurn and self.phase ~= "pickColor" then
            for _, id in ipairs(group) do
                if id == self.selectedId then front = id end
            end
        end
        for slot, id in ipairs(group) do
            used = used + 1
            local card = self:HandCard(used)
            local selected = myTurn and id == self.selectedId and self.phase ~= "pickColor"
            local playable = myTurn and self:Playable(id) and (self.phase ~= "drawn" or id == self.drawnId)
            self:DrawFace(card, id, nil, myTurn and not playable)
            SetCardLevel(card, selected and LEVEL_SELECTED or (20 + zo_min(slot, 60) * 6))
            card.back:ClearAnchors()
            card.back:SetAnchor(TOPLEFT, self.table, TOPLEFT, x + (selected and STACK_SLIDE or 0), top + (slot - 1) * step)
            if selected then card.back:SetCenterColor(1, 1, 1, 1) end
            if id ~= front then CornerOnly(card, id) end
        end
        local label = self.stackLabels[key]
        label:ClearAnchors()
        label:SetAnchor(TOP, self.table, TOPLEFT, x + CARD_W / 2, HAND_BOTTOM + 4)
        label:SetText((key == WILD_STACK and "Wild" or COLOR_NAMES[key]) .. " " .. #group)
        local r, g, b = ColorRGB(key == WILD_STACK and 0 or key)
        if key == WILD_STACK then r, g, b = 0.85, 0.85, 0.85 end
        label:SetColor(zo_min(1, r + 0.25), zo_min(1, g + 0.25), zo_min(1, b + 0.25), 1)
        label:SetHidden(false)
    end
    for index = used + 1, #self.handCards do self.handCards[index].back:SetHidden(true) end
    if count == 0 then top = HAND_BOTTOM - CARD_H end
    if myTurn and count > 0 then
        PlaceFrame(self.handFrame, self.table, left - 12, top - 10, left + width + STACK_SLIDE + 12, AREA_H - 3, 4)
    else
        HideFrame(self.handFrame)
    end
    return top
end

--------------------------------------------------
-- Text
--------------------------------------------------
function G:StatusText()
    local pending = self.pendingLast
    if pending then
        if pending.seat == self.mySeat then return ME:Accent("Call Last Card!") end
        if self.seats[pending.seat].kind == "ai" then return ME:Accent("Catch " .. self:SeatName(pending.seat) .. "!") end
        return "Waiting for " .. self:SeatName(pending.seat)
    end
    if self.phase == "pickColor" then return ME:Accent("Pick a color") end
    if self.myTurn then
        if self.phase == "drawn" then return ME:Accent("Play it or keep it") end
        return ME:Accent("Your turn")
    end
    return self:SeatName(self.current) .. "'s turn"
end

function G:Hint()
    return ""
end

function G:AddRecord(outcome)
    if self.match and self.winnerKind == "ai" then
        local entry = self:RecordFor(nil)
        entry.l = (entry.l or 0) + 1
        entry.last = GetTimeStamp()
        return
    end
    Board.AddRecord(self, outcome)
end

function G:RefreshText()
    Board.RefreshText(self)
    local count = self:MatchComputers()
    if count > 0 then
        self.versusLabel:SetText("vs " .. self:OpponentName() .. (count == 1 and " and a computer" or (" and " .. count .. " computers")))
    end
end

function G:OpponentName()
    if self.match then return Board.OpponentName(self) end
    return self:Computers() == 1 and "the computer" or "the computers"
end

function G:Instructions()
    return "Match the top card's color or number to play a card.\n"
        .. "Play all your cards first to win.\n\n"
        .. "Your cards are stacked by color.\n"
        .. "Left and right pick a stack, up and down pick a card.\n"
        .. Board.ButtonIcon(KEY_GAMEPAD_BUTTON_1) .. " plays the card  ·  "
        .. Board.ButtonIcon(KEY_GAMEPAD_BUTTON_3) .. " draws a card\n"
        .. "Press " .. Board.ButtonIcon(KEY_GAMEPAD_BUTTON_4) .. " for Last Card when you're down to 2 cards, or within 3 seconds of playing down to 1"
end

function G:Description()
    return "A card game with alliance colors. Match the top card's color or number, and be the first to play all your cards.\n"
        .. "When you play with a group member, up to 2 computer players can join you, for up to 4 players."
end

function G:RuleLines()
    return {
        "There are 4 colors: Dominion (gold), Pact (red), Covenant (blue) and Imperial (purple)",
        "Ambush skips the next player",
        "Retreat reverses the turns. With 2 players, you go again",
        "The arrows at the top show which way the turns are going",
        "Twin Slashes makes the next player draw 2",
        "Mundus Stone lets you pick the color",
        "Flurry lets you pick the color and makes the next player draw 4",
        "Call Last Card when you have 2 cards, or within 3 seconds of playing down to 1, or you're caught and draw 2",
        "If a computer forgets to call Last Card, you have 3 seconds to catch them so they draw 2",
    }
end

function G:ControlLines()
    return {
        "Your cards are stacked by color, with Mundus Stone and Flurry in the Wild stack",
        "Left and right pick a stack, up and down pick a card in it",
        "Press " .. Board.ButtonIcon(KEY_GAMEPAD_BUTTON_1) .. " to play it",
        "Press " .. Board.ButtonIcon(KEY_GAMEPAD_BUTTON_3) .. " to draw. If the new card can be played, you can play it or keep it",
        "Press " .. Board.ButtonIcon(KEY_GAMEPAD_BUTTON_4) .. " for Last Card when you have 2 cards or just played down to 1",
        "Press " .. Board.ButtonIcon(KEY_GAMEPAD_BUTTON_4) .. " to catch a computer that forgot to call Last Card",
        "Press " .. Board.ButtonIcon(KEY_GAMEPAD_BUTTON_2) .. " to quit",
    }
end

--------------------------------------------------
-- Settings
--------------------------------------------------
function G:SubmenuOption()
    local option = Board.SubmenuOption(self)
    local game = self
    table.insert(option.options, 2, {
        type    = "slider",
        name    = "Computer Players",
        min     = 1,
        max     = 3,
        step    = 1,
        default = G.defaults.cardsComputers,
        tooltip = "How many computer players you play against in Play Solo.\n\n" .. ME:DefaultTip(G.defaults.cardsComputers),
        getFunc = function() return game:Computers() end,
        setFunc = function(value) game:SV().cardsComputers = value end,
    })
    table.insert(option.options, 4, {
        type    = "slider",
        name    = "Computer Players With Group",
        min     = 0,
        max     = MAX_GROUP_COMPUTERS,
        step    = 1,
        default = G.defaults.cardsGroupComputers,
        tooltip = "How many computer players join when you invite a group member. 0 means it's just the two of you, and 2 makes 4 players.\n\n"
            .. "Your setting is used when you invite, and they see it in the invite.\n\n" .. ME:DefaultTip(G.defaults.cardsGroupComputers),
        getFunc = function() return game:GroupComputers() end,
        setFunc = function(value) game:SV().cardsGroupComputers = value end,
    })
    return option
end
