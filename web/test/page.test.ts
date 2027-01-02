// @vitest-environment happy-dom
// Loads the page script in a simulated browser and checks that it shows the app's dashboard,
// follows the date inputs, switches language and fills in the report link.

import { beforeAll, describe, expect, it } from 'vitest'

beforeAll(async () => {
  localStorage.clear()
  history.replaceState(null, '', '/?lat=13.0827&lon=80.2707&tz=Asia/Kolkata&name=Chennai&date=2026-01-14&time=07:00')
  document.body.innerHTML = '<div id="app"></div>'
  await import('../src/main')
})

const text = (s: string) => document.querySelector(s)?.textContent ?? ''
const click = (s: string) => (document.querySelector(s) as HTMLElement).click()

describe('page', () => {
  it('shows the dashboard for the place and date in the link', () => {
    expect(text('#vedic-line')).toBe('Viswavasu • Thai 1 • Ekadhasi\u00a0(K)')
    expect(text('#nakshatra')).toBe('Anuradha')
    expect(text('#ritu')).toBe('Pre-winter')
    expect(text('.nazhigai-value')).toMatch(/^\d\d : \d\d$/)
    expect(text('.nazhigai-label')).toBe('Nazhigai : Vinazhigai')
    expect(text('.since')).toMatch(/^\d\d:\d\d:\d\d$/)
    expect(document.querySelectorAll('.dial-labels span').length).toBe(12)
    expect(text('#current-location')).toBe('Chennai')
    expect(document.querySelector('#current-location')!.compareDocumentPosition(document.querySelector('#dial-area')!))
      .toBe(Node.DOCUMENT_POSITION_FOLLOWING)
    expect(text('#badge')).toContain('Chennai')
    expect(text('#details-list')).toContain('Ekadhasi')
    expect((document.querySelector('#date') as HTMLInputElement).value).toBe('2026-01-14')
  })

  it('counts the clock labels from sunrise every two hours', () => {
    const labels = [...document.querySelectorAll('.dial-labels span')].map((s) => s.textContent)
    expect(labels[0]).toBe('06:35')
    expect(labels[1]).toBe('08:35')
  })

  it('explains the running time and shows the current time in tooltips', () => {
    const tip = document.querySelector('.dial-tip') as HTMLElement
    const mouse = (s: string, type: string) =>
      document.querySelector(s)!.dispatchEvent(new PointerEvent(type, { pointerType: 'mouse' }))
    expect(tip.hidden).toBe(true)

    // A tap opens it and a second tap closes it
    click('.since')
    expect(tip.hidden).toBe(false)
    expect(tip.textContent).toBe('Elapsed time since sunrise')
    click('.since')
    expect(tip.hidden).toBe(true)

    // Tapping the sun while the other one is open switches over, and a tap elsewhere closes it
    click('.since')
    click('.dial-sphere')
    expect(tip.textContent).toMatch(/^Current time 07:00:\d\d$/)
    document.body.dispatchEvent(new PointerEvent('pointerdown', { bubbles: true }))
    expect(tip.hidden).toBe(true)

    // A mouse shows it while it is over the sun
    mouse('.dial-sphere', 'pointerenter')
    expect(tip.hidden).toBe(false)
    mouse('.dial-sphere', 'pointerleave')
    expect(tip.hidden).toBe(true)
  })

  it('opens a tooltip on a tap on phones that also send mouse events', () => {
    const tip = document.querySelector('.dial-tip') as HTMLElement
    const since = document.querySelector('.since')!
    const tap = () => {
      since.dispatchEvent(new PointerEvent('pointerdown', { pointerType: 'touch', bubbles: true }))
      since.dispatchEvent(new PointerEvent('pointerenter', { pointerType: 'mouse' }))
      since.dispatchEvent(new PointerEvent('click', { pointerType: 'mouse', detail: 1, bubbles: true }))
    }
    tap()
    expect(tip.hidden).toBe(false)
    since.dispatchEvent(new PointerEvent('pointerleave', { pointerType: 'mouse' }))
    expect(tip.hidden).toBe(false)
    tap()
    expect(tip.hidden).toBe(true)
  })

  it('moves to the next day from Settings', () => {
    click('#next')
    expect((document.querySelector('#date') as HTMLInputElement).value).toBe('2026-01-15')
    expect(text('#vedic-line')).toContain('Thai 2')
  })

  it('fills in a GitHub issue link with the place and what the page showed', () => {
    const note = document.querySelector('#note') as HTMLTextAreaElement
    note.value = 'My panchangam says Thai 3'
    note.dispatchEvent(new Event('input'))
    const url = new URL((document.querySelector('#gh') as HTMLAnchorElement).href)
    expect(url.origin + url.pathname).toBe('https://github.com/kadigaram/kadigaram/issues/new')
    const body = url.searchParams.get('body') ?? ''
    expect(body).toContain('My panchangam says Thai 3')
    expect(body).toContain('Asia/Kolkata')
    expect(body).toContain('month_thai')
    expect(url.searchParams.get('title')).toContain('Chennai 2026-01-15')
  })

  it('switches to Tamil from the menu using the app words', () => {
    click('#menu-button')
    click('[data-lang="ta"]')
    expect(document.documentElement.lang).toBe('ta')
    expect(text('#vedic-line')).toMatch(/தை 2 • .+\u00a0\(கி\)$/)
    expect(text('.nazhigai-label')).toBe('நாழிகை : விநாழிகை')
    click('.since')
    expect(text('.dial-tip')).toBe('உதயத்திலிருந்து கழிந்த நேரம்')
    click('.since')
  })

  it('updates the location above the dial when coordinates are selected', () => {
    const latitude = document.querySelector('#lat') as HTMLInputElement
    const longitude = document.querySelector('#lon') as HTMLInputElement
    const timeZone = document.querySelector('#tz') as HTMLSelectElement
    latitude.value = '-36.8509'
    longitude.value = '174.7645'
    timeZone.value = 'Pacific/Auckland'
    document.querySelector('#coords')!.dispatchEvent(new Event('submit', { bubbles: true, cancelable: true }))
    expect(text('#current-location')).toBe('-36.8509, 174.7645')
  })
})
