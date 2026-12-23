import './style.css'
import { appWord, LANGS, ui, type Lang, type UiKey } from './i18n'
import { computePanchangam, type Panchangam } from './panchangam'
import { browserTimeZone, CHENNAI, searchPlaces, type Place } from './places'
import { gitHubIssueLink, reportText, reportTitle } from './report'
import { isValidCoordinate } from './engine/solar'
import { addDays, isValidTimeZone, localParts, zonedTime } from './engine/zone'

declare const __APP_VERSION__: string

// ---------- state ----------

interface State {
  lang: Lang
  place: Place
  /** null follows the clock; otherwise a fixed instant. */
  fixed: number | null
}

const STORAGE_KEY = 'kadigaram-web'

function loadState(): State {
  const params = new URLSearchParams(location.search)
  let saved: Partial<State> = {}
  try {
    saved = JSON.parse(localStorage.getItem(STORAGE_KEY) ?? '{}')
  } catch {
    saved = {}
  }
  const langParam = params.get('lang') as Lang | null
  const browserLang = navigator.language.slice(0, 2) as Lang
  const lang: Lang = [langParam, saved.lang, browserLang].find((l): l is Lang => !!l && LANGS.some((x) => x.code === l)) ?? 'en'

  let place = saved.place && isPlace(saved.place) ? saved.place : CHENNAI
  const lat = Number(params.get('lat'))
  const lon = Number(params.get('lon'))
  const tz = params.get('tz')
  if (params.has('lat') && params.has('lon') && tz && isValidTimeZone(tz) && isValidCoordinate({ latitude: lat, longitude: lon })) {
    place = { name: params.get('name') || `${lat.toFixed(4)}, ${lon.toFixed(4)}`, latitude: lat, longitude: lon, timeZone: tz }
  }

  let fixed: number | null = null
  const date = params.get('date')
  if (date && /^\d{4}-\d{2}-\d{2}$/.test(date)) {
    const [y, m, d] = date.split('-').map(Number)
    const [h, mi] = (params.get('time') ?? '12:00').split(':').map(Number)
    fixed = zonedTime(y, m, d, h || 0, mi || 0, 0, place.timeZone)
  }
  return { lang, place, fixed }
}

function isPlace(p: Place): boolean {
  return typeof p.name === 'string' && isValidTimeZone(p.timeZone) && isValidCoordinate(p)
}

const state = loadState()

function save() {
  localStorage.setItem(STORAGE_KEY, JSON.stringify({ lang: state.lang, place: state.place }))
}

function instant(): number {
  return state.fixed ?? Date.now()
}

/** A link that opens the page at this place, date and time. */
function pageLink(p: Panchangam): string {
  const url = new URL(location.href)
  url.search = ''
  url.hash = ''
  const lp = localParts(p.instant, p.place.timeZone)
  const two = (n: number) => String(n).padStart(2, '0')
  url.searchParams.set('lat', p.place.latitude.toFixed(4))
  url.searchParams.set('lon', p.place.longitude.toFixed(4))
  url.searchParams.set('tz', p.place.timeZone)
  url.searchParams.set('name', p.place.name)
  url.searchParams.set('date', `${lp.year}-${two(lp.month)}-${two(lp.day)}`)
  url.searchParams.set('time', `${two(lp.hour)}:${two(lp.minute)}`)
  return url.toString()
}

// ---------- formatting ----------

const t = (key: UiKey) => ui(key, state.lang)
const w = (key: string) => appWord(key, state.lang)
const locale = () => (state.lang === 'en' ? 'en-GB' : state.lang === 'ta' ? 'ta-IN' : 'sa-IN')

function esc(s: string): string {
  return s.replace(/[&<>"']/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' })[c] as string)
}

function clock(ms: number, tz: string): string {
  return new Intl.DateTimeFormat('en-GB', { timeZone: tz, hour: '2-digit', minute: '2-digit', hourCycle: 'h23' }).format(ms)
}

/** "14:32", or "14:32, Tue 23 Dec" when it isn't on the day shown. */
function clockWithDay(ms: number, reference: number, tz: string): string {
  const a = localParts(ms, tz)
  const b = localParts(reference, tz)
  const time = clock(ms, tz)
  if (a.year === b.year && a.month === b.month && a.day === b.day) return time
  const day = new Intl.DateTimeFormat(locale(), { timeZone: tz, weekday: 'short', day: 'numeric', month: 'short' }).format(ms)
  return `${time}, ${day}`
}

function longDate(ms: number, tz: string): string {
  return new Intl.DateTimeFormat(locale(), { timeZone: tz, weekday: 'long', day: 'numeric', month: 'long', year: 'numeric' }).format(ms)
}

function hms(seconds: number): string {
  const s = Math.max(0, Math.floor(seconds))
  const two = (n: number) => String(n).padStart(2, '0')
  return `${two(Math.floor(s / 3600))}:${two(Math.floor((s % 3600) / 60))}:${two(s % 60)}`
}

// ---------- rendering ----------

const app = document.querySelector<HTMLDivElement>('#app')!

function renderShell() {
  document.documentElement.lang = state.lang
  const tzOptions = (Intl as unknown as { supportedValuesOf?: (k: string) => string[] }).supportedValuesOf?.('timeZone') ?? [browserTimeZone()]
  app.innerHTML = `
    <header>
      <img src="./icon-192.png" alt="" width="40" height="40" />
      <h1>${esc(t('title'))}</h1>
      <label class="lang"><span class="sr">${esc(t('language'))}</span>
        <select id="lang">${LANGS.map((l) => `<option value="${l.code}"${l.code === state.lang ? ' selected' : ''}>${esc(l.name)}</option>`).join('')}</select>
      </label>
    </header>
    <p class="notice">${esc(t('testVersion'))}</p>

    <section class="card" aria-labelledby="place-h">
      <h2 id="place-h">${esc(t('place'))}</h2>
      <p id="place-name" class="place-name"></p>
      <div class="row">
        <button id="locate" type="button">${esc(t('useMyLocation'))}</button>
      </div>
      <form id="search" class="row">
        <input id="q" type="search" placeholder="${esc(t('searchPlace'))}" aria-label="${esc(t('searchPlace'))}" autocomplete="off" />
        <button type="submit">${esc(t('search'))}</button>
      </form>
      <ul id="results" class="results"></ul>
      <p id="place-msg" class="msg" role="status"></p>
      <details id="manual">
        <summary>${esc(t('enterCoordinates'))}</summary>
        <form id="coords" class="grid">
          <label>${esc(t('latitude'))}<input id="lat" inputmode="decimal" value="${state.place.latitude}" /></label>
          <label>${esc(t('longitude'))}<input id="lon" inputmode="decimal" value="${state.place.longitude}" /></label>
          <label class="wide">${esc(t('timeZone'))}
            <select id="tz">${tzOptions.map((z) => `<option${z === state.place.timeZone ? ' selected' : ''}>${esc(z)}</option>`).join('')}</select>
          </label>
          <button type="submit" class="wide">${esc(t('use'))}</button>
        </form>
      </details>
      <p class="credit">${esc(t('placeSearchCredit'))}</p>
    </section>

    <section class="card" aria-labelledby="when-h">
      <h2 id="when-h">${esc(t('dateAndTime'))}</h2>
      <div class="row">
        <input id="date" type="date" aria-label="${esc(t('dateAndTime'))}" />
        <input id="time" type="time" aria-label="${esc(t('dateAndTime'))}" />
        <button id="now" type="button">${esc(t('now'))}</button>
      </div>
      <div class="row">
        <button id="prev" type="button">‹ ${esc(t('previousDay'))}</button>
        <button id="next" type="button">${esc(t('nextDay'))} ›</button>
      </div>
    </section>

    <section class="card result" id="result" aria-live="polite"></section>

    <section class="card" aria-labelledby="report-h">
      <h2 id="report-h">${esc(t('looksWrong'))}</h2>
      <p>${esc(t('reportHelp'))}</p>
      <textarea id="note" rows="3" placeholder="${esc(t('reportPlaceholder'))}"></textarea>
      <div class="row">
        <a id="gh" class="button primary" target="_blank" rel="noopener">${esc(t('reportGitHub'))}</a>
        <button id="copy" type="button">${esc(t('copyDetails'))}</button>
      </div>
      <p class="small">${esc(t('reportGitHubHelp'))} ${esc(t('copyHelp'))}</p>
    </section>
    <footer>${esc(t('offline'))} · v${esc(__APP_VERSION__)} · <a href="https://github.com/kadigaram/kadigaram" target="_blank" rel="noopener">GitHub</a></footer>
  `
  bindShell()
  renderPlace()
  renderResult()
}

function renderPlace() {
  const p = state.place
  document.querySelector('#place-name')!.textContent =
    `${p.name} (${p.latitude.toFixed(4)}, ${p.longitude.toFixed(4)}, ${p.timeZone})`
}

function syncDateInputs(ms: number) {
  const lp = localParts(ms, state.place.timeZone)
  const two = (n: number) => String(n).padStart(2, '0')
  const date = document.querySelector<HTMLInputElement>('#date')!
  const time = document.querySelector<HTMLInputElement>('#time')!
  if (document.activeElement !== date) date.value = `${lp.year}-${two(lp.month)}-${two(lp.day)}`
  if (document.activeElement !== time) time.value = `${two(lp.hour)}:${two(lp.minute)}`
}

let current: Panchangam | null = null

function renderResult() {
  const p = computePanchangam(state.place, instant())
  current = p
  const tz = p.place.timeZone
  const vt = p.vedicTime
  const vd = p.vedicDate
  const td = p.tamilDate
  syncDateInputs(p.instant)
  const two = (n: number) => String(n).padStart(2, '0')
  const row = (label: string, value: string, extra = '') =>
    `<div class="item"><dt>${esc(label)}</dt><dd>${esc(value)}${extra ? `<span class="extra">${esc(extra)}</span>` : ''}</dd></div>`
  document.querySelector('#result')!.innerHTML = `
    <p class="gregorian">${esc(longDate(p.instant, tz))}</p>
    <div class="nazhigai">
      <span class="count">${two(vt.nazhigai)} : ${two(vt.vinazhigai)}</span>
      <span class="label">${esc(t('nazhigaiLabel'))}</span>
      <span class="since">${hms((p.instant - vt.sunrise) / 1000)} ${esc(t('sinceSunrise'))}</span>
    </div>
    <p class="dateline">${esc(`${w(vd.samvatsara)} • ${w(td.monthName)} ${td.dayNumber} • ${w(vd.tithi)}`)}</p>
    ${p.hasSunriseAndSunset ? '' : `<p class="msg">${esc(t('noSunrise'))}</p>`}
    <dl>
      ${row(t('tithi'), `${w(vd.tithi)} · ${t(vd.paksha)}`, `${t('until')} ${clockWithDay(p.tithiEnds, p.instant, tz)}`)}
      ${row(t('nakshatra'), w(vd.nakshatra), `${t('until')} ${clockWithDay(p.nakshatraEnds, p.instant, tz)}`)}
      ${row(t('atSunrise'), `${w(p.atSunrise.tithi)} · ${w(p.atSunrise.nakshatra)}`)}
      ${row(t('tamilDate'), `${w(td.monthName)} ${td.dayNumber}`)}
      ${row(t('year'), w(vd.samvatsara))}
      ${row(t('season'), w(vd.ritu))}
      ${row(t('ayana'), t(vd.ayana))}
      ${row(t('sunrise'), clockWithDay(vt.sunrise, p.instant, tz))}
      ${row(t('sunset'), clockWithDay(vt.sunset, p.instant, tz))}
    </dl>
  `
  updateReportLink()
}

function updateReportLink() {
  if (!current) return
  const note = document.querySelector<HTMLTextAreaElement>('#note')!.value
  const body = reportText(current, note, pageLink(current), __APP_VERSION__)
  document.querySelector<HTMLAnchorElement>('#gh')!.href = gitHubIssueLink(reportTitle(current), body)
}

// ---------- events ----------

function setPlace(place: Place) {
  // Keep the same wall-clock date and time when a fixed moment is moved to another place.
  if (state.fixed !== null) {
    const lp = localParts(state.fixed, state.place.timeZone)
    state.fixed = zonedTime(lp.year, lp.month, lp.day, lp.hour, lp.minute, 0, place.timeZone)
  }
  state.place = place
  save()
  renderPlace()
  const lat = document.querySelector<HTMLInputElement>('#lat')!
  const lon = document.querySelector<HTMLInputElement>('#lon')!
  lat.value = String(place.latitude)
  lon.value = String(place.longitude)
  document.querySelector<HTMLSelectElement>('#tz')!.value = place.timeZone
  renderResult()
}

function message(text: string) {
  document.querySelector('#place-msg')!.textContent = text
}

let searchAbort: AbortController | null = null

function bindShell() {
  const $ = <T extends Element>(s: string) => document.querySelector<T>(s)!

  $<HTMLSelectElement>('#lang').addEventListener('change', (e) => {
    state.lang = (e.target as HTMLSelectElement).value as Lang
    save()
    renderShell()
  })

  $('#locate').addEventListener('click', () => {
    if (!('geolocation' in navigator)) return message(t('locationDenied'))
    message(t('locating'))
    navigator.geolocation.getCurrentPosition(
      (pos) => {
        message('')
        setPlace({
          name: t('myLocation'),
          latitude: Number(pos.coords.latitude.toFixed(4)),
          longitude: Number(pos.coords.longitude.toFixed(4)),
          timeZone: browserTimeZone(),
        })
      },
      () => message(t('locationDenied')),
      { enableHighAccuracy: false, timeout: 15000, maximumAge: 10 * 60 * 1000 },
    )
  })

  $<HTMLFormElement>('#search').addEventListener('submit', async (e) => {
    e.preventDefault()
    const q = $<HTMLInputElement>('#q').value.trim()
    const list = $<HTMLUListElement>('#results')
    list.innerHTML = ''
    if (q.length < 2) return
    searchAbort?.abort()
    searchAbort = new AbortController()
    message('…')
    try {
      const places = await searchPlaces(q, state.lang, searchAbort.signal)
      message(places.length ? '' : t('noResults'))
      for (const place of places) {
        const li = document.createElement('li')
        const b = document.createElement('button')
        b.type = 'button'
        b.textContent = place.name
        b.addEventListener('click', () => {
          list.innerHTML = ''
          setPlace(place)
        })
        li.append(b)
        list.append(li)
      }
    } catch (err) {
      if ((err as Error).name !== 'AbortError') message(t('searchFailed'))
    }
  })

  $<HTMLFormElement>('#coords').addEventListener('submit', (e) => {
    e.preventDefault()
    const latitude = Number($<HTMLInputElement>('#lat').value.replace(',', '.'))
    const longitude = Number($<HTMLInputElement>('#lon').value.replace(',', '.'))
    const timeZone = $<HTMLSelectElement>('#tz').value
    if (!isValidCoordinate({ latitude, longitude }) || $<HTMLInputElement>('#lat').value.trim() === '') return message(t('badCoordinates'))
    message('')
    setPlace({ name: `${latitude.toFixed(4)}, ${longitude.toFixed(4)}`, latitude, longitude, timeZone })
  })

  const readInputs = () => {
    const date = $<HTMLInputElement>('#date').value
    const time = $<HTMLInputElement>('#time').value || '12:00'
    if (!/^\d{4}-\d{2}-\d{2}$/.test(date)) return
    const [y, m, d] = date.split('-').map(Number)
    const [h, mi] = time.split(':').map(Number)
    state.fixed = zonedTime(y, m, d, h, mi, 0, state.place.timeZone)
    renderResult()
  }
  $('#date').addEventListener('change', readInputs)
  $('#time').addEventListener('change', readInputs)
  $('#now').addEventListener('click', () => {
    state.fixed = null
    renderResult()
  })
  const shift = (days: number) => {
    state.fixed = addDays(instant(), days, state.place.timeZone)
    renderResult()
  }
  $('#prev').addEventListener('click', () => shift(-1))
  $('#next').addEventListener('click', () => shift(1))

  $('#note').addEventListener('input', updateReportLink)
  $('#copy').addEventListener('click', async () => {
    if (!current) return
    const text = `${reportTitle(current)}\n\n${reportText(current, $<HTMLTextAreaElement>('#note').value, pageLink(current), __APP_VERSION__)}`
    const button = $<HTMLButtonElement>('#copy')
    try {
      await navigator.clipboard.writeText(text)
    } catch {
      // Older browsers: select the text in a temporary box.
      const area = document.createElement('textarea')
      area.value = text
      document.body.append(area)
      area.select()
      document.execCommand('copy')
      area.remove()
    }
    button.textContent = t('copied')
    setTimeout(() => (button.textContent = t('copyDetails')), 2000)
  })
}

// Follow the clock once a second while showing "now".
setInterval(() => {
  if (state.fixed === null) renderResult()
}, 1000)

renderShell()

if ('serviceWorker' in navigator && import.meta.env.PROD) {
  navigator.serviceWorker.register('./sw.js').catch(() => {})
}
