import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
    static targets = ["symbol", "qty", "price", "total", "hint", "cash", "delta", "submit"]
    static values = { availableCash: Number, currency: String }

    connect() {
        this.priceValue = null
        // Initialize available cash display
        if (this.hasCashTarget) {
            this.cashTarget.textContent = this.formatCurrency(this.availableCashValue || 0)
        }
        this.updateSubmit(false)
    }

    async onSymbolInput() {
        const sym = (this.symbolTarget.value || "").trim().toUpperCase()
        this.clearOutputs()
        if (!sym) return
        try {
            const res = await fetch(`/securities/price.json?symbol=${encodeURIComponent(sym)}`, { headers: { "Accept": "application/json" } })
            const data = await res.json()
            if (!res.ok) throw new Error(data?.error || "Lookup failed")
            if (!data.price) {
                this.hintTarget.textContent = "No price found. Import this ticker first."
                this.priceTarget.textContent = "—"
                this.updateSubmit(false)
                return
            }
            this.priceValue = Number(data.price)
            this.priceTarget.textContent = this.formatCurrency(this.priceValue)
            this.hintTarget.textContent = data.date ? `As of ${data.date}` : ""
            this.updateTotal()
        } catch (e) {
            this.hintTarget.textContent = e.message
            this.priceTarget.textContent = "—"
            this.updateSubmit(false)
        }
    }

    onQtyInput() {
        this.updateTotal()
    }

    updateTotal() {
        const q = Number(this.qtyTarget.value || 0)
        if (!this.priceValue || !q || q <= 0) {
            this.totalTarget.textContent = "—"
            if (this.hasDeltaTarget) this.deltaTarget.textContent = ""
            this.updateSubmit(false)
            return
        }
        const total = this.priceValue * q
        this.totalTarget.textContent = this.formatCurrency(total)
        const cash = Number(this.availableCashValue || 0)
        const diff = cash - total
        if (this.hasDeltaTarget) {
            if (diff >= 0) {
                this.deltaTarget.textContent = `Remaining after purchase: ${this.formatCurrency(diff)}`
                this.deltaTarget.style.color = "var(--muted)"
                this.updateSubmit(true)
            } else {
                this.deltaTarget.textContent = `Need ${this.formatCurrency(Math.abs(diff))} more to buy`
                this.deltaTarget.style.color = "#b91c1c"
                this.updateSubmit(false)
            }
        } else {
            this.updateSubmit(diff >= 0)
        }
    }

    clearOutputs() {
        this.priceValue = null
        this.priceTarget.textContent = "—"
        this.totalTarget.textContent = "—"
        this.hintTarget.textContent = ""
        if (this.hasDeltaTarget) this.deltaTarget.textContent = ""
        this.updateSubmit(false)
    }

    formatCurrency(n) {
        try {
            return new Intl.NumberFormat(undefined, { style: "currency", currency: (this.currencyValue || "USD"), maximumFractionDigits: 2 }).format(n)
        } catch {
            return n.toFixed(2)
        }
    }

    updateSubmit(enabled) {
        if (this.hasSubmitTarget) {
            this.submitTarget.disabled = !enabled
        }
    }
}
