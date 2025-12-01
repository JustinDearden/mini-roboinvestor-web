class RoboAllocationsController < ApplicationController
  before_action :set_robo_strategy

  def create
    @robo_allocation = @robo_strategy.robo_allocations.new(robo_allocation_params)
    if @robo_allocation.save
      redirect_to @robo_strategy, notice: "Allocation added."
    else
      redirect_to @robo_strategy, alert: @robo_allocation.errors.full_messages.to_sentence
    end
  end

  def destroy
    allocation = @robo_strategy.robo_allocations.find(params[:id])
    allocation.destroy
    redirect_to @robo_strategy, notice: "Allocation removed."
  end

  private

  def set_robo_strategy
    @robo_strategy = RoboStrategy.find(params[:robo_strategy_id])
  end

  def robo_allocation_params
    params.require(:robo_allocation).permit(:security_id, :target_weight, :section)
  end
end
