class PortfoliosController < ApplicationController
  before_action :set_portfolio, only: [ :show, :edit, :update, :destroy ]

  def index
    @portfolios = Portfolio.order(:name)
  end

  def show
  end

  def new
    @portfolio = Portfolio.new
  end

  def edit
  end

  def create
    @portfolio = Portfolio.new(portfolio_params)

    if @portfolio.save
      redirect_to @portfolio, notice: "Portfolio was successfully created."
    else
      render :new, status: :unprocessable_entity
    end
  end

  def update
    if @portfolio.update(portfolio_params)
      redirect_to @portfolio, notice: "Portfolio was successfully updated."
    else
      render :edit, status: :unprocessable_entity
    end
  end

  def destroy
    @portfolio.destroy
    redirect_to portfolios_path, notice: "Portfolio was successfully deleted."
  end

  def rebalance
    @portfolio = Portfolio.find(params[:id])
    service = Portfolios::RebalanceNow.new(@portfolio)
    result = service.call(triggered_by: :manual)
    ts = result[:executed_at].respond_to?(:strftime) ? result[:executed_at].strftime("%Y-%m-%d %H:%M") : result[:executed_at].to_s
    redirect_to @portfolio, notice: "Rebalance created: #{result[:trades_created]} trades at #{ts}."
  rescue => e
    redirect_to @portfolio, alert: e.message
  end

  def rebalance_preview
    @portfolio = Portfolio.find(params[:id])
    service = Portfolios::RebalanceNow.new(@portfolio)
    @result = service.call(preview: true, triggered_by: :manual)
    @trades = @result[:trades]
    render :rebalance_preview
  rescue => e
    redirect_to @portfolio, alert: e.message
  end

  private

  def set_portfolio
    @portfolio = Portfolio.find(params[:id])
  end

  def portfolio_params
    params.require(:portfolio).permit(:name, :description, :base_currency, :robo_strategy_id)
  end
end
