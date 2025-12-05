class SecuritiesController < ApplicationController
  before_action :set_security, only: [ :show ]

  def index
    @securities = Security.order(:symbol)
  end

  def show
  end

  def new
    @security = Security.new(currency: "USD", security_type: "stock")
  end

  def create
    @security = Security.new(security_params)
    if @security.save
      redirect_to @security
    else
      render :new, status: :unprocessable_entity
    end
  end

  def destroy
    security = Security.find(params[:id])
    if security.destroy
      redirect_to securities_path, notice: "Deleted #{security.symbol}."
    else
      redirect_to securities_path, alert: security.errors.full_messages.to_sentence.presence || "Could not delete #{security.symbol}."
    end
  end

  def search
    query = params[:q].presence || params[:query].presence || params[:term].presence
    if query.blank?
      render json: { results: [] }
      return
    end
    client = MarketData::AlphaVantageClient.new
    unless client.enabled?
      render json: { error: "Alpha Vantage API key not configured" }, status: :unprocessable_entity
      return
    end
    raw = client.search_symbol(query)
    matches = raw.is_a?(Hash) ? raw["bestMatches"] : []
    results = Array(matches).first(10).map do |m|
      {
        symbol: m["1. symbol"],
        name: m["2. name"],
        raw_type: m["3. type"],
        type: m["3. type"].to_s.downcase,
        region: m["4. region"],
        currency: m["8. currency"],
        matchScore: m["9. matchScore"]
      }
    end
    render json: { results: results }
  rescue => e
    render json: { error: e.message }, status: :unprocessable_entity
  end

  def import
    symbol = params[:symbol].to_s.strip
    mode = params[:mode].presence || "quote"
    if symbol.blank?
      redirect_back fallback_location: securities_path, alert: "Please provide a symbol to import."
      return
    end
    importer = Securities::ImportFromSymbol.new
    result = importer.call(symbol, mode: mode)
    added_or_updated = result.created_security ? "Added" : "Updated"
    points = result.price_points_imported.to_i
    price_phrase = if points.zero?
      "No quote data imported."
    else
      "#{points} price #{points == 1 ? "point" : "points"} imported."
    end
    date_str = result.updated_date ? result.updated_date.to_s : nil
    date_phrase = date_str ? " Date: #{date_str}." : ""
    message = "#{added_or_updated} #{result.security.symbol} — #{result.security.name}. #{price_phrase}#{date_phrase}"
    redirect_to result.security, notice: message
  rescue => e
    # Try to return user to where they came from, or to the security page if it exists
    target = request.referer
    sec = Security.find_by(symbol: symbol.to_s.upcase)
    target ||= (sec ? security_path(sec) : securities_path)
    redirect_to target, alert: e.message
  end

  def price
    symbol = params[:symbol].to_s.strip.upcase
    sec = Security.find_by(symbol: symbol)
    if sec.nil?
      render json: { error: "Symbol not found" }, status: :not_found
      return
    end
    row = PriceHistory.where(security_id: sec.id, portfolio_id: nil).order(price_date: :desc).limit(1).pluck(:price_date, :close).first
    if row.nil?
      render json: { symbol: sec.symbol, price: nil, date: nil, holdingQty: nil }
      return
    end
    holding_qty = nil
    if params[:portfolio_id].present?
      p = Portfolio.find_by(id: params[:portfolio_id])
      if p
        holding_qty = p.portfolio_holdings.find_by(security_id: sec.id)&.quantity&.to_f
      end
    end
    render json: { symbol: sec.symbol, price: row.last.to_f, date: row.first, holdingQty: holding_qty }
  rescue => e
    render json: { error: e.message }, status: :unprocessable_entity
  end

  private

  def set_security
    @security = Security.find(params[:id])
  end

  def security_params
    params.require(:security).permit(:symbol, :name, :security_type, :exchange, :currency, :is_active)
  end
end
