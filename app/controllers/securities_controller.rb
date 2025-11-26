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

  def import
    symbol = params[:symbol].to_s.strip
    mode = "quote"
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
    message = "#{added_or_updated} #{result.security.symbol} — #{result.security.name}. #{price_phrase}"
    redirect_to result.security, notice: message
  rescue => e
    # Try to return user to where they came from, or to the security page if it exists
    target = request.referer
    sec = Security.find_by(symbol: symbol.to_s.upcase)
    target ||= (sec ? security_path(sec) : securities_path)
    redirect_to target, alert: e.message
  end

  private

  def set_security
    @security = Security.find(params[:id])
  end

  def security_params
    params.require(:security).permit(:symbol, :name, :security_type, :exchange, :currency, :is_active)
  end
end
