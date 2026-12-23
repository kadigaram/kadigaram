# Kadigaram web test version

A small web page that shows the day's Panchangam, Tamil date, sunrise and Nazhigai for any place, worked
out with the same calculations as the iOS app. It is for testing the app's results with people around the
world before release: testers open the page, pick their place and date, compare it with their own
panchangam and press "Something looks wrong?" if anything differs.

The widget and alarms are not part of it.

## Run it

```sh
cd web
npm ci
npm run dev      # http://localhost:5173
npm test         # checks against fixtures/panchangam
npm run build    # writes dist/
```

## How it stays the same as the app

- `src/engine/` is a line-by-line port of the Swift engine, and each file names the Swift file it follows:
  - `solar.ts`: Solar 3.0.1 (ceeK/Solar, MIT), the sunrise library the app uses
  - `astronomy.ts`: SixPartsLib `AstronomicalCalculator` (Sun, Moon, tithi, nakshatra, ayanamsa, ayana)
  - `tamil.ts`: SixPartsLib `TamilCalendarCalculator`
  - `vedicTime.ts`: `SixPartsLib.calculateVedicTime` (Nazhigai)
  - `vedicDate.ts`: KadigaramCore `VedicEngine.calculateVedicDate` and `SamvatsaraTable`
- The app's shortcuts are kept on purpose, so testers see what the app shows: the year name follows the
  Gregorian year, the season follows the Sun's tropical longitude, and the sunrise in places far east of
  UTC can come from the previous day before about 1 PM (see `UnusualPlacesTests`).
- Where the app uses the phone's time zone, the page uses the chosen place's time zone.
- Month, year, tithi, nakshatra and season names are read from the app's own `Localizable.strings`
  (English, Tamil, Sanskrit) when the site is built.
- `test/reference.test.ts` reads the same `fixtures/panchangam/*.json` files as the Swift
  `PanchangamReferenceTests` and `TamilMonthStarts2027Tests`. Change an engine file on one side, change the
  other side in the same pull request.

The page adds one thing the app doesn't show: when the current tithi and nakshatra end, found with the
same formulas, because printed panchangams give end times and testers compare against them.

## Places and reports

- "Use my location" uses the browser's location and the browser's time zone, like the app with GPS.
- Place search uses [Open-Meteo's geocoding API](https://open-meteo.com/en/docs/geocoding-api), which is
  free, needs no account or key, and gives each place's time zone.
- Latitude and longitude can also be typed in, with a time zone picked from a list.
- "Report on GitHub" opens a new issue on this repository with the place, time and every value on the page
  filled in (testers need a free GitHub account). "Copy the details" copies the same text, to send by
  message or email instead.

## Offline

`public/sw.js` keeps the page and its files in the browser's cache after the first visit, so it opens
without a connection. Place search still needs the internet.

## Publishing

`.github/workflows/web.yml` runs the tests on every change to `web/`, `fixtures/`, the app's strings or
the Swift engine, and on `master` publishes `dist/` to GitHub Pages. Pages has to be turned on once in the
repository: Settings > Pages > Build and deployment > Source: **GitHub Actions**.
