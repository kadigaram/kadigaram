// The web test version's screen. It copies the app's dashboard (DashboardView, DualDateHeader,
// ClockDialView and the menu), and keeps the extra things testers need (place, date and time,
// details and the report form) in sheets behind the menu, like the app's Settings and Help.
//
// All calculations live in src/engine and src/panchangam.ts; this file only shows their results,
// so the engine can later be replaced by a shared one without touching the screen.

import './style.css'
import { appWord, LANGS, tithiWithPaksha, ui, type Lang, type UiKey } from './i18n'
import { computePanchangam, type Panchangam } from './panchangam'
import { browserTimeZone, CHENNAI, searchPlaces, type Place } from './places'
import { gitHubIssueLink, reportText, reportTitle } from './report'
import { isValidCoordinate } from './engine/solar'
import { addDays, isValidTimeZone, localParts, zonedTime } from './engine/zone'
import { Dial } from './ui/dial'
import { helpHtml } from './ui/help'
import { CHECK, chevronSvg, ELLIPSIS_CIRCLE, FLAG, GEAR, GLOBE, INFO, moonPhaseSvg, QUESTION } from './ui/icons'

declare const __APP_VERSION__: string

const PRIVACY_POLICY = 'https://github.com/kadigaram/kadigaram/blob/master/PRIVACY.md'

// ---------- state ----------

interface State {
  lang: Lang
  place: Place
  /** null follows the clock; otherwise a fixed instant. */
  fixed: number | null
}

const STORAGE_KEY = 'kadigaram-web'

function isPlace(p: Place): boolean {
  return typeof p.name === 'string' && isValidTimeZone(p.timeZone) && isValidCoordinate(p)
}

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

const state = loadState()

function save() {
  localStorage.setItem(STORAGE_KEY, JSON.stringify({ lang: state.lang, place: state.place }))
}

const instant = () => state.fixed ?? Date.now()

/** A link that opens the page at this place, date and time. */
function pageLink(p: Panchangam): string {
  const url = new URL(location.href)
  url.search = ''
  url.hash = ''
  const lp = localParts(p.instant, p.place.timeZone)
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
const two = (n: number) => String(n).padStart(2, '0')
const $ = <T extends Element>(s: string) => document.querySelector<T>(s)!

function esc(s: string): string {
  return s.replace(/[&<>"']/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' })[c] as string)
}

/** DualDateHeader's "EEEE, d MMM yyyy" in the phone's (browser's) own language, like the app. */
function gregorianString(ms: number, tz: string): string {
  const parts = new Intl.DateTimeFormat(navigator.language || 'en', {
    timeZone: tz, weekday: 'long', day: 'numeric', month: 'short', year: 'numeric',
  }).formatToParts(ms)
  const get = (type: string) => parts.find((p) => p.type === type)?.value ?? ''
  return `${get('weekday')}, ${get('day')} ${get('month').replace(/\.$/, '')} ${get('year')}`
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
  const locale = state.lang === 'en' ? 'en-GB' : state.lang === 'ta' ? 'ta-IN' : 'sa-IN'
  return `${time}, ${new Intl.DateTimeFormat(locale, { timeZone: tz, weekday: 'short', day: 'numeric', month: 'short' }).format(ms)}`
}

// ---------- screen ----------

const app = $<HTMLDivElement>('#app')
const dial = new Dial()

function renderShell() {
  document.documentElement.lang = state.lang
  document.title = `${t('title')} (${t('testBadge')})`
  const tzOptions = (Intl as unknown as { supportedValuesOf?: (k: string) => string[] }).supportedValuesOf?.('timeZone') ?? [browserTimeZone()]
  app.innerHTML = `
    <main class="dashboard">
      <header class="date-header">
        <p class="gregorian" id="gregorian"></p>
        <p class="vedic-line"><span class="moon-wrap" id="moon"></span><span id="vedic-line"></span></p>
        <p class="nakshatra-line"><span id="nakshatra"></span><span class="dot">•</span><span class="ritu"><img id="ritu-img" alt="" width="24" height="24" /><span id="ritu"></span></span></p>
      </header>
      <p class="current-location" id="current-location"></p>
      <div class="dial-area" id="dial-area"></div>
      <nav class="menu-bar">
        <div class="menu-anchor">
          <button id="menu-button" class="icon-button" type="button" aria-label="${esc(t('menu'))}" aria-haspopup="menu" aria-expanded="false">${ELLIPSIS_CIRCLE}</button>
          <div id="menu" class="menu" role="menu" hidden>
            <button role="menuitem" data-open="settings">${esc(t('settings'))}${GEAR}</button>
            <button role="menuitem" data-open="details">${esc(t('details'))}${INFO}</button>
            <button role="menuitem" data-open="report">${esc(t('looksWrong'))}${FLAG}</button>
            <button role="menuitem" data-open="help">${esc(t('help'))}${QUESTION}</button>
            <div class="menu-section" role="group" aria-label="${esc(t('language'))}">
              <div class="menu-heading">${esc(t('language'))}${GLOBE}</div>
              ${LANGS.map((l) => `<button role="menuitemradio" aria-checked="${l.code === state.lang}" data-lang="${l.code}">${esc(l.name)}${l.code === state.lang ? CHECK : ''}</button>`).join('')}
            </div>
          </div>
        </div>
        <button id="badge" class="test-badge" type="button"></button>
      </nav>
    </main>

    <dialog id="settings" class="sheet" aria-labelledby="settings-h">
      <div class="sheet-bar"><button class="done" type="button" data-close>${esc(t('done'))}</button></div>
      <h1 id="settings-h">${esc(t('settings'))}</h1>

      <h2>${esc(t('locationSettings'))}</h2>
      <div class="group">
        <div class="row"><span>${esc(t('place'))}</span><span class="sub" id="place-name"></span></div>
        <button class="row link" id="locate" type="button">${esc(t('useMyLocation'))}</button>
        <form class="row" id="search">
          <input id="q" type="search" placeholder="${esc(t('searchPlace'))}" aria-label="${esc(t('searchPlace'))}" autocomplete="off" />
          <button type="submit" class="link">${esc(t('search'))}</button>
        </form>
        <div id="results"></div>
        <details class="row manual">
          <summary>${esc(t('enterCoordinates'))}</summary>
          <form id="coords" class="coords">
            <label>${esc(t('latitude'))}<input id="lat" inputmode="decimal" value="${state.place.latitude}" /></label>
            <label>${esc(t('longitude'))}<input id="lon" inputmode="decimal" value="${state.place.longitude}" /></label>
            <label class="wide">${esc(t('timeZone'))}
              <select id="tz">${tzOptions.map((z) => `<option${z === state.place.timeZone ? ' selected' : ''}>${esc(z)}</option>`).join('')}</select>
            </label>
            <button type="submit" class="link wide">${esc(t('use'))}</button>
          </form>
        </details>
      </div>
      <p class="footnote" id="place-msg" role="status"></p>
      <p class="footnote">${esc(t('placeSearchCredit'))}</p>

      <h2>${esc(t('testDateTime'))}</h2>
      <div class="group">
        <div class="row"><input id="date" type="date" aria-label="${esc(t('dateAndTime'))}" /><input id="time" type="time" aria-label="${esc(t('dateAndTime'))}" /></div>
        <button class="row link" id="now" type="button">${esc(t('now'))}</button>
        <div class="row split"><button class="link" id="prev" type="button">‹ ${esc(t('previousDay'))}</button><button class="link" id="next" type="button">${esc(t('nextDay'))} ›</button></div>
      </div>

      <h2>${esc(t('about'))}</h2>
      <div class="group">
        <div class="row"><span>${esc(t('version'))}</span><span class="value">${esc(__APP_VERSION__)}</span></div>
        <a class="row link" href="${PRIVACY_POLICY}" target="_blank" rel="noopener">${esc(t('privacyPolicy'))}</a>
      </div>
      <p class="footnote">${esc(t('offline'))}</p>
    </dialog>

    <dialog id="details" class="sheet" aria-labelledby="details-h">
      <div class="sheet-bar"><button class="done" type="button" data-close>${esc(t('done'))}</button></div>
      <h1 id="details-h">${esc(t('details'))}</h1>
      <div class="group" id="details-list"></div>
    </dialog>

    <dialog id="report" class="sheet" aria-labelledby="report-h">
      <div class="sheet-bar"><button class="done" type="button" data-close>${esc(t('done'))}</button></div>
      <h1 id="report-h">${esc(t('looksWrong'))}</h1>
      <p class="intro">${esc(t('reportHelp'))}</p>
      <div class="group"><textarea id="note" rows="4" placeholder="${esc(t('reportPlaceholder'))}"></textarea></div>
      <div class="group">
        <a id="gh" class="row link" target="_blank" rel="noopener">${esc(t('reportGitHub'))}</a>
        <button id="copy" class="row link" type="button">${esc(t('copyDetails'))}</button>
      </div>
      <p class="footnote">${esc(t('reportGitHubHelp'))} ${esc(t('copyHelp'))}</p>
    </dialog>

    <dialog id="help" class="sheet" aria-labelledby="help-h">
      <div class="sheet-bar"><button class="done" type="button" data-close>${esc(t('done'))}</button></div>
      <div class="help" id="help-h">${helpHtml(state.lang)}</div>
    </dialog>
  `
  $('#dial-area').append(dial.element)
  bind()
  renderPlace()
  render()
}

function renderPlace() {
  const p = state.place
  $('#current-location').textContent = p.name
  $('#place-name').textContent = `${p.name} (${p.latitude.toFixed(4)}, ${p.longitude.toFixed(4)}, ${p.timeZone})`
  $('#badge').textContent = `${t('testBadge')} · ${p.name.split(',')[0]}`
}

function syncDateInputs(ms: number) {
  const lp = localParts(ms, state.place.timeZone)
  const date = $<HTMLInputElement>('#date')
  const time = $<HTMLInputElement>('#time')
  if (document.activeElement !== date) date.value = `${lp.year}-${two(lp.month)}-${two(lp.day)}`
  if (document.activeElement !== time) time.value = `${two(lp.hour)}:${two(lp.minute)}`
}

let current: Panchangam | null = null

function render() {
  const p = computePanchangam(state.place, instant())
  current = p
  const tz = p.place.timeZone
  const vd = p.vedicDate
  const td = p.tamilDate

  // DualDateHeader
  $('#gregorian').textContent = gregorianString(p.instant, tz)
  $('#moon').innerHTML = `${vd.paksha === 'shukla' ? chevronSvg('up') : ''}${moonPhaseSvg(vd.paksha, vd.pakshamIllumination)}${vd.paksha === 'krishna' ? chevronSvg('down') : ''}`
  $('#vedic-line').textContent = `${w(vd.samvatsara)} • ${w(td.monthName)} ${td.dayNumber} • ${tithiWithPaksha(vd.tithi, vd.paksha, state.lang)}`
  $('#nakshatra').textContent = w(vd.nakshatra)
  $<HTMLImageElement>('#ritu-img').src = `./ritu/${vd.ritu}.png`
  $('#ritu').textContent = w(vd.ritu)

  // ClockDialView
  dial.update({
    vedicTime: p.vedicTime,
    ayana: vd.ayana,
    instant: p.instant,
    timeZone: tz,
    nazhigaiLabel: t('nazhigaiLabel'),
    elapsedLabel: t('elapsedSinceSunrise'),
    currentTimeLabel: t('currentTime'),
  })

  syncDateInputs(p.instant)
  renderDetails(p)
  updateReportLink()
}

function renderDetails(p: Panchangam) {
  const tz = p.place.timeZone
  const vt = p.vedicTime
  const vd = p.vedicDate
  const td = p.tamilDate
  const row = (label: string, value: string, extra = '') =>
    `<div class="row"><span>${esc(label)}</span><span class="value">${esc(value)}${extra ? `<small>${esc(extra)}</small>` : ''}</span></div>`
  $('#details-list').innerHTML = [
    row(t('place'), p.place.name),
    row(t('dateAndTime'), `${gregorianString(p.instant, tz)} ${clock(p.instant, tz)}`, state.fixed === null ? t('followingNow') : ''),
    row(t('tithi'), `${w(vd.tithi)} · ${t(vd.paksha)}`, `${t('until')} ${clockWithDay(p.tithiEnds, p.instant, tz)}`),
    row(t('nakshatra'), w(vd.nakshatra), `${t('until')} ${clockWithDay(p.nakshatraEnds, p.instant, tz)}`),
    row(t('atSunrise'), `${w(p.atSunrise.tithi)} · ${w(p.atSunrise.nakshatra)}`),
    row(t('tamilDate'), `${w(td.monthName)} ${td.dayNumber}`),
    row(t('year'), w(vd.samvatsara)),
    row(t('season'), w(vd.ritu)),
    row(t('ayana'), t(vd.ayana)),
    row(t('sunrise'), clockWithDay(vt.sunrise, p.instant, tz)),
    row(t('sunset'), p.hasSunriseAndSunset ? clockWithDay(vt.sunset, p.instant, tz) : t('noSunrise')),
  ].join('')
}

function updateReportLink() {
  if (!current) return
  const body = reportText(current, $<HTMLTextAreaElement>('#note').value, pageLink(current), __APP_VERSION__)
  $<HTMLAnchorElement>('#gh').href = gitHubIssueLink(reportTitle(current), body)
}

// ---------- events ----------

function setPlace(place: Place) {
  // Keep the same wall-clock date and time when a fixed moment moves to another place.
  if (state.fixed !== null) {
    const lp = localParts(state.fixed, state.place.timeZone)
    state.fixed = zonedTime(lp.year, lp.month, lp.day, lp.hour, lp.minute, 0, place.timeZone)
  }
  state.place = place
  save()
  $<HTMLInputElement>('#lat').value = String(place.latitude)
  $<HTMLInputElement>('#lon').value = String(place.longitude)
  $<HTMLSelectElement>('#tz').value = place.timeZone
  renderPlace()
  render()
}

const message = (text: string) => ($('#place-msg').textContent = text)

function openSheet(id: string) {
  closeMenu()
  const sheet = $<HTMLDialogElement>(`#${id}`)
  if (typeof sheet.showModal === 'function') sheet.showModal()
  else sheet.setAttribute('open', '')
}

function closeMenu() {
  $<HTMLDivElement>('#menu').hidden = true
  $('#menu-button').setAttribute('aria-expanded', 'false')
}

let searchAbort: AbortController | null = null

function bind() {
  $('#menu-button').addEventListener('click', (e) => {
    e.stopPropagation()
    const menu = $<HTMLDivElement>('#menu')
    menu.hidden = !menu.hidden
    $('#menu-button').setAttribute('aria-expanded', String(!menu.hidden))
  })
  document.addEventListener('click', (e) => {
    if (!(e.target as Element).closest?.('#menu')) closeMenu()
  })
  document.addEventListener('keydown', (e) => {
    if (e.key === 'Escape') closeMenu()
  })
  for (const b of document.querySelectorAll<HTMLButtonElement>('[data-open]')) {
    b.addEventListener('click', () => openSheet(b.dataset.open!))
  }
  for (const b of document.querySelectorAll<HTMLButtonElement>('[data-lang]')) {
    b.addEventListener('click', () => {
      state.lang = b.dataset.lang as Lang
      save()
      renderShell()
    })
  }
  for (const b of document.querySelectorAll<HTMLButtonElement>('[data-close]')) {
    b.addEventListener('click', () => b.closest('dialog')?.close())
  }
  $('#badge').addEventListener('click', () => openSheet('settings'))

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
    const list = $<HTMLDivElement>('#results')
    list.innerHTML = ''
    if (q.length < 2) return
    searchAbort?.abort()
    searchAbort = new AbortController()
    message('…')
    try {
      const places = await searchPlaces(q, state.lang, searchAbort.signal)
      message(places.length ? '' : t('noResults'))
      for (const place of places) {
        const b = document.createElement('button')
        b.type = 'button'
        b.className = 'row result'
        b.textContent = place.name
        b.addEventListener('click', () => {
          list.innerHTML = ''
          setPlace(place)
        })
        list.append(b)
      }
    } catch (err) {
      if ((err as Error).name !== 'AbortError') message(t('searchFailed'))
    }
  })

  $<HTMLFormElement>('#coords').addEventListener('submit', (e) => {
    e.preventDefault()
    const latText = $<HTMLInputElement>('#lat').value.trim().replace(',', '.')
    const lonText = $<HTMLInputElement>('#lon').value.trim().replace(',', '.')
    const latitude = Number(latText)
    const longitude = Number(lonText)
    if (!latText || !lonText || !isValidCoordinate({ latitude, longitude })) return message(t('badCoordinates'))
    message('')
    setPlace({ name: `${latitude.toFixed(4)}, ${longitude.toFixed(4)}`, latitude, longitude, timeZone: $<HTMLSelectElement>('#tz').value })
  })

  const readInputs = () => {
    const date = $<HTMLInputElement>('#date').value
    const time = $<HTMLInputElement>('#time').value || '12:00'
    if (!/^\d{4}-\d{2}-\d{2}$/.test(date)) return
    const [y, m, d] = date.split('-').map(Number)
    const [h, mi] = time.split(':').map(Number)
    state.fixed = zonedTime(y, m, d, h, mi, 0, state.place.timeZone)
    render()
  }
  $('#date').addEventListener('change', readInputs)
  $('#time').addEventListener('change', readInputs)
  $('#now').addEventListener('click', () => {
    state.fixed = null
    render()
  })
  const shift = (days: number) => {
    state.fixed = addDays(instant(), days, state.place.timeZone)
    render()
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

// The app's dashboard updates once a second.
setInterval(() => {
  if (state.fixed === null) render()
}, 1000)

renderShell()

if ('serviceWorker' in navigator && import.meta.env.PROD) {
  navigator.serviceWorker.register('./sw.js').catch(() => {})
}
