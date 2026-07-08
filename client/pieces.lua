Chess = Chess or {}
Chess.Pieces = {}

local Engine <const> = ChessCore.Chess

local _onBoard <const> = {}
local _tray <const> = {}
local _lifted <const> = {}

local MODEL_LOAD_TIMEOUT <const> = 10000  

-- Returns the model hash once loaded, or nil if it can't be loaded. See the matching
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

local function spawnPiece(modelName, board)
    local hash = waitForModel(modelName)
    if not hash then return nil end
    local pos = GetEntityCoords(board, true)
    local ent = CreateObject(hash, pos.x, pos.y, pos.z, false, false, false)
    if not ent or ent == 0 then SetModelAsNoLongerNeeded(hash); return nil end
    SetEntityCollision(ent, false, false)
    SetModelAsNoLongerNeeded(hash)
    return ent
end

local function attachToBoardAt(ent, board, offX, offY, offZ)
    AttachEntityToEntity(ent, board, 0, offX, offY, offZ, 0.0, 0.0, 0.0, false, false, false, false, 2, true)
end

local function deleteEntity(ent)
    if ent and ent ~= 0 and DoesEntityExist(ent) then
        DeleteObject(ent)
    end
end

local function squareOffset(idx)
    local file, rank = Engine.fileRank(idx)
    local o = Config.Board.origin
    local s = Config.Board.step
    return o.x + (file - 1) * s, o.y + (rank - 1) * s, o.z
end

local function trayOffset(colorKey, i)
    local base = Config.Tray[colorKey].base
    local step = Config.Tray.step
    local perRow = Config.Tray.perRow
    local rowGap = Config.Tray.rowGap
    local col = i % perRow
    local row = math.floor(i / perRow)
    local inward = (base.x < 0) and 1 or -1
    return base.x + inward * row * rowGap, base.y + col * step, base.z
end

local function ensureTableState(tableId)
    if not _onBoard[tableId] then _onBoard[tableId] = {} end
    if not _tray[tableId] then
        _tray[tableId] = { w = {}, wMeta = {}, b = {}, bMeta = {} }
    end
    if not _lifted[tableId] then _lifted[tableId] = {} end
end

function Chess.Pieces.render(tableId, state)
    local r = Chess.Tables.getRendered(tableId)
    if not r then return end
    local board = r.board

    ensureTableState(tableId)
    local slots = _onBoard[tableId]

    for idx = 1, 64 do
        local piece = state.squares[idx]
        local existing = slots[idx]

        if piece then
            if existing and existing.c == piece.c and existing.t == piece.t then
                -- exact same piece already here - nothing to do
            else
                if existing then
                    deleteEntity(existing.entity)
                    slots[idx] = nil
                end
                local modelName = Config.PieceModels[piece.c][piece.t]
                local ent = spawnPiece(modelName, board)
                if ent then
                    local ox, oy, oz = squareOffset(idx)
                    attachToBoardAt(ent, board, ox, oy, oz)
                    slots[idx] = { entity = ent, c = piece.c, t = piece.t }
                end
            end
        else
            if existing then
                deleteEntity(existing.entity)
                slots[idx] = nil
            end
        end
    end

    if Config.Debug then
        print(('[Chess] Chess.Pieces.render tableId=%d'):format(tableId))
    end
end

function Chess.Pieces.clear(tableId)
    if _onBoard[tableId] then
        for _, slot in pairs(_onBoard[tableId]) do
            deleteEntity(slot.entity)
        end
        _onBoard[tableId] = nil
    end

    if _tray[tableId] then
        for _, ent in ipairs(_tray[tableId].w) do deleteEntity(ent) end
        for _, ent in ipairs(_tray[tableId].b) do deleteEntity(ent) end
        _tray[tableId] = nil
    end

    _lifted[tableId] = nil

    if Config.Debug then
        print(('[Chess] Chess.Pieces.clear tableId=%d'):format(tableId))
    end
end

function Chess.Pieces.setCaptured(tableId, captured)
    local r = Chess.Tables.getRendered(tableId)
    if not r then return end
    local board = r.board

    ensureTableState(tableId)
    local t = _tray[tableId]

    local newW, newB = {}, {}
    for _, piece in ipairs(captured) do
        if piece.c == 'w' then
            newW[#newW + 1] = piece
        else
            newB[#newB + 1] = piece
        end
    end

    local function reconcileTray(colorKey, newList, existingEnts, existingMeta)
        local changed = (#newList ~= #existingEnts)
        if not changed then
            for i, piece in ipairs(newList) do
                local m = existingMeta[i]
                if not m or m.c ~= piece.c or m.t ~= piece.t then
                    changed = true
                    break
                end
            end
        end

        if not changed then
            return existingEnts, existingMeta
        end

        for _, ent in ipairs(existingEnts) do deleteEntity(ent) end

        local newEnts, newMeta = {}, {}
        for i, piece in ipairs(newList) do
            local modelName = Config.PieceModels[piece.c][piece.t]
            local ent = spawnPiece(modelName, board)
            if ent then
                local ox, oy, oz = trayOffset(colorKey, i - 1)  -- i is 1-based, slot is 0-based
                attachToBoardAt(ent, board, ox, oy, oz)
                newEnts[#newEnts + 1] = ent
                newMeta[#newMeta + 1] = { c = piece.c, t = piece.t }
            end
        end
        return newEnts, newMeta
    end

    t.w, t.wMeta = reconcileTray('white', newW, t.w, t.wMeta)
    t.b, t.bMeta = reconcileTray('black', newB, t.b, t.bMeta)

    if Config.Debug then
        print(('[Chess] Chess.Pieces.setCaptured tableId=%d wCount=%d bCount=%d'):format(tableId, #newW, #newB))
    end
end

function Chess.Pieces.getEntity(tableId, square)
    if not _onBoard[tableId] then return nil end
    local slot = _onBoard[tableId][square]
    return slot and slot.entity or nil
end

function Chess.Pieces.lift(tableId, square)
    local r = Chess.Tables.getRendered(tableId)
    if not r then return nil end

    ensureTableState(tableId)
    local slot = _onBoard[tableId][square]
    if not slot then return nil end

    local ox, oy, oz = squareOffset(square)
    attachToBoardAt(slot.entity, r.board, ox, oy, oz + 0.03)
    _lifted[tableId][square] = true

    return slot.entity
end

function Chess.Pieces.drop(tableId, square)
    local r = Chess.Tables.getRendered(tableId)
    if not r then return end

    ensureTableState(tableId)
    local slot = _onBoard[tableId][square]
    if not slot then return end

    local ox, oy, oz = squareOffset(square)
    attachToBoardAt(slot.entity, r.board, ox, oy, oz)
    _lifted[tableId][square] = nil
end

function Chess.Pieces.isLifted(tableId, square)
    return _lifted[tableId] and _lifted[tableId][square] == true
end

AddEventHandler('chess:client:tableRemoved', function(id)
    Chess.Pieces.clear(id)
end)

AddEventHandler('onResourceStop', function(resourceName)
    if GetCurrentResourceName() ~= resourceName then return end
    local seen = {}
    local active = {}
    for id in pairs(_onBoard) do
        if not seen[id] then seen[id] = true; active[#active + 1] = id end
    end
    for id in pairs(_tray) do
        if not seen[id] then seen[id] = true; active[#active + 1] = id end
    end
    for _, id in ipairs(active) do
        Chess.Pieces.clear(id)
    end
end)

if Config.Debug then
    RegisterCommand('rc_demoboard', function()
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
            print('[Chess] rc_demoboard: no rendered table nearby')
            return
        end
        Chess.Pieces.render(tableId, Engine.new())
    end, false)
end
