// Enhances <details> popovers with outside-click/Escape dismissal, aria-expanded sync, and viewport clamping.
// Reused across parties/show.html.erb, parties/index.html.erb, and characters/show.html.erb.
import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["panel"]

  connect() {
    this.attachTimer = null
    this.boundHandleDocumentClick = (event) => this.#handleDocumentClick(event)
    this.boundHandleKeydown = (event) => this.#handleKeydown(event)
    this.boundHandleResize = () => this.#handleResize()
    this.#syncExpanded()

    if (this.element.open) {
      this.#attachListeners()
      this.#positionPanel()
    }
    this.element.dataset.popoverInitialized = "true"
  }

  disconnect() {
    this.#detachListeners()
  }

  toggle() {
    this.#syncExpanded()

    if (this.element.open) {
      document.querySelectorAll('[data-controller~="popover"][open]').forEach((el) => {
        if (el !== this.element) el.open = false
      })
      this.#attachListeners()
      this.#positionPanel()
    } else {
      this.#detachListeners()
      if (this.hasPanelTarget) {
        this.panelTarget.style.transform = ""
      }
    }
  }

  #syncExpanded() {
    const summary = this.element.querySelector("summary")
    if (summary) {
      summary.setAttribute("aria-expanded", this.element.open ? "true" : "false")
    }
  }

  #attachListeners() {
    clearTimeout(this.attachTimer)
    this.attachTimer = setTimeout(() => {
      if (!this.element.open) return
      document.addEventListener("click", this.boundHandleDocumentClick)
      document.addEventListener("keydown", this.boundHandleKeydown)
      window.addEventListener("resize", this.boundHandleResize)
    }, 0)
  }

  #detachListeners() {
    clearTimeout(this.attachTimer)
    this.attachTimer = null
    document.removeEventListener("click", this.boundHandleDocumentClick)
    document.removeEventListener("keydown", this.boundHandleKeydown)
    window.removeEventListener("resize", this.boundHandleResize)
  }

  #handleDocumentClick(event) {
    const isInside = event.composedPath().includes(this.element) || this.element.contains(event.target)
    if (this.element.open && !isInside) {
      this.element.open = false
    }
  }

  #handleKeydown(event) {
    if (event.key === "Escape" && this.element.open) {
      event.preventDefault()
      event.stopPropagation()
      this.element.open = false
      this.element.querySelector("summary")?.focus()
    }
  }

  #handleResize() {
    if (this.element.open) {
      this.#positionPanel()
    }
  }

  #positionPanel() {
    if (!this.hasPanelTarget) return

    this.panelTarget.style.transform = ""
    const rect = this.panelTarget.getBoundingClientRect()
    const vw = document.documentElement.clientWidth
    const gutter = 8
    let shiftX = 0

    if (rect.right > vw - gutter) {
      shiftX = (vw - gutter) - rect.right
    }
    if (rect.left + shiftX < gutter) {
      shiftX += gutter - (rect.left + shiftX)
    }

    if (shiftX !== 0) {
      this.panelTarget.style.transform = `translateX(${Math.round(shiftX)}px)`
    }
  }
}
