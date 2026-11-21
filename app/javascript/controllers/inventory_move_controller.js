import { Controller } from "@hotwired/stimulus"

const DRAG_THRESHOLD = 8
const EDGE_SCROLL_ZONE = 64

export default class extends Controller {
  static targets = ["banner", "bannerName"]

  connect() {
    this.selectedItemId = null
    this.selectedEl = null
    this.dragState = null
    this.ghostEl = null
    this.hoveredTarget = null
    this.scrollDelta = 0
    this.scrollRafId = null
    this.suppressNextClick = false

    this.boundHandleTargetTap = this.handleTargetTap.bind(this)
    this.boundHandleKeydown = this.handleKeydown.bind(this)
    this.boundHandlePointerMove = this.handlePointerMove.bind(this)
    this.boundHandlePointerUp = this.handlePointerUp.bind(this)
    this.boundHandlePointerCancel = this.handlePointerCancel.bind(this)

    this.element.addEventListener("click", this.boundHandleTargetTap, true)
    document.addEventListener("keydown", this.boundHandleKeydown)
  }

  disconnect() {
    this.cleanupDrag()
    this.element.removeEventListener("click", this.boundHandleTargetTap, true)
    document.removeEventListener("keydown", this.boundHandleKeydown)
  }

  openView(event) {
    if (this.selectedItemId || this.dragState?.dragging || this.suppressNextClick) return
    if (event.target.closest("button, a, form, input, label")) return

    const viewLink = event.currentTarget.querySelector("a[data-turbo-frame='item_editor_frame']")
    if (viewLink) {
      viewLink.click()
    }
  }

  handlePointerDown(event) {
    if (!event.isPrimary) return
    if (event.pointerType === "mouse" && event.button !== 0) return
    if (this.selectedItemId) return

    const itemEl = event.currentTarget.closest("[data-item-id]")
    if (!itemEl) return

    this.cleanupDrag()

    this.dragState = {
      pointerId: event.pointerId,
      startX: event.clientX,
      startY: event.clientY,
      lastX: event.clientX,
      lastY: event.clientY,
      dragging: false,
      handleEl: event.currentTarget,
      itemEl,
      itemId: itemEl.dataset.itemId,
      itemName: itemEl.dataset.itemName || "item"
    }

    try {
      event.currentTarget.setPointerCapture(event.pointerId)
    } catch (_) {
      // Synthetic pointer events without active OS pointers can skip capture safely.
    }

    window.addEventListener("pointermove", this.boundHandlePointerMove)
    window.addEventListener("pointerup", this.boundHandlePointerUp)
    window.addEventListener("pointercancel", this.boundHandlePointerCancel)
  }

  handlePointerMove(event) {
    if (!this.dragState || event.pointerId !== this.dragState.pointerId) return

    this.dragState.lastX = event.clientX
    this.dragState.lastY = event.clientY

    if (!this.dragState.dragging) {
      const distance = Math.hypot(
        event.clientX - this.dragState.startX,
        event.clientY - this.dragState.startY
      )
      if (distance < DRAG_THRESHOLD) return

      this.startDrag(event)
    }

    this.positionGhost(event.clientX, event.clientY)
    this.updateDropHover(event.clientX, event.clientY)
    this.updateAutoScroll(event.clientY)
  }

  handlePointerUp(event) {
    if (!this.dragState || event.pointerId !== this.dragState.pointerId) return

    const state = this.dragState
    this.releasePointerState(state)
    this.dragState = null

    if (!state.dragging) return

    this.suppressNextClick = true
    setTimeout(() => {
      this.suppressNextClick = false
    }, 100)

    this.cleanupDragVisuals(state)

    const target = document.elementFromPoint(event.clientX, event.clientY)?.closest("[data-drop-kind]")
    const currentZone = state.itemEl?.closest("[data-drop-kind]")
    if (target && target !== currentZone) {
      this.performMove(state.itemId, state.itemEl, target, target.dataset.dropKind)
    }
  }

  handlePointerCancel(event) {
    if (!this.dragState || event.pointerId !== this.dragState.pointerId) return

    this.cleanupDrag()
  }

  handleMoveClick(event) {
    event.preventDefault()
    event.stopPropagation()

    if (this.suppressNextClick) return
    if (this.selectedItemId) return

    const itemEl = event.currentTarget.closest("[data-item-id]")
    if (!itemEl) return

    this.selectForMove(itemEl)
  }

  selectForMove(itemEl) {
    const itemId = itemEl.dataset.itemId
    if (!itemId) return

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

  startDrag(event) {
    this.dragState.dragging = true
    this.cancelMove()
    window.getSelection()?.removeAllRanges()

    this.dragState.itemEl.classList.add("opacity-40")
    this.element.dataset.moving = "true"
    this.element.dataset.dragging = "true"

    const ghost = document.createElement("div")
    ghost.className = "pointer-events-none fixed left-0 top-0 z-50 rounded-lg border border-amber-400/80 bg-stone-900/95 px-3 py-1.5 text-xs font-semibold text-amber-200 shadow-2xl backdrop-blur"
    ghost.style.willChange = "transform"
    ghost.textContent = this.dragState.itemName
    document.body.appendChild(ghost)
    this.ghostEl = ghost

    this.positionGhost(event.clientX, event.clientY)
  }

  positionGhost(x, y) {
    if (!this.ghostEl) return

    this.ghostEl.style.transform = `translate3d(${x + 12}px, ${y - 18}px, 0)`
  }

  updateDropHover(x, y) {
    const target = document.elementFromPoint(x, y)?.closest("[data-drop-kind]") || null
    if (this.hoveredTarget === target) return

    if (this.hoveredTarget) {
      delete this.hoveredTarget.dataset.dropHover
    }

    this.hoveredTarget = target
    const currentZone = this.dragState?.itemEl?.closest("[data-drop-kind]")
    if (target && target !== currentZone) {
      target.dataset.dropHover = "true"
    }
  }

  updateAutoScroll(clientY) {
    if (clientY < EDGE_SCROLL_ZONE) {
      this.scrollDelta = -Math.ceil(((EDGE_SCROLL_ZONE - clientY) / EDGE_SCROLL_ZONE) * 14)
    } else if (clientY > window.innerHeight - EDGE_SCROLL_ZONE) {
      this.scrollDelta = Math.ceil(((clientY - (window.innerHeight - EDGE_SCROLL_ZONE)) / EDGE_SCROLL_ZONE) * 14)
    } else {
      this.scrollDelta = 0
    }

    if (this.scrollDelta !== 0 && !this.scrollRafId) {
      const step = () => {
        if (!this.dragState?.dragging || this.scrollDelta === 0) {
          this.scrollRafId = null
          return
        }

        window.scrollBy(0, this.scrollDelta)
        this.updateDropHover(this.dragState.lastX, this.dragState.lastY)
        this.scrollRafId = requestAnimationFrame(step)
      }
      this.scrollRafId = requestAnimationFrame(step)
    }
  }

  releasePointerState(state) {
    window.removeEventListener("pointermove", this.boundHandlePointerMove)
    window.removeEventListener("pointerup", this.boundHandlePointerUp)
    window.removeEventListener("pointercancel", this.boundHandlePointerCancel)

    if (state?.handleEl && state.pointerId !== undefined) {
      try {
        if (state.handleEl.hasPointerCapture?.(state.pointerId)) {
          state.handleEl.releasePointerCapture(state.pointerId)
        }
      } catch (_) {
        // Ignore capture release errors on detached elements.
      }
    }
  }

  cleanupDragVisuals(state) {
    this.scrollDelta = 0
    if (this.scrollRafId) {
      cancelAnimationFrame(this.scrollRafId)
      this.scrollRafId = null
    }

    if (this.hoveredTarget) {
      delete this.hoveredTarget.dataset.dropHover
      this.hoveredTarget = null
    }

    if (this.ghostEl) {
      this.ghostEl.remove()
      this.ghostEl = null
    }

    state?.itemEl?.classList.remove("opacity-40")
    delete this.element.dataset.moving
    delete this.element.dataset.dragging
  }

  cleanupDrag() {
    if (!this.dragState) return

    const state = this.dragState
    this.dragState = null
    this.releasePointerState(state)
    if (state.dragging) {
      this.cleanupDragVisuals(state)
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
    if (event.key !== "Escape") return

    if (this.dragState?.dragging) {
      event.preventDefault()
      this.suppressNextClick = true
      setTimeout(() => {
        this.suppressNextClick = false
      }, 100)
      this.cleanupDrag()
    } else if (this.selectedItemId) {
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
      const wrapper = itemEl.closest("[data-item-card], [data-controller='inline-edit'], [data-trash-item]") || itemEl
      wrapper.classList.add("hidden")
      return () => wrapper.classList.remove("hidden")
    }

    // Case 3: Slot or Trash -> Petty zone
    if (dropKind === "petty") {
      if (sourcePetty === target) return () => {}

      const wrapper = itemEl.closest("[data-item-card], [data-controller='inline-edit'], [data-trash-item]") || itemEl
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
      const wrapper = itemEl.closest("[data-item-card], [data-controller='inline-edit'], [data-trash-item]") || itemEl
      const itemName = itemEl.dataset.itemName || itemEl.textContent.trim()
      const targetChild = target.firstElementChild

      wrapper.classList.add("hidden")

      const tempCard = document.createElement("div")
      tempCard.className = "flex h-full items-center rounded-lg border border-amber-500/50 bg-stone-800/90 px-2.5 py-2 text-sm font-medium text-stone-100"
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
