local Chess <const> = ChessCore.Chess
local MoveGen <const> = ChessCore.MoveGen
local Rules <const> = ChessCore.Rules

local sessions <const> = {}

-- playerTable[src] = tableId  (a player may hold at most one seat server-wide)
local playerTable <const> = {}

local function playerName(src)
    return Framework.getName(src)
end

local function notify(src, msg)
    if src and type(src) == 'number' then
        TriggerClientEvent('chess:notify', src, msg)
    end
end

local function recipients(tableId)
    local sess = sessions[tableId]
    if not sess then return {} end
    local out = {}
    for _, color in ipairs({'w', 'b'}) do
        local seat = sess.seats[color]
        if seat and type(seat) == 'number' then
            out[#out + 1] = seat
        end
    end
    for src in pairs(sess.spectators) do
        out[#out + 1] = src
    end
    return out
end

local function seatColorOf(sess, src)
    if sess.seats.w == src then return 'w' end
    if sess.seats.b == src then return 'b' end
    return nil
end

local function checkSide(state)
    if not state then return nil end
    if Rules.inCheck(state, 'w') then return 'w' end
    if Rules.inCheck(state, 'b') then return 'b' end
    return nil
end

local function seatName(seat)
    if not seat then return nil end
    if type(seat) == 'table' then
        return 'AI (' .. (seat.ai or '?') .. ')'
    end
    return playerName(seat)
end

local function buildStatePayload(tableId, lastMove)
    local sess = sessions[tableId]
    if not sess then return nil end

    local names = { w = seatName(sess.seats.w), b = seatName(sess.seats.b) }
    return {
        tableId  = tableId,
        fen      = sess.state and Chess.toFEN(sess.state) or '',
        lastMove = lastMove,
        status   = sess.state and Rules.status(sess.state, sess.history) or 'playing',
        turn     = sess.state and sess.state.turn or 'w',
        white    = names.w,
        black    = names.b,
        names    = names,
        inCheck  = checkSide(sess.state),
    }
end

local function broadcastState(tableId, lastMove)
    local payload = buildStatePayload(tableId, lastMove)
    if not payload then return end
    for _, src in ipairs(recipients(tableId)) do
        TriggerClientEvent('chess:state', src, payload)
    end
end

local function applyAndBroadcast(tableId, move)
    local sess = sessions[tableId]
    if not sess then return false end

    local prevTurn = sess.state.turn
    sess.state = MoveGen.apply(sess.state, move)
    sess.history[#sess.history + 1] = Rules.positionKey(sess.state)

    local status = Rules.status(sess.state, sess.history)
    local lastMove = { from = move.from, to = move.to }

    broadcastState(tableId, lastMove)

    if status ~= 'playing' then
        sess.over = true

        local result, reason
        if status == 'checkmate' then
            result = (prevTurn == 'w') and 'white' or 'black'
            reason = 'checkmate'
        else
            result = 'draw'
            reason = status  -- preserves 'stalemate' vs 'draw' distinction
        end

        -- Settle the wager before broadcasting so pot is known.
        local pot = Betting.settle(tableId, result)

        local gameOverPayload = { tableId = tableId, result = result, reason = reason, pot = pot }
        for _, src in ipairs(recipients(tableId)) do
            TriggerClientEvent('chess:gameOver', src, gameOverPayload)
        end

        return true
    end

    return false
end

local function maybeAITurn(tableId)
    local sess = sessions[tableId]
    if not sess or not sess.started or sess.over or not sess.state then return end

    local turn = sess.state.turn
    local aiSeat = sess.seats[turn]
    if type(aiSeat) ~= 'table' then return end

    local level = Config.AI[aiSeat.ai] or Config.AI.medium

    CreateThread(function()
        Wait(level.thinkMs or 0)

        local s = sessions[tableId]
        if not s or not s.started or s.over or not s.state then return end
        if s.state.turn ~= turn then return end
        if type(s.seats[turn]) ~= 'table' then return end

        local AI = ChessCore.AI
        if not AI then return end

        local move = AI.bestMove(s.state, level, function() Wait(0) end)
        if not move then return end

        -- Re-validate after the multi-tick search; the game may have ended while thinking.
        local s2 = sessions[tableId]
        if not s2 or not s2.started or s2.over or not s2.state then return end
        if s2.state.turn ~= turn then return end
        if type(s2.seats[turn]) ~= 'table' then return end

        applyAndBroadcast(tableId, move)
    end)
end

local function removePlayerFromTable(src)
    local tableId = playerTable[src]
    if not tableId then return end

    local sess = sessions[tableId]
    playerTable[src] = nil

    if not sess then return end

    sess.spectators[src] = nil

    local color = seatColorOf(sess, src)
    if color then
        sess.seats[color] = nil
    end

    local hasHuman = false
    for _, c in ipairs({'w', 'b'}) do
        local seat = sess.seats[c]
        if seat and type(seat) == 'number' then
            hasHuman = true
            break
        end
    end
    if not hasHuman then
        sessions[tableId] = nil
    end
end

local function forfeit(tableId, leavingColor)
    local sess = sessions[tableId]
    if not sess or not sess.started or sess.over then return end

    sess.over = true

    local winColor = (leavingColor == 'w') and 'b' or 'w'
    local result = (winColor == 'w') and 'white' or 'black'

    local pot = 0
    local reason = 'forfeit'

    if #sess.history <= 1 then
        reason = 'abandon'
        result = 'draw'
        if sess.bet and sess.bet.stake > 0 then
            Betting.refundAll(tableId)
        end
    else
        if sess.bet and sess.bet.stake > 0 then
            pot = Betting.settle(tableId, result)
        end
    end

    local payload = { tableId = tableId, result = result, reason = reason, pot = pot }
    for _, src in ipairs(recipients(tableId)) do
        TriggerClientEvent('chess:gameOver', src, payload)
    end
end

RegisterNetEvent('chess:requestSeat')
AddEventHandler('chess:requestSeat', function(data)
    local src = source
    local tableId = data and data.tableId
    local mode = (data and data.mode)    or 'pvp'
    local aiLevel = (data and data.aiLevel) or 'medium'
    local bet = data and data.bet

    if not tableId then return end
    if not Config.Tables[tableId] then return end

    if playerTable[src] then
        if Config.Debug then
            print(('[Chess] requestSeat ignored -- player %d already seated at table %d'):format(src, playerTable[src]))
        end
        return
    end

    if not sessions[tableId] then
        sessions[tableId] = {
            state       = nil,
            history     = {},
            seats       = { w = nil, b = nil },
            spectators  = {},
            started     = false,
            over        = false,
            bet         = nil,
            proposedBet = { w = nil, b = nil },
        }
    end

    local sess = sessions[tableId]

    if sess.over then return end
    if sess.seats.w and sess.seats.b then
        notify(src, Locale('notify_table_full'))
        return
    end

    local color
    if mode == 'ai' then
        if sess.seats.w then return end
        color = 'w'
        sess.seats.w = src
        sess.seats.b = { ai = aiLevel }
    else
        if not sess.seats.w then
            color = 'w'
            sess.seats.w = src
        else
            color = 'b'
            sess.seats.b = src
        end
    end

    sess.proposedBet[color] = bet

    playerTable[src] = tableId
    TriggerClientEvent('chess:seated', src, { tableId = tableId, color = color })

    if sess.seats.w and sess.seats.b and not sess.started then
        sess.started = true
        sess.state = Chess.new()
        sess.history = { Rules.positionKey(sess.state) }

        local bothHuman = type(sess.seats.w) == 'number' and type(sess.seats.b) == 'number'
        if bothHuman then
            local stake, account = Betting.resolveStake(sess.proposedBet.w, sess.proposedBet.b)
            if stake > 0 then
                local ok = Betting.open(tableId, sess.seats.w, sess.seats.b, stake, account)
                if not ok then
                    notify(sess.seats.w, Locale('notify_bet_cancelled'))
                    notify(sess.seats.b, Locale('notify_bet_cancelled'))
                end
            end
        end

        broadcastState(tableId, nil)
        maybeAITurn(tableId)
    end
end)

RegisterNetEvent('chess:move')
AddEventHandler('chess:move', function(data)
    local src = source
    local tableId = data and data.tableId
    if not tableId then return end
    if not Config.Tables[tableId] then return end

    local sess = sessions[tableId]
    if not sess or not sess.started or sess.over then return end

    local color = seatColorOf(sess, src)
    if not color then return end
    if sess.state.turn ~= color then return end

    local move = MoveGen.find(sess.state, data.from, data.to, data.promo)
    if not move then
        TriggerClientEvent('chess:rejected', src, {
            tableId = tableId,
            fen     = Chess.toFEN(sess.state),
        })
        return
    end

    local ended = applyAndBroadcast(tableId, move)

    if not ended then
        maybeAITurn(tableId)
    end
end)

RegisterNetEvent('chess:leaveTable')
AddEventHandler('chess:leaveTable', function(data)
    local src = source
    local tableId = data and data.tableId
    if not tableId then return end
    if not Config.Tables[tableId] then return end

    local sess = sessions[tableId]
    if not sess then return end

    local color = seatColorOf(sess, src)

    if color and sess.started and not sess.over then
        forfeit(tableId, color)
    end

    sess.spectators[src] = nil

    removePlayerFromTable(src)
end)

AddEventHandler('playerDropped', function()
    local src = source
    local tableId = playerTable[src]
    if not tableId then
        for _, sess in pairs(sessions) do
            sess.spectators[src] = nil
        end
        return
    end

    local sess = sessions[tableId]
    if sess then
        local color = seatColorOf(sess, src)
        if color and sess.started and not sess.over then
            forfeit(tableId, color)
        elseif color and not sess.started then
            sess.over = true
        end
    end

    removePlayerFromTable(src)
end)

RegisterNetEvent('chess:spectate')
AddEventHandler('chess:spectate', function(data)
    local src = source
    local tableId = data and data.tableId
    if not tableId then return end
    if not Config.Tables[tableId] then return end

    if playerTable[src] then return end

    local sess = sessions[tableId]
    if not sess then return end

    if seatColorOf(sess, src) then return end

    sess.spectators[src] = true

    local payload = buildStatePayload(tableId, nil)
    if payload then
        TriggerClientEvent('chess:state', src, payload)
    end
end)

RCSessions = {
    get = function(id)
        return sessions[id]
    end,
    setBet = function(id, betData)
        if sessions[id] then
            sessions[id].bet = betData
        end
    end,
    forEach = function(cb)
        for id, sess in pairs(sessions) do
            cb(id, sess)
        end
    end,
}
