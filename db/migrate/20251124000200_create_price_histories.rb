class CreatePriceHistories < ActiveRecord::Migration[8.1]
  def change
    create_table :price_histories do |t|
      t.references :security, null: false, foreign_key: true
      t.date :price_date, null: false
      t.decimal :open, precision: 18, scale: 6
      t.decimal :high, precision: 18, scale: 6
      t.decimal :low, precision: 18, scale: 6
      t.decimal :close, precision: 18, scale: 6
      t.decimal :adjusted_close, precision: 18, scale: 6
      t.bigint :volume

      t.timestamps
    end

    add_index :price_histories, [:security_id, :price_date], unique: true, name: "index_price_histories_on_security_and_date"
  end
end


