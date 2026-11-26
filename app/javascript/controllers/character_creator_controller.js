import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["nameInput", "rerollName"]

  syncName() {
    if (this.hasNameInputTarget && this.hasRerollNameTarget) {
      this.rerollNameTarget.value = this.nameInputTarget.value
    }
  }
}
