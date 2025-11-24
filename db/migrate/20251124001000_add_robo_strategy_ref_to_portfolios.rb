class AddRoboStrategyRefToPortfolios < ActiveRecord::Migration[8.1]
  def change
    add_reference :portfolios, :robo_strategy, foreign_key: true, null: true
  end
end


