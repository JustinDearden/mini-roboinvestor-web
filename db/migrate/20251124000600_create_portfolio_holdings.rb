class CreatePortfolioHoldings < ActiveRecord::Migration[8.1]
  def change
    create_table :portfolio_holdings do |t|
      t.references :portfolio, null: false, foreign_key: true
      t.references :security, null: false, foreign_key: true
      t.decimal :quantity, null: false, precision: 20, scale: 8, default: 0
      t.decimal :average_cost, precision: 18, scale: 6

      t.timestamps
    end

    add_index :portfolio_holdings, [:portfolio_id, :security_id], unique: true, name: "index_holdings_on_portfolio_and_security"
  end
end


