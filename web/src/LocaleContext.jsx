import { createContext, useContext } from 'react'

// Locale strings pushed from nui.lua on chess:seated.
// Empty default keeps t() returning English fallbacks until the message arrives.
export const LocaleContext = createContext({})

// t('key', 'Fallback')
export function useT() {
  const strings = useContext(LocaleContext)
  return function t(key, fallback) {
    if (strings && strings[key] !== undefined) return strings[key]
    return fallback !== undefined ? fallback : key
  }
}
