// Web push for this browser (D297): subscribe with VIVUM's public VAPID key and save the
// subscription on the server. Shared by Settings → Notifications and the install card (D305).
export function pushSupported(key) {
  return "serviceWorker" in navigator && "PushManager" in window && "Notification" in window && !!key
}

export async function saveSubscription(subscription, url) {
  const token = document.querySelector("meta[name=csrf-token]")?.content
  const response = await fetch(url, {
    method: "POST",
    headers: { "Content-Type": "application/json", "X-CSRF-Token": token },
    body: JSON.stringify(subscription.toJSON())
  })
  return response.ok
}

// Asks permission (only ever after a tap), subscribes and saves. Returns "on", "denied" or "failed".
export async function turnOnPush(key, url) {
  if ((await Notification.requestPermission()) !== "granted") return "denied"

  const registration = await navigator.serviceWorker.ready
  const subscription = await registration.pushManager.subscribe({ userVisibleOnly: true, applicationServerKey: decode(key) })
  return (await saveSubscription(subscription, url)) ? "on" : "failed"
}

function decode(base64) {
  const padded = (base64 + "=".repeat((4 - (base64.length % 4)) % 4)).replace(/-/g, "+").replace(/_/g, "/")
  return Uint8Array.from(atob(padded), (c) => c.charCodeAt(0))
}
