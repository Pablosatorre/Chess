import { useCallback, useRef } from 'react'

// sustained tone: quick attack, linear decay
function scheduleNote(ctx, freq, type, startTime, duration, peak) {
  const osc  = ctx.createOscillator()
  const gain = ctx.createGain()
  osc.connect(gain)
  gain.connect(ctx.destination)

  osc.type = type
  osc.frequency.setValueAtTime(freq, startTime)

  const atk = Math.min(0.008, duration * 0.12)
  gain.gain.setValueAtTime(0, startTime)
  gain.gain.linearRampToValueAtTime(peak, startTime + atk)
  gain.gain.linearRampToValueAtTime(0,    startTime + duration)

  osc.start(startTime)
  osc.stop(startTime + duration + 0.02)
}

// pitch glide from f0 to f1 over `duration`
function scheduleGlide(ctx, f0, f1, type, startTime, duration, peak) {
  const osc  = ctx.createOscillator()
  const gain = ctx.createGain()
  osc.connect(gain)
  gain.connect(ctx.destination)

  osc.type = type
  osc.frequency.setValueAtTime(f0, startTime)
  osc.frequency.linearRampToValueAtTime(f1, startTime + duration)

  const atk = 0.01
  gain.gain.setValueAtTime(0, startTime)
  gain.gain.linearRampToValueAtTime(peak, startTime + atk)
  gain.gain.linearRampToValueAtTime(0,    startTime + duration)

  osc.start(startTime)
  osc.stop(startTime + duration + 0.02)
}

const SOUNDS = {
  open: (ctx, vol, t) =>
    scheduleGlide(ctx, 660, 880, 'sine', t, 0.18, 0.22 * vol),

  select: (ctx, vol, t) =>
    scheduleNote(ctx, 900, 'square', t, 0.06, 0.15 * vol),

  grab: (ctx, vol, t) =>
    scheduleNote(ctx, 680, 'square', t, 0.07, 0.15 * vol),

  move: (ctx, vol, t) =>
    scheduleNote(ctx, 220, 'triangle', t, 0.14, 0.30 * vol),

  capture: (ctx, vol, t) => {
    scheduleNote(ctx, 560, 'square', t,        0.07, 0.22 * vol)
    scheduleNote(ctx, 900, 'square', t + 0.07, 0.06, 0.18 * vol)
  },

  check: (ctx, vol, t) =>
    scheduleNote(ctx, 880, 'sawtooth', t, 0.22, 0.18 * vol),

  win: (ctx, vol, t) => {
    scheduleNote(ctx, 523, 'sine', t,        0.12, 0.22 * vol)  // C5
    scheduleNote(ctx, 659, 'sine', t + 0.11, 0.12, 0.22 * vol)  // E5
    scheduleNote(ctx, 784, 'sine', t + 0.22, 0.20, 0.28 * vol)  // G5
  },

  lose: (ctx, vol, t) =>
    scheduleGlide(ctx, 440, 220, 'sine', t, 0.36, 0.20 * vol),
}

export function useSound() {
  const ctxRef = useRef(null)

  function getCtx() {
    if (!ctxRef.current) {
      try {
        ctxRef.current = new (window.AudioContext || window.webkitAudioContext)()
      } catch (_) {
        return null
      }
    }
    const ctx = ctxRef.current
    if (ctx.state === 'suspended') {
      ctx.resume().catch(() => {})
    }
    return ctx
  }

  const play = useCallback((name, volume = 0.5) => {
    const recipe = SOUNDS[name]
    if (!recipe) return
    const ctx = getCtx()
    if (!ctx) return
    const vol = Math.max(0, Math.min(1, typeof volume === 'number' ? volume : 0.5))
    try {
      recipe(ctx, vol, ctx.currentTime)
    } catch (_) {
      // AudioContext may be closed mid-flight on resource teardown - swallow.
    }
  }, [])

  return { play }
}
