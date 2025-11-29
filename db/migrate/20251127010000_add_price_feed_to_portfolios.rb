class AddPriceFeedToPortfolios < ActiveRecord::Migration[8.1]
  def change
    add_column :portfolios, :price_feed, :string, null: false, default: "alpha_vantage"
    add_index :portfolios, :price_feed
  end
end



