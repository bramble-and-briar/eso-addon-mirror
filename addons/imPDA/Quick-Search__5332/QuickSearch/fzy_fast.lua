local SCORE_GAP_LEADING     = -0.005
local SCORE_GAP_TRAILING    = -0.005
-- local SCORE_GAP_INNER       = -0.01
local SCORE_GAP_INNER       = -0.2
local SCORE_MATCH_CONSECUTIVE = 1.0
local SCORE_MATCH_SLASH       = 0.9
local SCORE_MATCH_WORD        = 0.8
local SCORE_MATCH_DOT         = 0.6
local SCORE_MAX = math.huge
local SCORE_MIN = -math.huge
local MATCH_MAX_LENGTH = 1024

local byte  = string.byte
local find  = string.find
local lower = string.lower

local fzy = {}

-- Reusable scratch buffers (module-level; grown on demand, never re-allocated)
local _nbytes, _hbytes, _bonus = {}, {}, {}
local _D, _M = {}, {}

local function ensure_rows(n)
    for i = 1, n do
        if not _D[i] then _D[i] = {} end
        if not _M[i] then _M[i] = {} end
    end
end

-- match_bonus from lowercased bytes (punctuation unaffected by lower(), so safe)
local function fill_bonus(hb, m)
    local b = _bonus
    local last = 47 -- '/'
    for i = 1, m do
        local x
        if last == 47 or last == 92 then                   x = SCORE_MATCH_SLASH
        elseif last == 45 or last == 95 or last == 32 then x = SCORE_MATCH_WORD
        elseif last == 46 then                             x = SCORE_MATCH_DOT
        else                                               x = 0 end
        b[i] = x
        last = hb[i]
    end
end

-- Banded DP: row i only needs j in [i, m-n+i].
-- Values outside that band can never influence M[n][m], so we skip them.
local function compute_score(nb, n, hb, m, bonus, D, Mm)
    local upper_base = m - n
    for i = 1, n do
        local Di, Mi = D[i], Mm[i]
        local prev = SCORE_MIN
        local gap    = (i == n) and SCORE_GAP_TRAILING or SCORE_GAP_INNER
        local nc     = nb[i]
        local j0     = i
        local j1     = upper_base + i
        if i == 1 then
            for j = j0, j1 do
                if nc == hb[j] then
                    local s = (j - 1) * SCORE_GAP_LEADING + bonus[j]
                    Di[j] = s
                    local ps = prev + gap
                    if s > ps then prev = s else prev = ps end
                    Mi[j] = prev
                else
                    Di[j] = SCORE_MIN
                    prev = prev + gap
                    Mi[j] = prev
                end
            end
        else
            local Dp, Mp = D[i-1], Mm[i-1]
            for j = j0, j1 do
                if nc == hb[j] then
                    local a = Mp[j-1] + bonus[j]
                    local b = Dp[j-1] + SCORE_MATCH_CONSECUTIVE
                    local s = a > b and a or b
                    Di[j] = s
                    local ps = prev + gap
                    if s > ps then prev = s else prev = ps end
                    Mi[j] = prev
                else
                    Di[j] = SCORE_MIN
                    prev = prev + gap
                    Mi[j] = prev
                end
            end
        end
    end
    return Mm[n][m]
end

-- Fast subsequence test using precomputed 1-char needle pieces (C string.find).
local function has_match_pre(nchars, n, h)
    local j = 1
    for i = 1, n do
        j = find(h, nchars[i], j, true)
        if not j then return false end
        j = j + 1
    end
    return true
end

-- ============================================================
-- Public API
-- ============================================================

-- Score a single (already-lowercased) pair. Reuses buffers.
function fzy.score_lower(needle_lower, haystack_lower)
    local n, m = #needle_lower, #haystack_lower
    if n == 0 or m == 0 or m > MATCH_MAX_LENGTH or n > m then return SCORE_MIN end
    if n == m then return SCORE_MAX end                     -- matches original behaviour
    local nb, hb = _nbytes, _hbytes
    for i = 1, n do nb[i] = byte(needle_lower, i) end
    for j = 1, m do hb[j] = byte(haystack_lower, j) end
    fill_bonus(hb, m)
    ensure_rows(n)
    return compute_score(nb, n, hb, m, _bonus, _D, _M)
end

-- Score-only batch filter. Returns { {idx, score}, ... }. No positions table.
-- haystacks_lower: array of strings already passed through string.lower() ONCE.
function fzy.filter_lower(needle_lower, haystacks_lower)
    local out, oi = {}, 0
    local n, count = #needle_lower, #haystacks_lower
    if n == 0 then
        for i = 1, count do out[i] = {i, SCORE_MIN} end
        return out
    end

    local nchars = {}
    local nb = _nbytes
    for i = 1, n do
        local c = needle_lower:sub(i, i)
        nchars[i] = c
        nb[i] = byte(c)
    end
    ensure_rows(n)

    local hb, bonus, D, Mm = _hbytes, _bonus, _D, _M

    for idx = 1, count do
        local h = haystacks_lower[idx]
        local m = #h
        if n <= m and m <= MATCH_MAX_LENGTH and has_match_pre(nchars, n, h) then
            local s
            if n == m then
                s = SCORE_MAX
            else
                for k = 1, m do hb[k] = byte(h, k) end
                fill_bonus(hb, m)
                s = compute_score(nb, n, hb, m, bonus, D, Mm)
            end
            oi = oi + 1
            out[oi] = {idx, nil, s}
        end
    end
    return out
end

-- Backtrack through the reused D/M tables (only for survivors you actually need).
local function backtrack(n, m, D, Mm)
    local positions, match_required = {}, false
    local base = m - n
    local j = m
    for i = n, 1, -1 do
        local hi = base + i                        -- last column that can still complete the match
        if j > hi then j = hi end             -- skip stale out-of-band cells
        while j >= i do
            local dij = D[i][j]
            if dij ~= SCORE_MIN and (match_required or dij == Mm[i][j]) then
                if i > 1 and j > 1 then
                    match_required = (Mm[i][j] == D[i-1][j-1] + SCORE_MATCH_CONSECUTIVE)
                else
                    match_required = false
                end
                positions[i] = j
                j = j - 1
                break
            else
                j = j - 1
            end
        end
    end
    return positions
end

-- Same as filter_lower, but also returns positions (for highlighting).
-- Returns { {idx, positions, score}, ... }
function fzy.filter_lower_pos(needle_lower, haystacks_lower)
    local out, oi = {}, 0
    local n, count = #needle_lower, #haystacks_lower
    local nchars = {}
    local nb = _nbytes
    for i = 1, n do
        local c = needle_lower:sub(i, i)
        nchars[i] = c; nb[i] = byte(c)
    end
    ensure_rows(n)
    local hb, bonus, D, Mm = _hbytes, _bonus, _D, _M

    for idx = 1, count do
        local h = haystacks_lower[idx]
        local m = #h
        if n <= m and m <= MATCH_MAX_LENGTH and has_match_pre(nchars, n, h) then
            local positions, s
            if n == m then
                positions = {}
                for i = 1, n do positions[i] = i end
                s = SCORE_MAX
            else
                for k = 1, m do hb[k] = byte(h, k) end
                fill_bonus(hb, m)
                s = compute_score(nb, n, hb, m, bonus, D, Mm)
                positions = backtrack(n, m, D, Mm)
            end
            oi = oi + 1
            out[oi] = {idx, positions, s}
        end
    end
    return out
end

GLOBAL_FZY = fzy
