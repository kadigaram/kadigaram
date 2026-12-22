// The report a tester sends when something looks wrong. It is written in English whatever the page
// language, with the app keys next to the words, so it can be checked against the code.

import { appWord } from './i18n'
import type { Panchangam } from './panchangam'

export const REPO = 'kadigaram/kadigaram'

function stamp(ms: number, timeZone: string): string {
  const parts = new Intl.DateTimeFormat('en-CA', {
    timeZone, year: 'numeric', month: '2-digit', day: '2-digit', hour: '2-digit', minute: '2-digit', second: '2-digit', hourCycle: 'h23',
  }).formatToParts(ms)
  const get = (t: string) => parts.find((p) => p.type === t)?.value ?? ''
  return `${get('year')}-${get('month')}-${get('day')} ${get('hour')}:${get('minute')}:${get('second')}`
}

export function reportText(p: Panchangam, testerNote: string, pageLink: string, version: string): string {
  const tz = p.place.timeZone
  const w = (key: string) => `${appWord(key, 'en')} (${key})`
  const lines = [
    '### What my panchangam says',
    testerNote.trim() || '(not filled in)',
    '',
    '### Where and when',
    `- Place: ${p.place.name}`,
    `- Latitude, longitude: ${p.place.latitude.toFixed(4)}, ${p.place.longitude.toFixed(4)}`,
    `- Time zone: ${tz}`,
    `- Local time checked: ${stamp(p.instant, tz)}`,
    `- Page link: ${pageLink}`,
    '',
    '### What the web version showed',
    `- Nazhigai: ${String(p.vedicTime.nazhigai).padStart(2, '0')}:${String(p.vedicTime.vinazhigai).padStart(2, '0')}`,
    `- Sunrise counted from: ${stamp(p.vedicTime.sunrise, tz)}`,
    `- Sunset: ${p.hasSunriseAndSunset ? stamp(p.vedicTime.sunset, tz) : 'none (polar day or night)'}`,
    `- Tithi: ${w(p.vedicDate.tithi)}, number ${p.vedicDate.tithiNumber}, ${p.vedicDate.paksha}, until ${stamp(p.tithiEnds, tz)}`,
    `- Nakshatra: ${w(p.vedicDate.nakshatra)}, number ${p.vedicDate.nakshatraNumber}, until ${stamp(p.nakshatraEnds, tz)}`,
    `- At sunrise: tithi ${p.atSunrise.tithiNumber}, nakshatra ${p.atSunrise.nakshatraNumber}`,
    `- Tamil date: ${w(p.tamilDate.monthName)} ${p.tamilDate.dayNumber} (Sankranti ${stamp(p.tamilDate.sankrantiTimestamp, tz)})`,
    `- Year: ${w(p.vedicDate.samvatsara)}`,
    `- Season: ${w(p.vedicDate.ritu)}`,
    `- Ayana: ${p.vedicDate.ayana}`,
    '',
    `Web version ${version}, browser: ${typeof navigator === 'undefined' ? 'unknown' : navigator.userAgent}`,
  ]
  return lines.join('\n')
}

export function reportTitle(p: Panchangam): string {
  const date = stamp(p.instant, p.place.timeZone).slice(0, 10)
  return `Web test: ${p.place.name.split(',')[0]} ${date} looks wrong`
}

/** A link that opens a new GitHub issue on the repository with the report filled in. */
export function gitHubIssueLink(title: string, body: string): string {
  const url = new URL(`https://github.com/${REPO}/issues/new`)
  url.searchParams.set('title', title)
  url.searchParams.set('body', body)
  return url.toString()
}
