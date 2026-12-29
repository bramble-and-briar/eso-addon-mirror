-- CZ Mini Games: collectible book, ticket reveal, and opt-in group exchange.
-- Interface only. Inventory, reward eligibility and trade commits are enforced
-- by the respective engines. No ESO gold, crown currency, mail or chat access.
local C=CZMiniGames
local U={}
C.CollectionUI=U
local floor,ceil,max,min=math.floor,math.ceil,math.max,math.min
local R={"E7E8E5","79D697","6CAFFF","C69AFB","F5CB68"}
local backgrounds={"424C52","274F40","274C70","483767","66512D"}
local rarity={{"普通","Common"},{"精良","Fine"},{"稀有","Superior"},{"史诗","Epic"},{"传说","Legendary"}}
local games={
    gomoku={"五子棋","Gomoku"},chess={"国际象棋","Chess"},tictactoe={"井字棋","Tic-tac-toe"},
    reversi={"黑白棋","Reversi"},rps={"石头剪刀布","Rock Paper Scissors"},connect4={"四子棋","Connect Four"},
    battleship={"海战棋","Sea Battle"},poker={"斗地主","Fight the King"},uno={"彩色接龙牌","UNO-style"},
    werewolf={"狼人杀","Werewolf"},drawguess={"你画我猜","Draw & Guess"},mahjong={"麻将","Mahjong"},
    xiangqi={"中国象棋","Chinese Chess"},linkmatch={"连连看","Tile Match"},minesweeper={"扫雷","Minesweeper"},
    puzzle2048={"2048","2048"},
}
local function gameName(k,L)
    local n=games[k]
    return n and L(n[1],n[2]) or tostring(k or "")
end
local function kindName(k,L)
    return k=="piece" and L("棋子／组件","Pieces") or k=="table" and L("桌板／棋盘","Boards") or L("全部","All")
end
local function rarityName(item,L)
    local r=rarity[item.rarity] or rarity[1];return L(r[1],r[2])
end
local function name(item,L)
    return item and item.name and L(item.name[1],item.name[2]) or "?"
end
local function preview(item)
    return item and type(item.preview)=="string" and item.preview:gsub("%.dds$",""):gsub("^art/","") or "crest"
end
-- Asset dimensions are stable by catalog group. Scale proportionally so
-- portrait cards/tiles, landscape tables and square tokens are never stretched.
local function dimensions(item,w,h)
    local ratio=1
    if item and item.kind=="piece" and (item.game=="poker" or item.game=="uno" or item.game=="mahjong") then ratio=.5
    elseif item and item.kind=="table" and item.game=="uno" then ratio=2 end
    if w/h>ratio then return h*ratio,h else return w,w/ratio end
end
local function imageFit(u,item,x,y,w,h,col,alpha,z,classic)
    local pw,ph=dimensions(item,w,h)
    local file=preview(item)
    if classic then file=file:gsub("^collect_%d+_","") end
    local px,py=x+(w-pw)/2,y+(h-ph)/2
    return u.image(px,py,pw,ph,file,col,alpha,z),px,py,pw,ph
end
local function themeName(item,L)
    return (name(item,L):gsub("^.- · ",""))
end
local function state(o)
    local s=o.czCollectionUI
    if not s then s={game="all",kind="all",page=1,categoryPage=1,tradePage=1,targetPage=1};o.czCollectionUI=s end
    return s
end
local function dirty(o) o.dirty=true end
local function getCatalog()
    return type(C.CollectionCatalog)=="table" and C.CollectionCatalog or {}
end
local function lookup(id)
    local E=C.Collection
    if E and E.item then local e=E.item(id);if e then return e end end
    for _,e in ipairs(getCatalog()) do if e.id==id then return e end end
end
local function count(o,id)
    local E=C.Collection
    local n=E and E.count and E.count(o,id)
    return type(n)=="number" and max(0,n) or 0
end
local function tickets(o)
    local E=C.Collection
    return E and E.tickets and E.tickets(o) or 0
end
local function equipped(o,e)
    return C.Collection and C.Collection.equipped and C.Collection.equipped(o,e.game,e.kind)==e.id
end
local function sound(o,k)
    if not (o.sv and o.sv.sound) or not SOUNDS or not PlaySound then return end
    local path=k=="reveal" and (SOUNDS.QUEST_COMPLETE or SOUNDS.DUEL_WON or SOUNDS.DEFAULT_CLICK)
        or (SOUNDS.INVENTORY_ITEM_SELECTED or SOUNDS.DEFAULT_CLICK)
    if path then PlaySound(path) end
end
local function now(o,u)
    return u.frameTime and u.frameTime() or o.now or 0
end
local function short(str,width)
    local out,n,i={},0,1
    local maxUnits=max(4,floor(width/6.6))
    while i<=#str do
        local c=str:byte(i);local len=c<128 and 1 or c<224 and 2 or c<240 and 3 or 4
        local cost=len==1 and 1 or 2
        if n+cost>maxUnits then out[#out+1]="…";break end
        out[#out+1]=str:sub(i,i+len-1);n=n+cost;i=i+len
    end
    return table.concat(out)
end
local function bar(u,x,y,w,h,p,col)
    u.rect(x,y,w,h,"17232C",1,2)
    if p>0 then u.rect(x+1,y+1,max(1,(w-2)*min(1,p)),h-2,col or "D5B775",1,3) end
end
local function header(o,u)
    local L=u.L
    local Trade=C.CollectionTrade
    local t=Trade and Trade.state and Trade.state(o)
    local busy=t and t.stage~="idle" and t.stage~="done" and t.stage~="cancelled"
    local buttons={{"collection",L("收藏图鉴","Collection book")},{"collectionDraw",L("开启收藏箱","Collector chest")},{"collectionTrade",L("收藏品交换","Exchange")}}
    for i,b in ipairs(buttons) do
        local tab=b[1]
        local allowed=not busy or tab=="collectionTrade"
        u.button(22+(i-1)*208,70,204,34,b[2],allowed and function()
            o.view=tab;dirty(o)
        end or nil,o.view==tab or (tab=="collection" and o.view=="collectionInspect"))
    end
    local owned,total=0,0
    for _,e in ipairs(getCatalog()) do total=total+1;if count(o,e.id)>0 then owned=owned+1 end end
    u.bevel(22,111,620,36,"253E4A",.86,2)
    u.label(29,113,225,30,L("已解锁：","Collected: ")..owned.." / "..total,"E8C98B",u.fonts and u.fonts.body)
    bar(u,258,125,155,9,total>0 and owned/total or 0)
    u.image(424,117,19,19,"star","E8C98B",1,5)
    u.label(446,113,188,30,L("收藏券：","Collector tickets: ")..tostring(tickets(o)),"F6F2E8")
end
local function select(o,s,id)
    s.selected=id;dirty(o)
end
local function listCategories(o)
    local rows={{key="all",own=0,total=0}}
    local by={all=rows[1]}
    for _,e in ipairs(getCatalog()) do
        local r=by[e.game]
        if not r then r={key=e.game,own=0,total=0};by[e.game]=r;rows[#rows+1]=r end
        r.total=r.total+1;rows[1].total=rows[1].total+1
        if count(o,e.id)>0 then r.own=r.own+1;rows[1].own=rows[1].own+1 end
    end
    return rows
end
local function filter(o,s)
    local rows={}
    for _,e in ipairs(getCatalog()) do
        if (s.game=="all" or e.game==s.game) and (s.kind=="all" or e.kind==s.kind) then rows[#rows+1]=e end
    end
    return rows
end
local function detailCard(o,u,s,e,x,y,w,h)
    local L=u.L
    local qual=e.rarity or 1
    local tint=R[qual] or R[1]
    local copies=count(o,e.id)
    local eq=equipped(o,e)
    local selected=s.selected==e.id
    u.rect(x+2,y+3,w,h,"070D14",.85,1)
    u.bevel(x,y,w,h,backgrounds[qual] or backgrounds[1],copies>0 and .92 or .68,2)
    u.rect(x,y,w,2,tint,selected and 1 or .73,3)
    u.rect(x,y+h-2,w,2,selected and "FBE6AB" or tint,selected and 1 or .45,3)
    if selected then
        u.rect(x,y,2,h,"FBE6AB",1,3);u.rect(x+w-2,y,2,h,"FBE6AB",1,3)
    end
    local rarityX=copies>=2 and x+42 or x+4
    u.label(rarityX,y+2,x+w-4-rarityX,20,rarityName(e,L),tint,u.fonts and u.fonts.sm)
    local px=x+(w-98)/2;local py=y+23
    u.rect(px-3,py-2,104,79,"101B24",.7,3)
    -- Locked art is a silhouette of the actual collectible. Never show
    -- full-color art until unlocked. White tint preserves owned artwork.
    imageFit(u,e,px,py,98,76,copies>0 and "FFFFFF" or "05090F",copies>0 and 1 or .94,5)
    if copies==0 then
        u.label(px,py+47,98,24,L("未解锁","LOCKED"),"9DADB5",u.fonts and u.fonts.sm)
    elseif copies>=2 then
        u.bevel(x+3,y+3,36,19,"634B28",1,6)
        u.label(x+4,y+2,34,20,tostring(copies).."x","FBE5AF",u.fonts and u.fonts.sm)
    end
    local title=short(themeName(e,L),w-11)
    u.label(x+3,y+99,w-6,26,title,copies>0 and tint or "BAC5C9",u.fonts and u.fonts.sm)
    u.label(x+3,y+124,w-6,17,eq and L("✓ 已装备","✓ Equipped") or gameName(e.game,L),eq and "8EE2CB" or "ADBDC3",u.fonts and u.fonts.sm)
    local glow=u.rect(x,y,w,h,"F0DFBA",0,6)
    u.area(x,y,w,h,function() select(o,s,e.id) end,glow,.13)
end
local function collection(o,u,s)
    local L=u.L
    local categories=listCategories(o)
    u.bevel(22,156,153,401,"243640",.85,2)
    u.label(26,158,145,26,L("游戏分类","Games"),"E8C98B",u.fonts and u.fonts.bold)
    local catPages=max(1,ceil(#categories/8))
    s.categoryPage=max(1,min(catPages,s.categoryPage or 1))
    for i=1,8 do
        local c=categories[(s.categoryPage-1)*8+i]
        if c then
            local y=188+(i-1)*38
            local title=c.key=="all" and L("全部收藏","All items") or gameName(c.key,L)
            u.button(27,y,143,34,short(title,118),function()
                s.game=c.key;s.page=1;s.selected=nil;dirty(o)
            end,s.game==c.key)
            bar(u,32,y+30,131,3,c.total>0 and c.own/c.total or 0,s.game==c.key and "E8C98B" or "90B6B1")
        end
    end
    u.button(28,496,44,31,"<",s.categoryPage>1 and function()s.categoryPage=s.categoryPage-1;dirty(o)end or nil)
    u.label(72,497,54,30,s.categoryPage.."/"..catPages,"ADBDC3",u.fonts and u.fonts.sm)
    u.button(126,496,44,31,">",s.categoryPage<catPages and function()s.categoryPage=s.categoryPage+1;dirty(o)end or nil)
    local category=categories[1]
    for _,c in ipairs(categories) do if c.key==s.game then category=c;break end end
    u.label(26,531,145,22,category.own.." / "..category.total,"E8C98B",u.fonts and u.fonts.sm)

    for i,k in ipairs({"all","piece","table"}) do
        local kind=k
        u.button(184+(i-1)*153,156,149,34,kindName(k,L),function()
            s.kind=kind;s.page=1;s.selected=nil;dirty(o)
        end,s.kind==kind)
    end
    local rows=filter(o,s)
    local pages=max(1,ceil(#rows/6));s.page=max(1,min(pages,s.page or 1))
    local selected
    for _,e in ipairs(rows) do if e.id==s.selected then selected=e;break end end
    if not selected then selected=rows[(s.page-1)*6+1];s.selected=selected and selected.id or nil end
    for i=1,6 do
        local e=rows[(s.page-1)*6+i]
        if e then detailCard(o,u,s,e,184+(i-1)%3*153,198+floor((i-1)/3)*145,149,141) end
    end
    if #rows==0 then u.label(184,280,455,80,L("没有符合条件的收藏品","No matching collectibles"),"ADBDC3") end
    u.button(184,490,75,31,"<",s.page>1 and function()s.page=s.page-1;s.selected=nil;dirty(o)end or nil)
    u.label(260,490,305,31,L("第 ","Page ")..s.page.." / "..pages.."  ·  "..#rows..L(" 件"," items"),"E8C98B",u.fonts and u.fonts.sm)
    u.button(565,490,74,31,">",s.page<pages and function()s.page=s.page+1;s.selected=nil;dirty(o)end or nil)

    if selected then
        local E=C.Collection;local qty=count(o,selected.id)
        u.bevel(184,529,455,62,"223943",.95,2)
        u.label(190,529,233,31,short(name(selected,L),223),R[selected.rarity] or R[1],u.fonts and u.fonts.body)
        u.label(190,559,233,25,gameName(selected.game,L).." · "..kindName(selected.kind,L),"ADBDC3",u.fonts and u.fonts.sm)
        local canEquip=qty>0 and not equipped(o,selected)
        u.button(429,532,101,53,qty==0 and L("未解锁","Locked") or equipped(o,selected) and L("已装备","Equipped") or L("装备","Equip"),
            canEquip and function()
                if E and E.equip and E.equip(o,selected.id) then sound(o);s.notice= L("装备成功","Equipped");dirty(o) end
            end or nil,canEquip)
        local reset=E and (E.reset or E.unequip)
        local has=E and E.equipped and E.equipped(o,selected.game,selected.kind)
        u.button(535,532,98,53,"",has and reset and function()
            reset(o,selected.game,selected.kind);sound(o);dirty(o)
        end or nil)
        imageFit(u,selected,540,535,26,28,"FFFFFF",has and 1 or .60,5,true)
        u.label(567,534,62,30,L("经典默认","Classic"),has and "F6F2E8" or "ADBDC3",u.fonts and u.fonts.sm)
        u.label(541,562,88,20,has and L("应用默认","Reset") or L("已是默认","Default"),has and "E8C98B" or "ADBDC3",u.fonts and u.fonts.sm)
    end
    u.button(22,604,157,38,L("返回大厅","Back to hall"),function()o.view=nil;dirty(o)end)
    if selected and count(o,selected.id)>0 then
        local id=selected.id
        u.label(187,601,289,42,L("查看完整外观与品质效果。","Inspect the full appearance and rarity effects."),"ADBDC3",u.fonts and u.fonts.sm)
        u.button(484,604,158,38,L("预览","Preview"),function()
            if count(o,id)>0 then s.selected=id;o.view="collectionInspect";dirty(o) end
        end,true,R[selected.rarity])
    else
        u.label(187,601,450,42,L("获得收藏品后即可预览完整外观。","Unlock an item to inspect its full appearance."),"ADBDC3",u.fonts and u.fonts.sm)
    end
end

local qualityNotes={
    {"经典轮廓，基础配色重制。","Classic silhouette, refreshed base coloring."},
    {"保留经典轮廓，增添细腻材质与装饰。","Classic silhouette with subtle material and decorative detail."},
    {"更鲜明的材质纹理与精细细节。","More pronounced texture and finely detailed material."},
    {"升级后的轮廓与造型，搭配静态霓虹光边。","Upgraded shape and style, with a static neon rim."},
    {"升级后的造型，专属流动金光与闪烁粒子。","Upgraded geometry with exclusive flowing gold shimmer and sparkling particles."},
}
local chessNames={{"兵","Pawn"},{"马","Knight"},{"象","Bishop"},{"车","Rook"},{"后","Queen"},{"王","King"}}
local function inspectItem(o,u,s)
    local L=u.L
    local e=lookup(s.selected)
    -- An unowned or stale selection must never enter full-color inspection.
    if not e or count(o,e.id)<1 then
        o.view="collection";dirty(o);collection(o,u,s);return
    end
    local E=C.Collection
    local q=e.rarity or 1
    local tint=R[q] or R[1]
    local notes=qualityNotes[q] or qualityNotes[1]
    local frame="collect_"..q.."_"
    u.bevel(22,156,620,435,"263B46",.96,2)
    u.rect(24,158,616,2,tint,1,3)
    u.label(32,162,600,34,name(e,L),tint,u.fonts and u.fonts.head)
    local owned=count(o,e.id)
    u.label(32,200,600,25,rarityName(e,L).."  ·  "..gameName(e.game,L).."  ·  "..kindName(e.kind,L).."  ·  "..L("拥有 ","Owned ")..owned,"E1E8EC",u.fonts and u.fonts.sm)
    u.rect(34,232,596,254,"0C1720",1,3)
    u.rect(34,232,596,1,tint,.65,4)
    u.rect(34,485,596,1,tint,.65,4)
    if e.game=="chess" and e.kind=="piece" then
        -- Every piece in the unlocked chess set, not a sample of another
        -- rarity or an unowned board cosmetic. Use the actual gameplay DDS.
        for side=1,2 do
            local y=246+(side-1)*115
            local labelY=y+81
            u.label(38,y+22,57,45,side==1 and L("白方","White") or L("黑方","Black"),side==1 and "E7E5D8" or "B6C4D1",u.fonts and u.fonts.sm)
            for i=1,6 do
                local x=95+(i-1)*87
                u.rect(x,y,81,80,side==1 and "23333B" or "42545A",.85,4)
                u.image(x+2,y+1,77,77,frame.."v_"..(side==1 and "w" or "b")..i,"FFFFFF",1,6)
                local p=chessNames[i]
                u.label(x,y+81,81,23,L(p[1],p[2]),tint,u.fonts and u.fonts.sm)
            end
        end
    elseif e.game=="chess" and e.kind=="table" then
        -- Use the normal gameplay checkerboard palette, with the chosen
        -- tile artwork; no unowned piece set is revealed.
        local sz,ox,oy=30,212,239
        u.rect(ox-4,oy-4,248,248,tint,.85,4)
        for y=1,8 do for x=1,8 do
            local col=(x+y)%2==0 and "D5BD94" or "637674"
            u.image(ox+(x-1)*sz,oy+(y-1)*sz,sz,sz,frame.."v_tile",col,1,5)
        end end
        u.label(39,319,160,72,L("8 × 8 棋盘","8 × 8 board"),tint,u.fonts and u.fonts.bold)
        u.label(465,319,157,72,L("对局所用真实桌板贴图","Actual in-match tile art"),"ADBDC3",u.fonts and u.fonts.sm)
    else
        -- Fit the real artwork, preserving card/table aspect ratios.
        local _,px,py,pw,ph=imageFit(u,e,58,238,548,242,"FFFFFF",1,6)
    end
    u.label(34,491,596,35,L(notes[1],notes[2]),tint,u.fonts and u.fonts.body)
    local fx=o.sv==nil or o.sv.skinEffects~=false
    local status
    if q==5 then
        status=fx and L("动态特效已开启：金光持续流动、粒子闪烁。","Effects on: continuous flowing gold and sparkles.")
            or L("动态特效已关闭，可在设置中重新启用。","Effects off: re-enable them in settings.")
    elseif q==4 then
        status=L("史诗光边为静态外观；持续流动金光仅属于传说品质。","Epic glow is static; continuous flowing gold is legendary-exclusive.")
    else
        status=L("外观仅影响自己看到的桌游组件，不改变对局规则。","Cosmetic appearance only; game rules are unchanged.")
    end
    u.label(34,531,596,49,status,q==5 and (fx and "F5CB68" or "ADBDC3") or "ADBDC3",u.fonts and u.fonts.sm)
    u.button(22,604,158,38,L("返回图鉴","Back to book"),function()o.view="collection";dirty(o)end)
    local has=equipped(o,e)
    u.button(187,604,220,38,has and L("✓ 已装备","✓ Equipped") or L("装备此外观","Equip appearance"),
        not has and function()
            if count(o,e.id)>0 and E.equip(o,e.id) then sound(o);dirty(o) end
        end or nil,true,tint)
    local reset=E.reset or E.unequip
    local current=E.equipped and E.equipped(o,e.game,e.kind)
    u.button(414,604,228,38,L("恢复经典外观","Restore classic"),current and reset and function()
        reset(o,e.game,e.kind);sound(o);dirty(o)
    end or nil)
end
local function drawChest(o,u,s)
    local L=u.L
    local current=now(o,u)
    local elapsed=s.drawAt and current-s.drawAt or 999
    local opening=s.drawAt and elapsed<1.15
    local e=s.lastDraw and lookup(s.lastDraw)
    u.bevel(22,156,620,435,"253640",.93,2)
    u.rect(25,159,614,2,"C6A365",.7,3)
    u.label(30,160,604,33,L("典藏宝箱","COLLECTOR CHEST"),"E8C98B",u.fonts and u.fonts.head)
    local limits=C.Collection and C.Collection.limits or {daily=10,pair=3}
    u.label(30,192,604,38,L("1 张免费券开启一次。完成符合时长及操作要求的真人联机对局获券；每日最多 "..limits.daily.." 张、同队友 "..limits.pair.." 张（UTC）。",
        "1 free ticket per opening. Earn from qualifying completed human matches (time and moves); "..limits.daily.."/day, "..limits.pair.."/same peer/day, UTC."),"ADBDC3",u.fonts and u.fonts.sm)
    local t=e and R[e.rarity] or "DAB477"
    u.bevel(169,230,326,224,"182A38",1,2)
    u.rect(177,237,310,209,"101C27",1,3)
    local ring=u.image(223,237,218,207,"ring",t,.60,4)
    u.image(239,255,186,172,"star",t,.24,4)
    if e then
        local p,px,py,pw,ph=imageFit(u,e,248,254,168,157,"FFFFFF",1,6)
        if opening and u.arrive and p and p.SetAlpha then
            u.arrive(p,px,py,pw,ph,s.drawAt,1.0,.32)
        end
        if ring and ring.SetAlpha and u.motion and opening then
            u.motion(s.drawAt,1.15,function(f) ring:SetAlpha(.3+.65*math.sin(f*math.pi)) end)
        end
        u.label(177,412,310,32,opening and function()
            return now(o,u)-s.drawAt>=.75 and short(name(e,L),295) or L("正在揭晓……","Revealing…")
        end or short(name(e,L),295),t,u.fonts and u.fonts.bold)
        local received=L("获得 ","Received ")..rarityName(e,L).." · "..gameName(e.game,L).." · "..L("拥有 ","Owned ")..count(o,e.id)
        u.label(30,459,604,27,opening and function()
            return now(o,u)-s.drawAt>=.75 and received or L("宝箱正在开启","Opening collector chest")
        end or received,t,u.fonts and u.fonts.body)
    else
        u.image(259,270,146,146,"crest",t,1,5)
        u.label(183,411,298,33,L("收藏试炼","Unlock a new collectible"),"F5E0AE",u.fonts and u.fonts.bold)
        u.label(30,459,604,27,L("收集外观，仅限桌游厅使用。","Collect cosmetic appearances for mini games only."),"ADBDC3",u.fonts and u.fonts.sm)
    end
    local odds=(C.Collection and C.Collection.odds) or {55,27,12,5,1}
    u.label(30,493,604,24,L("品质概率（每次独立抽取）","Rarity odds (independent per opening)"),"E8C98B",u.fonts and u.fonts.sm)
    for i,r in ipairs(rarity) do
        local x=32+(i-1)*120
        u.rect(x,525,116,33,backgrounds[i],.97,3)
        local v=odds[i] or ({55,27,12,5,1})[i]
        if type(v)~="number" then v=({55,27,12,5,1})[i] end
        u.label(x,525,116,33,L(r[1],r[2]).." "..v.."%",R[i],u.fonts and u.fonts.sm)
    end
    u.label(30,563,604,21,L("可能重复获得 · 观战、纯电脑局无券 · 不接受金币、现金或捐赠换券","Duplicates possible • no spectator/AI-only rewards • no gold, cash or donation tickets"),"ADBDC3",u.fonts and u.fonts.sm)
    u.button(22,604,155,38,L("返回图鉴","Back to book"),function()o.view="collection";dirty(o)end)
    local busy=C.CollectionTrade and C.CollectionTrade.blocksGame and C.CollectionTrade.blocksGame(o)
    local canOpen=tickets(o)>0 and not opening and not busy
    u.button(183,604,286,38,opening and L("正在开启……","Opening…") or L("开启宝箱（1 券）","Open chest (1 ticket)"),canOpen and function()
        if s.drawAt and now(o,u)-s.drawAt<1.15 then return end
        if tickets(o)<=0 or (C.CollectionTrade and C.CollectionTrade.blocksGame and C.CollectionTrade.blocksGame(o)) then return end
        local id=C.Collection and C.Collection.draw and C.Collection.draw(o)
        if id then s.lastDraw=id;s.drawAt=now(o,u);sound(o,"reveal");dirty(o) end
    end or nil,canOpen)
    u.button(475,604,167,38,L("查看已获物品","Show received item"),e and not opening and function()
        s.game=e.game;s.kind=e.kind;s.selected=e.id
        for i,c in ipairs(listCategories(o)) do if c.key==e.game then s.categoryPage=ceil(i/8);break end end
        local rows=filter(o,s)
        for i,v in ipairs(rows) do if v.id==e.id then s.page=ceil(i/6);break end end
        o.view="collection";dirty(o)
    end or nil)
    -- A reveal animates using Interface's visual-only frame callbacks. Redraw
    -- after the motion completes to re-enable the action buttons.
    if opening and u.motion then
        u.motion(s.drawAt,1.15,function(f)
            if f>=1 then dirty(o) end
        end)
    end
end
local function sortedOffers(offer)
    local rows={}
    for id,q in pairs(type(offer)=="table" and offer or {}) do
        id=tonumber(id);local e=id and lookup(id)
        if e and type(q)=="number" and q>0 then rows[#rows+1]={id=id,e=e,q=q} end
    end
    table.sort(rows,function(a,b)return a.id<b.id end)
    return rows
end
local reasonNames={
    offline={"同伴离线","Peer offline"},combat={"战斗中暂停交换","Trade paused in combat"},busy={"对方忙碌","Peer busy"},
    declined={"邀请被拒绝","Invite declined"},cancelled={"交换已取消","Exchange cancelled"},empty={"双方报价均为空","Both offers empty"},
    inventory={"收藏数量已改变，无法完成","Inventory changed; trade unavailable"},network={"通信失败","Network failure"},
    waiting={"等待同伴恢复连接","Waiting for peer to reconnect"},closed={"房间已关闭","Room closed"},
    incompatible={"对方插件版本不兼容","Incompatible add-on version"},mismatch={"报价不一致，交换取消","Offer mismatch; cancelled"},
}
local function reasonText(r,L)
    local a=reasonNames[r]
    return a and L(a[1],a[2]) or L("请检查组队及交换状态","Check group and exchange state")
end
local function tradeIdle(o,u,s,T)
    local L=u.L
    u.bevel(22,155,620,432,"243B49",.9,2)
    u.label(34,162,596,45,L("邀请队友交换多余收藏","EXCHANGE EXTRA COLLECTIBLES"),"E8C98B",u.fonts and u.fonts.head)
    u.label(36,210,592,67,L("只能交换至少拥有两份的收藏品，永远保留自己的一份。可以单向赠送一份多余收藏；不使用游戏金币或真实货币。","Exchange only duplicates; keep at least one copy. Gifts of extra copies are allowed. Never uses ESO gold or real money."),"E0D9C7")
    local rows={}
    for _,m in ipairs(o.group or {}) do if m.name and m.online and not m.block and m.name~=o.me then rows[#rows+1]=m.name end end
    table.sort(rows)
    local pages=max(1,ceil(#rows/6));s.targetPage=max(1,min(pages,s.targetPage or 1))
    if not o.wire then
        u.label(38,304,588,110,L("交换需要启用 LibGroupBroadcast，并与对方处于同一队伍。","Exchange requires LibGroupBroadcast and membership in the same group."),"ADBDC3")
    elseif #rows==0 then
        u.label(38,302,588,93,L("暂无在线队友。先组队，再返回这里。","No eligible online group members. Form a group, then return."),"ADBDC3")
    else
        for i=1,6 do
            local peer=rows[(s.targetPage-1)*6+i]
            if peer then
                local x=39+(i-1)%2*295;local y=289+floor((i-1)/2)*68
                u.bevel(x,y,286,58,"324C57",.98,2)
                u.label(x+7,y+3,272,28,short(peer,245),"F6F2E8")
                u.button(x+49,y+30,188,25,L("邀请交换","Invite to exchange"),function()
                    if T.invite(o,peer) then dirty(o) end
                end,true)
            end
        end
        u.button(40,507,76,34,"<",s.targetPage>1 and function()s.targetPage=s.targetPage-1;dirty(o)end or nil)
        u.label(120,507,408,34,s.targetPage.." / "..pages,"E8C98B")
        u.button(548,507,76,34,">",s.targetPage<pages and function()s.targetPage=s.targetPage+1;dirty(o)end or nil)
    end
    u.label(31,551,602,30,L("仅与信任的队友交换 · 双方保存并非原子同步。","Trade with trusted friends only • peer-local saves are not atomic."),"ADBDC3",u.fonts and u.fonts.sm)
    u.button(22,604,157,38,L("返回大厅","Back to hall"),function()o.view=nil;dirty(o)end)
end
local function offerPanel(o,u,t,T,own)
    local L=u.L
    local x=own and 22 or 337
    local confirmed=own and t.myConfirmed or (not own and t.theirConfirmed)
    local who=own and L("我的报价","Your offer") or L("对方报价","Their offer")
    local rows=sortedOffers(own and t.mine or t.theirs)
    local border=confirmed and "8EE2CB" or "A89164"
    u.bevel(x,157,305,229,own and "243D48" or "263C46",.98,2)
    u.rect(x,157,305,2,border,1,3)
    u.label(x+8,161,195,25,who,"E8C98B",u.fonts and u.fonts.bold)
    u.label(x+206,161,94,25,confirmed and L("✓ 确认","✓ Ready") or L("未确认","Unready"),confirmed and "8EE2CB" or "ADBDC3",u.fonts and u.fonts.sm)
    for i=1,12 do
        local col=(i-1)%2;local row=floor((i-1)/2)
        local px=x+5+col*149;local py=191+row*31
        local r=rows[i]
        u.rect(px,py,145,28,"14252F",r and .94 or .46,3)
        if r then
            imageFit(u,r.e,px+2,py+1,27,26,"FFFFFF",1,5)
            local tint=R[r.e.rarity] or R[1]
            u.label(px+30,py,83,15,short(gameName(r.e.game,L),78),tint,u.fonts and u.fonts.sm)
            u.label(px+30,py+14,83,14,(r.e.kind=="piece" and L("组件","Piece") or L("桌板","Board")).." #"..r.id,tint,u.fonts and u.fonts.sm)
            u.label(px+112,py,31,28,"x"..r.q,"F6F2E8",u.fonts and u.fonts.sm)
            if own and t.canEdit then
                local id=r.id;local glow=u.rect(px,py,145,28,"FFFFFF",0,6)
                u.area(px,py,145,28,function()T.remove(o,id,1);dirty(o)end,glow,.18)
            end
        end
    end
    if #rows==0 then u.label(x+9,242,287,55,L("空报价（允许赠送）","Empty offer (gifts allowed)"),"ADBDC3",u.fonts and u.fonts.sm) end
end
local function tradeNegotiation(o,u,s,T,t)
    local L=u.L
    offerPanel(o,u,t,T,true);offerPanel(o,u,t,T,false)
    u.bevel(22,394,620,185,"2B4550",.98,2)
    u.label(30,398,604,28,L("可用的多余收藏 · 点击添加／点击自己的报价移除","Available extras • click to add / click your offer to remove"),"E8C98B",u.fonts and u.fonts.sm)
    local rows={}
    for _,e in ipairs(getCatalog()) do
        local avail=T.available(o,e.id)
        if type(avail)=="number" and avail>0 then rows[#rows+1]={e=e,avail=avail} end
    end
    table.sort(rows,function(a,b)if a.e.rarity~=b.e.rarity then return a.e.rarity>b.e.rarity end return a.e.id<b.e.id end)
    local pages=max(1,ceil(#rows/8));s.tradePage=max(1,min(pages,s.tradePage or 1))
    for i=1,8 do
        local row=rows[(s.tradePage-1)*8+i]
        if row then
            local e=row.e;local id=e.id
            local x=28+(i-1)%4*152;local y=430+floor((i-1)/4)*46
            u.bevel(x,y,148,42,backgrounds[e.rarity] or backgrounds[1],t.canEdit and 1 or .55,3)
            imageFit(u,e,x+3,y+4,34,34,"FFFFFF",1,5)
            u.label(x+38,y,105,16,short(gameName(e.game,L),98),R[e.rarity] or R[1],u.fonts and u.fonts.sm)
            u.label(x+38,y+14,105,14,(e.kind=="piece" and L("组件","Piece") or L("桌板","Board")).." #"..id,R[e.rarity] or R[1],u.fonts and u.fonts.sm)
            u.label(x+38,y+27,105,14,L("可用 ","Available ")..row.avail,"DDE5E3",u.fonts and u.fonts.sm)
            if t.canEdit then
                local glow=u.rect(x,y,148,42,"FFFFFF",0,6)
                u.area(x,y,148,42,function()T.add(o,id,1);dirty(o)end,glow,.14)
            end
        end
    end
    if #rows==0 then u.label(31,445,602,62,L("没有其他多余收藏品，或已全部放入报价。","No remaining extra copies to add."),"ADBDC3") end
    u.button(29,529,62,27,"<",s.tradePage>1 and function()s.tradePage=s.tradePage-1;dirty(o)end or nil)
    u.label(94,529,476,27,s.tradePage.." / "..pages.." · "..#rows..L(" 种可用"," types available"),"E8C98B",u.fonts and u.fonts.sm)
    u.button(573,529,62,27,">",s.tradePage<pages and function()s.tradePage=s.tradePage+1;dirty(o)end or nil)
    local stage=t.stage
    local notice
    if stage=="waiting" then notice=L("交换状态待确认，请与同伴重新组队；不要重复交易。","Trade unresolved. Rejoin peer; do not repeat the trade.")
    elseif stage=="preparing" or stage=="committing" then notice=L("正在核对库存并确认双方报价……","Checking inventories and confirming both offers…")
    elseif t.myConfirmed then notice=L("已确认；任一报价改变将使双方取消确认。","Ready; any offer change clears both confirmations.")
    elseif t.reason then notice=reasonText(t.reason,L)
    else notice=L("请核对双方具体物品及数量，再确认交换。","Review both offers and quantities before confirming.") end
    u.label(29,558,606,20,notice,t.locked and "F5CD89" or "ADBDC3",u.fonts and u.fonts.sm)
    u.button(22,604,186,38,L("取消交换","Cancel exchange"),t.canCancel and function() T.cancel(o);dirty(o) end or nil)
    u.label(212,604,207,38,short(t.peer or "",195),"E8C98B",u.fonts and u.fonts.sm)
    u.button(425,604,217,38,t.myConfirmed and L("已确认 · 等待对方","Ready · Waiting") or L("确认当前交换","Confirm exchange"),
        t.canConfirm and not t.myConfirmed and function() T.confirm(o);dirty(o) end or nil,true)
end
local function tradeDialog(o,u,s,T,t)
    local L=u.L
    local stage=t.stage
    u.bevel(22,155,620,433,"233948",.96,2)
    u.image(269,185,126,126,"crest","DAB477",1,5)
    local titles={outgoing={L("等待对方确认","Waiting for acceptance"),"E8C98B"},incoming={L("有队友邀请你交换收藏品","Incoming collectible exchange"),"E8C98B"},
        done={L("收藏品交换完成","Collectible exchange complete"),"8EE2CB"},cancelled={L("交换未完成","Exchange not completed"),"F3A58F"}}
    local p=titles[stage] or {L("等待交换","Waiting"),"E8C98B"}
    u.label(34,323,596,42,p[1],p[2],u.fonts and u.fonts.head)
    u.label(34,372,596,36,t.peer and short(t.peer,540) or "","F6F2E8",u.fonts and u.fonts.bold)
    local detail
    if stage=="incoming" then detail=L("接受仅用于打开交换窗口；还需要双方核对和确认。","Accept only opens the exchange window; both sides still review and confirm.")
    elseif stage=="done" then detail=L("交换结果已提交到本地收藏图鉴。请打开图鉴核实。","Result recorded in your local collection. Open the book to verify.")
    elseif stage=="cancelled" then detail=reasonText(t.reason,L)
    else detail=L("目标收到邀请后会自行接受或拒绝。","Your group member can accept or decline this invitation.") end
    u.label(46,416,572,97,detail,"ADBDC3")
    if stage=="incoming" then
        u.button(36,604,286,38,L("拒绝","Decline"),function()T.decline(o);dirty(o)end)
        u.button(342,604,286,38,L("接受交换邀请","Accept invitation"),function()T.accept(o);dirty(o)end,true)
    elseif stage=="outgoing" then
        u.button(201,604,262,38,L("取消邀请","Cancel invite"),t.canCancel and function()T.cancel(o);dirty(o)end or nil)
    else
        u.button(36,604,286,38,L("返回图鉴","Collection book"),function()T.dismiss(o);o.view="collection";dirty(o)end)
        u.button(342,604,286,38,L("返回交换","Back to exchange"),function()T.dismiss(o);dirty(o)end,true)
    end
end
local function trade(o,u,s)
    local T=C.CollectionTrade
    if not (T and T.state) then
        u.label(28,240,608,90,u.L("交换尚未可用，请检查插件版本。","Exchange unavailable; check add-on version."),"ADBDC3")
        return
    end
    local t=T.state(o) or {stage="idle"}
    if t.stage=="idle" then tradeIdle(o,u,s,T)
    elseif t.stage=="negotiating" or t.stage=="preparing" or t.stage=="committing" or t.stage=="waiting" then tradeNegotiation(o,u,s,T,t)
    else tradeDialog(o,u,s,T,t) end
end
function U.draw(o,u,lang)
    if not o or not u then return end
    local E=C.Collection
    if not E then
        u.label(22,240,620,70,u.L("收藏模块未加载。","Collection module not loaded."),"F3A58F")
        return
    end
    if E.init then E.init(o) end
    local s=state(o)
    header(o,u)
    if o.view=="collectionDraw" then drawChest(o,u,s)
    elseif o.view=="collectionTrade" then trade(o,u,s)
    elseif o.view=="collectionInspect" then inspectItem(o,u,s)
    else collection(o,u,s) end
end
