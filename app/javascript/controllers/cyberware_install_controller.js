// Multi-select state and net Max CTL cap enforcement for the Install Cyberware modal.
import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["checkbox", "submit", "selectionSummary"]
  static values = { baseCtlMax: Number, currentRawCost: Number }

  connect() {
    this.#syncState()
  }

  sync() {
    this.#syncState()
  }

  #syncState() {
    const selected = this.checkboxTargets.filter((el) => el.checked)
    const checkedCount = selected.length
    const currentNetCost = Math.max(this.currentRawCostValue, 0)
    const selectedCost = selected.reduce((sum, el) => sum + this.#ctlCost(el), 0)
    const projectedRawCost = this.currentRawCostValue + selectedCost
    const projectedNetCost = Math.max(projectedRawCost, 0)
    const projectedCeiling = this.#projectedCtlCeiling(selected)
    const projectedMaxCtl = Math.max(projectedCeiling - projectedNetCost, 0)

    this.checkboxTargets.forEach((checkbox) => {
      if (checkbox.checked) {
        checkbox.disabled = false
        return
      }

      const candidateSelected = [...selected, checkbox]
      const candidateRawCost = this.currentRawCostValue + candidateSelected.reduce((sum, el) => sum + this.#ctlCost(el), 0)
      const candidateNetCost = Math.max(candidateRawCost, 0)
      const candidateCeiling = this.#projectedCtlCeiling(candidateSelected)
      const allowed = candidateNetCost <= currentNetCost || candidateNetCost <= candidateCeiling
      checkbox.disabled = !allowed
    })

    if (this.hasSubmitTarget) {
      this.submitTarget.disabled = checkedCount === 0
    }

    if (this.hasSelectionSummaryTarget) {
      if (checkedCount === 0) {
        this.selectionSummaryTarget.textContent = ""
      } else {
        this.selectionSummaryTarget.textContent = `Installing ${checkedCount} cyberware (Max CTL → ${projectedMaxCtl})`
      }
    }
  }

  #ctlCost(el) {
    const parsed = parseInt(el.dataset.ctlCost, 10)
    return Number.isNaN(parsed) ? 1 : parsed
  }

  #projectedCtlCeiling(selected) {
    let base = this.baseCtlMaxValue
    let deltaSum = 0

    selected.forEach((el) => {
      const kind = el.dataset.ctlModifierKind
      const val = parseInt(el.dataset.ctlModifierValue, 10)
      if (!kind || Number.isNaN(val)) return

      if (kind === "set") {
        base = Math.max(base, val)
      } else {
        deltaSum += val
      }
    })

    return base + deltaSum
  }
}
