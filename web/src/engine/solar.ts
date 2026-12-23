// A line-by-line port of the sunrise and sunset part of Solar 3.0.1
// (https://github.com/ceeK/Solar, revision c2b96f2d5fb7f835b91cefac5e83101f54643901), the library the
// iOS app uses. Keep it identical to that version, quirks included, so the web page shows the app's times.
//
// Solar is MIT licensed:
// Copyright (c) 2016-2021 Chris Howell
// Permission is hereby granted, free of charge, to any person obtaining a copy of this software and
// associated documentation files (the "Software"), to deal in the Software without restriction, including
// without limitation the rights to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
// copies of the Software, and to permit persons to whom the Software is furnished to do so, subject to the
// following conditions: The above copyright notice and this permission notice shall be included in all
// copies or substantial portions of the Software.
// THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR IMPLIED, INCLUDING BUT NOT
// LIMITED TO THE WARRANTIES OF MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO
// EVENT SHALL THE AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY, WHETHER
// IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM, OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE
// USE OR OTHER DEALINGS IN THE SOFTWARE.

export interface Coordinate {
  latitude: number
  longitude: number
}

export interface SolarTimes {
  /** Milliseconds since 1970 UTC, or null when the sun doesn't rise (or set) that day. */
  sunrise: number | null
  sunset: number | null
}

const OFFICIAL_ZENITH = 90.83

const toRadians = (d: number) => d * (Math.PI / 180.0)
const toDegrees = (r: number) => (r * 180.0) / Math.PI

/** CLLocationCoordinate2DIsValid */
export function isValidCoordinate(c: Coordinate): boolean {
  return (
    Number.isFinite(c.latitude) && Number.isFinite(c.longitude) &&
    c.latitude >= -90 && c.latitude <= 90 && c.longitude >= -180 && c.longitude <= 180
  )
}

/** `Solar(for:coordinate:)`: null for an invalid coordinate, like the Swift initializer. */
export function solar(date: number, coordinate: Coordinate): SolarTimes | null {
  if (!isValidCoordinate(coordinate)) return null
  return {
    sunrise: calculate('sunrise', date, coordinate),
    sunset: calculate('sunset', date, coordinate),
  }
}

function normalise(value: number, maximum: number): number {
  let v = value
  if (v < 0) v += maximum
  if (v > maximum) v -= maximum
  return v
}

/** Day of the year (1-366) of the UTC calendar date, as Calendar.ordinality(of: .day, in: .year). */
function utcDayOfYear(ms: number): number {
  const d = new Date(ms)
  return Math.round((Date.UTC(d.getUTCFullYear(), d.getUTCMonth(), d.getUTCDate()) - Date.UTC(d.getUTCFullYear(), 0, 1)) / 86400000) + 1
}

function calculate(kind: 'sunrise' | 'sunset', date: number, coordinate: Coordinate): number | null {
  // Get the day of the year
  const day = utcDayOfYear(date)

  // Convert longitude to hour value and calculate an approx. time
  const lngHour = coordinate.longitude / 15

  const hourTime = kind === 'sunrise' ? 6 : 18
  const t = day + (hourTime - lngHour) / 24

  // Calculate the suns mean anomaly
  const M = 0.9856 * t - 3.289

  // Calculate the sun's true longitude
  const subexpression1 = 1.916 * Math.sin(toRadians(M))
  const subexpression2 = 0.020 * Math.sin(2 * toRadians(M))
  let L = M + subexpression1 + subexpression2 + 282.634

  // Normalise L into [0, 360] range
  L = normalise(L, 360)

  // Calculate the Sun's right ascension
  let RA = toDegrees(Math.atan(0.91764 * Math.tan(toRadians(L))))

  // Normalise RA into [0, 360] range
  RA = normalise(RA, 360)

  // Right ascension value needs to be in the same quadrant as L...
  const Lquadrant = Math.floor(L / 90) * 90
  const RAquadrant = Math.floor(RA / 90) * 90
  RA = RA + (Lquadrant - RAquadrant)

  // Convert RA into hours
  RA = RA / 15

  // Calculate Sun's declination
  const sinDec = 0.39782 * Math.sin(toRadians(L))
  const cosDec = Math.cos(Math.asin(sinDec))

  // Calculate the Sun's local hour angle
  const cosH =
    (Math.cos(toRadians(OFFICIAL_ZENITH)) - sinDec * Math.sin(toRadians(coordinate.latitude))) /
    (cosDec * Math.cos(toRadians(coordinate.latitude)))

  // No sunrise
  if (!(cosH < 1)) return null
  // No sunset
  if (!(cosH > -1)) return null

  // Finish calculating H and convert into hours
  const tempH = kind === 'sunrise' ? 360 - toDegrees(Math.acos(cosH)) : toDegrees(Math.acos(cosH))
  const H = tempH / 15.0

  // Calculate local mean time of rising
  const T = H + RA - 0.06571 * t - 6.622

  // Adjust time back to UTC
  let UT = T - lngHour

  // Normalise UT into [0, 24] range
  UT = normalise(UT, 24)

  // Calculate all of the sunrise's / sunset's date components
  const hour = Math.floor(UT)
  const minute = Math.floor((UT - hour) * 60.0)
  const second = ((UT - hour) * 60 - minute) * 60.0

  const shouldBeYesterday = lngHour > 0 && UT > 12 && kind === 'sunrise'
  const shouldBeTomorrow = lngHour < 0 && UT < 12 && kind === 'sunset'

  let setDate: number
  if (shouldBeYesterday) setDate = date - 60 * 60 * 24 * 1000
  else if (shouldBeTomorrow) setDate = date + 60 * 60 * 24 * 1000
  else setDate = date

  const s = new Date(setDate)
  // Int(...) in Swift truncates toward zero.
  return Date.UTC(s.getUTCFullYear(), s.getUTCMonth(), s.getUTCDate(), Math.trunc(hour), Math.trunc(minute), Math.trunc(second))
}
