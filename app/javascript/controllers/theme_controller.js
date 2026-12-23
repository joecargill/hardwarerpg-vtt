// Live light/dark/system color-scheme preview (profile form) and standalone toggle (styleguide).
import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["option", "systemLabel"]

  connect() {
    this.mediaQuery = window.matchMedia("(prefers-color-scheme: dark)")
    this.handleMediaChange = () => this.#updateSystemLabel()
    this.mediaQuery.addEventListener("change", this.handleMediaChange)
    this.#updateSystemLabel()
    this.#syncStandaloneFromMeta()
  }

  disconnect() {
    this.mediaQuery?.removeEventListener("change", this.handleMediaChange)
  }

  preview(event) {
    this.#applyMode(event.currentTarget.value)
  }

  select(event) {
    const mode = event.currentTarget.dataset.themeMode
    this.#applyMode(mode)
    this.#renderStandalone(mode)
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
