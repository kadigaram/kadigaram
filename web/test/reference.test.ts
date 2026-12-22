// Checks the web port against the same published panchangam values as the iOS app's
// PanchangamReferenceTests and TamilMonthStarts2027Tests, read from fixtures/panchangam.

import { describe, expect, it } from 'vitest'
import { nakshatra, tithi } from '../src/engine/astronomy'
import { calculateTamilDate } from '../src/engine/tamil'
import { calculateVedicTime } from '../src/engine/vedicTime'
import { addDays, localParts } from '../src/engine/zone'
import { fixture, hhmmss, local } from './helpers'

interface Place { latitude: number; longitude: number; timeZone: string }
interface Day {
  place: string; date: string; sunrise: string; tithi: number; nakshatra: number
  tamil?: { month: string; day: number }; note: string
}
interface ReferenceFile { sunriseToleranceSeconds: number; places: Record<string, Place>; days: Day[] }
interface MonthStart { dayOne: string; month: string; previousMonth: string; previousLastDay: number; note: string }
interface MonthFile { place: Place; monthStarts: MonthStart[] }

const ref = fixture<ReferenceFile>('reference-days.json')
const months = fixture<MonthFile>('tamil-month-starts-2027.json')

/**
 * Cases that don't match the reference yet, as "<place> <date> <check>". Keep this in step with
 * knownMismatches in the Swift tests: both run the same calculations. A listed case that starts to
 * match fails, so the list can't go stale.
 */
const knownMismatches = new Set<string>([])

function check(key: string, matches: boolean, message: string) {
  if (knownMismatches.has(key)) {
    expect(matches, `${key} now matches; remove it from knownMismatches`).toBe(false)
  } else {
    expect(matches, message).toBe(true)
  }
}

describe('reference days', () => {
  for (const day of ref.days) {
    const place = ref.places[day.place]
    const coord = { latitude: place.latitude, longitude: place.longitude }
    const tz = place.timeZone

    it(`${day.place} ${day.date} sunrise ${day.sunrise}`, () => {
      const expected = local(day.date, day.sunrise, tz)
      const time = calculateVedicTime(local(day.date, '12:00', tz), coord, tz)
      const diff = (time.sunrise - expected) / 1000
      console.log(`PANCHANGAM ${day.place} ${day.date} sunrise: reference ${day.sunrise}, web ${hhmmss(time.sunrise, tz)} (${Math.round(diff)}s)`)
      check(`${day.place} ${day.date} sunrise`, Math.abs(diff) <= ref.sunriseToleranceSeconds,
        `sunrise ${hhmmss(time.sunrise, tz)}, panchangam ${day.sunrise} (off by ${Math.round(diff)}s)`)
    })

    it(`${day.place} ${day.date} tithi ${day.tithi}`, () => {
      const actual = tithi(local(day.date, day.sunrise, tz)).number
      check(`${day.place} ${day.date} tithi`, actual === day.tithi, `tithi at sunrise ${actual}, panchangam ${day.tithi} (${day.note})`)
    })

    it(`${day.place} ${day.date} nakshatra ${day.nakshatra}`, () => {
      const actual = nakshatra(local(day.date, day.sunrise, tz)).number
      check(`${day.place} ${day.date} nakshatra`, actual === day.nakshatra,
        `nakshatra at sunrise ${actual}, panchangam ${day.nakshatra} (${day.note})`)
    })

    if (day.tamil) {
      const tamil = day.tamil
      for (const time of ['07:00', '21:00']) {
        it(`${day.place} ${day.date} tamil ${time}`, () => {
          const t = calculateTamilDate(local(day.date, time, tz), coord, tz)
          check(`${day.place} ${day.date} tamil ${time}`, t.monthName === tamil.month && t.dayNumber === tamil.day,
            `Tamil date ${t.monthName} ${t.dayNumber}, panchangam ${tamil.month} ${tamil.day} (${day.note})`)
        })
      }
    }
  }

  it('lists only real cases as known mismatches', () => {
    const keys = new Set<string>()
    for (const day of ref.days) {
      for (const c of ['sunrise', 'tithi', 'nakshatra']) keys.add(`${day.place} ${day.date} ${c}`)
      if (day.tamil) for (const t of ['07:00', '21:00']) keys.add(`${day.place} ${day.date} tamil ${t}`)
    }
    expect([...knownMismatches].filter((k) => !keys.has(k))).toEqual([])
  })
})

describe('Tamil month starts 2027', () => {
  const { place } = months
  const coord = { latitude: place.latitude, longitude: place.longitude }
  const tz = place.timeZone

  it('lists every month once', () => {
    expect(new Set(months.monthStarts.map((m) => m.month)).size).toBe(12)
  })

  for (const start of months.monthStarts) {
    for (const time of ['07:00', '21:00']) {
      it(`${start.dayOne} ${time} is ${start.month} 1`, () => {
        const t = calculateTamilDate(local(start.dayOne, time, tz), coord, tz)
        expect(`${t.monthName} ${t.dayNumber}`, start.note).toBe(`${start.month} 1`)
      })
    }
    it(`day before ${start.dayOne} is ${start.previousMonth} ${start.previousLastDay}`, () => {
      const before = addDays(local(start.dayOne, '12:00', tz), -1, tz)
      const p = localParts(before, tz)
      expect(p.hour).toBe(12)
      const t = calculateTamilDate(before, coord, tz)
      expect(`${t.monthName} ${t.dayNumber}`).toBe(`${start.previousMonth} ${start.previousLastDay}`)
    })
  }
})
