import { Controller } from "@hotwired/stimulus"

// Intercepts a form submit and PATCHes via fetch(JSON) without navigating.
// Expects to be attached to a <form>.
export default class extends Controller {
    static values = { targetButton: String }

    submit(event) {
        event.preventDefault()
        const form = this.element
        const url = form.action
        const method = (form.method || "post").toUpperCase()
        const fd = new FormData(form)
        const token = document.querySelector("meta[name='csrf-token']")?.getAttribute("content") || ""

        form.setAttribute("aria-busy", "true")
        const checkbox = form.querySelector("input[type='checkbox']")
        const checked = checkbox ? checkbox.checked : null

        fetch(url, {
            method,
            headers: {
                "X-CSRF-Token": token,
                "Accept": "application/json"
            },
            body: fd,
            credentials: "same-origin"
        }).then(async (res) => {
            if (!res.ok) {
                let msg = "Save failed"
                try {
                    const j = await res.json()
                    if (j?.errors?.length) msg = j.errors.join(", ")
                } catch (_) { }
                throw new Error(msg)
            }
            // Toggle the manual rebalance button visibility if provided
            const selector = this.targetButtonValue || "#rebalance_button"
            const btn = document.querySelector(selector)
            if (btn) {
                if (checked) {
                    btn.style.display = "none"
                } else {
                    btn.style.display = ""
                }
            }
            // Briefly show a subtle saved hint
            this.showSavedHint()
        }).catch((e) => {
            this.showSavedHint(e.message || "Error")
        }).finally(() => {
            form.removeAttribute("aria-busy")
        })
    }

    showSavedHint(text = "Saved") {
        const hint = document.createElement("span")
        hint.textContent = text
        hint.style.marginLeft = "8px"
        hint.style.fontSize = "12px"
        hint.style.color = "var(--muted)"
        this.element.parentElement?.appendChild(hint)
        setTimeout(() => hint.remove(), 1600)
    }
}


