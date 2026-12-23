import { readFileSync } from 'node:fs'
import { fileURLToPath } from 'node:url'
import { zonedTime } from '../src/engine/zone'

/** Reads a shared fixture from fixtures/ at the top of the repository. */
export function fixture<T>(name: string): T {
  const path = fileURLToPath(new URL(`../../fixtures/panchangam/${name}`, import.meta.url))
  return JSON.parse(readFileSync(path, 'utf8')) as T
}

/** Instant of a local "yyyy-MM-dd" date and "HH:mm" time in a zone. */
export function local(date: string, time: string, timeZone: string): number {
  const [y, m, d] = date.split('-').map(Number)
  const [h, mi] = time.split(':').map(Number)
  return zonedTime(y, m, d, h, mi, 0, timeZone)
}

export function hhmmss(ms: number, timeZone: string): string {
  return new Intl.DateTimeFormat('en-GB', { timeZone, hour: '2-digit', minute: '2-digit', second: '2-digit', hourCycle: 'h23' }).format(ms)
}
