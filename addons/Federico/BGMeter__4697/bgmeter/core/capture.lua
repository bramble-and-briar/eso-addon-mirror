BGMeter = BGMeter or {}
local BGMeter = BGMeter

local Capture = {}

local SAMPLE_NAME = "BGMeterScoreSample"
local SAMPLE_MS   = 5000
local POS_NAME    = "BGMeterPosSample"
local POS_MS      = 3000
local ME_NAME     = "BGMeterMeSample"
local ME_MS       = 1000
local MAX_PINS    = 8
local MAX_ME      = 1500

local active = nil
local baseline = nil
local vet_retries = 0
local VET_RETRY_MAX = 120
local obj_lookup = {}
local obj_last = {}
local relic_lookup = {}

local MAX_OBJ_EVENTS = 600

local Prof = BGMeter.Prof
local Val = BGMeter.Validate
local MAX_SCORE_SAMPLES = 1000
local MAX_KILLS = 1000

local MAX_POS = 900

local function presize(t, n)
    for i = 1, n do t[i] = 0 end
    for i = n, 1, -1 do t[i] = nil end
    return t
end

local MAX_ENTRIES = 32
local entry_rec = presize({}, MAX_ENTRIES)
local entry_n = 0
local extra_type = {}

local MAX_COUNTER_EVENTS = 4096
local COUNTER_STRIDE = 3
local counter_type = {}
local counter_slow = {}
local counter_objectives = true
local counter_full = false

local function step(name, fn, ...)
    return BGMeter.zenimax.events.protect("capture." .. name, fn, ...)
end

local function team_list()
    local C = BGMeter.zenimax.constants
    return { C.BATTLEGROUND_TEAM_FIRE_DRAKES, C.BATTLEGROUND_TEAM_PIT_DAEMONS, C.BATTLEGROUND_TEAM_STORM_LORDS }
end

local function current_round()
    local A = BGMeter.zenimax.api
    return A.get_bg_round_index() or 1
end

local function read_score(i, stype, round)
    if stype == nil then return 0 end
    local A = BGMeter.zenimax.api
    local v = A.get_entry_cumulative(i, stype, round)
    if v == nil then v = A.get_entry_score(i, stype, round) end
    return (v or 0) + 0
end

local function clean_name(raw)
    if not raw or raw == "" then return nil end
    local f = zo_strformat("<<1>>", raw)
    if f ~= "" then return f end
    return (raw:gsub("%^.*$", ""))
end

local function count_entry_medals(i, round)
    local A = BGMeter.zenimax.api
    local count, last, ids, counts = 0, nil, {}, {}

    A.gen_cumulative_medals(i, round)
    for _ = 1, 64 do
        local id = A.get_next_cumulative_medal(last)
        if not id then break end
        local n = A.get_cumulative_medal_count(id) or 1
        count = count + n
        ids[#ids + 1] = id
        counts[id] = n
        last = id
    end

    if count == 0 then
        last = nil
        for _ = 1, 64 do
            local id = A.get_next_entry_medal(i, round, last)
            if not id then break end
            local n = A.get_entry_medal_count(i, id, round) or 1
            count = count + n
            ids[#ids + 1] = id
            counts[id] = n
            last = id
        end
    end

    return count, ids, counts
end

function Capture.read_battle(m)
    local A = BGMeter.zenimax.api
    local C = BGMeter.zenimax.constants
    local Match = BGMeter.Match
    local round = current_round()
    local n = A.get_num_entries(round) or 0

    m.battle = {}
    for i = 1, n do
        local row = Match.new_row()
        local charName, displayName, team, isLocal = A.get_entry_info(i, round)
        row.charName    = clean_name(charName)
        row.displayName = clean_name(displayName)
        row.team        = team or A.get_entry_team(i, round)
        row.isLocal     = isLocal and true or false
        row.classId     = A.get_entry_class(i, round)
        row.lives       = A.get_entry_lives(i, round)
        row.damage      = read_score(i, C.SCORE_TRACKER_TYPE_DAMAGE_DONE, round)
        row.healing     = read_score(i, C.SCORE_TRACKER_TYPE_HEALING_DONE, round)
        row.taken       = read_score(i, C.SCORE_TRACKER_TYPE_DAMAGE_TAKEN, round)
        row.kills       = read_score(i, C.SCORE_TRACKER_TYPE_KILL, round)
        row.deaths      = read_score(i, C.SCORE_TRACKER_TYPE_DEATH, round)
        row.assists     = read_score(i, C.SCORE_TRACKER_TYPE_ASSISTS, round)
        row.score       = read_score(i, C.SCORE_TRACKER_TYPE_SCORE, round)
        row.caps        = read_score(i, C.SCORE_TRACKER_TYPE_FLAG_CAPTURED, round)
        row.defPts      = read_score(i, C.SCORE_TRACKER_TYPE_CAPTURE_DEFENSE_POINTS, round)
        row.carried     = read_score(i, C.SCORE_TRACKER_TYPE_FLAG_CARRIED_TIME, round)
        row.carrierKills = read_score(i, C.SCORE_TRACKER_TYPE_KILLED_FLAG_CARRIER, round)
        row.capKillAtt  = read_score(i, C.SCORE_TRACKER_TYPE_CAPTURE_KILLED_ATTACKER, round)
        row.capKillDef  = read_score(i, C.SCORE_TRACKER_TYPE_CAPTURE_KILLED_DEFENDER, round)
        row.carrierDmg  = read_score(i, C.SCORE_TRACKER_TYPE_DAMAGED_FLAG_CARRIER, round)
        row.carrierHeal = read_score(i, C.SCORE_TRACKER_TYPE_HEALED_FLAG_CARRIER, round)
        row.defHeal     = read_score(i, C.SCORE_TRACKER_TYPE_HEALING_DEFENDERS, round)
        row.medals, row.medalIds, row.medalCounts = count_entry_medals(i, round)
        m.battle[#m.battle + 1] = row
    end
    return m
end

local function read_teams(m)
    local A = BGMeter.zenimax.api
    local round = current_round()
    local present = {}
    for _, row in ipairs(m.battle) do
        if row.team ~= nil then present[row.team] = true end
    end
    local order = {}
    for _, t in ipairs(team_list()) do
        if t ~= nil and (present[t] or next(present) == nil) then
            order[#order + 1] = t
        end
    end
    local teams = {}
    for _, t in ipairs(order) do
        teams[#teams + 1] = {
            team      = t,
            score     = A.get_team_score(round, t) or 0,
            roundsWon = A.get_rounds_won(t) or 0,
        }
    end
    m.teams = teams
    m.numRounds = (m.bgId and A.get_num_rounds(m.bgId)) or 1
end

local function read_result(localTeam)
    local A = BGMeter.zenimax.api
    local C = BGMeter.zenimax.constants
    if localTeam == nil then return nil end
    local r = A.get_result_for_team(localTeam)
    if r == nil then return nil end
    return C.RESULT_LABEL[r]
end

local function obj_key(keepId, objectiveId)
    return tostring(keepId) .. ":" .. tostring(objectiveId)
end

local function register_objective(keepId, objectiveId, ctx, name)
    if not active or not active.objectives then return nil end
    local key = obj_key(keepId, objectiveId)
    local idx = obj_lookup[key]
    if idx then
        local cleaned = clean_name(name)
        if cleaned then active.objectives.list[idx].name = cleaned end
        return idx
    end
    local A = BGMeter.zenimax.api
    local C = BGMeter.zenimax.constants
    local list = active.objectives.list
    idx = #list + 1
    local desig = A.get_objective_designation(keepId, objectiveId, ctx)
    list[idx] = {
        keepId = keepId,
        objectiveId = objectiveId,
        ctx = ctx,
        letter = (desig ~= nil and C.OBJ_LETTER[desig]) or tostring(idx),
        name = clean_name(name),
    }
    obj_lookup[key] = idx
    return idx
end

local function record_obj_event(idx, controlEvent, controlState, owner)
    local A = BGMeter.zenimax.api
    local C = BGMeter.zenimax.constants
    local ob = active.objectives
    if #ob.t >= MAX_OBJ_EVENTS then return false end
    local last = obj_last[idx]
    if controlEvent == C.OBJ_EVENT_INFLUENCE and last
        and last.st == controlState and last.own == owner then
        return false
    end
    local slot = obj_last[idx]
    if slot then
        slot.st, slot.own = controlState, owner
    else
        obj_last[idx] = { st = controlState, own = owner }
    end
    local i = #ob.t + 1
    ob.t[i]   = (A.now_ms() or 0) - (active.startMs or 0)
    ob.r[i]   = current_round()
    ob.o[i]   = idx
    ob.ev[i]  = controlEvent or -1
    ob.st[i]  = controlState or -1
    ob.own[i] = owner or -1
    return true
end

local function scan_objectives(reason)
    local A = BGMeter.zenimax.api
    local C = BGMeter.zenimax.constants
    local Log = BGMeter.Log
    local n = A.get_num_objectives() or 0
    for i = 1, n do
        local keepId, objectiveId, ctx = A.get_objective_ids(i)
        if keepId and objectiveId then
            local isBg = A.is_bg_objective(keepId, objectiveId, ctx)
            local otype = A.get_objective_type(keepId, objectiveId, ctx)
            local name = A.get_objective_info(keepId, objectiveId, ctx)
            if isBg and otype == C.OBJECTIVE_CAPTURE_AREA then
                local idx = register_objective(keepId, objectiveId, ctx, name)
                if idx then
                    local st = A.get_objective_control_state(keepId, objectiveId, ctx)
                    local owner = A.get_capture_area_owner(keepId, objectiveId, ctx)
                    record_obj_event(idx, -1, st, owner)
                    Log.debug("scan: [%s] %s st=%s own=%s ids=%s:%s",
                        tostring(active.objectives.list[idx].letter), tostring(clean_name(name)),
                        tostring(C.OBJ_STATE_LABEL[st] or st), tostring(owner),
                        tostring(keepId), tostring(objectiveId))
                end
            elseif isBg then
                Log.debug("scan: skipped non-capture-area objective type=%s name=%s ids=%s:%s",
                    tostring(otype), tostring(clean_name(name)), tostring(keepId), tostring(objectiveId))
            end
        end
    end
    Log.debug("objective scan (%s): %d total, %d capture areas tracked",
        tostring(reason), n, active and #active.objectives.list or 0)
end

function Capture.on_objective(_, keepId, objectiveId, ctx, name, controlEvent, controlState, owner)
    if not active or not active.objectives then return end
    local idx = register_objective(keepId, objectiveId, ctx, name)
    if not idx then return end
    if record_obj_event(idx, controlEvent, controlState, owner) then
        local C = BGMeter.zenimax.constants
        BGMeter.Log.debug("obj %s ev=%s st=%s own=%s",
            tostring(active.objectives.list[idx].letter),
            tostring(C.OBJ_EVENT_LABEL[controlEvent] or controlEvent),
            tostring(C.OBJ_STATE_LABEL[controlState] or controlState),
            tostring(owner))
    end
end

local function obj_elapsed()
    local A = BGMeter.zenimax.api
    return (A.now_ms() or 0) - ((active and active.startMs) or 0)
end

local MAX_RELIC_EVENTS = 400
local caps_snap = {}

local function snap_caps()
    local A = BGMeter.zenimax.api
    local C = BGMeter.zenimax.constants
    local round = current_round()
    local n = A.get_num_entries(round) or 0
    for i = 1, n do
        local charName, disp = A.get_entry_info(i, round)
        local nm = clean_name(disp or charName)
        if nm then
            caps_snap[nm] = read_score(i, C.SCORE_TRACKER_TYPE_FLAG_CAPTURED, round)
        end
    end
end

local function scan_goal(rl, evIdx, team)
    local A = BGMeter.zenimax.api
    local C = BGMeter.zenimax.constants
    local round = current_round()
    local n = A.get_num_entries(round) or 0
    local bestName, bestDelta = nil, 0
    for i = 1, n do
        local charName, disp, eteam = A.get_entry_info(i, round)
        local nm = clean_name(disp or charName)
        if nm then
            local caps = read_score(i, C.SCORE_TRACKER_TYPE_FLAG_CAPTURED, round)
            local d = caps - (caps_snap[nm] or 0)
            caps_snap[nm] = caps
            if d > bestDelta and (not team or team == 0 or eteam == team) then
                bestName, bestDelta = nm, d
            end
        end
    end
    if bestName then
        rl.who[evIdx] = bestName
        BGMeter.Log.debug("goal attribution: %s (+%d caps) -> relic event %d", bestName, bestDelta, evIdx)
    else
        BGMeter.Log.debug("goal attribution: no caps delta visible for relic event %d", evIdx)
    end
end

local function record_relic_event(keepId, objectiveId, name, home, controlEvent, hold, last)
    local rl = active.relics
    if not rl or #rl.t >= MAX_RELIC_EVENTS then return nil end
    local key = obj_key(keepId, objectiveId)
    local idx = relic_lookup[key]
    if not idx then
        idx = #rl.list + 1
        rl.list[idx] = { keepId = keepId, objectiveId = objectiveId, name = clean_name(name), home = home }
        relic_lookup[key] = idx
    elseif home and home ~= 0 and not rl.list[idx].home then
        rl.list[idx].home = home
    end
    local i = #rl.t + 1
    rl.t[i]    = obj_elapsed()
    rl.r[i]    = current_round()
    rl.o[i]    = idx
    rl.ev[i]   = controlEvent or -1
    rl.hold[i] = hold or 0
    rl.last[i] = last or 0
    return i
end

function Capture.on_flag(_, keepId, objectiveId, ctx, name, controlEvent, controlState, origOwner, holder, lastHolder, pinType)
    if not active then return end
    local C = BGMeter.zenimax.constants
    local ei = record_relic_event(keepId, objectiveId, name, origOwner, controlEvent, holder, lastHolder)
    local evl = C.OBJ_EVENT_LABEL[controlEvent]
    if evl == "flag_taken" then
        snap_caps()
    elseif evl == "captured" and ei then
        local rl = active.relics
        local team = lastHolder
        local function attribute()
            if rl.who[ei] == nil then scan_goal(rl, ei, team) end
        end
        if type(zo_callLater) == "function" then
            zo_callLater(attribute, 800)
            zo_callLater(attribute, 2500)
            zo_callLater(attribute, 6000)
        else
            attribute()
        end
    end
    BGMeter.Log.debug("relic t=%s %s ev=%s st=%s orig=%s hold=%s last=%s pin=%s ids=%s:%s",
        BGMeter.Format.duration(obj_elapsed()), tostring(clean_name(name)),
        tostring(C.OBJ_EVENT_LABEL[controlEvent] or controlEvent),
        tostring(C.OBJ_STATE_LABEL[controlState] or controlState),
        tostring(origOwner), tostring(holder), tostring(lastHolder),
        tostring(pinType), tostring(keepId), tostring(objectiveId))
end

function Capture.on_murderball(_, keepId, objectiveId, ctx, name, controlEvent, controlState, holder, lastHolder, holderRaw, holderDisp, lastRaw, lastDisp, pinType)
    if not active then return end
    local C = BGMeter.zenimax.constants
    local ei = record_relic_event(keepId, objectiveId, name, nil, controlEvent, holder, lastHolder)
    if ei and C.OBJ_EVENT_LABEL[controlEvent] == "flag_taken" then
        active.relics.who[ei] = clean_name(holderDisp or holderRaw)
    end
    BGMeter.Log.debug("ball t=%s %s ev=%s st=%s hold=%s(%s) last=%s(%s) pin=%s ids=%s:%s",
        BGMeter.Format.duration(obj_elapsed()), tostring(clean_name(name)),
        tostring(C.OBJ_EVENT_LABEL[controlEvent] or controlEvent),
        tostring(C.OBJ_STATE_LABEL[controlState] or controlState),
        tostring(holder), tostring(clean_name(holderDisp) or clean_name(holderRaw) or "?"),
        tostring(lastHolder), tostring(clean_name(lastDisp) or clean_name(lastRaw) or "?"),
        tostring(pinType), tostring(keepId), tostring(objectiveId))
end

local function new_player_rec(tl, team)
    local S = BGMeter.Match.SERIES
    local rec = { d = presize({}, MAX_SCORE_SAMPLES) }
    for k = 1, #S do rec[S[k].raw] = presize({}, MAX_SCORE_SAMPLES) end
    if team and team ~= 0 then rec.tm = team end
    tl.np = (tl.np or 0) + 1
    rec.id = tl.np
    local lv = {}
    for k = 1, #BGMeter.Match.COUNTERS do lv[k] = 0 end
    rec.lv = lv
    return rec
end

local function sample_players(tl, i, round)
    local A = BGMeter.zenimax.api
    local C = BGMeter.zenimax.constants
    entry_n = 0
    local n = A.get_num_entries(round) or 0
    if n <= 0 then return end
    tl.p = tl.p or {}
    for e = 1, n do
        local charName, displayName, team = A.get_entry_info(e, round)
        local nm = clean_name(displayName or charName)
        local rec = nm and tl.p[nm]
        if nm then
            if not rec then rec = new_player_rec(tl, team); tl.p[nm] = rec end
            rec.d[i] = read_score(e, C.SCORE_TRACKER_TYPE_DAMAGE_DONE, round)
            if not rec.f then rec.f = i end
            if team and team ~= 0 then rec.tm = team end
        end
        entry_rec[e] = rec or false
    end
    entry_n = n
end

local function sample_extras(i, round)
    local S = BGMeter.Match.SERIES
    for e = 1, entry_n do
        local rec = entry_rec[e]
        if rec then
            for k = 1, #S do
                rec[S[k].raw][i] = read_score(e, extra_type[k], round)
            end
        end
    end
end

local function sample_counters(tl, i, round, full)
    local ev = tl.ev
    if not ev then return end
    local Match = BGMeter.Match
    local nk = #Match.COUNTERS
    local ids = Match.COUNTER_IDS
    for e = 1, entry_n do
        local rec = entry_rec[e]
        local lv = rec and rec.lv
        if lv and rec.id < ids then
            local slow = counter_objectives and (full or (rec.id + i) % COUNTER_STRIDE == 0)
            for k = 1, nk do
                if slow or not counter_slow[k] then
                    local v = read_score(e, counter_type[k], round)
                    if v ~= lv[k] then
                        if ev.n < MAX_COUNTER_EVENTS then
                            local code = Match.counter_code(i, rec.id, k)
                            local at = ev.n + 1
                            ev.c[at] = code
                            ev.v[at] = v
                            ev.n = at
                        else
                            ev.over = ev.over + 1
                        end
                        lv[k] = v
                    end
                end
            end
        end
    end
end

local function q(v)
    if type(v) ~= "number" then return nil end
    return math.floor(math.max(0, math.min(1, v)) * 1000 + 0.5)
end

local function read_map()
    local A = BGMeter.zenimax.api
    if A.map_matches_player() == false then
        if A.world_map_showing() then return nil end
        A.set_map_to_player()
        if A.map_matches_player() == false then return nil end
    end
    local nx, ny = A.get_map_num_tiles()
    nx, ny = tonumber(nx) or 0, tonumber(ny) or 0
    if nx <= 0 or ny <= 0 or nx * ny > 36 then return nil end
    local tex = {}
    for i = 1, nx * ny do
        tex[i] = A.get_map_tile_texture(i) or ""
    end
    return { id = A.get_current_map_id(), name = clean_name(A.get_map_name()), nx = nx, ny = ny, tex = tex }
end

local function pin_slot(tl, keepId, objectiveId, ctx)
    local key = obj_key(keepId, objectiveId)
    local idx = tl.pinIdx[key]
    if idx then return idx end
    if #tl.pin >= MAX_PINS then return nil end
    local A = BGMeter.zenimax.api
    local C = BGMeter.zenimax.constants
    local name, otype = A.get_objective_info(keepId, objectiveId, ctx)
    idx = #tl.pin + 1
    tl.pin[idx] = { keepId = keepId, objectiveId = objectiveId, name = clean_name(name),
                    kind = (otype == C.OBJECTIVE_CAPTURE_AREA) and "area" or "carry",
                    x = presize({}, MAX_POS), y = presize({}, MAX_POS), ty = presize({}, MAX_POS) }
    tl.pinIdx[key] = idx
    return idx
end

local function sample_positions()
    if not active or not active.timeline then return end
    local A = BGMeter.zenimax.api
    local tl = active.timeline
    if not tl.pt then
        tl.pt, tl.pos, tl.pin, tl.pinIdx = presize({}, MAX_POS), {}, {}, {}
    end
    local i = #tl.pt + 1
    if i > MAX_POS then return end
    local now = (A.now_ms() or 0) - (active.startMs or 0)
    if i > 1 and tl.pt[i - 1] == now then return end
    Val.monotonic("pos", tl.pt[i - 1], now)
    tl.pt[i] = now
    local function put(name, x, y, inMap)
        if not name or x == nil or inMap == false then return end
        local rec = tl.pos[name]
        if not rec then rec = { x = presize({}, MAX_POS), y = presize({}, MAX_POS) }; tl.pos[name] = rec end
        rec.x[i], rec.y[i] = q(x), q(y)
    end
    local px, py, _, pin = A.get_map_player_position("player")
    put(active.localName, px, py, pin)
    local n = A.get_group_size() or 0
    for g = 1, math.min(n, 8) do
        local tag = A.get_group_unit_tag(g)
        if tag and A.are_units_equal(tag, "player") ~= true then
            local nm = clean_name(A.get_unit_display_name(tag)) or clean_name(A.get_unit_name(tag))
            if nm and nm ~= active.localName then
                local gx, gy, _, gin = A.get_map_player_position(tag)
                put(nm, gx, gy, gin)
            end
        end
    end
    for _, rec in pairs(tl.pos) do
        if rec.x[i] == nil then rec.x[i], rec.y[i] = 0, 0 end
    end
    local nobj = A.get_num_objectives() or 0
    for o = 1, math.min(nobj, MAX_PINS) do
        local keepId, objectiveId, ctx = A.get_objective_ids(o)
        if keepId and objectiveId and A.is_bg_objective(keepId, objectiveId, ctx) then
            local idx = pin_slot(tl, keepId, objectiveId, ctx)
            if idx then
                local ty, ox, oy = A.get_objective_pin_info(keepId, objectiveId, ctx)
                local pin = tl.pin[idx]
                pin.x[i], pin.y[i], pin.ty[i] = q(ox) or 0, q(oy) or 0, ty or 0
            end
        end
    end
    if not active.map or not active.map.tex or active.map.tex[1] == "" then
        active.map = read_map() or active.map
    end
end

local function discover_roster()
    if not active or not active.timeline then return end
    local A = BGMeter.zenimax.api
    local tl = active.timeline
    local round = current_round()
    local n = A.get_num_entries(round) or 0
    if n > 0 then
        tl.p = tl.p or {}
        for e = 1, n do
            local charName, displayName, team = A.get_entry_info(e, round)
            local nm = clean_name(displayName or charName)
            if nm and not tl.p[nm] then
                tl.p[nm] = new_player_rec(tl, team)
            end
        end
    end
    if not tl.pt then
        tl.pt, tl.pos, tl.pin, tl.pinIdx = presize({}, MAX_POS), {}, {}, {}
    end
    if active.localName and not tl.pos[active.localName] then
        tl.pos[active.localName] = { x = presize({}, MAX_POS), y = presize({}, MAX_POS) }
    end
    local g = A.get_group_size() or 0
    for i = 1, math.min(g, 8) do
        local tag = A.get_group_unit_tag(i)
        if tag and A.are_units_equal(tag, "player") ~= true then
            local nm = clean_name(A.get_unit_display_name(tag)) or clean_name(A.get_unit_name(tag))
            if nm and nm ~= active.localName and not tl.pos[nm] then
                tl.pos[nm] = { x = presize({}, MAX_POS), y = presize({}, MAX_POS) }
            end
        end
    end
end

local function discover_pins()
    if not active or not active.timeline then return end
    local A = BGMeter.zenimax.api
    local tl = active.timeline
    if not tl.pt then
        tl.pt, tl.pos, tl.pin, tl.pinIdx = presize({}, MAX_POS), {}, {}, {}
    end
    local nobj = A.get_num_objectives() or 0
    for o = 1, math.min(nobj, MAX_PINS) do
        local keepId, objectiveId, ctx = A.get_objective_ids(o)
        if keepId and objectiveId and A.is_bg_objective(keepId, objectiveId, ctx) then
            pin_slot(tl, keepId, objectiveId, ctx)
        end
    end
end

local function retry_vet_start()
    local vs = active.haul.vetStart
    if vs and vs.tier ~= nil then return end
    if vet_retries >= VET_RETRY_MAX then return end
    vet_retries = vet_retries + 1
    local s = BGMeter.Veterancy.snapshot()
    if s.tier ~= nil then
        active.haul.vetStart = s
        if baseline then baseline.vet = s end
    end
end

local function sample_me()
    if not active or not active.timeline then return end
    retry_vet_start()
    local A = BGMeter.zenimax.api
    local tl = active.timeline
    if not tl.mt then tl.mt, tl.mx, tl.my = presize({}, MAX_ME), presize({}, MAX_ME), presize({}, MAX_ME) end
    local i = #tl.mt + 1
    if i > MAX_ME then return end
    local now = (A.now_ms() or 0) - (active.startMs or 0)
    if i > 1 and tl.mt[i - 1] == now then return end
    local px, py = A.get_map_player_position("player")
    local qx, qy = q(px), q(py)
    if not qx or not qy then return end
    Val.monotonic("me", tl.mt[i - 1], now)
    tl.mt[i], tl.mx[i], tl.my[i] = now, qx, qy
end

local function note_experience(tag, name)
    if not active or not active.exp then return end
    local A = BGMeter.zenimax.api
    local nm = name or clean_name(A.get_unit_display_name(tag)) or clean_name(A.get_unit_name(tag))
    if not nm then return end
    local vet = A.get_unit_veterancy_rank_of(tag)
    local ava = A.get_unit_ava_rank_of(tag)
    local team = A.get_unit_bg_team(tag)
    local e = active.exp[nm]
    if not e then e = {}; active.exp[nm] = e end
    if type(vet) == "number" and vet > 0 then e.vet = vet end
    if type(ava) == "number" and ava > 0 then e.ava = ava end
    if team and team ~= 0 then e.tm = team end
end

local function scan_group_experience()
    if not active then return end
    local A = BGMeter.zenimax.api
    note_experience("player", active.localName)
    local n = A.get_group_size() or 0
    for g = 1, math.min(n, 8) do
        local tag = A.get_group_unit_tag(g)
        if tag and A.are_units_equal(tag, "player") ~= true then note_experience(tag) end
    end
end

function Capture.on_reticle_player()
    if not active then return end
    local A = BGMeter.zenimax.api
    if A.is_unit_player("reticleover") ~= true then return end
    note_experience("reticleover")
end

local function attach_experience(m)
    local exp = m.exp
    if not exp then return end
    for _, row in ipairs(m.battle or {}) do
        local e = (row.displayName and exp[row.displayName]) or (row.charName and exp[row.charName])
        if e then
            row.vet = e.vet
            row.ava = e.ava
        end
    end
    m.exp = nil
end

local function sample_scores()
    if not active or not active.timeline then return end
    local A = BGMeter.zenimax.api
    local tl = active.timeline
    local round = current_round()
    if active.lastRound and round ~= active.lastRound then
        BGMeter.Log.debug("round change: r%s -> r%s (rescanning objectives)",
            tostring(active.lastRound), tostring(round))
        scan_objectives("round change")
    end
    active.lastRound = round
    local i = #tl.t + 1
    tl.t[i] = (A.now_ms() or 0) - (active.startMs or 0)
    Val.monotonic("score", tl.t[i - 1], tl.t[i])
    tl.r[i] = round
    local teams = team_list()
    tl.s1[i] = (teams[1] ~= nil and A.get_team_score(round, teams[1])) or 0
    tl.s2[i] = (teams[2] ~= nil and A.get_team_score(round, teams[2])) or 0
    tl.s3[i] = (teams[3] ~= nil and A.get_team_score(round, teams[3])) or 0
    if not tl.p_off then
        if not step("players", sample_players, tl, i, round) then
            tl.p_off = true
        else
            if not tl.x_off and not step("extras", sample_extras, i, round) then tl.x_off = true end
            if not tl.c_off and not step("counters", sample_counters, tl, i, round, counter_full) then tl.c_off = true end
        end
    end
    counter_full = false
end

local function start_sampler()
    BGMeter.zenimax.events.register_update(SAMPLE_NAME, SAMPLE_MS, sample_scores)
    BGMeter.zenimax.events.register_update(POS_NAME, POS_MS, sample_positions)
    BGMeter.zenimax.events.register_update(ME_NAME, ME_MS, sample_me)
end

local function stop_sampler()
    BGMeter.zenimax.events.unregister_update(SAMPLE_NAME)
    BGMeter.zenimax.events.unregister_update(POS_NAME)
    BGMeter.zenimax.events.unregister_update(ME_NAME)
end

local function open_run(now)
    if not active then return end
    active.runs = active.runs or {}
    local last = active.runs[#active.runs]
    if last and last.b == nil then return end
    active.runs[#active.runs + 1] = { a = now - (active.startMs or 0) }
end

local function close_run(now)
    if not active or not active.runs then return end
    local last = active.runs[#active.runs]
    if last and last.b == nil then last.b = math.max(last.a, now - (active.startMs or 0)) end
end

function Capture.begin()
    local A = BGMeter.zenimax.api
    local Match = BGMeter.Match
    local Vet = BGMeter.Veterancy

    active = Match.new()
    active.startMs   = A.now_ms() or 0
    active.bgId      = A.get_bg_id()
    active.name      = clean_name(active.bgId and A.get_bg_name(active.bgId) or nil)
    active.gameType  = A.get_bg_game_type()
    active.localTeam = A.get_local_team()
    active.localName = clean_name(A.get_display_name()) or clean_name(A.get_char_name())
    active.teamSize  = active.bgId and A.get_bg_team_size(active.bgId) or nil
    active.numTeams  = active.bgId and A.get_bg_num_teams(active.bgId) or nil
    if active.teamSize then active.competitive = (active.teamSize == 4) end
    active.timeline  = { t = presize({}, MAX_SCORE_SAMPLES), r = presize({}, MAX_SCORE_SAMPLES),
                         s1 = presize({}, MAX_SCORE_SAMPLES), s2 = presize({}, MAX_SCORE_SAMPLES), s3 = presize({}, MAX_SCORE_SAMPLES),
                         teams = team_list() }
    active.killfeed  = presize({}, MAX_KILLS)
    active.exp       = {}
    active.objectives = { list = {}, t = presize({}, MAX_OBJ_EVENTS), r = presize({}, MAX_OBJ_EVENTS), o = presize({}, MAX_OBJ_EVENTS),
                          ev = presize({}, MAX_OBJ_EVENTS), st = presize({}, MAX_OBJ_EVENTS), own = presize({}, MAX_OBJ_EVENTS) }
    active.relics = { list = {}, t = presize({}, MAX_RELIC_EVENTS), r = presize({}, MAX_RELIC_EVENTS), o = presize({}, MAX_RELIC_EVENTS),
                      ev = presize({}, MAX_RELIC_EVENTS), hold = presize({}, MAX_RELIC_EVENTS), last = presize({}, MAX_RELIC_EVENTS), who = {} }
    obj_lookup = {}
    obj_last = {}
    relic_lookup = {}
    caps_snap = {}
    for k = 1, #Match.SERIES do
        extra_type[k] = BGMeter.zenimax.constants[Match.SERIES[k].counter]
    end
    for k = 1, #Match.COUNTERS do
        counter_type[k] = BGMeter.zenimax.constants[Match.COUNTERS[k].counter]
        counter_slow[k] = Match.COUNTERS[k].objective and true or false
    end
    local deathmatch = BGMeter.zenimax.constants.BATTLEGROUND_GAME_TYPE_DEATHMATCH
    counter_objectives = not (deathmatch ~= nil and active.gameType == deathmatch)
    counter_full = true
    active.timeline.ev = { n = 0, over = 0, c = presize({}, MAX_COUNTER_EVENTS), v = presize({}, MAX_COUNTER_EVENTS) }

    baseline = {
        ap  = A.get_alliance_points() or 0,
        cp  = A.get_cp_earned() or 0,
        vet = Vet.snapshot(),
    }
    active.haul.vetStart = baseline.vet
    vet_retries = 0

    active.map = read_map()
    start_sampler()
    step("roster", discover_roster)
    step("pins", discover_pins)
    sample_scores()
    step("positions", sample_positions)
    step("me", sample_me)
    step("experience", scan_group_experience)

    local C = BGMeter.zenimax.constants
    if A.get_bg_state() == C.BATTLEGROUND_STATE_RUNNING then
        active.runMs = active.startMs
        open_run(active.startMs)
    end
    BGMeter.Log.debug("match begin: bg=%s id=%s gameType=%s rounds=%s localTeam=%s teamSize=%s competitive=%s ap0=%d",
        tostring(active.name), tostring(active.bgId),
        tostring(C.GAME_TYPE_LABEL[active.gameType] or active.gameType),
        tostring(active.bgId and A.get_num_rounds(active.bgId)),
        tostring(active.localTeam), tostring(active.teamSize), tostring(active.competitive), baseline.ap)
    scan_objectives("match begin")
end

function Capture.on_ap(_, alliancePoints, _playSound, difference)
    if not active or not difference then return end
    active.haul.apGained = active.haul.apGained + difference
end

function Capture.on_xp(_, reason, _level, prev, current)
    if not active or not prev or not current then return end
    active.haul.xpGained = active.haul.xpGained + math.max(0, current - prev)
end

function Capture.on_cp(_, delta)
    if not active or not delta then return end
    active.haul.cpGained = active.haul.cpGained + delta
end

function Capture.on_reward_track(_, rewardTrackType, _trackId, prevTier, newTier)
    if not active then return end
    local C = BGMeter.zenimax.constants
    if rewardTrackType ~= C.REWARD_TRACK_TYPE_AVA_VETERANCY then return end
    if newTier and prevTier and newTier > prevTier then
        active.haul.vetRankUp = true
        BGMeter.Log.debug("veterancy tier up: %s -> %s", tostring(prevTier), tostring(newTier))
    end
end

function Capture.on_kill(_, killedChar, killedDisp, killedTeam, killerChar, killerDisp, killerTeam, killType, abilityId)
    if not active or not active.killfeed then return end
    local A = BGMeter.zenimax.api
    local killer = clean_name(killerDisp or killerChar)
    local killed = clean_name(killedDisp or killedChar)
    BGMeter.Log.debug("bg kill: %s (t%s) killed %s (t%s) type=%s",
        tostring(killer), tostring(killerTeam),
        tostring(killed), tostring(killedTeam), tostring(killType))
    local myDisp = A.get_display_name()
    local myChar = A.get_char_name()
    local kind = nil
    if (killerDisp and killerDisp == myDisp) or (killerChar and killerChar == myChar) then
        kind = "kill"
    elseif (killedDisp and killedDisp == myDisp) or (killedChar and killedChar == myChar) then
        kind = "death"
    end
    local t = (A.now_ms() or 0) - (active.startMs or 0)
    local entry = {
        t = t, kind = kind,
        kn = killer, dn = killed,
        kt = killerTeam, dt = killedTeam,
        ty = killType,
    }
    if type(abilityId) == "number" and abilityId > 0 then entry.ab = abilityId end
    if kind then
        local px, py = A.get_map_player_position("player")
        local qx, qy = q(px), q(py)
        if qx and qy then entry.x, entry.y = qx, qy end
    end
    active.killfeed[#active.killfeed + 1] = entry
end

function Capture.finalize()
    if not active then return nil end
    local A = BGMeter.zenimax.api
    local Match = BGMeter.Match

    stop_sampler()
    Prof.enter("cap:finalize.sample")
    counter_full = true
    step("scores", sample_scores)
    step("positions", sample_positions)
    step("me", sample_me)
    Prof.exit("cap:finalize.sample")
    Val.roundtrip("finalize", active)
    local ev = active.timeline and active.timeline.ev
    local counter_events = ev and (ev.n + ev.over) or 0
    Prof.enter("cap:finalize.pack")
    step("pack", Match.pack_timeline, active)
    Prof.exit("cap:finalize.pack")

    active.endMs = A.now_ms() or active.startMs
    close_run(active.endMs)
    if active.runs and #active.runs == 0 then active.runs = nil end
    active.playedMs = math.max(0, active.endMs - (active.runMs or active.startMs))
    active.capturedAt = A.get_timestamp()
    active.result = read_result(active.localTeam)

    Prof.enter("cap:finalize.battle")
    step("experience", scan_group_experience)
    Capture.read_battle(active)
    read_teams(active)
    attach_experience(active)
    Prof.exit("cap:finalize.battle")

    if baseline then
        local apNow = A.get_alliance_points()
        local cpNow = A.get_cp_earned()
        if apNow then active.haul.apGained = math.max(active.haul.apGained, apNow - baseline.ap) end
        if cpNow then active.haul.cpGained = math.max(active.haul.cpGained, cpNow - baseline.cp) end
    end

    active.haul.vetEnd = BGMeter.Veterancy.snapshot()
    local vs, ve = active.haul.vetStart, active.haul.vetEnd
    if vs and ve and vs.tier ~= nil and (ve.laps or 0) > (vs.laps or 0) then active.haul.vetRankUp = true end
    local lr = Match.local_row(active)
    if lr then active.haul.medals = lr.medals end

    Match.derive(active)
    local balOk, bal = step("balance", Match.balance, active)
    if balOk and bal then active.bal = bal.score end
    Prof.enter("cap:finalize.presence")
    local presOk, digest = step("presence", BGMeter.Presence.digest, active)
    if presOk and digest then active.pz = digest end
    Prof.exit("cap:finalize.presence")

    local tl = active.timeline
    Val.cap("score", #tl.t, MAX_SCORE_SAMPLES)
    Val.cap("pos", tl.pt and #tl.pt or 0, MAX_POS)
    Val.cap("me", tl.mt and (type(tl.mt[1]) == "number" and #tl.mt or 0) or 0, MAX_ME)
    Val.cap("objectives", #active.objectives.t, MAX_OBJ_EVENTS)
    Val.cap("relics", #active.relics.t, MAX_RELIC_EVENTS)
    Val.cap("kills", #active.killfeed, MAX_KILLS)
    Val.cap("counters", counter_events, MAX_COUNTER_EVENTS)
    Val.finite("match", active)

    local finished = active
    active, baseline = nil, nil
    return finished
end

function Capture.on_scoreboard()
    if not active then return end
    step("roster", discover_roster)
    step("pins", discover_pins)
end

function Capture.rescan(reason)
    if not active then return end
    scan_objectives(reason)
end

function Capture.mark_running()
    if not active then return end
    local A = BGMeter.zenimax.api
    local now = A.now_ms() or active.startMs
    open_run(now)
    step("roster", discover_roster)
    step("pins", discover_pins)
    if active.runMs then return end
    active.runMs = now
    BGMeter.Log.debug("gates open at %s", BGMeter.Format.duration(active.runMs - (active.startMs or 0)))
end

function Capture.mark_paused()
    if not active then return end
    local A = BGMeter.zenimax.api
    close_run(A.now_ms() or active.startMs)
end

function Capture.abort()
    if not active then return end
    stop_sampler()
    BGMeter.Log.debug("capture aborted (left battleground mid-match)")
    active, baseline = nil, nil
end

function Capture.is_active() return active ~= nil end

function Capture.live()
    if not active then return nil end
    local A = BGMeter.zenimax.api
    return active.name, (A.now_ms() or 0) - (active.startMs or 0)
end

function Capture.snapshot_now()
    local A = BGMeter.zenimax.api
    local Match = BGMeter.Match
    local Vet = BGMeter.Veterancy
    local m = Match.new()
    m.bgId     = A.get_bg_id()
    m.name     = clean_name(m.bgId and A.get_bg_name(m.bgId) or nil)
    m.gameType = A.get_bg_game_type()
    m.localTeam = A.get_local_team()
    m.teamSize = m.bgId and A.get_bg_team_size(m.bgId) or nil
    m.numTeams = m.bgId and A.get_bg_num_teams(m.bgId) or nil
    if m.teamSize then m.competitive = (m.teamSize == 4) end
    m.result   = read_result(m.localTeam)
    Capture.read_battle(m)
    read_teams(m)
    m.haul.vetEnd = Vet.snapshot()
    return m
end

BGMeter.Capture = Capture
