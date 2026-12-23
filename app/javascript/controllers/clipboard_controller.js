import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["source", "button"]

  disconnect() {
    clearTimeout(this.resetTimer)
  }

  async copy() {
    const text = this.sourceTarget.value

    try {
      if (navigator.clipboard && window.isSecureContext) {
        await navigator.clipboard.writeText(text)
      } else {
        this.#fallbackCopy()
      }
      this.#showCopied()
    } catch {
      this.#fallbackCopy()
      this.#showCopied()
    }
  }

  #fallbackCopy() {
    this.sourceTarget.select()
    document.execCommand("copy")
  }

  #showCopied() {
    const button = this.buttonTarget
    const originalText = button.dataset.originalText || button.textContent
    button.dataset.originalText = originalText
    button.textContent = "Copied!"

    clearTimeout(this.resetTimer)
    this.resetTimer = setTimeout(() => {
      button.textContent = originalText
    }, 2000)
  }
}
