// Touch swipe-to-reveal delete drawer on inventory cards; pins the card with data-turbo-permanent while open.
import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["deleteButton"]

  connect() {
    this.revealed = false
    this.swallowNextClick = false
    this.swallowTimer = null

    this.boundHandleOutsidePointerDown = (event) => this.#handleOutsidePointerDown(event)
    this.boundHandleSwallowClick = (event) => this.#handleSwallowClick(event)
    this.boundHandleKeydown = (event) => this.#handleKeydown(event)
    this.boundReleasePermanent = () => this.#releasePermanent()

    this.element.addEventListener("turbo:submit-start", this.boundReleasePermanent)
  }

  disconnect() {
    this.#clearSwallowTimer()
    this.#removeDocumentListeners()
    document.removeEventListener("click", this.boundHandleSwallowClick, true)
    this.element.removeEventListener("turbo:submit-start", this.boundReleasePermanent)
  }

  handleScroll() {
    const isRevealed = this.element.scrollLeft > 12

    if (isRevealed && !this.revealed) {
      this.#markRevealed()
    } else if (!isRevealed && this.revealed) {
      this.#markClosed()
    }
  }

  #markRevealed() {
    this.revealed = true
    this.element.dataset.swipeRevealed = "true"
    // Prevent Turbo morph refreshes from snapping an open swipe drawer shut.
    this.#permanentHost()?.setAttribute("data-turbo-permanent", "")

    if (this.hasDeleteButtonTarget) {
      this.deleteButtonTarget.tabIndex = 0
    }

    document.addEventListener("pointerdown", this.boundHandleOutsidePointerDown, true)
    document.addEventListener("click", this.boundHandleSwallowClick, true)
    document.addEventListener("keydown", this.boundHandleKeydown)
  }

  #markClosed() {
    this.revealed = false
    delete this.element.dataset.swipeRevealed
    this.#releasePermanent()

    if (this.hasDeleteButtonTarget) {
      this.deleteButtonTarget.tabIndex = -1
    }

    this.#removeDocumentListeners()
  }

  #close() {
    this.element.scrollTo({ left: 0, behavior: "smooth" })
    if (this.revealed) {
      this.#markClosed()
    }
  }

  #handleOutsidePointerDown(event) {
    if (!this.revealed) return
    if (this.hasDeleteButtonTarget && this.deleteButtonTarget.contains(event.target)) return

    // Swallow the click paired with this outside pointerdown so tapping elsewhere only closes the drawer.
    this.swallowNextClick = true
    this.#clearSwallowTimer()
    this.swallowTimer = setTimeout(() => {
      this.swallowNextClick = false
      document.removeEventListener("click", this.boundHandleSwallowClick, true)
    }, 350)

    this.#close()
  }

  #handleSwallowClick(event) {
    if (!this.swallowNextClick) return

    this.swallowNextClick = false
    this.#clearSwallowTimer()
    document.removeEventListener("click", this.boundHandleSwallowClick, true)
    event.preventDefault()
    event.stopPropagation()
  }

  #handleKeydown(event) {
    if (this.revealed && event.key === "Escape") {
      event.preventDefault()
      this.#close()
    }
  }

  #permanentHost() {
    return this.element.closest("[id]") || this.element
  }

  #releasePermanent() {
    this.#permanentHost()?.removeAttribute("data-turbo-permanent")
  }

  #clearSwallowTimer() {
    if (this.swallowTimer) {
      clearTimeout(this.swallowTimer)
      this.swallowTimer = null
    }
  }

  #removeDocumentListeners() {
    document.removeEventListener("pointerdown", this.boundHandleOutsidePointerDown, true)
    document.removeEventListener("keydown", this.boundHandleKeydown)
  }
}
