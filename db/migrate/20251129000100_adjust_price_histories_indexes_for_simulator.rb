class AdjustPriceHistoriesIndexesForSimulator < ActiveRecord::Migration[8.1]
  def change
    # Allow per-portfolio simulated rows to coexist with global price rows on the same date
    if index_exists?(:price_histories, [ :security_id, :price_date ], name: "index_price_histories_on_security_and_date")
      remove_index :price_histories, name: "index_price_histories_on_security_and_date"
    end

    # Ensure we keep a deterministic uniqueness boundary including portfolio and source
    unless index_exists?(:price_histories, [ :security_id, :portfolio_id, :price_date, :source ], name: "index_price_histories_on_security_portfolio_date_source")
      add_index :price_histories, [ :security_id, :portfolio_id, :price_date, :source ],
                unique: true,
                name: "index_price_histories_on_security_portfolio_date_source"
    end
  end
end


