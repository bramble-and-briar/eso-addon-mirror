-- base64url and URL encoding. The game has neither built in.
local VBR = VixenBugReport
local floor = math.floor

local B64 = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_"
function VBR.Base64Url(s)
    local out = {}
    for i = 1, #s, 3 do
        local a, b, c = s:byte(i, i + 2)
        local v = a * 65536 + (b or 0) * 256 + (c or 0)
        for k = 1, (c and 4) or (b and 3) or 2 do
            local n = floor(v / 64 ^ (4 - k)) % 64
            out[#out + 1] = B64:sub(n + 1, n + 1)
        end
    end
    return table.concat(out)
end

function VBR.UrlEncode(s)
    return (s:gsub("[^%w%-_%.~]", function(c) return ("%%%02X"):format(c:byte()) end))
end
