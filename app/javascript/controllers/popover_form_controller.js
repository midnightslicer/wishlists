import { Controller } from "@hotwired/stimulus"

// A form in a popover (the tracking box on Shopping): one that saved closes
// it, since the page morphs in place and would otherwise leave it open over
// the updated card.
export default class extends Controller {
  closeOnSuccess(event) {
    if (!event.detail.success) return
    try { this.element.hidePopover() } catch { /* not open, or no popover support */ }
  }
}
