// Everything the page shows for one place and moment, worked out the way the app's dashboard does
// (DashboardViewModel.updateTime): Nazhigai from SixPartsLib.calculateVedicTime, the Tamil date from
// TamilCalendarCalculator, and the year, tithi, nakshatra, season and ayana from VedicEngine.

import { nakshatra, tithi } from './engine/astronomy'
import { solar } from './engine/solar'
import { calculateTamilDate, type TamilDate } from './engine/tamil'
import { calculateVedicDate, endOf, nakshatraName, tithiName, type VedicDate } from './engine/vedicDate'
import { calculateVedicTime, type VedicTime } from './engine/vedicTime'
import type { Place } from './places'

export interface Panchangam {
  place: Place
  instant: number
  vedicTime: VedicTime
  vedicDate: VedicDate
  tamilDate: TamilDate
  tithiEnds: number
  nakshatraEnds: number
  /** Tithi and nakshatra at the sunrise the day is counted from, as printed panchangams give them. */
  atSunrise: { tithi: string; tithiNumber: number; nakshatra: string; nakshatraNumber: number }
  /** False when Solar found no sunrise or sunset for the day (polar day or night). */
  hasSunriseAndSunset: boolean
}

export function computePanchangam(place: Place, instant: number): Panchangam {
  const coord = { latitude: place.latitude, longitude: place.longitude }
  // The page acts as a phone set to the place's time zone.
  const tz = place.timeZone
  const vedicTime = calculateVedicTime(instant, coord, tz)
  const vedicDate = calculateVedicDate(instant, tz)
  const tamilDate = calculateTamilDate(instant, coord, tz)
  const s = solar(instant, coord)
  const t = tithi(vedicTime.sunrise).number
  const n = nakshatra(vedicTime.sunrise).number
  return {
    place,
    instant,
    vedicTime,
    vedicDate,
    tamilDate,
    tithiEnds: endOf('tithi', instant),
    nakshatraEnds: endOf('nakshatra', instant),
    atSunrise: { tithi: tithiName(t), tithiNumber: t, nakshatra: nakshatraName(n), nakshatraNumber: n },
    hasSunriseAndSunset: s !== null && s.sunrise !== null && s.sunset !== null,
  }
}
