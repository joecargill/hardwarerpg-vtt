// Wound/Strain kind toggle, source toggle, and live injury/tier/effect preview.
// Listens for: stepper:change -> syncPreview
import { Controller } from "@hotwired/stimulus"

const CONDITION_MIN = 1
const CONDITION_MAX = 12

export default class extends Controller {
  static targets = [
    "kindRadio",
    "detailsPanel",
    "woundSourcePanel",
    "strainSourcePanel",
    "severityInput",
    "sourceRadio",
    "previewInjury",
    "previewTier",
    "previewEffect"
  ]

  static values = {
    tables: { type: Object, default: {} }
  }

  connect() {
    this.#syncKind()
  }

  selectKind() {
    this.#syncKind()
  }

  selectSource() {
    this.syncPreview()
  }

  syncPreview() {
    const kind = this.#selectedKind()
    const table = Array.isArray(this.tablesValue?.[kind]) ? this.tablesValue[kind] : []
    if (table.length === 0) return

    const severity = this.#currentSeverity()
    const source = kind === "strain"
      ? "stress"
      : (this.hasSourceRadioTarget
        ? (this.sourceRadioTargets.find((r) => r.checked)?.value || "gunshot")
        : "gunshot")

    const row = table.find((entry) => severity >= entry.min && severity <= entry.max)
    if (!row) return

    const injury = (row.injuries && row.injuries[source]) || ""
    if (this.hasPreviewInjuryTarget) {
      this.previewInjuryTarget.textContent = injury
    }
    if (this.hasPreviewTierTarget) {
      this.previewTierTarget.textContent = row.tier || ""
    }
    if (this.hasPreviewEffectTarget) {
      this.previewEffectTarget.textContent = row.effect || ""
    }
  }

  #selectedKind() {
    if (!this.hasKindRadioTarget) return "fatigue"

    return this.kindRadioTargets.find((radio) => radio.checked)?.value || "fatigue"
  }

  #syncKind() {
    if (!this.hasKindRadioTarget) return

    const kind = this.#selectedKind()
    const isFatigue = kind === "fatigue"
    const isWound = kind === "wound"
    const isStrain = kind === "strain"

    if (this.hasDetailsPanelTarget) {
      this.#togglePanel(this.detailsPanelTarget, !isFatigue)
    }
    if (isFatigue) return

    if (this.hasWoundSourcePanelTarget) {
      this.#togglePanel(this.woundSourcePanelTarget, isWound)
    }
    if (this.hasStrainSourcePanelTarget) {
      this.#togglePanel(this.strainSourcePanelTarget, isStrain)
    }
    if (isWound && this.hasSourceRadioTarget) {
      const anyChecked = this.sourceRadioTargets.some((radio) => radio.checked)
      if (!anyChecked) {
        const gunshot = this.sourceRadioTargets.find((radio) => radio.value === "gunshot")
        if (gunshot) gunshot.checked = true
      }
    }

    this.syncPreview()
  }

  #currentSeverity() {
    if (!this.hasSeverityInputTarget) return CONDITION_MIN

    const parsed = parseInt(this.severityInputTarget.value, 10)
    return Number.isNaN(parsed) ? CONDITION_MIN : Math.min(CONDITION_MAX, Math.max(CONDITION_MIN, parsed))
  }

  #togglePanel(panel, active) {
    panel.classList.toggle("hidden", !active)
    panel.querySelectorAll("input, select, textarea").forEach((el) => {
      el.disabled = !active
    })
  }
}
