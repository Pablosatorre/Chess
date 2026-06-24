Chess = Chess or {}
Chess.Play = {}

local _boardCam = nil
local _boardCamTableId = nil
local _invisActive = false  -- guards the per-frame ped-hide thread

local _orbitCam = nil
local _orbitRunning = false

local function headingForwardXY(headingDeg)
    local r = math.rad(headingDeg)
    return math.sin(r), math.cos(r)
end

function Chess.Play.enterBoardCam(tableId, seatIndex)
    Chess.Play.stopOrbit()

    if _boardCam then
        Chess.Play.exitBoardCam()
    end

    local r = Chess.Tables.getRendered(tableId)
    if not r then
        if Config.Debug then
            print(('[Chess] Play.enterBoardCam: table %d not rendered'):format(tableId))
        end
        return
    end

    local board = r.board
    local chair = r.chairs[seatIndex]
    local boardPos = GetEntityCoords(board, false)
    local chairHdg = GetEntityHeading(chair)

    local camYaw = chairHdg

    local fwdX, fwdY = headingForwardXY(chairHdg)
    local nudge = Config.Camera.back or 0.06
    local camX = boardPos.x - fwdX * nudge
    local camY = boardPos.y - fwdY * nudge
    local camZ = boardPos.z + Config.Camera.overheadHeight

    local cam = CreateCamWithParams('DEFAULT_SCRIPTED_CAMERA', camX, camY, camZ, Config.Camera.tilt, 0.0, camYaw, Config.Camera.fov, false, 0)

    SetCamActive(cam, true)
    RenderScriptCams(true, false, 0, true, true)

    _boardCam = cam
    _boardCamTableId = tableId

    -- SetEntityLocallyInvisible has no persistent state; the engine resets visibility each frame.
    _invisActive = true
    CreateThread(function()
        while _invisActive do
            SetEntityLocallyInvisible(PlayerPedId())
            Wait(0)
        end
    end)

    if Config.Debug then
        print(('[Chess] Play.enterBoardCam: table=%d seat=%d yaw=%.1f'):format(tableId, seatIndex, camYaw))
    end
end

function Chess.Play.exitBoardCam()
    if not _boardCam then return end

    _invisActive = false

    RenderScriptCams(false, false, 0, true, true)
    DestroyCam(_boardCam, false)

    _boardCam = nil
    _boardCamTableId = nil

    if Config.Debug then
        print('[Chess] Play.exitBoardCam: board camera destroyed')
    end
end

function Chess.Play.orbitCam(tableId)
    if _orbitRunning then
        Chess.Play.stopOrbit()
    end

    local r = Chess.Tables.getRendered(tableId)
    if not r then
        if Config.Debug then
            print(('[Chess] Play.orbitCam: table %d not rendered'):format(tableId))
        end
        return
    end

    local board = r.board
    local boardPos = GetEntityCoords(board, false)

    local ORBIT_RADIUS = 1.8
    local ORBIT_HEIGHT = 1.0
    local target = vector3(boardPos.x, boardPos.y, boardPos.z + 0.05)

    local oCam = CreateCamWithParams('DEFAULT_SCRIPTED_CAMERA', boardPos.x, boardPos.y + ORBIT_RADIUS, boardPos.z + ORBIT_HEIGHT, 0.0, 0.0, 0.0, Config.Camera.fov, false, 0)
    PointCamAtCoord(oCam, target.x, target.y, target.z)

    SetCamActive(oCam, true)
    RenderScriptCams(true, false, 0, true, true)

    _orbitCam = oCam
    _orbitRunning = true

    local angle = 0.0

    CreateThread(function()
        while _orbitRunning do
            angle = (angle + Config.Camera.orbitSpeed * GetFrameTime()) % 360.0
            local fwdX, fwdY = headingForwardXY(angle)
            SetCamCoord(_orbitCam,
                boardPos.x + fwdX * ORBIT_RADIUS,
                boardPos.y + fwdY * ORBIT_RADIUS,
                boardPos.z + ORBIT_HEIGHT)
            PointCamAtCoord(_orbitCam, target.x, target.y, target.z)
            Wait(0)
        end
    end)

    if Config.Debug then
        print(('[Chess] Play.orbitCam: started on table %d'):format(tableId))
    end
end

function Chess.Play.stopOrbit()
    if not _orbitRunning and not _orbitCam then return end

    _orbitRunning = false

    if _orbitCam then
        RenderScriptCams(false, false, 0, true, true)
        DestroyCam(_orbitCam, false)
        _orbitCam = nil
    end

    if Config.Debug then
        print('[Chess] Play.stopOrbit: orbit camera destroyed')
    end
end

function Chess.Play.getActiveCam()
    return _boardCam
end

AddEventHandler('chess:client:tableRemoved', function(tableId)
    if _boardCam and _boardCamTableId == tableId then
        Chess.Play.exitBoardCam()
    end
    Chess.Play.stopOrbit()
end)

AddEventHandler('onResourceStop', function(resourceName)
    if GetCurrentResourceName() ~= resourceName then return end
    Chess.Play.exitBoardCam()
    Chess.Play.stopOrbit()
end)

if Config.Debug then
    RegisterCommand('rc_orbit', function()
        if _orbitRunning then
            Chess.Play.stopOrbit()
            return
        end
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
            print('[Chess] rc_orbit: no rendered table nearby')
            return
        end
        Chess.Play.orbitCam(tableId)
    end, false)
end

local Engine <const> = ChessCore.Chess
local MoveGen <const> = ChessCore.MoveGen

local myTableId = nil
local myColor = nil
local mySeatIndex = nil
local clientState = nil
local lastMove = nil
local inCheck = nil
local selected = nil
local legalForSelected = nil
local pending = nil
local seated = false
local over = false
local _sentMove = false
local _threadRunning = false
local _sqWorld = {}
local _prevPieceCount = nil
local _prevInCheck = nil

local HOVER_THRESHOLD <const> = 0.045
local MARKER_SIZE <const> = 0.05
local MARKER_HEIGHT <const> = 0.06
local MARKER_Z_LIFT <const> = 0.006

local function playSound(name)
    if not name then return end
    Chess.NUI.send('sound', { name = name, volume = Config.Sounds.volume })
end

local PIECE_CHARS <const> = {
    P=true, R=true, N=true, B=true, Q=true, K=true,
    p=true, r=true, n=true, b=true, q=true, k=true,
}

local function fenPieceCount(fen)
    local placement = fen:match('^(%S+)') or ''
    local count = 0
    for ch in placement:gmatch('.') do
        if PIECE_CHARS[ch] then count = count + 1 end
    end
    return count
end

local START_COUNTS <const> = { w = {8, 2, 2, 2, 1, 1}, b = {8, 2, 2, 2, 1, 1} }
local FEN_MAP <const> = {
    P = {c='w', t=1}, R = {c='w', t=2}, N = {c='w', t=3},
    B = {c='w', t=4}, Q = {c='w', t=5}, K = {c='w', t=6},
    p = {c='b', t=1}, r = {c='b', t=2}, n = {c='b', t=3},
    b = {c='b', t=4}, q = {c='b', t=5}, k = {c='b', t=6},
}

local function computeCapturedList(fen)
    local placement = fen:match('^(%S+)') or ''
    local onBoard = { w = {0,0,0,0,0,0}, b = {0,0,0,0,0,0} }
    for ch in placement:gmatch('[^/]') do
        local p = FEN_MAP[ch]
        if p then onBoard[p.c][p.t] = onBoard[p.c][p.t] + 1 end
    end

    local list = {}
    for _, color in ipairs({'w', 'b'}) do
        for t = 1, 6 do
            local missing = START_COUNTS[color][t] - onBoard[color][t]
            for _ = 1, missing do
                list[#list + 1] = { c = color, t = t }
            end
        end
    end
    return list
end

local function squareOffset(idx)
    local file, rank = Engine.fileRank(idx)
    local o = Config.Board.origin
    local s = Config.Board.step
    return o.x + (file - 1) * s, o.y + (rank - 1) * s, o.z
end

local function boardEntity()
    local r = Chess.Tables.getRendered(myTableId)
    return r and r.board or nil
end

local function kingSquare(state, color)
    if not state or not color then return nil end
    for i = 1, 64 do
        local p = state.squares[i]
        if p and p.t == 6 and p.c == color then return i end
    end
    return nil
end

local function clearSelection()
    if selected then
        Chess.Pieces.drop(myTableId, selected)
        selected = nil
    end
    legalForSelected = nil
end

local function selectSquare(sq)
    selected = sq
    legalForSelected = {}
    for _, mv in ipairs(MoveGen.legal(clientState)) do
        if mv.from == sq then
            local dest = mv.to
            local entry = legalForSelected[dest] or { capture = false, promo = false }
            if clientState.squares[dest] ~= nil or mv.flag == 'ep' then
                entry.capture = true
            end
            if mv.promo then entry.promo = true end
            legalForSelected[dest] = entry
        end
    end
    Chess.Pieces.lift(myTableId, sq)
    playSound(Config.Sounds.select)
end

local function makeMove(dest)
    local entry = legalForSelected[dest]
    local from = selected

    if entry.promo then
        pending = { from = from, to = dest }
        Chess.NUI.open('askPromotion', { color = myColor })
        playSound(Config.Sounds.grab)
        return
    end

    local capturing = entry.capture
    clearSelection()
    _sentMove = true
    TriggerServerEvent('chess:move', { tableId = myTableId, from = from, to = dest, promo = nil })
    playSound(capturing and Config.Sounds.capture or Config.Sounds.move)
end

local function handleClick(sq)
    if not selected then
        local piece = clientState.squares[sq]
        if piece and piece.c == myColor then
            selectSquare(sq)
        end
        return
    end

    if sq == selected then
        clearSelection()
    elseif legalForSelected and legalForSelected[sq] then
        makeMove(sq)
    else
        local piece = clientState.squares[sq]
        if piece and piece.c == myColor then
            clearSelection()
            selectSquare(sq)
        else
            clearSelection()
        end
    end
end

local function canInteract()
    return seated and not over and clientState ~= nil
        and clientState.turn == myColor
        and pending == nil
        and not Chess.NUI.isOpen()
end

local function markerColor(idx, hovered, interact, checkSq)
    if checkSq and idx == checkSq then
        local a = math.floor(80 + 100 * math.abs(math.sin(GetGameTimer() / 250.0)))
        return 200, 0, 0, a
    end
    if selected == idx then
        return 230, 200, 40, 130
    end
    if selected and legalForSelected and legalForSelected[idx] then
        if legalForSelected[idx].capture then
            return 200, 40, 40, 130
        end
        return 40, 190, 70, 110
    end
    if lastMove and (idx == lastMove.from or idx == lastMove.to) then
        return 60, 110, 230, 90
    end
    if interact and hovered == idx then
        return 210, 210, 210, 70
    end
    return nil
end

local function doExitBoard()
    seated = false
    over = false
    if selected then
        Chess.Pieces.drop(myTableId, selected)
        selected = nil
    end
    legalForSelected = nil
    pending = nil
    _sentMove = false
    _prevPieceCount = nil
    _prevInCheck = nil

    Chess.Play.exitBoardCam()
    Chess.Seating.stand()

    myTableId = nil
    myColor = nil
    mySeatIndex = nil
    clientState = nil
    lastMove = nil
    inCheck = nil
end

local function leaveBoard()
    if not seated then return end
    local tableId = myTableId
    doExitBoard()
    TriggerServerEvent('chess:leaveTable', { tableId = tableId })
end

local function interactionFrame()
    local board = boardEntity()
    if not board then return end

    SetMouseCursorActiveThisFrame()
    DisableControlAction(0, 0, true)
    DisableControlAction(0, 1, true)
    DisableControlAction(0, 2, true)
    DisableControlAction(0, 24, true)
    DisableControlAction(0, 25, true)
    DisableControlAction(0, 142, true)
    DisableControlAction(0, 257, true)

    if IsControlJustReleased(0, 177) or IsControlJustReleased(0, 202) then
        leaveBoard()
        return
    end

    if not clientState then return end

    local cx = GetControlNormal(0, 239)
    local cy = GetControlNormal(0, 240)
    local interact = canInteract()

    local hovered = nil
    local bestDist = HOVER_THRESHOLD
    for idx = 1, 64 do
        local ox, oy, oz = squareOffset(idx)
        local w = GetOffsetFromEntityInWorldCoords(board, ox, oy, oz)
        _sqWorld[idx] = w
        local onScreen, sx, sy = World3dToScreen2d(w.x, w.y, w.z)
        if onScreen and interact then
            local dx, dy = sx - cx, sy - cy
            local d = math.sqrt(dx * dx + dy * dy)
            if d < bestDist then
                bestDist = d
                hovered = idx
            end
        end
    end

    local checkSq = kingSquare(clientState, inCheck)
    for idx = 1, 64 do
        local r, g, b, a = markerColor(idx, hovered, interact, checkSq)
        if r then
            local w = _sqWorld[idx]
            DrawMarker(1, w.x, w.y, w.z + MARKER_Z_LIFT, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, MARKER_SIZE, MARKER_SIZE, MARKER_HEIGHT, r, g, b, a, false, false, 2, false, nil, nil, false)
        end
    end

    if interact and hovered and IsDisabledControlJustPressed(0, 24) then
        handleClick(hovered)
    end
end

local function startInteraction()
    if _threadRunning then return end
    _threadRunning = true
    CreateThread(function()
        while seated do
            interactionFrame()
            Wait(0)
        end
        _threadRunning = false
    end)
end

RegisterNetEvent('chess:seated')
AddEventHandler('chess:seated', function(data)
    myTableId = data.tableId
    myColor = data.color
    mySeatIndex = (myColor == 'w') and 1 or 2
    seated = true
    over = false
    selected = nil
    legalForSelected = nil
    pending = nil
    _sentMove = false
    _prevPieceCount = nil
    _prevInCheck = nil

    CreateThread(function()
        Chess.Seating.sit(myTableId, mySeatIndex)
        Chess.Play.enterBoardCam(myTableId, mySeatIndex)
        Chess.NUI.close()
    end)

    startInteraction()
end)

RegisterNetEvent('chess:state')
AddEventHandler('chess:state', function(data)
    if not seated or data.tableId ~= myTableId then return end

    clientState = Engine.fromFEN(data.fen)
    lastMove = data.lastMove
    inCheck = data.inCheck

    Chess.Pieces.render(myTableId, clientState)
    Chess.Pieces.setCaptured(myTableId, computeCapturedList(data.fen))

    clearSelection()
    pending = nil

    local wasMySentMove = _sentMove
    if _sentMove then
        _sentMove = false
        Chess.Seating.playMoveAnim()
    end
    local newCount = fenPieceCount(data.fen)
    if not wasMySentMove and _prevPieceCount ~= nil then
        if newCount < _prevPieceCount then
            playSound(Config.Sounds.capture)
        else
            playSound(Config.Sounds.move)
        end
    end
    _prevPieceCount = newCount

    -- Fire check sound once when king enters check; suppress while still in check.
    if data.inCheck and data.inCheck ~= _prevInCheck then
        playSound(Config.Sounds.check)
    end
    _prevInCheck = data.inCheck

    if data.status and data.status ~= 'playing' then
        over = true
    end
end)

RegisterNetEvent('chess:rejected')
AddEventHandler('chess:rejected', function(data)
    if not seated or data.tableId ~= myTableId then return end

    clientState = Engine.fromFEN(data.fen)
    clearSelection()
    pending = nil
    _sentMove = false
    Chess.Pieces.render(myTableId, clientState)

    if Chess.NUI.isOpen() then Chess.NUI.close() end
end)

RegisterNetEvent('chess:gameOver')
AddEventHandler('chess:gameOver', function(data)
    if not seated or data.tableId ~= myTableId then return end
    over = true
    clearSelection()
    pending = nil

    local myResult = (myColor == 'w') and 'white' or 'black'
    if data.result == myResult then
        playSound(Config.Sounds.win)
    elseif data.result and data.result ~= 'draw' then
        playSound(Config.Sounds.lose)
    end
end)

AddEventHandler('chess:ui:promote', function(pieceType)
    if not pending then return end
    local from, to = pending.from, pending.to

    clearSelection()
    pending = nil
    _sentMove = true
    TriggerServerEvent('chess:move', { tableId = myTableId, from = from, to = to, promo = pieceType })
    Chess.NUI.close()
    playSound(Config.Sounds.move)
end)

AddEventHandler('chess:ui:leave', function()
    if not seated then return end
    leaveBoard()
end)
