# Mini RoboInvestor

A lightweight Ruby on Rails app that simulates a robo‑advisor experience:

- Build a portfolio, attach a strategy with target weights and sections
- Import quotes, see performance/analytics, and preview rebalances
- Auto‑invest on deposit with a single toggle

This project is intended for learning and portfolio demonstration only.

## Key features

- Ticker search/import (Alpha Vantage) with preview
- Securities detail with quote refresh and daily backfill
- Portfolios
  - Holdings table with drift indicators against strategy targets
  - Add Contribution (deposit/withdrawal) + optional auto‑rebalance on deposit
  - “Invest / Rebalance” preview and execute
  - Rebalancing history with trades and before/after allocations
  - Performance chart (portfolio value over time)
  - Analytics: CAGR, Max Drawdown, Volatility (annualized), Sharpe
- Robo strategies
  - Target allocations with “section” grouping (e.g., US Equities, Bonds)
  - Strategy Breakdown view: per‑section summary and 90‑day section return
- Drift detection UI with inline suggested trades (non‑executing)
- Demo seeds to run without an API key

## Quick start (60 seconds)

Requirements:

- Ruby 3.3+ recommended
- SQLite (bundled)
- Node is not required (Importmap)

Install and run:

```bash
bin/setup     # bundle install, db:prepare, etc.
bin/rails db:seed
bin/dev       # runs web (Puma) + Tailwind watcher
```

Then open `http://localhost:3000`.

You’ll start with a Demo Strategy, a Demo Portfolio, and seeded prices so pages render immediately.

## Configuration

Environment variables:

- `ALPHA_VANTAGE_API_KEY` (optional): enables live ticker search and import.
  - Without a key, the app shows a friendly banner and still works with seeds.

## Common flows

- Import tickers
  - Go to Securities → “Import from Ticker” (choose mode)
  - “Backfill daily (compact)” for ~100 days; “Refresh quote” updates the latest day
- Create/modify a strategy
  - Add tickers with target weights and optional section names
- Create a portfolio
  - Attach the strategy, add contributions, preview/execute rebalances
  - Toggle “Auto‑invest on deposit” to rebalance automatically on deposits
- Benchmarks
  - On the portfolio Performance chart, toggle SPY/QQQ/BND (ensure those securities are imported/backfilled)
- Breakdown view
  - “Holdings Breakdown” shows per‑section tables and a 90‑day section return

## Data model highlights

- `securities` and `price_histories` (daily OHLC; simulator prices are per‑portfolio)
- `robo_strategies` + `robo_allocations` (includes optional `section`)
- `portfolios`, `portfolio_holdings`, `portfolio_contributions`
- `rebalancing_events` + `trades`

## Seeds (demo data)

`bin/rails db:seed` creates:

- Securities: VOO, VTI, QQQM, BND (with a “today” close so pages render)
- Strategy “Demo Growth” with sections and weights
- Portfolio “Demo Portfolio” with holdings and average costs

## Testing

```bash
bin/rails test
```

System tests use Capybara; you can run them headless or via Selenium.

## Troubleshooting

- “Only a few rows in Price History”
  - “Refresh quote” updates the latest trading day only. Use a daily backfill once to load history.
- Alpha Vantage rate limits
  - You might see a friendly notice or limited results. Try again later or add a premium key.
- Simulated portfolios show “—” in analytics
  - If there are fewer than two daily points, volatility and Sharpe are omitted.

## Roadmap (nice‑to‑have)

- Background jobs (Solid Queue + Recurring) for daily sync and drift checks
- CSV export for holdings and event history
- Deploy recipes (Kamal, Render/Fly/Heroku)
- More presets and multi‑currency awareness
