Chess = Chess or {}
Chess.Spectate = {}

local _spectating = nil
local _cam = nil

local KEY_STOP <const> = 177  -- INPUT_FRONTEND_CANCEL

local SPEC_FEN_MAP <const> = {
    P = {c='w', t=1}, R = {c='w', t=2}, N = {c='w', t=3},
    B = {c='w', t=4}, Q = {c='w', t=5}, K = {c='w', t=6},
    p = {c='b', t=1}, r = {c='b', t=2}, n = {c='b', t=3},
    b = {c='b', t=4}, q = {c='b', t=5}, k = {c='b', t=6},
}
local SPEC_START <const> = {
    w = { [1]=8, [2]=2, [3]=2, [4]=2, [5]=1, [6]=1 },
    b = { [1]=8, [2]=2, [3]=2, [4]=2, [5]=1, [6]=1 },
}

local function capturedFromFEN(fen)
    local placement = fen:match('^(%S+)')
    if not placement then return {} end

    local onBoard = {
        w = { [1]=0, [2]=0, [3]=0, [4]=0, [5]=0, [6]=0 },
        b = { [1]=0, [2]=0, [3]=0, [4]=0, [5]=0, [6]=0 },
    }
    for ch in placement:gmatch('[^/]') do
        local piece = SPEC_FEN_MAP[ch]
        if piece then
            onBoard[piece.c][piece.t] = onBoard[piece.c][piece.t] + 1
        end
    end

    local result = {}
    for _, color in ipairs({'w', 'b'}) do
        for pieceType = 1, 6 do
            local missing = SPEC_START[color][pieceType] - (onBoard[color][pieceType] or 0)
            for _n = 1, missing do
                result[#result + 1] = { c = color, t = pieceType }
            end
        end
    end
    return result
end

function Chess.Spectate.start(tableId)
    if _spectating then Chess.Spectate.stop() end
    _spectating = tableId

    local tbl = Config.Tables[tableId]
    if not tbl then
        _spectating = nil
        return
    end

    if Chess.Play and Chess.Play.stopOrbit then
        Chess.Play.stopOrbit()
    end

    local origin = tbl.coords
    local hdgDeg = tbl.heading or 0.0

    local sideRad = math.rad(hdgDeg + 90.0)
    local dist = 1.7
    local height = 0.6
    local camX = origin.x + math.sin(sideRad) * dist
    local camY = origin.y + math.cos(sideRad) * dist
    local camZ = origin.z + height

    local lookZ = origin.z + 0.42

    _cam = CreateCam('DEFAULT_SCRIPTED_CAMERA', true)
    SetCamCoord(_cam, camX, camY, camZ)
    PointCamAtCoord(_cam, origin.x, origin.y, lookZ)
    SetCamFov(_cam, Config.Camera.fov)
    SetCamActive(_cam, true)
    RenderScriptCams(true, true, 300, true, false)

    if Config.Debug then
        print(('[Chess] Chess.Spectate.start tableId=%d'):format(tableId))
    end
end

function Chess.Spectate.stop()
    if not _spectating then return end
    local tableId = _spectating
    _spectating = nil

    RenderScriptCams(false, true, 300, true, false)
    if _cam then
        DestroyCam(_cam, false)
        _cam = nil
    end

    TriggerServerEvent('chess:leaveTable', { tableId = tableId })

    if Config.Debug then
        print(('[Chess] Chess.Spectate.stop tableId=%d'):format(tableId))
    end
end

function Chess.Spectate.isSpectating()
    return _spectating
end

AddEventHandler('chess:ui:spectate', function(tableId)
    if not tableId then return end
    Chess.Spectate.start(tableId)
    if Chess.NUI then Chess.NUI.close() end
end)

RegisterNetEvent('chess:state')
AddEventHandler('chess:state', function(data)
    if not _spectating then return end
    if data.tableId ~= _spectating then return end
    if not data.fen or data.fen == '' then return end

    local Engine = ChessCore and ChessCore.Chess
    if not Engine then return end

    Chess.Pieces.render(_spectating, Engine.fromFEN(data.fen))
    Chess.Pieces.setCaptured(_spectating, capturedFromFEN(data.fen))
end)

CreateThread(function()
    while true do
        if _spectating then
            Wait(0)

            BeginTextCommandDisplayHelp('STRING')
            AddTextComponentSubstringPlayerName('~INPUT_FRONTEND_CANCEL~ Stop Watching')
            EndTextCommandDisplayHelp(0, false, true, -1)

            if IsControlJustPressed(0, KEY_STOP) then
                Chess.Spectate.stop()
            end
        else
            Wait(200)
        end
    end
end)

AddEventHandler('chess:client:tableRemoved', function(id)
    if _spectating == id then
        Chess.Spectate.stop()
    end
end)

AddEventHandler('onResourceStop', function(resourceName)
    if GetCurrentResourceName() ~= resourceName then return end
    if _spectating then
        Chess.Spectate.stop()
    end
end)
