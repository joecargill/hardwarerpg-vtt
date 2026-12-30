// Full-screen mobile navigation menu with scroll lock and Escape-to-close.
import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["button", "overlay", "openIcon", "closeIcon"]

  connect() {
    this.open = false
    this.boundHandleKeydown = (event) => {
      if (event.key === "Escape" && this.open) this.close()
    }
    this.boundClose = () => this.close()
    document.addEventListener("keydown", this.boundHandleKeydown)
    document.addEventListener("turbo:before-cache", this.boundClose)
    this.#render()
  }

  disconnect() {
    document.removeEventListener("keydown", this.boundHandleKeydown)
    document.removeEventListener("turbo:before-cache", this.boundClose)
    document.documentElement.classList.remove("overflow-hidden")
  }

  toggle() {
    this.open = !this.open
    this.#render()
  }

  close() {
    if (!this.open) return
    this.open = false
    this.#render()
  }

  #render() {
    if (this.hasOverlayTarget) {
      this.overlayTarget.classList.toggle("hidden", !this.open)
    }
    if (this.hasButtonTarget) {
      this.buttonTarget.setAttribute("aria-expanded", this.open ? "true" : "false")
      this.buttonTarget.setAttribute("aria-label", this.open ? "Close navigation menu" : "Open navigation menu")
    }
    if (this.hasOpenIconTarget) {
      this.openIconTarget.classList.toggle("hidden", this.open)
    }
    if (this.hasCloseIconTarget) {
      this.closeIconTarget.classList.toggle("hidden", !this.open)
    }
    document.documentElement.classList.toggle("overflow-hidden", this.open)
  }
}
