// Time-zone helpers built on the browser's own Intl data, so no time-zone library is needed.
//
// The iOS app uses Foundation's Calendar for "the same time tomorrow", "6 AM on this day" and
// "start of the day". These helpers do the same in a named IANA time zone.

export interface LocalParts {
  year: number
  month: number // 1-12
  day: number
  hour: number
  minute: number
  second: number
  weekday: number // 1 = Sunday ... 7 = Saturday, like Foundation
}

const formatters = new Map<string, Intl.DateTimeFormat>()

function formatter(timeZone: string): Intl.DateTimeFormat {
  let f = formatters.get(timeZone)
  if (!f) {
    f = new Intl.DateTimeFormat('en-US', {
      timeZone,
      hourCycle: 'h23',
      year: 'numeric',
      month: 'numeric',
      day: 'numeric',
      hour: 'numeric',
      minute: 'numeric',
      second: 'numeric',
      weekday: 'short',
    })
    formatters.set(timeZone, f)
  }
  return f
}

const WEEKDAYS: Record<string, number> = { Sun: 1, Mon: 2, Tue: 3, Wed: 4, Thu: 5, Fri: 6, Sat: 7 }

/** Wall-clock parts of an instant (milliseconds since 1970 UTC) in a time zone. */
export function localParts(ms: number, timeZone: string): LocalParts {
  const out: Record<string, string> = {}
  for (const p of formatter(timeZone).formatToParts(new Date(Math.floor(ms / 1000) * 1000))) out[p.type] = p.value
  return {
    year: Number(out.year),
    month: Number(out.month),
    day: Number(out.day),
    hour: Number(out.hour) % 24,
    minute: Number(out.minute),
    second: Number(out.second),
    weekday: WEEKDAYS[out.weekday] ?? 1,
  }
}

/** Offset of the zone from UTC at an instant, in milliseconds (positive east of Greenwich). */
export function offsetAt(ms: number, timeZone: string): number {
  const p = localParts(ms, timeZone)
  const asUTC = Date.UTC(p.year, p.month - 1, p.day, p.hour, p.minute, p.second)
  return asUTC - Math.floor(ms / 1000) * 1000
}

/**
 * The instant at a wall-clock time in a zone. A time skipped by a clock change moves forward by the
 * gap, and a repeated time gives the earlier instant, as Foundation's Calendar does.
 */
export function zonedTime(
  year: number, month: number, day: number,
  hour = 0, minute = 0, second = 0, timeZone: string,
): number {
  const guess = Date.UTC(year, month - 1, day, hour, minute, second)
  const before = offsetAt(guess - 86400000, timeZone)
  const after = offsetAt(guess + 86400000, timeZone)
  // Try the earlier offset first, so a repeated hour gives its first occurrence.
  for (const offset of before >= after ? [before, after] : [after, before]) {
    const t = guess - offset
    const p = localParts(t, timeZone)
    if (p.year === year && p.month === month && p.day === day && p.hour === hour && p.minute === minute) return t
  }
  // Skipped by a clock change: use the offset from before the change, which lands after the gap.
  return guess - before
}

/** Start of the local day that contains `ms`. */
export function startOfDay(ms: number, timeZone: string): number {
  const p = localParts(ms, timeZone)
  return zonedTime(p.year, p.month, p.day, 0, 0, 0, timeZone)
}

/** Same wall-clock time `days` days later (or earlier), like Calendar.date(byAdding: .day, ...). */
export function addDays(ms: number, days: number, timeZone: string): number {
  const p = localParts(ms, timeZone)
  const d = new Date(Date.UTC(p.year, p.month - 1, p.day + days))
  const sub = ms - Math.floor(ms / 1000) * 1000
  return zonedTime(d.getUTCFullYear(), d.getUTCMonth() + 1, d.getUTCDate(), p.hour, p.minute, p.second, timeZone) + sub
}

/** That day at a given hour, like Calendar.date(bySettingHour:minute:second:of:). */
export function atHour(ms: number, hour: number, minute: number, second: number, timeZone: string): number {
  const p = localParts(ms, timeZone)
  return zonedTime(p.year, p.month, p.day, hour, minute, second, timeZone)
}

/** Whole calendar days from one local date to another. */
export function daysBetween(fromMs: number, toMs: number, timeZone: string): number {
  const a = localParts(fromMs, timeZone)
  const b = localParts(toMs, timeZone)
  return Math.round((Date.UTC(b.year, b.month - 1, b.day) - Date.UTC(a.year, a.month - 1, a.day)) / 86400000)
}

export function isValidTimeZone(timeZone: string): boolean {
  try {
    new Intl.DateTimeFormat('en-US', { timeZone })
    return true
  } catch {
    return false
  }
}
