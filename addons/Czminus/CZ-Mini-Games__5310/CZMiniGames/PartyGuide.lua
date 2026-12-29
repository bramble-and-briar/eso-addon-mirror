local C=CZMiniGames
C.PartyGuidePages={}
local function section(zh,en,zbody,ebody) return {title={zh,en},text={zbody,ebody}} end
local function cut(s,limit)
    -- UTF-8 safe split using boundaries, without requiring a Lua utf8 module.
    local out={};local start=1
    while start<=#s do
        local at=math.min(#s,start+limit-1)
        while at<#s and s:byte(at+1)>=128 and s:byte(at+1)<192 do at=at-1 end
        if at<start then at=math.min(#s,start+limit-1) end
        if at<#s then
            local chunk=s:sub(start,at)
            local best
            for _,sep in ipairs({"。","；","\n",". ","; "," "}) do
                local pos=1
                while true do local i,j=chunk:find(sep,pos,true);if not i then break end;if j>#chunk*.55 then best=math.max(best or 0,j) end;pos=j+1 end
            end
            if best then at=start+best-1 end
        end
        out[#out+1]=s:sub(start,at);start=at+1
    end
    return out
end
for _,key in ipairs(C.PartyTable.keys) do
    local g=C.PartyGames[key]
    if g and g.rules then
        local sections={}
        if g.ruleSections then sections=g.ruleSections
        elseif type(g.rules[1])=="table" then
            for _,r in ipairs(g.rules) do sections[#sections+1]=section(r[1],r[2],r[3],r[4]) end
        else
            local zh,en=cut(g.rules[1] or "",285),cut(g.rules[2] or "",240)
            for i=1,math.max(#zh,#en) do sections[#sections+1]=section("玩法 "..i,"Rules "..i,zh[i] or "",en[i] or "") end
        end
        C.PartyGuidePages[key]=#C.RulesGuide+1
        for i=1,#sections,4 do
            local page={title=g.title,short=g.title,sections={}}
            if i>1 then page.short={g.title[1].." "..math.floor((i-1)/4+1),g.title[2].." "..math.floor((i-1)/4+1)} end
            for j=i,math.min(i+3,#sections) do page.sections[#page.sections+1]=sections[j] end
            C.RulesGuide[#C.RulesGuide+1]=page
        end
    end
end
