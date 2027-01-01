// Words for the page. The Panchangam names (months, years, tithis, nakshatras, seasons) come straight
// from the iOS app's Localizable.strings files, so the web page shows the app's own spellings. A key
// missing from a language shows as the key itself, as it does in the app, so testers can report it.

import enStrings from '../../kadigaram/ios/Kadigaram/Resources/en.lproj/Localizable.strings?raw'
import taStrings from '../../kadigaram/ios/Kadigaram/Resources/ta.lproj/Localizable.strings?raw'
import saStrings from '../../kadigaram/ios/Kadigaram/Resources/sa.lproj/Localizable.strings?raw'

export type Lang = 'en' | 'ta' | 'sa'
export const LANGS: { code: Lang; name: string }[] = [
  { code: 'en', name: 'English' },
  { code: 'ta', name: 'தமிழ்' },
  { code: 'sa', name: 'संस्कृतम्' },
]

/** Parses an Apple .strings file: lines of "key" = "value"; with C comments. */
export function parseStrings(text: string): Record<string, string> {
  const out: Record<string, string> = {}
  const noComments = text.replace(/\/\*[\s\S]*?\*\//g, '').replace(/^\s*\/\/.*$/gm, '')
  const re = /"((?:[^"\\]|\\.)*)"\s*=\s*"((?:[^"\\]|\\.)*)"\s*;/g
  const unescape = (s: string) => s.replace(/\\n/g, '\n').replace(/\\t/g, '\t').replace(/\\(["\\])/g, '$1')
  for (let m = re.exec(noComments); m; m = re.exec(noComments)) out[unescape(m[1])] = unescape(m[2])
  return out
}

const APP_STRINGS: Record<Lang, Record<string, string>> = {
  en: parseStrings(enStrings),
  ta: parseStrings(taStrings),
  sa: parseStrings(saStrings),
}

/** An app key (month_thai, tithi_navami, ...) in a language, or the key when the app has no word for it. */
export function appWord(key: string, lang: Lang): string {
  return APP_STRINGS[lang][key] || key
}

/**
 * The tithi with the letter of its half of the moon, such as "Sapthami (S)", like the app's
 * BhashaEngine.tithiWithPaksha. Pournami and Amavasai come once a month, so they get no letter.
 * The space doesn't break, so on a narrow screen the letter never ends up alone on the next line.
 */
export function tithiWithPaksha(tithi: string, paksha: 'shukla' | 'krishna', lang: Lang): string {
  const name = appWord(tithi, lang)
  if (tithi === 'tithi_pournami' || tithi === 'tithi_amavasai') return name
  return `${name}\u00a0(${appWord(`paksha_letter_${paksha}`, lang)})`
}

/**
 * Words only the web page needs. The Nazhigai label is copied from the app's ClockDialView.
 * The Tamil and Sanskrit here have not been reviewed by a native speaker yet.
 */
const UI = {
  title: { en: 'Kadigaram', ta: 'கடிகாரம்', sa: 'कडिगारम्' },
  testVersion: {
    en: 'Test version. Please compare it with your own panchangam and tell us if anything differs.',
    ta: 'சோதனைப் பதிப்பு. உங்கள் பஞ்சாங்கத்துடன் ஒப்பிட்டு, ஏதாவது வேறுபட்டால் எங்களுக்குத் தெரிவியுங்கள்.',
    sa: 'परीक्षणसंस्करणम्। स्वपञ्चाङ्गेन सह तुलयतु, किमपि भिन्नं चेत् सूचयतु।',
  },
  language: { en: 'Language', ta: 'மொழி', sa: 'भाषा' },
  place: { en: 'Place', ta: 'இடம்', sa: 'स्थानम्' },
  useMyLocation: { en: 'Use my location', ta: 'என் இருப்பிடம்', sa: 'मम स्थानम्' },
  searchPlace: { en: 'Search for a town or city', ta: 'ஊர் அல்லது நகரத்தைத் தேடுங்கள்', sa: 'नगरम् अन्विष्यतु' },
  search: { en: 'Search', ta: 'தேடு', sa: 'अन्विष्यतु' },
  noResults: { en: 'No places found.', ta: 'இடம் எதுவும் கிடைக்கவில்லை.', sa: 'स्थानं न लब्धम्।' },
  searchFailed: {
    en: 'Place search needs an internet connection. You can still enter the latitude and longitude.',
    ta: 'இடத் தேடலுக்கு இணைய இணைப்பு தேவை. அட்சரேகை, தீர்க்கரேகையை நேரடியாகவும் உள்ளிடலாம்.',
    sa: 'स्थानान्वेषणाय अन्तर्जालम् आवश्यकम्। अक्षांशं रेखांशं च लेखितुं शक्यते।',
  },
  enterCoordinates: { en: 'Enter latitude and longitude', ta: 'அட்சரேகை, தீர்க்கரேகை உள்ளிடு', sa: 'अक्षांशः रेखांशश्च' },
  latitude: { en: 'Latitude', ta: 'அட்சரேகை', sa: 'अक्षांशः' },
  longitude: { en: 'Longitude', ta: 'தீர்க்கரேகை', sa: 'रेखांशः' },
  timeZone: { en: 'Time zone', ta: 'நேர மண்டலம்', sa: 'समयमण्डलम्' },
  use: { en: 'Use this place', ta: 'இந்த இடம்', sa: 'इदं स्थानम्' },
  badCoordinates: {
    en: 'Latitude must be between -90 and 90, and longitude between -180 and 180.',
    ta: 'அட்சரேகை -90 முதல் 90 வரை, தீர்க்கரேகை -180 முதல் 180 வரை இருக்க வேண்டும்.',
    sa: 'अक्षांशः -90 तः 90 पर्यन्तम्, रेखांशः -180 तः 180 पर्यन्तम्।',
  },
  locating: { en: 'Finding your location…', ta: 'இருப்பிடத்தைத் தேடுகிறது…', sa: 'स्थानम् अन्विष्यते…' },
  locationDenied: {
    en: 'The browser did not share your location. You can search for your town instead.',
    ta: 'உலாவி இருப்பிடத்தைப் பகிரவில்லை. உங்கள் ஊரைத் தேடலாம்.',
    sa: 'ब्राउजर् स्थानं न दत्तवान्। नगरम् अन्वेष्टुं शक्यते।',
  },
  myLocation: { en: 'My location', ta: 'என் இருப்பிடம்', sa: 'मम स्थानम्' },
  dateAndTime: { en: 'Date and time', ta: 'தேதி, நேரம்', sa: 'दिनाङ्कः समयश्च' },
  now: { en: 'Now', ta: 'இப்போது', sa: 'इदानीम्' },
  previousDay: { en: 'Previous day', ta: 'முந்தைய நாள்', sa: 'पूर्वदिनम्' },
  nextDay: { en: 'Next day', ta: 'அடுத்த நாள்', sa: 'अग्रिमदिनम्' },
  nazhigaiLabel: { en: 'Nazhigai : Vinazhigai', ta: 'நாழிகை : விநாழிகை', sa: 'घटिका : विघटिका' },
  // The clock's tooltips, the same words as in the app's ClockDialView.
  elapsedSinceSunrise: { en: 'Elapsed time since sunrise', ta: 'உதயத்திலிருந்து கழிந்த நேரம்', sa: 'सूर्योदयात् गतः समयः' },
  currentTime: { en: 'Current time', ta: 'தற்போதைய நேரம்', sa: 'वर्तमानसमयः' },
  tithi: { en: 'Tithi', ta: 'திதி', sa: 'तिथिः' },
  nakshatra: { en: 'Nakshatra', ta: 'நட்சத்திரம்', sa: 'नक्षत्रम्' },
  until: { en: 'until', ta: 'வரை', sa: 'पर्यन्तम्' },
  atSunrise: { en: 'At sunrise', ta: 'சூரிய உதயத்தில்', sa: 'सूर्योदये' },
  tamilDate: { en: 'Tamil date', ta: 'தமிழ்த் தேதி', sa: 'तमिऴ्-दिनाङ्कः' },
  year: { en: 'Year', ta: 'வருடம்', sa: 'संवत्सरः' },
  season: { en: 'Season', ta: 'ருது', sa: 'ऋतुः' },
  ayana: { en: 'Ayana', ta: 'அயனம்', sa: 'अयनम्' },
  uttarayanam: { en: 'Uttarayanam', ta: 'உத்தராயணம்', sa: 'उत्तरायणम्' },
  dakshinayanam: { en: 'Dakshinayanam', ta: 'தட்சிணாயனம்', sa: 'दक्षिणायनम्' },
  shukla: { en: 'Shukla paksha', ta: 'வளர்பிறை', sa: 'शुक्लपक्षः' },
  krishna: { en: 'Krishna paksha', ta: 'தேய்பிறை', sa: 'कृष्णपक्षः' },
  sunrise: { en: 'Sunrise', ta: 'சூரிய உதயம்', sa: 'सूर्योदयः' },
  sunset: { en: 'Sunset', ta: 'சூரிய அஸ்தமனம்', sa: 'सूर्यास्तः' },
  noSunrise: { en: 'The sun does not rise or set here today.', ta: 'இன்று இங்கு சூரியன் உதிக்கவோ மறையவோ இல்லை.', sa: 'अद्य अत्र सूर्यः न उदेति न अस्तमेति।' },
  looksWrong: { en: 'Something looks wrong?', ta: 'ஏதாவது தவறாகத் தெரிகிறதா?', sa: 'किमपि अशुद्धं वा?' },
  reportHelp: {
    en: 'Tell us what your panchangam says, and which panchangam it is. The place, date and everything shown above are added for you.',
    ta: 'உங்கள் பஞ்சாங்கம் என்ன சொல்கிறது, அது எந்தப் பஞ்சாங்கம் என்று எழுதுங்கள். இடம், தேதி, மேலே உள்ள அனைத்தும் தானாகச் சேர்க்கப்படும்.',
    sa: 'भवतः पञ्चाङ्गं किं वदति, तत् किं पञ्चाङ्गम् इति लिखतु। स्थानं दिनाङ्कः उपरि दर्शितं सर्वं च स्वयं योज्यते।',
  },
  reportPlaceholder: {
    en: 'For example: my panchangam says Navami until 14:10, the page says 14:32.',
    ta: 'உதாரணம்: என் பஞ்சாங்கம் நவமி 14:10 வரை என்கிறது, இந்தப் பக்கம் 14:32 என்கிறது.',
    sa: 'उदाहरणम्: मम पञ्चाङ्गं नवमी 14:10 पर्यन्तम् इति वदति, एतत् पृष्ठं 14:32 इति।',
  },
  reportGitHub: { en: 'Report on GitHub', ta: 'GitHub-இல் தெரிவி', sa: 'GitHub-मध्ये सूचयतु' },
  reportGitHubHelp: {
    en: 'Opens a new issue with everything filled in. It needs a free GitHub account.',
    ta: 'அனைத்தும் நிரப்பப்பட்ட புதிய பதிவைத் திறக்கும். இலவச GitHub கணக்கு தேவை.',
    sa: 'सर्वं पूरितं नूतनं विषयं उद्घाटयति। निःशुल्कं GitHub-खातम् आवश्यकम्।',
  },
  copyDetails: { en: 'Copy the details', ta: 'விவரங்களை நகலெடு', sa: 'विवरणं प्रतिलिखतु' },
  copyHelp: {
    en: 'Copies the same report, so you can send it by message or email instead.',
    ta: 'அதே அறிக்கையை நகலெடுக்கும்; குறுஞ்செய்தி அல்லது மின்னஞ்சலில் அனுப்பலாம்.',
    sa: 'तदेव विवरणं प्रतिलिखति; सन्देशेन ईमेल्-द्वारा वा प्रेषयितुं शक्यते।',
  },
  copied: { en: 'Copied', ta: 'நகலெடுக்கப்பட்டது', sa: 'प्रतिलिखितम्' },
  offline: {
    en: 'Works offline once opened. Place search needs the internet.',
    ta: 'ஒருமுறை திறந்த பின் இணையம் இல்லாமலும் இயங்கும். இடத் தேடலுக்கு இணையம் தேவை.',
    sa: 'एकवारम् उद्घाटितं चेत् अन्तर्जालं विना अपि कार्यं करोति। स्थानान्वेषणाय अन्तर्जालम् आवश्यकम्।',
  },
  settings: { en: 'Settings', ta: 'அமைப்புகள்', sa: 'विन्यासाः' },
  locationSettings: { en: 'Location Settings', ta: 'இருப்பிட அமைப்புகள்', sa: 'स्थानविन्यासाः' },
  testDateTime: { en: 'Date and time (test version)', ta: 'தேதி, நேரம் (சோதனைப் பதிப்பு)', sa: 'दिनाङ्कः समयश्च (परीक्षणम्)' },
  about: { en: 'About', ta: 'பற்றி', sa: 'विषये' },
  version: { en: 'Version', ta: 'பதிப்பு', sa: 'संस्करणम्' },
  privacyPolicy: { en: 'Privacy Policy', ta: 'தனியுரிமைக் கொள்கை', sa: 'गोपनीयतानीतिः' },
  details: { en: 'Details', ta: 'விவரங்கள்', sa: 'विवरणम्' },
  help: { en: 'Help', ta: 'உதவி', sa: 'साहाय्यम्' },
  done: { en: 'Done', ta: 'முடிந்தது', sa: 'समाप्तम्' },
  menu: { en: 'Menu', ta: 'பட்டியல்', sa: 'सूची' },
  testBadge: { en: 'Test version', ta: 'சோதனைப் பதிப்பு', sa: 'परीक्षणसंस्करणम्' },
  followingNow: { en: 'Showing the time now', ta: 'இப்போதைய நேரம்', sa: 'इदानीन्तनः समयः' },
  placeSearchCredit: { en: 'Place search by Open-Meteo', ta: 'இடத் தேடல்: Open-Meteo', sa: 'स्थानान्वेषणम्: Open-Meteo' },
} as const

export type UiKey = keyof typeof UI

export function ui(key: UiKey, lang: Lang): string {
  return UI[key][lang]
}
