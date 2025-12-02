module ApplicationHelper
  # Returns [pct_float, latest, prior] where pct_float is e.g., 0.123 for +12.3%
  def percent_change_for_security(security_id, days: 90)
    scope = PriceHistory.where(security_id: security_id, portfolio_id: nil).where.not(close: nil)
    latest_row = scope.order(price_date: :desc).limit(1).pluck(:price_date, :close).first
    return [ nil, nil, nil ] unless latest_row
    latest_date, latest_close = latest_row
    prior_date = latest_date - days
    prior_close = scope.where("price_date <= ?", prior_date).order(price_date: :desc).limit(1).pluck(:close).first
    prior_close ||= scope.order(:price_date).limit(1).pluck(:close).first
    return [ nil, latest_close, prior_close ] if latest_close.nil? || prior_close.nil? || prior_close.to_d.zero?
    pct = (latest_close.to_d - prior_close.to_d) / prior_close.to_d
    [ pct.to_f, latest_close, prior_close ]
  end

  # Latest price for a security with portfolio-aware simulator preference.
  def latest_price_for_portfolio_security(portfolio, security_id)
    if portfolio.respond_to?(:price_feed) && portfolio.price_feed == "simulator"
      PriceHistory.where(security_id: security_id, portfolio_id: portfolio.id)
                  .order(updated_at: :desc).limit(1).pluck(:close).first&.to_d
    else
      PriceHistory.where(security_id: security_id, portfolio_id: nil)
                  .order(price_date: :desc).limit(1).pluck(:close).first&.to_d
    end
  end

  def alpha_vantage_missing?
    ENV["ALPHA_VANTAGE_API_KEY"].to_s.strip == ""
  end

  # Build a daily portfolio value series as { Date => BigDecimal } for the last N days
  def portfolio_daily_values(portfolio, days_back: 365)
    holding_pairs = portfolio.portfolio_holdings.pluck(:security_id, :quantity)
    return {} if holding_pairs.empty?
    quantities_by_security = holding_pairs.to_h.transform_values { |q| q.to_d }
    use_sim = portfolio.respond_to?(:price_feed) && portfolio.price_feed == "simulator"
    from_date = days_back.days.ago.to_date
    scope = PriceHistory.where(security_id: quantities_by_security.keys)
    scope = scope.where(portfolio_id: (use_sim ? portfolio.id : nil))
    scope = scope.where("price_date >= ?", from_date).where.not(close: nil)
    rows = scope.order(:price_date).pluck(:security_id, :price_date, :close)
    by_date_total = Hash.new(0.to_d)
    rows.each do |sid, d, close|
      qty = quantities_by_security[sid]
      next unless qty && close
      by_date_total[d] += qty * close.to_d
    end
    # Add constant current cash for approximation
    net_spend_sql = Arel.sql("CASE WHEN trade_type = 'buy' THEN quantity*price ELSE -quantity*price END")
    total_contrib = portfolio.portfolio_contributions.sum(:amount).to_d
    net_spend = portfolio.trades.sum(net_spend_sql).to_d
    cash_balance = total_contrib - net_spend
    by_date_total.transform_values { |v| v + cash_balance }
  end

  # Section weighted return over a window: sum(weight * return) using latest and prior price
  def section_weighted_return(portfolio, section_name, days: 90)
    strategy = portfolio.robo_strategy
    return nil unless strategy
    allocs = strategy.robo_allocations.includes(:security)
    allocs = allocs.select { |a| (a.respond_to?(:section) ? (a.section.presence || "Uncategorized") : "Uncategorized") == section_name }
    return nil if allocs.empty?
    # Find common latest date across symbols
    latest_dates = allocs.map do |a|
      PriceHistory.where(security_id: a.security_id, portfolio_id: nil).maximum(:price_date)
    end.compact
    return nil if latest_dates.empty?
    latest_date = latest_dates.min
    start_date = latest_date - days
    weighted = 0.0
    total_weight = 0.0
    allocs.each do |a|
      latest_close = PriceHistory.where(security_id: a.security_id, portfolio_id: nil, price_date: ..latest_date)
                                 .order(price_date: :desc).limit(1).pluck(:close).first
      prior_close = PriceHistory.where(security_id: a.security_id, portfolio_id: nil, price_date: ..start_date)
                                .order(price_date: :desc).limit(1).pluck(:close).first
      next unless latest_close && prior_close && prior_close.to_d.nonzero?
      r = (latest_close.to_d / prior_close.to_d) - 1
      w = a.target_weight.to_f
      weighted += w * r.to_f
      total_weight += w
    end
    return nil if total_weight <= 0
    weighted
  end
end
