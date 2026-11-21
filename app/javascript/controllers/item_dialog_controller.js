import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["frame", "usesInput", "categoryRadio", "categoryPanel"]

  open() {
    if (!this.frameTarget.querySelector("[data-item-dialog-content]")) {
      this.clearFrame()
      return
    }

    if (!this.element.open) {
      this.element.showModal()
    }

    this.syncCategoryPanels()

    const autofocusEl = this.frameTarget.querySelector("[data-autofocus]")
    if (autofocusEl) {
      autofocusEl.focus()
      if (autofocusEl.type === "text" && typeof autofocusEl.setSelectionRange === "function") {
        const length = autofocusEl.value.length
        autofocusEl.setSelectionRange(length, length)
      }
    }
  }

  selectCategory() {
    this.syncCategoryPanels()
  }

  syncCategoryPanels() {
    if (!this.hasCategoryRadioTarget) return

    const selected = this.categoryRadioTargets.find((radio) => radio.checked)?.value || "gear"
    this.categoryPanelTargets.forEach((panel) => {
      const active = panel.dataset.category === selected
      panel.classList.toggle("hidden", !active)
      panel.querySelectorAll("input, select, textarea").forEach((el) => {
        el.disabled = !active
      })
    })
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

  onUsesMaxInput(event) {
    if (event.target.value === "" && this.hasUsesInputTarget) {
      this.usesInputTarget.value = ""
    }
  }
}
