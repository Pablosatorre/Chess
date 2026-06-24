Chess = Chess or {}
Chess.Seating = {}

local _current = nil

local function waitForAnimDict(dict)
    if not HasAnimDictLoaded(dict) then
        RequestAnimDict(dict)
        while not HasAnimDictLoaded(dict) do
            Wait(50)
        end
    end
end

function Chess.Seating.sit(tableId, seatIndex)
    local r = Chess.Tables.getRendered(tableId)
    if not r then
        if Config.Debug then
            print(('[Chess] Seating.sit: table %d not rendered'):format(tableId))
        end
        return
    end

    local chair = r.chairs[seatIndex]
    if not chair or not DoesEntityExist(chair) then
        if Config.Debug then
            print(('[Chess] Seating.sit: no chair %d on table %d'):format(seatIndex, tableId))
        end
        return
    end

    local ped = PlayerPedId()

    -- Save pre-sit position; the seat offset places the ped underground, so stand()
    -- needs these to restore coords before unfreezing.
    local prevPos = GetEntityCoords(ped, true)
    local prevHdg = GetEntityHeading(ped)

    local off = Config.PedSitOffset
    local seatPos = GetOffsetFromEntityInWorldCoords(chair, off.x, off.y, off.z)
    SetEntityCoordsNoOffset(ped, seatPos.x, seatPos.y, seatPos.z, false, false, false)
    SetEntityHeading(ped, GetEntityHeading(chair))

    waitForAnimDict(Config.Anims.dict)

    TaskPlayAnim(ped, Config.Anims.dict, Config.Anims.idle, 8.0, -8.0, -1, 1, 0.0, false, false, false)

    local wasFrozen = IsEntityPositionFrozen(ped)
    FreezeEntityPosition(ped, true)

    _current = {
        tableId   = tableId,
        seatIndex = seatIndex,
        wasFrozen = wasFrozen,
        prevPos   = prevPos,
        prevHdg   = prevHdg,
    }
    Chess.Seating.current = _current

    if Config.Debug then
        print(('[Chess] Seating.sit: table=%d seat=%d'):format(tableId, seatIndex))
    end
end

function Chess.Seating.stand()
    if not _current then return end

    local ped = PlayerPedId()

    ClearPedTasks(ped)

    -- Restore pre-sit coords before unfreezing - seat offset leaves ped underground.
    if _current.prevPos then
        SetEntityCoordsNoOffset(ped, _current.prevPos.x, _current.prevPos.y, _current.prevPos.z, false, false, false)
        SetEntityHeading(ped, _current.prevHdg or 0.0)
    end

    FreezeEntityPosition(ped, _current.wasFrozen)

    if Config.Debug then
        print(('[Chess] Seating.stand: table=%d seat=%d'):format(_current.tableId, _current.seatIndex))
    end

    _current = nil
    Chess.Seating.current = nil
end

function Chess.Seating.playMoveAnim()
    if not _current then return end

    local ped = PlayerPedId()
    local dict = Config.Anims.dict

    TaskPlayAnim(ped, dict, Config.Anims.move, 8.0, -8.0, -1, 0, 0.0, false, false, false)

    CreateThread(function()
        Wait(100)
        while IsEntityPlayingAnim(ped, dict, Config.Anims.move, 3) do
            Wait(50)
        end
        if _current then
            TaskPlayAnim(ped, dict, Config.Anims.idle, 8.0, -8.0, -1, 1, 0.0, false, false, false)
        end
    end)
end

function Chess.Seating.getCurrent()
    if not _current then return nil end
    return { tableId = _current.tableId, seatIndex = _current.seatIndex }
end

AddEventHandler('chess:client:tableRemoved', function(tableId)
    if _current and _current.tableId == tableId then
        if Chess.Play and Chess.Play.exitBoardCam then
            Chess.Play.exitBoardCam()
        end
        Chess.Seating.stand()
    end
end)

AddEventHandler('onResourceStop', function(resourceName)
    if GetCurrentResourceName() ~= resourceName then return end
    if Chess.Play and Chess.Play.exitBoardCam then
        Chess.Play.exitBoardCam()
    end
    Chess.Seating.stand()
end)

if Config.Debug then
    RegisterCommand('rc_sit', function()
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
            print('[Chess] rc_sit: no rendered table nearby')
            return
        end
        CreateThread(function()
            Chess.Seating.sit(tableId, 1)
            Chess.Play.enterBoardCam(tableId, 1)
        end)
    end, false)

    RegisterCommand('rc_stand', function()
        Chess.Play.exitBoardCam()
        Chess.Seating.stand()
    end, false)
end
