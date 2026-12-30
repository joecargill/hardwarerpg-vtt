// Thin modal <dialog> shell hosting <turbo-frame id="item_editor_frame">.
// Dispatches: item-dialog:move ({ itemId, itemName, itemMoveUrl })
import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["frame"]

  connect() {
    if (this.hasFrameTarget && this.frameTarget.querySelector("[data-item-dialog-content]")) {
      this.open()
    }
    this.element.dataset.itemDialogInitialized = "true"
  }

  open() {
    if (!this.frameTarget.querySelector("[data-item-dialog-content]")) {
      this.clearFrame()
      if (this.element.open) {
        this.element.close()
      }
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
    // Morph-refresh the underlying sheet so changes reflect immediately.
    window.Turbo.visit(window.location.href, { action: "replace" })
  }

  // Track pointerdown target so dragging out of the dialog onto the backdrop does not close it.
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
