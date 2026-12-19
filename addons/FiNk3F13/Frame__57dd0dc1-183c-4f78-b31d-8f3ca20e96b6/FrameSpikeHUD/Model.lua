FrameSpikeHUD = {name="FrameSpikeHUD", version="1.0.1-test"}
local F=FrameSpikeHUD
local M={size=100, bucketMS=300, limit=40, peaks={}, stamps={}, events={}, threshold=50}
F.Model=M

function M.Reset()
    M.peaks={};M.stamps={};M.events={};M.pending=nil
    M.latest=nil;M.lastMS=0;M.spikeFrames=0
end
function M.Break()
    -- Menus, loading and edit mode are separate measurement periods.
    M.pending=nil
end
function M.Feed(now,dt,context)
    if type(dt)~="number" or dt<=0 or dt~=dt or dt==math.huge then return end
    local bucket=math.floor(now/M.bucketMS)
    local slot=bucket%M.size+1
    if M.stamps[slot]~=bucket then M.stamps[slot]=bucket;M.peaks[slot]=0 end
    M.peaks[slot]=math.max(M.peaks[slot],dt)
    M.latest=now;M.lastMS=dt
    if dt<M.threshold then return end
    M.spikeFrames=M.spikeFrames+1
    local e=M.pending
    if not e or now-e.last>300 then
        e={start=now-dt,last=now,peak=dt,peakAt=now,frames=1}
        e.context=context and context(now) or {}
        M.events[#M.events+1]=e
        if #M.events>M.limit then table.remove(M.events,1) end
        M.pending=e
    else
        e.last=now;e.frames=e.frames+1
        if dt>e.peak then
            e.peak=dt;e.peakAt=now;e.context=context and context(now) or {}
        end
    end
end
function M.Value(index,now)
    local bucket=math.floor(now/M.bucketMS)-(M.size-index)
    local slot=bucket%M.size+1
    return M.stamps[slot]==bucket and M.peaks[slot] or 0
end
function M.WindowStats(now)
    local peak,events=0,0
    for i=1,M.size do peak=math.max(peak,M.Value(i,now)) end
    for _,e in ipairs(M.events) do if e.last>=now-30000 then events=events+1 end end
    -- Events are bounded; the displayed count is therefore deliberately labelled.
    return peak,events
end
M.Reset()
