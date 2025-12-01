class PortfolioContributionsController < ApplicationController
  def create
    portfolio = Portfolio.find(params[:portfolio_id])
    raw_amount = params[:amount].to_s
    amount = BigDecimal(raw_amount) rescue nil
    if amount.nil?
      redirect_to portfolio, alert: "Enter a valid amount."
      return
    end
    direction = params[:direction].to_s == "withdrawal" ? :withdrawal : :deposit
    signed_amount = direction == :withdrawal ? -amount.abs : amount.abs
    contributed_at = params[:contributed_at].presence || Time.zone.now
    note = nil

    contribution = portfolio.portfolio_contributions.build(
      amount: signed_amount,
      contributed_at: contributed_at,
      note: note
    )
    if contribution.save
      # Auto‑rebalance only when enabled and this was a deposit
      if direction == :deposit && portfolio.respond_to?(:auto_rebalance_on_deposit) && portfolio.auto_rebalance_on_deposit
        begin
          service = Portfolios::RebalanceNow.new(portfolio)
          result = service.call(
            triggered_by: :deposit,
            executed_at: Time.current,
            preview: false
          )
          ts = result[:executed_at].respond_to?(:strftime) ? result[:executed_at].strftime("%Y-%m-%d %H:%M") : result[:executed_at].to_s
          redirect_to portfolio, notice: "Deposit recorded. Rebalance created: #{result[:trades_created]} trades at #{ts}."
        rescue => e
          # Contribution stands even if rebalance fails (no strategy, no prices, etc.)
          redirect_to portfolio, notice: "Deposit recorded. No auto‑rebalance: #{e.message}"
        end
      else
        redirect_to portfolio, notice: "#{direction == :deposit ? "Deposit" : "Withdrawal"} recorded."
      end
    else
      redirect_to portfolio, alert: contribution.errors.full_messages.to_sentence
    end
  end

  def destroy
    portfolio = Portfolio.find(params[:portfolio_id])
    contribution = portfolio.portfolio_contributions.find(params[:id])
    contribution.destroy
    redirect_to portfolio, notice: "Contribution removed."
  end
end
