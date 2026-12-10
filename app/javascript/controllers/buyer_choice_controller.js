import { Controller } from "@hotwired/stimulus"

// The "Bought" popover (people/_wish): "Who?" is Me, someone in the space,
// or "Someone else…", which shows a box to type their name. A purchase that
// saved closes the popover (the page morphs in place, which would
// otherwise leave it open over the updated card).
export default class extends Controller {
  static targets = ["choice", "nameField", "name"]

  connect() {
    this.toggleName()
  }

  toggleName() {
    const typing = this.choiceTarget.value === "name"
    this.nameFieldTarget.hidden = !typing
    this.nameTarget.required = typing
    if (typing && this.element.contains(document.activeElement)) this.nameTarget.focus()
  }

  closeOnSuccess(event) {
    if (!event.detail.success) return
    try { this.element.hidePopover() } catch { /* not open, or no popover support */ }
  }
}
