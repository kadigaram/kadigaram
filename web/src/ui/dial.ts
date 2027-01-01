// The Nazhigai clock face, drawn to match the app's ClockDialView, ClockDialBackground,
// SudarshanaChakra and ClockDialDesign.copperPlate (kadigaram/ios/Kadigaram/UI/Components).
// Sizes are fractions of the dial's width, exactly as in the SwiftUI code.

import type { Ayana } from '../engine/astronomy'
import type { VedicTime } from '../engine/vedicTime'
import { arrowSvg, sunSvg } from './icons'

const GOLD = 'rgb(212,175,55)' // primaryGold
const BRONZE = 'rgb(184,115,51)' // accentBronze
const INDICATOR = 'rgb(255,215,0)' // indicatorColor
const NIGHT_GRAY = 'rgb(142,142,147)' // SwiftUI Color.gray

export interface DialState {
  vedicTime: VedicTime
  ayana: Ayana
  instant: number
  /** Time zone used for the 2-hourly labels (the phone's zone in the app). */
  timeZone: string
  nazhigaiLabel: string
  /** Caption under the running time, such as "since sunrise". */
  sinceSunriseLabel: string
}

export class Dial {
  readonly element: HTMLDivElement
  private canvas: HTMLCanvasElement
  private labels: HTMLDivElement
  private sphere: HTMLDivElement
  private center: HTMLDivElement
  private width = 0
  private lastLabelKey = ''

  constructor() {
    this.element = document.createElement('div')
    this.element.className = 'dial'
    this.element.innerHTML = `<canvas aria-hidden="true"></canvas><div class="dial-labels" aria-hidden="true"></div>
      <div class="dial-sphere" aria-hidden="true"></div><div class="dial-center"></div>`
    this.canvas = this.element.querySelector('canvas')!
    this.labels = this.element.querySelector('.dial-labels')!
    this.sphere = this.element.querySelector('.dial-sphere')!
    this.center = this.element.querySelector('.dial-center')!
    if (typeof ResizeObserver === 'function') new ResizeObserver(() => this.resize()).observe(this.element)
    else window.addEventListener('resize', () => this.resize())
  }

  private resize() {
    const w = this.element.clientWidth
    if (!w || w === this.width) return
    this.width = w
    this.element.style.setProperty('--w', `${w}px`)
    this.drawBackground()
    this.lastLabelKey = ''
    if (this.state) this.update(this.state)
  }

  /** ClockDialBackground: the Sudarshana Chakra behind the copper dial. Redrawn only on resize. */
  private drawBackground() {
    const w = this.width
    const dpr = window.devicePixelRatio || 1
    const chakra = w * 1.15
    const margin = w * 0.12 // room for the orange glow
    const size = chakra + 2 * margin
    this.canvas.style.width = `${size}px`
    this.canvas.style.height = `${size}px`
    this.canvas.style.left = `${(w - size) / 2}px`
    this.canvas.style.top = `${(w - size) / 2}px`
    this.canvas.width = Math.round(size * dpr)
    this.canvas.height = Math.round(size * dpr)
    const ctx = this.canvas.getContext('2d')
    if (!ctx) return
    ctx.scale(dpr, dpr)
    const c = size / 2

    // SudarshanaChakra(innerRadiusRatio: 0.625): 32 swirling flames with a hollow centre.
    const r = chakra / 2
    const inner = r * 0.625
    const n = 32
    const step = (2 * Math.PI) / n
    const at = (radius: number, angle: number): [number, number] => [c + radius * Math.cos(angle), c + radius * Math.sin(angle)]
    const path = new Path2D()
    path.moveTo(...at(inner, 0))
    for (let i = 0; i < n; i++) {
      const start = i * step
      const end = start + step
      const tip = start + step * 0.65
      const cp1 = at(inner + (r - inner) * 0.5, start + step * 0.3)
      const cp2 = at(inner + (r - inner) * 0.3, tip + step * 0.2)
      path.quadraticCurveTo(...cp1, ...at(r, tip))
      path.quadraticCurveTo(...cp2, ...at(inner, end))
    }
    path.closePath()
    path.moveTo(c + inner, c)
    path.arc(c, c, inner, 0, 2 * Math.PI, true)
    path.closePath()

    // AngularGradient deep red, orange, gold, orange, deep red, from 3 o'clock clockwise.
    const conic = typeof ctx.createConicGradient === 'function' ? ctx.createConicGradient(0, c, c) : null
    if (conic) {
      conic.addColorStop(0, 'rgb(204,51,0)')
      conic.addColorStop(0.25, 'rgb(255,102,0)')
      conic.addColorStop(0.5, 'rgb(255,204,0)')
      conic.addColorStop(0.75, 'rgb(255,102,0)')
      conic.addColorStop(1, 'rgb(204,51,0)')
    }
    ctx.save()
    ctx.shadowColor = 'rgb(255,165,0)'
    ctx.shadowBlur = 30 * (w / 340)
    // The app's flames read a little darker through the copper disc than a plain fill does.
    ctx.globalAlpha = 0.8
    ctx.fillStyle = conic ?? 'rgb(255,102,0)'
    ctx.fill(path, 'evenodd')
    ctx.restore()

    // ClockDialShape filled with the copper-plate radial gradient. In the app the dial's frame grows to
    // the chakra's size (1.15 × the dial width), so the gradient covers the flames: they show only as
    // warm streaks through its see-through middle, and as the orange glow round the edge.
    const radius = chakra / 2
    const gradient = ctx.createRadialGradient(c, c, 0, c, c, radius)
    gradient.addColorStop(0, 'rgba(184,115,51,0.3)')
    gradient.addColorStop(1, 'rgb(45,30,15)')
    ctx.fillStyle = gradient
    ctx.beginPath()
    ctx.arc(c, c, radius, 0, 2 * Math.PI)
    ctx.fill()
  }

  private state: DialState | null = null

  update(state: DialState) {
    this.state = state
    const vt = state.vedicTime
    // ClockDialViewModel.nazhigaiAngle
    const angle = vt.progressIndicatorAngle > 0 ? vt.progressIndicatorAngle : vt.percentElapsed * 360
    this.sphere.style.setProperty('--angle', `${angle}deg`)
    this.sphere.style.setProperty('--sphere-color', vt.isDaytime ? INDICATOR : NIGHT_GRAY)

    // ClockDialViewModel.calculateTimeLabels: every 2 hours from sunrise, in the phone's time zone.
    const elapsed = (state.instant - vt.sunrise) / 1000
    const dayDuration = vt.percentElapsed > 0.01 ? elapsed / vt.percentElapsed : 86400
    const fmt = new Intl.DateTimeFormat('en-GB', { timeZone: state.timeZone, hour: '2-digit', minute: '2-digit', hourCycle: 'h23' })
    const items: { angle: number; text: string }[] = []
    for (let i = 0; i < 12; i++) {
      const offset = i * 7200
      if (offset >= dayDuration) break
      items.push({ angle: (offset / dayDuration) * 360, text: fmt.format(vt.sunrise + offset * 1000) })
    }
    const key = items.map((i) => `${i.text}@${i.angle.toFixed(2)}`).join('|')
    if (key !== this.lastLabelKey) {
      this.lastLabelKey = key
      this.labels.innerHTML = items
        .map((i) => `<span style="--angle:${i.angle}deg">${i.text}</span>`)
        .join('')
    }

    // ClockDialViewModel.timeSinceSunriseText
    const seconds = Math.trunc((state.instant - vt.sunrise) / 1000)
    const two = (x: number) => String(x).padStart(2, '0')
    const since = seconds < 0 ? '00:00:00' : `${two(Math.floor(seconds / 3600))}:${two(Math.floor((seconds % 3600) / 60))}:${two(seconds % 60)}`
    const w = this.width || 300
    this.center.innerHTML = `
      ${state.ayana === 'uttarayanam' ? `<span class="ayana" title="Uttarayanam">${arrowSvg('up', w * 0.045)}</span>` : ''}
      <span class="sun">${sunSvg(w * 0.1)}</span>
      ${state.ayana === 'dakshinayanam' ? `<span class="ayana" title="Dakshinayanam">${arrowSvg('down', w * 0.045)}</span>` : ''}
      <span class="nazhigai-value">${two(vt.nazhigai)} : ${two(vt.vinazhigai)}</span>
      <span class="nazhigai-label">${escapeHtml(state.nazhigaiLabel)}</span>
      <span class="since">${since}</span>
      <span class="since-label">${escapeHtml(state.sinceSunriseLabel)}</span>`
  }
}

function escapeHtml(s: string): string {
  return s.replace(/[&<>"']/g, (ch) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' })[ch] as string)
}

export const DIAL_COLORS = { GOLD, BRONZE }
