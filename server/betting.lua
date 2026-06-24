Betting = {}

function Betting.resolveStake(betW, betB)
    local cfg = Config.Betting

    if not cfg.enabled then
        return 0, cfg.account
    end
    if not Framework.bettingAvailable then
        return 0, cfg.account
    end

    local amtW = (betW and betW.amount) or 0
    local amtB = (betB and betB.amount) or 0

    if amtW <= 0 or amtB <= 0 then
        return 0, cfg.account
    end

    local stake = math.min(amtW, amtB)
    if stake < cfg.min then
        return 0, cfg.account
    end
    stake = math.min(stake, cfg.max)

    local account = (betW and betW.account) or cfg.account
    if account ~= 'cash' and account ~= 'bank' then
        account = cfg.account
    end

    return stake, account
end

function Betting.open(tableId, srcW, srcB, stake, account)
    if stake <= 0 then return false end

    local sess = RCSessions.get(tableId)
    if not sess then return false end

    if not Framework.removeMoney(srcW, account, stake) then
        return false
    end

    if not Framework.removeMoney(srcB, account, stake) then
        Framework.addMoney(srcW, account, stake)
        return false
    end

    RCSessions.setBet(tableId, {
        stake   = stake,
        account = account,
        pot     = stake * 2,
        settled = false,
    })

    return true
end

-- second call for the same tableId is a safe no-op.
function Betting.settle(tableId, result)
    local sess = RCSessions.get(tableId)
    if not sess or not sess.bet or sess.bet.stake <= 0 then return 0 end

    if sess.bet.settled then return 0 end
    sess.bet.settled = true  -- set FIRST before any money ops

    local bet = sess.bet
    local account = bet.account
    local pot = bet.pot
    local stake = bet.stake
    local rake = math.floor(pot * Config.Betting.rakePercent / 100)
    local payout = pot - rake

    local srcW = (type(sess.seats.w) == 'number') and sess.seats.w or nil
    local srcB = (type(sess.seats.b) == 'number') and sess.seats.b or nil

    if result == 'draw' then
        if srcW then
            if not Framework.addMoney(srcW, account, stake) then
                print(('[Chess] WARNING: failed to pay %d to src %s (account %s) - they may have disconnected; manual compensation may be needed'):format(stake, tostring(srcW), account))
            end
        end
        if srcB then
            if not Framework.addMoney(srcB, account, stake) then
                print(('[Chess] WARNING: failed to pay %d to src %s (account %s) - they may have disconnected; manual compensation may be needed'):format(stake, tostring(srcB), account))
            end
        end
        return 0

    elseif result == 'white' then
        if srcW then
            if not Framework.addMoney(srcW, account, payout) then
                print(('[Chess] WARNING: failed to pay %d to src %s (account %s) - they may have disconnected; manual compensation may be needed'):format(payout, tostring(srcW), account))
            end
        end
        return payout

    elseif result == 'black' then
        if srcB then
            if not Framework.addMoney(srcB, account, payout) then
                print(('[Chess] WARNING: failed to pay %d to src %s (account %s) - they may have disconnected; manual compensation may be needed'):format(payout, tostring(srcB), account))
            end
        end
        return payout
    end

    return 0
end

function Betting.refundAll(tableId)
    local sess = RCSessions.get(tableId)
    if not sess or not sess.bet or sess.bet.stake <= 0 then return end

    if sess.bet.settled then return end
    sess.bet.settled = true  -- set FIRST

    local bet = sess.bet
    local account = bet.account
    local stake = bet.stake

    local srcW = (type(sess.seats.w) == 'number') and sess.seats.w or nil
    local srcB = (type(sess.seats.b) == 'number') and sess.seats.b or nil

    if srcW then
        if not Framework.addMoney(srcW, account, stake) then
            print(('[Chess] WARNING: failed to pay %d to src %s (account %s) - they may have disconnected; manual compensation may be needed'):format(stake, tostring(srcW), account))
        end
    end
    if srcB then
        if not Framework.addMoney(srcB, account, stake) then
            print(('[Chess] WARNING: failed to pay %d to src %s (account %s) - they may have disconnected; manual compensation may be needed'):format(stake, tostring(srcB), account))
        end
    end
end
