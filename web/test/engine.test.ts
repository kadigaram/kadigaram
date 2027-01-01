// Unit checks that mirror the iOS app's MoonLongitudeTests, NazhigaiConversionTests and
// UnusualPlacesTests, so the port is held to the same numbers.

import { describe, expect, it } from 'vitest'
import { ayana, moonLongitude, moonLongitudeJDE } from '../src/engine/astronomy'
import { solar } from '../src/engine/solar'
import { calculateTamilDate, TAMIL_MONTHS } from '../src/engine/tamil'
import { calculateVedicDate, samvatsaraName } from '../src/engine/vedicDate'
import { calculateVedicTime } from '../src/engine/vedicTime'
import { addDays, localParts, startOfDay, zonedTime } from '../src/engine/zone'
import { tithiWithPaksha } from '../src/i18n'
import { local } from './helpers'

const chennai = { latitude: 13.0827, longitude: 80.2707 }
const tromso = { latitude: 69.6492, longitude: 18.9553 }
const auckland = { latitude: -36.8485, longitude: 174.7633 }

describe('Moon longitude (MoonLongitudeTests)', () => {
  it('matches Meeus example 47.a', () => {
    expect(moonLongitudeJDE(2448724.5)).toBeCloseTo(133.162655, 6)
  })

  it('matches the Swiss Ephemeris within 0.01 degree', () => {
    const cases: [string, number][] = [
      ['2024-03-25T07:00:00Z', 185.1192], ['2025-01-29T12:36:00Z', 309.8564],
      ['2025-09-07T18:00:00Z', 345.2865], ['2026-04-08T00:31:00Z', 264.2815],
      ['2026-07-14T09:49:00Z', 112.0402], ['2026-11-26T12:26:00Z', 90.9902],
      ['2027-06-01T03:15:00Z', 21.9615], ['2030-12-31T23:00:00Z', 14.8618],
    ]
    for (const [utc, lon] of cases) {
      let d = moonLongitude(Date.parse(utc)) - lon
      if (d > 180) d -= 360
      if (d < -180) d += 360
      expect(Math.abs(d), utc).toBeLessThan(0.01)
    }
  })
})

describe('Nazhigai (NazhigaiConversionTests)', () => {
  const tz = 'Asia/Kolkata'
  it('is 0:0 at sunrise and 2:30 an hour later', () => {
    const sunrise = calculateVedicTime(local('2026-06-01', '12:00', tz), chennai, tz).sunrise
    const atSunrise = calculateVedicTime(sunrise, chennai, tz)
    expect([atSunrise.nazhigai, atSunrise.vinazhigai]).toEqual([0, 0])
    const hourLater = calculateVedicTime(sunrise + 3600 * 1000 + 1000, chennai, tz)
    expect([hourLater.nazhigai, hourLater.vinazhigai]).toEqual([2, 30])
  })

  it('counts the night from the previous sunrise', () => {
    const night = local('2026-06-02', '02:00', tz)
    const time = calculateVedicTime(night, chennai, tz)
    expect(localParts(time.sunrise, tz).day).toBe(1)
    expect(time.isDaytime).toBe(false)
  })

  it('gives a valid count through polar day and night in Tromsø', () => {
    for (const day of ['2027-06-21', '2027-12-15']) {
      expect(solar(local(day, '12:00', 'Europe/Oslo'), tromso)?.sunrise).toBeNull()
      for (const hour of [0, 6, 12, 18, 23]) {
        const t = calculateVedicTime(local(day, `${hour}:00`, 'Europe/Oslo'), tromso, 'Europe/Oslo')
        expect(t.nazhigai).toBeGreaterThanOrEqual(0)
        expect(t.nazhigai).toBeLessThan(60)
        expect(t.percentElapsed).toBeGreaterThanOrEqual(0)
        expect(t.percentElapsed).toBeLessThan(1)
        expect(TAMIL_MONTHS).toContain(calculateTamilDate(local(day, `${hour}:00`, 'Europe/Oslo'), tromso, 'Europe/Oslo').monthName)
      }
    }
  })

  // The app has a known issue here (UnusualPlacesTests.knownIssues): before about 13:00 in Auckland, Solar
  // works out sunrise for the UTC day, which is still the previous day. The web port must show the same
  // instants the app printed in CI (Unusual places job, run 50174882442).
  it('gives the same Auckland sunrises as the app, known issue included', () => {
    const tz = 'Pacific/Auckland'
    const at = (time: string) => new Date(calculateVedicTime(local('2027-01-17', time, tz), auckland, tz).sunrise).toISOString()
    expect(at('18:00')).toBe('2027-01-16T17:19:41.000Z') // 06:19:41 NZDT on the 17th, almanac 06:20
    expect(at('09:00')).toBe('2027-01-15T17:18:39.000Z') // the 16th's sunrise: the known issue
    expect(at('12:00')).toBe('2027-01-15T17:18:39.000Z')
  })
})

describe('Vedic date', () => {
  it('follows the Gregorian year for the year name, like the app', () => {
    expect(samvatsaraName(2026)).toBe('year_viswavasu')
    expect(samvatsaraName(2027)).toBe('year_parabhava')
    expect(calculateVedicDate(local('2027-01-01', '10:00', 'Asia/Kolkata'), 'Asia/Kolkata').samvatsara).toBe('year_parabhava')
  })

  it('switches Ayana at the solstices', () => {
    expect(ayana(Date.parse('2026-12-20T00:00:00Z'))).toBe('dakshinayanam')
    expect(ayana(Date.parse('2026-12-23T00:00:00Z'))).toBe('uttarayanam')
  })
})

describe('the half of the moon after the tithi', () => {
  it('is a letter in each language, and left out on Pournami and Amavasai', () => {
    expect(tithiWithPaksha('tithi_sapthami', 'shukla', 'en')).toBe('Sapthami\u00a0(S)')
    expect(tithiWithPaksha('tithi_ashtami', 'krishna', 'en')).toBe('Ashtami\u00a0(K)')
    expect(tithiWithPaksha('tithi_sapthami', 'shukla', 'ta')).toBe('சப்தமி\u00a0(சு)')
    expect(tithiWithPaksha('tithi_sapthami', 'krishna', 'sa')).toBe('सप्तमी\u00a0(कृ)')
    expect(tithiWithPaksha('tithi_pournami', 'shukla', 'en')).toBe('Pournami')
    expect(tithiWithPaksha('tithi_amavasai', 'krishna', 'en')).toBe('Amavasai')
  })
})

describe('time zones', () => {
  it('handles a skipped hour and a repeated hour like Foundation', () => {
    const tz = 'America/Toronto'
    // 14 March 2027, clocks go from 02:00 to 03:00: 02:30 does not exist and moves forward.
    expect(localParts(zonedTime(2027, 3, 14, 2, 30, 0, tz), tz).hour).toBe(3)
    // 7 November 2027, 01:30 happens twice: take the first (daylight time, UTC-4).
    expect(new Date(zonedTime(2027, 11, 7, 1, 30, 0, tz)).toISOString()).toBe('2027-11-07T05:30:00.000Z')
    const start = startOfDay(local('2027-03-14', '12:00', tz), tz)
    expect(localParts(addDays(start, 1, tz), tz)).toMatchObject({ day: 15, hour: 0 })
  })
})
