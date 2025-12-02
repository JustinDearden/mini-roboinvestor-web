# frozen_string_literal: true

module Analytics
  class PortfolioMetrics
    # Compute common performance metrics for a portfolio from daily portfolio values.
    # Returns a hash with keys: :cagr, :max_drawdown, :volatility, :sharpe, :days, :start_value, :end_value
    def self.compute_from_series(values_by_date, risk_free_rate_annual: 0.0)
      points = values_by_date.sort.map { |(d, v)| [ d, v.to_d ] }.reject { |(_, v)| v.nil? || v <= 0 }
      return empty unless points.size >= 2

      start_date, start_val = points.first
      end_date, end_val = points.last
      days = (end_date - start_date).to_i
      return empty if days <= 0 || start_val <= 0 || end_val <= 0

      # Daily returns from consecutive values
      returns = []
      peak = points.first.last
      trough = points.first.last
      max_dd = 0.to_d
      points.each_cons(2) do |(_, v1), (_, v2)|
        returns << ((v2 / v1) - 1)
      end
      # Max drawdown
      running_peak = points.first.last
      points.each do |(_, v)|
        running_peak = [ running_peak, v ].max
        drawdown = (v / running_peak) - 1
        max_dd = [ max_dd, drawdown ].min
      end
      # CAGR
      years = days / 365.0
      cagr = (end_val / start_val) ** (1.0 / years) - 1.0
      # Volatility (annualized) — require at least 2 returns for a stable stddev
      vol_annual = nil
      if returns.size >= 2
        mean = returns.sum / returns.size
        variance = returns.map { |r| (r - mean) ** 2 }.sum / (returns.size - 1).to_f
        daily_vol = Math.sqrt([ variance.to_f, 0.0 ].max)
        vol_annual = daily_vol * Math.sqrt(252.0)
      end
      # Sharpe
      sharpe = vol_annual && vol_annual.positive? ? ((cagr - risk_free_rate_annual) / vol_annual) : nil

      {
        cagr: cagr,
        max_drawdown: max_dd.to_f, # negative number
        volatility: vol_annual,
        sharpe: sharpe,
        days: days,
        start_value: start_val.to_f,
        end_value: end_val.to_f
      }
    end

    def self.empty
      { cagr: nil, max_drawdown: nil, volatility: nil, sharpe: nil, days: 0, start_value: nil, end_value: nil }
    end
  end
end
