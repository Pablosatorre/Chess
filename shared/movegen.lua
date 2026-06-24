local Chess <const> = _G.ChessCore.Chess

local MoveGen <const> = {}

local KNIGHT <const> = {
    {1, 2}, {2, 1}, {2, -1}, {1, -2},
    {-1, -2}, {-2, -1}, {-2, 1}, {-1, 2},
}
local KING <const> = {
    {1, 0}, {1, 1}, {0, 1}, {-1, 1},
    {-1, 0}, {-1, -1}, {0, -1}, {1, -1},
}
local ROOK_DIRS <const> = { {1, 0}, {-1, 0}, {0, 1}, {0, -1} }
local BISHOP_DIRS <const> = { {1, 1}, {1, -1}, {-1, 1}, {-1, -1} }

-- Promotion order: queen first so the default promotion is found early.
local PROMOS <const> = {5, 2, 3, 4}

local function opposite(color)
    return (color == 'w') and 'b' or 'w'
end

-- Read a square by file/rank with off-board guard. The 1..64 array wraps across
-- files on raw index math, so non-sliders MUST go through this.
local function pieceAt(squares, file, rank)
    if file < 1 or file > 8 or rank < 1 or rank > 8 then return nil end
    return squares[(rank - 1) * 8 + file]
end

local function findKing(state, color)
    for i = 1, 64 do
        local p = state.squares[i]
        if p and p.t == 6 and p.c == color then return i end
    end
    return nil
end

function MoveGen.attacks(state, target, byColor)
    local squares = state.squares
    local tf, tr = Chess.fileRank(target)

    for _, o in ipairs(KNIGHT) do
        local p = pieceAt(squares, tf + o[1], tr + o[2])
        if p and p.c == byColor and p.t == 3 then return true end
    end

    for _, o in ipairs(KING) do
        local p = pieceAt(squares, tf + o[1], tr + o[2])
        if p and p.c == byColor and p.t == 6 then return true end
    end

    local advance = (byColor == 'w') and 1 or -1
    local pr = tr - advance
    local pl = pieceAt(squares, tf - 1, pr)
    if pl and pl.c == byColor and pl.t == 1 then return true end
    local prr = pieceAt(squares, tf + 1, pr)
    if prr and prr.c == byColor and prr.t == 1 then return true end

    for _, d in ipairs(ROOK_DIRS) do
        local f, r = tf + d[1], tr + d[2]
        while f >= 1 and f <= 8 and r >= 1 and r <= 8 do
            local p = squares[(r - 1) * 8 + f]
            if p then
                if p.c == byColor and (p.t == 2 or p.t == 5) then return true end
                break
            end
            f = f + d[1]; r = r + d[2]
        end
    end
    for _, d in ipairs(BISHOP_DIRS) do
        local f, r = tf + d[1], tr + d[2]
        while f >= 1 and f <= 8 and r >= 1 and r <= 8 do
            local p = squares[(r - 1) * 8 + f]
            if p then
                if p.c == byColor and (p.t == 4 or p.t == 5) then return true end
                break
            end
            f = f + d[1]; r = r + d[2]
        end
    end

    return false
end

local function slideMoves(moves, squares, from, file, rank, color, dirs)
    for _, d in ipairs(dirs) do
        local f, r = file + d[1], rank + d[2]
        while f >= 1 and f <= 8 and r >= 1 and r <= 8 do
            local idx = (r - 1) * 8 + f
            local victim = squares[idx]
            if victim then
                if victim.c ~= color then moves[#moves + 1] = {from = from, to = idx} end
                break
            end
            moves[#moves + 1] = {from = from, to = idx}
            f = f + d[1]; r = r + d[2]
        end
    end
end

local function pawnMoves(moves, state, from, file, rank, color)
    local squares = state.squares
    local dir = (color == 'w') and 1 or -1
    local startRank = (color == 'w') and 2 or 7
    local promoRank = (color == 'w') and 8 or 1
    local nextRank = rank + dir

    if nextRank >= 1 and nextRank <= 8 then
        local one = (nextRank - 1) * 8 + file
        if not squares[one] then
            if nextRank == promoRank then
                for _, pp in ipairs(PROMOS) do
                    moves[#moves + 1] = {from = from, to = one, promo = pp}
                end
            else
                moves[#moves + 1] = {from = from, to = one}
                if rank == startRank then
                    local two = (nextRank + dir - 1) * 8 + file
                    if not squares[two] then
                        moves[#moves + 1] = {from = from, to = two, flag = 'double'}
                    end
                end
            end
        end

        for _, df in ipairs({-1, 1}) do
            local cf = file + df
            if cf >= 1 and cf <= 8 then
                local to = (nextRank - 1) * 8 + cf
                local victim = squares[to]
                if victim and victim.c ~= color then
                    if nextRank == promoRank then
                        for _, pp in ipairs(PROMOS) do
                            moves[#moves + 1] = {from = from, to = to, promo = pp}
                        end
                    else
                        moves[#moves + 1] = {from = from, to = to}
                    end
                elseif not victim and to == state.ep then
                    moves[#moves + 1] = {from = from, to = to, flag = 'ep'}
                end
            end
        end
    end
end

local function castlingMoves(moves, state, color)
    local squares = state.squares
    local c = state.castling
    if color == 'w' then
        if c.wk and squares[5] and squares[5].t == 6 and squares[8] and squares[8].t == 2
           and not squares[6] and not squares[7] then
            moves[#moves + 1] = {from = 5, to = 7, flag = 'castleK'}
        end
        if c.wq and squares[5] and squares[5].t == 6 and squares[1] and squares[1].t == 2
           and not squares[4] and not squares[3] and not squares[2] then
            moves[#moves + 1] = {from = 5, to = 3, flag = 'castleQ'}
        end
    else
        if c.bk and squares[61] and squares[61].t == 6 and squares[64] and squares[64].t == 2
           and not squares[62] and not squares[63] then
            moves[#moves + 1] = {from = 61, to = 63, flag = 'castleK'}
        end
        if c.bq and squares[61] and squares[61].t == 6 and squares[57] and squares[57].t == 2
           and not squares[60] and not squares[59] and not squares[58] then
            moves[#moves + 1] = {from = 61, to = 59, flag = 'castleQ'}
        end
    end
end

function MoveGen.pseudo(state)
    local moves = {}
    local squares = state.squares
    local turn = state.turn

    for idx = 1, 64 do
        local p = squares[idx]
        if p and p.c == turn then
            local file, rank = Chess.fileRank(idx)
            local t = p.t
            if t == 1 then
                pawnMoves(moves, state, idx, file, rank, turn)
            elseif t == 3 then
                for _, o in ipairs(KNIGHT) do
                    local nf, nr = file + o[1], rank + o[2]
                    local target = pieceAt(squares, nf, nr)
                    if (nf >= 1 and nf <= 8 and nr >= 1 and nr <= 8)
                       and (not target or target.c ~= turn) then
                        moves[#moves + 1] = {from = idx, to = (nr - 1) * 8 + nf}
                    end
                end
            elseif t == 6 then
                for _, o in ipairs(KING) do
                    local nf, nr = file + o[1], rank + o[2]
                    local target = pieceAt(squares, nf, nr)
                    if (nf >= 1 and nf <= 8 and nr >= 1 and nr <= 8)
                       and (not target or target.c ~= turn) then
                        moves[#moves + 1] = {from = idx, to = (nr - 1) * 8 + nf}
                    end
                end
                castlingMoves(moves, state, turn)
            elseif t == 2 then
                slideMoves(moves, squares, idx, file, rank, turn, ROOK_DIRS)
            elseif t == 4 then
                slideMoves(moves, squares, idx, file, rank, turn, BISHOP_DIRS)
            elseif t == 5 then
                slideMoves(moves, squares, idx, file, rank, turn, ROOK_DIRS)
                slideMoves(moves, squares, idx, file, rank, turn, BISHOP_DIRS)
            end
        end
    end

    return moves
end

local function copyState(s)
    local sq = {}
    for i = 1, 64 do
        local p = s.squares[i]
        if p then sq[i] = {c = p.c, t = p.t} end
    end
    return {
        squares  = sq,
        turn     = s.turn,
        castling = {wk = s.castling.wk, wq = s.castling.wq, bk = s.castling.bk, bq = s.castling.bq},
        ep       = s.ep,
        halfmove = s.halfmove,
        fullmove = s.fullmove,
    }
end

function MoveGen.apply(state, move)
    local ns = copyState(state)
    local squares = ns.squares
    local from, to = move.from, move.to
    local piece = squares[from]
    local mover = piece.c
    local fromFile, fromRank = Chess.fileRank(from)
    local toFile, toRank = Chess.fileRank(to)

    local resetClock = (piece.t == 1) or (squares[to] ~= nil) or (move.flag == 'ep')

    squares[to] = piece
    squares[from] = nil
    if move.promo then piece.t = move.promo end

    if move.flag == 'ep' then
        -- captured pawn sits on the destination file but the mover's origin rank
        squares[(fromRank - 1) * 8 + toFile] = nil
    elseif move.flag == 'castleK' then
        local rfrom = (fromRank - 1) * 8 + 8
        squares[(fromRank - 1) * 8 + 6] = squares[rfrom]
        squares[rfrom] = nil
    elseif move.flag == 'castleQ' then
        local rfrom = (fromRank - 1) * 8 + 1
        squares[(fromRank - 1) * 8 + 4] = squares[rfrom]
        squares[rfrom] = nil
    end

    local c = ns.castling
    if piece.t == 6 then
        if mover == 'w' then c.wk = false; c.wq = false else c.bk = false; c.bq = false end
    end
    -- A rook leaving its corner, or anything capturing it there, kills that castling right.
    if from == 1 or to == 1 then c.wq = false end
    if from == 8 or to == 8 then c.wk = false end
    if from == 57 or to == 57 then c.bq = false end
    if from == 64 or to == 64 then c.bk = false end

    ns.ep = nil
    if move.flag == 'double' then
        ns.ep = (math.floor((fromRank + toRank) / 2) - 1) * 8 + fromFile
    end

    ns.halfmove = resetClock and 0 or (state.halfmove + 1)
    if state.turn == 'b' then ns.fullmove = state.fullmove + 1 end
    ns.turn = opposite(state.turn)
    return ns
end

function MoveGen.legal(state)
    local mover = state.turn
    local enemy = opposite(mover)
    local out = {}

    for _, mv in ipairs(MoveGen.pseudo(state)) do
        if mv.flag == 'castleK' or mv.flag == 'castleQ' then
            local _, rank = Chess.fileRank(mv.from)
            local path = (mv.flag == 'castleK') and {5, 6, 7} or {5, 4, 3}
            local ok = true
            for _, ff in ipairs(path) do
                if MoveGen.attacks(state, (rank - 1) * 8 + ff, enemy) then
                    ok = false
                    break
                end
            end
            if ok then out[#out + 1] = mv end
        else
            local ns = MoveGen.apply(state, mv)
            local ksq = findKing(ns, mover)
            if ksq and not MoveGen.attacks(ns, ksq, enemy) then
                out[#out + 1] = mv
            end
        end
    end

    return out
end

function MoveGen.find(state, fromIdx, toIdx, promo)
    local fallback
    for _, mv in ipairs(MoveGen.legal(state)) do
        if mv.from == fromIdx and mv.to == toIdx then
            if not mv.promo then
                return mv
            elseif promo and mv.promo == promo then
                return mv
            elseif not promo and mv.promo == 5 then
                fallback = mv  -- default a bare drag onto the back rank to a queen
            end
        end
    end
    return fallback
end

if not _G.ChessCore then _G.ChessCore = {} end
_G.ChessCore.MoveGen = MoveGen
return MoveGen
