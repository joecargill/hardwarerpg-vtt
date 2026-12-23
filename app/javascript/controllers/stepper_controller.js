// Reusable -/+ stepper for discrete lists (stepsValue) or bounded integers (min/max).
// Supports hidden inputs with a display target or visible <input type="number"> fields.
// Dispatches: stepper:change ({ value }) on decrement/increment (not sync).
import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["input", "display", "decrement", "increment"]
  static values = {
    steps: Array,
    min: Number,
    max: Number,
    step: { type: Number, default: 1 },
    prefix: { type: String, default: "" },
    suffix: { type: String, default: "" }
  }

  connect() {
    this.#render()
  }

  decrement(event) {
    event.preventDefault()
    if (!this.hasInputTarget) return

    if (this.#isDiscreteMode()) {
      const steps = this.stepsValue
      const current = this.#currentDiscreteValue()
      const index = steps.indexOf(current)
      if (index > 0) {
        this.#applyValue(steps[index - 1])
      }
      return
    }

    const current = this.#clamp(this.inputTarget.value)
    const next = this.#clamp(current - this.stepValue)
    this.#applyValue(next)
  }

  increment(event) {
    event.preventDefault()
    if (!this.hasInputTarget) return

    if (this.#isDiscreteMode()) {
      const steps = this.stepsValue
      const current = this.#currentDiscreteValue()
      const index = steps.indexOf(current)
      if (index >= 0 && index < steps.length - 1) {
        this.#applyValue(steps[index + 1])
      }
      return
    }

    const current = this.#clamp(this.inputTarget.value)
    const next = this.#clamp(current + this.stepValue)
    this.#applyValue(next)
  }

  // Intentionally does not dispatch stepper:change to avoid feedback loops with parent controllers.
  sync() {
    this.#render()
  }

  #applyValue(value) {
    this.inputTarget.value = String(value)
    this.#render({ normalizeInput: true })
    this.dispatch("change", { detail: { value } })
  }

  #render({ normalizeInput = false } = {}) {
    if (!this.hasInputTarget) return

    if (this.#isDiscreteMode()) {
      const steps = this.stepsValue
      const valid = this.#currentDiscreteValue()

      if (normalizeInput || this.inputTarget.type === "hidden") {
        this.inputTarget.value = String(valid)
      }
      if (this.hasDisplayTarget) {
        this.displayTarget.textContent = `${this.prefixValue}${valid}${this.suffixValue}`
      }
      if (this.hasDecrementTarget) {
        this.decrementTarget.disabled = valid <= steps[0]
      }
      if (this.hasIncrementTarget) {
        this.incrementTarget.disabled = valid >= steps[steps.length - 1]
      }
      return
    }

    const min = this.#minBound()
    const max = this.#maxBound()
    const parsed = parseInt(this.inputTarget.value, 10)
    const clamped = this.#clamp(Number.isNaN(parsed) ? min : parsed)

    // Avoid overwriting visible number inputs while the user is clearing or typing.
    if (normalizeInput || this.inputTarget.type === "hidden") {
      this.inputTarget.value = String(clamped)
    }
    if (this.hasDisplayTarget) {
      this.displayTarget.textContent = `${this.prefixValue}${clamped}${this.suffixValue}`
    }

    const effective = Number.isNaN(parsed) ? min : clamped
    if (this.hasDecrementTarget) {
      this.decrementTarget.disabled = effective <= min
    }
    if (this.hasIncrementTarget) {
      this.incrementTarget.disabled = effective >= max
    }
  }

  #isDiscreteMode() {
    return this.hasStepsValue && Array.isArray(this.stepsValue) && this.stepsValue.length > 0
  }

  #currentDiscreteValue() {
    const steps = this.stepsValue
    const parsed = parseInt(this.inputTarget.value, 10)
    return steps.includes(parsed) ? parsed : steps[0]
  }

  #minBound() {
    if (this.hasMinValue) return this.minValue
    return this.inputTarget.min !== "" ? parseInt(this.inputTarget.min, 10) : 0
  }

  #maxBound() {
    if (this.hasMaxValue) return this.maxValue
    return this.inputTarget.max !== "" ? parseInt(this.inputTarget.max, 10) : Infinity
  }

  #clamp(raw) {
    const min = this.#minBound()
    const max = this.#maxBound()
    const parsed = parseInt(raw, 10)
    const value = Number.isNaN(parsed) ? min : parsed
    return Math.min(max, Math.max(min, value))
  }
}
