class RoboStrategiesController < ApplicationController
  before_action :set_robo_strategy, only: [ :show, :edit, :update, :destroy ]

  def index
    @robo_strategies = RoboStrategy.order(:name)
  end

  def show
    @robo_allocation = RoboAllocation.new
  end

  def new
    @robo_strategy = RoboStrategy.new
    @robo_strategy.robo_allocations.build
  end

  def edit
  end

  def create
    @robo_strategy = RoboStrategy.new(robo_strategy_params)
    if @robo_strategy.save
      if params[:create_portfolio] == "1"
        Portfolio.create!(name: "#{@robo_strategy.name} Portfolio", base_currency: "USD", robo_strategy: @robo_strategy)
        redirect_to portfolios_path, notice: "Robo Strategy created and Portfolio initialized."
      else
        redirect_to @robo_strategy, notice: "Robo Strategy was successfully created."
      end
    else
      render :new, status: :unprocessable_entity
    end
  end

  def update
    if @robo_strategy.update(robo_strategy_params)
      redirect_to @robo_strategy, notice: "Robo Strategy was successfully updated."
    else
      render :edit, status: :unprocessable_entity
    end
  end

  def destroy
    @robo_strategy.destroy
    redirect_to robo_strategies_path, notice: "Robo Strategy was successfully deleted."
  end

  private

  def set_robo_strategy
    @robo_strategy = RoboStrategy.find(params[:id])
  end

  def robo_strategy_params
    params.require(:robo_strategy).permit(:name, :description, :is_preset, :drift_threshold_pct, :active,
      robo_allocations_attributes: [ :id, :security_id, :target_weight, :section, :_destroy ])
  end
end
