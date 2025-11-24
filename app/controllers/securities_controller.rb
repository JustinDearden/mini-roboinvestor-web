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

  private

  def set_security
    @security = Security.find(params[:id])
  end

  def security_params
    params.require(:security).permit(:symbol, :name, :security_type, :exchange, :currency, :is_active)
  end
end


