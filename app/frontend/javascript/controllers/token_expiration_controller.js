import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["select", "customField"]

  connect() {
    this.toggle()
  }

  toggle() {
    if (!this.hasSelectTarget || !this.hasCustomFieldTarget) return

    const isCustom = this.selectTarget.value === "custom"
    this.customFieldTarget.classList.toggle("hidden", !isCustom)
  }
}
