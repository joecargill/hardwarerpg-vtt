// Applies transport autocomplete suggestions to container capacity and kind fields.
// Listens for: catalog-autocomplete:select -> applySuggestion
import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["kindInput", "capacityInput"]

  applySuggestion(event) {
    const item = event.detail?.item
    if (!item) return

    if (this.hasCapacityInputTarget && item.capacity != null) {
      this.capacityInputTarget.value = String(item.capacity)
      // Notify the capacity stepper so its -/+ disabled bounds re-sync.
      this.capacityInputTarget.dispatchEvent(new Event("change"))
    }
    if (this.hasKindInputTarget && item.kind) {
      this.kindInputTarget.value = item.kind
    }
  }
}
