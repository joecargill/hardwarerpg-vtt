import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["display", "form", "input"]

  open(event) {
    event.preventDefault()
    event.stopPropagation()

    this.originalValue = this.inputTarget.value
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
    this.formTarget.classList.add("hidden")
    this.displayTarget.classList.remove("hidden")
  }

  increment(event) {
    event.preventDefault()
    const current = parseInt(this.inputTarget.value, 10) || 0
    this.inputTarget.value = current + 1
  }

  decrement(event) {
    event.preventDefault()
    const current = parseInt(this.inputTarget.value, 10) || 0
    this.inputTarget.value = Math.max(0, current - 1)
  }

  keydown(event) {
    if (event.key === "Escape") {
      event.preventDefault()
      this.close()
    }
  }
}
