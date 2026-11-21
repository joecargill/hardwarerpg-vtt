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

  openDetails(event) {
    event.preventDefault()
    event.stopPropagation()

    const url = new URL(event.params.url, window.location.origin)
    const name = this.inputTarget.value.trim()
    if (name !== "") {
      url.searchParams.set("name", name)
    }

    this.close()

    const frame = document.getElementById("item_editor_frame")
    if (frame) {
      frame.removeAttribute("src")
      frame.src = url.toString()
    }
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
