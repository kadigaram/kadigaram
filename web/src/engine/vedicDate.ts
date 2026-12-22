// Port of KadigaramCore's VedicEngine.calculateVedicDate and SamvatsaraTable. Keep it in step with
// the Swift code, including its known shortcuts: the year name follows the Gregorian year, and the
// season (Ritu) follows the Sun's tropical longitude.

import { ayana, nakshatra, sunLongitude, tithi, type Ayana } from './astronomy'
import { RITUS, type Ritu } from './tamil'
import { localParts } from './zone'

export const TITHI_KEYS = [
  'tithi_prathamai', 'tithi_thuthiyai', 'tithi_thirithiyai', 'tithi_chathurthi', 'tithi_panchami',
  'tithi_shasti', 'tithi_sapthami', 'tithi_ashtami', 'tithi_navami', 'tithi_dhasami', 'tithi_ekadhasi',
  'tithi_dhuvalhasi', 'tithi_thirayodhasi', 'tithi_chathurdhasi', 'tithi_pournami',
  'tithi_prathamai', 'tithi_thuthiyai', 'tithi_thirithiyai', 'tithi_chathurthi', 'tithi_panchami',
  'tithi_shasti', 'tithi_sapthami', 'tithi_ashtami', 'tithi_navami', 'tithi_dhasami', 'tithi_ekadhasi',
  'tithi_dhuvalhasi', 'tithi_thirayodhasi', 'tithi_chathurdhasi', 'tithi_amavasai',
] as const

export const NAKSHATRA_KEYS = [
  'nakshatra_ashwini', 'nakshatra_bharani', 'nakshatra_krittika', 'nakshatra_rohini', 'nakshatra_mrigashira',
  'nakshatra_ardra', 'nakshatra_punarvasu', 'nakshatra_pushya', 'nakshatra_ashlesha', 'nakshatra_magha',
  'nakshatra_purva_phalguni', 'nakshatra_uttara_phalguni', 'nakshatra_hasta', 'nakshatra_chitra', 'nakshatra_swati',
  'nakshatra_vishakha', 'nakshatra_anuradha', 'nakshatra_jyeshtha', 'nakshatra_mula', 'nakshatra_purva_ashadha',
  'nakshatra_uttara_ashadha', 'nakshatra_shravana', 'nakshatra_dhanishta', 'nakshatra_shatabhisha',
  'nakshatra_purva_bhadrapada', 'nakshatra_uttara_bhadrapada', 'nakshatra_revati',
] as const

export const SAMVATSARA_KEYS = [
  'year_prabhava', 'year_vibhava', 'year_shukla', 'year_pramoduta', 'year_prajotpatti', 'year_angirasa',
  'year_srimukha', 'year_bhava', 'year_yuva', 'year_dhatru', 'year_ishwara', 'year_bahudhanya',
  'year_pramathi', 'year_vikrama', 'year_vrusha', 'year_chitrabhanu', 'year_subhanu', 'year_tarana',
  'year_parthiva', 'year_vyaya', 'year_sarvajit', 'year_sarvadhari', 'year_virodhi', 'year_vikruti',
  'year_khara', 'year_nandana', 'year_vijaya', 'year_jaya', 'year_manmatha', 'year_durmukhi',
  'year_hevilambi', 'year_vilambi', 'year_vikari', 'year_sharvari', 'year_plava', 'year_shubhakrut',
  'year_shobhakrut', 'year_krodhi', 'year_viswavasu', 'year_parabhava', 'year_plavanga', 'year_keelaka',
  'year_soumya', 'year_sadharana', 'year_virodhikrut', 'year_paridhavi', 'year_pramadicha', 'year_ananda',
  'year_rakshasa', 'year_nala', 'year_pingala', 'year_kalayukti', 'year_siddharthi', 'year_roudri',
  'year_durmati', 'year_dundubhi', 'year_rudhirodgari', 'year_raktakshi', 'year_krodhana', 'year_akshaya',
] as const

/** SamvatsaraTable.indexInCycle: 1988 is year 1 (Prabhava). */
export function samvatsaraIndex(year: number): number {
  const offset = year - 1988 + 1
  const modulo = offset % 60
  return modulo <= 0 ? modulo + 60 : modulo
}

export function samvatsaraName(year: number): string {
  return SAMVATSARA_KEYS[samvatsaraIndex(year) - 1]
}

export function tithiName(n: number): string {
  return n >= 1 && n <= 30 ? TITHI_KEYS[n - 1] : 'tithi_prathamai'
}

export function nakshatraName(n: number): string {
  return n >= 1 && n <= 27 ? NAKSHATRA_KEYS[n - 1] : 'nakshatra_ashwini'
}

export type Paksha = 'shukla' | 'krishna'

export interface VedicDate {
  samvatsara: string
  samvatsaraIndex: number
  paksha: Paksha
  pakshamIllumination: number
  tithi: string
  tithiNumber: number
  tithiProgress: number
  nakshatra: string
  nakshatraNumber: number
  nakshatraProgress: number
  day: number
  ayana: Ayana
  ritu: Ritu
}

/** VedicEngine.calculateVedicDate for the solar calendar (the dashboard shows the Tamil month separately). */
export function calculateVedicDate(date: number, deviceTimeZone: string): VedicDate {
  const p = localParts(date, deviceTimeZone)
  const t = tithi(date)
  const n = nakshatra(date)
  const monthIndex = Math.trunc(sunLongitude(date) / 30.0) % 12
  return {
    samvatsara: samvatsaraName(p.year),
    samvatsaraIndex: samvatsaraIndex(p.year),
    paksha: t.number <= 15 ? 'shukla' : 'krishna',
    pakshamIllumination: t.number <= 15 ? t.number / 15.0 : (30 - t.number) / 15.0,
    tithi: tithiName(t.number),
    tithiNumber: t.number,
    tithiProgress: t.progress,
    nakshatra: nakshatraName(n.number),
    nakshatraNumber: n.number,
    nakshatraProgress: n.progress,
    day: p.day,
    ayana: ayana(date),
    ritu: RITUS[Math.trunc(monthIndex / 2)],
  }
}

/**
 * When the tithi or nakshatra in force at `date` ends. The app doesn't show this; the web page does,
 * because printed panchangams give end times and testers compare against them. Uses the same Moon and
 * Sun formulas, searching forward in 10-minute steps and then to the second.
 */
export function endOf(kind: 'tithi' | 'nakshatra', date: number): number {
  const f = kind === 'tithi' ? tithi : nakshatra
  const start = f(date).number
  const step = 10 * 60 * 1000
  let low = date
  let high = date + step
  // A tithi or nakshatra lasts at most about 27 hours.
  for (let i = 0; i < 2 * 24 * 6 && f(high).number === start; i++) {
    low = high
    high += step
  }
  while (high - low > 1000) {
    const mid = (low + high) / 2
    if (f(mid).number === start) low = mid
    else high = mid
  }
  return high
}
