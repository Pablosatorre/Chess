import React, { useState, useCallback } from 'react'
import { useT } from '../LocaleContext.jsx'

export default function BetPanel({ betting, onBetChange, onValidityChange }) {
  const t = useT()
  const [active, setActive] = useState(false)
  const [amount, setAmount] = useState(betting.min || 100)
  const [account, setAccount] = useState((betting.accounts && betting.accounts[0]) || 'cash')

  const min = betting.min || 0
  const max = betting.max || Infinity
  const isValid = amount >= min && amount <= max

  const push = useCallback(
    (nextActive, nextAmount, nextAccount) => {
      const valid = nextAmount >= min && nextAmount <= max
      onBetChange(nextActive && valid ? { amount: nextAmount, account: nextAccount } : null)
      if (onValidityChange) {
        onValidityChange(!nextActive || valid)
      }
    },
    [min, max, onBetChange, onValidityChange]
  )

  function handleToggle() {
    const next = !active
    setActive(next)
    push(next, amount, account)
  }

  function handlePreset(p) {
    setAmount(p)
    push(active, p, account)
  }

  function handleInput(val) {
    const num = parseInt(val, 10)
    const safe = isNaN(num) ? 0 : num
    setAmount(safe)
    push(active, safe, account)
  }

  function handleAccount(acc) {
    setAccount(acc)
    push(active, amount, acc)
  }

  const currency = t('lobby_bet_currency', '$')

  const ACCOUNT_LABELS = {
    cash: t('lobby_bet_account_cash', 'Cash'),
    bank: t('lobby_bet_account_bank', 'Bank'),
  }

  return (
    <div className="bet-panel">
      <button
        className={'bet-toggle' + (active ? ' active' : '')}
        onClick={handleToggle}
        type="button"
      >
        <span className="bet-toggle-icon" aria-hidden="true">
          {active ? '◈' : '◇'}
        </span>
        {t('lobby_bet_toggle', 'Play for money')}
      </button>

      {active && (
        <div className="bet-body">
          {betting.presets && betting.presets.length > 0 && (
            <div className="bet-presets">
              {betting.presets.map((p) => (
                <button
                  key={p}
                  type="button"
                  className={'bet-preset' + (amount === p ? ' active' : '')}
                  onClick={() => handlePreset(p)}
                >
                  {currency}{p.toLocaleString()}
                </button>
              ))}
            </div>
          )}

          <div className="bet-input-row">
            <span className="bet-currency">{currency}</span>
            <input
              className={'bet-input' + (!isValid ? ' invalid' : '')}
              type="number"
              min={min}
              max={max}
              value={amount}
              onChange={(e) => handleInput(e.target.value)}
            />
          </div>

          {!isValid && (
            <p className="bet-error">
              {t('lobby_bet_error', 'Amount must be between $%s and $%s')
                .replace('%s', min.toLocaleString())
                .replace('%s', max.toLocaleString())}
            </p>
          )}

          {betting.accounts && betting.accounts.length > 1 && (
            <div className="bet-accounts">
              {betting.accounts.map((acc) => (
                <button
                  key={acc}
                  type="button"
                  className={'seg-btn' + (account === acc ? ' active' : '')}
                  onClick={() => handleAccount(acc)}
                >
                  {ACCOUNT_LABELS[acc] || acc.charAt(0).toUpperCase() + acc.slice(1)}
                </button>
              ))}
            </div>
          )}
        </div>
      )}
    </div>
  )
}
