import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["display", "form", "input"]

  open(event) {
    event.preventDefault()
    event.stopPropagation()
    this.displayTarget.classList.add("hidden")
    this.formTarget.classList.remove("hidden")
    this.inputTarget.focus()
    const length = this.inputTarget.value.length
    this.inputTarget.setSelectionRange(length, length)
  }

  close(event) {
    if (event) {
      event.preventDefault()
      event.stopPropagation()
    }
    this.formTarget.classList.add("hidden")
    this.displayTarget.classList.remove("hidden")
  }

  keydown(event) {
    if (event.key === "Escape") {
      event.preventDefault()
      this.close()
    }
  }
}
