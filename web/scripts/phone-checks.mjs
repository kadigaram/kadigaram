// Checks in real browser engines, as a phone with a touch screen, what the page tests can't: that a tap opens
// and closes the clock's tooltips, that a new version of the page shows the first time it is opened, and
// that the page still opens offline. Run after `npm run build`:  node scripts/phone-checks.mjs
// It changes files in dist/ while it runs and puts them back.

import { chromium, devices, webkit } from 'playwright'
import { readFileSync, writeFileSync } from 'node:fs'
import { createServer } from 'node:http'

const dist = new URL('../dist/', import.meta.url)
const types = { html: 'text/html', js: 'text/javascript', css: 'text/css', webmanifest: 'application/manifest+json', png: 'image/png' }
const server = createServer((request, response) => {
  const path = new URL(request.url, 'http://localhost').pathname.slice(1) || 'index.html'
  try {
    const body = readFileSync(new URL(path, dist))
    response.writeHead(200, { 'Content-Type': types[path.split('.').pop()] ?? 'application/octet-stream' }).end(body)
  } catch {
    response.writeHead(404).end()
  }
})
await new Promise((resolve) => server.listen(0, 'localhost', resolve))
const base = `http://localhost:${server.address().port}/`

// Ends the run with an error if a browser gets stuck.
setTimeout(() => {
  console.error('Failed: the checks took longer than 90 seconds')
  process.exit(1)
}, 90000).unref()

const query = '?lat=13.0827&lon=80.2707&tz=Asia%2FKolkata&name=Chennai&date=2027-01-15&time=09:00&lang=en'
const check = (ok, what) => {
  if (!ok) throw new Error(`Failed: ${what}`)
  console.log(`OK: ${what}`)
}

async function checkTaps(engine, name, device) {
  const browser = await engine.launch()
  try {
    const context = await browser.newContext({ ...devices[device], serviceWorkers: 'block' })
    const page = await context.newPage()
    await page.goto(base + query)
    const tip = page.locator('.dial-tip')
    await page.tap('.since')
    await page.waitForTimeout(1500) // long enough for mouse events that follow a tap, and a redraw
    check((await tip.isVisible()) && (await tip.textContent()) === 'Elapsed time since sunrise', `${name}: a tap on the time opens its tooltip`)
    await page.tap('.since')
    await page.waitForTimeout(300)
    check(!(await tip.isVisible()), `${name}: a second tap closes it`)
    await page.tap('.dial-sphere')
    await page.waitForTimeout(1500)
    check((await tip.isVisible()) && /^Current time 09:00:\d\d$/.test(await tip.textContent()), `${name}: a tap on the sun shows the current time`)
    await page.tap('.date-header')
    await page.waitForTimeout(300)
    check(!(await tip.isVisible()), `${name}: a tap elsewhere closes it`)
  } finally {
    await browser.close()
  }
}

/** The first version of sw.js, which always opened the page saved on the visit before. */
const FIRST_SW = `
const CACHE = 'kadigaram-web-v1'
self.addEventListener('install', (e) => { e.waitUntil(caches.open(CACHE).then((c) => c.addAll(['./', './index.html']))); self.skipWaiting() })
self.addEventListener('activate', (e) => e.waitUntil(self.clients.claim()))
self.addEventListener('fetch', (e) => {
  if (e.request.method !== 'GET' || new URL(e.request.url).origin !== self.location.origin) return
  e.respondWith(caches.open(CACHE).then(async (cache) => {
    const cached = await cache.match(e.request, { ignoreSearch: e.request.mode === 'navigate' })
    const fresh = fetch(e.request).then((r) => { if (r.ok) cache.put(e.request, r.clone()); return r }).catch(() => cached ?? Response.error())
    return cached || fresh
  }))
})`

async function checkUpdates() {
  const pageFile = new URL('index.html', dist)
  const swFile = new URL('sw.js', dist)
  const html = readFileSync(pageFile, 'utf8')
  const sw = readFileSync(swFile, 'utf8')
  const version = (n) => html.replace('<head>', `<head><meta name="test-version" content="${n}">`)
  const browser = await chromium.launch()
  try {
    const context = await browser.newContext(devices['Pixel 7'])
    const page = await context.newPage()
    const shown = () => page.evaluate(() => document.querySelector('meta[name="test-version"]')?.getAttribute('content') ?? null)
    const controlled = () => page.waitForFunction(() => navigator.serviceWorker.controller !== null)

    writeFileSync(swFile, FIRST_SW)
    writeFileSync(pageFile, version(1))
    await page.goto(base)
    await controlled()
    await page.reload()

    writeFileSync(swFile, sw)
    writeFileSync(pageFile, version(2))
    await page.goto(base)
    await page.waitForFunction(() => document.querySelector('meta[name="test-version"]')?.getAttribute('content') === '2', null, { timeout: 10000 })
    check(true, 'a phone with the first version moves to the new one by itself')
    await page.waitForSelector('.nazhigai-value')

    writeFileSync(pageFile, version(3))
    await page.goto(base)
    check((await shown()) === '3', 'after that, a new version shows the first time the page is opened')
    await page.waitForSelector('.nazhigai-value')

    await context.setOffline(true)
    await page.reload()
    await page.waitForSelector('.nazhigai-value')
    check((await shown()) === '3', 'the page still opens offline')
  } finally {
    await browser.close()
    writeFileSync(pageFile, html)
    writeFileSync(swFile, sw)
  }
}

try {
  await checkTaps(webkit, 'iPhone (WebKit)', 'iPhone 15')
  await checkTaps(chromium, 'Android (Chromium)', 'Pixel 7')
  await checkUpdates()
} finally {
  server.closeAllConnections()
  server.close()
}
