// Creds modal: stages Add/Remove adjustments with preset amounts and ephemeral calculator history until Save.
// Listens for: stepper:change -> sync
import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = [
    "totalDisplay",
    "diffDisplay",
    "goldInput",
    "adjustInput",
    "addButton",
    "removeButton",
    "historyScroll",
    "historyList",
    "historyEmpty"
  ]

  static values = {
    current: { type: Number, default: 0 }
  }

  connect() {
    this.total = this.currentValue
    this.history = []
    this.sync()
  }

  preventSubmit(event) {
    event.preventDefault()
  }

  incrementAmount(event) {
    event.preventDefault()
    if (!this.hasAdjustInputTarget) return

    const delta = parseInt(event.currentTarget.dataset.amount, 10) || 0
    if (delta <= 0) return

    const current = Math.max(0, parseInt(this.adjustInputTarget.value, 10) || 0)
    this.adjustInputTarget.value = String(current + delta)
    this.adjustInputTarget.dispatchEvent(new Event("input", { bubbles: true }))
    this.sync()
  }

  add(event) {
    event.preventDefault()
    if (!this.hasAdjustInputTarget) return

    const amount = parseInt(this.adjustInputTarget.value, 10) || 0
    if (amount <= 0) return

    this.#applyDelta(amount)
    this.#clearAdjustInput()
    this.sync()
  }

  remove(event) {
    event.preventDefault()
    if (!this.hasAdjustInputTarget) return

    const amount = parseInt(this.adjustInputTarget.value, 10) || 0
    if (amount <= 0) return

    this.#applyDelta(-amount)
    this.#clearAdjustInput()
    this.sync()
  }

  sync() {
    const amount = this.hasAdjustInputTarget ? (parseInt(this.adjustInputTarget.value, 10) || 0) : 0

    if (this.hasAddButtonTarget) {
      this.addButtonTarget.disabled = amount <= 0
    }
    if (this.hasRemoveButtonTarget) {
      this.removeButtonTarget.disabled = amount <= 0 || this.total <= 0
    }
  }

  #applyDelta(delta) {
    const nextTotal = Math.max(0, this.total + delta)
    const actualDelta = nextTotal - this.total
    if (actualDelta === 0) return

    this.total = nextTotal
    this.history.push({ delta: actualDelta, total: nextTotal })
    this.#commitStagedTotal()
    this.#renderHistory()
    this.sync()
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
    if (this.hasDiffDisplayTarget) {
      const netDelta = this.total - this.currentValue
      this.diffDisplayTarget.textContent = netDelta === 0
        ? ""
        : `${netDelta > 0 ? "+" : "-"}${Math.abs(netDelta).toLocaleString()}`
    }
  }

  #renderHistory() {
    if (this.hasHistoryEmptyTarget) {
      this.historyEmptyTarget.classList.toggle("hidden", this.history.length > 0)
    }
    if (!this.hasHistoryListTarget) return

    this.historyListTarget.replaceChildren()

    this.history.forEach((entry) => {
      const li = document.createElement("li")
      li.className = "flex items-center justify-between gap-2"

      const deltaSpan = document.createElement("span")
      deltaSpan.className = "font-semibold text-ink"
      deltaSpan.textContent = `${entry.delta > 0 ? "+" : "-"}${Math.abs(entry.delta).toLocaleString()}`

      const totalSpan = document.createElement("span")
      totalSpan.className = "text-ink-muted"
      totalSpan.textContent = `= ${entry.total.toLocaleString()}`

      li.append(deltaSpan, totalSpan)
      this.historyListTarget.append(li)
    })

    if (this.hasHistoryScrollTarget) {
      this.historyScrollTarget.scrollTop = this.historyScrollTarget.scrollHeight
    }
  }
}
