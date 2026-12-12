// Offline reading for the collection (OF02, D84, D94, D120). Today, collection, plant and
// environment pages are fetched from the network first and fall back to the last copy; assets and photo
// thumbnails are cached once. Nothing else is cached: no seller, payment, order or account pages.
// The page registers this worker with ?offline=off when client.offline_queue is off (D307): then
// nothing is cached and every cache is cleared, while push carries on.
const VERSION = "v2"
const PAGES = `vivum-pages-${VERSION}`
const ASSETS = `vivum-assets-${VERSION}`
const COLLECTION_PAGE = /^\/$|^\/(plants|environments|recipes|ingredients)(\/\d+)?\/?$/
const OFFLINE = new URL(self.location.href).searchParams.get("offline") !== "off"

// A new version waits until the page asks it to take over (the update banner, D306).
self.addEventListener("message", (event) => {
  if (event.data === "skip-waiting") self.skipWaiting()
})

self.addEventListener("activate", (event) => {
  event.waitUntil((async () => {
    const keep = OFFLINE ? [PAGES, ASSETS] : []
    for (const key of await caches.keys()) if (!keep.includes(key)) await caches.delete(key)
    await self.clients.claim()
  })())
})

self.addEventListener("fetch", (event) => {
  const request = event.request
  if (!OFFLINE || request.method !== "GET") return
  const url = new URL(request.url)
  if (url.origin !== self.location.origin) return

  if (url.pathname.startsWith("/assets/") || url.pathname.startsWith("/rails/active_storage/representations/")) {
    event.respondWith(cacheFirst(request))
  } else if (COLLECTION_PAGE.test(url.pathname) && (request.headers.get("Accept") || "").includes("text/html")) {
    event.respondWith(networkFirst(request))
  }
})

async function cacheFirst(request) {
  const cache = await caches.open(ASSETS)
  const cached = await cache.match(request)
  if (cached) return cached
  const response = await fetch(request)
  if (response.ok) cache.put(request, response.clone())
  return response
}

async function networkFirst(request) {
  const cache = await caches.open(PAGES)
  try {
    const response = await fetch(request)
    if (response.ok && !response.redirected) cache.put(request, response.clone())
    return response
  } catch {
    const cached = (await cache.match(request)) || (await cache.match(request, { ignoreSearch: true }))
    return cached || new Response(OFFLINE_PAGE, { headers: { "Content-Type": "text/html; charset=utf-8" } })
  }
}

const OFFLINE_PAGE = `<!doctype html><html lang="en-ZA"><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>Offline · VIVUM Plants</title><body style="font-family:system-ui,sans-serif;padding:2rem;background:#F5F3EE;color:#2B2B2A">
<h1>You're offline</h1><p>This page hasn't been saved on this device yet. Pages you've opened in your collection are available offline.</p></body></html>`

// Web push (D297): show what VIVUM sent, and open its page when tapped (NT02).
self.addEventListener("push", (event) => {
  const data = event.data ? event.data.json() : {}
  event.waitUntil(self.registration.showNotification(data.title || "VIVUM Plants", {
    body: data.body || "", icon: "/icon.png", badge: "/icon.png", data: { path: data.path || "/notifications" }
  }))
})

self.addEventListener("notificationclick", (event) => {
  event.notification.close()
  const path = event.notification.data?.path || "/notifications"
  const url = new URL(path.startsWith("/") && !path.startsWith("//") ? path : "/notifications", self.location.origin).href
  event.waitUntil((async () => {
    for (const client of await self.clients.matchAll({ type: "window", includeUncontrolled: true })) {
      if (client.url.startsWith(self.location.origin) && "navigate" in client) return client.focus().then(() => client.navigate(url))
    }
    return self.clients.openWindow(url)
  })())
})
