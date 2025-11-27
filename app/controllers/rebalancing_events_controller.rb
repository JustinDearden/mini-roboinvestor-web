class RebalancingEventsController < ApplicationController
  before_action :set_portfolio
  before_action :set_event, only: [ :show, :rerun_preview ]

  def index
    @events = @portfolio.rebalancing_events.order(executed_at: :desc).includes(:trades)
  end

  def show
  end

  def rerun_preview
    service = Portfolios::RebalanceNow.new(@portfolio)
    @result = service.call(preview: true, triggered_by: :manual)
    render "portfolios/rebalance_preview"
  rescue => e
    redirect_to portfolio_rebalancing_event_path(@portfolio, @event), alert: e.message
  end

  private

  def set_portfolio
    @portfolio = Portfolio.find(params[:portfolio_id])
  end

  def set_event
    @event = @portfolio.rebalancing_events.find(params[:id])
  end
end
