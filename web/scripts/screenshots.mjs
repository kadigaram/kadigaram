// Takes pictures of the built site at phone and laptop sizes, for comparing with the iOS app's
// screen-test screenshots. Run after `npm run build`:  node scripts/screenshots.mjs <output folder>
// The moment and place match the app's screen tests: Chennai, 15 Jan 2027 09:00 IST.

import { chromium } from 'playwright'
import { spawn } from 'node:child_process'
import { mkdirSync } from 'node:fs'
import { join } from 'node:path'

const out = process.argv[2] ?? 'screenshots'
mkdirSync(out, { recursive: true })

const server = spawn('npx', ['vite', 'preview', '--port', '4173', '--strictPort'], { stdio: 'inherit' })
const base = 'http://localhost:4173/'
for (let i = 0; i < 50; i++) {
  try {
    if ((await fetch(base)).ok) break
  } catch {}
  await new Promise((r) => setTimeout(r, 200))
}

const query = '?lat=13.0827&lon=80.2707&tz=Asia%2FKolkata&name=Chennai&date=2027-01-15&time=09:00'
const browser = await chromium.launch()
try {
  const shots = [
    { name: 'phone-english', size: { width: 390, height: 844 }, lang: 'en' },
    { name: 'phone-tamil', size: { width: 390, height: 844 }, lang: 'ta' },
    { name: 'phone-sanskrit', size: { width: 390, height: 844 }, lang: 'sa' },
    { name: 'phone-tip-elapsed', size: { width: 390, height: 844 }, lang: 'en', click: '.since' },
    { name: 'phone-tip-sun', size: { width: 390, height: 844 }, lang: 'en', click: '.dial-sphere' },
    { name: 'phone-tip-tamil', size: { width: 390, height: 844 }, lang: 'ta', click: '.since' },
    { name: 'small-phone-tip', size: { width: 360, height: 640 }, lang: 'ta', click: '.dial-sphere' },
    { name: 'phone-menu', size: { width: 390, height: 844 }, lang: 'en', click: '#menu-button' },
    { name: 'phone-settings', size: { width: 390, height: 844 }, lang: 'en', open: 'settings' },
    { name: 'phone-details', size: { width: 390, height: 844 }, lang: 'en', open: 'details' },
    { name: 'phone-report', size: { width: 390, height: 844 }, lang: 'en', open: 'report' },
    { name: 'phone-help', size: { width: 390, height: 844 }, lang: 'en', open: 'help' },
    { name: 'phone-dark', size: { width: 390, height: 844 }, lang: 'en', scheme: 'dark' },
    { name: 'small-phone', size: { width: 360, height: 640 }, lang: 'en' },
    { name: 'laptop', size: { width: 1440, height: 900 }, lang: 'en' },
  ]
  for (const s of shots) {
    const context = await browser.newContext({
      viewport: s.size,
      deviceScaleFactor: 2,
      colorScheme: s.scheme ?? 'light',
      locale: 'en-GB',
      timezoneId: 'Asia/Kolkata',
    })
    const page = await context.newPage()
    const errors = []
    page.on('pageerror', (e) => errors.push(String(e)))
    await page.goto(`${base}${query}&lang=${s.lang}`)
    await page.waitForSelector('.nazhigai-value')
    if (s.click) await page.click(s.click)
    if (s.open) {
      await page.click('#menu-button')
      await page.click(`[data-open="${s.open}"]`)
    }
    await page.waitForTimeout(300)
    await page.screenshot({ path: join(out, `${s.name}.png`) })
    if (errors.length) throw new Error(`${s.name}: ${errors.join('; ')}`)
    console.log(`Wrote ${s.name}.png`)
    await context.close()
  }
} finally {
  await browser.close()
  server.kill()
}
