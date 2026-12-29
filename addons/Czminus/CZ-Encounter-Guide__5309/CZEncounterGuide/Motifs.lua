-- Permanent crafting-motif series by activity. These numbers are motif book numbers,
-- not style IDs or item IDs. Resolve actual chapter items via the documented LCK API.
-- Sources: https://eso-hub.com/en/styles ; https://tianlein.de/en/eso/guide/style
-- https://eso.code65536.com/addons/libcharacterknowledge/#motifs
local A=CZEncounterGuide
local fixed={}
local function add(key,num,en,zh,kind)
    fixed[key]=fixed[key] or {}
    table.insert(fixed[key],{number=num,name={en,zh},kind=kind or "final"})
end
add("cos",44,"Silken Ring","丝绸之环")
add("rom",45,"Mazzatun","马扎顿")
add("brf",54,"Bloodforge","血铸")
add("fh",55,"Dreadhorn","恐角")
add("fl",58,"Fang Lair","獠牙巢穴")
add("scp",59,"Scalecaller","唤鳞者")
add("mos",65,"Huntsman","猎人")
add("mhk",66,"Silver Dawn","银色黎明")
add("fr",71,"Coldsnap","寒潮")
add("dom",72,"Meridian","美瑞蒂亚")
add("lom",77,"Stags of Z'en","禅之鹿")
add("mgf",78,"Moongrave Fane","月幕古庙")
add("ice",82,"Icereach Coven","冰境女巫团")
add("ug",83,"Pyre Watch","火葬守卫")
add("ct",90,"Thorn Legion","荆棘军团")
add("sg",91,"Hazardous Alchemy","危险炼金术")
add("cauldron",99,"Waking Flame","觉醒之焰")
add("bdv",100,"True-Sworn","真誓")
add("tdc",105,"Crimson Oath","猩红誓言")
add("rp",106,"Silver Rose","银玫瑰")
add("sr",110,"Dreadsails","恐帆")
add("ci",111,"Ascendant Order","升腾教团")
add("ed",115,"Y'ffre's Will","伊弗之意")
add("gd",116,"Drowned Mariner","溺亡水手")
add("bs",119,"Blessed Inheritor","受祝继承者")
add("sh",120,"Scribes of Mora","莫拉的书记员")
add("op",124,"Recollection","追忆")
add("bv",125,"Blind Path Cultist","盲途邪教徒")
add("er",130,"Exile's Revenge","流亡者的复仇")
add("ls",131,"Militant Monk","武僧")
add("bgf",135,"Black Soul Gem","黑色灵魂石")
add("nc",136,"Voskrona Guardian","沃斯克罗纳守卫")
for _,k in ipairs({"aa","hrc","so"}) do add(k,41,"Celestial","天界", "weekly") end
add("mol",35,"Dro-m'Athra","德罗玛斯拉","weekly")
add("ss",75,"Sunspire","太阳尖塔","weekly")
add("hof",79,"Refabricated","再制造","weekly")
add("ka",86,"Sea Giant","海巨人","weekly")
add("cr",67,"Welkynar","维尔基纳","fragment")
add("rg",102,"Sul-Xan","苏尔赞","weekly")
add("dsr",112,"Syrabanic Marine","赛拉班海军","weekly")
add("se",121,"Clan Dreamcarver","梦刻氏族","weekly")
add("lc",128,"Lucent Sentinel","卢晶哨兵","weekly")
add("oc",133,"Coldharbour Dominator","冷港支配者","oc")
add("brp",69,"Honor Guard","荣誉守卫","final")
A.permanentMotifs=fixed

local function localName(A,en,zh) return A.language=="zh" and zh or en end
function A:MotifDropText(kind)
    if kind=="weekly" then return localName(self,"Trial weekly quest reward coffer; not a direct boss-page drop.","试炼周常任务奖励箱，而非直接首领书页掉落。")
    elseif kind=="oc" then return localName(self,"Ossein Cage trial reward coffers; published accounts differ on the exact reward container, verify current game text.","骨笼试炼奖励箱；公开资料对具体奖励箱说法不一致，请以当前游戏内说明为准。")
    elseif kind=="fragment" then return localName(self,"Collect motif fragments and the binding earned through Cloudrest rewards, then combine; the finished pages are market items.","云栖城奖励的图纸碎片与装订材料组合获得，完整章节可查市场价格。")
    else return localName(self,"Final encounter reward; chance varies by difficulty and current drop availability.","最终遭遇奖励；掉落概率受难度及当前掉落开放状态影响。") end
end
function A:MotifIndex()
    if self.motifIndex then return self.motifIndex end
    local L=LibCharacterKnowledge
    if not L or type(L.GetMotifStyles)~="function" or type(L.GetMotifItemsFromStyle)~="function" then return nil end
    -- LCK is optional and can be uninitialized or incompatible. Isolate only
    -- its third-party calls so the guide stays usable even if the library throws.
    local ok,styles=pcall(L.GetMotifStyles)
    if not ok or type(styles)~="table" then return nil end
    local index={}
    for _,style in ipairs(styles) do
        if type(style)=="number" and style==math.floor(style) and style>0 then
            local yes,items=pcall(L.GetMotifItemsFromStyle,style)
            if yes and type(items)=="table" and type(items.number)=="number" and not items.crown then
                index[items.number]={style=style,chapters=type(items.chapters)=="table" and items.chapters or {}}
            end
        end
    end
    -- If the library did not yet initialize, retry later.
    if next(index) then self.motifIndex=index end
    return index
end
function A:MotifLink(itemId)
    if type(itemId)~="number" or itemId~=math.floor(itemId) or itemId<=0 then return nil end
    local link="|H1:item:"..itemId..":5:1:0:0:0:0:0:0:0:0:0:0:0:0:0:0:0:0:0:0|h|h"
    local id=GetItemLinkItemId(link)
    if id~=itemId then return nil end
    local name=self:Clean(GetItemLinkName(link))
    if name~="" and name~="NAME IS MISSING" then return link,name end
end
function A:GetPermanentMotifPrices(v)
    local groups={}
    local index=self:MotifIndex()
    for _,def in ipairs(fixed[v.key] or {}) do
        local group={def=def,name=self:T(def.name),rows={}}
        local data=index and index[def.number]
        if data then
            local n=self:Clean(GetItemStyleName(data.style))
            if n~="" and n~="NAME IS MISSING" then group.name=n end
            local seen={}
            -- Only permanent chapter IDs; exclude book variants because not all are
            -- tradable in-game drops (some are Crown-only or bound).
            for _,id in pairs(data.chapters) do
                if not seen[id] then
                    local link,name=self:MotifLink(id)
                    if link then
                        seen[id]=true
                        local price,count=self:TTCPrice(link)
                        group.rows[#group.rows+1]={name=name,link=link,price=price,count=count}
                    end
                end
            end
            table.sort(group.rows,function(a,b)
                if (a.price or 0)~=(b.price or 0) then return (a.price or 0)>(b.price or 0) end
                return a.name<b.name
            end)
        end
        groups[#groups+1]=group
    end
    return groups,index~=nil
end
