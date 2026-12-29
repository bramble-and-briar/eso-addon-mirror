-- Immutable local cosmetics catalog. IDs are stable across versions; do not reuse.
-- All art is original to CZ Mini Games. Cosmetics never alter synchronized game rules.
local C=CZMiniGames
local games={
 {"gomoku","五子棋","Gomoku","v_bstone","v_wood"},
 {"chess","国际象棋","Chess","v_w6","v_tile"},
 {"tictactoe","井字棋","Tic-tac-toe","v_cross","v_tile"},
 {"reversi","黑白棋","Reversi","v_wstone","v_tile"},
 {"rps","石头剪刀布","Rock Paper Scissors","v_hand1","genericboard"},
 {"connect4","四子棋","Connect Four","v_wstone","v_well"},
 {"battleship","海战棋","Sea Battle","v_ship","v_tile"},
 {"poker","斗地主","Playing Cards","ddz_card1","ddz_felt"},
 {"uno","彩色接龙牌","Color Cards","uno_face_c1_r00","uno_table"},
 {"werewolf","狼人杀","Werewolf","genericpiece","v_well"},
 {"drawguess","你画我猜","Draw & Guess","genericpiece","ddz_felt"},
 {"mahjong","麻将","Mahjong","mj_face01","mj_table"},
 {"xiangqi","中国象棋","Xiangqi","v_wstone","v_wood"},
 {"linkmatch","连连看","Link Match","genericpiece","genericboard"},
 {"minesweeper","扫雷","Minesweeper","genericpiece","genericboard"},
 {"puzzle2048","2048","2048","genericpiece","genericboard"},
}
local themes={
 {"月银","Moon Silver","D4DBE0"},
 {"翡翠","Jade Grove","5BDF9C"},
 {"苍蓝","Sapphire Tide","64B5FF"},
 {"紫晶","Amethyst Star","C48BF9"},
 {"日耀","Solar Crown","FFD26F"},
}
C.CollectionCatalog={}
C.CollectionSkin={}
local S=C.CollectionSkin
S.games=games
S.themes=themes
local byId={}
local function file(rank,asset) return "collect_"..rank.."_"..asset end
for i,g in ipairs(games) do
 for k=1,2 do
  local kind=k==1 and "piece" or "table"
  for rarity,theme in ipairs(themes) do
   local id=(i-1)*10+(k-1)*5+rarity
   local suffix=k==1 and {"棋子 / 组件","Pieces"} or {"桌面","Table"}
   local item={id=id,index=id,game=g[1],kind=kind,rarity=rarity,
    name={g[2].." · "..theme[1].." "..suffix[1],g[3].." · "..theme[2].." "..suffix[2]},
    preview=file(rarity,g[k==1 and 4 or 5])..".dds",color=theme[3]}
   C.CollectionCatalog[id]=item;byId[id]=item
  end
 end
end
function S.item(o,game,kind)
 if not o or not C.Collection or not C.Collection.equipped then return nil end
 local id=C.Collection.equipped(o,game,kind)
 local r=byId[id]
 return r and r.game==game and r.kind==kind and r or nil
end
function S.texture(o,game,kind,asset)
 local r=S.item(o,game,kind)
 if r then return file(r.rarity,asset) end
 return asset
end
function S.game(o)
 if not o then return nil end
 if o.view and o.view~="replay" then return nil end
 if o.phase=="ddz" then return "poker" end
 if o.phase=="party" then return o.party and o.party.s and o.party.key end
 if o.phase=="play" or o.phase=="result" or o.view=="replay" then
  return games[o.game] and games[o.game][1]
 end
end
-- Only known gameplay assets are eligible. Never recolor menus, icons, rarity
-- frames, hit markers, status highlights, artwork previews, or player ink.
local boardGames={gomoku=true,chess=true,tictactoe=true,reversi=true,connect4=true,battleship=true,xiangqi=true}
function S.resolve(o,asset)
 local game=S.game(o)
 if not game or asset:sub(1,8)=="collect_" then return asset end
 local kind
 if game=="poker" and asset:match("^ddz_") then kind=asset=="ddz_felt" and "table" or "piece"
 elseif game=="uno" and asset:match("^uno_") and asset~="uno_glow" then kind=asset=="uno_table" and "table" or "piece"
 elseif game=="mahjong" and asset:match("^mj_") and not asset:match("^mj_wind") then kind=asset=="mj_table" and "table" or "piece"
 elseif game=="drawguess" and asset=="ddz_felt" then kind="table"
 elseif game=="werewolf" and asset=="v_well" then kind="table"
 elseif boardGames[game] then
  if asset=="v_wood" or asset=="v_tile" or asset=="v_well" then kind="table"
  elseif asset=="v_bstone" or asset=="v_wstone" or asset=="v_ship" or asset=="v_cross" or asset=="v_circle" or asset:match("^v_[bw][1-6]$") then kind="piece" end
 elseif game=="rps" and asset:match("^v_hand[1-3]$") then kind="piece"
 end
 return kind and S.texture(o,game,kind,asset) or asset
end
-- For procedural backgrounds or tiles, preserve classic rendering exactly if
-- no equipped cosmetic. The image control has identical geometry to the base.
function S.procedural(o,u,game,kind,x,y,w,h,col,a,z,fallback,material)
 local item=S.item(o,game,kind)
 if item and u.image then
  return u.image(x,y,w,h,file(item.rarity,material or (kind=="piece" and "genericpiece" or "genericboard")),col,a,z)
 end
 return fallback(x,y,w,h,col,a,z)
end
