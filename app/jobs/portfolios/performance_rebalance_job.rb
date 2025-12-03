module Portfolios
  # Scans portfolios and triggers a rebalance when performance dispersion suggests underperformance.
  # Heuristic (default):
  # - Window: last 90 calendar days
  # - Compute per-security return using global daily closes (or simulator if portfolio uses it)
  # - Compute portfolio weighted return using strategy target weights
  # - If any holding's return < (weighted_return - 10%), trigger a rebalance
  class PerformanceRebalanceJob < ApplicationJob
    queue_as :default

    def perform(window_days: 90, underperf_threshold: 0.10)
      Portfolio.includes(:robo_strategy, :portfolio_holdings).find_each do |portfolio|
        next unless portfolio.robo_strategy
        next if portfolio.portfolio_holdings.empty?
        begin
          if underperformance_detected?(portfolio, window_days: window_days, threshold: underperf_threshold)
            Portfolios::RebalanceNow.new(portfolio).call(triggered_by: :underperformance, preview: false)
          end
        rescue => e
          Rails.logger.warn("[PerformanceRebalanceJob] portfolio=#{portfolio.id} skipped: #{e.class}: #{e.message}")
          next
        end
      end
    end

    private

    def underperformance_detected?(portfolio, window_days:, threshold:)
      use_sim = portfolio.respond_to?(:price_feed) && portfolio.price_feed == "simulator"
      strategy_weights = portfolio.robo_strategy.robo_allocations.pluck(:security_id, :target_weight).to_h

      # Align on a common latest date across holdings to avoid partial day comparisons
      latest_dates = portfolio.portfolio_holdings.map do |h|
        PriceHistory.where(security_id: h.security_id, portfolio_id: (use_sim ? portfolio.id : nil))
                    .maximum(:price_date)
      end.compact
      return false if latest_dates.empty?
      latest_date = latest_dates.min
      start_date = latest_date - window_days

      returns = {}
      portfolio.portfolio_holdings.each do |h|
        sid = h.security_id
        latest_close = PriceHistory.where(security_id: sid, portfolio_id: (use_sim ? portfolio.id : nil), price_date: ..latest_date)
                                   .order(price_date: :desc).limit(1).pluck(:close).first
        prior_close = PriceHistory.where(security_id: sid, portfolio_id: (use_sim ? portfolio.id : nil), price_date: ..start_date)
                                  .order(price_date: :desc).limit(1).pluck(:close).first
        next unless latest_close && prior_close && prior_close.to_d.nonzero?
        returns[sid] = (latest_close.to_d / prior_close.to_d) - 1
      end
      return false if returns.empty?

      # Weighted portfolio return using target weights (fallback to equal weight for missing)
      weights = {}
      total_w = 0.to_d
      returns.each_key do |sid|
        w = strategy_weights[sid]&.to_d
        w = (1.to_d / returns.size) if w.nil? || w <= 0
        weights[sid] = w
        total_w += w
      end
      weights.transform_values! { |w| total_w.positive? ? (w / total_w) : 0.to_d }

      portfolio_return = returns.sum { |sid, r| weights[sid].to_f * r.to_f }
      min_return = returns.values.min

      # Trigger when the worst holding underperforms the weighted portfolio return by more than threshold
      (min_return < (portfolio_return - threshold))
    end
  end
end
