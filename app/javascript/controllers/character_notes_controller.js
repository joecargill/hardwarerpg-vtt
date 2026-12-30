// Debounced in-place auto-save for character notes with Turbo 8 morph protection while editing or saving.
import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static values = { url: String }
  static targets = ["textarea", "status", "error"]

  connect() {
    this.lastSavedValue = this.textareaTarget.value
    this.debounceTimer = null
    this.statusClearTimer = null
    this.saving = false
    this.pendingSave = false

    this.boundBeforeMorphElement = (event) => this.#handleBeforeMorphElement(event)
    this.boundTurboMorph = () => this.#handleTurboMorph()

    this.element.addEventListener("turbo:before-morph-element", this.boundBeforeMorphElement)
    document.addEventListener("turbo:morph", this.boundTurboMorph)
  }

  disconnect() {
    this.#clearDebounce()
    this.#clearStatusTimer()
    this.element.removeEventListener("turbo:before-morph-element", this.boundBeforeMorphElement)
    document.removeEventListener("turbo:morph", this.boundTurboMorph)
    this.element.removeAttribute("data-turbo-permanent")
  }

  handleFocus() {
    this.#syncTurboPermanent()
  }

  scheduleSave() {
    this.#clearError()
    this.#clearDebounce()
    this.#syncTurboPermanent()

    if (this.textareaTarget.value === this.lastSavedValue) return

    this.debounceTimer = setTimeout(() => {
      this.debounceTimer = null
      this.#save()
    }, 600)
  }

  saveNow() {
    this.#clearDebounce()
    this.#syncTurboPermanent()

    if (this.textareaTarget.value !== this.lastSavedValue) {
      this.#save()
    }
  }

  async #save() {
    if (this.saving) {
      this.pendingSave = true
      return
    }

    const value = this.textareaTarget.value
    if (value === this.lastSavedValue) {
      this.#syncTurboPermanent()
      return
    }

    this.saving = true
    this.pendingSave = false
    this.#syncTurboPermanent()
    this.#clearStatusTimer()
    this.#clearError()
    this.statusTarget.textContent = "Saving..."

    const csrfToken = document.querySelector("meta[name='csrf-token']")?.content

    try {
      const response = await fetch(this.urlValue, {
        method: "PATCH",
        keepalive: true,
        headers: {
          "Accept": "application/json",
          "Content-Type": "application/json",
          "X-CSRF-Token": csrfToken || ""
        },
        body: JSON.stringify({ character: { notes: value } })
      })

      if (!response.ok) {
        let errorMessage = "Could not save notes."
        try {
          const payload = await response.json()
          if (payload?.error) errorMessage = payload.error
        } catch {
          // Ignore JSON parse errors on non-JSON error responses.
        }
        throw new Error(errorMessage)
      }

      this.lastSavedValue = value

      if (this.textareaTarget.value === this.lastSavedValue && !this.pendingSave) {
        this.statusTarget.textContent = "Saved"
        this.statusClearTimer = setTimeout(() => {
          if (this.statusTarget.textContent === "Saved") {
            this.statusTarget.textContent = ""
          }
        }, 2000)
      }
    } catch (error) {
      this.statusTarget.textContent = "Save failed"
      this.#showError(error.message || "Could not save notes.")
    } finally {
      this.saving = false
      this.#syncTurboPermanent()

      if (this.pendingSave) {
        this.pendingSave = false
        this.#save()
      }
    }
  }

  #isEditingOrSaving() {
    return (
      document.activeElement === this.textareaTarget ||
      this.saving ||
      this.debounceTimer !== null ||
      this.textareaTarget.value !== this.lastSavedValue
    )
  }

  #syncTurboPermanent() {
    if (this.#isEditingOrSaving()) {
      this.element.setAttribute("data-turbo-permanent", "")
    } else {
      this.element.removeAttribute("data-turbo-permanent")
    }
  }

  #handleBeforeMorphElement(event) {
    if (this.#isEditingOrSaving()) {
      event.preventDefault()
    }
  }

  #handleTurboMorph() {
    if (!this.#isEditingOrSaving()) {
      this.lastSavedValue = this.textareaTarget.value
    }
  }

  #showError(message) {
    this.errorTarget.textContent = message
    this.errorTarget.classList.remove("hidden")
  }

  #clearError() {
    this.errorTarget.textContent = ""
    this.errorTarget.classList.add("hidden")
  }

  #clearDebounce() {
    if (this.debounceTimer !== null) {
      clearTimeout(this.debounceTimer)
      this.debounceTimer = null
    }
  }

  #clearStatusTimer() {
    if (this.statusClearTimer !== null) {
      clearTimeout(this.statusClearTimer)
      this.statusClearTimer = null
    }
  }
}
