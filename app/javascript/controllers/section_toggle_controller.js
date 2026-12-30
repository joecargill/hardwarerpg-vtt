// Collapsible page section with per-key sessionStorage persistence.
import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["content", "button", "icon"]
  static values = {
    key: String,
    defaultCollapsedMobile: { type: Boolean, default: false }
  }

  connect() {
    this.collapsed = this.#readState()
    this.#applyState()
    this.boundApplyState = () => this.#applyState()
    document.addEventListener("turbo:morph", this.boundApplyState)
  }

  disconnect() {
    document.removeEventListener("turbo:morph", this.boundApplyState)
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
    this.element.dataset.sectionToggleInitialized = "true"
    this.element.dataset.sectionCollapsed = this.collapsed ? "true" : "false"
  }

  #defaultCollapsed() {
    return this.defaultCollapsedMobileValue && window.matchMedia("(max-width: 639px)").matches
  }

  #readState() {
    if (!this.hasKeyValue) return this.#defaultCollapsed()
    try {
      const stored = sessionStorage.getItem(this.#storageKey())
      if (stored === "collapsed") return true
      if (stored === "expanded") return false
      return this.#defaultCollapsed()
    } catch (_) {
      return this.#defaultCollapsed()
    }
  }

  #writeState() {
    if (!this.hasKeyValue) return
    try {
      sessionStorage.setItem(this.#storageKey(), this.collapsed ? "collapsed" : "expanded")
    } catch (_) {
      // Ignore storage errors in restricted browsing contexts.
    }
  }

  #storageKey() {
    return `section-toggle:${this.keyValue}`
  }
}
