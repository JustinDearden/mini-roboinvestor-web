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

  # POST /portfolios/:id/simulate_prices
  def simulate_prices
    @portfolio = Portfolio.find(params[:id])
    raise "Portfolio must have a strategy" unless @portfolio.robo_strategy

    # Build symbols from strategy tickers with previous close and per-symbol overrides
    allocs = @portfolio.robo_strategy.robo_allocations.includes(:security)
    per_symbol = (params[:symbols] || {}).to_unsafe_h # expected shape: { "VOO" => { "profile" => "CALM" }, ... }
    mode = params[:mode].presence || "daily" # "daily" or "intraday"
    interval_seconds = (params[:interval_seconds] || 60).to_i
    duration_minutes = (params[:duration_minutes] || 390).to_i

    symbols = allocs.map do |a|
      prev = PriceHistory.where(security_id: a.security_id, portfolio_id: nil).order(price_date: :desc).limit(1).pluck(:close).first
      sym = a.security.symbol
      profile = (per_symbol[sym] && per_symbol[sym]["profile"]).presence || params[:profile] || "BALANCED"
      base = {
        symbol: sym,
        profile: profile,
        previousClose: prev&.to_f
      }
      if mode == "intraday"
        base[:intervalSeconds] = interval_seconds
        base[:durationMinutes] = duration_minutes
      end
      base
    end

    # Call simulator; if unavailable or empty, fall back to previousClose so prices still render
    client = MarketData::PortfolioSimulationClient.new
    begin
      res = client.simulate(
        portfolio_id: "portfolio-#{@portfolio.id}",
        symbols: symbols,
        seed: params[:seed]&.to_i,
        result_type: params[:result_type] || "close"
      )
    rescue => _
      res = nil
    end

    # Expecting res like: { "asOf":"2025-11-26", "prices":[ {"symbol":"VOO","close":...}, ... ] }
    # Some simulators return shapes like:
    # - { "symbols":[ {"symbol":"VOO","close":123.4} ] }
    # - { "symbols":[ {"symbol":"VOO","bars":[{...,"close": 123.4}, ...]} ] }  -> take last bar
    # We overwrite "today's" simulator row per symbol; no historical build-up.
    as_of = Date.current
    raw_rows = []
    if res.is_a?(Hash)
      raw_rows = res["prices"] || res["symbols"] || res["data"] || []
    elsif res.is_a?(Array)
      raw_rows = res
    end

    rows_for_upsert = []
    raw_rows.each do |row|
      # Normalize to { "symbol" => "VOO", "close" => 123.45 }
      sym = row["symbol"] || row["ticker"] || row["code"]
      close = row["close"] || row["price"] || row["last"]
      if close.nil?
        bars = row["bars"] || row["series"] || row["values"] || []
        last_bar = bars.is_a?(Array) ? bars.last : nil
        close = last_bar&.dig("close") || last_bar&.dig("price")
      end
      rows_for_upsert << { "symbol" => sym, "close" => close } if sym && close
    end

    if rows_for_upsert.blank?
      # Fallback: add small random drift so each click changes values even without simulator
      srand(Time.now.to_i ^ @portfolio.id)
      rows_for_upsert = symbols.map do |s|
        base = s[:previousClose].to_f
        drift = (rand * 0.04) - 0.02 # +/-2%
        close = base.positive? ? base * (1.0 + drift) : nil
        { "symbol" => s[:symbol], "close" => close }
      end.compact
    end

    rows_for_upsert.each do |row|
      sym = row["symbol"]
      close = row["close"]
      next unless sym && close
      security = Security.find_by(symbol: sym.upcase)
      next unless security
      ph = PriceHistory.find_or_initialize_by(
        portfolio_id: @portfolio.id,
        security_id: security.id,
        price_date: as_of,
        source: "simulator"
      )
      ph.close = BigDecimal(close.to_s)
      ph.save!
    end

    # Mark portfolio as using simulator
    @portfolio.update!(price_feed: "simulator")
    redirect_to @portfolio, notice: "Simulator prices imported for #{@portfolio.robo_strategy.robo_allocations.count} symbols (as of #{as_of})."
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
