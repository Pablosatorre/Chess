import React from 'react'
import { fetchNui } from '../lib/nui.js'
import { useT } from '../LocaleContext.jsx'
import Piece from './Piece.jsx'

// Piece type IDs match chess.lua: P=1 R=2 N=3 B=4 Q=5 K=6
const PIECES = [
  { key: 'promote_queen',  fallback: 'Queen',  type: 5 },
  { key: 'promote_rook',   fallback: 'Rook',   type: 2 },
  { key: 'promote_bishop', fallback: 'Bishop', type: 4 },
  { key: 'promote_knight', fallback: 'Knight', type: 3 },
]

export default function PromotionPicker({ color, onClose }) {
  const t = useT()

  function handlePick(pieceType) {
    fetchNui('promote', { piece: pieceType })
    if (onClose) onClose()
  }

  return (
    <div className="overlay-center">
      <div className="panel promotion-panel">
        <h2>{t('promote_title', 'Promote Pawn')}</h2>
        <div className="promotion-grid">
          {PIECES.map(({ key, fallback, type }) => (
            <button
              key={type}
              className="promo-btn"
              onClick={() => handlePick(type)}
            >
              <Piece color={color} type={type} className="promo-piece" />
              <span className="promo-label">{t(key, fallback)}</span>
            </button>
          ))}
        </div>
      </div>
    </div>
  )
}
