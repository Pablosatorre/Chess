Framework = {}

local _kind

if GetResourceState('es_extended') == 'started' then
    _kind = 'esx'
elseif GetResourceState('qb-core') == 'started' then
    _kind = 'qbcore'
else
    _kind = 'standalone'
end

Framework.kind = _kind
Framework.bettingAvailable = (_kind ~= 'standalone')

local function licenseOf(src)
    local id = GetPlayerIdentifierByType(src, 'license')
    if id and id ~= '' then return id end
    for i = 0, (GetNumPlayerIdentifiers(src) or 0) - 1 do
        local ident = GetPlayerIdentifier(src, i)
        if ident then return ident end
    end
    return 'unknown:' .. tostring(src)
end

if _kind == 'esx' then
    local ESX = exports['es_extended']:getSharedObject()

    local function esxAcc(account)
        return (account == 'bank') and 'bank' or 'money'
    end

    function Framework.getMoney(src, account)
        local xPlayer = ESX.GetPlayerFromId(src)
        if not xPlayer then return 0 end
        local acc = xPlayer.getAccount(esxAcc(account))
        return (acc and acc.money) or 0
    end

    function Framework.removeMoney(src, account, amount)
        local xPlayer = ESX.GetPlayerFromId(src)
        if not xPlayer then return false end
        local accName = esxAcc(account)
        local acc = xPlayer.getAccount(accName)
        if not acc or acc.money < amount then return false end
        xPlayer.removeAccountMoney(accName, amount)
        return true
    end

    function Framework.addMoney(src, account, amount)
        local xPlayer = ESX.GetPlayerFromId(src)
        if not xPlayer then return false end
        xPlayer.addAccountMoney(esxAcc(account), amount)
        return true
    end

    function Framework.getIdentifier(src)
        local xPlayer = ESX.GetPlayerFromId(src)
        if not xPlayer then return licenseOf(src) end
        return xPlayer.identifier or licenseOf(src)
    end

    function Framework.getName(src)
        local xPlayer = ESX.GetPlayerFromId(src)
        if not xPlayer then return GetPlayerName(src) or tostring(src) end
        if xPlayer.getName then
            local ok, name = pcall(function() return xPlayer.getName() end)
            if ok and name and name ~= '' then return name end
        end
        return GetPlayerName(src) or tostring(src)
    end

elseif _kind == 'qbcore' then
    local QB = exports['qb-core']:GetCoreObject()

    function Framework.getMoney(src, account)
        local Player = QB.Functions.GetPlayer(src)
        if not Player then return 0 end
        local money = Player.PlayerData and Player.PlayerData.money
        if not money then return 0 end
        return money[account] or 0
    end

    function Framework.removeMoney(src, account, amount)
        local Player = QB.Functions.GetPlayer(src)
        if not Player then return false end
        local money = Player.PlayerData and Player.PlayerData.money
        if not money then return false end
        if (money[account] or 0) < amount then return false end
        Player.Functions.RemoveMoney(account, amount, 'chess')
        return true
    end

    function Framework.addMoney(src, account, amount)
        local Player = QB.Functions.GetPlayer(src)
        if not Player then return false end
        Player.Functions.AddMoney(account, amount, 'chess')
        return true
    end

    function Framework.getIdentifier(src)
        local Player = QB.Functions.GetPlayer(src)
        if not Player then return licenseOf(src) end
        return (Player.PlayerData and Player.PlayerData.citizenid) or licenseOf(src)
    end

    function Framework.getName(src)
        local Player = QB.Functions.GetPlayer(src)
        if not Player then return GetPlayerName(src) or tostring(src) end
        local charinfo = Player.PlayerData and Player.PlayerData.charinfo
        if charinfo and charinfo.firstname then
            local last = charinfo.lastname or ''
            if last ~= '' then
                return charinfo.firstname .. ' ' .. last
            end
            return charinfo.firstname
        end
        return GetPlayerName(src) or tostring(src)
    end

else
    -- no framework;

    function Framework.getMoney(src, account)
        return 0
    end

    function Framework.removeMoney(src, account, amount)
        return false
    end

    function Framework.addMoney(src, account, amount)
        return false
    end

    function Framework.getIdentifier(src)
        return licenseOf(src)
    end

    function Framework.getName(src)
        return GetPlayerName(src) or tostring(src)
    end
end

if Config and Config.Debug then
    print(('[Chess] Framework: kind=%s bettingAvailable=%s'):format(Framework.kind, tostring(Framework.bettingAvailable)))
end
