-- Web: the game's way to a web page. The game asks the player whether to open it in the console's browser.
--
--   Web.Open(url) -> asked   true where the game took the request. RequestOpenUnsafeURL is protected on some
--                            builds and not on others: where IsProtectedFunction says it is, it is called
--                            through CallSecureProtected; else, or where that was refused, plainly. False
--                            where the game has no such function or refused both ways
local GM = GuildMarket

local Web = {}

local REQUEST = "RequestOpenUnsafeURL"

function Web.Open(url)
  local request = rawget(_G, REQUEST)
  if type(request) ~= "function" then
    return false
  end
  local isProtected = rawget(_G, "IsProtectedFunction")
  local known, protected = pcall(isProtected, REQUEST)
  if known and protected == true then
    local called, done = pcall(CallSecureProtected, REQUEST, url)
    if called and done == true then
      return true
    end
  end
  return (pcall(request, url))
end

GM.Web = Web
