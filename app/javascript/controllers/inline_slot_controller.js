import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["trigger", "form", "input"]

  open() {
    this.triggerTarget.classList.add("hidden")
    this.formTarget.classList.remove("hidden")
    this.inputTarget.focus()
  }

  close() {
    this.inputTarget.value = ""
    this.formTarget.classList.add("hidden")
    this.triggerTarget.classList.remove("hidden")
  }

  keydown(event) {
    if (event.key === "Escape") {
      event.preventDefault()
      this.close()
    }
  }

  focusOut(event) {
    if (!this.formTarget.contains(event.relatedTarget) && this.inputTarget.value.trim() === "") {
      this.close()
    }
  }
}
