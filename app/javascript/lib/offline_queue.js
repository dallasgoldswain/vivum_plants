// Entries saved while offline (OF02, D84, D94): observations and environment readings, kept
// in IndexedDB until they are sent. Each item carries the signed-in user's id, so it is
// only ever sent for that account, and the record it belongs to ("plant:12").
const DB_NAME = "vivum-offline"
const STORE = "queue"
export const QUEUE_CHANGED = "offline-queue:changed"

function open() {
  return new Promise((resolve, reject) => {
    const request = indexedDB.open(DB_NAME, 2)
    request.onupgradeneeded = () => {
      const db = request.result
      if (db.objectStoreNames.contains("observations")) db.deleteObjectStore("observations")
      if (!db.objectStoreNames.contains(STORE)) db.createObjectStore(STORE, { keyPath: "key" })
    }
    request.onsuccess = () => resolve(request.result)
    request.onerror = () => reject(request.error)
  })
}

async function run(mode, action) {
  const db = await open()
  return new Promise((resolve, reject) => {
    const transaction = db.transaction(STORE, mode)
    const result = action(transaction.objectStore(STORE))
    transaction.oncomplete = () => resolve(result.result)
    transaction.onerror = () => reject(transaction.error)
  })
}

export const queue = {
  add: (item) => run("readwrite", (store) => store.put(item)).then(changed),
  all: () => run("readonly", (store) => store.getAll()),
  update: (item) => run("readwrite", (store) => store.put(item)).then(changed),
  remove: (key) => run("readwrite", (store) => store.delete(key)).then(changed)
}

function changed() {
  window.dispatchEvent(new CustomEvent(QUEUE_CHANGED))
}

export function csrfToken() {
  return document.querySelector("meta[name=csrf-token]")?.content
}

// Answers that no resend will change: the record is gone, not allowed, or too big.
const REFUSALS = {
  400: "The app couldn't read this entry.",
  403: "You can't add this here any more.",
  404: "What this belongs to is no longer there.",
  410: "What this belongs to is no longer there.",
  413: "The photos are too big to send."
}

// Sends one queued form. Resolves "sent", "rejected" (the server refused it), "offline" (no
// connection) or "retry" (reached the server, but try again later: an error there, or a
// redirect to sign in). The form's idempotency key means a resend never saves twice.
export async function send(item) {
  const body = new FormData()
  for (const [name, value] of item.fields) body.append(name, value)
  for (const [name, file] of item.files || []) body.append(name, file, file.name)

  let response
  try {
    response = await fetch(item.url, { method: "POST", body, credentials: "same-origin", headers: { Accept: "application/json", "X-CSRF-Token": csrfToken() } })
  } catch {
    return { result: "offline" }
  }
  const data = await response.json().catch(() => ({}))
  if (response.redirected) return { result: "retry" }
  if (response.ok) return { result: "sent", data }
  if (response.status === 422 && data.errors) return { result: "rejected", errors: data.errors }
  if (REFUSALS[response.status]) return { result: "rejected", errors: [REFUSALS[response.status]] }
  return { result: "retry" }
}
