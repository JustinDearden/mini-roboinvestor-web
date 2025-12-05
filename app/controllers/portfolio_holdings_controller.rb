class PortfolioHoldingsController < ApplicationController
  def create
    portfolio = Portfolio.find(params[:portfolio_id])
    symbol = params[:symbol].to_s.strip.upcase
    if symbol.blank?
      redirect_to portfolio, alert: "Enter a ticker symbol."
      return
    end
    security = Security.find_by(symbol: symbol)
    unless security
      redirect_to securities_path(symbol: symbol), alert: "Import #{symbol} first, then add it to the portfolio."
      return
    end
    # Desired quantity from user
    qty = BigDecimal(params[:quantity].to_s) rescue nil
    if qty.nil? || qty <= 0
      redirect_to portfolio, alert: "Enter a valid share quantity to buy."
      return
    end
    # Compute available cash
    net_spend_sql = Arel.sql("CASE WHEN trade_type = 'buy' THEN quantity*price ELSE -quantity*price END")
    total_contrib = portfolio.portfolio_contributions.sum(:amount).to_d
    net_spend = portfolio.trades.sum(net_spend_sql).to_d
    cash_balance = total_contrib - net_spend
    if cash_balance <= 0
      redirect_to portfolio, alert: "No available cash to invest. Add a deposit first."
      return
    end
    price = PriceHistory.where(security_id: security.id, portfolio_id: nil).order(price_date: :desc).limit(1).pluck(:close).first&.to_d
    unless price && price > 0
      redirect_to security_path(security), alert: "No price found for #{symbol}. Refresh quote, then try again."
      return
    end
    total_cost = (qty * price)
    if total_cost > cash_balance
      need = total_cost - cash_balance
      redirect_to portfolio, alert: "Not enough cash to buy #{qty.to_s("F")} #{symbol}. Need #{ActionController::Base.helpers.number_to_currency(need, unit: portfolio.base_currency)}, available #{ActionController::Base.helpers.number_to_currency(cash_balance, unit: portfolio.base_currency)}."
      return
    end
    executed_at = Time.current
    # Create a minimal event to record the manual buy so cash math stays consistent
    event = portfolio.rebalancing_events.create!(
      robo_strategy: nil,
      triggered_by: :manual,
      notes: "Self-directed buy via Add Holding",
      executed_at: executed_at
    )
    trade = event.trades.create!(
      portfolio: portfolio,
      security: security,
      trade_type: "buy",
      quantity: qty,
      price: price,
      executed_at: executed_at
    )
    # Apply to holding (average cost)
    holding = portfolio.portfolio_holdings.find_or_initialize_by(security_id: security.id)
    old_qty = holding.quantity.to_d
    old_cost = holding.average_cost.to_d
    new_qty = old_qty + qty
    new_avg = if new_qty > 0
      ((old_qty * old_cost) + (qty * price)) / new_qty
    else
      nil
    end
    holding.quantity = new_qty
    holding.average_cost = new_avg
    if holding.save
      redirect_to portfolio, notice: "Bought #{qty.to_s("F")} #{symbol} at #{price.to_s("F")} (total #{ActionController::Base.helpers.number_to_currency(total_cost, unit: portfolio.base_currency)})."
    else
      redirect_to portfolio, alert: holding.errors.full_messages.to_sentence
    end
  end

  def sell
    portfolio = Portfolio.find(params[:portfolio_id])
    symbol = params[:symbol].to_s.strip.upcase
    if symbol.blank?
      redirect_to portfolio, alert: "Enter a ticker symbol."
      return
    end
    security = Security.find_by(symbol: symbol)
    unless security
      redirect_to portfolio, alert: "Ticker #{symbol} is not held in this portfolio."
      return
    end
    qty = BigDecimal(params[:quantity].to_s) rescue nil
    if qty.nil? || qty <= 0
      redirect_to portfolio, alert: "Enter a valid share quantity to sell."
      return
    end
    holding = portfolio.portfolio_holdings.find_by(security_id: security.id)
    if holding.nil? || holding.quantity.to_d <= 0
      redirect_to portfolio, alert: "No shares of #{symbol} to sell."
      return
    end
    if qty > holding.quantity.to_d
      redirect_to portfolio, alert: "You only have #{holding.quantity.to_s("F")} shares of #{symbol}."
      return
    end
    price = PriceHistory.where(security_id: security.id, portfolio_id: nil).order(price_date: :desc).limit(1).pluck(:close).first&.to_d
    unless price && price > 0
      redirect_to security_path(security), alert: "No price found for #{symbol}. Refresh quote, then try again."
      return
    end
    executed_at = Time.current
    event = portfolio.rebalancing_events.create!(
      robo_strategy: nil,
      triggered_by: :manual,
      notes: "Self-directed sell via Sell Holding",
      executed_at: executed_at
    )
    event.trades.create!(
      portfolio: portfolio,
      security: security,
      trade_type: "sell",
      quantity: qty,
      price: price,
      executed_at: executed_at
    )
    # Apply to holding
    new_qty = [ holding.quantity.to_d - qty, 0 ].max
    if new_qty.zero?
      holding.destroy!
    else
      holding.quantity = new_qty
      holding.average_cost = nil if holding.quantity.to_d.zero?
      holding.save!
    end
    redirect_to portfolio, notice: "Sold #{qty.to_s("F")} #{symbol} at #{price.to_s("F")}."
  end

  def destroy
    portfolio = Portfolio.find(params[:portfolio_id])
    holding = portfolio.portfolio_holdings.find(params[:id])
    holding.destroy
    redirect_to portfolio, notice: "Removed holding."
  end
end
