// Recovery modal form: mode selection (Rest/Sleep/Healing), extended treatment cost preview, duration, and condition progress.
// Listens for: stepper:change -> sync
import { Controller } from "@hotwired/stimulus"

const TREATMENT_COSTS = {
  home: 0,
  hospital: 200,
  therapy: 100
}

export default class extends Controller {
  static targets = [
    "modeRadio",
    "extendedPanel",
    "submitButton",
    "treatmentRadio",
    "unitRadio",
    "durationInput",
    "credsWrapper",
    "credsCostLabel",
    "credsBalanceLabel",
    "restoreAttributesNotice",
    "conditionRow",
    "conditionBar",
    "conditionProjectedBar",
    "conditionStatus"
  ]

  static values = {
    gold: { type: Number, default: 0 }
  }

  connect() {
    this.sync()
  }

  sync() {
    const mode = this.#selectedMode()
    const isExtended = mode === "extended"

    if (this.hasSubmitButtonTarget) {
      this.submitButtonTarget.disabled = !mode
    }
    if (this.hasExtendedPanelTarget) {
      this.extendedPanelTarget.classList.toggle("hidden", !isExtended)
      this.extendedPanelTarget.querySelectorAll("input, select, textarea").forEach((el) => {
        el.disabled = !isExtended
      })
    }

    if (!isExtended) {
      if (this.hasSubmitButtonTarget) {
        this.submitButtonTarget.disabled = !mode
      }
      this.#resetConditionPreviews()
      return
    }

    const treatment = this.#selectedTreatment()
    const days = this.#totalDays()
    const cost = days * (TREATMENT_COSTS[treatment] || 0)
    const canAfford = cost <= this.goldValue

    if (this.hasSubmitButtonTarget) {
      this.submitButtonTarget.disabled = !mode || !canAfford
    }
    if (this.hasCredsWrapperTarget) {
      this.credsWrapperTarget.classList.toggle("hidden", cost <= 0)
    }
    if (this.hasCredsCostLabelTarget) {
      this.credsCostLabelTarget.textContent = `${cost.toLocaleString()} creds`
    }
    if (this.hasCredsBalanceLabelTarget) {
      this.credsBalanceLabelTarget.textContent = canAfford
        ? `${this.goldValue.toLocaleString()} → ${(this.goldValue - cost).toLocaleString()} creds`
        : "Not enough creds"
    }
    if (this.hasRestoreAttributesNoticeTarget) {
      this.restoreAttributesNoticeTarget.classList.toggle("hidden", days < 7)
    }

    this.#syncConditionPreviews(treatment, days)
  }

  #selectedMode() {
    if (!this.hasModeRadioTarget) return null

    return this.modeRadioTargets.find((radio) => radio.checked)?.value || null
  }

  #selectedTreatment() {
    if (!this.hasTreatmentRadioTarget) return "home"

    return this.treatmentRadioTargets.find((radio) => radio.checked)?.value || "home"
  }

  #totalDays() {
    const duration = this.hasDurationInputTarget ? (parseInt(this.durationInputTarget.value, 10) || 1) : 1
    const unit = this.hasUnitRadioTarget
      ? (this.unitRadioTargets.find((radio) => radio.checked)?.value || "days")
      : "days"

    return Math.max(1, duration) * (unit === "weeks" ? 7 : 1)
  }

  #resetConditionPreviews() {
    if (!this.hasConditionRowTarget) return

    this.conditionRowTargets.forEach((row, idx) => {
      const currentPercent = parseInt(row.dataset.currentPercent, 10) || 0
      const projectedBar = this.conditionProjectedBarTargets[idx]
      if (projectedBar) {
        projectedBar.style.width = `${currentPercent}%`
      }

      const status = this.conditionStatusTargets[idx]
      if (status && row.dataset.defaultStatus) {
        status.textContent = row.dataset.defaultStatus
      }
    })
  }

  #syncConditionPreviews(treatment, days) {
    if (!this.hasConditionRowTarget) return

    this.conditionRowTargets.forEach((row, idx) => {
      const kind = row.dataset.conditionKind
      const current = parseInt(row.dataset.recoveryProgress, 10) || 0
      const required = parseInt(row.dataset.recoveryRequired, 10) || 7
      const rate = (kind === "wound" && treatment === "hospital") || (kind === "strain" && treatment === "therapy") ? 7 : 1
      const projected = Math.min(required, current + (days * rate))
      const percent = Math.round((projected / required) * 100)

      const projectedBar = this.conditionProjectedBarTargets[idx]
      if (projectedBar) {
        projectedBar.style.width = `${percent}%`
      }

      const status = this.conditionStatusTargets[idx]
      if (status) {
        if (projected >= required) {
          status.textContent = "Will fully recover"
        } else {
          const remaining = required - projected
          const remDays = Math.ceil(remaining / rate)
          status.textContent = `${this.#formatDuration(remDays, rate === 1)} left after rest`
        }
      }
    })
  }

  #formatDuration(days, useWeeks) {
    if (days <= 0) return "0 days"

    if (useWeeks) {
      const weeks = Math.floor(days / 7)
      const remDays = days % 7
      const parts = []
      if (weeks > 0) parts.push(`${weeks} ${weeks === 1 ? "week" : "weeks"}`)
      if (remDays > 0) parts.push(`${remDays} ${remDays === 1 ? "day" : "days"}`)
      return parts.join(" ")
    }

    return `${days} ${days === 1 ? "day" : "days"}`
  }
}
