// Port of SixPartsLib's TamilCalendarCalculator.swift. Keep it in step with the Swift file.

import { siderealSunLongitude } from './astronomy'
import { solar, type Coordinate } from './solar'
import { atHour, daysBetween, localParts, startOfDay, addDays } from './zone'

export const TAMIL_MONTHS = [
  'month_chithirai', 'month_vaigasi', 'month_aani', 'month_aadi', 'month_aavani', 'month_purattasi',
  'month_aippasi', 'month_karthigai', 'month_margazhi', 'month_thai', 'month_masi', 'month_panguni',
] as const

export const RITUS = ['ritu_vasanta', 'ritu_grishma', 'ritu_varsha', 'ritu_sharad', 'ritu_hemanta', 'ritu_shishira'] as const
export type Ritu = (typeof RITUS)[number]

export interface TamilDate {
  monthName: string
  dayNumber: number
  sankrantiTimestamp: number
  dayOneDate: number
  rasiDegree: number
  ritu: Ritu
}

/** Ritu for a solar month by Rasi index: two months each, starting with Vasanta at Chithirai. */
export function rituForRasiIndex(rasiIndex: number): Ritu {
  return RITUS[Math.trunc((rasiIndex % 12) / 2)]
}

/**
 * Tamil date of the civil day (in `timeZone`) that contains `date`. The month is the Rasi the Sun is in
 * at that day's sunset; day 1 is the Sankranti's day if it falls before that day's sunset, else the next day.
 */
export function calculateTamilDate(date: number, location: Coordinate, timeZone: string): TamilDate {
  const dayStart = startOfDay(date, timeZone)

  const sunset = sunsetTime(date, location, timeZone)
  const sunPositionAtSunset = siderealSunLongitude(sunset)
  const rasiIndex = Math.trunc(sunPositionAtSunset / 30.0) % 12
  const monthName = TAMIL_MONTHS[rasiIndex % 12]
  const rasiDegree = rasiIndex * 30.0
  const ritu = rituForRasiIndex(rasiIndex)

  const sankrantiTime = findSankranti(rasiDegree, sunset)
  if (sankrantiTime === null) {
    return { monthName, dayNumber: 1, sankrantiTimestamp: date, dayOneDate: dayStart, rasiDegree, ritu }
  }

  const dayOneDate = applySunsetRule(sankrantiTime, location, timeZone)
  const tamilDayNumber = daysBetween(dayOneDate, dayStart, timeZone) + 1

  return {
    monthName,
    dayNumber: Math.max(1, tamilDayNumber),
    sankrantiTimestamp: sankrantiTime,
    dayOneDate,
    rasiDegree,
    ritu,
  }
}

/** Sankranti (Sun entering `targetDegree`) by binary search over the 32 days before `searchEnd`. */
export function findSankranti(targetDegree: number, searchEnd: number): number | null {
  // The Swift code works in seconds; keep that so the search stops at the same place.
  let low = searchEnd / 1000 - 32 * 86400
  let high = searchEnd / 1000
  while (high - low > 1) {
    const mid = (low + high) / 2
    const sunPos = siderealSunLongitude(mid * 1000)
    let diff = sunPos - targetDegree
    if (diff > 180) diff -= 360
    if (diff < -180) diff += 360
    if (diff < 0) low = mid
    else high = mid
  }
  return high * 1000
}

/** Start of the local day that is day 1 of the month whose Sankranti is `sankrantiTime`. */
export function applySunsetRule(sankrantiTime: number, location: Coordinate, timeZone: string): number {
  const sankrantiDayStart = startOfDay(sankrantiTime, timeZone)
  const sunset = sunsetTime(sankrantiTime, location, timeZone)
  return sankrantiTime < sunset ? sankrantiDayStart : addDays(sankrantiDayStart, 1, timeZone)
}

/** Sunset on the local civil day containing `date`: Solar is given noon UTC on the local date. */
export function sunsetTime(date: number, location: Coordinate, timeZone: string): number {
  const p = localParts(date, timeZone)
  const solarDay = Date.UTC(p.year, p.month - 1, p.day, 12, 0, 0)
  const s = solar(solarDay, location)
  if (s && s.sunset !== null) return s.sunset
  // Polar day or night: fall back to 6 PM local time
  return atHour(date, 18, 0, 0, timeZone)
}
