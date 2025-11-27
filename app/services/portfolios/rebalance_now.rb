require "bigdecimal/util"
module Portfolios
  class RebalanceNow
    MIN_PRICE = BigDecimal("0.0000001")
    EPSILON = BigDecimal("0.0005")

    def initialize(portfolio)
      @portfolio = portfolio
    end

    # triggered_by: :manual, :deposit, :drift, :underperformance
    def call(triggered_by: :manual, executed_at: Time.current)
      raise "Portfolio must be managed by a strategy to rebalance" unless @portfolio.robo_strategy

      # 1) Compute available cash = contributions - net spend of past trades
      cash_in = @portfolio.portfolio_contributions.sum(:amount).to_d
      net_spend = @portfolio.trades.sum(Arel.sql("CASE WHEN trade_type = 'buy' THEN quantity*price ELSE -quantity*price END")).to_d
      available_cash = cash_in - net_spend
      raise "No available cash to invest" if available_cash <= 0 && @portfolio.portfolio_holdings.none?

      # Current holdings market value
      current_values = current_market_values_by_security
      current_total = current_values.values.sum
      # Allow withdrawals to reduce target portfolio size (and trigger sells).
      total_after = current_total + available_cash
      total_after = 0.to_d if total_after.negative?

      # 2) Target market values from strategy weights
      targets = {}
      @portfolio.robo_strategy.robo_allocations.includes(:security).each do |alloc|
        targets[alloc.security_id] = (alloc.target_weight.to_d * total_after)
      end

      # 3) Deltas (target - current) to derive buys/sells
      deltas = {}
      targets.each do |security_id, target_value|
        current_value = current_values[security_id] || 0.to_d
        deltas[security_id] = target_value - current_value
      end

      # 4) Convert deltas to trades using latest prices
      trades = []
      deltas.each do |security_id, delta_value|
        price = latest_price_for(security_id)
        next if price.nil? || price < MIN_PRICE
        qty = (delta_value / price)
        next if qty.abs < EPSILON
        if qty > 0
          trades << { security_id: security_id, trade_type: "buy", quantity: qty.to_d, price: price }
        else
          trades << { security_id: security_id, trade_type: "sell", quantity: (-qty).to_d, price: price }
        end
      end

      # If no trades resulted (e.g., no prices), abort
      raise "No trades to execute (missing prices or already on target)" if trades.empty?

      # 5) Persist rebalancing event and apply trades to holdings
      ActiveRecord::Base.transaction do
        event = @portfolio.rebalancing_events.create!(
          robo_strategy: @portfolio.robo_strategy,
          triggered_by: triggered_by,
          notes: "Auto-generated rebalancing",
          executed_at: executed_at
        )

        trades.each do |t|
          trade = event.trades.create!(
            portfolio: @portfolio,
            security_id: t[:security_id],
            trade_type: t[:trade_type],
            quantity: t[:quantity],
            price: t[:price],
            executed_at: executed_at
          )
          apply_trade_to_holding(trade)
        end

        return { executed_at: executed_at, trades_created: trades.size }
      end
    end

    private

    def current_market_values_by_security
      values = {}
      @portfolio.portfolio_holdings.includes(:security).find_each do |holding|
        price = latest_price_for(holding.security_id)
        next if price.nil?
        values[holding.security_id] = (holding.quantity.to_d * price)
      end
      values
    end

    def latest_price_for(security_id)
      PriceHistory.where(security_id: security_id).order(price_date: :desc).limit(1).pluck(:close).first&.to_d
    end

    def apply_trade_to_holding(trade)
      holding = @portfolio.portfolio_holdings.find_or_initialize_by(security_id: trade.security_id)
      if trade.trade_type == "buy"
        old_qty = holding.quantity.to_d
        old_cost = holding.average_cost.to_d
        new_qty = old_qty + trade.quantity.to_d
        new_avg = if new_qty > 0
          ((old_qty * old_cost) + (trade.quantity.to_d * trade.price.to_d)) / new_qty
        else
          nil
        end
        holding.quantity = new_qty
        holding.average_cost = new_avg
        holding.save!
      else # sell
        holding.quantity = [ holding.quantity.to_d - trade.quantity.to_d, 0 ].max
        holding.average_cost = nil if holding.quantity.to_d.zero?
        holding.save!
      end
    end
  end
end
