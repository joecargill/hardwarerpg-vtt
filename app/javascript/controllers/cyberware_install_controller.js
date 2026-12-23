// Multi-select state and Max CTL cap enforcement for the Install Cyberware modal.
import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["checkbox", "submit", "selectionSummary"]
  static values = { maxSelectable: Number }

  connect() {
    this.#syncState()
  }

  sync() {
    this.#syncState()
  }

  #syncState() {
    const checkedCount = this.checkboxTargets.filter((el) => el.checked).length
    const max = this.maxSelectableValue
    const atLimit = max > 0 && checkedCount >= max

    this.checkboxTargets.forEach((checkbox) => {
      checkbox.disabled = !checkbox.checked && (max <= 0 || atLimit)
    })

    if (this.hasSubmitTarget) {
      this.submitTarget.disabled = max <= 0 || checkedCount === 0
    }

    if (this.hasSelectionSummaryTarget) {
      if (checkedCount === 0) {
        this.selectionSummaryTarget.textContent = ""
      } else {
        const nextMaxCtl = Math.max(max - checkedCount, 0)
        this.selectionSummaryTarget.textContent = `Installing ${checkedCount} cyberware (Max CTL → ${nextMaxCtl})`
      }
    }
  }
}
