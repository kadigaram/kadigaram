// Place search with Open-Meteo's free geocoding service (no account or key; it also returns the
// place's time zone, which the calculations need). https://open-meteo.com/en/docs/geocoding-api

export interface Place {
  name: string
  latitude: number
  longitude: number
  timeZone: string
}

interface OpenMeteoResult {
  name: string
  latitude: number
  longitude: number
  timezone?: string
  country?: string
  admin1?: string
}

export async function searchPlaces(query: string, language: string, signal?: AbortSignal): Promise<Place[]> {
  const url = new URL('https://geocoding-api.open-meteo.com/v1/search')
  url.searchParams.set('name', query)
  url.searchParams.set('count', '8')
  url.searchParams.set('language', language)
  url.searchParams.set('format', 'json')
  const response = await fetch(url, { signal })
  if (!response.ok) throw new Error(`Place search failed (${response.status})`)
  const data = (await response.json()) as { results?: OpenMeteoResult[] }
  return (data.results ?? [])
    .filter((r) => r.timezone)
    .map((r) => ({
      name: [r.name, r.admin1, r.country].filter((s, i, all) => s && all.indexOf(s) === i).join(', '),
      latitude: r.latitude,
      longitude: r.longitude,
      timeZone: r.timezone as string,
    }))
}

/** The browser's own time zone, which the app uses for a phone's GPS location. */
export function browserTimeZone(): string {
  return Intl.DateTimeFormat().resolvedOptions().timeZone || 'UTC'
}

/** The app falls back to Chennai when it has no location. */
export const CHENNAI: Place = { name: 'Chennai, Tamil Nadu, India', latitude: 13.0827, longitude: 80.2707, timeZone: 'Asia/Kolkata' }
