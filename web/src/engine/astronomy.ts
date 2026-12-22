// Port of SixPartsLib's AstronomicalCalculator.swift (kadigaram/ios/SixPartsLib/Sources/SixPartsLib/Calculators).
// Keep it in step with the Swift file: same formulas, same constants.
//
// Swift's truncatingRemainder(dividingBy:) keeps the sign of the dividend, exactly like JavaScript's %.

const RAD = Math.PI / 180.0

/** Julian Day from milliseconds since 1970 UTC (JD 2440587.5 = 1970-01-01 00:00 UTC). */
export function julianDay(ms: number): number {
  return ms / 1000 / 86400.0 + 2440587.5
}

/** Sun's tropical ecliptic longitude in degrees (simplified Meeus). */
export function sunLongitude(ms: number): number {
  const jd = julianDay(ms)
  const t = (jd - 2451545.0) / 36525.0

  let l0 = 280.46646 + 36000.76983 * t + 0.0003032 * t * t
  l0 = l0 % 360.0
  if (l0 < 0) l0 += 360

  let m = 357.52911 + 35999.05029 * t - 0.0001537 * t * t
  m = m % 360.0

  const c =
    (1.914602 - 0.004817 * t - 0.000014 * t * t) * Math.sin((m * Math.PI) / 180.0) +
    (0.019993 - 0.000101 * t) * Math.sin((2 * m * Math.PI) / 180.0) +
    0.000289 * Math.sin((3 * m * Math.PI) / 180.0)

  let longitude = l0 + c
  longitude = longitude % 360.0
  if (longitude < 0) longitude += 360
  return longitude
}

/** TT - UTC (Delta T) in seconds. */
export const DELTA_T = 69.2

/** Moon's geocentric tropical longitude (no nutation), Meeus chapter 47, for an instant in UTC. */
export function moonLongitude(ms: number): number {
  return moonLongitudeJDE(julianDay(ms) + DELTA_T / 86400.0)
}

/** Meeus Table 47.A, longitude column: D, M, M', F and the sine coefficient in 0.000001 degree. */
const MOON_TERMS: ReadonlyArray<readonly [number, number, number, number, number]> = [
  [0, 0, 1, 0, 6288774], [2, 0, -1, 0, 1274027], [2, 0, 0, 0, 658314], [0, 0, 2, 0, 213618],
  [0, 1, 0, 0, -185116], [0, 0, 0, 2, -114332], [2, 0, -2, 0, 58793], [2, -1, -1, 0, 57066],
  [2, 0, 1, 0, 53322], [2, -1, 0, 0, 45758], [0, 1, -1, 0, -40923], [1, 0, 0, 0, -34720],
  [0, 1, 1, 0, -30383], [2, 0, 0, -2, 15327], [0, 0, 1, 2, -12528], [0, 0, 1, -2, 10980],
  [4, 0, -1, 0, 10675], [0, 0, 3, 0, 10034], [4, 0, -2, 0, 8548], [2, 1, -1, 0, -7888],
  [2, 1, 0, 0, -6766], [1, 0, -1, 0, -5163], [1, 1, 0, 0, 4987], [2, -1, 1, 0, 4036],
  [2, 0, 2, 0, 3994], [4, 0, 0, 0, 3861], [2, 0, -3, 0, 3665], [0, 1, -2, 0, -2689],
  [2, 0, -1, 2, -2602], [2, -1, -2, 0, 2390], [1, 0, 1, 0, -2348], [2, -2, 0, 0, 2236],
  [0, 1, 2, 0, -2120], [0, 2, 0, 0, -2069], [2, -2, -1, 0, 2048], [2, 0, 1, -2, -1773],
  [2, 0, 0, 2, -1595], [4, -1, -1, 0, 1215], [0, 0, 2, 2, -1110], [3, 0, -1, 0, -892],
  [2, 1, 1, 0, -810], [4, -1, -2, 0, 759], [0, 2, -1, 0, -713], [2, 2, -1, 0, -700],
  [2, 1, -2, 0, 691], [2, -1, 0, -2, 596], [4, 0, 1, 0, 549], [0, 0, 4, 0, 537],
  [4, -1, 0, 0, 520], [1, 0, -2, 0, -487], [2, 1, 0, -2, -399], [0, 0, 2, -2, -381],
  [1, 1, 1, 0, 351], [3, 0, -2, 0, -340], [4, 0, -3, 0, 330], [2, -1, 2, 0, 327],
  [0, 2, 1, 0, -323], [1, 1, -1, 0, 299], [2, 0, 3, 0, 294],
]

/** Meeus chapter 47 longitude for a Julian Ephemeris Day (Terrestrial Time). */
export function moonLongitudeJDE(jde: number): number {
  const t = (jde - 2451545.0) / 36525.0
  const t2 = t * t
  const t3 = t2 * t
  const t4 = t3 * t

  const lPrime = 218.3164477 + 481267.88123421 * t - 0.0015786 * t2 + t3 / 538841.0 - t4 / 65194000.0
  const d = 297.8501921 + 445267.1114034 * t - 0.0018819 * t2 + t3 / 545868.0 - t4 / 113065000.0
  const m = 357.5291092 + 35999.0502909 * t - 0.0001536 * t2 + t3 / 24490000.0
  const mPrime = 134.9633964 + 477198.8675055 * t + 0.0087414 * t2 + t3 / 69699.0 - t4 / 14712000.0
  const f = 93.272095 + 483202.0175233 * t - 0.0036539 * t2 - t3 / 3526000.0 + t4 / 863310000.0

  const a1 = 119.75 + 131.849 * t
  const a2 = 53.09 + 479264.29 * t

  const e = 1.0 - 0.002516 * t - 0.0000074 * t2

  let sigmaL = 0.0
  for (const [td, tm, tmp, tf, coef] of MOON_TERMS) {
    const argument = (td * d + tm * m + tmp * mPrime + tf * f) % 360.0
    let coefficient = coef
    const am = Math.abs(tm)
    if (am === 1) coefficient *= e
    else if (am === 2) coefficient *= e * e
    sigmaL += coefficient * Math.sin(argument * RAD)
  }
  sigmaL += 3958.0 * Math.sin((a1 % 360.0) * RAD)
  sigmaL += 1962.0 * Math.sin(((lPrime - f) % 360.0) * RAD)
  sigmaL += 318.0 * Math.sin((a2 % 360.0) * RAD)

  let longitude = (lPrime + sigmaL / 1_000_000.0) % 360.0
  if (longitude < 0) longitude += 360
  return longitude
}

/** Lahiri ayanamsa (linear model) in degrees. */
export function lahiriAyanamsa(ms: number): number {
  const t = (julianDay(ms) - 2451545.0) / 36525.0
  return 23.854722 + 1.396971 * t
}

/** Sun's sidereal (Lahiri) longitude, for Sankranti. */
export function siderealSunLongitude(ms: number): number {
  let sidereal = sunLongitude(ms) - lahiriAyanamsa(ms)
  while (sidereal < 0) sidereal += 360
  while (sidereal >= 360) sidereal -= 360
  return sidereal
}

export interface Position {
  number: number
  progress: number
}

/** Tithi 1-30 from the Moon-Sun elongation. */
export function tithi(ms: number): Position {
  let diff = moonLongitude(ms) - sunLongitude(ms)
  if (diff < 0) diff += 360
  const tithiFloat = diff / 12.0
  return { number: (Math.trunc(tithiFloat) % 30) + 1, progress: tithiFloat % 1.0 }
}

/** Nakshatra 1-27 from the Moon's sidereal (Lahiri) longitude. */
export function nakshatra(ms: number): Position {
  let sidereal = moonLongitude(ms) - lahiriAyanamsa(ms)
  if (sidereal < 0) sidereal += 360
  if (sidereal >= 360) sidereal -= 360
  const nakshatraFloat = sidereal / (360.0 / 27.0)
  return { number: (Math.trunc(nakshatraFloat) % 27) + 1, progress: nakshatraFloat % 1.0 }
}

export type Ayana = 'uttarayanam' | 'dakshinayanam'

/** Ayana switches at the solstices (tropical 90 and 270 degrees). */
export function ayana(ms: number): Ayana {
  const longitude = sunLongitude(ms)
  return longitude >= 90.0 && longitude < 270.0 ? 'dakshinayanam' : 'uttarayanam'
}
