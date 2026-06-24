import { useEffect, useRef } from 'react'

export function useNuiEvent(action, handler) {
  const handlerRef = useRef(handler)
  handlerRef.current = handler

  useEffect(() => {
    function onMessage(event) {
      if (event.data && event.data.action === action) {
        handlerRef.current(event.data)
      }
    }
    window.addEventListener('message', onMessage)
    return () => window.removeEventListener('message', onMessage)
  }, [action])
}
