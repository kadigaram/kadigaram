// Port of SixPartsLib.calculateVedicTime (SixPartsLib.swift). Keep it in step with the Swift code.
//
// The Swift code uses Calendar.current, the phone's own time zone, for its 6 AM fallback and for
// "yesterday". The web page passes the chosen place's time zone as that phone time zone.

import { solar, type Coordinate } from './solar'
import { addDays, atHour } from './zone'

export interface VedicTime {
  nazhigai: number
  vinazhigai: number
  percentElapsed: number
  progressIndicatorAngle: number
  /** The sunrise the count started from. */
  sunrise: number
  sunset: number
  isDaytime: boolean
}

export function calculateVedicTime(date: number, location: Coordinate, deviceTimeZone: string): VedicTime {
  const s = solar(date, location)

  const defaultSunrise = atHour(date, 6, 0, 0, deviceTimeZone)
  const defaultSunset = atHour(date, 18, 0, 0, deviceTimeZone)

  const sunrise = s?.sunrise ?? defaultSunrise
  const sunset = s?.sunset ?? defaultSunset

  let referenceSunrise = sunrise
  const elapsed = (date - sunrise) / 1000

  if (elapsed < 0) {
    const yesterday = addDays(date, -1, deviceTimeZone)
    const yesterSolar = solar(yesterday, location)
    referenceSunrise = yesterSolar?.sunrise ?? addDays(defaultSunrise, -1, deviceTimeZone)
  }

  const effectiveElapsed = (date - referenceSunrise) / 1000
  const totalMinutes = effectiveElapsed / 60.0
  const totalNazhigai = totalMinutes / 24.0

  const nazhigai = Math.trunc(totalNazhigai)
  const fractionalNazhigai = totalNazhigai - nazhigai
  const vinazhigai = Math.trunc(fractionalNazhigai * 60)

  const isDaytime = date >= sunrise && date < sunset

  const percent = (effectiveElapsed % 86400) / 86400.0

  return {
    nazhigai: nazhigai % 60,
    vinazhigai,
    percentElapsed: percent,
    progressIndicatorAngle: percent * 360.0,
    sunrise: referenceSunrise,
    sunset,
    isDaytime,
  }
}
