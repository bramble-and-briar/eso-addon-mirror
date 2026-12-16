local P=ParseLens
local fmt,floor,max,min=string.format,math.floor,math.max,math.min
local function num(v)
    local s=tostring(floor(v+0.5))
    return (s:reverse():gsub("(%d%d%d)","%1,"):reverse():gsub("^,",""))
end
P.num=num
local function pct(n,d) return fmt("%.1f%%",100*n/max(d,1)) end
local function sec(t) return fmt("%.2fs",t) end
P.tabs={"Damage","Targets","Taken","Healing","Received","Effects","Weaving","Resources","Build","Log"}
local V={tab=1,index=1,row=1,col=2,desc=true}
P.view=V
function P.tab(i)
    V.tab=1+(i-1)%#P.tabs
    V.row,V.col,V.desc=1,(V.tab>=9 and 1 or 2),true
    if V.tab~=1 then V.target=nil end
    P.draw()
end
function P.fight(delta)
    V.index=max(1,min(#P.history,V.index+delta))
    V.target=nil
    P.tab(V.tab)
end
function P.sort(i)
    if V.col==i then V.desc=not V.desc else V.desc=(i~=1) end
    V.row,V.col=1,i
    P.draw()
end
function P.move(delta)
    V.row=max(1,min(#V.rows,V.row+delta))
    P.draw()
end
function P.choose(i)
    local r=V.rows[i]
    if not r then return end
    if V.tab==2 then V.target=r.data.id P.tab(1)
    else V.row=i P.draw() end
end
function P.clear()
    V.target=nil
    P.tab(1)
end

function P.pin()
    local f=P.history[V.index]
    if not f then return end
    local b=ParseLensSettings.baseline
    if b and b.dps==f.dps and b.total==f.out.sum then ParseLensSettings.baseline=nil
    elseif f.dps>0 then ParseLensSettings.baseline={dps=f.dps,total=f.out.sum} end
    P.draw()
end

local kinds={"out","out","taken","heal","received"}
local function entries(f)
    local rows,heads={},{}
    local function row(r,keys,cells,fill,details,icon)
        rows[#rows+1]={data=r,keys=keys,cells=cells,fill=fill,details=details,icon=icon}
    end
    local tab=V.tab
    if tab<=5 then
        local g=f[kinds[tab]]
        local healing=tab==4 or tab==5
        local secs=tab<=2 and f.seconds or P.span(g.first,g.last)
        if V.target and tab==1 then g=f.targets[V.target] or g end
        heads={tab==2 and "Target" or "Ability","Total",healing and "HPS" or "DPS","Share","Hits","Crit","Peak"}
        for _,a in pairs(tab==2 and f.targets or g.rows) do
            local fraction=a.sum/max(1,g.sum)
            local crit=a.crit/max(1,a.hits)
            local name=a.name
            if tab==2 then name=name.."   #"..tostring(a.id) end
            local detail={{"Average",num(a.sum/max(a.hits,1))},{"Smallest",num(a.min or 0)},{"Critical hits",num(a.crit)},
                {healing and "Overheal" or "Pet damage",num(healing and a.extra or a.pet)},
                {healing and "Raw healing" or "Periodic",(not healing and f.archive) and "N/A" or num(healing and a.sum+a.extra or a.dot)}}
            if tab==2 then detail[5]={"Active DPS",num(a.sum/P.span(a.first,a.last))} end
            row(a,{name,a.sum,a.sum/ secs,fraction,a.hits,crit,a.max},
                {name,num(a.sum),num(a.sum/secs),pct(a.sum,g.sum),num(a.hits),pct(a.crit,a.hits),num(a.max)},fraction,detail,tab~=2 and a.id)
        end
    elseif tab==6 then
        heads={"Player effect","Uptime","Active","Updates","Stacks","",""}
        for _,a in pairs(f.effects) do
            local ratio=min(1,a.up/1000/f.duration)
            row(a,{a.name,ratio,a.up,a.count,a.max},{a.name,pct(ratio,1),sec(a.up/1000),num(a.count),num(a.max)},ratio,
                {{"Effect ID",tostring(a.id)},{"Window",sec(f.duration)},{"Peak stacks",num(a.max)}},a.id)
        end
    elseif tab==7 then
        heads={"Skill","Uses","Paired","Unpaired","Rate","Bar","Gap"}
        for _,a in pairs(f.casts) do
            local rate=a.paired/max(a.count,1)
            local gap=a.delay/max(1,a.paired)
            row(a,{a.name,a.count,a.paired,a.count-a.paired,rate,a.bar,gap},
                {a.name,num(a.count),num(a.paired),num(a.count-a.paired),pct(a.paired,a.count),a.bar,a.paired>0 and num(gap).." ms" or ""},
                rate,{{"Skill uses",num(f.skills)},{"Light inputs",num(f.light)},{"Pairs",num(f.paired)},{"Pair rate",pct(f.paired,f.skills)},{"Window","1 second"}})
        end
    elseif tab==8 then
        heads={"Source","Amount","Per sec","Events","Pool","Flow",""}
        for _,a in pairs(f.resources) do
            row(a,{a.name,a.sum,a.sum/f.duration,a.hits,a.pool,a.flow},
                {a.name,num(a.sum),num(a.sum/f.duration),num(a.hits),a.pool,a.flow},0,
                {{"Resource",a.pool},{"Flow",a.flow},{"Window",sec(f.duration)}},a.id)
        end
    elseif tab==9 then
        heads={"Equipped at start","Slot","Bar","","","",""}
        for i,a in ipairs(f.setup) do
            row(a,{-i,a.slot,a.bar},{a.name,a.slot,a.bar},0,{{"Slot",a.slot},{"Bar",a.bar},{"Zone",f.zone}})
        end
    else
        heads={"Recent event","Amount","Time","Type","Crit","",""}
        for i=0,#f.log-1 do
            local a=f.log[1+(f.logIndex-1-i)%80]
            row(a,{-i,a.v,a.ms,a.kind,a.crit and 1 or 0},{a.name,num(a.v),sec(a.ms/1000),a.kind,a.crit and "Yes" or ""},0,
                {{"Unit",a.label or ""},{"Time",sec(a.ms/1000)},{"Ability ID",tostring(a.id)}},a.id)
        end
    end
    table.sort(rows,function(a,b)
        local x,y=a.keys[V.col],b.keys[V.col]
        if x==y then
            if a.cells[1]==b.cells[1] then return (a.data.id or 0)<(b.data.id or 0) end
            return a.cells[1]<b.cells[1]
        end
        if V.desc then return x>y end
        return x<y
    end)
    return heads,rows
end

local ink,panel,line,muted,white,gold,teal,orange="10161E","18212C","293645","A8B8C9","F3F6FA","FFBB64","68DFCD","EF8E44"
local function rect(x,y,w,h,c,fn) P.paint("box",x,y,w,h,c,"",0,"left",fn) end
local function text(x,y,w,h,s,size,c,align,fn)
    P.paint("label",x,y,w,h,c or white,tostring(s or ""),size or 22,align or "left",fn)
end
local function button(x,y,w,s,fn)
    rect(x,y,w,42,line,fn)
    text(x,y,w,42,s,20,white,"center")
end
local function graph(f)
    local bars,peak={},0
    local width=max(1,floor((f.out.last and f.out.last-f.out.first or 0)/f.step)+1)
    for i,v in pairs(f.series) do
        local bucket=1+floor((i-1)*40/width)
        bars[bucket]=(bars[bucket] or 0)+v
        peak=max(peak,bars[bucket])
    end
    text(1090,284,350,38,"DAMAGE OVER TIME",20,muted)
    for i=1,40 do
        local h=max(2,floor(106*(bars[i] or 0)/max(1,peak)))
        rect(1090+9*(i-1),440-h,7,h,h==2 and line or h==106 and gold or teal)
    end
    text(1090,442,130,32,"0s",18,muted)
    text(1290,442,159,32,sec(f.seconds),18,muted,"right")
end
local notes={"Select an ability for details. Select Targets to isolate an enemy.","Select a target to see its abilities. DPS uses the full damage window.",
"Incoming damage uses the first and last incoming hits.","Effective healing excludes overheal. Select a skill to see both.",
"Heals received include your own healing.","Player effects include buffs and debuffs. Overlapping slots count once.",
"Pairs are light attack inputs within one second before a skill. Gap is the mean input delay.",
"Only reported resource events are counted. This is not a balance sheet.",
"Gear and standard skill bars are captured at combat start.","The latest 80 events are shown, newest first."}
function P.draw()
    P.begin()
    rect(0,0,1500,880,ink)
    rect(0,0,1500,4,orange)
    text(32,16,220,54,"PARSE LENS",34,gold)
    local f=P.history[V.index]
    button(1362,22,106,"Close",P.close)
    V.rows={}
    if not f then
        text(100,340,1300,68,"Your first fight will appear here",42,white,"center")
        text(100,416,1300,44,"Finish combat, then open Parse Lens again.",25,muted,"center")
        P.done()
        return
    end
    text(273,15,660,40,f.title,27)
    text(273,51,680,30,(f.zone or "").."    /    "..(f.time or ""),18,muted)
    button(969,22,105,"Older",function() P.fight(1) end)
    text(1078,22,118,42,num(V.index).." / "..#P.history,22,muted,"center")
    button(1201,22,110,"Newer",function() P.fight(-1) end)
    rect(32,94,1436,102,panel)
    local saved=ParseLensSettings.baseline
    local pinned=saved and saved.dps==f.dps and saved.total==f.out.sum
    local previous=saved or P.history[V.index+1]
    local diff=previous and previous.dps>0 and (f.dps/previous.dps-1)*100
    local summary={{"DPS",num(f.dps),gold},{"TOTAL DAMAGE",num(f.out.sum)},{"DAMAGE TIME",sec(f.seconds)},{"CRITICAL",pct(f.out.crit,f.out.hits)},{"HITS",num(f.out.hits)},{saved and "VS PINNED" or "VS PREVIOUS",diff and (diff>=0 and "+" or "Down ")..fmt("%.1f%%",math.abs(diff)) or "N/A",diff and diff<0 and orange or teal}}
    for i,item in ipairs(summary) do
        local x=54+(i-1)*240
        if i>1 then rect(x-22,114,1,62,line) end
        text(x,101,214,33,item[1],18,muted)
        text(x,130,216,56,item[2],36,item[3])
    end
    for i,label in ipairs(P.tabs) do
        local x=32+144*(i-1)
        local active=i==V.tab
        rect(x,210,140,50,active and "3A3029" or panel,function() P.tab(i) end)
        text(x,210,140,50,label,22,active and gold or muted,"center")
        if active then rect(x,257,140,3,orange) end
    end
    local heads,rows=entries(f)
    V.rows=rows
    V.row=min(max(1,V.row),max(#rows,1))
    local first=1+10*floor((V.row-1)/10)
    local xs={45,380,520,638,743,836,934,1044}
    rect(32,276,1019,45,line)
    for j,s in ipairs(heads) do
        if s~="" then
            local label=s
            if V.col==j and V.tab<9 then label=s..(V.desc and "  v" or "  ^") end
            text(xs[j],276,xs[j+1]-xs[j]-6,45,label,18,V.col==j and gold or muted,j==1 and "left" or "right",function() P.sort(j) end)
        end
    end
    for n=0,9 do
        local i=first+n
        local r=rows[i]
        local y=324+44*n
        local selected=i==V.row and r
        rect(32,y,1019,42,selected and "3A3029" or n%2==0 and panel or "151C26",function() P.choose(i) end)
        if selected then rect(32,y,4,42,orange) end
        if r then
            local icon=r.icon and r.icon>0 and P.icons
            if icon then P.paint("icon",45,y+5,32,32,white,r.icon) end
            if r.fill>0 then rect(45,y+39,max(1,floor(320*r.fill)),3,selected and gold or teal) end
            for j,val in ipairs(r.cells) do
                local x=xs[j]+((icon and j==1) and 40 or 0)
                text(x,y,xs[j+1]-x-6,40,val,20,selected and gold or (j==3 and teal or white),j==1 and "left" or "right")
            end
        end
    end
    if #rows==0 then text(50,505,980,54,"No entries recorded for this view",25,muted,"center") end
    rect(1067,276,401,490,panel)
    graph(f)
    rect(1090,478,355,1,line)
    local current=rows[V.row]
    if current then
        text(1090,490,355,48,current.data.name,25,gold)
        for i,pair in ipairs(current.details) do
            local y=540+40*(i-1)
            text(1090,y,170,38,pair[1],20,muted)
            text(1260,y,185,38,pair[2],22,white,"right")
        end
    end
    if V.target and f.targets[V.target] then
        button(32,778,168,"All targets",P.clear)
        text(212,778,526,42,f.targets[V.target].name.."   /   "..num(f.targets[V.target].sum).." damage",20,gold)
    else
        text(32,778,716,42,(f.stats[1] or "").."    "..(f.stats[2] or ""),20,muted)
    end
    button(761,778,60,"<",function() P.move(-10) end)
    text(825,778,160,42,num(#rows>0 and V.row or 0).." / "..#rows,20,muted,"center")
    button(991,778,60,">",function() P.move(10) end)
    button(1067,778,190,pinned and "Unpin DPS" or "Pin DPS",P.pin)
    button(1266,778,202,P.meterText(),P.toggleMeter)
    text(32,831,1430,36,P.pad and "Shoulders   Tabs      Triggers   Fights      Up and down   Rows      A   Select      X   All targets      Y   Meter      B   Close" or notes[V.tab],20,muted)
    P.done()
end



