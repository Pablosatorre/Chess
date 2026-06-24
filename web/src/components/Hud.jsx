import React from 'react'
import MoveLog from './MoveLog.jsx'
import Piece from './Piece.jsx'
import { useT } from '../LocaleContext.jsx'

const VALUES = { 1: 1, 2: 5, 3: 3, 4: 3, 5: 9 }
const ORDER  = [5, 2, 4, 3, 1]

function CapturedGroup({ glyphColor, typeList }) {
  const counts = {}
  for (const t of (typeList || [])) counts[t] = (counts[t] || 0) + 1
  const tokens = ORDER.filter((t) => counts[t])
  return tokens.map((t) => (
    <span key={t} className="cap-item">
      <Piece color={glyphColor} type={t} className="cap-piece-img" />
      {counts[t] > 1 && <span className="cap-count">×{counts[t]}</span>}
    </span>
  ))
}

// Last two moves of one side. parity 0 = white plies (even indices), 1 = black (odd).
function lastTwo(moves, parity) {
  const out = []
  for (let i = parity; i < (moves || []).length; i += 2) out.push(moves[i])
  return out.slice(-2)
}

export default function Hud({ turn, myColor, white, black, status, inCheck, captured, moves, spectator }) {
  const t = useT()
  const isMyTurn = turn === myColor
  const isOver   = status && status !== 'playing'

  const STATUS_LABEL = {
    checkmate: t('hud_checkmate', 'Checkmate'),
    stalemate: t('hud_stalemate', 'Stalemate'),
    draw:      t('hud_draw',      'Draw'),
  }

  const cap = captured || {}
  const blackTook = cap.w || []   // white pieces black has captured
  const whiteTook = cap.b || []   // black pieces white has captured
  const adv = whiteTook.reduce((s, x) => s + (VALUES[x] || 0), 0)
            - blackTook.reduce((s, x) => s + (VALUES[x] || 0), 0)

  const blackRecent = lastTwo(moves, 1)
  const whiteRecent = lastTwo(moves, 0)
  const showRecent  = !spectator && moves && moves.length > 0

  return (
    <div className="hud">
      <div className="hud-card">

        <div className="hud-inner">
          <div className="hud-player">
            <Piece color="b" type={6} className="chip-piece" />
            <span className="player-name">{black || t('hud_black', 'Black')}</span>
          </div>

          <div className="hud-center">
            {isOver ? (
              <div className="status-banner">{STATUS_LABEL[status] || status}</div>
            ) : (
              <div className={'turn-indicator' + (isMyTurn ? ' my-turn' : '')}>
                {isMyTurn ? t('hud_your_move', 'Your move') : t('hud_opp_move', "Opponent's move")}
              </div>
            )}
            {inCheck && !isOver && <div className="check-banner">{t('hud_check', 'Check!')}</div>}
          </div>

          <div className="hud-player align-right">
            <span className="player-name">{white || t('hud_white', 'White')}</span>
            <Piece color="w" type={6} className="chip-piece" />
          </div>
        </div>

        <div className="hud-bottom">
          <div className="cap-side">
            <CapturedGroup glyphColor="w" typeList={blackTook} />
            {adv < 0 && <span className="cap-adv">+{-adv}</span>}
          </div>

          {showRecent && (
            <div className="hud-recent">
              <div className="recent-line">
                <Piece color="b" type={6} className="recent-piece" />
                {blackRecent.map((m, i) => <span key={i} className="recent-ply">{m}</span>)}
              </div>
              <div className="recent-line">
                <Piece color="w" type={6} className="recent-piece" />
                {whiteRecent.map((m, i) => <span key={i} className="recent-ply">{m}</span>)}
              </div>
            </div>
          )}

          <div className="cap-side align-right">
            {adv > 0 && <span className="cap-adv">+{adv}</span>}
            <CapturedGroup glyphColor="b" typeList={whiteTook} />
          </div>
        </div>

      </div>

      {spectator && <MoveLog moves={moves} />}
    </div>
  )
}
