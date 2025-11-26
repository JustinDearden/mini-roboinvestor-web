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
      redirect_to portfolio, notice: "#{direction == :deposit ? "Deposit" : "Withdrawal"} recorded."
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


