import { Controller } from "@hotwired/stimulus"
import { pushSupported, turnOnPush } from "lib/push"

// The install card on Today and the Sell home (D302, D305). In a browser tab it offers the
// install: the browser's own prompt where there is one, the Add to Home Screen steps on iPhone
// and iPad, nothing elsewhere. Dismissing hides it for 30 days. Inside the installed app it
// becomes a one-time "Turn on notifications" card while push is still undecided.
const HIDE_FOR = 30 * 24 * 60 * 60 * 1000

export default class extends Controller {
  static targets = ["install", "installButton", "ios", "push", "status"]
  static values = { pushKey: String, pushUrl: String }

  connect() {
    this.show = this.show.bind(this)
    window.addEventListener("vivum:installable", this.show)
    this.show()
  }

  disconnect() {
    window.removeEventListener("vivum:installable", this.show)
  }

  show() {
    this.installTargets.concat(this.pushTargets).forEach((target) => (target.hidden = true))
    if (this.installed) return this.showPush()
    if (this.hiddenUntil() > Date.now()) return

    if (window.vivumInstallPrompt) this.reveal(this.installButtonTarget)
    else if (this.ios) this.reveal(this.iosTarget)
  }

  showPush() {
    if (!this.hasPushTarget || localStorage.getItem("vivum:push-card") || !pushSupported(this.pushKeyValue)) return
    if (Notification.permission !== "default") return
    this.pushTarget.hidden = false
    this.element.hidden = false
  }

  reveal(target) {
    target.hidden = false
    target.closest("[data-install-card-target=install]").hidden = false
    this.element.hidden = false
  }

  async install() {
    const prompt = window.vivumInstallPrompt
    if (!prompt) return
    prompt.prompt()
    await prompt.userChoice
    window.vivumInstallPrompt = null
    this.element.hidden = true
  }

  async turnOnPush() {
    const result = await turnOnPush(this.pushKeyValue, this.pushUrlValue)
    localStorage.setItem("vivum:push-card", "done")
    if (result === "on") this.element.hidden = true
    else this.statusTarget.textContent = result === "denied" ? "Push wasn't allowed. You can change this in Settings → Notifications." : "Push couldn't be turned on. Try again from Settings → Notifications."
  }

  dismiss() {
    if (this.installed) localStorage.setItem("vivum:push-card", "dismissed")
    else localStorage.setItem("vivum:install-card", String(Date.now() + HIDE_FOR))
    this.element.hidden = true
  }

  hiddenUntil() {
    return Number(localStorage.getItem("vivum:install-card") || 0)
  }

  get installed() {
    return window.matchMedia("(display-mode: standalone)").matches || window.navigator.standalone === true
  }

  get ios() {
    return /iPad|iPhone|iPod/.test(navigator.userAgent) || (navigator.platform === "MacIntel" && navigator.maxTouchPoints > 1)
  }
}
