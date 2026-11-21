import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["content", "confirm", "cancelButton"]

  connect() {
    this.armed = false
    this.boundHandleOutsidePointer = this.handleOutsidePointer.bind(this)
    this.boundHandleOutsideFocus = this.handleOutsideFocus.bind(this)
    this.boundHandleKeydown = this.handleKeydown.bind(this)
    this.boundReleasePermanent = this.releasePermanent.bind(this)

    this.element.addEventListener("turbo:submit-start", this.boundReleasePermanent)
  }

  disconnect() {
    this.removeDocumentListeners()
    this.element.removeEventListener("turbo:submit-start", this.boundReleasePermanent)
  }

  arm(event) {
    event.preventDefault()
    event.stopPropagation()

    this.armed = true
    this.element.setAttribute("data-turbo-permanent", "")
    this.contentTarget.classList.add("hidden")
    this.confirmTarget.classList.remove("hidden")

    document.addEventListener("pointerdown", this.boundHandleOutsidePointer, true)
    document.addEventListener("focusin", this.boundHandleOutsideFocus, true)
    document.addEventListener("keydown", this.boundHandleKeydown)

    if (this.hasCancelButtonTarget) {
      this.cancelButtonTarget.focus()
    }
  }

  cancel(event) {
    if (event) {
      event.preventDefault()
      event.stopPropagation()
    }

    if (!this.armed) return

    this.armed = false
    this.removeDocumentListeners()
    this.releasePermanent()
    this.confirmTarget.classList.add("hidden")
    this.contentTarget.classList.remove("hidden")
  }

  handleOutsidePointer(event) {
    if (this.armed && !this.element.contains(event.target)) {
      this.cancel()
    }
  }

  handleOutsideFocus(event) {
    if (this.armed && !this.element.contains(event.target)) {
      this.cancel()
    }
  }

  handleKeydown(event) {
    if (this.armed && event.key === "Escape") {
      event.preventDefault()
      this.cancel()
    }
  }

  releasePermanent() {
    this.element.removeAttribute("data-turbo-permanent")
  }

  removeDocumentListeners() {
    document.removeEventListener("pointerdown", this.boundHandleOutsidePointer, true)
    document.removeEventListener("focusin", this.boundHandleOutsideFocus, true)
    document.removeEventListener("keydown", this.boundHandleKeydown)
  }
}
