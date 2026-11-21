import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["display", "form", "input"]

  connect() {
    this.boundReleasePermanent = this.releasePermanent.bind(this)
    this.element.addEventListener("turbo:submit-start", this.boundReleasePermanent)
  }

  disconnect() {
    this.element.removeEventListener("turbo:submit-start", this.boundReleasePermanent)
  }

  open(event) {
    event.preventDefault()
    event.stopPropagation()

    this.originalValue = this.inputTarget.value
    this.element.setAttribute("data-turbo-permanent", "")
    this.displayTarget.classList.add("hidden")
    this.formTarget.classList.remove("hidden")
    this.inputTarget.focus()

    if (this.inputTarget.type === "text") {
      const length = this.inputTarget.value.length
      this.inputTarget.setSelectionRange(length, length)
    }
  }

  close(event) {
    if (event) {
      event.preventDefault()
      event.stopPropagation()
    }

    if (this.originalValue !== undefined) {
      this.inputTarget.value = this.originalValue
    }
    this.releasePermanent()
    this.formTarget.classList.add("hidden")
    this.displayTarget.classList.remove("hidden")
  }

  releasePermanent() {
    this.element.removeAttribute("data-turbo-permanent")
  }

  increment(event) {
    event.preventDefault()
    const min = this.inputTarget.min !== "" ? parseInt(this.inputTarget.min, 10) : 0
    const max = this.inputTarget.max !== "" ? parseInt(this.inputTarget.max, 10) : Infinity
    const parsed = parseInt(this.inputTarget.value, 10)
    const current = Number.isNaN(parsed) ? min : parsed
    this.inputTarget.value = Math.min(max, current + 1)
  }

  decrement(event) {
    event.preventDefault()
    const min = this.inputTarget.min !== "" ? parseInt(this.inputTarget.min, 10) : 0
    const parsed = parseInt(this.inputTarget.value, 10)
    const current = Number.isNaN(parsed) ? min : parsed
    this.inputTarget.value = Math.max(min, current - 1)
  }

  keydown(event) {
    if (event.key === "Escape") {
      event.preventDefault()
      this.close()
    }
  }
}
