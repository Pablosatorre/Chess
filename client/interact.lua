Chess = Chess or {}

local OPEN_KEY <const> = 38    -- INPUT_PICKUP (E)
local REACH <const> = 2.2   -- metres from the table centre

local function drawHint(coords, text)
    SetDrawOrigin(coords.x, coords.y, coords.z, 0)
    SetTextFont(4)
    SetTextScale(0.38, 0.38)
    SetTextProportional(true)
    SetTextCentre(true)
    SetTextColour(255, 255, 255, 215)
    SetTextOutline()
    SetTextEntry('STRING')
    AddTextComponentString(text)
    DrawText(0.0, 0.0)
    ClearDrawOrigin()
end

local function busy()
    if Chess.Seating and Chess.Seating.getCurrent() then return true end
    if Chess.Spectate and Chess.Spectate.isSpectating() then return true end
    if Chess.NUI and Chess.NUI.isOpen() then return true end
    return false
end

CreateThread(function()
    while true do
        local wait = 700
        if Chess.Tables and not busy() then
            local me = GetEntityCoords(PlayerPedId())
            for i = 1, #Config.Tables do
                if Chess.Tables.isRendered(i) then
                    local r = Chess.Tables.getRendered(i)
                    if r and r.table and DoesEntityExist(r.table) then
                        local tc = GetEntityCoords(r.table)
                        if #(me - tc) < REACH then
                            wait = 0
                            drawHint(vector3(tc.x, tc.y, tc.z + 0.75), 'Press ~b~E~w~ to play chess')
                            if IsControlJustPressed(0, OPEN_KEY) then
                                Chess.NUI.openLobby(i)
                            end
                            break
                        end
                    end
                end
            end
        end
        Wait(wait)
    end
end)
