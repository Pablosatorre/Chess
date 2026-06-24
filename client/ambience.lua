Chess = Chess or {}
Chess.Ambience = {}

local _active = false
local _enabled = false

-- Returns true when `hour` falls inside the configured night window.
-- Handles midnight wrap: e.g. startHour=20, endHour=6 → active 20:00–06:00.
local function isNight(hour)
    local s = Config.Spotlight.startHour
    local e = Config.Spotlight.endHour
    if s > e then
        return hour >= s or hour < e
    else
        return hour >= s and hour < e
    end
end

CreateThread(function()
    Wait(500)

    _enabled = Config.Spotlight and Config.Spotlight.enable or false

    while true do
        _active = _enabled and isNight(GetClockHours())
        Wait(4000)
    end
end)

CreateThread(function()
    while true do
        if _active then
            local col = Config.Spotlight.color
            local r, g, b = col[1], col[2], col[3]
            local distance = Config.Spotlight.range
            local brightness = Config.Spotlight.brightness

            for i = 1, #Config.Tables do
                local t = Chess.Tables.getRendered(i)
                if t and DoesEntityExist(t.board) then
                    local pos = GetEntityCoords(t.board, false)
                    DrawSpotLight(pos.x, pos.y, pos.z + 2.5, 0.0, 0.0, -1.0, r, g, b, distance, brightness, 1.0, 22.0, 3.5)
                end
            end

            Wait(0)
        else
            Wait(2000)
        end
    end
end)

AddEventHandler('onResourceStop', function(resourceName)
    if GetCurrentResourceName() ~= resourceName then return end

    _enabled = false
    _active = false
end)

if Config.Debug then
    print('[Chess] ambience.lua loaded - spotlight ' .. (Config.Spotlight.enable and 'enabled' or 'disabled') .. ' (' .. Config.Spotlight.startHour .. 'h–' .. Config.Spotlight.endHour .. 'h)')
end
