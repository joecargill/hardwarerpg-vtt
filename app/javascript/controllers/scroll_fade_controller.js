// Adds top/bottom edge fade data attributes when an overflow container has scrollable content in that direction.
import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  connect() {
    this.sync = this.sync.bind(this)
    this.resizeObserver = new ResizeObserver(this.sync)
    this.resizeObserver.observe(this.element)

    this.mutationObserver = new MutationObserver(this.sync)
    this.mutationObserver.observe(this.element, { childList: true, subtree: true })

    this.sync()
  }

  disconnect() {
    this.resizeObserver?.disconnect()
    this.mutationObserver?.disconnect()
  }

  sync() {
    const el = this.element
    const canScrollUp = el.scrollTop > 1
    const canScrollDown = el.scrollTop + el.clientHeight < el.scrollHeight - 1

    if (canScrollUp) {
      el.dataset.scrollFadeTop = "true"
    } else {
      delete el.dataset.scrollFadeTop
    }

    if (canScrollDown) {
      el.dataset.scrollFadeBottom = "true"
    } else {
      delete el.dataset.scrollFadeBottom
    }
  }
}
