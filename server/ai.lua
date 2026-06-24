-- Thinking delay and scheduling live in sessions.lua (maybeAITurn); this file only computes a move.

local Chess <const> = _G.ChessCore.Chess
local MoveGen <const> = _G.ChessCore.MoveGen
local Rules <const> = _G.ChessCore.Rules

local AI <const> = {}

local VALUE <const> = {
    [1] = 100,
    [2] = 500,
    [3] = 320,
    [4] = 330,
    [5] = 900,
    [6] = 20000,  -- king (never actually captured; large so it dominates trades)
}

-- Piece-square tables (Tomasz Michniewski's Simplified Evaluation Function).
-- One white-oriented table per piece type, written rank 8 first.
-- PST lookup: white uses (8-rank)*8+file, black mirrors to (rank-1)*8+file.

local PST <const> = {}

PST[1] = {  -- pawn
      0,  0,  0,  0,  0,  0,  0,  0,
    50, 50, 50, 50, 50, 50, 50, 50,
    10, 10, 20, 30, 30, 20, 10, 10,
     5,  5, 10, 25, 25, 10,  5,  5,
     0,  0,  0, 20, 20,  0,  0,  0,
     5, -5,-10,  0,  0,-10, -5,  5,
     5, 10, 10,-20,-20, 10, 10,  5,
     0,  0,  0,  0,  0,  0,  0,  0,
}

PST[2] = {  -- rook
     0,  0,  0,  0,  0,  0,  0,  0,
     5, 10, 10, 10, 10, 10, 10,  5,
    -5,  0,  0,  0,  0,  0,  0, -5,
    -5,  0,  0,  0,  0,  0,  0, -5,
    -5,  0,  0,  0,  0,  0,  0, -5,
    -5,  0,  0,  0,  0,  0,  0, -5,
    -5,  0,  0,  0,  0,  0,  0, -5,
     0,  0,  0,  5,  5,  0,  0,  0,
}

PST[3] = {  -- knight
    -50,-40,-30,-30,-30,-30,-40,-50,
    -40,-20,  0,  0,  0,  0,-20,-40,
    -30,  0, 10, 15, 15, 10,  0,-30,
    -30,  5, 15, 20, 20, 15,  5,-30,
    -30,  0, 15, 20, 20, 15,  0,-30,
    -30,  5, 10, 15, 15, 10,  5,-30,
    -40,-20,  0,  5,  5,  0,-20,-40,
    -50,-40,-30,-30,-30,-30,-40,-50,
}

PST[4] = {  -- bishop
    -20,-10,-10,-10,-10,-10,-10,-20,
    -10,  0,  0,  0,  0,  0,  0,-10,
    -10,  0,  5, 10, 10,  5,  0,-10,
    -10,  5,  5, 10, 10,  5,  5,-10,
    -10,  0, 10, 10, 10, 10,  0,-10,
    -10, 10, 10, 10, 10, 10, 10,-10,
    -10,  5,  0,  0,  0,  0,  5,-10,
    -20,-10,-10,-10,-10,-10,-10,-20,
}

PST[5] = {  -- queen
    -20,-10,-10, -5, -5,-10,-10,-20,
    -10,  0,  0,  0,  0,  0,  0,-10,
    -10,  0,  5,  5,  5,  5,  0,-10,
     -5,  0,  5,  5,  5,  5,  0, -5,
      0,  0,  5,  5,  5,  5,  0, -5,
    -10,  5,  5,  5,  5,  5,  0,-10,
    -10,  0,  5,  0,  0,  0,  0,-10,
    -20,-10,-10, -5, -5,-10,-10,-20,
}

PST[6] = {  -- king (midgame: hide in a corner, stay off the centre)
    -30,-40,-40,-50,-50,-40,-40,-30,
    -30,-40,-40,-50,-50,-40,-40,-30,
    -30,-40,-40,-50,-50,-40,-40,-30,
    -30,-40,-40,-50,-50,-40,-40,-30,
    -20,-30,-30,-40,-40,-30,-30,-20,
    -10,-20,-20,-20,-20,-20,-20,-10,
     20, 20,  0,  0,  0,  0, 20, 20,
     20, 30, 10,  0,  0, 10, 30, 20,
}

local floor <const> = math.floor

local function pstValue(t, c, idx)
    local file = (idx - 1) % 8 + 1
    local rank = floor((idx - 1) / 8) + 1
    local tbl = PST[t]
    if c == 'w' then
        return tbl[(8 - rank) * 8 + file]
    else
        return tbl[(rank - 1) * 8 + file]
    end
end

function AI.evaluate(state)
    local squares = state.squares
    local score = 0
    for i = 1, 64 do
        local p = squares[i]
        if p then
            local v = VALUE[p.t] + pstValue(p.t, p.c, i)
            if p.c == 'w' then
                score = score + v
            else
                score = score - v
            end
        end
    end
    if state.turn == 'b' then
        return -score
    end
    return score
end

-- MATE is scored as MATE-ply so shorter mates score higher.
-- NODE_CAP is a safety net against pathological positions; never triggered in practice at depth<=4.
local MATE <const> = 1000000
local INF <const> = MATE + 1
local NODE_CAP <const> = 200000

-- Every YIELD_EVERY nodes the search calls yieldFn() for cooperative scheduling.
local YIELD_EVERY <const> = 2000

local nodes = 0  -- reset at the start of every AI.bestMove call

local function moveOrderKey(state, mv)
    local key = 0
    local squares = state.squares
    local victim = squares[mv.to]
    if victim then
        key = 100000 + VALUE[victim.t] * 16 - VALUE[squares[mv.from].t]
    elseif mv.flag == 'ep' then
        key = 100000 + VALUE[1] * 16 - VALUE[1]
    end
    if mv.promo then
        key = key + VALUE[mv.promo]
    end
    return key
end

local function orderMoves(state, moves)
    local wrapped = {}
    for i = 1, #moves do
        wrapped[i] = { move = moves[i], ord = moveOrderKey(state, moves[i]) }
    end
    table.sort(wrapped, function(a, b) return a.ord > b.ord end)
    for i = 1, #wrapped do
        moves[i] = wrapped[i].move
    end
end

local function negamax(state, depth, ply, alpha, beta, yieldFn)
    nodes = nodes + 1

    if nodes % YIELD_EVERY == 0 then
        yieldFn()
    end

    if depth <= 0 or nodes > NODE_CAP then
        return AI.evaluate(state)
    end

    local moves = MoveGen.legal(state)
    if #moves == 0 then
        if Rules.inCheck(state, state.turn) then
            return -(MATE - ply)
        end
        return 0
    end

    orderMoves(state, moves)

    local best = -INF
    for _, mv in ipairs(moves) do
        local child = MoveGen.apply(state, mv)
        local score = -negamax(child, depth - 1, ply + 1, -beta, -alpha, yieldFn)
        if score > best then best = score end
        if best > alpha then alpha = best end
        if alpha >= beta then break end  -- fail-high: this node is refuted, prune
    end
    return best
end

function AI.bestMove(state, level, yieldFn)
    yieldFn = yieldFn or function() end

    local moves = MoveGen.legal(state)
    if #moves == 0 then return nil end

    local depth = (level and level.depth)   or 3
    local blunder = (level and level.blunder) or 0

    nodes = 0
    orderMoves(state, moves)

    local scored = {}
    for _, mv in ipairs(moves) do
        local child = MoveGen.apply(state, mv)
        local score = -negamax(child, depth - 1, 1, -INF, INF, yieldFn)
        scored[#scored + 1] = { move = mv, score = score }
        yieldFn()  -- also yield between root moves
    end

    table.sort(scored, function(a, b) return a.score > b.score end)

    local best = scored[1]

    -- Blunder: pick randomly among near-best moves with probability `blunder`.
    if blunder > 0 and math.random() < blunder then
        local WINDOW = 80
        local TOPK = 3
        local pool = {}
        for _, e in ipairs(scored) do
            if e.score >= best.score - WINDOW and #pool < TOPK then
                pool[#pool + 1] = e
            else
                break  -- list is sorted, so once we fall out of the window we're done
            end
        end
        return pool[math.random(#pool)].move
    end

    return best.move
end

if not _G.ChessCore then _G.ChessCore = {} end
_G.ChessCore.AI = AI
return AI
