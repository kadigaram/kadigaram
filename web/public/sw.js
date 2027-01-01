// Keeps the page working offline. The page itself comes from the network whenever there is a connection,
// so a new version shows the first time it is opened, and from the cache when there is none or it is very
// slow. Other files from this site (their names change with their contents) come from the cache first.
// Place search (another site) is never cached.
const CACHE = 'kadigaram-web-v2'
const PAGE = './index.html'
const SLOW_MS = 4000

self.addEventListener('install', (event) => {
  event.waitUntil(caches.open(CACHE).then((cache) => cache.addAll(['./', PAGE, './manifest.webmanifest', './icon-192.png'])))
  self.skipWaiting()
})

self.addEventListener('activate', (event) => {
  event.waitUntil(
    (async () => {
      const old = (await caches.keys()).filter((key) => key !== CACHE)
      await Promise.all(old.map((key) => caches.delete(key)))
      await self.clients.claim()
      // The first version of this file always opened the page it had saved last time. A page it has just
      // opened is out of date, so open it again, this time from the network. Don't wait for that here: the
      // page is fetched through this worker, which only starts answering once this function has finished.
      if (old.length) {
        for (const page of await self.clients.matchAll({ type: 'window' })) page.navigate(page.url).catch(() => {})
      }
    })(),
  )
})

async function openPage(request) {
  const cache = await caches.open(CACHE)
  const fresh = fetch(request.url, { cache: 'no-cache' }).then(async (response) => {
    if (response.ok) await cache.put(PAGE, response.clone())
    return response
  })
  const saved = async () => (await cache.match(PAGE)) ?? fresh
  const slow = new Promise((resolve) => setTimeout(resolve, SLOW_MS)).then(saved)
  return Promise.race([fresh, slow]).catch(async () => (await cache.match(PAGE)) ?? Response.error())
}

async function openFile(request) {
  const cache = await caches.open(CACHE)
  const cached = await cache.match(request)
  const fresh = fetch(request)
    .then((response) => {
      if (response.ok) cache.put(request, response.clone())
      return response
    })
    .catch(() => cached ?? Response.error())
  return cached || fresh
}

self.addEventListener('fetch', (event) => {
  const request = event.request
  if (request.method !== 'GET' || new URL(request.url).origin !== self.location.origin) return
  event.respondWith(request.mode === 'navigate' ? openPage(request) : openFile(request))
})
