import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["symbol", "qty", "price", "total", "available", "delta", "hint", "submit"]
  static values = { portfolioId: Number, currency: String }

  connect() {
    this.priceValue = null
    this.availableValue = 0
    this.updateSubmit(false)
  }

  async onSymbolInput() {
    const sym = (this.symbolTarget.value || "").trim().toUpperCase()
    this.resetOutputs()
    if (!sym) return
    try {
      const url = `/securities/price.json?symbol=${encodeURIComponent(sym)}&portfolio_id=${this.portfolioIdValue}`
      const res = await fetch(url, { headers: { "Accept": "application/json" } })
      const data = await res.json()
      if (!res.ok) throw new Error(data?.error || "Lookup failed")
      if (!data.price) {
        this.hintTarget.textContent = "No price found. Import and refresh this ticker first."
        return
      }
      this.priceValue = Number(data.price)
      this.priceTarget.textContent = this.formatCurrency(this.priceValue)
      this.availableValue = Number(data.holdingQty || 0)
      this.availableTarget.textContent = `${this.availableValue}`
      this.hintTarget.textContent = data.date ? `As of ${data.date}` : ""
      this.updateTotal()
    } catch (e) {
      this.hintTarget.textContent = e.message
    }
  }

  onQtyInput() {
    this.updateTotal()
  }

  updateTotal() {
    const q = Number(this.qtyTarget.value || 0)
    if (!this.priceValue || !q || q <= 0) {
      this.totalTarget.textContent = "—"
      this.deltaTarget.textContent = ""
      this.updateSubmit(false)
      return
    }
    const total = q * this.priceValue
    this.totalTarget.textContent = this.formatCurrency(total)
    const remaining = this.availableValue - q
    if (remaining < 0) {
      this.deltaTarget.textContent = `Insufficient shares. You have ${this.availableValue}.`
      this.deltaTarget.style.color = "#b91c1c"
      this.updateSubmit(false)
    } else {
      this.deltaTarget.textContent = `Shares after sale: ${remaining}`
      this.deltaTarget.style.color = "var(--muted)"
      this.updateSubmit(true)
    }
  }

  resetOutputs() {
    this.priceValue = null
    this.availableValue = 0
    this.priceTarget.textContent = "—"
    this.totalTarget.textContent = "—"
    this.availableTarget.textContent = "—"
    this.deltaTarget.textContent = ""
    this.hintTarget.textContent = ""
    this.updateSubmit(false)
  }

  updateSubmit(enabled) {
    this.submitTarget.disabled = !enabled
  }

  formatCurrency(n) {
    try {
      return new Intl.NumberFormat(undefined, { style: "currency", currency: (this.currencyValue || "USD"), maximumFractionDigits: 2 }).format(n)
    } catch {
      return n.toFixed(2)
    }
  }
}


