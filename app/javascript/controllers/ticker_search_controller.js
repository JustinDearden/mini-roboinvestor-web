import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
    static targets = ["input", "results", "status"]

    connect() {
        this.timeoutId = null
    }

    search() {
        const query = (this.inputTarget.value || "").trim()
        if (this.timeoutId) {
            clearTimeout(this.timeoutId)
        }
        if (query.length === 0) {
            this.resultsTarget.innerHTML = ""
            this.statusTarget.textContent = ""
            return
        }
        this.statusTarget.textContent = "Searching…"
        this.timeoutId = setTimeout(() => {
            this.performSearch(query)
        }, 250)
    }

    async performSearch(query) {
        try {
            const url = `/securities/search.json?query=${encodeURIComponent(query)}`
            const res = await fetch(url, { headers: { "Accept": "application/json" } })
            const data = await res.json()
            if (!res.ok) {
                throw new Error(data?.error || "Search failed")
            }
            this.renderResults(data.results || [])
            this.statusTarget.textContent = data.results?.length ? "" : "No matches."
        } catch (e) {
            this.resultsTarget.innerHTML = ""
            this.statusTarget.textContent = e.message
        }
    }

    renderResults(results) {
        const csrf = document.querySelector("meta[name='csrf-token']")?.getAttribute("content") || ""
        const items = results.map((r) => {
            const subtitleParts = [r.type, r.region].filter(Boolean)
            const subtitle = subtitleParts.join(" • ")
            return `
        <div class="panel" style="margin-top: 8px">
          <div style="display:flex; align-items:center; justify-content:space-between; gap: 12px">
            <div>
              <div style="font-weight: 600">${escapeHtml(r.symbol)} <span class="muted" style="font-weight: 400">(${escapeHtml(r.currency || "")})</span></div>
              <div class="muted">${escapeHtml(r.name || "")}</div>
              ${subtitle ? `<div class="muted" style="font-size: 12px">${escapeHtml(subtitle)}</div>` : ""}
            </div>
            <form method="post" action="/securities/import" data-action="submit->ticker-search#importing">
              <input type="hidden" name="authenticity_token" value="${csrf}">
              <input type="hidden" name="symbol" value="${escapeAttr(r.symbol)}">
              <button type="submit" class="btn btn--primary">Import</button>
            </form>
          </div>
        </div>
      `
        })
        this.resultsTarget.innerHTML = items.join("")
    }

    importing(event) {
        const form = event.target
        const btn = form.querySelector("button[type='submit']")
        if (btn) {
            btn.disabled = true
            btn.innerHTML = `<span class="spinner"></span>Importing…`
        }
    }
}

function escapeHtml(str) {
    return String(str || "")
        .replaceAll("&", "&amp;")
        .replaceAll("<", "&lt;")
        .replaceAll(">", "&gt;")
        .replaceAll('"', "&quot;")
        .replaceAll("'", "&#039;")
}

function escapeAttr(str) {
    return escapeHtml(str).replaceAll('"', "&quot;")
}


