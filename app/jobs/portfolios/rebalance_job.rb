module Portfolios
  class RebalanceJob < ApplicationJob
    queue_as :default

    # triggered_by: "deposit", "manual", "drift", "underperformance"
    def perform(portfolio_id, triggered_by: "deposit")
      portfolio = Portfolio.find_by(id: portfolio_id)
      return unless portfolio
      Portfolios::RebalanceNow.new(portfolio).call(triggered_by: triggered_by.to_sym, preview: false)
    end
  end
end
