local Chess <const> = _G.ChessCore.Chess
local MoveGen <const> = _G.ChessCore.MoveGen

local Rules <const> = {}

local KNIGHT, BISHOP, KING = 3, 4, 6

local function opposite(color)
    return (color == 'w') and 'b' or 'w'
end

function Rules.inCheck(state, color)
    local kingSq = nil
    for i = 1, 64 do
        local p = state.squares[i]
        if p and p.t == KING and p.c == color then
            kingSq = i
            break
        end
    end
    if not kingSq then return false end
    return MoveGen.attacks(state, kingSq, opposite(color))
end

-- Half/fullmove counters are excluded - they don't affect repetition identity.
function Rules.positionKey(state)
    local fen = Chess.toFEN(state)
    local key = fen:match('^(.+)%s+%d+%s+%d+$')
    return key or fen
end

function Rules.insufficientMaterial(state)
    local whites = {}
    local blacks = {}
    for i = 1, 64 do
        local p = state.squares[i]
        if p and p.t ~= KING then
            if p.c == 'w' then
                whites[#whites + 1] = {t = p.t, sq = i}
            else
                blacks[#blacks + 1] = {t = p.t, sq = i}
            end
        end
    end
    local wn, bn = #whites, #blacks

    if wn == 0 and bn == 0 then return true end

    if wn == 0 and bn == 1 then
        return blacks[1].t == KNIGHT or blacks[1].t == BISHOP
    end
    if bn == 0 and wn == 1 then
        return whites[1].t == KNIGHT or whites[1].t == BISHOP
    end

    if wn == 1 and bn == 1 and whites[1].t == BISHOP and blacks[1].t == BISHOP then
        local function sqColor(idx)
            local file = (idx - 1) % 8 + 1
            local rank = math.floor((idx - 1) / 8) + 1
            return (file + rank) % 2
        end
        return sqColor(whites[1].sq) == sqColor(blacks[1].sq)
    end

    return false
end

function Rules.status(state, history)
    local legal = MoveGen.legal(state)

    if #legal == 0 then
        if Rules.inCheck(state, state.turn) then
            return 'checkmate'
        else
            return 'stalemate'
        end
    end

    if Rules.insufficientMaterial(state) then return 'draw' end

    if state.halfmove >= 100 then return 'draw' end

    local curKey = Rules.positionKey(state)
    local count = 0
    for _, k in ipairs(history) do
        if k == curKey then
            count = count + 1
            if count >= 3 then return 'draw' end
        end
    end

    return 'playing'
end

if not _G.ChessCore then _G.ChessCore = {} end
_G.ChessCore.Rules = Rules
return Rules
