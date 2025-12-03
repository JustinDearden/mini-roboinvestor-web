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
  - Set it in your shell:
    ```bash
    export ALPHA_VANTAGE_API_KEY=your_key_here
    bin/dev
    ```
  - Or create a `.env` file (used by tools like direnv/foreman/Docker Compose):
    ```dotenv
    ALPHA_VANTAGE_API_KEY=your_key_here
    ```
    Note: Rails doesn’t load `.env` by default. Use a loader (direnv/foreman) or export the variable in your shell. If you prefer automatic loading inside Rails, add `dotenv-rails` to the Gemfile (not included by default).

## Common flows

- Import tickers
  - Go to Securities → “Import from Ticker”
  - “Refresh quote” updates the latest trading day (free API keys do not support historical backfill)
- Create/modify a strategy
  - Add tickers with target weights and optional section names
- Create a portfolio
  - Attach the strategy, add contributions, preview/execute rebalances
  - Toggle “Auto‑invest on deposit” to rebalance automatically on deposits
- Breakdown view
  - “Holdings Breakdown” shows per‑section tables and a 90‑day section return

## Portfolio page actions (what the buttons do)

- Start Simulation

  - Switches the portfolio to use a simulator price feed and imports synthetic “today” prices for all strategy tickers (configurable in the Simulation panel).
  - Useful when you don’t have an API key or want a quick demo; you can switch back to real prices by importing quotes normally.

- Invest / Rebalance

  - Opens a preview of proposed trades to move the portfolio toward strategy target weights using the latest prices.
  - From the preview you can “Confirm and Execute” to create a `RebalancingEvent` and `Trade` records, updating holdings.
  - Requires a strategy; uses current available cash (contributions minus net spend) to invest.

- Holdings Breakdown

  - Navigates to a dedicated breakdown page grouped by strategy sections.
  - Shows each ticker’s latest price, shares, market value, net return, and 90‑day change; section headers display target weight and a 90‑day section return.

- Rebalancing History

  - Lists all past rebalancing events for this portfolio with timestamp, trigger (manual/deposit/underperformance), before/after values, and trades.
  - From an event, you can re‑run a preview with current prices.

- Auto‑invest on deposit (toggle)
  - When enabled, any Deposit enqueues a background `Portfolios::RebalanceJob` to invest funds automatically.
  - Requires a Solid Queue worker running (see Auto‑invest section below).

## Step‑by‑step flows

### Create a Robo Strategy

1. Go to Robo Strategies → New.
2. Fill in name/description and (optionally) drift threshold (e.g., 0.05 for 5%).
3. In Allocations:
   - Add rows, select a Security (import tickers first if needed).
   - Set Target Weight values that sum to 1.0 (100%).
   - Optionally add a Section label (e.g., “US Equities”, “Bonds”).
4. Save.

### Create a managed portfolio (strategy‑attached)

1. Portfolios → New → choose your Robo Strategy; save.
2. Add a deposit via “Add Contribution”.
3. Click “Invest / Rebalance” to preview and execute trades.
4. Toggle “Auto‑invest on deposit” ON to enqueue rebalances automatically on deposits (requires worker).

### Create a self‑directed portfolio (no strategy)

1. Portfolios → New → leave Robo Strategy blank; save.
2. Use the “Add Holding (Self‑Directed)” panel on the portfolio page:
   - Import the ticker first from Securities → Import (then refresh quote).
   - Enter the ticker and the shares to buy.
   - The form shows:
     - Price per share (latest close)
     - Estimated total for your entered shares
     - Available cash in the account
     - A remaining/need line (turns red if the purchase exceeds available cash)
   - The Buy button is disabled until the purchase is affordable; submitting creates a Trade and updates holdings.
3. View performance and contributions on the portfolio page (no automated rebalancing without a strategy).

### Add new securities

1. Securities → “Import from Ticker”.
2. Submit; open the ticker page to see history (latest trading day).

### Add securities to a Robo Strategy

1. Open the strategy → Edit.
2. In Allocations, click “Add Row”.
3. Pick the Security, set Target Weight and optional Section.
4. Ensure total weights ≈ 1.0; save.

### Update daily prices of securities

- On a Security page, “Refresh quote” updates the latest trading day (adds/updates one row per day).
- Note: Free Alpha Vantage keys are rate‑limited and do not support historical backfill; use seeds or simulated prices for demos.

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

## Auto‑invest (background job)

When the portfolio toggle “Auto‑invest on deposit” is ON, deposits enqueue a background job that executes a rebalance:

- Job: `Portfolios::RebalanceJob` (uses Solid Queue / Active Job)
- Trigger: Creating a Contribution with direction “Deposit” while the toggle is ON
- Effect: Runs the same logic as “Invest / Rebalance” but in the background

Run the worker (choose one):

```bash
# Start a supervisor (background)
bin/rails solid_queue:start
# View logs as it runs:
tail -f log/development.log

# OR start a single worker in the foreground (shows logs inline)
bin/rails runner 'SolidQueue::Worker.new.start'
```

Quick test:

1. Ensure toggle “Auto‑invest on deposit” is ON on your portfolio page.
2. Add a deposit.
3. Watch the worker logs; you should see `Portfolios::RebalanceJob` perform and holdings update.

Manual enqueue (from console):

```ruby
rails c
Portfolios::RebalanceJob.perform_later(Portfolio.first.id, triggered_by: "deposit")
```

### Performance‑based daily rebalance (optional)

You can also rebalance portfolios automatically when a holding significantly underperforms the overall portfolio over a window:

- Job: `Portfolios::PerformanceRebalanceJob`
- Default heuristic:
  - Window: last 90 days
  - Compute per‑holding returns and a target‑weighted portfolio return
  - If the worst holding is >10% below the weighted portfolio return, trigger a rebalance (`triggered_by: :underperformance`)

Run ad‑hoc:

```bash
bin/rails runner 'Portfolios::PerformanceRebalanceJob.perform_now'
```

Schedule (Solid Queue Recurring example):

```yaml
# config/recurring.yml
performance_rebalance_daily:
  class: Portfolios::PerformanceRebalanceJob
  schedule: 'every day at 6:00am'
```

Then start the scheduler:

```bash
bin/rails recurring:start
```

## Troubleshooting

- “Only a few rows in Price History”
  - “Refresh quote” updates the latest trading day only. Use seeds or simulated prices to demo longer history with a free API key.
- Alpha Vantage rate limits
  - You might see a friendly notice or limited results. Try again later or add a premium key.
- Simulated portfolios show “—” in analytics
  - If there are fewer than two daily points, volatility and Sharpe are omitted.

## Roadmap (nice‑to‑have)

- Background jobs (Solid Queue + Recurring) for daily sync and drift checks
- CSV export for holdings and event history
- Deploy recipes (Kamal, Render/Fly/Heroku)
- More presets and multi‑currency awareness
