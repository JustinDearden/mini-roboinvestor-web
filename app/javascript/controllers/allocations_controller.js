import { Controller } from "@hotwired/stimulus"

// Controls dynamic rows for robo strategy allocations and enforces total weight ~ 1.0
export default class extends Controller {
    static targets = ["rows", "template", "total"]

    connect() {
        this.recalc()
    }

    addRow() {
        const html = this.templateTarget.innerHTML
        const unique = Date.now().toString()
        const rowHtml = html.replaceAll("__INDEX__", unique)
        this.rowsTarget.insertAdjacentHTML("beforeend", rowHtml)
        this.recalc()
    }

    removeRow(event) {
        const row = event.target.closest("tr")
        if (!row) return

        // If there is a hidden _destroy input, set it and hide the row; otherwise just remove
        const destroyInput = row.querySelector('input[name*="[ _destroy ]"], input[name*="[_destroy]"]')
        if (destroyInput) {
            destroyInput.value = "1"
            row.style.display = "none"
        } else {
            row.remove()
        }
        this.recalc()
    }

    recalc() {
        const rows = Array.from(this.rowsTarget.querySelectorAll("tr")).filter((tr) => tr.style.display !== "none")
        let sum = 0
        rows.forEach((tr) => {
            const destroyInput = tr.querySelector('input[name*="[_destroy]"]')
            if (destroyInput && destroyInput.value === "1") return
            const weightInput = tr.querySelector('input[name*="[target_weight]"]')
            const val = parseFloat(weightInput?.value || "0")
            if (!isNaN(val)) sum += val
        })

        // Update total display
        if (this.hasTotalTarget) {
            this.totalTarget.textContent = sum.toFixed(3)
            this.totalTarget.style.color = Math.abs(sum - 1.0) < 0.0005 ? "var(--success)" : "var(--accent)"
        }

        // Disable/enable submit
        const form = this.element.closest("form") || this.element
        const submit = form?.querySelector('input[type="submit"], button[type="submit"]')
        if (submit) {
            submit.disabled = !(Math.abs(sum - 1.0) < 0.0005)
            submit.title = submit.disabled ? "Allocations must total 1.0" : ""
        }
    }
}


