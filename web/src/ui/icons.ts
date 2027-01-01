// Small SVG drawings that stand in for the SF Symbols the app uses (moonphase.*, sun.max.fill,
// arrow.up/down, chevron.up/down, ellipsis.circle, gear and so on), drawn to look the same.

export function moonPhaseSvg(paksha: 'shukla' | 'krishna', illumination: number, size = 22): string {
  // MoonPhaseView's thresholds decide which of the seven pictures is shown.
  let lit: number // share of the disc lit, as the SF Symbol draws it
  if (illumination < 0.05) lit = 0
  else if (illumination > 0.95) lit = 1
  else if (illumination < 0.35) lit = 0.25
  else if (illumination < 0.65) lit = 0.5
  else lit = 0.75
  const r = 9
  const c = 11
  let shape = ''
  if (lit === 1) shape = `<circle cx="${c}" cy="${c}" r="${r}" fill="currentColor"/>`
  else if (lit > 0) {
    // Lit from the right-hand limb (waxing); the terminator is half an ellipse.
    const rx = Math.abs(1 - 2 * lit) * r
    const sweep = lit < 0.5 ? 0 : 1
    shape = `<path d="M${c} ${c - r} A${r} ${r} 0 0 1 ${c} ${c + r} A${rx} ${r} 0 0 ${sweep} ${c} ${c - r}Z" fill="currentColor"/>`
  }
  const flip = paksha === 'krishna' ? ` transform="translate(${2 * c} 0) scale(-1 1)"` : ''
  return `<svg class="moon" width="${size}" height="${size}" viewBox="0 0 22 22" aria-hidden="true">
    <circle cx="${c}" cy="${c}" r="${r}" fill="rgba(255,255,255,0.18)" stroke="currentColor" stroke-width="1.4"/>
    <g${flip}>${shape}</g></svg>`
}

export function chevronSvg(direction: 'up' | 'down', size = 10): string {
  const d = direction === 'up' ? 'M2 7 L6 3 L10 7' : 'M2 3 L6 7 L10 3'
  return `<svg width="${size}" height="${size}" viewBox="0 0 12 10" aria-hidden="true"><path d="${d}" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"/></svg>`
}

export function arrowSvg(direction: 'up' | 'down', size: number): string {
  const d = direction === 'up' ? 'M8 14 V2 M3 7 L8 2 L13 7' : 'M8 2 V14 M3 9 L8 14 L13 9'
  return `<svg width="${size}" height="${size}" viewBox="0 0 16 16" aria-hidden="true"><path d="${d}" fill="none" stroke="currentColor" stroke-width="2.4" stroke-linecap="round" stroke-linejoin="round"/></svg>`
}

export function sunSvg(size: number): string {
  let rays = ''
  for (let i = 0; i < 8; i++) {
    const a = (i * Math.PI) / 4
    const x1 = 12 + Math.cos(a) * 7.6
    const y1 = 12 + Math.sin(a) * 7.6
    const x2 = 12 + Math.cos(a) * 10.6
    const y2 = 12 + Math.sin(a) * 10.6
    rays += `<line x1="${x1.toFixed(2)}" y1="${y1.toFixed(2)}" x2="${x2.toFixed(2)}" y2="${y2.toFixed(2)}"/>`
  }
  return `<svg width="${size}" height="${size}" viewBox="0 0 24 24" aria-hidden="true">
    <circle cx="12" cy="12" r="5" fill="currentColor"/>
    <g stroke="currentColor" stroke-width="2" stroke-linecap="round">${rays}</g></svg>`
}

export const ELLIPSIS_CIRCLE = `<svg width="26" height="26" viewBox="0 0 26 26" aria-hidden="true">
  <circle cx="13" cy="13" r="11" fill="none" stroke="currentColor" stroke-width="1.8"/>
  <circle cx="8" cy="13" r="1.6" fill="currentColor"/><circle cx="13" cy="13" r="1.6" fill="currentColor"/><circle cx="18" cy="13" r="1.6" fill="currentColor"/></svg>`

export const GEAR = `<svg width="20" height="20" viewBox="0 0 24 24" aria-hidden="true"><path fill="currentColor" d="M12 8.5a3.5 3.5 0 1 0 0 7 3.5 3.5 0 0 0 0-7zm9.4 4.9-.1-2.8-2.2-.6a7.4 7.4 0 0 0-.8-1.8l1.1-2-2-2-2 1.1c-.6-.3-1.2-.6-1.8-.8l-.6-2.2h-2.8l-.6 2.2c-.6.2-1.2.5-1.8.8l-2-1.1-2 2 1.1 2c-.3.6-.6 1.2-.8 1.8l-2.2.6v2.8l2.2.6c.2.6.5 1.2.8 1.8l-1.1 2 2 2 2-1.1c.6.3 1.2.6 1.8.8l.6 2.2h2.8l.6-2.2c.6-.2 1.2-.5 1.8-.8l2 1.1 2-2-1.1-2c.3-.6.6-1.2.8-1.8z"/></svg>`
export const INFO = `<svg width="20" height="20" viewBox="0 0 24 24" aria-hidden="true"><circle cx="12" cy="12" r="10" fill="none" stroke="currentColor" stroke-width="2"/><path d="M12 11v6M12 7.5v.5" stroke="currentColor" stroke-width="2.2" stroke-linecap="round"/></svg>`
export const QUESTION = `<svg width="20" height="20" viewBox="0 0 24 24" aria-hidden="true"><circle cx="12" cy="12" r="10" fill="none" stroke="currentColor" stroke-width="2"/><path d="M9.2 9.3a2.9 2.9 0 1 1 4.1 2.6c-.8.4-1.3 1-1.3 1.9v.4M12 17.2v.3" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round"/></svg>`
export const FLAG = `<svg width="20" height="20" viewBox="0 0 24 24" aria-hidden="true"><path d="M5 21V4M5 4h11l-2 4 2 4H5" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"/></svg>`
export const GLOBE = `<svg width="20" height="20" viewBox="0 0 24 24" aria-hidden="true"><circle cx="12" cy="12" r="10" fill="none" stroke="currentColor" stroke-width="1.8"/><path d="M2 12h20M12 2c3 3.2 3 16.8 0 20M12 2c-3 3.2-3 16.8 0 20" fill="none" stroke="currentColor" stroke-width="1.6"/></svg>`
export const CHECK = `<svg width="16" height="16" viewBox="0 0 16 16" aria-hidden="true"><path d="M3 8.5l3.2 3.2L13 4.5" fill="none" stroke="currentColor" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round"/></svg>`
