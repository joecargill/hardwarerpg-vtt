import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["kindInput", "capacityInput"]

  applySuggestion(event) {
    const item = event.detail?.item
    if (!item) return

    if (this.hasCapacityInputTarget && item.capacity != null) {
      this.capacityInputTarget.value = String(item.capacity)
      this.capacityInputTarget.dispatchEvent(new Event("change"))
    }
    if (this.hasKindInputTarget && item.kind) {
      this.kindInputTarget.value = item.kind
    }
  }
}
