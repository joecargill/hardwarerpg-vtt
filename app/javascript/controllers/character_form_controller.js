// Dice-rolling controls for character creation and editing (background, 3d6 attributes, 1d6 stamina, creds, age, traits).
import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["field", "announcement", "backgroundSelect", "backgroundDescription", "backgroundDescriptionWrapper"]
  static values = { traitTables: Object, backgrounds: Object }

  connect() {
    this.#syncBackgroundDescription()
  }

  syncBackgroundDescription() {
    this.#syncBackgroundDescription()
  }

  rollField(event) {
    event.preventDefault()
    const { fieldKey, rollKind, fieldLabel } = event.currentTarget.dataset
    const input = this.fieldTargets.find((el) => el.dataset.fieldKey === fieldKey)
    if (!input) return

    const value = this.#generateValue(fieldKey, rollKind)
    if (value == null) return

    input.value = String(value)
    input.dispatchEvent(new Event("input", { bubbles: true }))
    if (input.tagName === "SELECT") {
      input.dispatchEvent(new Event("change", { bubbles: true }))
    }

    const displayValue = input.tagName === "SELECT"
      ? (input.selectedOptions?.[0]?.textContent?.trim() || value)
      : value
    this.#announce(`Rolled ${fieldLabel || fieldKey}: ${displayValue}`)
  }

  rollAll(event) {
    event.preventDefault()

    this.fieldTargets.forEach((input) => {
      const { fieldKey, rollKind } = input.dataset
      if (!rollKind) return

      const value = this.#generateValue(fieldKey, rollKind)
      if (value == null) return

      input.value = String(value)
      input.dispatchEvent(new Event("input", { bubbles: true }))
      if (input.tagName === "SELECT") {
        input.dispatchEvent(new Event("change", { bubbles: true }))
      }
    })

    this.#syncBackgroundDescription()
    this.#announce("Rolled background, attributes, stamina, creds, age, and traits.")
  }

  #generateValue(fieldKey, rollKind) {
    switch (rollKind) {
      case "3d6":
        return this.#rollDice(3, 6)
      case "1d6":
        return this.#rollDie(6)
      case "creds":
        return this.#rollDice(3, 6) * 20
      case "age":
        return this.#rollDice(2, 20) + 10
      case "trait": {
        const table = this.traitTablesValue?.[fieldKey]
        if (!Array.isArray(table) || table.length === 0) return null
        return table[this.#rollDie(table.length) - 1]
      }
      case "background": {
        const keys = Object.keys(this.backgroundsValue || {})
        if (keys.length === 0) return null
        return keys[this.#rollDie(keys.length) - 1]
      }
      default:
        return null
    }
  }

  #rollDice(count, sides) {
    let total = 0
    for (let i = 0; i < count; i++) {
      total += this.#rollDie(sides)
    }
    return total
  }

  #rollDie(sides) {
    if (window.crypto && typeof window.crypto.getRandomValues === "function") {
      // Rejection sampling avoids modulo bias across non-power-of-two die sizes.
      const limit = Math.floor(0x100000000 / sides) * sides
      const buffer = new Uint32Array(1)
      let value = 0
      do {
        window.crypto.getRandomValues(buffer)
        value = buffer[0]
      } while (value >= limit)
      return (value % sides) + 1
    }

    return Math.floor(Math.random() * sides) + 1
  }

  #announce(message) {
    if (this.hasAnnouncementTarget) {
      this.announcementTarget.textContent = message
    }
  }

  #syncBackgroundDescription() {
    if (!this.hasBackgroundSelectTarget || !this.hasBackgroundDescriptionTarget || !this.hasBackgroundDescriptionWrapperTarget) {
      return
    }

    const selectedKey = this.backgroundSelectTarget.value
    const description = this.backgroundsValue?.[selectedKey] || ""
    this.backgroundDescriptionTarget.textContent = description
    this.backgroundDescriptionWrapperTarget.classList.toggle("hidden", description === "")
  }
}
