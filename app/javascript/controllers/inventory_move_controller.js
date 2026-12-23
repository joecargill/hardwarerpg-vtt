// Two-tier tap-to-move item reorganization with optimistic UI updates and rollback.
// Listens on window: item-dialog:move ({ itemId })
import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["banner", "bannerName"]

  connect() {
    this.selectedItemId = null
    this.selectedEl = null
    this.selectedZoneEl = null
    this.selectedSourceContainerEl = null
    this.selectedIsCondition = false
    this.selectedIsCyberware = false

    this.boundHandleTargetTap = (event) => this.#handleTargetTap(event)
    this.boundHandleKeydown = (event) => this.#handleKeydown(event)
    this.boundHandleStartMove = (event) => this.#handleStartMove(event)

    document.addEventListener("keydown", this.boundHandleKeydown)
    window.addEventListener("item-dialog:move", this.boundHandleStartMove)
  }

  disconnect() {
    document.removeEventListener("click", this.boundHandleTargetTap, true)
    document.removeEventListener("keydown", this.boundHandleKeydown)
    window.removeEventListener("item-dialog:move", this.boundHandleStartMove)
  }

  preventNativeDrag(event) {
    event.preventDefault()
  }

  handleItemClick(event) {
    if (this.selectedItemId) return
    if (event.currentTarget.closest("[data-swipe-revealed='true']")) {
      event.preventDefault()
      event.stopPropagation()
      return
    }
    if (event.target.closest("button, form, input, label")) return
    if (event.target.closest("a")) return

    const url = event.currentTarget.dataset.itemUrl
    if (!url) return

    event.preventDefault()
    event.stopPropagation()

    this.#openItemDialog(url)
  }

  startMoveFromHandle(event) {
    event.preventDefault()
    event.stopPropagation()

    if (event.currentTarget.closest("[data-swipe-revealed='true']")) return

    const itemEl = event.currentTarget.closest("[data-item-id]")
    if (!itemEl) return

    if (this.selectedItemId) {
      this.cancelMove()
    }

    this.#selectForMove(itemEl)
  }

  cancelMove(event) {
    if (event) {
      event.preventDefault()
      event.stopPropagation()
    }

    if (this.selectedEl) {
      delete this.selectedEl.dataset.moveSelected
    }
    if (this.selectedZoneEl) {
      delete this.selectedZoneEl.dataset.moveSelectedZone
    }
    if (this.selectedSourceContainerEl) {
      delete this.selectedSourceContainerEl.dataset.moveSourceContainer
    }
    this.selectedItemId = null
    this.selectedEl = null
    this.selectedZoneEl = null
    this.selectedSourceContainerEl = null
    this.selectedIsCondition = false
    this.selectedIsCyberware = false
    delete this.element.dataset.moving
    delete this.element.dataset.movingCondition
    delete this.element.dataset.movingCyberware
    document.removeEventListener("click", this.boundHandleTargetTap, true)

    if (this.hasBannerTarget) {
      this.bannerTarget.classList.add("hidden")
    }
  }

  #handleStartMove(event) {
    const itemId = event.detail?.itemId
    if (!itemId) return

    if (this.selectedItemId) {
      this.cancelMove()
    }

    const itemEl = this.element.querySelector(`[data-item-id="${CSS.escape(String(itemId))}"]`)
    if (itemEl) {
      this.#selectForMove(itemEl)
    }
  }

  #openItemDialog(url) {
    const frame = document.getElementById("item_editor_frame")
    if (url && frame) {
      frame.removeAttribute("src")
      frame.src = url
    }
  }

  #selectForMove(itemEl) {
    const itemId = itemEl.dataset.itemId
    if (!itemId) return

    this.selectedItemId = itemId
    this.selectedEl = itemEl
    this.selectedIsCondition = itemEl.dataset.itemCondition === "true"
    this.selectedIsCyberware = itemEl.dataset.itemCyberware === "true"
    this.selectedZoneEl = itemEl.closest("[data-drop-kind='slot'], [data-drop-kind='petty'], [data-drop-kind='cyberware'], [data-drop-kind='trash']")
    this.selectedSourceContainerEl = itemEl.closest("[data-drop-kind='container'], [data-drop-kind='cyberware'], [data-drop-kind='trash']")

    const itemName = itemEl.dataset.itemName || "item"
    itemEl.dataset.moveSelected = "true"
    if (this.selectedZoneEl) {
      this.selectedZoneEl.dataset.moveSelectedZone = "true"
    }
    if (this.selectedSourceContainerEl) {
      this.selectedSourceContainerEl.dataset.moveSourceContainer = "true"
    }
    this.element.dataset.moving = "true"
    if (this.selectedIsCondition) {
      this.element.dataset.movingCondition = "true"
    }
    if (this.selectedIsCyberware) {
      this.element.dataset.movingCyberware = "true"
    }
    document.addEventListener("click", this.boundHandleTargetTap, true)

    if (this.hasBannerNameTarget) {
      this.bannerNameTarget.textContent = itemName
    }
    if (this.hasBannerTarget) {
      this.bannerTarget.classList.remove("hidden")
    }
  }

  #handleKeydown(event) {
    if (event.key === "Escape" && this.selectedItemId) {
      this.cancelMove()
    }
  }

  #handleTargetTap(event) {
    if (!this.selectedItemId) return

    // Let the Move / Cancel buttons on the banner work normally
    if (this.hasBannerTarget && this.bannerTarget.contains(event.target)) {
      return
    }

    // Allow collapsing/expanding sections without exiting move mode
    if (event.target.closest("[data-move-passthrough='true']")) {
      return
    }

    const clickedItem = event.target.closest("[data-item-id]")
    if (clickedItem && clickedItem.dataset.itemId === this.selectedItemId) {
      event.preventDefault()
      event.stopPropagation()
      this.cancelMove()
      return
    }

    // Inside the item's own container: pick a specific slot (or petty area)
    if (this.selectedSourceContainerEl && this.selectedSourceContainerEl.contains(event.target)) {
      if (this.selectedSourceContainerEl.dataset.dropKind === "container") {
        const pettyZone = event.target.closest("[data-drop-kind='petty']")
        if (pettyZone && this.selectedSourceContainerEl.contains(pettyZone)) {
          event.preventDefault()
          event.stopPropagation()

          if (this.selectedIsCondition || pettyZone === this.selectedZoneEl) {
            this.cancelMove()
            return
          }

          const itemId = this.selectedItemId
          const itemEl = this.selectedEl
          this.cancelMove()
          this.#performMove(itemId, itemEl, pettyZone, "petty")
          return
        }

        const slotZone = event.target.closest("[data-drop-kind='slot']")
        if (slotZone && this.selectedSourceContainerEl.contains(slotZone) && slotZone !== this.selectedZoneEl) {
          event.preventDefault()
          event.stopPropagation()

          const itemId = this.selectedItemId
          const itemEl = this.selectedEl
          this.cancelMove()
          this.#performMove(itemId, itemEl, slotZone, "slot")
          return
        }
      }

      event.preventDefault()
      event.stopPropagation()
      this.cancelMove()
      return
    }

    // Conditions can only move within their own character pack
    if (this.selectedIsCondition) {
      event.preventDefault()
      event.stopPropagation()
      this.cancelMove()
      return
    }

    // Outside the source container: select a different container as a whole
    const target = event.target.closest("[data-drop-kind='container'], [data-drop-kind='cyberware'], [data-drop-kind='trash']")
    if (!target || !this.element.contains(target) || target === this.selectedSourceContainerEl) {
      event.preventDefault()
      event.stopPropagation()
      this.cancelMove()
      return
    }

    event.preventDefault()
    event.stopPropagation()

    const itemId = this.selectedItemId
    const itemEl = this.selectedEl
    const dropKind = target.dataset.dropKind

    if (dropKind === "cyberware") {
      const canInstall = this.selectedIsCyberware &&
        target.dataset.cyberwareManageable === "true" &&
        this.selectedSourceContainerEl?.dataset.containerId === target.dataset.ownerPackId

      if (!canInstall) {
        this.cancelMove()
        return
      }
    }

    this.cancelMove()
    this.#performMove(itemId, itemEl, target, dropKind)
  }

  async #performMove(itemId, itemEl, target, dropKind) {
    const csrfToken = document.querySelector("meta[name='csrf-token']")?.content

    let url
    let method
    let body = null

    if (dropKind === "trash") {
      url = `/items/${itemId}/trashing`
      method = "POST"
    } else if (dropKind === "petty") {
      url = `/items/${itemId}/move`
      method = "PATCH"
      body = JSON.stringify({
        container_id: target.dataset.containerId,
        petty: true
      })
    } else if (dropKind === "container") {
      url = `/items/${itemId}/move`
      method = "PATCH"
      body = JSON.stringify({
        container_id: target.dataset.containerId
      })
    } else if (dropKind === "cyberware") {
      url = `/items/${itemId}/move`
      method = "PATCH"
      body = JSON.stringify({
        container_id: target.dataset.containerId,
        petty: false
      })
    } else if (dropKind === "slot") {
      url = `/items/${itemId}/move`
      method = "PATCH"
      body = JSON.stringify({
        container_id: target.dataset.containerId,
        slot_position: target.dataset.slotPosition,
        petty: false
      })
    } else {
      return
    }

    const rollback = this.#applyOptimisticUpdate(itemEl, target, dropKind)

    try {
      const response = await fetch(url, {
        method,
        headers: {
          "Content-Type": "application/json",
          "Accept": "application/json",
          "X-CSRF-Token": csrfToken
        },
        body
      })

      if (response.ok) {
        window.Turbo.visit(window.location.href, { action: "replace" })
      } else {
        rollback()
        const data = await response.json().catch(() => ({}))
        this.#showToast(data.error || "Could not move item.")
      }
    } catch (err) {
      rollback()
      this.#showToast("Network error — item returned to its previous slot.")
      console.error("Failed to move item:", err)
    }
  }

  #applyOptimisticUpdate(itemEl, target, dropKind) {
    if (!itemEl) return () => {}

    const sourceSlot = itemEl.closest("[data-drop-kind='slot']")
    const sourcePetty = itemEl.closest("[data-drop-kind='petty']")
    const sourceTrash = itemEl.closest("[data-drop-kind='trash']")
    const sourceCyberware = itemEl.closest("[data-drop-kind='cyberware']")

    // Case 1: Slot -> Slot within the same container
    if (sourceSlot && dropKind === "slot") {
      if (sourceSlot === target) return () => {}

      const sourceChild = sourceSlot.firstElementChild
      const targetChild = target.firstElementChild
      if (!sourceChild || !targetChild) return () => {}

      const sourceWasBulky = sourceSlot.classList.contains("sm:col-span-2")
      const targetWasBulky = target.classList.contains("sm:col-span-2")

      sourceSlot.replaceChildren(targetChild)
      target.replaceChildren(sourceChild)
      sourceSlot.classList.toggle("sm:col-span-2", targetWasBulky)
      target.classList.toggle("sm:col-span-2", sourceWasBulky)

      return () => {
        sourceSlot.replaceChildren(sourceChild)
        target.replaceChildren(targetChild)
        sourceSlot.classList.toggle("sm:col-span-2", sourceWasBulky)
        target.classList.toggle("sm:col-span-2", targetWasBulky)
      }
    }

    // Case 2: Any item -> Another whole container, Trash, or Installed Cyberware
    if (dropKind === "container" || dropKind === "trash" || dropKind === "cyberware") {
      const wrapper = itemEl.closest("[data-item-card], [data-trash-item]") || itemEl
      wrapper.classList.add("hidden")
      return () => wrapper.classList.remove("hidden")
    }

    // Case 3: Slot -> Petty zone within the same pack
    if (dropKind === "petty") {
      if (sourcePetty === target) return () => {}

      const wrapper = itemEl.closest("[data-item-card], [data-trash-item]") || itemEl
      const itemName = itemEl.dataset.itemName || itemEl.textContent.trim()
      const pillList = target.querySelector("[data-petty-list]")

      wrapper.classList.add("hidden")

      let tempPill = null
      if (pillList) {
        tempPill = document.createElement("div")
        tempPill.className = "petty-item"
        tempPill.textContent = itemName
        pillList.insertBefore(tempPill, pillList.lastElementChild)
      }

      return () => {
        wrapper.classList.remove("hidden")
        tempPill?.remove()
      }
    }

    // Case 4: Petty, Trash, or Cyberware -> Slot
    if ((sourcePetty || sourceTrash || sourceCyberware) && dropKind === "slot") {
      const wrapper = itemEl.closest("[data-item-card], [data-trash-item]") || itemEl
      const itemName = itemEl.dataset.itemName || itemEl.textContent.trim()
      const targetChild = target.firstElementChild

      wrapper.classList.add("hidden")

      const tempCard = document.createElement("div")
      tempCard.className = "slot-card text-sm font-medium text-ink"
      tempCard.textContent = itemName
      target.replaceChildren(tempCard)

      return () => {
        wrapper.classList.remove("hidden")
        if (targetChild) target.replaceChildren(targetChild)
      }
    }

    return () => {}
  }

  #showToast(message) {
    const toast = document.createElement("div")
    toast.className = "toast-danger"
    toast.textContent = message
    document.body.appendChild(toast)
    setTimeout(() => toast.remove(), 3500)
  }
}
