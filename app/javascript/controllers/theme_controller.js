// Live light/dark/system color-scheme preview (profile form), quick nav toggle, and styleguide switcher.
// Listens on window: theme:changed ({ mode })
import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["option", "systemLabel", "toggleButton", "sunIcon", "moonIcon", "toggleLabel"]
  static values = {
    persist: { type: Boolean, default: false },
    url: String
  }

  connect() {
    this.mediaQuery = window.matchMedia("(prefers-color-scheme: dark)")
    this.handleMediaChange = () => {
      this.#updateSystemLabel()
      this.#syncToggle()
    }
    this.handleThemeChanged = () => this.#syncToggle()
    this.mediaQuery.addEventListener("change", this.handleMediaChange)
    window.addEventListener("theme:changed", this.handleThemeChanged)
    this.#updateSystemLabel()
    this.#syncStandaloneFromMeta()
    this.#syncToggle()
  }

  disconnect() {
    this.mediaQuery?.removeEventListener("change", this.handleMediaChange)
    window.removeEventListener("theme:changed", this.handleThemeChanged)
  }

  preview(event) {
    this.#applyMode(event.currentTarget.value)
  }

  select(event) {
    const mode = event.currentTarget.dataset.themeMode
    this.#applyMode(mode)
    this.#renderStandalone(mode)
  }

  toggle() {
    const next = this.#effectiveScheme() === "dark" ? "light" : "dark"
    this.#applyMode(next)
    window.dispatchEvent(new CustomEvent("theme:changed", { detail: { mode: next } }))
    this.#syncToggle()
    if (this.persistValue && this.hasUrlValue) {
      this.#persistTheme(next)
    }
  }

  #effectiveScheme() {
    const content = document.querySelector('meta[name="color-scheme"]')?.content
    if (content === "dark") return "dark"
    if (content === "light") return "light"
    return this.mediaQuery?.matches ? "dark" : "light"
  }

  #applyMode(mode) {
    const meta = document.querySelector('meta[name="color-scheme"]')
    if (!meta) return
    meta.content = (mode === "light" || mode === "dark") ? mode : "light dark"
  }

  #updateSystemLabel() {
    if (!this.hasSystemLabelTarget) return
    const osScheme = this.mediaQuery?.matches ? "Dark" : "Light"
    this.systemLabelTarget.textContent = `System (${osScheme})`
  }

  #syncToggle() {
    if (!this.hasToggleButtonTarget) return
    const isDark = this.#effectiveScheme() === "dark"
    this.toggleButtonTarget.setAttribute("aria-pressed", isDark ? "true" : "false")
    this.toggleButtonTarget.setAttribute("aria-label", isDark ? "Switch to light theme" : "Switch to dark theme")
    this.toggleButtonTarget.setAttribute("title", isDark ? "Switch to light theme" : "Switch to dark theme")

    if (this.hasSunIconTarget) {
      this.sunIconTarget.classList.toggle("hidden", isDark)
    }
    if (this.hasMoonIconTarget) {
      this.moonIconTarget.classList.toggle("hidden", !isDark)
    }
    if (this.hasToggleLabelTarget) {
      this.toggleLabelTarget.textContent = isDark ? "Dark theme" : "Light theme"
    }
  }

  #persistTheme(mode) {
    const csrfToken = document.querySelector('meta[name="csrf-token"]')?.content
    const headers = {
      "Content-Type": "application/json",
      "Accept": "application/json"
    }
    if (csrfToken) headers["X-CSRF-Token"] = csrfToken

    fetch(this.urlValue, {
      method: "PATCH",
      headers,
      body: JSON.stringify({ user: { theme: mode } })
    })
  }

  #syncStandaloneFromMeta() {
    if (!this.hasOptionTarget) return
    const content = document.querySelector('meta[name="color-scheme"]')?.content
    const active = (content === "light" || content === "dark") ? content : "system"
    this.#renderStandalone(active)
  }

  #renderStandalone(active) {
    this.optionTargets.forEach((button) => {
      const isSelected = button.dataset.themeMode === active
      button.setAttribute("aria-pressed", isSelected ? "true" : "false")
      button.classList.toggle("btn-primary", isSelected)
      button.classList.toggle("btn-secondary", !isSelected)
    })
  }
}
