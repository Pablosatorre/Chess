import React, { useState, useCallback } from 'react'
import { fetchNui } from '../lib/nui.js'
import BetPanel from './BetPanel.jsx'
import Piece from './Piece.jsx'
import { useT } from '../LocaleContext.jsx'

const AI_LEVELS = ['easy', 'medium', 'hard']

export default function Lobby({ betting }) {
  const t = useT()
  const [mode, setMode] = useState('pvp')
  const [aiLevel, setAiLevel] = useState('medium')
  const [currentBet, setCurrentBet] = useState(null)
  const [betPanelValid, setBetPanelValid] = useState(true)

  const handleBetChange = useCallback((bet) => {
    setCurrentBet(bet)
  }, [])

  const handleBetValidityChange = useCallback((valid) => {
    setBetPanelValid(valid)
  }, [])

  function handlePlay() {
    const bet = (mode === 'pvp') ? currentBet : null
    fetchNui('lobbyChoice', {
      mode,
      aiLevel: mode === 'ai' ? aiLevel : null,
      bet,
    })
  }

  function handleSpectate() {
    fetchNui('spectateChoice', {})
  }

  function handleClose() {
    fetchNui('closeUi', {})
  }

  const showBetPanel = mode === 'pvp' && betting && betting.enabled
  const playDisabled = showBetPanel && !betPanelValid

  const LEVEL_LABELS = {
    easy:   t('lobby_easy',   'Easy'),
    medium: t('lobby_medium', 'Medium'),
    hard:   t('lobby_hard',   'Hard'),
  }

  return (
    <div className="panel lobby-panel">
      <div className="lobby-header">
        <Piece color="w" type={6} className="lobby-piece" />
        <h1>{t('lobby_title', 'Chess')}</h1>
      </div>

      <div className="lobby-modes">
        <button
          className={'mode-btn' + (mode === 'pvp' ? ' active' : '')}
          onClick={() => setMode('pvp')}
        >
          <span className="mode-icon"><Piece color="b" type={6} className="mode-piece" /></span>
          <div>
            <div className="mode-label">{t('lobby_pvp_label', 'Play a Friend')}</div>
            <div className="mode-sub">{t('lobby_pvp_sub', 'Versus local player')}</div>
          </div>
        </button>

        <button
          className={'mode-btn' + (mode === 'ai' ? ' active' : '')}
          onClick={() => setMode('ai')}
        >
          <span className="mode-icon"><Piece color="b" type={3} className="mode-piece" /></span>
          <div>
            <div className="mode-label">{t('lobby_ai_label', 'Play the Computer')}</div>
            <div className="mode-sub">{t('lobby_ai_sub', 'AI opponent')}</div>
          </div>
        </button>
      </div>

      {mode === 'ai' && (
        <div className="ai-difficulty">
          <span className="difficulty-label">{t('lobby_difficulty', 'Difficulty')}</span>
          <div className="segmented">
            {AI_LEVELS.map((lvl) => (
              <button
                key={lvl}
                className={'seg-btn' + (aiLevel === lvl ? ' active' : '')}
                onClick={() => setAiLevel(lvl)}
              >
                {LEVEL_LABELS[lvl]}
              </button>
            ))}
          </div>
        </div>
      )}

      {showBetPanel && (
        <BetPanel
          betting={betting}
          onBetChange={handleBetChange}
          onValidityChange={handleBetValidityChange}
        />
      )}

      <div className="lobby-actions">
        <button className="btn-primary" onClick={handlePlay} disabled={playDisabled}>
          {t('lobby_play', 'Play')}
        </button>
        <button className="btn-secondary" onClick={handleSpectate}>
          {t('lobby_spectate', 'Spectate')}
        </button>
        <button className="btn-ghost" onClick={handleClose}>
          {t('lobby_close', 'Close')}
        </button>
      </div>
    </div>
  )
}
