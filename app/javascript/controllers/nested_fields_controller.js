// Generic controller for Rails accepts_nested_attributes_for dynamic rows.
// Expects <template data-nested-fields-target="template"> with a NEW_RECORD placeholder token.
import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["container", "template"]
  static values = { placeholder: { type: String, default: "NEW_RECORD" } }

  #counter = 0

  add(event) {
    event.preventDefault()
    if (!this.hasTemplateTarget || !this.hasContainerTarget) return

    const uniqueId = `${Date.now()}${this.#counter++}`
    const pattern = new RegExp(this.#escapeRegExp(this.placeholderValue), "g")
    const html = this.templateTarget.innerHTML.replace(pattern, uniqueId)

    this.containerTarget.insertAdjacentHTML("beforeend", html)
    const addedRow = this.containerTarget.lastElementChild
    addedRow?.querySelector("input:not([type='hidden']), textarea, select")?.focus()
  }

  remove(event) {
    event.preventDefault()
    const row = event.currentTarget.closest("[data-nested-fields-target='row']")
    if (!row) return

    const isNewRecord = row.dataset.newRecord === "true"
    const destroyInput = row.querySelector("input[name$='[_destroy]']")

    if (isNewRecord || !destroyInput) {
      row.remove()
    } else {
      destroyInput.value = "1"
      row.classList.add("hidden")
    }
  }

  #escapeRegExp(string) {
    return string.replace(/[.*+?^${}()|[\]\\]/g, "\\$&")
  }
}
