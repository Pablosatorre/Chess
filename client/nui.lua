Chess = Chess or {}
Chess.NUI = {}

local _isOpen = false
local _currentLobbyTable = nil
local _myColor = nil  -- 'w'|'b'; set on chess:seated
local _spectating = false
local _moves = {}   -- ply strings, e.g. "e2e4"; reset on new game
local _lastFen = nil  -- prevents double-append on resync

local START_COUNTS <const> = {
    w = { [1]=8, [2]=2, [3]=2, [4]=2, [5]=1, [6]=1 },
    b = { [1]=8, [2]=2, [3]=2, [4]=2, [5]=1, [6]=1 },
}

local FEN_MAP <const> = {
    P={c='w',t=1}, R={c='w',t=2}, N={c='w',t=3},
    B={c='w',t=4}, Q={c='w',t=5}, K={c='w',t=6},
    p={c='b',t=1}, r={c='b',t=2}, n={c='b',t=3},
    b={c='b',t=4}, q={c='b',t=5}, k={c='b',t=6},
}

local function countFenPieces(placement)
    local counts = {
        w = { [1]=0, [2]=0, [3]=0, [4]=0, [5]=0, [6]=0 },
        b = { [1]=0, [2]=0, [3]=0, [4]=0, [5]=0, [6]=0 },
    }
    for ch in placement:gmatch('[^/]') do
        local piece = FEN_MAP[ch]
        if piece then
            counts[piece.c][piece.t] = counts[piece.c][piece.t] + 1
        end
    end
    return counts
end

local function computeCaptured(fen)
    local placement = fen:match('^(%S+)')
    local onBoard = countFenPieces(placement)
    local result = { w = {}, b = {} }
    for _, color in ipairs({'w', 'b'}) do
        for pieceType = 1, 6 do
            local missing = START_COUNTS[color][pieceType] - (onBoard[color][pieceType] or 0)
            for _ = 1, missing do
                result[color][#result[color] + 1] = pieceType
            end
        end
    end
    return result
end

function Chess.NUI.send(action, payload)
    local msg = {}
    if payload then
        for k, v in pairs(payload) do
            msg[k] = v
        end
    end
    msg.action = action
    SendNUIMessage(msg)
end

function Chess.NUI.open(action, payload)
    SetNuiFocus(true, true)
    Chess.NUI.send(action, payload)
    _isOpen = true
end

function Chess.NUI.close()
    Chess.NUI.send('hide', {})
    SetNuiFocus(false, false)
    _isOpen = false
end

function Chess.NUI.isOpen()
    return _isOpen
end

function Chess.NUI.openLobby(tableId)
    _currentLobbyTable = tableId

    Chess.NUI.send('sound', { name = Config.Sounds.open, volume = Config.Sounds.volume })

    Chess.NUI.send('locale', { strings = LocaleTable() })

    local bet = Config.Betting
    Chess.NUI.open('openLobby', {
        betting = {
            enabled  = bet.enabled,
            min      = bet.min,
            max      = bet.max,
            presets  = bet.presets,
            accounts = { 'cash', 'bank' },
        },
    })

    if Chess.Play and Chess.Play.orbitCam then
        Chess.Play.orbitCam(tableId)
    end
end

RegisterNUICallback('lobbyChoice', function(data, cb)
    TriggerEvent('chess:ui:lobbyChoice', data)
    TriggerServerEvent('chess:requestSeat', {
        tableId = _currentLobbyTable,
        mode    = data.mode,
        aiLevel = data.aiLevel,
        bet     = data.bet,
    })
    SetNuiFocus(false, false)
    _isOpen = false
    if Chess.Play and Chess.Play.stopOrbit then
        Chess.Play.stopOrbit()
    end
    cb('ok')
end)

RegisterNUICallback('promote', function(data, cb)
    TriggerEvent('chess:ui:promote', data.piece)
    cb('ok')
end)

RegisterNUICallback('spectateChoice', function(data, cb)
    TriggerServerEvent('chess:spectate', { tableId = _currentLobbyTable })
    TriggerEvent('chess:ui:spectate', _currentLobbyTable)

    _spectating = true
    _myColor = nil
    _moves = {}
    _lastFen = nil
    cb('ok')
end)

RegisterNUICallback('closeUi', function(data, cb)
    Chess.NUI.close()
    if Chess.Play and Chess.Play.stopOrbit then
        Chess.Play.stopOrbit()
    end
    _spectating = false
    _myColor = nil
    TriggerEvent('chess:ui:leave')
    cb('ok')
end)

RegisterNetEvent('chess:seated')
AddEventHandler('chess:seated', function(data)
    _myColor = data.color
    _spectating = false
    _currentLobbyTable = data.tableId
    _moves = {}
    _lastFen = nil
end)

RegisterNetEvent('chess:state')
AddEventHandler('chess:state', function(state)
    if state.fen ~= _lastFen then
        if state.lastMove and state.lastMove.from and state.lastMove.to then
            local ChessEngine = _G.ChessCore and _G.ChessCore.Chess
            if ChessEngine and ChessEngine.algebraic then
                _moves[#_moves + 1] = ChessEngine.algebraic(state.lastMove.from) .. ChessEngine.algebraic(state.lastMove.to)
            end
        end
        _lastFen = state.fen
    end

    local captured = computeCaptured(state.fen)
    Chess.NUI.send('showHud', {
        turn = state.turn,
        myColor = _myColor,
        white = state.white,
        black = state.black,
        status = state.status,
        inCheck = state.inCheck,
        captured = captured,
        moves = _moves,
        spectator = _spectating,
    })
end)

RegisterNetEvent('chess:gameOver')
AddEventHandler('chess:gameOver', function(data)
    if not _myColor then return end
    Chess.NUI.open('gameOver', {
        result = data.result,
        reason = data.reason,
        myColor = _myColor,
        pot = data.pot,
    })
end)

RegisterNetEvent('chess:notify')
AddEventHandler('chess:notify', function(msg)
    BeginTextCommandThefeedPost('STRING')
    AddTextComponentSubstringPlayerName(msg)
    EndTextCommandThefeedPostTicker(false, true)
end)

if Config.Debug then
    RegisterCommand('rc_lobby', function()
        local myPos = GetEntityCoords(PlayerPedId(), true)
        local tableId = nil
        local bestDist = math.huge
        for i in ipairs(Config.Tables) do
            if Chess.Tables.isRendered(i) then
                local dist = #(myPos - Config.Tables[i].coords)
                if dist < bestDist then
                    bestDist = dist
                    tableId = i
                end
            end
        end
        if not tableId then
            print('[Chess] rc_lobby: no rendered table nearby')
            return
        end
        Chess.NUI.openLobby(tableId)
    end, false)
end
