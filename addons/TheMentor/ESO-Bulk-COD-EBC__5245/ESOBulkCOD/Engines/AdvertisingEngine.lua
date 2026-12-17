local EBC=ESOBulkCOD
local A={}; EBC.Advertising=A
-- Local conservative byte budget, not a verified server character limit.
A.maxBytes=240
local function plain(s)
 return tostring(s or ''):gsub('[%c|]',' '):gsub('%s+',' '):match('^%s*(.-)%s*$')
end
local function gold(n) return EBC.Text.Number(n,0)..'g' end
local function itemText(i,useLinks)
 local name=plain(EBC.Text.ItemName(i.name))
 if name=='' then return nil end
 -- Accept only native item-link shape, never arbitrary saved markup or chat commands.
 local link=i.link
 if useLinks and type(link)=='string' and not link:find('%c') and link:match('^|H[01]:item:[%d:]+|h[^|]*|h$') then name=link end
 return tostring(i.quantity)..'x '..name
end
function A.Generate(id,revision,style,useLinks,postageMode)
 if not EBC.initialized then return nil,'NOT_INITIALIZED' end
 if style~='SHORT' and style~='DETAILED' and style~='DISCOUNT' then return nil,'INVALID_AD_STYLE' end
 if type(useLinks)~='boolean' then return nil,'INVALID_LINK_OPTION' end
 if postageMode~='SELLER_PAYS' and postageMode~='BUYER_COVERS' then return nil,'INVALID_POSTAGE_MODE' end
 local p,e=EBC.Packages.Revalidate(id,revision,false); if not p then return nil,e end
 local v=p.valuation; if not v.ready then return nil,'MISSING_PRICE' end
 local title=plain(p.name); if title=='' then return nil,'INVALID_PACKAGE_NAME' end
 local tail=' | Full pack '..gold(v.proposedPrice)..(postageMode=='BUYER_COVERS' and ' + postage' or '')..' | COD. Whisper me.'
 local prefix='WTS '..title
 if style=='SHORT' then
  local msg=prefix..' | '..v.stackCount..' stacks, '..v.quantity..' items'..tail
  if #msg>A.maxBytes then return nil,'AD_TOO_LONG' end
  return {msg}
 end
 if style=='DISCOUNT' then
  if not v.marketValue or v.marketValue<=v.proposedPrice then return nil,'NO_VERIFIED_REFERENCE_DISCOUNT' end
  -- Round down so the advertised discount is never overstated.
  local pct=math.floor((1-v.proposedPrice/v.marketValue)*100)
  if pct<1 then return nil,'NO_VERIFIED_REFERENCE_DISCOUNT' end
  local msg=prefix..' | TTC snapshot '..gold(math.floor(v.marketValue+0.5))..' | '..pct..'% below reference'..tail
  if #msg>A.maxBytes then return nil,'AD_TOO_LONG' end
  return {msg}
 end
 -- Each line explicitly refers to the same full pack, never to an independent sale.
 local chunks,part={},''
 local budget=A.maxBytes-#prefix-#tail-20 -- room for separators and part numbers
 if budget<8 then return nil,'AD_TOO_LONG' end
 for _,q in ipairs(v.rows) do
  local s=itemText(q.item,useLinks)
  if not s then return nil,'INVALID_ITEM_NAME' end
  if #s>budget then s=itemText(q.item,false) end
  if not s or #s>budget then return nil,'ITEM_TEXT_TOO_LONG' end
  if part~='' and #part+#s+2>budget then chunks[#chunks+1]=part; part='' end
  part=part..(part~='' and ', ' or '')..s
 end
 if part~='' then chunks[#chunks+1]=part end
 local out={}
 for i,s in ipairs(chunks) do
  local msg=prefix..' ['..i..'/'..#chunks..'] '..s..tail
  if #msg>A.maxBytes then return nil,'AD_TOO_LONG' end
  out[#out+1]=msg
 end
 return out
end
-- Only prepares text for the player to review; no SendChatMessage, Enter or timer.
function A.FillZone(id,revision,style,useLinks,postageMode,index,expected)
 local list,e=A.Generate(id,revision,style,useLinks,postageMode); if not list then return nil,e end
 if type(index)~='number' or index~=math.floor(index) or list[index]~=expected or type(expected)~='string' then return nil,'AD_CHANGED' end
 if type(StartChatInput)~='function' or CHAT_CHANNEL_ZONE==nil then return nil,'CHAT_UNAVAILABLE' end
 local ok=pcall(StartChatInput,list[index],CHAT_CHANNEL_ZONE)
 if not ok then return nil,'CHAT_INPUT_FAILED' end
 return true
end
