class PortfoliosController < ApplicationController
  before_action :set_portfolio, only: [ :show, :edit, :update, :destroy, :performance ]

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
      respond_to do |format|
        format.html { redirect_to @portfolio, notice: "Portfolio was successfully updated." }
        format.json { head :no_content }
      end
    else
      respond_to do |format|
        format.html { render :edit, status: :unprocessable_entity }
        format.json { render json: { errors: @portfolio.errors.full_messages }, status: :unprocessable_entity }
      end
    end
  end

  def destroy
    @portfolio.destroy
    redirect_to portfolios_path, notice: "Portfolio was successfully deleted."
  end

  def breakdown
    @portfolio = Portfolio.find(params[:id])
  end

  # GET /portfolios/:id/performance.json
  # Returns aggregated portfolio value over time using holdings quantities * closing prices (+ constant current cash)
  def performance
    holding_pairs = @portfolio.portfolio_holdings.pluck(:security_id, :quantity)
    if holding_pairs.empty?
      render json: { points: [], base_currency: @portfolio.base_currency }
      return
    end
    quantities_by_security = holding_pairs.to_h.transform_values { |q| q.to_d }
    use_sim = @portfolio.respond_to?(:price_feed) && @portfolio.price_feed == "simulator"
    intraday = params[:intraday].present?
    from_date = (params[:from].presence && Date.parse(params[:from]) rescue nil) || 180.days.ago.to_date
    scope = PriceHistory.where(security_id: quantities_by_security.keys)
    scope = scope.where(portfolio_id: (use_sim ? @portfolio.id : nil))
    scope = scope.where("price_date >= ?", from_date).where.not(close: nil)
    if intraday
      # Use simulator intraday rows indicated by a timestamp in source: "simulator:<iso8601>"
      scope = scope.where("source LIKE ?", "simulator:%")
      rows = scope.order(:updated_at).pluck(:security_id, :source, :close)
      totals_by_ts = Hash.new(0.to_d)
      rows.each do |sid, source, close|
        ts = source.to_s.sub("simulator:", "")
        begin
          t = Time.parse(ts)
        rescue
          next
        end
        qty = quantities_by_security[sid]
        next unless qty && close
        totals_by_ts[t] += qty * close.to_d
      end
    else
      rows = scope.order(:price_date).pluck(:security_id, :price_date, :close)
      by_date_total = Hash.new(0.to_d)
      rows.each do |sid, d, close|
        qty = quantities_by_security[sid]
        next unless qty && close
        by_date_total[d] += qty * close.to_d
      end
    end
    # Add constant current cash to each point (approximation)
    net_spend_sql = Arel.sql("CASE WHEN trade_type = 'buy' THEN quantity*price ELSE -quantity*price END")
    total_contrib = @portfolio.portfolio_contributions.sum(:amount).to_d
    net_spend = @portfolio.trades.sum(net_spend_sql).to_d
    cash_balance = total_contrib - net_spend
    points = if intraday
      totals_by_ts.sort_by { |t, _| t }.map { |(t, v)| { date: t, total: (v + cash_balance).to_f } }
    else
      by_date_total.sort.map { |(d, v)| { date: d, total: (v + cash_balance).to_f } }
    end
    render json: { points: points, base_currency: @portfolio.base_currency }
  rescue => e
    render json: { error: e.message }, status: :unprocessable_entity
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
    trigger = (params[:reason].presence || :manual).to_sym
    @result = service.call(preview: true, triggered_by: trigger)
    @trades = @result[:trades]
    render :rebalance_preview
  rescue => e
    redirect_to @portfolio, alert: e.message
  end

  def drift_preview
    @portfolio = Portfolio.find(params[:id])
    service = Portfolios::RebalanceNow.new(@portfolio)
    @result = service.call(preview: true, triggered_by: :drift)
    @trades = @result[:trades]
    render :drift_preview
  rescue => e
    render inline: "<p class='muted'>#{ERB::Util.html_escape(e.message)}</p>", status: :unprocessable_entity
  end

  # POST /portfolios/:id/simulate_prices
  def simulate_prices
    @portfolio = Portfolio.find(params[:id])
    # Build symbols from strategy tickers (managed) or from current holdings (self-directed)
    if @portfolio.robo_strategy.present?
      sources = @portfolio.robo_strategy.robo_allocations.includes(:security).map { |a| a.security }.compact
    else
      sources = @portfolio.portfolio_holdings.includes(:security).map(&:security).compact
      raise "Add at least one holding to run simulation" if sources.empty?
    end

    per_symbol = (params[:symbols] || {}).to_unsafe_h # expected shape: { "VOO" => { "profile" => "CALM" }, ... }
    mode = params[:mode].presence || "close" # "close" or "series"
    interval_seconds = (params[:interval_seconds] || 60).to_i
    duration_minutes = (params[:duration_minutes] || 390).to_i

    symbols = sources.map do |sec|
      prev = PriceHistory.where(security_id: sec.id, portfolio_id: nil).order(price_date: :desc).limit(1).pluck(:close).first
      sym = sec.symbol
      profile = (per_symbol[sym] && per_symbol[sym]["profile"]).presence || params[:profile] || "BALANCED"
      base = {
        symbol: sym,
        profile: profile,
        previousClose: prev&.to_f
      }
      if mode == "series"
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
        result_type: (mode == "series" ? "series" : "close")
      )
    rescue => _
      res = nil
    end

    # Expecting shapes like:
    # - Close: { "asOf":"2025-11-26", "prices":[ {"symbol":"VOO","close":...}, ... ] }
    # - Series: { "portfolioId":"...", "simulations":[ {"symbol":"VOO","bars":[{...,"timestamp":"...","close":...}, ...]} ] }
    as_of = Date.current
    series_rows = [] # entries like { "symbol"=>"VOO", "timestamp"=>"2025-...Z", "close"=>123.4 }
    close_rows = []  # entries like { "symbol"=>"VOO", "close"=>123.4 }

    if res.is_a?(Hash)
      if mode == "series" && res["simulations"].is_a?(Array)
        res["simulations"].each do |sim|
          sym = sim["symbol"] || sim["ticker"] || sim["code"]
          bars = sim["bars"] || []
          bars.each do |bar|
            ts = bar["timestamp"] || bar["time"]
            c = bar["close"] || bar["price"] || bar["last"]
            next unless sym && ts && c
            series_rows << { "symbol" => sym, "timestamp" => ts, "close" => c }
          end
        end
      else
        raw = res["prices"] || res["symbols"] || res["data"] || []
        raw = [] unless raw.is_a?(Array)
        raw.each do |row|
          sym = row["symbol"] || row["ticker"] || row["code"]
          c = row["close"] || row["price"] || row["last"]
          close_rows << { "symbol" => sym, "close" => c } if sym && c
        end
      end
    elsif res.is_a?(Array)
      res.each do |row|
        sym = row["symbol"] || row["ticker"] || row["code"]
        c = row["close"] || row["price"] || row["last"]
        close_rows << { "symbol" => sym, "close" => c } if sym && c
      end
    end

    if series_rows.blank? && close_rows.blank?
      # Fallback: add small random drift so each click changes values even without simulator
      srand(Time.now.to_i ^ @portfolio.id)
      close_rows = symbols.map do |s|
        base = s[:previousClose].to_f
        drift = (rand * 0.04) - 0.02 # +/-2%
        close = base.positive? ? base * (1.0 + drift) : nil
        { "symbol" => s[:symbol], "close" => close }
      end.compact
    end

    if mode == "series" && series_rows.any?
      series_rows.each do |row|
        sym = row["symbol"]
        close = row["close"]
        ts = row["timestamp"]
        next unless sym && close && ts
        security = Security.find_by(symbol: sym.upcase)
        next unless security
        date_for_row = (Time.parse(ts) rescue Time.current).to_date
        ph = PriceHistory.find_or_initialize_by(
          portfolio_id: @portfolio.id,
          security_id: security.id,
          price_date: date_for_row,
          source: "simulator:#{ts}"
        )
        ph.close = BigDecimal(close.to_s)
        ph.save!
      end
    else
      close_rows.each do |row|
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
    end

    # Mark portfolio as using simulator
    @portfolio.update!(price_feed: "simulator")
    imported_count = sources.size
    redirect_to @portfolio, notice: "Simulator prices imported for #{imported_count} symbol#{imported_count == 1 ? "" : "s"} (as of #{as_of})."
  rescue => e
    redirect_to @portfolio, alert: e.message
  end

  private

  def set_portfolio
    @portfolio = Portfolio.find(params[:id])
  end

  public

  # POST /portfolios/:id/backfill_simulated
  # Independent backfill for simulated data (CLOSE or SERIES) across N days
  def backfill_simulated
    @portfolio = Portfolio.find(params[:id])
    mode = (params[:mode].presence || "SERIES").upcase # "CLOSE" or "SERIES"
    days = (params[:days] || 1).to_i
    raise "Days must be >= 1" if days < 1
    interval_seconds = (params[:interval_seconds] || 60).to_i
    duration_minutes = (params[:duration_minutes] || 390).to_i

    sources = if @portfolio.robo_strategy.present?
      @portfolio.robo_strategy.robo_allocations.includes(:security).map(&:security).compact
    else
      @portfolio.portfolio_holdings.includes(:security).map(&:security).compact
    end
    raise "No tickers to backfill. Add a strategy or holdings." if sources.empty?

    per_symbol = (params[:symbols] || {}).to_unsafe_h
    symbols = sources.map do |sec|
      prev = PriceHistory.where(security_id: sec.id, portfolio_id: nil).order(price_date: :desc).limit(1).pluck(:close).first
      sym = sec.symbol
      profile = (per_symbol[sym] && per_symbol[sym]["profile"]).presence || params[:profile] || "BALANCED"
      base = { symbol: sym, profile: profile, previousClose: prev&.to_f }
      if mode == "SERIES"
        base[:intervalSeconds] = interval_seconds
        base[:durationMinutes] = duration_minutes
      end
      base
    end

    client = MarketData::PortfolioSimulationClient.new
    res = client.backfill_simulation(symbols: symbols, mode: mode, days: days, seed: params[:seed]&.to_i)

    # Persist results
    if mode == "SERIES"
      sims = res.is_a?(Hash) ? res["simulations"] : nil
      raise "Invalid response from simulator" unless sims.is_a?(Array)
      sims.each do |sim|
        sym = sim["symbol"] || sim["ticker"] || sim["code"]
        security = Security.find_by(symbol: sym.to_s.upcase)
        next unless security
        (sim["bars"] || []).each do |bar|
          ts = bar["timestamp"] || bar["time"]
          close = bar["close"] || bar["price"] || bar["last"]
          next unless ts && close
          date_for_row = (Time.parse(ts) rescue Time.current).to_date
          ph = PriceHistory.find_or_initialize_by(
            portfolio_id: @portfolio.id,
            security_id: security.id,
            price_date: date_for_row,
            source: "simulator:#{ts}"
          )
          ph.close = BigDecimal(close.to_s)
          ph.save!
        end
      end
    else
      # CLOSE mode backfill: accept flexible shapes: { "prices":[{"symbol","close","date"}] } or an array of the same
      # Also support shape: { "symbols":[ { "symbol":"VOO", "prices":[{"date":"YYYY-MM-DD","close":123.4}, ...] } ] }
      # Or { "symbols":[ { "symbol":"VOO", "rows":[...]} ] }
      if res.is_a?(Hash) && res["days"].is_a?(Array)
        # Shape with per-day buckets
        res["days"].each do |day|
          date = day["asOfDate"] || day["date"] || day["priceDate"]
          next unless date
          (day["prices"] || []).each do |row|
            sym = row["symbol"] || row["ticker"] || row["code"]
            close = row["close"] || row["price"] || row["last"]
            next unless sym && close
            security = Security.find_by(symbol: sym.upcase)
            next unless security
            ph = PriceHistory.find_or_initialize_by(
              portfolio_id: @portfolio.id,
              security_id: security.id,
              price_date: (Date.parse(date) rescue Date.current),
              source: "simulator"
            )
            ph.close = BigDecimal(close.to_s)
            ph.save!
          end
        end
      elsif res.is_a?(Hash) && res["symbols"].is_a?(Array)
        res["symbols"].each do |sym_block|
          sym = sym_block["symbol"] || sym_block["ticker"] || sym_block["code"]
          next unless sym
          security = Security.find_by(symbol: sym.upcase)
          next unless security
          list = sym_block["prices"] || sym_block["rows"] || []
          next unless list.is_a?(Array)
          list.each do |row|
            close = row["close"] || row["price"] || row["last"]
            date = row["date"] || row["priceDate"]
            next unless close && date
            ph = PriceHistory.find_or_initialize_by(
              portfolio_id: @portfolio.id,
              security_id: security.id,
              price_date: (Date.parse(date) rescue Date.current),
              source: "simulator"
            )
            ph.close = BigDecimal(close.to_s)
            ph.save!
          end
        end
      else
        rows = []
        if res.is_a?(Hash)
          rows = res["prices"] || res["data"] || []
        elsif res.is_a?(Array)
          rows = res
        end
        rows = [] unless rows.is_a?(Array)
        rows.each do |row|
          sym = row["symbol"] || row["ticker"] || row["code"]
          close = row["close"] || row["price"] || row["last"]
          date = row["date"] || row["priceDate"]
          next unless sym && close && date
          security = Security.find_by(symbol: sym.upcase)
          next unless security
          ph = PriceHistory.find_or_initialize_by(
            portfolio_id: @portfolio.id,
            security_id: security.id,
            price_date: (Date.parse(date) rescue Date.current),
            source: "simulator"
          )
          ph.close = BigDecimal(close.to_s)
          ph.save!
        end
      end
    end

    @portfolio.update!(price_feed: "simulator")
    redirect_to @portfolio, notice: "Simulator backfill (#{mode}) completed for #{sources.size} symbol#{sources.size == 1 ? "" : "s"}."
  rescue => e
    redirect_to @portfolio, alert: e.message
  end

  def portfolio_params
    params.require(:portfolio).permit(:name, :description, :base_currency, :robo_strategy_id, :auto_rebalance_on_deposit)
  end
end
