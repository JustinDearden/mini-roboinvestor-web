class AddSourceAndPortfolioToPriceHistories < ActiveRecord::Migration[8.1]
  def change
    add_column :price_histories, :source, :string, null: false, default: "alpha_vantage"
    add_reference :price_histories, :portfolio, null: true, foreign_key: true
    add_index :price_histories, [:security_id, :portfolio_id, :price_date], name: "index_price_histories_on_security_portfolio_and_date"
    add_index :price_histories, :source
  end
end



