import React from 'react'
import wK from '../assets/pieces/wK.svg'
import wQ from '../assets/pieces/wQ.svg'
import wR from '../assets/pieces/wR.svg'
import wB from '../assets/pieces/wB.svg'
import wN from '../assets/pieces/wN.svg'
import wP from '../assets/pieces/wP.svg'
import bK from '../assets/pieces/bK.svg'
import bQ from '../assets/pieces/bQ.svg'
import bR from '../assets/pieces/bR.svg'
import bB from '../assets/pieces/bB.svg'
import bN from '../assets/pieces/bN.svg'
import bP from '../assets/pieces/bP.svg'

// type: 1=pawn 2=rook 3=knight 4=bishop 5=queen 6=king  |  color: 'w'|'b'
const SRC = {
  w: { 6: wK, 5: wQ, 2: wR, 4: wB, 3: wN, 1: wP },
  b: { 6: bK, 5: bQ, 2: bR, 4: bB, 3: bN, 1: bP },
}

export default function Piece({ color, type, className = '' }) {
  const src = SRC[color] && SRC[color][type]
  if (!src) return null
  return (
    <img
      className={`piece piece-${color === 'w' ? 'light' : 'dark'} ${className}`}
      src={src}
      alt=""
      draggable="false"
    />
  )
}
