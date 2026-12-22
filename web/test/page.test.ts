// @vitest-environment happy-dom
// Loads the page script in a simulated browser and checks it shows a Panchangam, follows the date
// inputs, switches language and fills in the report link.

import { beforeAll, describe, expect, it } from 'vitest'

beforeAll(async () => {
  localStorage.clear()
  history.replaceState(null, '', '/?lat=13.0827&lon=80.2707&tz=Asia/Kolkata&name=Chennai&date=2026-01-14&time=07:00')
  document.body.innerHTML = '<div id="app"></div>'
  await import('../src/main')
})

const text = (s: string) => document.querySelector(s)?.textContent ?? ''

describe('page', () => {
  it('shows the Panchangam for the place and date in the link', () => {
    expect(text('#place-name')).toContain('Chennai')
    expect(text('.dateline')).toContain('Thai 1')
    expect(text('#result')).toContain('Ekadhasi')
    expect(text('#result')).toContain('Anuradha')
    expect(text('.count')).toMatch(/^\d\d : \d\d$/)
    expect((document.querySelector('#date') as HTMLInputElement).value).toBe('2026-01-14')
  })

  it('moves to the next day', () => {
    ;(document.querySelector('#next') as HTMLButtonElement).click()
    expect((document.querySelector('#date') as HTMLInputElement).value).toBe('2026-01-15')
    expect(text('.dateline')).toContain('Thai 2')
  })

  it('fills in a GitHub issue link with the place and what the page showed', () => {
    const note = document.querySelector('#note') as HTMLTextAreaElement
    note.value = 'My panchangam says Thai 3'
    note.dispatchEvent(new Event('input'))
    const href = (document.querySelector('#gh') as HTMLAnchorElement).href
    const url = new URL(href)
    expect(url.origin + url.pathname).toBe('https://github.com/kadigaram/kadigaram/issues/new')
    const body = url.searchParams.get('body') ?? ''
    expect(body).toContain('My panchangam says Thai 3')
    expect(body).toContain('Asia/Kolkata')
    expect(body).toContain('month_thai')
    expect(url.searchParams.get('title')).toContain('Chennai 2026-01-15')
  })

  it('switches to Tamil using the app words', () => {
    const select = document.querySelector('#lang') as HTMLSelectElement
    select.value = 'ta'
    select.dispatchEvent(new Event('change'))
    expect(document.documentElement.lang).toBe('ta')
    expect(text('.dateline')).toContain('தை 2')
    expect(text('.label')).toBe('நாழிகை : விநாழிகை')
  })
})
