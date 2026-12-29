-- CZ Mini Games • @CZminus
-- Deterministic, sequential social-deduction game.  The compact active seats
-- are chosen by the room before the round starts.  No bots and no stakes.
-- Hidden roles are a UI convention, NOT cryptographically secret: every
-- participant can reconstruct the round from its shared deterministic seed.
local C=CZMiniGames
C.PartyGames=C.PartyGames or {}
local G={min=6,max=12,ai=false,title={"狼人杀","Werewolf"}}
C.PartyGames.werewolf=G

local PASS,TARGET,SAVE,POISON=0,1,2,3
G.actions={pass=PASS,target=TARGET,save=SAVE,poison=POISON}
local floor=math.floor
local function int(v,lo,hi)
    return type(v)=="number" and v==floor(v) and v>=lo and v<=hi
end
local function rng(seed)
    local v=(tonumber(seed) or 1)%2147483646+1
    return function(n) v=(v*16807)%2147483647;return (v%n)+1 end
end
local function firstAlive(s,after)
    for i=(after or 0)+1,s.n do if s.alive[i] then return i end end
end
local function legalSeat(s,i) return int(i,1,s.n) end
local function liveSeat(s,i) return legalSeat(s,i) and s.alive[i] end
local function log(s,kind,a,b)
    s.log[#s.log+1]={kind=kind,round=s.round,a=a,b=b}
    while #s.log>12 do table.remove(s.log,1) end
end
local function phase(s,k)
    s.phase=k;s.turn=firstAlive(s);s.step=(s.step or 0)+1
end
local function tally(s,values)
    local counts,candidates,best={}, {},0
    for i=1,s.n do local v=values[i];if v and v>0 then counts[v]=(counts[v] or 0)+1 end end
    for i=1,s.n do
        local n=counts[i] or 0
        if n>best then best=n;candidates={i}
        elseif n>0 and n==best then candidates[#candidates+1]=i end
    end
    return candidates,counts
end
local function won(s)
    local wolves,good=0,0
    for i=1,s.n do
        if s.alive[i] then
            if s.roles[i]=="wolf" then wolves=wolves+1 else good=good+1 end
        end
    end
    if wolves==0 then return "village" end
    if wolves>=good then return "wolves" end
end
local function finish(s,winner)
    s.done=true;s.winner=winner;s.phase="done";s.turn=nil;s.step=s.step+1
    log(s,"win",winner)
end
local function night(s)
    s.round=s.round+1;s.nightVotes={};s.guardNow=nil;s.attack=nil;s.poisonTarget=nil;s.saved=false
    s.runoff=nil;s.votes={};s.discussed={};phase(s,"night")
end
local function discuss(s)
    s.discussed={};phase(s,"discuss")
end
local function afterward(s,destination)
    local winner=won(s)
    if winner then return finish(s,winner) end
    if destination=="day" then discuss(s) else night(s) end
end
local function remove(s,i,reason)
    if not liveSeat(s,i) then return end
    s.alive[i]=false;s.deaths[i]={reason=reason,round=s.round}
    if s.roles[i]=="hunter" and reason~="poison" then s.hunterSeat=i end
end
local function resolveDeaths(s,destination)
    if s.hunterSeat then
        s.afterHunter=destination;s.phase="hunter";s.turn=s.hunterSeat;s.step=s.step+1
    else afterward(s,destination) end
end
local function endNightTargets(s)
    local targets=tally(s,s.nightVotes)
    s.attack=#targets==1 and targets[1] or nil
    if s.attack==s.guardNow then s.attack=nil end
    s.lastGuard=s.guardNow
    -- Everyone takes a second night turn, even if no witch survives.  This
    -- keeps the visible action sequence independent of private roles.
    phase(s,"potion")
end
local function endPotions(s)
    local dead={}
    local victim=not s.saved and s.attack or nil
    -- Announce only who died, not the source of death or witch decisions.
    if victim and liveSeat(s,victim) then remove(s,victim,"wolf");dead[#dead+1]=victim end
    if s.poisonTarget and liveSeat(s,s.poisonTarget) then
        remove(s,s.poisonTarget,"poison");dead[#dead+1]=s.poisonTarget
    end
    table.sort(dead);s.lastDeaths=dead
    log(s,"dawn",dead)
    resolveDeaths(s,"day")
end
local function endVote(s)
    local candidates,counts=tally(s,s.votes)
    s.publicVotes={round=s.round,runoff=s.phase=="runoff",counts=counts,votes=s.votes}
    if #candidates==1 then
        remove(s,candidates[1],"exile");log(s,"exile",candidates[1]);resolveDeaths(s,"night")
    elseif #candidates>1 and s.phase=="vote" then
        s.runoff={};for _,k in ipairs(candidates) do s.runoff[k]=true end
        s.votes={};log(s,"tie",candidates);phase(s,"runoff")
    else
        log(s,"noExile");afterward(s,"night")
    end
end
local function advance(s,seat)
    local nxt=firstAlive(s,seat)
    if nxt then s.turn=nxt;s.step=s.step+1;return end
    if s.phase=="night" then endNightTargets(s)
    elseif s.phase=="potion" then endPotions(s)
    elseif s.phase=="discuss" then s.votes={};phase(s,"vote")
    elseif s.phase=="vote" or s.phase=="runoff" then endVote(s) end
end

function G.new(n,seed,variant)
    if not int(n,G.min,G.max) then return nil end
    -- A single documented ruleset, scaled to the actual active seat count.
    local wolves=n<9 and 2 or (n<12 and 3 or 4)
    local roles={}
    for i=1,wolves do roles[#roles+1]="wolf" end
    roles[#roles+1]="seer"
    if n>=7 then roles[#roles+1]="witch" end
    if n==6 or n>=8 then roles[#roles+1]="guard" end
    if n>=10 then roles[#roles+1]="hunter" end
    while #roles<n do roles[#roles+1]="villager" end
    local nextRand=rng(seed)
    for i=n,2,-1 do local j=nextRand(i);roles[i],roles[j]=roles[j],roles[i] end
    local s={n=n,roles=roles,round=0,step=0,alive={},deaths={},inspections={},
        potions={save=true,poison=true},log={},done=false}
    for i=1,n do s.alive[i]=true;s.inspections[i]={} end
    night(s);return s
end

-- Validation is also used by the UI, so the selectable seats cannot disagree
-- with the engine. The wire receiver independently checks all three integers.
function G.valid(s,seat,act,a,b)
    if type(s)~="table" or s.done or not legalSeat(s,seat) or seat~=s.turn
       or not int(act,PASS,POISON) then return false end
    a=a==nil and 0 or a;b=b==nil and 0 or b
    if not int(a,0,s.n) or b~=0 then return false end
    if act==PASS and a~=0 then return false end
    local r=s.roles[seat]
    if s.phase=="hunter" then
        return seat==s.hunterSeat and (act==PASS or (act==TARGET and liveSeat(s,a)))
    end
    if not s.alive[seat] then return false end
    if s.phase=="night" then
        if act==PASS then return true end
        if act~=TARGET or not liveSeat(s,a) then return false end
        if r=="wolf" then return s.roles[a]~="wolf" end
        if r=="seer" then return a~=seat end
        if r=="guard" then return a~=s.lastGuard end
        return false
    elseif s.phase=="potion" then
        if act==PASS then return true end
        if r~="witch" then return false end
        if act==SAVE then return a==0 and s.potions.save and s.attack~=nil end
        if act==POISON then return s.potions.poison and liveSeat(s,a) and a~=seat and a~=s.attack end
    elseif s.phase=="discuss" then return act==PASS
    elseif s.phase=="vote" or s.phase=="runoff" then
        if act==PASS then return true end
        return act==TARGET and liveSeat(s,a) and a~=seat and (s.phase~="runoff" or s.runoff[a])
    end
    return false
end
function G.act(s,seat,act,a,b)
    a=a==nil and 0 or a;b=b==nil and 0 or b
    if not G.valid(s,seat,act,a,b) then return false end
    local r=s.roles[seat]
    if s.phase=="hunter" then
        if act==TARGET then remove(s,a,"shot");log(s,"shot",seat,a)
        else log(s,"noShot",seat) end
        local dest=s.afterHunter;s.hunterSeat=nil;s.afterHunter=nil;afterward(s,dest)
        return true
    elseif s.phase=="night" then
        if r=="wolf" then s.nightVotes[seat]=act==TARGET and a or 0
        elseif r=="guard" then s.guardNow=act==TARGET and a or nil
        elseif r=="seer" and act==TARGET then
            s.inspections[seat][a]=s.roles[a]=="wolf" and "wolf" or "good"
            s.lastVision={seat=seat,target=a,side=s.inspections[seat][a],round=s.round}
        end
    elseif s.phase=="potion" and r=="witch" then
        if act==SAVE then s.potions.save=false;s.saved=true
        elseif act==POISON then s.potions.poison=false;s.poisonTarget=a end
    elseif s.phase=="discuss" then s.discussed[seat]=true
    elseif s.phase=="vote" or s.phase=="runoff" then s.votes[seat]=act==TARGET and a or 0 end
    advance(s,seat);return true
end

G.rules={
    "6–12 人真人局，不设电脑。房主开局前设置有效席位，队友先进入观战，再自行就座。6–8人2狼，9–11人3狼，12人4狼。每局含预言家；7人以上有女巫，6人及8人以上有守卫，10人以上有猎人，其余为平民。\n夜晚有两个全员行动阶段，避免通过行动顺序猜身份：狼人投票袭击非狼人，多数票（最高票唯一）确定目标；预言家查验一名其他存活玩家阵营；守卫可守自己，但不能连续两夜守同一人。随后女巫可用一次性解药救未被守住的袭击目标，或用一次性毒药毒其他玩家，每夜最多一种。解药可以自救；毒死的猎人不能开枪；女巫不能毒自己或已遭袭击的目标。其他玩家点确定即可。\n天亮仅公布死亡名单，不公开身份。白天按席位发言，请自行使用语音或队伍聊天，按确定结束发言后进入投票。不可投自己，可以弃票；最高票唯一者出局，平票者一次加赛，仍平票或无人得票则不放逐。猎人因夜袭或放逐出局可带走另一存活者，也可放弃。所有狼出局则好人胜；狼人数不少于存活好人数则狼胜（先处理猎人）。结算公开身份。\n隐藏身份仅对正常界面有效：所有参与客户端可从公开通信种子重建状态，修改客户端可能看到隐藏信息。因此仅与可信队友娱乐，不涉及金钱或游戏金币。"
    ,
    "6–12 human players, no bots. The host enables seats before starting; group members enter as spectators and choose seats. There are 2 wolves with 6–8 players, 3 with 9–11, and 4 with 12. Every game has a Seer; Witch with 7+, Guard with 6 or 8+, Hunter with 10+, remaining Villagers.\nEveryone acts in each of two night passes so turn order does not expose roles. Wolves vote for a living non-wolf; a unique most-voted target is attacked. Seer checks the faction of another living player. Guard may protect self but not the same target on consecutive nights. Witch then may use one limited antidote to save the unguarded target (including self), OR one limited poison on a different living player, one potion per night. Witch cannot poison self or the attack target. Others continue.\nDawn announces deaths, not roles. Speak in seat order using manual group chat or voice; finish to advance. All living players secretly vote or abstain, never vote self. A unique plurality is exiled; ties get one runoff; another tie or zero votes means no exile. Hunter may shoot another survivor when killed by attack/exile, but not poison, before victory is determined. Village wins if all wolves die; wolves win at parity or more. Roles reveal at the end.\nHidden roles are only private in the normal UI: all clients can reconstruct state from the public group seed. Modified clients may inspect secrets; play casually with trusted friends. No money or ESO gold involved."
}
G.ruleSections={
    {title={"角色与人数","Roles & seats"},text={"6–12 人真人，不能用 AI。2/3/4 狼依人数变化，每局预言家；女巫7+，守卫6或8+，猎人10+。","6–12 humans only. 2/3/4 wolves by count, Seer always; Witch 7+, Guard 6 or 8+, Hunter 10+."}},
    {title={"夜间一","Night pass 1"},text={"每位存活者行动，狼人选袭击，预言家验阵营，守卫守护。守卫不可连续守同一人，其余人确认。","Every survivor acts; wolves vote to attack, Seer inspects faction, Guard protects. No repeated guard target; others continue."}},
    {title={"夜间二","Night pass 2"},text={"每人再次确认，女巫可用一剂解药或毒药，每种全局一次。守住则没有袭击目标；毒死猎人不能开枪。","Everyone acts again; Witch can use either medicine or poison, one use each per game. Guard blocks attack; poisoned Hunter cannot shoot."}},
    {title={"发言与投票","Discussion & vote"},text={"天亮公布死亡名单，发言使用语音或手动聊天。每人结束后进入秘密投票，平票一次加赛，仍平则不放逐。","Dawn names deaths. Speak via voice/manual chat. Sequential finish then secret ballots; one tie runoff, no exile on repeat tie."}},
    {title={"结算与公平性","Victory & fairness"},text={"狼全灭则好人胜，狼数达到好人数则狼胜；猎人先开枪再结算。共享种子可能被修改客户端读取，只能好友娱乐。","Village wins all wolves dead; wolves win at parity. Hunter resolves first. Public seed is inspectable by modified clients; trusted friends only."}}
}

local roles={
    wolf={"狼人","Werewolf","狼队","Wolf pack","B14C72"},
    seer={"预言家","Seer","查验阵营","Inspect faction","8B6DD7"},
    witch={"女巫","Witch","一救一毒","Antidote / poison","52AA99"},
    guard={"守卫","Guard","守护玩家","Protect","6B9DBB"},
    hunter={"猎人","Hunter","出局反击","Last shot","BD9354"},
    villager={"平民","Villager","发言与投票","Speak and vote","B79A63"}
}
local phases={
    night={"夜幕降临","Nightfall","573F85"},
    potion={"午夜抉择","Midnight","57457E"},
    discuss={"黎明议会","Dawn council","A8814C"},
    vote={"秘密投票","Secret ballots","956C44"},
    runoff={"平票加赛","Runoff","956C44"},
    hunter={"猎人回合","Hunter's last shot","B05B42"},
    done={"终局揭晓","Final reveal","659785"}
}
local function who(t,i)
    local n=t.names and t.names[i]
    if type(n)=="string" and n~="" then return n end
    return "#"..tostring(i)
end
local function localText(u,pair) return u.L(pair[1],pair[2]) end
local function listNames(t,ids)
    local out={}
    for _,i in ipairs(ids or {}) do out[#out+1]=tostring(i).."·"..who(t,i) end
    return table.concat(out,", ")
end
local function logText(s,t,u)
    local e=s.log[#s.log];if not e then return u.L("夜幕之下，隐藏身份。","Night falls. Hide your role.") end
    if e.kind=="dawn" then return #e.a==0 and u.L("天亮：无人死亡。","Dawn: no deaths.") or u.L("天亮，死亡：","Dawn, dead: ")..listNames(t,e.a)
    elseif e.kind=="tie" then return u.L("平票，加赛候选：","Tie, runoff: ")..listNames(t,e.a)
    elseif e.kind=="exile" then return u.L("放逐：","Exile: ")..who(t,e.a)
    elseif e.kind=="noExile" then return u.L("本轮无人遭放逐。","Nobody exiled this round.")
    elseif e.kind=="shot" then return u.L("猎人带走：","Hunter shot: ")..who(t,e.b)
    elseif e.kind=="noShot" then return u.L("猎人放弃开枪。","Hunter declined the shot.")
    elseif e.kind=="win" then return e.a=="wolves" and u.L("狼人阵营获胜！","Wolves win!") or u.L("好人阵营获胜！","Village wins!") end
    return ""
end
local function prompts(s,t,u,mine,can)
    if s.done then return logText(s,t,u),u.L("所有身份公开。本局不涉及金币。","All roles revealed. No gold involved.") end
    if not mine then return u.L("观战模式 · 隐藏所有身份","Spectating · all roles hidden"),
        u.L("请等待本轮行动。","Waiting for the current turn.") end
    local r=s.roles[mine]
    if s.phase=="hunter" then
        if mine==s.hunterSeat then return u.L("猎人最后一击","Hunter's final shot"),u.L("可点选任一存活玩家，或放弃。","Choose any survivor, or pass.") end
        return u.L("猎人正在选择","Hunter is deciding"),u.L("等待猎人决定。","Wait for the last shot.")
    end
    if not s.alive[mine] then return u.L("已出局 · 静默观战","Eliminated · silent observer"),u.L("请勿向存活玩家透露信息。","Do not reveal information to survivors.") end
    if s.phase=="night" then
        if r=="wolf" then return u.L("请选择袭击目标","Choose attack target"),u.L("选择一位存活的非狼人；同阵营在席位上标记。","Choose a living non-wolf; teammates are marked.") end
        if r=="seer" then return u.L("请选择查验对象","Choose player to inspect"),u.L("查看其他存活玩家是狼人还是好人。","Learn the faction of another survivor.") end
        if r=="guard" then return u.L("请选择守护对象","Choose protection target"),u.L("可守自己，但不能连续两夜保护同一人。","Self allowed; no same target on consecutive nights.") end
        return u.L("请保持安静","Stay quiet"),u.L("你的身份在第一轮夜间没有特殊操作。","Your role has no special action in this pass.")
    elseif s.phase=="potion" then
        if r=="witch" then
            local victim=s.attack and who(t,s.attack) or u.L("没有","None")
            return u.L("袭击目标：","Attack target: ")..victim,
                u.L("每夜限一剂；解药救袭击目标，点选席位使用毒药。","One potion nightly: save target, or select another seat to poison.")
        end
        return u.L("请继续闭眼","Keep your eyes closed"),u.L("确认后等待午夜结束。","Continue, then wait for midnight to end.")
    elseif s.phase=="discuss" then return u.L("轮流发言","Discuss in seat order"),
        u.L("使用语音或队伍聊天发言；完成后点结束发言。","Speak using voice/manual group chat; click Finish when done.")
    elseif s.phase=="vote" or s.phase=="runoff" then return s.phase=="vote" and u.L("选择嫌疑玩家","Choose suspect") or u.L("在平票者中选择","Choose runoff candidate"),
        u.L("可投其他存活玩家或弃权，投票结束前不会展示其他选票。","Vote another survivor or abstain. Ballots stay hidden until resolved.")
    end
    return "",""
end
-- Twelve perimeter anchors (clockwise from the local player's seat).
-- The oval/racetrack leaves a clear central area for role information and
-- controls; layouts for smaller rooms remain symmetric about the local seat.
local perimeter={
    {332,519},{473,490},{570,414},{580,324},{570,234},{473,157},
    {332,129},{191,157},{94,234},{84,324},{94,414},{191,490}
}
local formations={
    [6]={1,3,5,7,9,11},
    [7]={1,3,5,6,8,9,11},
    [8]={1,2,4,6,7,8,10,12},
    [9]={1,2,3,5,6,8,9,11,12},
    [10]={1,2,3,5,6,7,8,9,11,12},
    [11]={1,2,3,4,5,6,8,9,10,11,12},
    [12]={1,2,3,4,5,6,7,8,9,10,11,12}
}
local SW,SH=108,48
function G.seatPosition(n,mine,i)
    local pos=formations[n]
    if not pos or not int(i,1,n) then return end
    local anchor=int(mine,1,n) and mine or 1
    local k=(i-anchor)%n+1
    local c=perimeter[pos[k]]
    return c[1]-SW/2,c[2]-SH/2,SW,SH
end
local function shortName(name,max)
    -- Truncate by UTF-8 code point rather than cutting a multibyte character.
    local i,n,last=1,0,0
    while i<=#name and n<max do
        local b=name:byte(i);local w=b<128 and 1 or (b<224 and 2 or (b<240 and 3 or 4))
        n=n+1;last=math.min(i+w-1,#name);i=last+1
    end
    if last<#name then return name:sub(1,last).."…" end
    return name
end
local function picture(u,x,y,w,h,key,col,a,z)
    if u.image then return u.image(x,y,w,h,key,col,a,z) end
    return u.bevel(x,y,w,h,col or "455A66",a,z)
end
local function outline(u,x,y,w,h,col,a,z)
    u.rect(x,y,w,2,col,a,z);u.rect(x,y+h-2,w,2,col,a,z)
    u.rect(x,y+2,2,h-4,col,a,z);u.rect(x+w-2,y+2,2,h-4,col,a,z)
end
local function councilButton(u,x,y,w,h,txt,fn,primary)
    -- The generic button draws at levels 1–3. Our tabletop card must sit
    -- above the oval background, so provide a matching elevated button base.
    u.rect(x+2,y+3,w,h,"070A10",.85,6)
    u.bevel(x,y,w,h,primary and "8A6A3D" or "375364",.96,7)
    outline(u,x,y,w,h,primary and "E8C98B" or "7898A9",.85,8)
    -- Generic button still owns the actual click target and accessible text.
    u.button(x,y,w,h,txt,fn,primary)
end
function G.draw(o,t,u)
    local s=t.s
    if not s then return end
    local mine=t.mySeat
    local can=t.canAct and not s.done and mine~=nil and s.turn==mine
    local phaseInfo=phases[s.phase] or phases.done
    local col=phaseInfo[3]
    local role=mine and roles[s.roles[mine]]
    local ivory,gold,muted,mint,red="F6F2E8","E8C98B","B6C3CC","8EE2CB","F3A58F"
    local sm,body,head,bold="ZoFontGameSmall","ZoFontGame","ZoFontWinH2","ZoFontWinH3"
    local now=u.frameTime and u.frameTime() or 0
    local fresh=t.wwState~=s or t.wwPhase~=s.phase or t.wwRound~=s.round
    if fresh then t.wwPhaseAt=now end
    if fresh or t.wwTurn~=s.turn then t.wwTurnAt=now end
    t.wwState=s;t.wwPhase=s.phase;t.wwRound=s.round;t.wwTurn=s.turn
    local nighttime=s.phase=="night" or s.phase=="potion"
    -- Existing native circular textures form an oval council table.
    -- No external textures, audio or data.  Seat controls remain stationary.
    picture(u,46,105,572,443,"v_well","6B5A48",.90,1)
    picture(u,57,116,550,421,"v_well",nighttime and "5C477F" or "506E59",.95,2)
    picture(u,65,124,534,405,"v_ripple",nighttime and "B2A0E6" or "DDC18E",.48,3)
    picture(u,104,157,456,339,"v_ripple","D0B680",.20,3)
    u.rect(25,70,614,31,"0F1725",.94,2)
    local banner=u.bevel(25,70,614,31,col,.97,3)
    outline(u,25,70,614,31,gold,.55,4)
    local phaseTitle=s.done and logText(s,t,u) or u.L("第","Round ")..s.round..u.L("轮  ·  ","  ·  ")..localText(u,phaseInfo)
    local current=s.turn and (u.L("行动：","TURN: ").."#"..s.turn.." "..shortName(who(t,s.turn),10)) or u.L("已结束","COMPLETE")
    u.label(30,72,418,27,phaseTitle,ivory,bold)
    u.label(451,73,180,25,current,gold,body)
    u.rect(444,75,1,21,gold,.5,4)
    if fresh and banner and u.arrive then u.arrive(banner,25,70,614,31,now,.28,.97) end
    -- Central council panel: all private details/actions stay here, and all
    -- visible seat labels follow the exact same role-privacy rules as 1.2.0.
    u.rect(180,196,304,256,"05090F",.9,4)
    u.bevel(182,193,300,256,nighttime and "302A54" or "304447",.98,5)
    outline(u,182,193,300,256,gold,.7,6)
    local emblem=picture(u,317,172,30,30,"crest",nil,1,7)
    if fresh and emblem and u.arrive then u.arrive(emblem,317,172,30,30,now,.32,.88) end
    local roleTitle=role and (u.L("你的身份：","YOUR ROLE: ")..localText(u,role)) or u.L("旁观者","SPECTATOR")
    u.rect(193,201,278,27,"101D2B",.88,6)
    u.label(195,202,274,23,roleTitle,role and mint or muted,bold)
    local title,detail=prompts(s,t,u,mine,can)
    u.label(190,230,284,40,title,gold,bold)
    u.label(194,271,276,53,detail,ivory,sm)
    local extra=logText(s,t,u)
    if mine and s.roles[mine]=="seer" and s.lastVision and s.lastVision.seat==mine and not s.done then
        local v=s.lastVision
        extra=u.L("你的上次查验：","Last private inspection: ")..who(t,v.target).." · "..(v.side=="wolf" and u.L("狼人","Wolf") or u.L("好人","Village"))
    elseif mine and s.roles[mine]=="witch" and s.phase=="potion" then
        extra=u.L("解药：","Antidote: ")..(s.potions.save and u.L("可用","Ready") or u.L("已使用","Spent")).."     "..u.L("毒药：","Poison: ")..(s.potions.poison and u.L("可用","Ready") or u.L("已使用","Spent"))
    elseif s.publicVotes and not s.done then
        local items={}
        for i=1,s.n do local count=s.publicVotes.counts[i];if count and count>0 then items[#items+1]=tostring(i)..":"..count end end
        extra=extra.."\n"..u.L("上次公开票数：","Last revealed tally: ")..(#items>0 and table.concat(items,"  ") or u.L("无人得票","No votes"))
    end
    u.rect(194,327,276,55,"111C29",.76,6)
    u.label(200,329,264,51,extra,muted,sm)
    u.rect(196,386,272,1,gold,.6,6)
    if can then
        local txt=u.L("确认 / 跳过","Continue / Pass")
        if s.phase=="discuss" then txt=u.L("结束发言","Finish speaking")
        elseif s.phase=="vote" or s.phase=="runoff" then txt=u.L("弃票","Abstain")
        elseif s.phase=="hunter" then txt=u.L("放弃开枪","Decline shot")
        elseif s.phase=="potion" and mine and s.roles[mine]=="witch" then txt=u.L("不用药","No potion") end
        local save=G.valid(s,mine,SAVE,0,0)
        if save then
            councilButton(u,194,393,134,34,u.L("使用解药","Use antidote"),function() t.act(SAVE,0,0) end,true)
            councilButton(u,336,393,134,34,txt,function() t.act(PASS,0,0) end)
        else councilButton(u,203,393,258,34,txt,function() t.act(PASS,0,0) end,true) end
        u.label(196,427,272,19,u.L("你的回合","YOUR TURN"),gold,sm)
    elseif not s.done then
        u.label(194,391,276,40,u.L("等待当前行动完成…","Waiting for the current action…"),mint,sm)
    else
        u.label(194,391,276,40,u.L("全部身份已经公开。","All roles are now revealed."),mint,body)
    end
    local clickAct=s.phase=="potion" and POISON or TARGET
    for i=1,s.n do
        local x,y,w,h=G.seatPosition(s.n,mine,i)
        local alive=s.alive[i]
        local available=can and G.valid(s,mine,clickAct,i,0)
        local isTurn=s.turn==i
        local isMine=mine==i
        local known
        if s.done or isMine then known=roles[s.roles[i]]
        elseif mine and s.roles[mine]=="wolf" and s.roles[i]=="wolf" then known=roles.wolf end
        local checked=mine and s.roles[mine]=="seer" and s.inspections[mine][i]
        local tileCol=not alive and "3D424C" or (available and "426D62" or (isTurn and "89643D" or "334759"))
        -- Strong, gold outer glow and bright rectangular line mark the acting
        -- player even when they are the eliminated Hunter or a known role.
        if isTurn then
            local glow=u.bevel(x-5,y-5,w+10,h+10,"F4CE83",.82,4)
            outline(u,x-3,y-3,w+6,h+6,"FFE1A0",1,5)
            if glow and glow.SetAlpha and u.motion and t.wwTurnAt and now-t.wwTurnAt<.70 then
                u.motion(t.wwTurnAt,.70,function(k)
                    glow:SetAlpha(.68+.28*math.sin(math.pi*k))
                end)
            end
        else
            u.rect(x+2,y+3,w,h,"05080E",.75,4)
        end
        if C.CollectionSkin then C.CollectionSkin.procedural(o,u,"werewolf","piece",x,y,w,h,tileCol,alive and .98 or .82,6,u.bevel)
        else u.bevel(x,y,w,h,tileCol,alive and .98 or .82,6) end
        local edge=isTurn and "FFE1A0" or (isMine and mint or (not alive and "885B63" or (available and mint or "74899D")))
        outline(u,x,y,w,h,edge,isTurn and 1 or .7,7)
        if isMine then u.rect(x+4,y+h-4,w-8,2,mint,.95,8) end
        if isTurn then picture(u,x+w-13,y-8,18,18,"star","FFE4A6",1,8) end
        local nameLabel=isMine and (u.L("我的座位","MY SEAT").." #"..i) or ("#"..i.." "..shortName(who(t,i),8))
        u.label(x+3,y+2,w-6,19,nameLabel,alive and ivory or muted,sm)
        local marker=not alive and u.L("出局","Eliminated") or (isTurn and u.L("行动中","ACTING") or u.L("存活","Alive"))
        if known then marker=localText(u,known)..(not alive and u.L(" · 出局"," · Out") or "")
        elseif checked then marker=(checked=="wolf" and u.L("查验：狼人","Seer: wolf") or u.L("查验：好人","Seer: village"))..(not alive and u.L(" · 出局"," · Out") or "")
        elseif available then marker=s.phase=="potion" and u.L("点选毒杀","Poison") or u.L("点选","Select") end
        u.label(x+3,y+22,w-6,23,marker,known and (s.roles[i]=="wolf" and red or mint) or (isTurn and gold or (available and mint or muted)),sm)
        if available then
            local target=i
            -- area() makes the provided hover texture transparent. Supply a
            -- separate hover layer so the actual seat remains visible.
            local hover=u.rect(x+2,y+2,w-4,h-4,"F5DFB3",0,8)
            u.area(x,y,w,h,function() t.act(clickAct,target,0) end,hover,.18)
        end
    end
    u.label(27,548,610,17,u.L("金框=当前行动 · 绿框=可选/自己 · 仅好友娱乐，通信非加密","Gold: acting  |  Green: eligible/you  |  Trusted friends, public transport"),muted,sm)
end
