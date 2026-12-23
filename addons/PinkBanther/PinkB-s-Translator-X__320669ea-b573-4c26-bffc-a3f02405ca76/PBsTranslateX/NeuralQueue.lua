-- PB's Translate X: feeds chat lines to the neural model a few milliseconds per frame.
--
-- A line takes the model far longer than one frame, so it runs in a coroutine that is resumed
-- every frame until this frame's share is used up. Lines wait their turn in arrival order; when
-- too many are waiting, or anything fails, the caller gets nil and uses the rule engine's line.

local T = PBsTranslateX
local N = T.Neural
local Q = { jobs = {}, waiting = 0, done = 0, failed = 0, lastSeconds = 0, frames = 0 }
T.NeuralQueue = Q

Q.MAX_WAITING = 10
Q.MILLISECONDS = 4        -- per frame; /pbtrx neural ms <n> fixes it, otherwise see Pace
Q.LEAST, Q.MOST = 3, 8    -- how far Pace may go
Q.auto = true
Q.SLICE = 12000           -- packed multiplications between two looks at the clock
Q.CAP = 65000             -- per millisecond, should the clock stand still within a frame
Q.LIMIT = 12000           -- ms one line may take before it is given up
Q.LOADING = 120000        -- the same for the line that unpacks the model first
Q.WIDEST = 4              -- translations followed side by side: more is better and slower
Q.LAST_MB = 5             -- MB of free add-on memory below which the model is given up
Q.width = 3               -- adapts to this machine and to how busy the chat is, see Finish

local UPDATE = "PBsTranslateXNeural"
local running, thread, current = false, nil, nil
local last                -- when the previous working frame began

local function Clock()
	if type(GetGameTimeMilliseconds) == "function" then return GetGameTimeMilliseconds() end
	return 0
end

local function Stop()
	if running then EVENT_MANAGER:UnregisterForUpdate(UPDATE); running = false; last = nil end
end

local function Finish(job, ...)
	Q.lastSeconds = (Clock() - job.started) / 1000
	Q.lastFrames = Q.frames - job.frame
	-- A line that kept the reader waiting narrows the search for the next one.
	local worked = (Clock() - (job.begun or job.started)) / 1000
	if job.loads then              -- unpacking the model says nothing about the speed of a line
	elseif worked > 4 then Q.width = math.max(1, Q.width - 1)
	elseif worked < 2.4 and Q.width < Q.WIDEST then Q.width = Q.width + 1 end   -- one more costs about a fifth
	pcall(collectgarbage, "step", 400)       -- clear up after the line, a little at a time
	local ok, err = pcall(job.done, ...)
	if not ok then Q.lastError = tostring(err) end
end

local function Next()
	current = table.remove(Q.jobs, 1)
	Q.waiting = #Q.jobs
	if not current then return false end
	current.frame, current.begun = Q.frames, Clock()
	-- translating needs little, but if the other add-ons have used up the pool the model goes first
	if N.model and N.Free and N.Free() < Q.LAST_MB then N.Drop("add-on memory ran low") end
	local job = current
	job.loads = not N.model
	local width = job.width or (Q.waiting >= 3 and 1 or Q.waiting >= 1 and math.min(2, Q.width) or Q.width)
	thread = coroutine.create(function() return N.Translate(job.text, width) end)
	return true
end

-- Uses more of the frame while the game keeps its pace, and gives way as soon as a frame comes
-- late. A share that made a frame late is not tried again for a while, so it cannot stutter on.
local usual, calm, ceiling, rest = nil, 0, Q.MOST, 0
local function Pace(now)
	local gap = last and now - last
	last = now
	if not Q.auto or not gap or gap <= 0 or gap > 1000 then return end
	usual = usual and math.min(gap, usual * 1.002) or gap
	rest = rest + 1
	if rest >= 600 and ceiling < Q.MOST then ceiling, rest = ceiling + 1, 0 end
	if gap > usual * 1.3 + 2 then
		ceiling, rest, calm = math.max(Q.LEAST, Q.MILLISECONDS - 1), 0, 0
		Q.MILLISECONDS = math.max(Q.LEAST, Q.MILLISECONDS - 2)
	else
		calm = calm + 1
		if calm >= 8 and Q.MILLISECONDS < ceiling then Q.MILLISECONDS, calm = Q.MILLISECONDS + 1, 0 end
	end
end

local function OnUpdate()
	Q.frames = Q.frames + 1
	if not thread and not Next() then Stop() return end
	local start, spent = Clock(), 0
	Pace(start)
	if thread and start - current.begun > (current.loads and Q.LOADING or Q.LIMIT) then
		local job = current
		thread, current = nil, nil
		Q.failed = Q.failed + 1
		Q.lastError = "gave up after " .. (start - job.begun) .. " ms"
		Finish(job, nil, "timeout")
		if not Next() then Stop() return end
	end
	repeat
		N.budget = Q.SLICE
		local ok, ja, confidence, missing, plain = coroutine.resume(thread)
		spent = spent + Q.SLICE
		if not ok then
			Q.failed = Q.failed + 1
			Q.lastError = tostring(ja)
			local job = current
			thread, current = nil, nil
			Finish(job, nil, "error")
		elseif coroutine.status(thread) == "dead" then
			local job = current
			thread, current = nil, nil
			Q.done = Q.done + 1
			Finish(job, ja, confidence, missing, plain)
		end
		if not thread and not Next() then Stop() break end
	until Clock() - start >= Q.MILLISECONDS or spent >= Q.CAP * Q.MILLISECONDS
end
Q.OnUpdate = OnUpdate

-- True when the line was accepted; done(japanese or nil, confidence, missing markers) follows.
function Q.Submit(text, done, width)
	if not N or not (N.model or T.NeuralData) or not EVENT_MANAGER then return false end
	if Q.failed >= 5 and Q.done == 0 then return false end
	if #Q.jobs >= Q.MAX_WAITING then return false end
	Q.jobs[#Q.jobs + 1] = { text = text, done = done, width = width, started = Clock() }
	Q.waiting = #Q.jobs
	if not running then
		running = true
		EVENT_MANAGER:RegisterForUpdate(UPDATE, 0, OnUpdate)
	end
	return true
end

-- Unpacks the weights ahead of the first line, at the same gentle pace. done(loaded) follows.
-- Returns false, and says why, when there is nothing to load or not enough memory for it.
function Q.Warmup(done)
	if N.model then if done then done(true) end return true end
	if not N.Available() then return false, N.dropped or "no model data" end
	if N.Free() < N.NEED then return false, "memory" end
	return Q.Submit("hi", function(ja) if done then done(N.model ~= nil and ja ~= nil) end end)
end

-- Drops whatever is being worked on; the callers' own patience shows the rule engine's lines.
function Q.Reset()
	thread, current = nil, nil
	Q.jobs, Q.waiting = {}, 0
	Stop()
end
