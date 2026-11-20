import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["banner", "bannerName"]

  connect() {
    this.selectedItemId = null
    this.selectedEl = null

    this.boundHandleTargetTap = this.handleTargetTap.bind(this)
    this.boundHandleKeydown = this.handleKeydown.bind(this)
    this.element.addEventListener("click", this.boundHandleTargetTap, true)
    document.addEventListener("keydown", this.boundHandleKeydown)
  }

  disconnect() {
    this.element.removeEventListener("click", this.boundHandleTargetTap, true)
    document.removeEventListener("keydown", this.boundHandleKeydown)
  }

  pickUp(event) {
    // Ignore clicks on buttons, forms, inputs, or links inside the item
    if (event.target.closest("button, a, form, input, label")) return
    if (this.selectedItemId) return

    const itemEl = event.currentTarget
    const itemId = itemEl.dataset.itemId
    if (!itemId) return

    event.preventDefault()
    event.stopPropagation()

    this.selectedItemId = itemId
    this.selectedEl = itemEl

    const itemName = itemEl.dataset.itemName || "item"
    itemEl.classList.add("ring-2", "ring-amber-400", "bg-amber-500/15")
    this.element.dataset.moving = "true"

    if (this.hasBannerNameTarget) {
      this.bannerNameTarget.textContent = itemName
    }
    if (this.hasBannerTarget) {
      this.bannerTarget.classList.remove("hidden")
    }
  }

  cancelMove(event) {
    if (event) {
      event.preventDefault()
      event.stopPropagation()
    }

    if (this.selectedEl) {
      this.selectedEl.classList.remove("ring-2", "ring-amber-400", "bg-amber-500/15")
    }
    this.selectedItemId = null
    this.selectedEl = null
    delete this.element.dataset.moving

    if (this.hasBannerTarget) {
      this.bannerTarget.classList.add("hidden")
    }
  }

  handleKeydown(event) {
    if (event.key === "Escape" && this.selectedItemId) {
      this.cancelMove()
    }
  }

  handleTargetTap(event) {
    if (!this.selectedItemId) return

    // Let the Cancel button on the banner work normally
    if (this.hasBannerTarget && this.bannerTarget.contains(event.target)) {
      return
    }

    const target = event.target.closest("[data-drop-kind]")
    if (!target) return

    event.preventDefault()
    event.stopPropagation()

    const itemId = this.selectedItemId
    const itemEl = this.selectedEl
    const dropKind = target.dataset.dropKind

    // Tapping the item's own current slot/zone cancels move
    const currentZone = itemEl?.closest("[data-drop-kind]")
    if (currentZone === target) {
      this.cancelMove()
      return
    }

    this.cancelMove()
    this.performMove(itemId, itemEl, target, dropKind)
  }

  async performMove(itemId, itemEl, target, dropKind) {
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

    const rollback = this.applyOptimisticUpdate(itemEl, target, dropKind)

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
        this.showToast(data.error || "Could not move item.")
      }
    } catch (err) {
      rollback()
      this.showToast("Network error — item returned to its previous slot.")
      console.error("Failed to move item:", err)
    }
  }

  applyOptimisticUpdate(itemEl, target, dropKind) {
    if (!itemEl) return () => {}

    const sourceSlot = itemEl.closest("[data-drop-kind='slot']")
    const sourcePetty = itemEl.closest("[data-drop-kind='petty']")
    const sourceTrash = itemEl.closest("[data-drop-kind='trash']")

    // Case 1: Slot -> Slot (move to empty slot OR swap with occupied slot)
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

    // Case 2: Any item -> Trash
    if (dropKind === "trash") {
      const wrapper = itemEl.closest("[data-controller='inline-edit'], [data-trash-item]") || itemEl
      wrapper.classList.add("hidden")
      return () => wrapper.classList.remove("hidden")
    }

    // Case 3: Slot or Trash -> Petty zone
    if (dropKind === "petty") {
      if (sourcePetty === target) return () => {}

      const wrapper = itemEl.closest("[data-controller='inline-edit'], [data-trash-item]") || itemEl
      const itemName = itemEl.dataset.itemName || itemEl.textContent.trim()
      const pillList = target.querySelector(".flex.flex-wrap")

      wrapper.classList.add("hidden")

      let tempPill = null
      if (pillList) {
        tempPill = document.createElement("div")
        tempPill.className = "inline-flex items-center rounded-full border border-amber-500/40 bg-stone-800/80 px-2.5 py-1 text-xs text-stone-200"
        tempPill.textContent = itemName
        pillList.insertBefore(tempPill, pillList.lastElementChild)
      }

      return () => {
        wrapper.classList.remove("hidden")
        tempPill?.remove()
      }
    }

    // Case 4: Petty or Trash -> Slot
    if ((sourcePetty || sourceTrash) && dropKind === "slot") {
      const wrapper = itemEl.closest("[data-controller='inline-edit'], [data-trash-item]") || itemEl
      const itemName = itemEl.dataset.itemName || itemEl.textContent.trim()
      const targetChild = target.firstElementChild

      wrapper.classList.add("hidden")

      const tempCard = document.createElement("div")
      tempCard.className = "flex h-full min-h-[44px] items-center rounded-lg border border-amber-500/50 bg-stone-800/90 px-2.5 py-2 text-sm font-medium text-stone-100"
      tempCard.textContent = itemName
      target.replaceChildren(tempCard)

      return () => {
        wrapper.classList.remove("hidden")
        if (targetChild) target.replaceChildren(targetChild)
      }
    }

    return () => {}
  }

  showToast(message) {
    const toast = document.createElement("div")
    toast.className = "fixed bottom-4 right-4 z-50 rounded-lg bg-rose-900 border border-rose-500/50 px-4 py-2.5 text-sm text-rose-100 shadow-xl"
    toast.textContent = message
    document.body.appendChild(toast)
    setTimeout(() => toast.remove(), 3500)
  }
}
