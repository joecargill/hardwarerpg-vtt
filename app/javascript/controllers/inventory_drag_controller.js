import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  connect() {
    this.draggedItemId = null
  }

  dragStart(event) {
    const itemEl = event.currentTarget
    this.draggedItemId = itemEl.dataset.itemId
    event.dataTransfer.effectAllowed = "move"
    event.dataTransfer.setData("text/plain", this.draggedItemId)
    requestAnimationFrame(() => itemEl.classList.add("opacity-40"))
  }

  dragEnd(event) {
    event.currentTarget.classList.remove("opacity-40")
    this.draggedItemId = null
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
        const data = await response.json().catch(() => ({}))
        if (data.error) {
          this.showToast(data.error)
        }
      }
    } catch (err) {
      console.error("Failed to move item:", err)
    }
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
