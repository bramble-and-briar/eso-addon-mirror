-- Auto Decorator: furnishes the rooms of your house with the furniture you own.
-- The game doesn't tell addons where the walls are, so you mark a room's corners first.

AutoDecorator = {}
local AD = AutoDecorator

local NAME = "AutoDecorator"

local MAX_BATCHES = 10            -- how many decorations per room can be undone
local HAND_MOVED_CM = 2           -- a piece further from where it was put was moved by hand
local HAND_TURNED_COS = 0.999     -- the same for one that was turned, about 2.5 degrees
local SAME_TURN_COS = 0.99995     -- about half a degree
local MIN_CORNER_DISTANCE = 50
local RELAYOUT_DELAY_MS = 400
local PLAN_LIMIT_MS = 8000        -- longest planning time, only reached in huge rooms
local FIRST_CEILING = 380
local LOWEST_CEILING, HIGHEST_CEILING = 250, 2000
local MARKING_MS = 45000          -- this long after a mark you're still busy with that room
local STOREY_CM = 250             -- a room this far above or below you is on another floor
local CONFIRM_MS = 6000           -- time to click a second time

local DEFAULTS = {
    -- For new rooms. Every room remembers its own.
    wallDistance = 30,            -- from a marked corner to the real wall
    paintingHeight = 230,         -- middle of a painting above the floor; people are tall here
    useOdd = false,               -- also magical, creepy and wild furnishings
    use = {},                     -- group id -> false for groups that aren't used
    -- Quarter turns for all pieces of a group, and more of them for single models.
    groupTurns = {},
    modelTurns = {},              -- furnitureDataId -> quarter turns
    sizes = {},                   -- furnitureDataId -> minX, minY, minZ, maxX, maxY, maxZ
    lifts = {},                   -- furnitureDataId -> cm that things on this table are moved up or down
    boards = {},                  -- furnitureDataId of a bookcase -> heights of its boards that you showed by hand
    skipped = {},                 -- furnitureDataId -> true for what you don't want to see again
    window = { x = 80, y = 160 },
}

local sv                          -- settings, account-wide
local houses                      -- houseId -> { rooms, current, batches }, per server
local plan                        -- the room being planned
local isHouseFull = false
local isAdding = false            -- by the last click: the furniture stays, more comes
local relayoutPending = false     -- a setting was changed while the queue was busy
local lastInside                  -- the room you were in when the addon looked last
local markedAt                    -- when you marked something last, nil when you're done with it

function AD.Print(text)
    CHAT_ROUTER:AddSystemMessage("|cC5C29E[Auto Decorator]|r " .. text)
end

function AD.GetSettings()
    return sv
end

------------------------------------------------------------------------
-- The house you're in
------------------------------------------------------------------------

function AD.IsInOwnHouse()
    return GetCurrentZoneHouseId() ~= 0 and IsOwnerOfCurrentHouse()
end

-- room.corners and room.clear are flat lists: x, y, z, x, y, z, ...
-- room.ceiling is the height above the floor in cm, nil until you set it.
-- room.style is the id of a style, nil for the mixed one.
-- room.options: id of a style -> id of what you chose for it, like the number of beds.
-- room.amount: how many pieces it starts with, "all", or nil: large rooms start simple.
-- room.slots: where groups stand in line in a hall, see Planner.PutOnLine.
local function NewRoom(id)
    return { id = id, corners = {}, clear = {}, wallDistance = sv.wallDistance, paintingHeight = sv.paintingHeight }
end

local function GetHouse()
    if not AD.IsInOwnHouse() then return nil end
    local houseId = GetCurrentZoneHouseId()
    local house = houses[houseId]
    if not house then
        house = { rooms = { NewRoom(1) }, current = 1, batches = {} }
        houses[houseId] = house
    elseif not house.rooms then
        -- From version 2, which knew one room per house.
        local room = house.room or NewRoom(1)
        room.wallDistance, room.paintingHeight = sv.wallDistance, sv.paintingHeight
        house.rooms, house.current, house.room = { room }, 1, nil
    end
    return house
end
AD.GetHouse = GetHouse

-- The room that's chosen in the window, nil outside of your houses.
local function GetRoom()
    local house = GetHouse()
    return house and house.rooms[house.current]
end
AD.GetRoom = GetRoom

-- Where wallDistance and paintingHeight are kept: in the room, outside of your houses in the settings.
function AD.GetMeasures()
    return GetRoom() or sv
end

function AD.GetStyle()
    local room = GetRoom()
    return AD.Styles.Get(room and room.style)
end

function AD.GetChoice()
    local room, style = GetRoom(), AD.GetStyle()
    return AD.Styles.GetChoice(style, room and room.options and room.options[style.id])
end

local function RemoveEmptyBatches(batches)
    for index = #batches, 1, -1 do
        if #batches[index].pieces == 0 then table.remove(batches, index) end
    end
end

-- A batch is what one click on Decorate or Add New Furniture placed. Returns the last one of a
-- room, without roomId the chosen one.
function AD.GetLastBatch(roomId)
    local house = GetHouse()
    if not house then return nil end
    roomId = roomId or GetRoom().id
    if not AD.Queue.IsBusy() then RemoveEmptyBatches(house.batches) end
    for index = #house.batches, 1, -1 do
        if house.batches[index].roomId == roomId then return house.batches[index] end
    end
end

-- Starts a new batch. Too many of them: the two oldest ones of the room become one, so that
-- Try Again still finds everything.
local function AddBatch()
    local batches, room = GetHouse().batches, GetRoom()
    RemoveEmptyBatches(batches)
    batches[#batches + 1] = { roomId = room.id, pieces = {} }
    local count, first, second = 0, nil, nil
    for index, batch in ipairs(batches) do
        if batch.roomId == room.id then
            count = count + 1
            if not first then first = index elseif not second then second = index end
        end
    end
    if count <= MAX_BATCHES then return end
    for _, piece in ipairs(batches[second].pieces) do table.insert(batches[first].pieces, piece) end
    table.remove(batches, second)
end

local function CollectPieces(room)
    local pieces = {}
    for _, batch in ipairs(GetHouse().batches) do
        if batch.roomId == room.id then
            for _, piece in ipairs(batch.pieces) do pieces[#pieces + 1] = piece end
        end
    end
    return pieces
end

-- Everything placed in the room that's chosen now, from all decorations.
local function GetRoomPieces()
    local room = GetRoom()
    return room and CollectPieces(room) or {}
end
AD.GetRoomPieces = GetRoomPieces

function AD.IsRoomDecorated()
    return #GetRoomPieces() > 0
end

------------------------------------------------------------------------
-- Marking the room
------------------------------------------------------------------------

local ROOM_PROBLEMS = {
    close = "Two corners are too close together. Remove one and mark it again.",
    crossed = "The walls cross each other. Mark the corners in order, walking around the room.",
    small = "This room is too small.",
    distance = "The walls don't fit together. Move them closer with Walls -, or mark the corners again.",
}

-- Returns whether the room can be decorated, and a text about it.
function AD.GetRoomState()
    local room = GetRoom()
    if not room then return false, "Go to a house you own first." end
    local count = #room.corners / 3
    local problem = AD.Layout.CheckRoom(room.corners, room.wallDistance)
    if problem == "few" then
        return false, zo_strformat("Corners marked: <<1>>. Stand in each corner of the room, in order, and mark it.", count)
    elseif problem then
        return false, ROOM_PROBLEMS[problem]
    end
    local walls = AD.Layout.GetRoom(room.corners, room.wallDistance)
    return true, zo_strformat("Corners marked: <<1>>. The room is ready: <<2>> square meters.", count, zo_round(walls.area / 10000))
end

-- The walls of a room, false when it isn't ready. They are kept, because the addon looks often.
local outlines = setmetatable({}, { __mode = "k" })

local function GetOutline(room)
    local corners, sum = room.corners, room.wallDistance
    for i = 1, #corners do sum = sum + corners[i] * i end
    local known = outlines[room]
    if not known or known.sum ~= sum then
        known = { sum = sum, walls = not AD.Layout.CheckRoom(corners, room.wallDistance) and AD.Layout.GetRoom(corners, room.wallDistance) }
        outlines[room] = known
    end
    return known.walls
end

local function IsPlayerIn(room, x, y, z)
    local walls = #room.corners >= 9 and zo_abs(room.corners[2] - y) < STOREY_CM and GetOutline(room)
    return walls and AD.Layout.IsInside(walls, x, z)
end

-- The room you're standing in and its number. Where two overlap, the chosen one.
local function FindRoomAround(house)
    local x, y, z = GetPlayerWorldPositionInHouse()
    local chosen = house.rooms[house.current]
    if IsPlayerIn(chosen, x, y, z) then return chosen, house.current end
    for index, room in ipairs(house.rooms) do
        if IsPlayerIn(room, x, y, z) then return room, index end
    end
end

local function GetRoomForMarking()
    if AD.Queue.IsBusy() then return nil end
    local room = GetRoom()
    if not room then
        AD.SetStatus("Go to a house you own first.", true)
        return nil
    end
    return room
end

function AD.MarkCorner()
    local room = GetRoomForMarking()
    if not room then return end
    local corners = room.corners
    local x, y, z = GetPlayerWorldPositionInHouse()
    for i = 1, #corners, 3 do
        if zo_distance(corners[i], corners[i + 2], x, z) < MIN_CORNER_DISTANCE then
            AD.SetStatus("You already marked this corner.", true)
            return
        end
    end
    corners[#corners + 1], corners[#corners + 2], corners[#corners + 3] = x, y, z
    markedAt = GetGameTimeMilliseconds()
    PlaySound(SOUNDS.MAP_PING)
    AD.SetStatus(zo_strformat("Corner <<1>> marked.", #corners / 3))
    AD.ShowWindow()
end

function AD.RemoveLastCorner()
    local room = GetRoomForMarking()
    if not room or #room.corners == 0 then return end
    local corners = room.corners
    for _ = 1, 3 do table.remove(corners) end
    markedAt = GetGameTimeMilliseconds()
    PlaySound(SOUNDS.MAP_PING_REMOVE)
    AD.SetStatus("Last corner removed.")
end

function AD.MarkClear()
    if not GetRoomForMarking() then return end
    -- You may stand in another room than the one that's chosen, above all when you use the key.
    if AD.GetRoomState() then
        local _, index = FindRoomAround(GetHouse())
        if index then AD.SelectRoom(index) end
    end
    local clear = GetRoom().clear
    local x, y, z = GetPlayerWorldPositionInHouse()
    clear[#clear + 1], clear[#clear + 2], clear[#clear + 3] = x, y, z
    markedAt = GetGameTimeMilliseconds()
    PlaySound(SOUNDS.MAP_PING)
    AD.SetStatus("Nothing will be placed around this spot.")
    AD.ShowWindow()
end

------------------------------------------------------------------------
-- The rooms of the house
------------------------------------------------------------------------

local function IsEmptyRoom(room)
    return #room.corners == 0 and #room.clear == 0 and #CollectPieces(room) == 0
end

-- Rooms without marks and furniture vanish when you leave them.
function AD.SelectRoom(index)
    local house = GetHouse()
    if not house or AD.Queue.IsBusy() or index == house.current or not house.rooms[index] then return end
    local wanted, before = house.rooms[index], house.rooms[house.current]
    if IsEmptyRoom(before) then table.remove(house.rooms, house.current) end
    for number, room in ipairs(house.rooms) do
        if room == wanted then house.current = number end
    end
    -- What you choose by hand holds until you walk into another room.
    lastInside, markedAt = FindRoomAround(house), nil
    AD.SetStatus("")
end

function AD.StartNewRoom()
    local room = GetRoomForMarking()
    if not room then return end
    local house, newest = GetHouse(), 0
    if not IsEmptyRoom(room) then
        for _, other in ipairs(house.rooms) do newest = zo_max(newest, other.id) end
        house.rooms[#house.rooms + 1] = NewRoom(newest + 1)
        house.current = #house.rooms
    end
    AD.SetStatus("Mark the corners of the new room. The others are remembered.")
end

local forgetAsked = { room = nil, at = 0 }

-- Its furniture stays, but the addon doesn't know any more that it placed it.
function AD.ForgetRoom()
    local room = GetRoomForMarking()
    if not room then return end
    local house, now = GetHouse(), GetGameTimeMilliseconds()
    if #CollectPieces(room) > 0 and (forgetAsked.room ~= room or now - forgetAsked.at > CONFIRM_MS) then
        forgetAsked.room, forgetAsked.at = room, now
        AD.SetStatus("Its furniture would stay, and Undo wouldn't work for it any more. Click again to forget this room.", true)
        return
    end
    for index = #house.batches, 1, -1 do
        if house.batches[index].roomId == room.id then table.remove(house.batches, index) end
    end
    table.remove(house.rooms, house.current)
    if #house.rooms == 0 then house.rooms[1] = NewRoom(room.id + 1) end
    house.current = zo_min(house.current, #house.rooms)
    AD.SetStatus("Room forgotten.")
end

function AD.SetStyle(styleId)
    local room = GetRoom()
    if not room or AD.Queue.IsBusy() then return end
    room.style = styleId
    AD.SetStatus("")
end

-- amount: a number of pieces, "all", or nil for automatic.
function AD.SetAmount(amount)
    local room = GetRoom()
    if not room or AD.Queue.IsBusy() then return end
    room.amount = amount
    AD.SetStatus("")
end

-- Each style remembers its own choice.
function AD.SetChoice(choiceId)
    local room = GetRoom()
    if not room or AD.Queue.IsBusy() then return end
    room.options = room.options or {}
    room.options[AD.GetStyle().id] = choiceId
    AD.SetStatus("")
end

-- Walking into another room that's marked chooses it, but not while you're marking one: its next
-- corner may be on the other side of this room. Called twice a second while the window is open.
function AD.FollowPlayer()
    if AD.Queue.IsBusy() then return end
    local house = GetHouse()
    if not house or #house.rooms < 2 or not GetOutline(GetRoom()) then return end
    if markedAt and GetGameTimeMilliseconds() - markedAt < MARKING_MS then return end
    local room, index = FindRoomAround(house)
    if room == lastInside then return end
    lastInside = room
    if room and index ~= house.current then AD.SelectRoom(index) end
end

------------------------------------------------------------------------
-- Planning. Called by the queue, after an earlier try was put away.
------------------------------------------------------------------------

local function BuildRoom()
    return AD.Layout.GetRoom(GetRoom().corners, GetRoom().wallDistance)
end

-- Queues the measuring of furniture the addon hasn't seen before.
function AD.QueueProbes()
    -- Left over from a time when the work was interrupted.
    for _, piece in ipairs(GetRoomPieces()) do
        if piece.isProbe then AD.Queue.Add("remove", piece) end
    end
    local room = BuildRoom()
    AD.Planner.FindMiddle(room)
    -- In the middle of the room, or next to it if the game refuses that place.
    local spots = {}
    for _, step in ipairs({ 0, 80, -80, 160, -160 }) do
        local x, z = room.middleX + room.longest.dx * step, room.middleZ + room.longest.dz * step
        if AD.Layout.IsInside(room, x, z) then
            spots[#spots + 1] = { x = zo_round(x), y = zo_round(AD.Layout.GetFloor(room, x, z)) + 5, z = zo_round(z) }
        end
    end
    local models = AD.GetUnmeasured(AD.GetStyle())
    for index, model in ipairs(models) do
        AD.Queue.Add("place", {
            isProbe = true, dataId = model.dataId, collectibleId = model.collectibleId, spots = spots,
        }, zo_strformat("Measuring new furniture: <<1>> of <<2>>", index, #models))
    end
end

function AD.StartPlan()
    local marked = GetRoom()
    local stock = AD.GetStock()
    local room = BuildRoom()
    local placed, clicks = 0, 0
    for _, batch in ipairs(GetHouse().batches) do
        if batch.roomId == marked.id then
            local before = placed
            for _, piece in ipairs(batch.pieces) do
                if not piece.isProbe then placed = placed + 1 end
            end
            if placed > before then clicks = clicks + 1 end
        end
    end
    plan = AD.Planner.Start({
        room = room,
        clear = marked.clear,
        style = AD.GetStyle(),
        choice = AD.GetChoice(),
        amount = marked.amount,
        isAdding = isAdding,
        placed = placed,
        clicks = clicks,
        slots = marked.slots,
        useOdd = sv.useOdd,
        stock = stock,
        fixed = AD.GetFixed(room),
        limits = AD.GetLimits(stock),
        paintingHeight = marked.paintingHeight,
        ceiling = marked.ceiling,
        random = zo_random,
    })
end

-- Works on the plan for some milliseconds. Returns true when it's ready and queued.
function AD.ContinuePlan(milliseconds)
    local startedAt = GetGameTimeMilliseconds()
    plan.spent = (plan.spent or 0) + milliseconds
    plan.isLate = plan.spent > PLAN_LIMIT_MS
    repeat
        if AD.Planner.Step(plan) then
            local pieces = AD.Planner.GetResult(plan)
            for index, piece in ipairs(pieces) do
                AD.Queue.Add("place", piece, zo_strformat("Placing furniture: <<1>> of <<2>>", index, #pieces))
            end
            GetRoom().slots = plan.best.slots
            AD.hint = AD.Planner.GetHallProblem(plan) or AD.Planner.GetChoiceProblem(plan) or AD.Planner.GetChandelierProblem(plan)
            AD.wishes, AD.hasMore = nil, AD.Planner.HasMore(plan)
            if not AD.hasMore then AD.wishes = AD.Planner.GetWishes(plan) end
            isHouseFull = next(plan.limits) ~= nil
            for _, limit in pairs(plan.limits) do
                if limit > 0 then isHouseFull = false end
            end
            plan = nil
            AddBatch()
            return true
        end
    until GetGameTimeMilliseconds() - startedAt >= milliseconds
    AD.SetProgress(zo_strformat("Planning the room: <<1>>%", zo_round(AD.Planner.GetProgress(plan) * 100)))
    return false
end

-- Where a planned piece goes now, with your latest corrections. Returns nil for one that was
-- only put down to be measured.
function AD.GetTarget(piece)
    local size = AD.GetSize(piece.dataId)
    if not size or not piece.yaw then return nil end
    local turns = AD.Planner.GetStance(piece.kind, size, AD.GetTurns(piece.kind, piece.dataId))
    local measures = AD.GetMeasures()
    local x, y, z, pitch, yaw, roll = AD.Layout.Place(piece, size, turns, measures.wallDistance, measures.paintingHeight)
    if piece.onModel then y = y + (sv.lifts[piece.onModel] or 0) - (piece.lift or 0) end
    if piece.ceiling then
        local room = GetRoom()
        y = y + (room.ceiling or room.lastCeiling or piece.ceiling) - piece.ceiling
    end
    return x, y, z, pitch, yaw, roll
end

------------------------------------------------------------------------
-- Pieces that were placed
------------------------------------------------------------------------

function AD.IsPlaced(furnitureId)
    local _, _, dataId = GetPlacedHousingFurnitureInfo(furnitureId)
    return dataId ~= nil and dataId ~= 0
end

function AD.IsAt(furnitureId, x, y, z, pitch, yaw, roll)
    local nowX, nowY, nowZ = HousingEditorGetFurnitureWorldPosition(furnitureId)
    if nowX ~= x or nowY ~= y or nowZ ~= z then return false end
    local nowPitch, nowYaw, nowRoll = HousingEditorGetFurnitureOrientation(furnitureId)
    return AD.Layout.IsSameTurn(nowPitch, nowYaw, nowRoll, pitch, yaw, roll, SAME_TURN_COS)
end

-- roomId: the room it was placed for. A late piece may come when you've chosen another one.
function AD.RememberPiece(piece, roomId)
    local house = GetHouse()
    if not house then return end
    local isKnown = false
    for _, room in ipairs(house.rooms) do isKnown = isKnown or room.id == roomId end
    if not isKnown then roomId = GetRoom().id end
    local batch = AD.GetLastBatch(roomId)
    if not batch then
        batch = { roomId = roomId, pieces = {} }
        house.batches[#house.batches + 1] = batch
    end
    -- Not needed any more, and it would only make the saved file bigger.
    piece.spots, piece.role, piece.collectibleId = nil, nil, nil
    batch.pieces[#batch.pieces + 1] = piece
end

-- Also called when you put one of them away by hand.
function AD.ForgetPiece(id)
    local house = GetHouse()
    if not house then return end
    for batchIndex = #house.batches, 1, -1 do
        local pieces = house.batches[batchIndex].pieces
        for index = #pieces, 1, -1 do
            if pieces[index].id == id then
                table.remove(pieces, index)
                if not AD.Queue.IsBusy() then
                    if #pieces == 0 then table.remove(house.batches, batchIndex) end
                    AD.RefreshWindow()
                end
                return
            end
        end
    end
end

-- Is a piece still in its place? It may have been turned.
-- atX, atY, atZ, atPitch, atYaw, atRoll: where the addon put it last.
function AD.IsInPlace(piece)
    if not piece.atYaw then return false end
    local x, y, z = HousingEditorGetFurnitureWorldPosition(StringToId64(piece.id))
    return zo_abs(x - piece.atX) <= HAND_MOVED_CM and zo_abs(y - piece.atY) <= HAND_MOVED_CM
        and zo_abs(z - piece.atZ) <= HAND_MOVED_CM
end

-- The game may describe a piece that faces backwards as turned over twice. Then only the place
-- counts.
local function IsWhereWePutIt(piece)
    if not AD.IsInPlace(piece) then return false end
    local pitch, yaw, roll = HousingEditorGetFurnitureOrientation(StringToId64(piece.id))
    return math.cos(pitch) < 0
        or AD.Layout.IsSameTurn(pitch, yaw, roll, piece.atPitch or 0, piece.atYaw, piece.atRoll or 0, HAND_TURNED_COS)
end

------------------------------------------------------------------------
-- Decorate, undo, adjust
------------------------------------------------------------------------

local function CanWork()
    if AD.Queue.IsBusy() then return false end
    local problem
    if not AD.IsInOwnHouse() then
        problem = "Go to a house you own first."
    elseif IsUnitInCombat("player") then
        problem = "You can't do this in combat."
    elseif HousingEditorIsSelectingHousingObject() then
        problem = "Put down the furniture you're holding first."
    end
    if problem then
        AD.SetStatus(problem, true)
        return false
    end
    return true
end

local function QueueRemovals(pieces)
    for index = #pieces, 1, -1 do
        AD.Queue.Add("remove", pieces[index],
            zo_strformat("Putting furniture away: <<1>> of <<2>>", #pieces - index + 1, #pieces))
    end
end

local function StartPlanning(status)
    AD.wishes, AD.hint, AD.hasMore = nil, nil, nil
    AD.LearnBoards()
    AD.Queue.Add("survey")
    if AD.Queue.Start() then AD.SetStatus(status) end
end

local function CanPlan()
    if not CanWork() then return false end
    local isReady, text = AD.GetRoomState()
    if not isReady then
        AD.SetStatus(text, true)
        return false
    end
    if not AD.IsRoomDecorated() then
        local style, isFound = AD.GetStyle(), false
        for _, model in ipairs(AD.GetOwned()) do
            isFound = isFound or AD.Styles.TakesModel(style, model, sv.useOdd)
        end
        if not isFound then
            AD.SetStatus("Found no furniture for this. It has to be in your bags, bank, storage or furnishing vault, and its group turned on.", true)
            return false
        end
    end
    markedAt = nil
    return true
end

-- In a room that's already decorated, this puts the last try away and makes a new one.
function AD.Decorate()
    if not CanPlan() then return end
    isAdding = false
    QueueRemovals(GetRoomPieces())
    StartPlanning("Decorating...")
end

-- Keeps everything where it is and fits in what you own by now.
function AD.AddMore()
    if not CanPlan() then return end
    isAdding = AD.IsRoomDecorated()
    StartPlanning("Adding furniture...")
end

function AD.Undo()
    if not CanWork() then return end
    local batch = AD.GetLastBatch()
    if not batch then return end
    AD.LearnBoards()
    QueueRemovals(batch.pieces)
    if AD.Queue.Start() then AD.SetStatus("Putting furniture away...") end
end

-- Puts away all pieces of one model from this room, with what stands on them, and doesn't use
-- the model again.
function AD.SkipModel(dataId)
    if not CanWork() then return end
    sv.skipped[dataId] = true
    for _, piece in ipairs(GetRoomPieces()) do
        if piece.dataId == dataId or piece.onModel == dataId then AD.Queue.Add("remove", piece) end
    end
    if AD.Queue.Start() then AD.SetStatus("Putting furniture away...") end
end

function AD.CountSkipped()
    return NonContiguousCount(sv.skipped)
end

function AD.ClearSkipped()
    ZO_ClearTable(sv.skipped)
    AD.SetStatus("All furniture can be used again.")
end

-- Moves this room's pieces to match the settings. Pieces you moved by hand stay.
local function Relayout()
    relayoutPending = false
    if not AD.IsRoomDecorated() then return end
    if AD.Queue.IsBusy() then
        relayoutPending = true -- OnQueueFinished comes back to it
        return
    end
    if not CanWork() then return end
    local count = 0
    for _, piece in ipairs(GetRoomPieces()) do
        local x, y, z, pitch, yaw, roll = AD.GetTarget(piece)
        if x and IsWhereWePutIt(piece) and not AD.IsAt(StringToId64(piece.id), x, y, z, pitch, yaw, roll) then
            AD.Queue.Add("move", piece)
            count = count + 1
        end
    end
    if count > 0 and AD.Queue.Start() then AD.SetStatus("Adjusting...") end
end

local relayoutCall
local function RelayoutSoon()
    if relayoutCall then zo_removeCallLater(relayoutCall) end
    relayoutCall = zo_callLater(function()
        relayoutCall = nil
        Relayout()
    end, RELAYOUT_DELAY_MS)
    AD.RefreshWindow()
end

-- For this room, and for the ones you mark from now on.
local function ChangeMeasure(name, step, least, most)
    local value = zo_clamp(AD.GetMeasures()[name] + step, least, most)
    sv[name], AD.GetMeasures()[name] = value, value
    RelayoutSoon()
end

function AD.ChangeWallDistance(step)
    ChangeMeasure("wallDistance", step, 0, 100)
end

function AD.ChangePaintingHeight(step)
    ChangeMeasure("paintingHeight", step, 60, 600)
end

-- Chandeliers hang from it, so they are only used once you've set it.
function AD.ChangeCeiling(step)
    local room = GetRoom()
    if not room then return end
    if not room.ceiling then
        room.ceiling = FIRST_CEILING
    elseif step < 0 and room.ceiling <= LOWEST_CEILING then
        room.ceiling, room.lastCeiling = nil, room.ceiling
    else
        room.ceiling = zo_min(room.ceiling + step, HIGHEST_CEILING)
    end
    RelayoutSoon()
end

function AD.TurnGroup(groupId)
    sv.groupTurns[groupId] = ((sv.groupTurns[groupId] or 0) + 1) % 4
    RelayoutSoon()
end

function AD.TurnModel(dataId)
    local turns = ((sv.modelTurns[dataId] or 0) + 1) % 4
    sv.modelTurns[dataId] = turns ~= 0 and turns or nil
    RelayoutSoon()
end

-- Some tables have an edge or a back that is higher than the top. Things on them would float.
function AD.ChangeLift(dataId, step)
    local lift = zo_clamp((sv.lifts[dataId] or 0) + step, -200, 100)
    sv.lifts[dataId] = lift ~= 0 and lift or nil
    RelayoutSoon()
end

function AD.SetGroupUsed(groupId, isUsed)
    sv.use[groupId] = isUsed
    AD.RefreshWindow()
end

function AD.SetOddUsed(isUsed)
    sv.useOdd = isUsed
    AD.RefreshWindow()
end

------------------------------------------------------------------------
-- When the queue is done
------------------------------------------------------------------------

local function DescribeAmount(count, one, many)
    return count == 1 and ("1 " .. one) or (count .. " " .. many)
end

local function Describe(report)
    local parts = {}
    if report.placed then
        parts[#parts + 1] = "Placed " .. DescribeAmount(report.placed, "piece", "pieces") .. "."
    elseif report.isPlanned and isHouseFull then
        parts[#parts + 1] = "The house has no space for more furnishings."
    elseif report.isPlanned then
        parts[#parts + 1] = "Found nothing more that fits in this room."
    elseif report.removed then
        parts[#parts + 1] = "Put away " .. DescribeAmount(report.removed, "piece", "pieces") .. "."
    elseif report.moved then
        parts[#parts + 1] = "Adjusted."
    end
    if report.failed then
        parts[#parts + 1] = DescribeAmount(report.failed, "piece", "pieces") .. " didn't work: " .. (report.reason or "")
    elseif report.reason and not report.placed then
        parts[#parts + 1] = report.reason
    end
    if AD.hint and report.isPlanned and not isHouseFull then parts[#parts + 1] = AD.hint end
    if report.isStopped then
        parts[#parts + 1] = "Stopped."
    elseif report.isPlanned and not isHouseFull and AD.hasMore then
        parts[#parts + 1] = "There's more: each click on Add New Furniture makes the room fuller."
    elseif report.isPlanned and not isHouseFull and AD.wishes and #AD.wishes > 0 then
        parts[#parts + 1] = "This room could still use " .. table.concat(AD.wishes, ", ") .. "."
    end
    return table.concat(parts, " ")
end

function AD.OnQueueFinished(report, message)
    local house = GetHouse()
    if house then
        RemoveEmptyBatches(house.batches)
        -- You may have walked on. The room it worked on stays chosen, for Undo and the report.
        lastInside = FindRoomAround(house)
    end
    plan = nil
    if report.placed and not message then PlaySound(SOUNDS.HOUSING_EDITOR_PLACE_ITEM) end
    AD.SetStatus(message or Describe(report), message ~= nil or report.failed ~= nil)
    if not AD.IsWindowOpen() then AD.CloseEditor() end
    if relayoutPending then RelayoutSoon() end
end

-- The addon opened the housing editor to work, so it also closes it, with the window.
function AD.CloseEditor()
    if AD.openedEditor and GetHousingEditorMode() == HOUSING_EDITOR_MODE_SELECTION then
        HousingEditorRequestModeChange(HOUSING_EDITOR_MODE_DISABLED)
    end
    AD.openedEditor = false
end

------------------------------------------------------------------------
-- Start
------------------------------------------------------------------------

local function OnEditorModeChanged(_, _, newMode)
    if newMode == HOUSING_EDITOR_MODE_DISABLED then AD.openedEditor = false end
end

local function OnPlayerActivated()
    -- Nothing from the last house goes on in this one.
    relayoutPending = false
    if relayoutCall then zo_removeCallLater(relayoutCall) end
    relayoutCall = nil
    local wasBusy = AD.Queue.Abort()
    AD.openedEditor, lastInside, markedAt = false, nil, nil
    if not wasBusy then AD.SetStatus("") end
end

local function OnAddOnLoaded(_, addOnName)
    if addOnName ~= NAME then return end
    EVENT_MANAGER:UnregisterForEvent(NAME, EVENT_ADD_ON_LOADED)

    sv = ZO_SavedVars:NewAccountWide("AutoDecorator_SV", 1, nil, DEFAULTS)
    houses = ZO_SavedVars:NewAccountWide("AutoDecorator_SV", 1, "Houses " .. GetWorldName(), { list = {} }).list

    ZO_CreateStringId("SI_BINDING_NAME_AUTODECORATOR_TOGGLE", "Show or Hide Window")
    ZO_CreateStringId("SI_BINDING_NAME_AUTODECORATOR_MARK_CORNER", "Mark Corner Here")
    ZO_CreateStringId("SI_BINDING_NAME_AUTODECORATOR_KEEP_CLEAR", "Keep Clear Here")
    SLASH_COMMANDS["/decorate"] = function(argument)
        if argument == "measure" then
            -- In case a size was read wrong.
            ZO_ClearTable(sv.sizes)
            ZO_ClearTable(sv.boards)
            AD.SetStatus("All furniture will be measured again.")
        else
            AD.ToggleWindow()
        end
    end

    AD.InitializeWindow()

    local Queue = AD.Queue
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_HOUSING_FURNITURE_PLACED, Queue.OnPlaced)
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_HOUSING_FURNITURE_MOVED, Queue.OnMoved)
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_HOUSING_FURNITURE_REMOVED, Queue.OnRemoved)
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_HOUSING_EDITOR_REQUEST_RESULT, Queue.OnResult)
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_HOUSING_EDITOR_MODE_CHANGED, OnEditorModeChanged)
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_PLAYER_ACTIVATED, OnPlayerActivated)
end

EVENT_MANAGER:RegisterForEvent(NAME, EVENT_ADD_ON_LOADED, OnAddOnLoaded)
