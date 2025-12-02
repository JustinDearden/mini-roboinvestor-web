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
end
