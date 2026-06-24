import React from 'react'
import { fetchNui } from '../lib/nui.js'
import Piece from './Piece.jsx'
import { useT } from '../LocaleContext.jsx'

export default function ResultScreen({ result, reason, myColor, pot }) {
  const t = useT()
  const isDraw = result === 'draw'
  const isWin  = !isDraw && (
    (result === 'white' && myColor === 'w') ||
    (result === 'black' && myColor === 'b')
  )

  const headline = isDraw
    ? t('result_draw_headline', 'Draw')
    : isWin
    ? t('result_win_headline',  'You Win')
    : t('result_lose_headline', 'You Lose')

  // 'abandon' = pre-move quit; stakes refunded if any.
  const subline = reason === 'abandon'
    ? t('result_abandon_sub', 'Game abandoned - stake refunded')
    : reason || (
        isDraw
          ? t('result_draw_sub', 'Game over')
          : isWin
          ? t('result_win_sub',  'Congratulations')
          : t('result_lose_sub', 'Better luck next time')
      )

  const panelClass = 'panel result-panel ' + (isDraw ? 'draw' : isWin ? 'win' : 'lose')

  const potTemplate = isWin
    ? t('result_pot_won',   'You won $%s')
    : t('result_pot_label', 'Pot: $%s')

  function handleLeave() {
    fetchNui('closeUi', {})
  }

  // draw → black pawn, win → white queen, lose → black king
  const resultPieceColor = isDraw ? 'b' : isWin ? 'w' : 'b'
  const resultPieceType  = isDraw ? 1   : isWin ? 5   : 6

  return (
    <div className="overlay-center">
      <div className={panelClass}>
        <div className="result-glyph">
          <Piece color={resultPieceColor} type={resultPieceType} className="result-piece" />
        </div>
        <h1 className="result-headline">{headline}</h1>
        <p className="result-subline">{subline}</p>

        {pot != null && pot > 0 && (
          <div className="result-pot">
            {potTemplate.replace('%s', pot.toLocaleString())}
          </div>
        )}

        <div className="result-actions">
          <button className="btn-ghost result-rematch" disabled title="Coming soon">
            {t('result_rematch', 'Rematch')}
          </button>
          <button className="btn-primary" onClick={handleLeave}>
            {t('result_leave', 'Leave')}
          </button>
        </div>
      </div>
    </div>
  )
}
