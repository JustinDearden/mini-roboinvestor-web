class CreateTrades < ActiveRecord::Migration[8.1]
  def change
    create_table :trades do |t|
      t.references :rebalancing_event, null: false, foreign_key: true
      t.references :portfolio, null: false, foreign_key: true
      t.references :security, null: false, foreign_key: true
      t.string :trade_type, null: false, default: "buy"
      t.decimal :quantity, null: false, precision: 20, scale: 8
      t.decimal :price, null: false, precision: 18, scale: 6
      t.datetime :executed_at, null: false

      t.timestamps
    end

    add_index :trades, :executed_at
    add_index :trades, :trade_type
  end
end


