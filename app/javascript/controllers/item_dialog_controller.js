import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["frame"]

  open() {
    if (!this.frameTarget.querySelector("[data-item-dialog-content]")) {
      this.clearFrame()
      return
    }

    if (!this.element.open) {
      this.element.showModal()
    }

    const autofocusEl = this.frameTarget.querySelector("[data-autofocus]")
    if (autofocusEl) {
      autofocusEl.focus()
      if (autofocusEl.type === "text" && typeof autofocusEl.setSelectionRange === "function") {
        const length = autofocusEl.value.length
        autofocusEl.setSelectionRange(length, length)
      }
    }
  }

  close(event) {
    if (event) {
      event.preventDefault()
      event.stopPropagation()
    }

    if (this.element.open) {
      this.element.close()
    }
  }

  startMove(event) {
    event.preventDefault()
    event.stopPropagation()

    const { itemId, itemName, itemMoveUrl } = event.currentTarget.dataset
    this.close()
    if (!itemId) return

    this.dispatch("move", { detail: { itemId, itemName, itemMoveUrl } })
  }

  handleSubmitEnd(event) {
    if (!event.detail.success) return

    if (event.target?.dataset?.keepDialogOpen !== "true") {
      this.close()
    }
    window.Turbo.visit(window.location.href, { action: "replace" })
  }

  recordPointerDown(event) {
    this.pointerDownOnBackdrop = event.target === this.element
  }

  backdropClick(event) {
    if (event.target === this.element && this.pointerDownOnBackdrop) {
      this.close()
    }
    this.pointerDownOnBackdrop = false
  }

  clearFrame() {
    this.frameTarget.innerHTML = ""
    this.frameTarget.removeAttribute("src")
  }
}
