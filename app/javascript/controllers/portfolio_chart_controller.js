import { Controller } from "@hotwired/stimulus"

// Renders a simple responsive SVG line chart of portfolio value over time.
export default class extends Controller {
    static values = { portfolioId: Number }

    connect() {
        this.element.classList.add("portfolio-chart")
    this.intraday = false
    this.renderControls()
    this.fetchAndRender()
        this._onResize = () => this.render()
        window.addEventListener("resize", this._onResize)
    }

    disconnect() {
        window.removeEventListener("resize", this._onResize)
    }

    async fetchAndRender() {
        try {
            const id = this.portfolioIdValue
      const url = `/portfolios/${id}/performance.json${this.intraday ? "?intraday=1" : ""}`
            const res = await fetch(url, { headers: { "Accept": "application/json" } })
            const data = await res.json()
            if (!res.ok) throw new Error(data?.error || "Failed to load performance data")
            this.points = data.points || []
            this.baseCurrency = data.base_currency || ""
            this.render()
        } catch (e) {
            this.element.innerHTML = `<div class="muted">${e.message}</div>`
        }
    }

  renderControls() {
    const controls = document.createElement("div")
    controls.style.display = "flex"
    controls.style.alignItems = "center"
    controls.style.gap = "12px"
    controls.style.marginBottom = "8px"
    controls.innerHTML = `
      <label style="display:flex; align-items:center; gap:6px; cursor:pointer;">
        <input type="checkbox" data-action="change->portfolio-chart#toggleIntraday">
        <span class="muted" style="font-size:12px">Intraday (simulated)</span>
      </label>
    `
    this.element.appendChild(controls)
  }

  toggleIntraday(e) {
    this.intraday = !!e.target.checked
    this.fetchAndRender()
  }

    render() {
        const points = this.points || []
        const width = this.element.clientWidth || 600
        const height = 240
        // Extra padding to ensure axis labels aren't clipped
        const padding = { top: 24, right: 15, bottom: 30, left: 72 }
        const w = Math.max(200, width)
        const h = height
        if (!points.length) {
            this.element.innerHTML = `<div class="muted">No performance data available.</div>`
            return
        }
        // Scales
        const xs = points.map(p => new Date(p.date))
        const ys = points.map(p => Number(p.total))
        const minX = Math.min(...xs.map(d => d.getTime()))
        const maxX = Math.max(...xs.map(d => d.getTime()))
        const minY = Math.min(...ys)
        const maxY = Math.max(...ys)
        const xScale = t => {
            const pct = (t - minX) / Math.max(1, (maxX - minX))
            return padding.left + pct * (w - padding.left - padding.right)
        }
        const yScale = v => {
            const pct = (v - minY) / Math.max(1e-6, (maxY - minY))
            return h - padding.bottom - pct * (h - padding.top - padding.bottom)
        }
        // Line path
        const path = []
        points.forEach((p, i) => {
            const x = xScale(new Date(p.date).getTime())
            const y = yScale(Number(p.total))
            path.push(`${i === 0 ? "M" : "L"} ${x.toFixed(1)} ${y.toFixed(1)}`)
        })
        // Y ticks (4)
        const ticks = 4
        const yTicks = []
        for (let i = 0; i <= ticks; i++) {
            const v = minY + (i * (maxY - minY)) / ticks
            yTicks.push(v)
        }
        const fmtCurrency = (n) => {
            try {
                return new Intl.NumberFormat(undefined, { style: "currency", currency: this.baseCurrency || "USD", maximumFractionDigits: 0 }).format(n)
            } catch {
                return n.toFixed(0)
            }
        }
        const xTickDates = [xs[0], xs[Math.floor(xs.length / 2)], xs[xs.length - 1]].filter(Boolean)
        const fmtDate = (d) => {
            const dt = new Date(d)
            return `${dt.getFullYear()}-${String(dt.getMonth() + 1).padStart(2, "0")}-${String(dt.getDate()).padStart(2, "0")}`
        }
        // Last value label
        const last = points[points.length - 1]
        const lastX = xScale(new Date(last.date).getTime())
        const lastY = yScale(Number(last.total))
        const lastLabel = fmtCurrency(Number(last.total))
        // If the label would overflow past the right padding, flip it to the left of the point
        const labelWidthEstimate = 80 // rough px width of currency text
        const lastLabelFitsRight = (lastX + 8 + labelWidthEstimate) <= (w - padding.right)
        const lastLabelX = lastLabelFitsRight ? (lastX + 8) : (lastX - 8)
        const lastLabelAnchor = lastLabelFitsRight ? "start" : "end"
        // Build SVG
        this.element.innerHTML = `
      <svg width="${w}" height="${h}" viewBox="0 0 ${w} ${h}" role="img" aria-label="Portfolio performance line chart">
        <defs>
          <linearGradient id="lineGrad" x1="0" x2="0" y1="0" y2="1">
            <stop offset="0%" stop-color="var(--accent)" stop-opacity="0.6" />
            <stop offset="100%" stop-color="var(--accent)" stop-opacity="0.1" />
          </linearGradient>
        </defs>
        <rect x="0" y="0" width="${w}" height="${h}" fill="transparent" />
        ${yTicks.map(v => {
            const y = yScale(v).toFixed(1)
            return `
            <line x1="${padding.left}" y1="${y}" x2="${w - padding.right}" y2="${y}" stroke="var(--border)" stroke-width="1"/>
            <text x="${padding.left - 12}" y="${(Number(y) + 4).toFixed(1)}" text-anchor="end" font-size="12" fill="var(--muted)">${fmtCurrency(v)}</text>
          `
        }).join("")}
        ${xTickDates.map(d => {
            const rawX = xScale(d.getTime())
            // Keep tick lines inside bounds
            const xLine = Math.min(w - padding.right, Math.max(padding.left, rawX)).toFixed(1)
            // Adjust label position/anchor to avoid clipping at edges
            const xLabel = Math.min(w - padding.right - 6, Math.max(padding.left + 6, rawX)).toFixed(1)
            const anchor = rawX > (w - padding.right - 10) ? "end" : (rawX < (padding.left + 10) ? "start" : "middle")
            return `
            <line x1="${xLine}" y1="${h - padding.bottom}" x2="${xLine}" y2="${padding.top}" stroke="var(--border)" stroke-width="1" opacity="0.4"/>
            <text x="${xLabel}" y="${h - padding.bottom + 18}" text-anchor="${anchor}" font-size="11" fill="var(--muted)">${fmtDate(d)}</text>
          `
        }).join("")}
        <path d="${path.join(" ")}" fill="none" stroke="var(--accent)" stroke-width="2.5" />
        <circle cx="${lastX.toFixed(1)}" cy="${lastY.toFixed(1)}" r="3.5" fill="var(--accent)"/>
        <text x="${Math.min(w - padding.right, Math.max(padding.left, lastLabelX)).toFixed(1)}" y="${(lastY - 8).toFixed(1)}" text-anchor="${lastLabelAnchor}" font-size="12" fill="var(--text)">${lastLabel}</text>
      </svg>
    `
    }
}


