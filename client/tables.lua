Chess = Chess or {}
Chess.Tables = {}

local rendered <const> = {}  -- [tableId] = { table=entity, board=entity, chairs={entity,entity} }
local blips <const> = {}  -- [tableId] = blipHandle

local HYSTERESIS <const> = 5.0

local MODEL_LOAD_TIMEOUT <const> = 10000  

function Chess.Tables.getRendered(tableId)
    return rendered[tableId]
end

function Chess.Tables.isRendered(tableId)
    return rendered[tableId] ~= nil
end

-- Returns the model hash once loaded, or nil if it can't be loaded.
local function waitForModel(name)
    local hash = joaat(name)
    if not IsModelValid(hash) or not IsModelInCdimage(hash) then
        return nil
    end
    RequestModel(hash)
    local deadline = GetGameTimer() + MODEL_LOAD_TIMEOUT
    while not HasModelLoaded(hash) do
        if GetGameTimer() > deadline then
            return nil
        end
        Wait(0)
    end
    return hash
end

local function spawnTable(tableId)
    local cfg = Config.Tables[tableId]
    local c = cfg.coords

    local tHash = waitForModel(Config.Models.table)
    if not tHash then
        if Config.Debug then
            print(('[Chess] table %d spawn deferred table model not ready'):format(tableId))
        end
        return
    end
    local tEnt = CreateObject(tHash, c.x, c.y, c.z, false, false, false)
    SetEntityHeading(tEnt, cfg.heading)
    local ok, gz = GetGroundZFor_3dCoord(c.x, c.y, c.z + 2.0, false)
    if ok then
        SetEntityCoords(tEnt, c.x, c.y, gz, false, false, false, false)
    end
    PlaceObjectOnGroundProperly(tEnt)
    FreezeEntityPosition(tEnt, true)
    SetModelAsNoLongerNeeded(tHash)

    -- Spawn near the table; AttachEntityToEntity repositions it immediately.
    -- Collision off so piece entities don't fight the board physics mesh.
    local bHash = waitForModel(Config.Models.board)
    if not bHash then
        if DoesEntityExist(tEnt) then DeleteObject(tEnt) end
        if Config.Debug then
            print(('[Chess] table %d spawn deferred -- board model not ready'):format(tableId))
        end
        return
    end
    local attach = Config.Board.attach
    local bEnt = CreateObject(bHash, c.x, c.y, c.z + 1.0, false, false, false)
    SetEntityCollision(bEnt, false, false)
    AttachEntityToEntity(bEnt, tEnt, 0, attach.x, attach.y, attach.z, 0.0, 0.0, 0.0, false, false, false, false, 2, true)
    SetModelAsNoLongerNeeded(bHash)

    local cHash = waitForModel(Config.Models.chair)
    if not cHash then
        if DoesEntityExist(bEnt) then DeleteObject(bEnt) end
        if DoesEntityExist(tEnt) then DeleteObject(tEnt) end
        if Config.Debug then
            print(('[Chess] table %d spawn deferred -- chair model not ready'):format(tableId))
        end
        return
    end
    local chairs = {}
    for _, seat in ipairs(Config.Seats) do
        local wp = GetOffsetFromEntityInWorldCoords(tEnt, seat.offset.x, seat.offset.y, seat.offset.z)
        local cOk, cGz = GetGroundZFor_3dCoord(wp.x, wp.y, wp.z + 2.0, false)
        if cOk then
            wp = vector3(wp.x, wp.y, cGz)
        end
        local cEnt = CreateObject(cHash, wp.x, wp.y, wp.z, false, false, false)
        SetEntityHeading(cEnt, GetEntityHeading(tEnt) + seat.heading)
        PlaceObjectOnGroundProperly(cEnt)
        FreezeEntityPosition(cEnt, true)
        chairs[#chairs + 1] = cEnt
    end
    -- FiveM reference-counts model requests; one release covers all instances created in this loop.
    SetModelAsNoLongerNeeded(cHash)

    rendered[tableId] = { table = tEnt, board = bEnt, chairs = chairs }

    if Config.Debug then
        print(('[Chess] table %d spawned (tEnt=%d bEnt=%d)'):format(tableId, tEnt, bEnt))
    end

    TriggerEvent('chess:client:tableRendered', tableId)
end

local function despawnTable(tableId)
    local r = rendered[tableId]
    if not r then return end

    if DoesEntityExist(r.board) then
        DeleteObject(r.board)
    end
    for _, cEnt in ipairs(r.chairs) do
        if DoesEntityExist(cEnt) then
            DeleteObject(cEnt)
        end
    end
    if DoesEntityExist(r.table) then
        DeleteObject(r.table)
    end

    rendered[tableId] = nil

    if Config.Debug then
        print(('[Chess] table %d despawned'):format(tableId))
    end

    TriggerEvent('chess:client:tableRemoved', tableId)
end

local function createBlips()
    for i, tbl in ipairs(Config.Tables) do
        local bp = tbl.blip
        if bp and bp.enable then
            local b = AddBlipForCoord(tbl.coords.x, tbl.coords.y, tbl.coords.z)
            SetBlipSprite(b, bp.sprite)
            SetBlipColour(b, bp.color)
            SetBlipScale(b, bp.scale)
            SetBlipAsShortRange(b, true)
            BeginTextCommandSetBlipName('STRING')
            AddTextComponentString(bp.label)
            EndTextCommandSetBlipName(b)
            blips[i] = b
        end
    end
end

local function removeBlips()
    for i, b in pairs(blips) do
        if DoesBlipExist(b) then
            RemoveBlip(b)
        end
        blips[i] = nil
    end
end

local function startStreamingThread()
    CreateThread(function()
        while true do
            Wait(500)

            local pos = GetEntityCoords(PlayerPedId(), true)

            for i, tbl in ipairs(Config.Tables) do
                local dist = #(pos - tbl.coords)

                if dist <= Config.RenderDistance then
                    if not rendered[i] then
                        spawnTable(i)
                    end
                elseif dist > (Config.RenderDistance + HYSTERESIS) then
                    if rendered[i] then
                        despawnTable(i)
                    end
                end
            end
        end
    end)
end

AddEventHandler('onResourceStart', function(resourceName)
    if GetCurrentResourceName() ~= resourceName then return end
    createBlips()
    startStreamingThread()
end)

AddEventHandler('onResourceStop', function(resourceName)
    if GetCurrentResourceName() ~= resourceName then return end

    local active = {}
    for i in pairs(rendered) do active[#active + 1] = i end
    for _, i in ipairs(active) do despawnTable(i) end

    removeBlips()
end)
