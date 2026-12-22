import { Controller } from "@hotwired/stimulus"

// Selects a read-only field's whole text on a click, such as an invite link, ready to copy.
export default class extends Controller {
  select() {
    this.element.select()
  }
}
