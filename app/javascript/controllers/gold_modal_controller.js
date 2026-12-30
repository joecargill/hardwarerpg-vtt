// Creds modal: switches between relative Add/Remove adjustment and direct Set Creds mode.
// Listens for: stepper:change -> sync
import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = [
    "adjustPanel",
    "setPanel",
    "editTriggerWrapper",
    "adjustInput",
    "setInput",
    "addButton",
    "removeButton"
  ]

  static values = {
    current: { type: Number, default: 0 }
  }

  connect() {
    this.sync()
  }

  enterSetMode(event) {
    event.preventDefault()

    this.adjustPanelTarget.classList.add("hidden")
    this.editTriggerWrapperTarget.classList.add("hidden")
    this.setPanelTarget.classList.remove("hidden")

    if (this.hasSetInputTarget) {
      this.setInputTarget.focus()
      this.setInputTarget.select()
    }
  }

  exitSetMode(event) {
    event.preventDefault()

    this.setPanelTarget.classList.add("hidden")
    this.editTriggerWrapperTarget.classList.remove("hidden")
    this.adjustPanelTarget.classList.remove("hidden")

    if (this.hasAdjustInputTarget) {
      this.adjustInputTarget.focus()
    }
    this.sync()
  }

  sync() {
    if (!this.hasAdjustInputTarget) return

    const amount = parseInt(this.adjustInputTarget.value, 10) || 0

    if (this.hasAddButtonTarget) {
      this.addButtonTarget.disabled = amount <= 0
    }
    if (this.hasRemoveButtonTarget) {
      this.removeButtonTarget.disabled = amount <= 0 || this.currentValue <= 0
    }
  }
}
