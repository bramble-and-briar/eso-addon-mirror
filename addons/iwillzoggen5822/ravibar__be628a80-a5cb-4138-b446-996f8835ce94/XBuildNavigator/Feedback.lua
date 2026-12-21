local X=XBN
-- Native sound event IDs only. No external sound assets or global sound overrides.
local cues={
    maintenance={option="soundMaintenance",delay=1.5,ids={"ITEM_REPAIR","POSITIVE_CLICK","DEFAULT_CLICK"}},
    record={option="soundRecord",delay=3,ids={"ACHIEVEMENT_AWARDED","QUEST_COMPLETED","DEFAULT_CLICK"}},
    buff={option="soundBuff",delay=4,ids={"GENERAL_ALERT_ERROR","NEGATIVE_CLICK","DEFAULT_CLICK"}},
}
local last={}
function X.PlayCue(kind)
    local cue=cues[kind]
    if not cue or not X.db or not X.db.soundEnabled or not X.db[cue.option] or X.layoutPreview or not X.HudShowing() or type(PlaySound)~="function" or type(SOUNDS)~="table" then return false end
    local now=X.Now()
    if last.all and now-last.all<.25 or last[kind] and now-last[kind]<cue.delay then return false end
    for _,key in ipairs(cue.ids)do
        local id=SOUNDS[key]
        if id~=nil then
            local ok,result=pcall(PlaySound,id)
            if ok and result~=false then last[kind]=now;last.all=now;return true end
        end
    end
    return false
end
-- Animate existing controls only. Never delay 'ready' or visibility changes.
local pending={}
local headings={}
local tau=2*math.pi
function X.SetAnimatedHeading(control,root,heading,valid)
    if not valid or not control.SetTextureRotation then headings[control]=nil;control.xbnAngle=nil;return end
    local a=control.xbnAngle
    if not a then a={shown=heading,target=heading};control.xbnAngle=a;control:SetTextureRotation(heading,.5,.5)end
    if not X.db.uiMotion or root:IsHidden() then a.shown=heading;a.target=heading;headings[control]=nil;control:SetTextureRotation(heading,.5,.5);return end
    local delta=(heading-a.shown+math.pi)%tau-math.pi
    if math.abs((heading-a.target+math.pi)%tau-math.pi)>.003 then a.from=a.shown;a.target=a.shown+delta;a.at=X.Now();a.root=root;headings[control]=a end
end
function X.SetAnimatedRatio(cell,key,ratio,root)
    ratio=X.Clamp(ratio or 0,0,1)
    local c=cell[key];if not c then return end
    local state=c.xbnMotion
    local now=X.Now()
    if not state then state={shown=ratio,target=ratio,from=ratio,at=now};c.xbnMotion=state end
    local pixels=key=="shade" and cell.size-8 or cell.size-6
    state.pixels=pixels;state.kind=key;state.root=root;state.box=cell.box
    if not X.db.uiMotion or ratio<=0 or state.target<=0 or root:IsHidden() or cell.box:IsHidden() or c:IsHidden() then
        state.target=ratio;state.shown=ratio;pending[c]=nil
    elseif state.target~=ratio then
        state.from=state.shown;state.target=ratio;state.at=now;pending[c]=state
    end
    local px=math.max(1,math.floor(pixels*state.shown+.5))
    if state.lastPx~=px then
        state.lastPx=px
        if key=="shade" then c:SetDimensions(pixels,px)else c:SetDimensions(px,3)end
    end
end
function X.UpdateIconMotion()
    local now=X.Now()
    for c,a in pairs(headings)do
        local t=X.Clamp((now-a.at)/.15,0,1)
        if not X.db.uiMotion or a.root:IsHidden() or c:IsHidden() then t=1 end
        a.shown=a.from+(a.target-a.from)*(1-(1-t)^3)
        c:SetTextureRotation(a.shown,.5,.5)
        if t>=1 then headings[c]=nil end
    end
    for c,s in pairs(pending)do
        local t=X.Clamp((now-s.at)/.13,0,1)
        if not X.db.uiMotion or s.root:IsHidden() or s.box:IsHidden() or c:IsHidden() then t=1 end
        local ease=1-(1-t)^3
        s.shown=s.from+(s.target-s.from)*ease
        local px=math.max(1,math.floor(s.pixels*s.shown+.5))
        if px~=s.lastPx then
            s.lastPx=px
            if s.kind=="shade" then c:SetDimensions(s.pixels,px)else c:SetDimensions(px,3)end
        end
        if t>=1 then pending[c]=nil end
    end
end
