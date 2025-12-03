require "securerandom"

def ensure_security(symbol:, name:, type: "etf", currency: "USD", exchange: "US")
  s = Security.find_or_initialize_by(symbol: symbol)
  s.name = name if s.name.blank?
  s.security_type = type if s.security_type.blank?
  s.currency = currency if s.currency.blank?
  s.exchange = exchange if s.exchange.blank?
  s.is_active = true if s.is_active.nil?
  s.save! if s.changed?
  s
end

def seed_price(security, close:)
  # Seed a single "latest" close if one doesn't exist
  today = Date.current
  ph = security.price_histories.find_or_initialize_by(price_date: today, portfolio_id: nil)
  ph.close ||= BigDecimal(close.to_s)
  ph.open ||= ph.close
  ph.high ||= ph.close
  ph.low  ||= ph.close
  ph.volume ||= 100_000
  ph.save! if ph.changed?
end

def seed_random_series(security, days: 100, start_price: 100.0, daily_vol: 0.02)
  price = BigDecimal(start_price.to_s)
  (days - 1).downto(0) do |i|
    d = Date.current - i
    # Random walk: +/- daily_vol
    drift = BigDecimal(((rand * (daily_vol * 2)) - daily_vol).to_s)
    open = price
    high = open * (1 + (rand * daily_vol))
    low  = open * (1 - (rand * daily_vol))
    close = (open * (1 + drift)).round(4)
    volume = (500_000 + rand(1_000_000))

    ph = security.price_histories.find_or_initialize_by(price_date: d, portfolio_id: nil)
    ph.open = open
    ph.high = [ high, open, close ].max
    ph.low  = [ low, open, close ].min
    ph.close = close
    ph.adjusted_close = nil
    ph.volume = volume
    ph.save! if ph.changed?

    price = close # next day starts from today's close
  end
end

puts "Seeding demo data…"

# 1) Securities
vti = ensure_security(symbol: "VTI", name: "Vanguard Total Stock Market ETF")
voo = ensure_security(symbol: "VOO", name: "Vanguard S&P 500 ETF")
qqqm = ensure_security(symbol: "QQQM", name: "Invesco NASDAQ 100 ETF")
bnd = ensure_security(symbol: "BND", name: "Vanguard Total Bond Market ETF")

# 2) Lightweight price seeds so UI can render without external API
seed_price(vti, close: 336.31)
seed_price(voo, close: 628.41)
seed_price(qqqm, close: 254.90)
seed_price(bnd, close: 72.10)

# 2b) Random test tickers with ~100 days of synthetic history
rnd1 = ensure_security(symbol: "RND1", name: "Random Test Equity 1")
rnd2 = ensure_security(symbol: "RND2", name: "Random Test Equity 2")
seed_random_series(rnd1, days: 100, start_price: 120.0, daily_vol: 0.025)
seed_random_series(rnd2, days: 100, start_price: 80.0, daily_vol: 0.03)

# 3) Strategy with sections
strategy = RoboStrategy.find_or_create_by!(name: "Demo Growth") do |rs|
  rs.description = "Demo strategy used for screenshots and local dev"
  rs.drift_threshold_pct = 0.05
  rs.active = true
end

allocs = [
  [ voo, BigDecimal("0.50"), "US Equities" ],
  [ vti, BigDecimal("0.20"), "All Stock Market" ],
  [ qqqm, BigDecimal("0.30"), "US Tech" ]
]

allocs.each do |sec, weight, section|
  ra = strategy.robo_allocations.find_or_initialize_by(security_id: sec.id)
  ra.target_weight = weight
  if ra.respond_to?(:section)
    ra.section = section
  end
  ra.save! if ra.changed?
end

# 4) Portfolio attached to strategy
portfolio = Portfolio.find_or_create_by!(name: "Demo Portfolio") do |p|
  p.base_currency = "USD"
  p.robo_strategy = strategy
end

# 5) Seed some holdings so value and breakdown render immediately
def set_holding(portfolio, security, qty:, avg_cost:)
  h = portfolio.portfolio_holdings.find_or_initialize_by(security_id: security.id)
  h.quantity = BigDecimal(qty.to_s)
  h.average_cost = BigDecimal(avg_cost.to_s)
  h.save! if h.changed?
end

set_holding(portfolio, voo, qty: 7.5321, avg_cost: 623.12)
set_holding(portfolio, vti, qty: 14.0741, avg_cost: 334.43)
set_holding(portfolio, qqqm, qty: 10.0000, avg_cost: 250.00)
set_holding(portfolio, rnd1, qty: 5.0, avg_cost: 118.00)
set_holding(portfolio, rnd2, qty: 8.0, avg_cost: 78.00)

puts "Seed complete. Created/updated:"
puts "- Securities: #{Security.count}"
puts "- Strategy: #{strategy.name} (allocations: #{strategy.robo_allocations.count})"
puts "- Portfolio: #{portfolio.name} (holdings: #{portfolio.portfolio_holdings.count})"
