import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["content", "toggleWrapper", "toggleButton", "toggleLabel"]

  connect() {
    this.expanded = false
    this.desktopQuery = window.matchMedia("(min-width: 1024px)")
    this.boundSync = () => this.sync()
    this.desktopQuery.addEventListener("change", this.boundSync)

    this.resizeObserver = new ResizeObserver(this.boundSync)
    if (this.hasContentTarget) {
      this.resizeObserver.observe(this.contentTarget)
    }

    this.mutationObserver = new MutationObserver(this.boundSync)
    if (this.hasContentTarget) {
      this.mutationObserver.observe(this.contentTarget, {
        childList: true,
        subtree: true,
        characterData: true
      })
    }

    this.sync()
    requestAnimationFrame(this.boundSync)
  }

  disconnect() {
    this.desktopQuery?.removeEventListener("change", this.boundSync)
    this.resizeObserver?.disconnect()
    this.mutationObserver?.disconnect()
  }

  toggle() {
    this.expanded = !this.expanded
    this.sync()
  }

  sync() {
    if (!this.hasContentTarget) return

    const el = this.contentTarget
    const isDesktop = this.desktopQuery ? this.desktopQuery.matches : window.innerWidth >= 1024

    if (isDesktop) {
      delete el.dataset.overflowExpanded
      if (this.hasToggleWrapperTarget) {
        this.toggleWrapperTarget.classList.add("hidden")
        this.toggleWrapperTarget.dataset.overflowExpanded = "false"
      }

      const overflow = el.scrollHeight - el.clientHeight > 2
      const atTop = el.scrollTop <= 2
      const atBottom = el.scrollTop + el.clientHeight >= el.scrollHeight - 2

      if (overflow && !atTop) {
        el.dataset.scrollFadeTop = "true"
      } else {
        delete el.dataset.scrollFadeTop
      }

      if (overflow && !atBottom) {
        el.dataset.scrollFadeBottom = "true"
      } else {
        delete el.dataset.scrollFadeBottom
      }
      return
    }

    delete el.dataset.scrollFadeTop
    delete el.dataset.scrollFadeBottom
    delete el.dataset.overflowExpanded

    const overflows = el.scrollHeight - el.clientHeight > 2
    if (!overflows) {
      this.expanded = false
    } else if (this.expanded) {
      el.dataset.overflowExpanded = "true"
    }

    if (this.hasToggleWrapperTarget) {
      this.toggleWrapperTarget.classList.toggle("hidden", !overflows)
      this.toggleWrapperTarget.dataset.overflowExpanded = this.expanded ? "true" : "false"
    }
    if (this.hasToggleButtonTarget) {
      this.toggleButtonTarget.setAttribute("aria-expanded", this.expanded ? "true" : "false")
    }
    if (this.hasToggleLabelTarget) {
      this.toggleLabelTarget.textContent = this.expanded ? "Show less" : "Show more"
    }
  }
}
