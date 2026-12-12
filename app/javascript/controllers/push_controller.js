import { Controller } from "@hotwired/stimulus"

// Turns on web push for this browser (D297): asks permission, subscribes with VIVUM's public
// VAPID key, and sends the subscription to the server.
export default class extends Controller {
  static targets = ["button", "status"]
  static values = { key: String, url: String }

  async connect() {
    if (!("serviceWorker" in navigator) || !("PushManager" in window) || !this.keyValue) {
      return this.say("This browser can't get push here.")
    }
    const registration = await navigator.serviceWorker.ready
    const existing = await registration.pushManager.getSubscription()
    if (existing) {
      await this.save(existing)
      this.say("Push is on for this browser.")
    } else if (Notification.permission === "denied") {
      this.say("Push is blocked in this browser's settings.")
    } else {
      this.buttonTarget.hidden = false
    }
  }

  async subscribe() {
    if ((await Notification.requestPermission()) !== "granted") return this.say("Push wasn't allowed.")

    const registration = await navigator.serviceWorker.ready
    const subscription = await registration.pushManager.subscribe({ userVisibleOnly: true, applicationServerKey: this.decode(this.keyValue) })
    if (await this.save(subscription)) {
      this.buttonTarget.hidden = true
      this.say("Push is on for this browser.")
      window.location.reload()
    } else {
      this.say("Push couldn't be turned on. Try again.")
    }
  }

  async save(subscription) {
    const token = document.querySelector("meta[name=csrf-token]")?.content
    const response = await fetch(this.urlValue, {
      method: "POST",
      headers: { "Content-Type": "application/json", "X-CSRF-Token": token },
      body: JSON.stringify(subscription.toJSON())
    })
    return response.ok
  }

  say(message) {
    this.statusTarget.textContent = message
  }

  decode(base64) {
    const padded = (base64 + "=".repeat((4 - (base64.length % 4)) % 4)).replace(/-/g, "+").replace(/_/g, "/")
    return Uint8Array.from(atob(padded), (c) => c.charCodeAt(0))
  }
}
