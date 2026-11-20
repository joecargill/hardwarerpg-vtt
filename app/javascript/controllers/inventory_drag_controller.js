import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  connect() {
    this.draggedItemId = null
    this.draggedEl = null
  }

  dragStart(event) {
    const itemEl = event.currentTarget
    this.draggedItemId = itemEl.dataset.itemId
    this.draggedEl = itemEl
    event.dataTransfer.effectAllowed = "move"
    event.dataTransfer.setData("text/plain", this.draggedItemId)
    requestAnimationFrame(() => itemEl.classList.add("opacity-40"))
  }

  dragEnd(event) {
    event.currentTarget.classList.remove("opacity-40")
    this.clearHighlights()
  }

  dragOver(event) {
    event.preventDefault()
    event.dataTransfer.dropEffect = "move"
    event.currentTarget.classList.add("ring-2", "ring-amber-400", "bg-amber-400/10")
  }

  dragLeave(event) {
    if (!event.currentTarget.contains(event.relatedTarget)) {
      event.currentTarget.classList.remove("ring-2", "ring-amber-400", "bg-amber-400/10")
    }
  }

  async drop(event) {
    event.preventDefault()
    const target = event.currentTarget
    this.clearHighlights()

    const itemId = event.dataTransfer.getData("text/plain") || this.draggedItemId
    const draggedEl = this.draggedEl
    this.draggedItemId = null
    this.draggedEl = null

    if (!itemId) return

    const dropKind = target.dataset.dropKind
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

    // Apply optimistic DOM update immediately (0ms perceived latency) and capture rollback fn
    const rollback = this.applyOptimisticUpdate(draggedEl, target, dropKind)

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
        // Reconcile slot numbers, counters, and any auto-reorganization seamlessly via Turbo morph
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

  applyOptimisticUpdate(draggedEl, target, dropKind) {
    if (!draggedEl) return () => {}

    draggedEl.classList.remove("opacity-40")

    const sourceSlot = draggedEl.closest("[data-drop-kind='slot']")
    const sourcePetty = draggedEl.closest("[data-drop-kind='petty']")
    const sourceTrash = draggedEl.closest("[data-drop-kind='trash']")

    // Case 1: Slot -> Slot (move to empty slot OR swap with occupied slot)
    if (sourceSlot && dropKind === "slot") {
      if (sourceSlot === target) return () => {}

      const sourceChild = sourceSlot.firstElementChild
      const targetChild = target.firstElementChild
      if (!sourceChild || !targetChild) return () => {}

      const sourceWasBulky = sourceSlot.classList.contains("sm:col-span-2")
      const targetWasBulky = target.classList.contains("sm:col-span-2")

      // Swap DOM nodes and bulky column spans immediately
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
      const wrapper = draggedEl.closest("[data-controller='inline-edit'], [data-trash-item]") || draggedEl
      wrapper.classList.add("hidden")
      return () => wrapper.classList.remove("hidden")
    }

    // Case 3: Slot or Trash -> Petty zone
    if (dropKind === "petty") {
      if (sourcePetty === target) return () => {}

      const wrapper = draggedEl.closest("[data-controller='inline-edit'], [data-trash-item]") || draggedEl
      const itemName = draggedEl.querySelector("[title]")?.getAttribute("title") || draggedEl.textContent.trim()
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
      const wrapper = draggedEl.closest("[data-controller='inline-edit'], [data-trash-item]") || draggedEl
      const itemName = draggedEl.querySelector("span")?.textContent?.trim() || draggedEl.textContent.trim()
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

  clearHighlights() {
    this.element.querySelectorAll(".ring-amber-400").forEach((el) => {
      el.classList.remove("ring-2", "ring-amber-400", "bg-amber-400/10")
    })
  }

  showToast(message) {
    const toast = document.createElement("div")
    toast.className = "fixed bottom-4 right-4 z-50 rounded-lg bg-rose-900 border border-rose-500/50 px-4 py-2.5 text-sm text-rose-100 shadow-xl"
    toast.textContent = message
    document.body.appendChild(toast)
    setTimeout(() => toast.remove(), 3500)
  }
}
