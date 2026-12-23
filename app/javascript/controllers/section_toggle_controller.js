// Collapsible page section with per-key sessionStorage persistence.
import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["content", "button", "icon"]
  static values = { key: String }

  connect() {
    this.collapsed = this.#readState()
    this.#applyState()
  }

  toggle(event) {
    event.preventDefault()
    event.stopPropagation()

    this.collapsed = !this.collapsed
    this.#writeState()
    this.#applyState()
  }

  #applyState() {
    if (this.hasContentTarget) {
      this.contentTarget.classList.toggle("hidden", this.collapsed)
    }
    if (this.hasButtonTarget) {
      this.buttonTarget.setAttribute("aria-expanded", this.collapsed ? "false" : "true")
    }
    if (this.hasIconTarget) {
      this.iconTarget.classList.toggle("-rotate-90", this.collapsed)
    }
  }

  #readState() {
    if (!this.hasKeyValue) return false
    try {
      return sessionStorage.getItem(this.#storageKey()) === "collapsed"
    } catch (_) {
      return false
    }
  }

  #writeState() {
    if (!this.hasKeyValue) return
    try {
      if (this.collapsed) {
        sessionStorage.setItem(this.#storageKey(), "collapsed")
      } else {
        sessionStorage.removeItem(this.#storageKey())
      }
    } catch (_) {
      // Ignore storage errors in restricted browsing contexts.
    }
  }

  #storageKey() {
    return `section-toggle:${this.keyValue}`
  }
}
