// Collapses overflowing item tag badges into a +N summary chip on resize, font load, and Turbo morph.
import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["tag", "more"]

  connect() {
    this.connected = true
    this.rafId = null

    this.boundScheduleLayout = () => this.#scheduleLayout()
    this.resizeObserver = new ResizeObserver(this.boundScheduleLayout)
    this.resizeObserver.observe(this.element)

    document.addEventListener("turbo:morph", this.boundScheduleLayout)
    document.fonts?.ready?.then(() => {
      if (this.connected) this.#scheduleLayout()
    })

    this.#layout()
  }

  disconnect() {
    this.connected = false

    if (this.rafId !== null) {
      cancelAnimationFrame(this.rafId)
      this.rafId = null
    }

    this.resizeObserver?.disconnect()
    this.resizeObserver = null

    if (this.boundScheduleLayout) {
      document.removeEventListener("turbo:morph", this.boundScheduleLayout)
    }
  }

  tagTargetConnected() {
    this.#scheduleLayout()
  }

  tagTargetDisconnected() {
    this.#scheduleLayout()
  }

  #scheduleLayout() {
    if (!this.connected || this.rafId !== null) return

    this.rafId = requestAnimationFrame(() => {
      this.rafId = null
      this.#layout()
    })
  }

  #layout() {
    if (!this.connected || !this.hasMoreTarget) return

    const availableWidth = this.element.clientWidth
    if (availableWidth <= 0) return

    const tags = this.tagTargets
    const more = this.moreTarget

    for (const tag of tags) {
      delete tag.dataset.overflowHidden
    }
    more.dataset.overflowHidden = "true"
    more.textContent = ""
    more.removeAttribute("title")
    more.removeAttribute("aria-label")

    if (this.element.scrollWidth <= availableWidth + 1 || tags.length <= 1) return

    delete more.dataset.overflowHidden
    const hiddenLabels = []

    for (let i = tags.length - 1; i >= 1; i--) {
      tags[i].dataset.overflowHidden = "true"
      hiddenLabels.unshift(tags[i].dataset.tagLabel || tags[i].textContent.trim())
      more.textContent = `+${hiddenLabels.length}`

      if (this.element.scrollWidth <= availableWidth + 1) break
    }

    if (hiddenLabels.length === 0) {
      more.dataset.overflowHidden = "true"
      return
    }

    const hiddenSummary = hiddenLabels.join(", ")
    more.title = `More: ${hiddenSummary}`
    more.setAttribute(
      "aria-label",
      `${hiddenLabels.length} more ${hiddenLabels.length === 1 ? "tag" : "tags"}: ${hiddenSummary}`
    )
  }
}
