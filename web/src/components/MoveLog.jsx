import React, { useRef, useEffect } from 'react'
import { useT } from '../LocaleContext.jsx'

// moves: flat ply array - white at even indices, black at odd
export default function MoveLog({ moves }) {
  const t = useT()
  const bottomRef = useRef(null)

  useEffect(() => {
    if (bottomRef.current) {
      bottomRef.current.scrollIntoView({ behavior: 'auto' })
    }
  }, [moves])

  if (!moves || moves.length === 0) return null

  const pairs = []
  for (let i = 0; i < moves.length; i += 2) {
    pairs.push([moves[i], moves[i + 1]])
  }

  const MAX_PAIRS = 6
  const start   = Math.max(0, pairs.length - MAX_PAIRS)
  const visible = pairs.slice(start)
  const startNum = start + 1

  return (
    <div className="movelog-panel" aria-hidden="true">
      <div className="movelog-title">{t('movelog_title', 'Moves')}</div>
      <div className="movelog-rows">
        {visible.map((pair, idx) => (
          <div key={startNum + idx} className="movelog-row">
            <span className="movelog-num">{startNum + idx}.</span>
            <span className="movelog-ply">{pair[0]}</span>
            {pair[1] !== undefined && (
              <span className="movelog-ply">{pair[1]}</span>
            )}
          </div>
        ))}
        <div ref={bottomRef} />
      </div>
    </div>
  )
}
