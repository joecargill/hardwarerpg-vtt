// Creds modal: stages Add/Remove adjustments and direct Set Creds edits until Save.
// Listens for: stepper:change -> sync
import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = [
    "totalDisplay",
    "goldInput",
    "editButton",
    "adjustPanel",
    "setPanel",
    "adjustInput",
    "setInput",
    "addButton",
    "removeButton"
  ]

  static values = {
    current: { type: Number, default: 0 }
  }

  connect() {
    this.total = this.currentValue
    this.setMode = false
    this.sync()
  }

  toggleSetMode(event) {
    event.preventDefault()

    this.setMode = !this.setMode
    this.adjustPanelTarget.classList.toggle("hidden", this.setMode)
    this.setPanelTarget.classList.toggle("hidden", !this.setMode)

    if (this.hasEditButtonTarget) {
      this.editButtonTarget.setAttribute("aria-pressed", String(this.setMode))
    }

    if (this.setMode && this.hasSetInputTarget) {
      this.setInputTarget.value = String(this.total)
      this.setInputTarget.focus()
      this.setInputTarget.select()
    } else if (!this.setMode && this.hasAdjustInputTarget) {
      this.adjustInputTarget.focus()
    }

    this.sync()
  }

  add(event) {
    event.preventDefault()
    if (!this.hasAdjustInputTarget) return

    const amount = parseInt(this.adjustInputTarget.value, 10) || 0
    if (amount <= 0) return

    this.total += amount
    this.#commitStagedTotal()
    this.#clearAdjustInput()
    this.sync()
  }

  remove(event) {
    event.preventDefault()
    if (!this.hasAdjustInputTarget) return

    const amount = parseInt(this.adjustInputTarget.value, 10) || 0
    if (amount <= 0) return

    this.total = Math.max(0, this.total - amount)
    this.#commitStagedTotal()
    this.#clearAdjustInput()
    this.sync()
  }

  syncSetInput() {
    if (!this.hasSetInputTarget) return

    const value = Math.max(0, parseInt(this.setInputTarget.value, 10) || 0)
    this.total = value
    this.#commitStagedTotal()
  }

  sync() {
    if (!this.hasAdjustInputTarget) return

    const amount = parseInt(this.adjustInputTarget.value, 10) || 0

    if (this.hasAddButtonTarget) {
      this.addButtonTarget.disabled = amount <= 0
    }
    if (this.hasRemoveButtonTarget) {
      this.removeButtonTarget.disabled = amount <= 0 || this.total <= 0
    }
  }

  #clearAdjustInput() {
    this.adjustInputTarget.value = ""
    this.adjustInputTarget.dispatchEvent(new Event("input", { bubbles: true }))
  }

  #commitStagedTotal() {
    if (this.hasGoldInputTarget) {
      this.goldInputTarget.value = String(this.total)
    }
    if (this.hasTotalDisplayTarget) {
      this.totalDisplayTarget.textContent = this.total.toLocaleString()
    }
  }
}
