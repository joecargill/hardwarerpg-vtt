// Toggles gallery vs. list layout with per-key localStorage persistence.
import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["gallery", "list", "galleryButton", "listButton"]
  static values = { key: { type: String, default: "party-members-view-mode" } }

  connect() {
    this.mode = this.#readMode()
    this.#applyState()
    this.boundApplyState = () => this.#applyState()
    document.addEventListener("turbo:morph", this.boundApplyState)
  }

  disconnect() {
    document.removeEventListener("turbo:morph", this.boundApplyState)
  }

  setGallery(event) {
    if (event) {
      event.preventDefault()
      event.stopPropagation()
    }
    this.#setMode("gallery")
  }

  setList(event) {
    if (event) {
      event.preventDefault()
      event.stopPropagation()
    }
    this.#setMode("list")
  }

  #setMode(mode) {
    this.mode = mode === "list" ? "list" : "gallery"
    this.#writeMode()
    this.#applyState()
  }

  #applyState() {
    const isList = this.mode === "list"

    if (this.hasGalleryTarget) {
      this.galleryTarget.classList.toggle("hidden", isList)
    }
    if (this.hasListTarget) {
      this.listTarget.classList.toggle("hidden", !isList)
    }
    if (this.hasGalleryButtonTarget) {
      this.galleryButtonTarget.setAttribute("aria-pressed", isList ? "false" : "true")
      this.galleryButtonTarget.classList.toggle("btn-primary", !isList)
      this.galleryButtonTarget.classList.toggle("btn-secondary", isList)
    }
    if (this.hasListButtonTarget) {
      this.listButtonTarget.setAttribute("aria-pressed", isList ? "true" : "false")
      this.listButtonTarget.classList.toggle("btn-primary", isList)
      this.listButtonTarget.classList.toggle("btn-secondary", !isList)
    }
  }

  #readMode() {
    try {
      return localStorage.getItem(this.#storageKey()) === "list" ? "list" : "gallery"
    } catch (_) {
      return "gallery"
    }
  }

  #writeMode() {
    try {
      localStorage.setItem(this.#storageKey(), this.mode)
    } catch (_) {
      // Ignore storage errors in restricted browsing contexts.
    }
  }

  #storageKey() {
    return `view-mode:${this.keyValue}`
  }
}
