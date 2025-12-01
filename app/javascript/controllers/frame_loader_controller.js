import { Controller } from "@hotwired/stimulus"

// Sets a target turbo-frame's content to a loading spinner when a link/button is clicked.
export default class extends Controller {
  static values = { frameId: String, text: String }

  load() {
    const id = this.frameIdValue
    if (!id) return
    const frame = document.getElementById(id)
    if (!frame) return
    const label = this.textValue || "Loading…"
    frame.innerHTML = `<div class="panel"><div class="muted"><span class="spinner"></span>${label}</div></div>`
  }
}


