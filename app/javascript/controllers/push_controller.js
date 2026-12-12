import { Controller } from "@hotwired/stimulus"
import { pushSupported, saveSubscription, turnOnPush } from "lib/push"

// Turns on web push for this browser from Settings → Notifications (D297).
export default class extends Controller {
  static targets = ["button", "status"]
  static values = { key: String, url: String }

  async connect() {
    if (!pushSupported(this.keyValue)) return this.say("This browser can't get push here.")

    const registration = await navigator.serviceWorker.ready
    const existing = await registration.pushManager.getSubscription()
    if (existing) {
      await saveSubscription(existing, this.urlValue)
      this.say("Push is on for this browser.")
    } else if (Notification.permission === "denied") {
      this.say("Push is blocked in this browser's settings.")
    } else {
      this.buttonTarget.hidden = false
    }
  }

  async subscribe() {
    const result = await turnOnPush(this.keyValue, this.urlValue)
    if (result === "on") {
      this.buttonTarget.hidden = true
      window.location.reload()
    } else {
      this.say(result === "denied" ? "Push wasn't allowed." : "Push couldn't be turned on. Try again.")
    }
  }

  say(message) {
    this.statusTarget.textContent = message
  }
}
