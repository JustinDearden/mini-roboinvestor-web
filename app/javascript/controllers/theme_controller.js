import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
    static targets = ["label"]

    connect() {
        const saved = window.localStorage.getItem("theme")
        const prefersLight = window.matchMedia && window.matchMedia("(prefers-color-scheme: light)").matches
        const theme = saved || (prefersLight ? "light" : "dark")
        this.applyTheme(theme)
    }

    toggle() {
        const current = document.documentElement.dataset.theme || "dark"
        const next = current === "light" ? "dark" : "light"
        this.applyTheme(next)
    }

    applyTheme(theme) {
        document.documentElement.dataset.theme = theme
        window.localStorage.setItem("theme", theme)
        this.updateLabel(theme)
    }

    updateLabel(theme) {
        if (this.hasLabelTarget) {
            this.labelTarget.textContent = theme === "light" ? "Dark mode" : "Light mode"
        } else if (this.element instanceof HTMLButtonElement) {
            this.element.textContent = theme === "light" ? "Dark mode" : "Light mode"
        }
    }
}


