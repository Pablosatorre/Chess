local Chess <const> = {}

local P, R, N, B, Q, K = 1, 2, 3, 4, 5, 6

local FEN_PIECE <const> = {
    P={c='w',t=P}, R={c='w',t=R}, N={c='w',t=N},
    B={c='w',t=B}, Q={c='w',t=Q}, K={c='w',t=K},
    p={c='b',t=P}, r={c='b',t=R}, n={c='b',t=N},
    b={c='b',t=B}, q={c='b',t=Q}, k={c='b',t=K},
}

local PIECE_CHAR <const> = {}
for ch, piece in pairs(FEN_PIECE) do
    PIECE_CHAR[piece.c .. piece.t] = ch
end

local FILE_CHARS <const> = 'abcdefgh'

function Chess.sq(file, rank)
    return (rank - 1) * 8 + file
end

function Chess.fileRank(idx)
    local rank = math.floor((idx - 1) / 8) + 1
    local file = (idx - 1) % 8 + 1
    return file, rank
end

function Chess.algebraic(idx)
    local file, rank = Chess.fileRank(idx)
    return FILE_CHARS:sub(file, file) .. rank
end

function Chess.parse(alg)
    local file = FILE_CHARS:find(alg:sub(1, 1), 1, true)
    local rank = tonumber(alg:sub(2, 2))
    return Chess.sq(file, rank)
end

local START_FEN <const> = 'rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1'

function Chess.fromFEN(fen)
    local placement, turn, castling, ep, halfmove, fullmove =
        fen:match('^(%S+)%s+(%S+)%s+(%S+)%s+(%S+)%s+(%d+)%s+(%d+)$')

    local squares = {}

    -- FEN lists ranks 8 → 1, left-to-right is a → h
    local rank = 8
    for section in (placement .. '/'):gmatch('([^/]*)/') do
        local file = 1
        for ch in section:gmatch('.') do
            local n = tonumber(ch)
            if n then
                file = file + n
            else
                local piece = FEN_PIECE[ch]
                if piece then
                    squares[Chess.sq(file, rank)] = {c=piece.c, t=piece.t}
                end
                file = file + 1
            end
        end
        rank = rank - 1
    end

    local cast = {
        wk = castling:find('K', 1, true) ~= nil,
        wq = castling:find('Q', 1, true) ~= nil,
        bk = castling:find('k', 1, true) ~= nil,
        bq = castling:find('q', 1, true) ~= nil,
    }

    local epIdx = nil
    if ep ~= '-' then
        epIdx = Chess.parse(ep)
    end

    return {
        squares  = squares,
        turn     = turn,
        castling = cast,
        ep       = epIdx,
        halfmove = tonumber(halfmove),
        fullmove = tonumber(fullmove),
    }
end

function Chess.toFEN(state)
    local rankStrs = {}
    for rank = 8, 1, -1 do
        local row = ''
        local empty = 0
        for file = 1, 8 do
            local piece = state.squares[Chess.sq(file, rank)]
            if piece then
                if empty > 0 then
                    row = row .. empty
                    empty = 0
                end
                row = row .. PIECE_CHAR[piece.c .. piece.t]
            else
                empty = empty + 1
            end
        end
        if empty > 0 then row = row .. empty end
        rankStrs[#rankStrs + 1] = row
    end

    local cast = ''
    if state.castling.wk then cast = cast .. 'K' end
    if state.castling.wq then cast = cast .. 'Q' end
    if state.castling.bk then cast = cast .. 'k' end
    if state.castling.bq then cast = cast .. 'q' end
    if cast == '' then cast = '-' end

    local ep = state.ep and Chess.algebraic(state.ep) or '-'

    return ('%s %s %s %s %d %d'):format(table.concat(rankStrs, '/'), state.turn, cast, ep, state.halfmove, state.fullmove)
end

function Chess.new()
    return Chess.fromFEN(START_FEN)
end

if not _G.ChessCore then _G.ChessCore = {} end
_G.ChessCore.Chess = Chess
return Chess
