import React, { useState } from 'react'
import { useNuiEvent } from './hooks/useNuiEvent.js'
import { useSound } from './hooks/useSound.js'
import { LocaleContext } from './LocaleContext.jsx'
import Lobby from './components/Lobby.jsx'
import Hud from './components/Hud.jsx'
import PromotionPicker from './components/PromotionPicker.jsx'
import ResultScreen from './components/ResultScreen.jsx'

export default function App() {
  const { play } = useSound()
  const [view, setView] = useState(null)
  const [lobbyData, setLobbyData] = useState(null)
  const [hudData, setHudData] = useState(null)
  const [promoteColor, setPromoteColor] = useState(null)
  const [resultData, setResultData] = useState(null)
  const [strings, setStrings] = useState({})

  useNuiEvent('locale', (msg) => {
    if (msg.strings) setStrings(msg.strings)
  })

  useNuiEvent('openLobby', (msg) => {
    setLobbyData(msg)
    setView('lobby')
  })

  useNuiEvent('showHud', (msg) => {
    setHudData(msg)
    setView((prev) => (prev === 'promote' || prev === 'result' ? prev : 'game'))
  })

  useNuiEvent('askPromotion', (msg) => {
    setPromoteColor(msg.color)
    setView('promote')
  })

  useNuiEvent('gameOver', (msg) => {
    setResultData(msg)
    setView('result')
  })

  useNuiEvent('sound', (msg) => {
    play(msg.name, msg.volume)
  })

  useNuiEvent('hide', () => {
    setView(null)
    setLobbyData(null)
    setHudData(null)
    setPromoteColor(null)
    setResultData(null)
  })

  const showHud = (view === 'game' || view === 'promote') && hudData != null

  return (
    <LocaleContext.Provider value={strings}>
      <div className="nui-root">
        {showHud && <Hud {...hudData} />}

        {view === 'lobby' && lobbyData && (
          <Lobby betting={lobbyData.betting} />
        )}

        {view === 'promote' && (
          <PromotionPicker
            color={promoteColor}
            onClose={() => setView('game')}
          />
        )}

        {view === 'result' && resultData && (
          <ResultScreen {...resultData} />
        )}
      </div>
    </LocaleContext.Provider>
  )
}
