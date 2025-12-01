class AddAutoRebalanceOnDepositToPortfolios < ActiveRecord::Migration[8.1]
  def change
    add_column :portfolios, :auto_rebalance_on_deposit, :boolean, null: false, default: false
    add_index :portfolios, :auto_rebalance_on_deposit
  end
end
