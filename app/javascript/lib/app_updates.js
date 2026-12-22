// The service worker (offline reading and queues, OF02, D84; push, D297), and app updates (D306).
// It's registered with ?offline=off when client.offline_queue is off, so it caches nothing (D307).
// A new version waits: the page shows "A new version is ready" (#app-update) and Refresh lets it
// take over. Pages without the banner hand over straight away. Queued entries live in IndexedDB,
// so updates keep them.

// The browser's install prompt, kept for the install card (D302).
window.addEventListener("beforeinstallprompt", (event) => {
  event.preventDefault()
  window.vivumInstallPrompt = event
  window.dispatchEvent(new CustomEvent("vivum:installable"))
})

function offer(worker) {
  const banner = document.getElementById("app-update")
  if (!banner) return worker.postMessage("skip-waiting")

  banner.hidden = false
  banner.querySelector("button").onclick = () => worker.postMessage("skip-waiting")
}

function offerOnceInstalled(worker) {
  worker?.addEventListener("statechange", () => {
    if (worker.state === "installed" && navigator.serviceWorker.controller) offer(worker)
  })
}

if ("serviceWorker" in navigator) {
  const offline = document.querySelector("meta[name=vivum-offline]")?.content || "on"
  navigator.serviceWorker.register(`/service-worker.js?offline=${offline}`, { scope: "/" }).then((registration) => {
    if (registration.waiting && navigator.serviceWorker.controller) offer(registration.waiting)
    // An update another page started may still be installing; "updatefound" won't fire again for it.
    offerOnceInstalled(registration.installing)
    registration.addEventListener("updatefound", () => offerOnceInstalled(registration.installing))
  })

  // Reload once a new version takes over, but not when the first one starts controlling the page.
  const updating = !!navigator.serviceWorker.controller
  let reloading = false
  navigator.serviceWorker.addEventListener("controllerchange", () => {
    if (reloading || !updating) return
    reloading = true
    window.location.reload()
  })
}
